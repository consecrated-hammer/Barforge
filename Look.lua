local _, ns = ...

-- Barforge's colours and category icons.
local Look = {}
ns.Look = Look
local Theme = ns.HammerCore.Theme

function Look.ButtonIcon(button)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    return icon
end

function Look.GhostButton(parent)
    local button = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    button:EnableMouse(false)
    button.icon = Look.ButtonIcon(button)
    return button
end

local Masque = ns.HammerCore.Masque

function Look.ClearMasque(button)
    if Masque.Clear(button, button.barIndex ~= nil) then button.outlineStyle = nil end
end

-- Barforge's own edge is the shared outline's default.
function Look.StyleButton(button, style, barIndex)
    if button.barIndex and ns.InCombat() then return end
    if style == nil or style == "BARFORGE" then style = "DEFAULT" end
    local bar = barIndex and ns.db.bars[barIndex]
    local drawn = Masque.Outline(button, style, { id = bar and "bar-" .. barIndex, name = bar and ns.BarLabel(barIndex),
        size = bar and bar.size, secure = button.barIndex ~= nil })
    button.outlineStyle = drawn == "DEFAULT" and "BARFORGE" or drawn
end

Look.colours = {
    barforge = { 0.40, 0.80, 0.72, 1 },
    barforgeHover = { 0.58, 0.92, 0.84, 1 },
    handleGold = { 0.58, 0.43, 0.22, 0.96 },
    handleGoldHover = { 1, 0.82, 0.26, 1 },
    handleEdge = { 0.08, 0.06, 0.03, 1 },
    ghost = { 0.40, 0.80, 0.72, 0.14 },
    off = { 0.43, 0.41, 0.38, 1 },
}

local ICON = "Interface\\Icons\\"
Look.barIcon = ICON .. "INV_Misc_Bag_08"

Look.categoryIcons = {
    healthPotions = ICON .. "INV_Potion_51", manaPotions = ICON .. "INV_Potion_76",
    potions = ICON .. "INV_Potion_25", combinedPotions = ICON .. "INV_Potion_54", stones = ICON .. "INV_Stone_04",
    flasks = ICON .. "INV_Potion_62", elixirs = ICON .. "INV_Potion_32", hearth = ICON .. "INV_Misc_Rune_01",
    food = ICON .. "INV_Misc_Food_15", drink = ICON .. "INV_Drink_05", buffFood = ICON .. "Spell_Misc_Food",
    mounts = ICON .. "Ability_Mount_RidingHorse", outfits = ICON .. "INV_Chest_Cloth_04",
    toys = ICON .. "INV_Misc_Spyglass_03",
    professions = ICON .. "Trade_BlackSmithing",
    classBuffs = ICON .. "Spell_Holy_WordFortitude",
    resurrection = ICON .. "Spell_Holy_Resurrection",
    quest = ICON .. "INV_Misc_Note_06", bandages = ICON .. "INV_Misc_Bandage_15",
    scrolls = ICON .. "INV_Scroll_03", enhancements = ICON .. "INV_Stone_SharpeningStone_01",
    utility = ICON .. "INV_Misc_Gear_01",
}

function Look.Unpack(name)
    return unpack(Look.colours[name] or Look.colours.barforge)
end

function Look.BarIcon(index)
    local bar = ns.db and ns.db.bars[index]
    local first = bar and bar.entries[1]
    local entry = first and ns.CustomEntry(first)
    if entry and entry.icon then return entry.icon end
    local category = bar and ns.BarCategories(index)[1]
    return category and Look.categoryIcons[category.key] or Look.barIcon
end
