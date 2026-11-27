local _, ns = ...

-- Sundry's own colours sit on top of the shared HammerCore settings theme.
-- Verdigris marks Sundry's on-screen handles and the bar being edited; each
-- bar kind has its own tag colour so starter, preset and custom bars read
-- apart at a glance. Icons use old paths so Retail and Forever both have them.

local Look = {}
ns.Look = Look

Look.colours = {
    sundry = { 0.40, 0.80, 0.72, 1 },
    sundryHover = { 0.58, 0.92, 0.84, 1 },
    handle = { 0.11, 0.25, 0.23, 0.96 },
    handleIdle = { 0.09, 0.14, 0.13, 0.90 },
    handleEdge = { 0.27, 0.55, 0.50, 1 },
    ghost = { 0.40, 0.80, 0.72, 0.14 },
    ghostIdle = { 0.40, 0.80, 0.72, 0.06 },
    combined = { 0.45, 0.71, 0.94, 1 },
    starter = { 0.40, 0.80, 0.72, 1 },
    preset = { 0.69, 0.60, 0.93, 1 },
    custom = { 0.93, 0.62, 0.40, 1 },
    off = { 0.43, 0.41, 0.38, 1 },
}

Look.kinds = {
    combined = { label = "Combined", note = "Shows your chosen categories on one bar." },
    starter = { label = "Starter", note = "Fills itself from your bags." },
    preset = { label = "Preset", note = "Fills itself from your bags and collections." },
    custom = { label = "Custom", note = "Holds the items, spells and toys you choose." },
}

local ICON = "Interface\\Icons\\"
Look.barIcons = {
    ICON .. "INV_Potion_51", ICON .. "INV_Potion_62", ICON .. "INV_Misc_Rune_01",
    ICON .. "INV_Misc_Food_15", ICON .. "Spell_Misc_Food", ICON .. "Ability_Mount_RidingHorse",
    ICON .. "INV_Misc_Spyglass_03", ICON .. "INV_Misc_Note_06", ICON .. "INV_Misc_Bandage_15",
    ICON .. "INV_Misc_Gear_01", nil, nil, nil, nil, ICON .. "INV_Drink_05", ICON .. "INV_Misc_Bag_10",
}
Look.customIcon = ICON .. "INV_Misc_Bag_08"

Look.categoryIcons = {
    potions = ICON .. "INV_Potion_51", stones = ICON .. "INV_Stone_04",
    flasks = ICON .. "INV_Potion_62", hearth = ICON .. "INV_Misc_Rune_01",
    food = ICON .. "INV_Misc_Food_15", drink = ICON .. "INV_Drink_05", buffFood = ICON .. "Spell_Misc_Food",
    mounts = ICON .. "Ability_Mount_RidingHorse", toys = ICON .. "INV_Misc_Spyglass_03",
    quest = ICON .. "INV_Misc_Note_06", bandages = ICON .. "INV_Misc_Bandage_15",
    scrolls = ICON .. "INV_Scroll_03", enhancements = ICON .. "INV_Stone_SharpeningStone_01",
    utility = ICON .. "INV_Misc_Gear_01",
}

function Look.Unpack(name)
    return unpack(Look.colours[name] or Look.colours.sundry)
end

function Look.Hex(name)
    local r, g, b = Look.Unpack(name)
    return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- A custom bar shows its first entry's icon, so the list matches the screen.
function Look.BarIcon(index)
    if ns.BarKind(index) ~= "custom" then return Look.barIcons[index] end
    local first = ns.db and ns.db.bars[index].entries[1]
    local entry = first and ns.CustomEntry(first)
    return entry and entry.icon or Look.customIcon
end
