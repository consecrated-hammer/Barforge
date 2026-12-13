local _, ns = ...

-- Barforge's colours and category icons.
local Look = {}
ns.Look = Look
local Theme = ns.HammerCore.Theme

local ACTION_FRAME = "UI-HUD-ActionBar-IconFrame"
local HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
local masqueGroups = {}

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

function Look.Masque()
    return LibStub and LibStub("Masque", true)
end

local function masqueGroup(index)
    local masque = Look.Masque()
    if not masque then return end
    local name = ns.BarLabel(index)
    local record = masqueGroups[index]
    if not record then
        local group = masque:Group("Barforge", name, "bar-" .. index)
        record = { group = group, name = name }
        masqueGroups[index] = record
    elseif record.name ~= name and record.group.SetName then
        record.group:SetName(name)
        record.name = name
    end
    return record.group
end

local function masqueArt(button)
    -- Masque can create its own textures. Keep all of them on one art frame
    -- so turning it off can hide the entire skin without touching the action.
    local highlight = button:GetObjectType() == "Button"
    local art = CreateFrame(highlight and "Button" or "Frame", nil, button)
    art:SetAllPoints()
    art:SetFrameLevel(button:GetFrameLevel())
    art:EnableMouse(false)
    local icon = Look.ButtonIcon(art)
    icon:ClearAllPoints()
    icon:SetAllPoints()
    local regions = { Icon = icon, Normal = art:CreateTexture(nil, "ARTWORK") }
    local originalHighlight
    if highlight then
        originalHighlight = button:GetHighlightTexture()
        art:SetHighlightTexture(HIGHLIGHT, "ADD")
        regions.Highlight = art:GetHighlightTexture()
        button:HookScript("OnEnter", function() art:LockHighlight() end)
        button:HookScript("OnLeave", function() art:UnlockHighlight() end)
    end
    if button.cooldown then
        local cooldown = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
        cooldown:SetAllPoints(icon)
        cooldown:EnableMouse(false)
        regions.Cooldown = cooldown
    end
    local skin = { frame = art, regions = regions, icon = button.icon, cooldown = button.cooldown,
        highlight = originalHighlight }
    button.masque = skin
    return skin
end

local function cannotChangeSkin(button)
    return button.barIndex and ns.InCombat()
end

function Look.ClearMasque(button)
    local skin = button.masque
    if not (skin and skin.group) or cannotChangeSkin(button) then return end
    skin.group:RemoveButton(skin.frame)
    skin.group, skin.size = nil, nil
    skin.frame:Hide()
    button.icon, button.cooldown = skin.icon, skin.cooldown
    button.icon:Show()
    if button.cooldown then button.cooldown:Show() end
    if skin.highlight then skin.highlight:SetAlpha(1) end
    button.outlineStyle = nil
end

function Look.StyleButton(button, style, barIndex)
    style = style or "BARFORGE"
    local skin = button.masque
    if style == "MASQUE" and barIndex and not cannotChangeSkin(button) then
        local group = masqueGroup(barIndex)
        if group then
            if skin and skin.group ~= group then Look.ClearMasque(button) end
            skin = skin or masqueArt(button)
            local size = ns.db.bars[barIndex].size
            if not skin.group then
                if button.actionFrame then button.actionFrame:Hide() end
                button:SetBackdrop(nil)
                skin.icon:Hide()
                if skin.cooldown then skin.cooldown:Hide() end
                if skin.highlight then skin.highlight:SetAlpha(0) end
                button.icon, button.cooldown = skin.regions.Icon, skin.regions.Cooldown
                skin.frame:Show()
                group:AddButton(skin.frame, skin.regions, nil, true)
                skin.group = group
            elseif size ~= skin.size then
                group:ReSkin(skin.frame)
            end
            skin.size, button.outlineStyle = size, style
            return
        end
    end
    if skin and skin.group and cannotChangeSkin(button) then return end
    Look.ClearMasque(button)
    if style == "MASQUE" then style = "BARFORGE" end
    if button.outlineStyle == style then return end
    button.outlineStyle = style
    local inset = 1
    if button.actionFrame then button.actionFrame:Hide() end
    if style == "BLIZZARD" then
        inset = 2
        local getAtlas = C_Texture and C_Texture.GetAtlasInfo or GetAtlasInfo
        if getAtlas and getAtlas(ACTION_FRAME) then
            Theme.Surface(button, "field")
            if not button.actionFrame then
                button.actionFrame = button:CreateTexture(nil, "OVERLAY")
                button.actionFrame:SetAllPoints()
                button.actionFrame:SetAtlas(ACTION_FRAME)
            end
            button.actionFrame:Show()
        else
            button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 6 })
            button:SetBackdropColor(Theme.Unpack("field"))
            button:SetBackdropBorderColor(0.72, 0.69, 0.62, 1)
        end
    elseif style == "NONE" then
        inset = 0
        Theme.Surface(button, "field")
    else
        Theme.Surface(button, "field", "edge")
    end
    button.icon:ClearAllPoints()
    button.icon:SetPoint("TOPLEFT", inset, -inset)
    button.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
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
