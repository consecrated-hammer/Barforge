# Sundry

**Auto-filling utility bars for your items, spells, and toys.**

Sundry is a Retail and WoW Forever prototype. Each bar has its own position,
size, layout, and visibility. Items are grouped by category as they arrive in
your bags.

## Getting started

1. Open `/sundry` and choose **Bars → Add bar**. Give the bar a name.
2. On the bar's **Contents** tab, click **Choose categories** and tick what
   the bar should show. You can also add your own items, spells, or toys.
3. Drag the small gold square to move the bar. While you drag, a preview
   shows where the icons will land. Right-click the square for this bar's
   options and the minimap menu, or set **Handle right-click** on **General**
   to open the bar's settings instead. Each bar's **Handle position** setting
   moves the square to a side or corner of the bar.
4. Click an icon to use the displayed choice. Hover a button with a **+** to
   see alternatives. Right-click the button to keep its flyout open.

## Settings

- **Bars** lists your bars. **Edit** opens one:
  - **Contents** names the bar and lists its buttons, categories and your own
    items together, in bar order. The arrows move a button earlier or later.
    **Items** on a category ticks which of its items this bar shows.
    **Choose categories** adds or removes categories. Below that, drop an
    item, spell, or toy in, pick one you own, or enter an ID, link, or name.
  - **Layout** sets where the bar grows from, icon size, flyout direction,
    handle position, and nudges.
  - **Visibility** sets combat, target, group, and mount rules, with options
    for vehicles, pet battles, and fading until mouseover.
- **Categories** has an **Options** menu per category: what its button
  offers first (the best one, such as **Heals most** or **Restores most**,
  **Last used**, or **Shuffle after use**), plus settings only that category
  has. Toys also picks favourites only, favourites or all, or every owned
  toy. Each row also says which bars show the category.
- **General** shows or hides every bar, the drag handles, item tooltips, and
  hover flyouts, and sets **Handle right-click** and the flyout size.
  As in Salve, hiding the drag handles locks every bar in place.
- **Profiles** saves bar positions, visibility, categories, and manual
  entries. Use a shared active profile across the account or assign a
  profile to each character.

## Commands

| Command | What it does |
| --- | --- |
| `/sundry` | Open settings |
| `/sundry toggle` | Show or hide all bars |
| `/sundry lock`, `/sundry unlock` | Hide or show the drag handles |
| `/sundry reset settings` | Restore factory settings after confirmation |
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
  on Food. Without tooltip data, such as for uncached items, the item's use
  spell decides: “Drink” goes to Drink.
  Both checks read English text, so other client languages put drinks on
  Food until this is localised.
- Bars used or customised in older builds carry over as regular bars.
  Fresh settings start with an empty Bars page.
- Potions split into Health potions, Mana potions, and Other potions
  (rejuvenation, protection, and utility potions). The tooltip decides, or
  the English item name where there's no tooltip data.
  Flasks and Elixirs are separate categories.
- Food, drink, and buff food put whatever restores the most first, where the
  tooltip says. Prepared food goes ahead of edible cooking reagents, like
  raw fish. Otherwise, and for other categories, bag choices prefer higher
  item level, then the smaller total stack, then the lower item ID. Hearths prefers the standard Hearthstone. The Hearthstones category also
  looks for the Dalaran and Garrison Hearthstones and the Innkeeper’s
  Daughter in the Toy Box.
- The Mounts category includes bag mount items and favourite collected journal
  mounts. The Toys category's **Options** pick your favourite toys, every toy you own,
  or favourites when you have some and every toy when you don't (the
  default). Searching or filtering the Toy Box doesn't change the bar. Journal
  and Toy Box features depend on the APIs the client exposes.
- Item, spell, and toy clicks use Blizzard secure buttons. Bag changes and
  layout edits that would change those buttons apply after combat ends.

## Development

HammerCore provides settings, profiles, the minimap button, and commands.
The vendored copy is pinned in `Libs/HammerCore/VERSION`.
Run `lua5.1 tests/test_sundry.lua` and HammerCore's `check.py` and
`toc_check.py` from this checkout. See [LICENSE.txt](LICENSE.txt) for GPL v3.
