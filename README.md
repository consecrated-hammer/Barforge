# Barforge

**Auto-filling utility bars for your items, spells and toys.**<br>_No more digging through four bags for the good potion mid-pull._

[![Retail](https://img.shields.io/badge/retail-supported-4c9a7a?style=flat-square)](https://www.curseforge.com/wow/addons/barforge) [![WoW Forever](https://img.shields.io/badge/wow%20forever-supported-4c9a7a?style=flat-square)](https://www.curseforge.com/wow/addons/barforge) [![Release](https://img.shields.io/github/v/release/consecrated-hammer/Barforge?style=flat-square&color=4c9a7a&label=release)](https://github.com/consecrated-hammer/Barforge/releases) [![License](https://img.shields.io/badge/license-GPL--3.0-4c9a7a?style=flat-square)](https://github.com/consecrated-hammer/Barforge/blob/main/LICENSE.txt)

[![Discord](https://img.shields.io/badge/discord-join-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/z3xKxRygDc) [![GitHub](https://img.shields.io/badge/github-source-6e7681?style=flat-square&logo=github&logoColor=white)](https://github.com/consecrated-hammer/Barforge) [![Buy Me a Coffee](https://img.shields.io/badge/buy%20me%20a%20coffee-support-FFDD00?style=flat-square&logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/consecratedhammer)

Questions, bugs or ideas? Come say hi on the [Consecrated Hammer Discord](https://discord.gg/z3xKxRygDc). Bug reports go in `#bug-reports`, or you can open a [GitHub issue](https://github.com/consecrated-hammer/Barforge/issues).

---

Barforge makes bars that fill themselves from your bags, spellbook, mount
journal and Toy Box, for Retail and WoW Forever. Each bar has its own
position, size, layout and visibility, and its buttons keep up as items come
and go.

## Getting started

The first time you log in with Barforge, a welcome window offers starter
bars: **Healing and Supplies**, **One bar** with everything, or **Empty**.
Pick one and settings opens with your new bars outlined, ready to drag.
It only pops up once. `/barforge setup` or **Run setup again** on Visibility
brings it back whenever you like and adds your pick next to any bars you
already have. To build bars yourself:

1. Open `/barforge` and click **Add bar** on the **Bars** page. The wizard
   walks you through Contents, Layout, Buttons and Visibility, with **Back**
   and **Next** in its banner. **Start from** fills the bar with a ready-made
   set, and the controls worth a look glow until you use them. **Cancel**
   deletes the new bar. Turn the wizard or its sparkle off on the standard
   Visibility page.
2. On **Contents**, click **Choose categories** and tick what the bar should
   show, or tick bars from each category on **Categories**. You can also add
   your own items, spells, or toys.
3. Hold Shift and left-drag a button to move its whole bar, or drag
   the small gold square. While you drag, a preview
   shows where the icons will land. Right-click the square for this bar's
   options and the minimap menu. Each bar's **Layout** tab can hide the
   square, move it to a side or corner, or make right-click open the bar's
   settings instead.
4. Left-click or right-click an icon to use the displayed choice. Hover a
   button with a **+** to see alternatives. Shift-right-click to pin or close its flyout.

## Settings

- **Themes**, in the settings menu, has twelve looks to choose from, or **Random**. On WoW Forever it starts matched to your race.
- **Bars** picks a bar at the top, with its on/off switch, and **Add bar**
  just above it. The bin beside the switch deletes the bar, after asking.
  **Show live preview** in the page header opens an actual-size preview of
  the bar you're editing in its own window, docked to settings as in Salve.
  It opens with settings and starts docked at their top left; drag it
  anywhere. It works like the bar: hover a **+** to open its flyout, Shift-right-click to
  pin it, and tooltips and fading follow the bar's settings. A very large bar
  scrolls, with scroll bars like the settings pages.
  It can stay in front, and also draw
  the bar on screen even while its visibility rules hide it. **Show Barforge bars** on the
  standard Visibility page hides every bar at once.
  The tabs below edit the picked bar:
  - **Contents** names the bar and lists its buttons, categories and your own
    items together, in bar order. The arrows move a button earlier or later.
    **Items** on a category ticks which of its items this bar shows.
    **Choose categories** adds or removes categories. Drop items, spells,
    toys, mounts or saved transmog outfits into **Add a button**, or use
    **Pick something you own**. **Add by ID, link, or name** also accepts
    Mount Journal IDs such as `mount:439`. A **subgroup** puts several of
    your own buttons on one button with a flyout: the first sits on the bar,
    the rest in the flyout. Start one with **New subgroup** or from a
    button's **Subgroup** menu. A subgroup's row has **Rename**, **Items**
    (tick which buttons belong) and **Remove**, which asks whether to keep
    its buttons. A button inside a subgroup uses **Move** to change subgroup
    or get its own button back. A category's or subgroup's **Items** menu
    also has **Show as**: a flyout, or a row of choices on the bar, each its
    own button. The row shows the same choices the flyout would, up to the
    **Flyout choices** limit.
  - **Layout** sets where the bar grows from, icon size, button spacing, the drag handle
    (shown or hidden, where it sits, and what right-click does), and nudges.
    **Display level** controls layering with other UI. **Shift-drag to move**
    works with the handle hidden and can be turned off per bar.
  - **Buttons** sets item tooltips, hover flyouts, and which way flyouts open.
    **Use on left-click** and **Use on right-click** are on by default. Turn off
    right-click use to pin flyouts with plain right-click.
    **Flyout choices** sets the number of alternatives per flyout, from 1 to 60.
    **Flyout rows** shares them between up to 6 rows, so 10 choices can be 2
    rows of 5. Long flyouts wrap to fit on screen. **Button outline** offers Barforge,
    Blizzard-style, Soft, Thin, Pixel, Dark, Class colour, Bold and None. With Masque enabled, choose **Masque** and use
    `/msq` to pick a skin for each bar, its flyouts and preview.
    **Show item tooltips** also works when you
    hover over an icon on screen in Edit Mode, and **Show choices on hover**
    opens its flyout there too.
  - **Visibility** has **When to show**: Always, Never, or a list where each
    condition has a Show and a Hide tick. It covers combat, group, place,
    mounts, flights, vehicles and target. Hide always wins, and Never keeps
    your ticks for later. **Fade until mouseover** keeps the bar faint, with
    its own opacity.
- **Categories** uses **Bars** to assign a category to any bar. **Options**
  picks what its button offers first (the best one,
  such as **Heals most** or **Restores most**, **Last used**, or **Shuffle
  after use**), plus settings only that category has. Toys also picks
  favourites only, favourites or all, or every owned toy. **Transmog
  outfits** shows your saved outfits in slot order.
- **Profiles** saves bar positions, visibility, categories, and manual
  entries. Use a shared active profile across the account or assign a
  profile to each character.

## Commands

| Command | What it does |
| --- | --- |
| `/barforge`, `/bf` | Open settings |
| `/barforge toggle` | Show or hide all bars |
| `/barforge lock`, `/barforge unlock` | Hide or show every bar's drag handle |
| `/barforge reset settings` | Restore factory settings after confirmation |
| `/barforge reset position` | Return all bars to their starting positions |
| `/barforge profile [name]` | List profiles or switch to one |
| `/barforge help` | List commands |

## How it sorts things

- Potions, food, drink, buff food and item enhancements come from
  `ItemCategories_Retail.lua` and `ItemCategories_Forever.lua`, which list
  each known consumable's category by item ID, so they work in any client
  language. `tools/gen_item_categories.py` builds them from the game's own
  data on wago.tools, labelling each item by what its use spell does.
- Anything those tables don't list falls back to bag item class and
  subclass, with a few English name and tooltip checks. Buff Food uses the
  English “Well Fed” line, or a line saying it also increases a stat.
- Food and drink share one item subclass. Barforge puts an item on Drink when
  its tooltip says it restores mana “while drinking” and nothing about health
  or eating. Food that restores health and mana, such as conjured food, stays
  on Food. Without tooltip data, such as for uncached items, the item's use
  spell decides: “Drink” goes to Drink.
  These checks read English text, so they only matter for items the
  generated tables don't list.
- Bars used or customised in older builds carry over as regular bars.
  Fresh settings start with an empty Bars page.
- Potions split into Health potions, Mana potions, and Other potions
  (rejuvenation, protection, and utility potions). For items the tables
  don't list, the tooltip decides, or the English item name where there's
  no tooltip data. Add **Potions** for
  one button with all three types in its flyout. It's labelled **Potions
  (shared cooldown)** on Forever. Use its gear menu to choose
  which types to include. By default each enabled type gets a slot before
  Barforge offers another of that type. Each category keeps its own item filters,
  so assigning Potions alongside a split category can show the same item twice.
  Flasks and Elixirs are separate categories.
- Food, drink, and buff food put whatever restores the most first, where the
  tooltip says. Prepared food goes ahead of edible cooking reagents, like
  raw fish. Otherwise, and for other categories, bag choices prefer higher
  item level, then the smaller total stack, then the lower item ID. Hearths prefers the standard Hearthstone. The Hearthstones category also
  finds the Dalaran and Garrison Hearthstones and, on Retail, every hearthstone
  toy you own.
- The Mounts category includes bag mount items and favourite collected journal
  mounts. The Toys category's **Options** pick your favourite toys, every toy you own,
  or favourites when you have some and every toy when you don't (the
  default). Searching or filtering the Toy Box doesn't change the bar. Journal
  and Toy Box features depend on the APIs the client exposes.
- The Professions category holds the profession spells you know: the ones
  that open each profession (Cooking, Alchemy, First Aid and so on) and ones
  you cast from them, such as Smelting, Disenchant and Basic Campfire. On
  both clients it reads the spellbook's profession section and checks known
  spell ranks as a fallback. Fishing's cast and bagged fishing poles appear
  in the Professions flyout. If you have no pole equipped, the Fishing
  button first equips the highest-item-level pole you can use. Once a pole
  is equipped, the button casts Fishing. The individual poles let you equip
  a specific one. Turn off **Auto-equip fishing pole** from the gear next to
  **Bars** on the Professions row in **Categories** to make Fishing cast on
  every click.
- The Class buffs category holds the buffs your class keeps up: Arcane
  Intellect, Power Word: Fortitude, Mark of the Wild, blessings and auras,
  armors, shouts, aspects, shields, weapon imbues, and Retail rogue poisons.
  Resurrection holds the spells that bring players back (Resurrection,
  Redemption, Ancestral Spirit, Revive, Rebirth, Raise Ally, Soulstone, and
  Retail's mass resurrections), then items such as soulstones, smelling
  salts and jumper cables. Each spell shows the highest rank you know.
  `tools/gen_class_spells.py` builds the per-client lists in
  `ClassSpells_Retail.lua` and `ClassSpells_Forever.lua` from the game's
  data, so they work in any client language. Click to cast on yourself, or
  on a friendly target you have selected.
- Item, spell, and toy clicks use Blizzard secure buttons. Bag changes and
  layout edits that would change those buttons apply after combat ends.

## Development

HammerCore provides settings, profiles, the minimap button, and commands.
The vendored copy is pinned in `Libs/HammerCore/VERSION`.
Run `lua5.1 tests/test_barforge.lua` and HammerCore's `check.py` and
`toc_check.py` from this checkout. Before a release, run
`tools/gen_item_categories.py` and `tools/gen_class_spells.py` to pick up
consumables and class spells from the latest Retail and Forever builds;
`--check` reports whether the generated files are out of date.
See [LICENSE.txt](LICENSE.txt) for GPL v3.
