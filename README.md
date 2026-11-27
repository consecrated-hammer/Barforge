# Sundry

**Auto-filling utility bars for your items, spells, and toys.**

Sundry is a Retail and WoW Forever prototype. Each bar has its own position,
size, layout, and visibility. Items are grouped by category as they arrive in
your bags.

## Getting started

1. Type `/sundry` to open settings. The **Starter Bars** are Potions, Flasks,
   Hearths, Food, and Buff Food. A bar appears when it has something to show.
2. Type `/sundry unlock`, drag each named handle, then type `/sundry lock`.
3. Click a category icon to use the displayed item. Right-click a button with a
   **+** to choose from its alternatives.

## Set up your bars

- **More Bars** enables the Mounts, Toys, Quests, First Aid, and Utility presets.
  **Categories** moves an entire category to another preset bar or turns it off.
  Open its **Primary choice** tab to keep the default priority, remember the
  last confirmed Sundry use, or shuffle to a different available choice after
  using one. A category button changes after combat if it was used in combat.
- **Custom Bars** has four slots. Name a bar, drop bag items into its entry
  field, or enter an ID as `item:123`, `spell:123`, or `toy:123` and click
  **Add entry**. A custom bar holds up to 12 buttons.
- Each bar can show based on combat, target, group, or mounted state, with
  all-match and any-match modes. Use the separate vehicle and pet battle
  switches to hide a bar in those modes, or fade a bar until mouseover.
- **Profiles** saves positions, categories, custom entries, and visibility.
  Use a shared active profile across the account or assign a profile to each
  character. Named profiles can be reused across characters.

## Commands

| Command | What it does |
| --- | --- |
| `/sundry` | Open settings |
| `/sundry toggle` | Show or hide all bars |
| `/sundry lock`, `/sundry unlock` | Hide or show the drag handles |
| `/sundry reset position` | Return all bars to their starting positions |
| `/sundry profile [name]` | List profiles or switch to one |
| `/sundry help` | List commands |

## Prototype behaviour

- Automatic categories use bag item class and subclass, with a few name
  fallbacks for older item data. Buff Food uses the English “Well Fed” line
  in the item tooltip.
- Potions and other bag choices prefer higher item level. Hearths prefers
  the standard Hearthstone as the first choice. The Hearths preset also
  looks for the Dalaran and Garrison Hearthstones and the Innkeeper’s
  Daughter in the Toy Box.
- The Mounts preset includes bag mount items and favourite collected journal
  mounts. Toys uses owned favourites from the current Toy Box filter. Journal
  and Toy Box features depend on the APIs the client exposes.
- Item, spell, and toy clicks use Blizzard secure buttons. Bag changes and
  layout edits that would change those buttons apply after combat ends.
- The first test build uses stock artwork. In-game checks are still needed
  for secure clicks, category contents, drag handles, and visibility.

## Development

HammerCore provides settings, profiles, the minimap button, and commands.
The vendored copy is pinned in `Libs/HammerCore/VERSION`.
Run `lua5.1 tests/test_sundry.lua` and HammerCore's `check.py` and
`toc_check.py` from this checkout. See [LICENSE.txt](LICENSE.txt) for GPL v3.
