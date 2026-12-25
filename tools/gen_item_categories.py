#!/usr/bin/env python3
"""Generate Barforge's consumable category tables from the game's own data.

Barforge used to sort potions, food and weapon enhancements by reading English
tooltip text, so other languages put every potion in Other potions and every
buff food in Food. This script labels each consumable by what its use spell
actually does (DB2 spell effects from wago.tools), then writes one Lua table
per client keyed by item ID, which works in any language. Inventory.lua checks
the table first and falls back to its English rules for items it doesn't list.

    tools/gen_item_categories.py                     # latest builds, writes ItemCategories_*.lua
    tools/gen_item_categories.py --cache /tmp/db2    # reuse downloaded CSVs
    tools/gen_item_categories.py --check             # exit 1 if the tables are out of date

Re-run before a release so new foods and potions are covered.
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import os
import re
import sys
import urllib.request
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILDS_URL = "https://wago.tools/api/builds"
TABLE_URL = "https://wago.tools/db2/{table}/csv?build={build}"
USER_AGENT = "barforge-item-categories/1.0"
TABLES = ("Item", "ItemSparse", "ItemEffect", "ItemXItemEffect", "Spell", "SpellName", "SpellEffect", "Toy")
OPTIONAL_TABLES = {"ItemXItemEffect", "Toy"}
REQUIRED_COLUMNS = {
    "Item": {"ID", "ClassID", "SubclassID"},
    "ItemSparse": {"ID", "Display_lang"},
    "ItemEffect": {"ID", "TriggerType", "SpellID"},
    "ItemXItemEffect": {"ItemID", "ItemEffectID"},
    "Spell": {"ID", "Description_lang"},
    "SpellName": {"ID", "Name_lang"},
    "SpellEffect": {"SpellID", "Effect", "EffectAura", "EffectMiscValue_0", "EffectTriggerSpell", "ImplicitTarget_1"},
    "Toy": {"ItemID"},
}
# The Hearthstone teleports to your bind point: effect 252 with destination 9.
EFFECT_TELEPORT, TARGET_HOME = 252, 9
# Retail always has hearthstone toys; fewer than this is a broken download.
MINIMUM_HEARTH_TOYS = 20
# A build with fewer labelled items than this is a broken download, not a real change.
MINIMUM_ITEMS = 300
CLIENTS = {
    # file suffix: (wago product, label)
    "Retail": ("wow", "Retail"),
    "Forever": ("wowf", "WoW: Forever"),
}

# Spell effect and aura numbers.
EFFECT_HEAL, EFFECT_RESURRECT, EFFECT_ENERGIZE, EFFECT_SUMMON_OBJECT, EFFECT_RESURRECT_NEW = 10, 18, 30, 50, 113
# Soulstones and the novelty jumper cables use a dummy effect; their spell names give them away.
RESURRECT_SPELL_WORDS = ("soulstone", "jumper cables")
AURA_PERIODIC_HEAL, AURA_HEALTH_REGEN, AURA_MANA_REGEN, AURA_MOD_POWER_REGEN = 8, 84, 85, 21
AURA_HEALTH_PERCENT, AURA_POWER_PERCENT = 20, 24  # newer food restores a share per tick
HEALTH_AURAS = (AURA_PERIODIC_HEAL, AURA_HEALTH_REGEN, AURA_HEALTH_PERCENT)
MANA_AURAS = (AURA_MANA_REGEN, AURA_MOD_POWER_REGEN, AURA_POWER_PERCENT)
POWER_MANA = 0

CLASS_CONSUMABLE, CLASS_TRADEGOODS, CLASS_QUEST = 0, 7, 12
SUB_POTION, SUB_FOOD, SUB_ENHANCEMENT, SUB_OTHER = 1, 5, 6, 8
NOT_FOOD_SUBCLASSES = {1, 2, 3, 4, 6, 7}  # potion, elixir, flask, scroll, enhancement, bandage
FOOD_SPELL_NAMES = ("food", "drink", "refreshment")
ENHANCEMENT_WORDS = ("sharpening stone", "whetstone", "weightstone")
NAMED_OTHER = (
    ("bandages", re.compile(r"bandage")),
    ("enhancements", re.compile(r"^[a-z-]+ poison[\sivx\d]*$")),
    ("scrolls", re.compile(r"^scroll of ")),
    ("flasks", re.compile(r"^flask of ")),
    ("elixirs", re.compile(r"^elixir of ")),
)

csv.field_size_limit(10**9)


def fetch(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def latest_build(product: str) -> str:
    builds = json.loads(fetch(BUILDS_URL))
    return builds[product][0]["version"]


def load_table(table: str, build: str, cache: Path | None) -> list[dict]:
    path = cache / build / f"{table}.csv" if cache else None
    if path and path.is_file():
        data = path.read_bytes()
    else:
        data = fetch(TABLE_URL.format(table=table, build=build))
        if path:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
    text = data.decode("utf-8")
    header = text.split("\n", 1)[0]
    if not header or header.lstrip().startswith(("<", "{")) or "," not in header:
        if table in OPTIONAL_TABLES:
            return []  # older builds link items to effects through ItemEffect.ParentItemID
        raise SystemExit(f"{table} for build {build} is not a CSV table; refusing to write anything")
    rows = list(csv.DictReader(io.StringIO(text)))
    missing = REQUIRED_COLUMNS.get(table, set()) - set(rows[0].keys() if rows else ())
    if not rows or missing:
        raise SystemExit(f"{table} for build {build} is empty or lacks {sorted(missing)}; refusing to write anything")
    return rows


def number(value) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


def hearth_toys(tables: dict[str, list[dict]]) -> list[int]:
    """Toys whose use spell, or a spell it triggers, teleports to the bind point."""
    toys = {number(r["ItemID"]) for r in tables["Toy"]}
    if not toys:
        return []
    effects = {number(r["ID"]): r for r in tables["ItemEffect"]}
    use: dict[int, list[int]] = defaultdict(list)
    for r in tables["ItemXItemEffect"]:
        effect = effects.get(number(r["ItemEffectID"]))
        if effect and number(effect["TriggerType"]) == 0:
            use[number(r["ItemID"])].append(number(effect["SpellID"]))
    spell_effects: dict[int, list[dict]] = defaultdict(list)
    for r in tables["SpellEffect"]:
        spell_effects[number(r["SpellID"])].append(r)

    def goes_home(spell, depth=0):
        for e in spell_effects[spell]:
            if number(e["Effect"]) == EFFECT_TELEPORT and number(e["ImplicitTarget_1"]) == TARGET_HOME:
                return True
            trigger = number(e["EffectTriggerSpell"])
            if depth < 2 and trigger and trigger != spell and goes_home(trigger, depth + 1):
                return True
        return False

    return sorted(toy for toy in toys if any(goes_home(spell) for spell in use[toy]))


def label_items(tables: dict[str, list[dict]]) -> dict[int, tuple[str, str]]:
    """Item ID -> (category, item name) for every consumable we can label."""
    items = {number(r["ID"]): (number(r["ClassID"]), number(r["SubclassID"])) for r in tables["Item"]}
    names = {number(r["ID"]): (r.get("Display_lang") or "").strip() for r in tables["ItemSparse"]}
    effects = {number(r["ID"]): r for r in tables["ItemEffect"]}
    use_spells: dict[int, list[int]] = defaultdict(list)
    links = tables["ItemXItemEffect"]
    if not links and "ParentItemID" not in tables["ItemEffect"][0]:
        raise SystemExit("no ItemXItemEffect table and ItemEffect has no ParentItemID; can't link items to spells")
    pairs = ((number(r["ItemID"]), effects.get(number(r["ItemEffectID"]))) for r in links) if links else (
        (number(r.get("ParentItemID")), r) for r in tables["ItemEffect"])
    for item, effect in pairs:
        if effect and number(effect["TriggerType"]) == 0 and number(effect["SpellID"]) > 0:
            use_spells[item].append(number(effect["SpellID"]))
    spell_names = {number(r["ID"]): (r.get("Name_lang") or "").strip().lower() for r in tables["SpellName"]}
    descriptions = {number(r["ID"]): (r.get("Description_lang") or "") for r in tables["Spell"]}
    spell_effects: dict[int, list[dict]] = defaultdict(list)
    for r in tables["SpellEffect"]:
        spell_effects[number(r["SpellID"])].append(r)

    def heals(spell):
        return any(number(e["Effect"]) == EFFECT_HEAL or number(e["EffectAura"]) in HEALTH_AURAS
                   for e in spell_effects[spell])

    def restores_mana(spell):
        for e in spell_effects[spell]:
            if number(e["Effect"]) == EFFECT_ENERGIZE and number(e["EffectMiscValue_0"]) == POWER_MANA:
                return True
            if number(e["EffectAura"]) in MANA_AURAS and number(e["EffectMiscValue_0"]) == POWER_MANA:
                return True
        return False

    def says_well_fed(spell):
        """Some holiday foods apply Well Fed from a server script; only the text says so."""
        text = descriptions.get(spell, "")
        text += " ".join(descriptions.get(number(ref), "") for ref in re.findall(r"\$@spelldesc(\d+)", text))
        return "well fed" in text.lower()

    def buff_trigger(spell):
        """Food that also triggers something other than eating or drinking, like Well Fed.
        A feast, which puts down food for the group, counts too."""
        if says_well_fed(spell):
            return True
        for e in spell_effects[spell]:
            if number(e["Effect"]) == EFFECT_SUMMON_OBJECT:
                return True
            trigger = number(e["EffectTriggerSpell"])
            name = spell_names.get(trigger, "")
            if trigger and not name.startswith(FOOD_SPELL_NAMES):
                return True
        return False

    labels = {}
    for item, (cls, sub) in items.items():
        name = names.get(item, "")
        spells = use_spells.get(item)
        if not name or not spells:
            continue
        spell, lower = spells[0], name.lower()
        revives = any(number(e["Effect"]) in (EFFECT_RESURRECT, EFFECT_RESURRECT_NEW) for e in spell_effects[spell])
        # Jumper cables are miscellaneous armour on Forever; a real resurrect counts in any bag item but quest items.
        if revives and cls != CLASS_QUEST:
            labels[item] = ("resurrection", name, spell)
            continue
        if cls not in (CLASS_CONSUMABLE, CLASS_TRADEGOODS):
            labels[item] = (None, name, spell)
            continue
        regen = any(number(e["EffectAura"]) in HEALTH_AURAS + MANA_AURAS for e in spell_effects[spell])
        potion = cls == CLASS_CONSUMABLE and (sub == SUB_POTION or (sub in (0, SUB_OTHER) and "potion" in lower))
        food = not (cls == CLASS_CONSUMABLE and sub in NOT_FOOD_SUBCLASSES) and (
            (cls == CLASS_CONSUMABLE and sub == SUB_FOOD) or (regen and (heals(spell) or restores_mana(spell))))
        enhancement = cls == CLASS_CONSUMABLE and not potion and not food and (
            sub == SUB_ENHANCEMENT or any(word in lower for word in ENHANCEMENT_WORDS)
            or lower.startswith("oil of ") or lower.endswith(" oil"))
        if any(word in spell_names.get(spell, "") for word in RESURRECT_SPELL_WORDS):
            category = "resurrection"
        elif enhancement:
            category = "enhancements"
        elif potion:
            health, mana = heals(spell), restores_mana(spell)
            category = "healthPotions" if health and not mana else "manaPotions" if mana and not health else "potions"
        elif food:
            if buff_trigger(spell):
                category = "buffFood"
            elif restores_mana(spell) and not heals(spell):
                category = "drink"
            else:
                category = "food"
        elif cls == CLASS_CONSUMABLE and "healthstone" in lower:
            category = "stones"
        elif cls == CLASS_CONSUMABLE and sub in (0, SUB_OTHER):
            # Filed as Other, so only the English name says what it is.
            category = next((c for c, pattern in NAMED_OTHER if pattern.search(lower)), None)
        else:
            category = None  # elixirs, flasks and the rest go by their subclass in Inventory.lua
        labels[item] = (category, name, spell)
    return labels


CATEGORY_ORDER = ("healthPotions", "manaPotions", "potions", "food", "drink", "buffFood", "enhancements",
                  "resurrection", "stones", "bandages", "scrolls", "flasks", "elixirs")


def render(label: str, build: str, table: dict[int, str], forever: bool, toys: list[int]) -> str:
    lines = [
        f"-- Generated by tools/gen_item_categories.py from {label} build {build}. Do not edit by hand.",
        "-- Item ID -> category, labelled from what each item's use spell does, so it",
        "-- works in every language. Inventory.lua checks this first and falls back",
        "-- to English tooltip text for items it doesn't list.",
        "local _, ns = ...",
        "",
        "-- Both TOCs load both tables; each applies only on its own client.",
        "local forever = WOW_PROJECT_ID and WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE",
        f"if {'not ' if forever else ''}forever then return end",
        "",
        "local categories = { " + ", ".join(f'"{c}"' for c in CATEGORY_ORDER) + " }",
        "local ids = {",
    ]
    for category_index, category in enumerate(CATEGORY_ORDER, 1):
        items = sorted(item for item, value in table.items() if value == category)
        if not items:
            continue
        lines.append(f"    -- {category}")
        row = []
        for item in items:
            row.append(f"[{item}]={category_index},")
            if len(row) == 10:
                lines.append("    " + " ".join(row))
                row = []
        if row:
            lines.append("    " + " ".join(row))
    lines += [
        "}",
        "",
        "ns.ItemCategory = {}",
        "for item, index in pairs(ids) do ns.ItemCategory[item] = categories[index] end",
        "",
    ]
    if toys:
        lines.append("-- Toys that work like a Hearthstone, by what their spell does.")
        lines.append("ns.hearthToys = {")
        for start in range(0, len(toys), 10):
            lines.append("    " + ", ".join(str(t) for t in toys[start:start + 10]) + ",")
        lines += ["}", ""]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cache", type=Path, help="keep downloaded CSVs here between runs")
    parser.add_argument("--check", action="store_true", help="fail if a generated file would change")
    for client in CLIENTS:
        parser.add_argument(f"--{client.lower()}-build", help=f"{client} build, default latest")
    args = parser.parse_args()

    stale, outputs = False, []
    for client, (product, label) in CLIENTS.items():
        build = getattr(args, f"{client.lower()}_build") or latest_build(product)
        tables = {name: load_table(name, build, args.cache) for name in TABLES}
        table = {item: category for item, (category, _, _) in label_items(tables).items() if category}
        if len(table) < MINIMUM_ITEMS:
            raise SystemExit(f"{label} {build} produced only {len(table)} items; refusing to write anything")
        counts = Counter(table.values())
        toys = hearth_toys(tables)
        if client == "Retail" and len(toys) < MINIMUM_HEARTH_TOYS:
            raise SystemExit(f"{label} {build} found only {len(toys)} hearthstone toys; refusing to write anything")
        print(f"{label} {build}: {len(table)} items, " + ", ".join(f"{c} {counts[c]}" for c in CATEGORY_ORDER)
              + f", hearthstone toys {len(toys)}")
        path = ROOT / f"ItemCategories_{client}.lua"
        text = render(label, build, table, client == "Forever", toys)
        if args.check:
            old = path.read_text() if path.is_file() else ""
            # The build line changes with every patch; compare the table itself.
            if old.split("\n", 1)[-1] != text.split("\n", 1)[-1]:
                print(f"  {path.name} is out of date")
                stale = True
        else:
            outputs.append((path, text))
    # Only write once every client built cleanly.
    for path, text in outputs:
        path.write_text(text)
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
