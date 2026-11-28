# Changelog

All notable changes to Barforge are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and Barforge uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Five independently movable starter bars for Potions, Flasks, Hearths, Food,
  and Buff Food, plus optional Mounts, Toys, Quests, First Aid, and Utility bars.
- Automatic categories and right-click alternatives, plus custom bars for
  items, spells, and toys.
- Shared and per-character profiles with per-bar visibility rules.
- Per-category Remember last used and Shuffle on use options.
- A Drink starter bar. Mana drinks move off Food; food that also restores
  mana stays put.
- Hovering a category button shows its other choices. Right-click still
  keeps them open.
- Dragging a handle shows where the bar's buttons will land.

### Changed

- Settings now open on a **Bars** list with on/off switches, **New custom
  bar**, and **Place** for each bar.
- One **Edit bar** page covers a bar's contents, layout, and visibility, with
  a plain summary of when it shows. Click a bar's handle to open it there.
- Custom bars take drops, a picker of things you own, IDs, links, or names,
  and their buttons can be reordered.
- Handles have their own Barforge colours, and the bar being placed shows its
  footprint even while empty. Layout adds nudge buttons.
- Hide the original icons during a drag so only the preview follows the handle.
- Add Combined Bar with an independent list of categories and its own layout.
- Let Combined Bar run alongside dedicated and custom bars.
- Start with player-created bars and give each a gold handle with a right-click menu.
- Assign categories to any number of bars and choose each bar's icon size in Layout.
- Put an Assign categories button directly below Bar name.
- Choose which end each bar grows from and layer its buttons above action bars.
- Show item counts on main buttons and flyouts, including single items.
- Prefer smaller stacks at the same item level and put edible reagents in Food or Drink.
- Remove or restore individual category items on each bar under Categories → Items.
- Add None to category assignments to clear a category from all bars.
