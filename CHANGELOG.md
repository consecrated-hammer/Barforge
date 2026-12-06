# Changelog

All notable changes to Barforge are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and Barforge uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Starter bars.** New players get a welcome window with a head start:
  Healing (potions and healthstones) and Supplies (food, drink, flasks,
  hearthstones, mounts, toys and the rest), one bar with everything, or
  empty if you'd rather build your own. Settings then opens so you can drag
  them where you like. It only asks once, and never if you've already got
  bars. Fancy a second helping? `/barforge setup` or **Run setup again** on
  Visibility adds your pick next to what you've got.

## [1.1.1] - 2026-12-06

More ways home.

### Added

- Hearthstones now include class teleports you know: Teleport: Moonglade,
  Dreamwalk, Astral Recall, Death Gate and Zen Pilgrimage.

## [1.1.0] - 2026-12-05

Moving house is easier now, and there's a fishing trip.

### Added

- **Edit mode.** While settings is open every bar gets a teal overlay you can
  drag from anywhere, handle or not, even bars your visibility rules are
  hiding. Click a bar to edit it or right-click for its menu. Combat ends it
  and it comes back afterwards. Turn it off under **Visibility > Move bars
  while settings is open**.
- **Fishing.** Professions now shows Fishing, plus any fishing poles in your
  bags. With no rod equipped, the first click puts on your best usable pole
  and the next one casts. Prefer to swap yourself? Turn off **Auto-equip
  fishing pole** in the Professions gear menu.

### Changed

- Each category's options moved into a gear menu beside its **Bars** button.

## [1.0.0] - 2026-11-29

First release. Barforge makes bars that fill themselves from your bags,
spellbook, mount journal and Toy Box.

### Added

- As many bars as you like, each with its own position, size, layout, drag
  handle, flyout settings and rules for when it shows.
- Categories for food, drink, buff food, health, mana and other potions,
  healthstones, flasks, elixirs, bandages, scrolls, quest items, item
  enhancements, hearthstones, mounts, toys, profession spells and other usable
  items.
- One button per category with the best option first, or the last one you
  used, or a shuffle. Hover a button for the alternatives, or right-click to
  keep them open.
- Your own items, spells and toys on any bar, and a per-bar list of items to
  hide.
- Per-category options, such as favourite toys only.
- A live preview window, docked to settings, that works like the real bar.
- Shared or per-character profiles.
- `/barforge` and `/bf` open settings.
