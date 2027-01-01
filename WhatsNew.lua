local _, ns = ...

-- Highlights for HammerCore's What's new page, newest first. Every
-- CurseForge release gets an entry, fixes included; HammerCore's
-- tools/whatsnew_check.py fails the release without one. A `page` adds a
-- link to that settings page.
ns.WHATS_NEW = {
    { version = "1.7.0", date = "2027-01-01", items = {
        { title = "Flyout rows", text = "Share a flyout's choices between rows, such as 10 choices in 2 rows of 5. Set it under Bars, Buttons.", kind = "new", page = "Bars" },
        { title = "Show and hide anywhere", text = "Show or hide a bar in dungeons, raids, Mythic+, housing and plenty more, all from one list under Bars, Visibility.", kind = "new", page = "Bars", client = "retail" },
        { title = "Show and hide anywhere", text = "Show or hide a bar in dungeons, raids, battlegrounds, inns and plenty more, all from one list under Bars, Visibility.", kind = "new", page = "Bars", client = "forever" },
        { title = "Theme gallery", text = "Pick your theme from pictures on the new Themes page, or have a random one from just one group.", kind = "improved" },
    } },
    { version = "1.6.0", date = "2026-12-31", items = {
        { title = "Fresh from the forge", text = "Barforge's settings come in twelve themes, from leafy Ivy to gnomish Cog. Pick one from Theme at the bottom of the window, or go Random for a new look every time. Your bars keep their own button styles.", kind = "new" },
        { title = "Home colours", text = "Your window starts in your race's own theme, such as Moonwell for night elves or Zephyr for Skyborne. Any theme you pick replaces it.", client = "forever", kind = "new" },
        { title = "Fashionably late for Winter Veil", text = "Settings dress up in snow until 2 January, then your own theme comes back by itself. Bah humbug? Turn off Seasonal themes on Visibility.", kind = "new", page = "Visibility" },
    } },
    { version = "1.5.0", date = "2026-12-28", items = {
        { title = "Soft launch", text = "Six new button styles, from rounded and soft to big and bold. Each bar can wear its own, so your potions can be soft while your bombs are bold.", kind = "new", page = "Bars" },
        { title = "Meet the family", text = "Everything else from the same forge, on one page. Point at a card to flip it over, click it for the CurseForge link.", kind = "new", page = "More addons" },
        { title = "Harder homework", text = "The lore quiz now has 2,320 questions, with new categories for holidays, mounts, pets, professions, dragons and more.", kind = "improved" },
    } },
    { version = "1.4.3", date = "2026-12-25", items = {
        { title = "Fluent in healthstone", text = "Healthstones, poisons and more bandages, scrolls and elixirs now land in the right category in every language.", kind = "fix", page = "Categories" },
        { title = "Strongest first, everywhere", text = "Potions and food sort by how much they restore, whatever language you play in.", kind = "fix" },
    } },
    { version = "1.4.2", date = "2026-12-23", items = {
        { title = "Bars up to code", text = "Barforge is ready for Retail 12.1.7, so WoW stops calling it out of date. Same bars, fresher paperwork.", client = "retail", kind = "improved" },
    } },
    { version = "1.4.1", date = "2026-12-22", items = {
        { title = "Grab it anywhere", text = "Hold Shift and left-drag any button to move its whole bar. Set Display level under Bars, Layout to tuck a bar behind Blizzard windows or bring it forward.", page = "Bars" },
        { title = "Find the knob you want", text = "Visibility has presets and opacity controls. Buttons has cooldown shading, countdowns and item count text. The related controls now sit together.", page = "Bars" },
        { title = "Choices that know which way to go", text = "Rows of choices follow Flyout direction. Leave it on Automatic and they still follow Grow from.", page = "Bars" },
        { title = "Every way home", text = "On Retail, hearthstone toys now live with your other Hearthstones. Same cooldown, many more outfits.", page = "Categories" },
    } },
    { version = "1.4.0", date = "2026-12-20", items = {
        { title = "Buff up", text = "The new Class buffs category lists the buffs your class keeps up, from Arcane Intellect and Fortitude to blessings, aspects, shields and weapon imbues, at the highest rank you know. Your raid will thank you. Probably.", page = "Categories" },
        { title = "Back on your feet", text = "Resurrection gathers your resurrection spells, combat ones included, then soulstones, smelling salts and jumper cables. Both new categories have presets for new bars.", page = "Categories" },
        { title = "Potions and food in every language", text = "Health potions, Mana potions and Buff Food now fill up whatever language you play in. Sharpening stones and Oil of... oils land in Item enhancements too." },
        { title = "Lay it all out", text = "A category or subgroup can show its choices as a row on the bar instead of a flyout. Pick Show as in its Items menu on Bars, Contents.", page = "Bars" },
        { title = "Elbow room and fading", text = "Set the gap between buttons under Bars, Layout, and how faint a faded bar gets under Bars, Visibility.", page = "Bars" },
        { title = "Only what this character has", text = "Custom buttons for items, spells or mounts this character doesn't have stay off the bar. Turn off Hide missing items under Bars, Buttons to show them." },
    } },
    { version = "1.3.3", date = "2026-12-13", items = {
        { title = "Skins that survive a reload", text = "Masque skins keep their shape after /reload. Before, a skin could shrink and wander off its button, which is not the look anyone picked in /msq.", page = "Bars" },
    } },
    { version = "1.3.2", date = "2026-12-13", items = {
        { title = "Dress up your bars", text = "Barforge now supports Masque. With Masque enabled, go to Bars → Buttons → Button outline and choose Masque, then use /msq to pick a skin for each bar. The bar, its flyouts, and its preview all match.", page = "Bars" },
    } },
    { version = "1.3.1", date = "2026-12-12", items = {
        { title = "Either click works", text = "Left- and right-click use the button by default. Set them separately under Bars → Buttons. Shift-right-click pins a flyout, or plain right-click if you turn right-click use off.", page = "Bars" },
        { title = "Mounts from the journal", text = "Mount buttons now summon through the Mount Journal, including mounts you already put in subgroups." },
        { title = "Give that outfit a moment", text = "Outfit buttons show a shared three-second cooldown sweep after a swap. Spells also show their game-reported cooldowns." },
    } },
    { version = "1.3.0", date = "2026-12-10", items = {
        { title = "A wizard for new bars", text = "Add bar now walks you through each step, starting from a ready-made set if you like. The things worth clicking glow until you do. Turn it off on Visibility.",
            page = "Bars" },
        { title = "Subgroups", text = "Put several of your own buttons on one button with a flyout. Use a button's Subgroup menu or New subgroup on Contents.",
            page = "Bars" },
        { title = "Room for everything", text = "Flyouts hold up to 60 choices and wrap to stay on screen. Mounts and saved transmog outfits can go on bars too." },
        { title = "Edit Mode peeks inside", text = "While settings is open, hover an icon to see its tooltip and flyout." },
    } },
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
        { title = "Best one first", text = "Each category shows one button with your best option, like the food that heals the most. Hover it for the rest.",
            page = "Categories" },
        { title = "As many bars as you like", text = "Each bar gets its own spot, size, layout and rules for when it shows. Add your own items, spells and toys too.",
            page = "Bars" },
        { title = "Live preview", text = "A preview window sits next to settings and works like the real bar, flyouts and all, so you can see what you're building." },
    } },
}
