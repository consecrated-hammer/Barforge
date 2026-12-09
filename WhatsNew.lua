local _, ns = ...

-- Highlights for HammerCore's What's new page, newest first. Every
-- CurseForge release gets an entry, fixes included; HammerCore's
-- tools/whatsnew_check.py fails the release without one. A `page` adds a
-- link to that settings page.
ns.WHATS_NEW = {
    { version = "1.2.0", date = "2026-12-09", items = {
        { title = "A head start for your bars", text = "The welcome screen offers Healing and Supplies, one bar with everything, or a blank slate. Run /barforge setup any time to add starter bars.",
            page = "Bars" },
        { title = "One button, many bottles", text = "Add Potions for one flyout with health, mana and other potions. On Forever it's labelled Potions (shared cooldown). Choose which types to show in its gear menu.",
            page = "Categories" },
    } },
    { version = "1.1.1", date = "2026-12-06", items = {
        { title = "More ways home", text = "Hearthstones now include the class teleports you know: Teleport: Moonglade, Dreamwalk, Astral Recall, Death Gate and Zen Pilgrimage.",
            page = "Categories" },
    } },
    { version = "1.1.0", date = "2026-12-05", items = {
        { title = "Edit mode", text = "While settings is open, drag any bar from anywhere on it, even ones your rules are hiding. Click a bar to edit it, right-click for its menu.",
            page = "Visibility" },
        { title = "Gone fishing", text = "Professions now has a Fishing button. With no rod equipped, the first click puts on your best pole and the next one casts.",
            page = "Categories" },
        { title = "Gear menus", text = "Each category's options now live behind a gear beside its Bars button, Fishing auto-equip included.",
            page = "Categories" },
    } },
    { version = "1.0.0", date = "2026-11-29", items = {
        { title = "Hello, Barforge", text = "Bars that fill themselves from your bags, spellbook, mounts and toys. Pick the categories and Barforge keeps up as you loot, eat and drink.",
            page = "Bars" },
        { title = "Best one first", text = "Each category shows one button with your best option, like the food that heals the most. Hover it for the rest, or right-click to keep them open.",
            page = "Categories" },
        { title = "As many bars as you like", text = "Each bar gets its own spot, size, layout and rules for when it shows. Add your own items, spells and toys too.",
            page = "Bars" },
        { title = "Live preview", text = "A preview window sits next to settings and works like the real bar, flyouts and all, so you can see what you're building." },
    } },
}
