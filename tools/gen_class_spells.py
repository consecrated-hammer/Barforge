#!/usr/bin/env python3
"""Generate Barforge's class spell categories from the game's own data.

Class buffs are spells you keep up out of combat: Arcane Intellect, Power
Word: Fortitude, blessings, armors, aspects, shields and weapon imbues.
Resurrection holds the spells that bring players back, in and out of combat.
Older clients teach most of these in ranks, each with its own spell ID, and
Forever has its own IDs for some. This script finds every class-taught rank
of each spell named in CATEGORIES (SkillLineAbility in a class skill line, or
a Retail talent or specialisation spell, from wago.tools) and writes one Lua file per
client, highest rank first. Damage procs, passives and crafting recipes that
share a spell's name are left out. Inventory.lua shows the highest rank the
character knows. Names are matched here, at build time, so the addon itself
doesn't depend on the client's language.

    tools/gen_class_spells.py                     # latest builds, writes ClassSpells_*.lua
    tools/gen_class_spells.py --cache /tmp/db2    # reuse downloaded CSVs
    tools/gen_class_spells.py --check             # exit 1 if the lists are out of date
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_item_categories as data  # noqa: E402  (shared download and validation)

ROOT = data.ROOT
CLASS_SKILL_CATEGORY = 7
EFFECT_SCHOOL_DAMAGE, EFFECT_APPLY_AURA, EFFECT_CREATE_ITEM = 2, 6, 24
AURA_PERIODIC_DAMAGE = 3
ATTRIBUTE_PASSIVE = 0x40
TABLES = ("SkillLineAbility", "SkillLine", "TraitDefinition", "SpecializationSpells", "SpellName", "Spell",
          "SpellMisc", "SpellEffect")
data.REQUIRED_COLUMNS.update({
    "SkillLineAbility": {"SkillLine", "Spell"},
    "SkillLine": {"ID", "CategoryID"},
    "TraitDefinition": {"SpellID"},
    "SpecializationSpells": {"SpellID"},
    "SpellMisc": {"SpellID", "Attributes_0"},
})
# Talent trees and specialisation spells only exist on Retail; Forever's build
# doesn't serve those tables.
TALENT_CLIENTS = {"Retail"}
TALENT_TABLES = {"TraitDefinition", "SpecializationSpells"}

# Shown in this order. A name a client doesn't teach is skipped for that client.
CLASS_BUFFS = (
    # Mage
    "Arcane Intellect", "Arcane Brilliance", "Frost Armor", "Ice Armor", "Mage Armor", "Molten Armor",
    "Arcane Familiar", "Dampen Magic", "Amplify Magic",
    # Priest
    "Power Word: Fortitude", "Prayer of Fortitude", "Divine Spirit", "Prayer of Spirit",
    "Shadow Protection", "Prayer of Shadow Protection", "Inner Fire",
    # Druid
    "Mark of the Wild", "Gift of the Wild", "Thorns", "Omen of Clarity",
    # Paladin
    "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings", "Blessing of Salvation",
    "Blessing of Light", "Blessing of Sanctuary", "Greater Blessing of Might", "Greater Blessing of Wisdom",
    "Greater Blessing of Kings", "Greater Blessing of Salvation", "Greater Blessing of Light",
    "Greater Blessing of Sanctuary", "Righteous Fury", "Devotion Aura", "Retribution Aura",
    "Concentration Aura", "Crusader Aura", "Shadow Resistance Aura", "Frost Resistance Aura",
    "Fire Resistance Aura", "Sanctity Aura",
    # Warrior
    "Battle Shout", "Commanding Shout",
    # Warlock
    "Demon Skin", "Demon Armor", "Fel Armor", "Unending Breath", "Detect Invisibility", "Soul Link",
    # Shaman
    "Lightning Shield", "Water Shield", "Earth Shield", "Rockbiter Weapon", "Flametongue Weapon",
    "Frostbrand Weapon", "Windfury Weapon", "Earthliving Weapon", "Skyfury", "Water Walking", "Water Breathing",
    # Hunter
    "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack",
    "Aspect of the Wild", "Aspect of the Beast", "Trueshot Aura",
    # Rogue (spells on Retail; on older clients these names are crafting and get filtered out)
    "Instant Poison", "Deadly Poison", "Wound Poison", "Amplifying Poison", "Crippling Poison",
    "Mind-numbing Poison", "Numbing Poison", "Atrophic Poison",
    # Death Knight
    "Horn of Winter", "Path of Frost",
    # Evoker
    "Blessing of the Bronze", "Source of Magic",
)

RESURRECTION = (
    # Out of combat
    "Resurrection", "Redemption", "Ancestral Spirit", "Revive", "Resuscitate", "Return", "Raise Ally",
    # In combat
    "Rebirth", "Intercession", "Soulstone",
    # Everyone at once (Retail)
    "Mass Resurrection", "Absolution", "Ancestral Vision", "Revitalize", "Reawaken", "Mass Return",
)

CATEGORIES = {"classBuffs": CLASS_BUFFS, "resurrection": RESURRECTION}


def rank_of(subtext: str) -> int:
    match = re.search(r"(\d+)", subtext or "")
    return int(match.group(1)) if match else 0


def spell_ranks(tables, wanted_names) -> tuple[list, list, list]:
    """One list per named spell in order, highest rank first."""
    class_lines = {r["ID"] for r in tables["SkillLine"] if data.number(r["CategoryID"]) == CLASS_SKILL_CATEGORY}
    names = {r["ID"]: (r.get("Name_lang") or "").strip() for r in tables["SpellName"]}
    subtexts = {r["ID"]: r.get("NameSubtext_lang") or "" for r in tables["Spell"]}
    passive = {r["SpellID"] for r in tables["SpellMisc"] if data.number(r["Attributes_0"]) & ATTRIBUTE_PASSIVE}
    effects: dict[str, list[tuple[int, int]]] = defaultdict(list)
    for r in tables["SpellEffect"]:
        effects[r["SpellID"]].append((data.number(r["Effect"]), data.number(r["EffectAura"])))

    def usable(spell):
        """Not a crafting recipe, a passive, or a damage proc or debuff sharing the buff's name."""
        kinds = effects.get(spell, [])
        if not kinds or spell in passive or any(effect == EFFECT_CREATE_ITEM for effect, _ in kinds):
            return False
        damage = [(effect == EFFECT_SCHOOL_DAMAGE) or (effect == EFFECT_APPLY_AURA and aura == AURA_PERIODIC_DAMAGE)
                  for effect, aura in kinds]
        return not (damage and all(damage))

    wanted = set(wanted_names)
    found: dict[str, set[str]] = defaultdict(set)
    candidates = [r["Spell"] for r in tables["SkillLineAbility"] if r["SkillLine"] in class_lines]
    candidates += [r["SpellID"] for r in tables["TraitDefinition"]]
    candidates += [r["SpellID"] for r in tables["SpecializationSpells"]]
    for spell in candidates:
        name = names.get(spell, "")
        if name in wanted and usable(spell):
            found[name].add(spell)
    lists, missing, ties = [], [], []
    for name in wanted_names:
        spells = sorted(found.get(name, ()), key=lambda s: (rank_of(subtexts.get(s, "")), int(s)), reverse=True)
        if not spells:
            missing.append(name)
            continue
        ranks = [rank_of(subtexts.get(s, "")) for s in spells]
        if len(ranks) != len(set(ranks)):
            ties.append(f"{name} {spells}")
        lists.append((name, [int(s) for s in spells]))
    return lists, missing, ties


