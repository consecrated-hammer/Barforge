# Sundry

**Auto-filling utility bars for your items, spells, and toys.**

Sundry is a Retail and WoW Forever prototype. Each bar has its own position,
size, layout, and visibility. Items are grouped by category as they arrive in
your bags.

## Getting started

1. Type `/sundry` to open settings. **Bars** lists every bar. The starter
   bars are Potions, Flasks, Hearths, Food, Drink, and Buff Food. A bar
   appears once it has something to show.
2. Click **Move bars**, drag each named handle, then click **Lock bars**.
   While you drag, a faint copy of the bar shows exactly where its buttons
   will land. Clicking a handle opens that bar in **Edit bar**.
3. Click a category icon to use the displayed item. Hover a button with a
   **+** to see its alternatives; the flyout stays open while the pointer is
   on it and closes shortly after you leave. Right-click keeps it open until
   you right-click again. **Show choices on hover** under Visibility turns
   hover off.

## Set up your bars

- **Bars** turns each bar on or off. Starter and preset bars fill themselves
  from your bags; the Mounts, Toys, Quests, First Aid, and Utility presets
  start off. **New custom bar** takes one of four custom slots and opens it.
  **Place** shows the handles with that bar highlighted.
- **Combined Bar** under **Bars** puts your chosen categories on one bar
  alongside any other bars you turn on. Choose its categories in **Edit →
  Contents**. You can keep a dedicated Potions bar and choose separately
  whether to include potions on Combined Bar. Its position and category
  choices are saved with the profile.
- **Edit bar** works on one bar at a time. Pick it at the top, or click its
  handle on screen. It has three tabs:
  - **Contents** on a preset bar lists its categories. Each has a **First
    choice** of Default priority, Remember last used, or Shuffle on use, and
    a **Move to** bar. **Add a category** pulls another category onto the bar.
    On a custom bar, drop an item, spell, or toy on the drop zone, pick
    something you own, or type `item:123`, `spell:123`, `toy:123`, a link, or
    a name. A custom bar holds up to 12 buttons. **Earlier** and **Later**
    reorder them.
  - **Layout** sets direction, icon size, and a preset bar's flyout direction, with nudge
    buttons for exact placement.
  - **Visibility** shows a plain summary of when the bar shows. Rules cover
    combat, target, group, and mounted state, with all-match and any-match
    modes. Separate switches hide the bar in vehicles and pet battles, or fade
    it until mouseover.
- **Categories** lists every category with its bar and first choice in one
  place. Moving a category onto a bar that is off turns that bar on. A button
  used in combat changes once combat ends.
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
- Food and drink share one item subclass. Sundry puts an item on Drink when
  its tooltip says it restores mana “while drinking” and nothing about health
  or eating. Food that restores health and mana, such as conjured food, stays
  on Food. Without tooltip data, which is the case on WoW Forever and for
  uncached items, the item's use spell decides: “Drink” goes to Drink.
  Both checks read English text, so other client languages put drinks on
  Food until this is localised.
- Drink is bar slot 15. Slots 1 to 14 keep their dev2 numbers, so saved
  positions, routes, and custom entries carry over. A dev2 profile gains the
  Drink bar, switched on, and its drinks move there from Food.
- Potions and other bag choices prefer higher item level. Hearths prefers
  the standard Hearthstone as the first choice. The Hearths preset also
  looks for the Dalaran and Garrison Hearthstones and the Innkeeper’s
  Daughter in the Toy Box.
- The Mounts preset includes bag mount items and favourite collected journal
  mounts. Toys uses owned favourites from the current Toy Box filter. Journal
  and Toy Box features depend on the APIs the client exposes.
- Item, spell, and toy clicks use Blizzard secure buttons. Bag changes and
  layout edits that would change those buttons apply after combat ends.
- Sundry's settings use the shared HammerCore window. Sundry's own verdigris
  handles and bar kind tags (starter, preset, custom) mark its pieces; item
  art is stock game icons. In-game checks are still needed for secure clicks,
  category contents, drag handles, and visibility.

## Development

HammerCore provides settings, profiles, the minimap button, and commands.
The vendored copy is pinned in `Libs/HammerCore/VERSION`.
Run `lua5.1 tests/test_sundry.lua` and HammerCore's `check.py` and
`toc_check.py` from this checkout. See [LICENSE.txt](LICENSE.txt) for GPL v3.
