local _, ns = ...

-- Highlights for HammerCore's What's new page, newest first. Every
-- CurseForge release gets an entry, fixes included; HammerCore's
-- tools/whatsnew_check.py fails the release without one. A `page` adds a
-- link to that settings page.
ns.WHATS_NEW = {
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