def render(label: str, build: str, categories: dict, forever: bool) -> str:
    lines = [
        f"-- Generated by tools/gen_class_spells.py from {label} build {build}. Do not edit by hand.",
        "-- Class spell categories in display order, each spell with its ranks highest",
        "-- first. Inventory.lua shows the highest rank this character knows.",
        "local _, ns = ...",
        "",
        "-- Both TOCs load both lists; each applies only on its own client.",
        "local forever = WOW_PROJECT_ID and WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE",
        f"if {'not ' if forever else ''}forever then return end",
        "",
        "ns.classSpells = {",
    ]
    for key, lists in categories.items():
        lines.append(f"    {key} = {{")
        for name, spells in lists:
            lines.append(f"        {{ {', '.join(str(s) for s in spells)} }}, -- {name}")
        lines.append("    },")
    lines += ["}", ""]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cache", type=Path, help="keep downloaded CSVs here between runs")
    parser.add_argument("--check", action="store_true", help="fail if a generated file would change")
    for client in data.CLIENTS:
        parser.add_argument(f"--{client.lower()}-build", help=f"{client} build, default latest")
    args = parser.parse_args()

    stale, outputs = False, []
    for client, (product, label) in data.CLIENTS.items():
        build = getattr(args, f"{client.lower()}_build") or data.latest_build(product)
        if client in TALENT_CLIENTS:
            data.OPTIONAL_TABLES.difference_update(TALENT_TABLES)
        else:
            data.OPTIONAL_TABLES.update(TALENT_TABLES)
        tables = {name: data.load_table(name, build, args.cache) for name in TABLES}
        categories = {}
        for key, names in CATEGORIES.items():
            lists, missing, ties = spell_ranks(tables, names)
            if len(lists) < (15 if key == "classBuffs" else 4):
                raise SystemExit(f"{label} {build} found only {len(lists)} {key}; refusing to write anything")
            categories[key] = lists
            print(f"{label} {build} {key}: {len(lists)} spells, {sum(len(s) for _, s in lists)} ranks")
            print(f"  not taught here: {', '.join(missing) or 'none'}")
            for tie in ties:
                print(f"  same rank, first known wins: {tie}")
        path = ROOT / f"ClassSpells_{client}.lua"
        text = render(label, build, categories, client == "Forever")
        if args.check:
            old = path.read_text() if path.is_file() else ""
            if old.split("\n", 1)[-1] != text.split("\n", 1)[-1]:
                print(f"  {path.name} is out of date")
                stale = True
        else:
            outputs.append((path, text))
    for path, text in outputs:
        path.write_text(text)
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
