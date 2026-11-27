local _, ns = ...
local HC = ns.HammerCore
local UI = HC.UI

local directions, directionLabels = { "HORIZONTAL", "VERTICAL" }, { "Horizontal", "Vertical" }
local flyouts, flyoutLabels = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" }, { "Automatic", "Up", "Down", "Left", "Right" }
local kinds = { item = true, spell = true, toy = true }

local function setting(index, key)
    return function() return ns.db.bars[index][key] end, function(value)
        ns.db.bars[index][key] = value
        ns.Refresh()
    end
end

local function addEntry(index, kind, id)
    local bar = ns.db.bars[index]
    for _, entry in ipairs(bar.entries) do
        if entry.kind == kind and entry.id == id then
            HC.Print("That entry is already on this bar.")
            return false
        end
    end
    if #bar.entries >= 12 then
        HC.Print("This custom bar is full.")
        return false
    end
    bar.entries[#bar.entries + 1] = { kind = kind, id = id }
    bar.enabled = true
    ns.Refresh()
    return true
end

local function entryName(entry)
    local id, kind = entry.id, entry.kind
    local name
    if kind == "spell" then
        local getter = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        if getter then name = getter(id) end
    elseif kind == "toy" then
        if C_ToyBox and C_ToyBox.GetToyInfo then
            local _, toyName = C_ToyBox.GetToyInfo(id)
            name = toyName
        end
    else
        local getter = C_Item and C_Item.GetItemNameByID or GetItemInfo
        if getter then name = getter(id) end
    end
    return ns.Plain(name) or (kind .. ":" .. id)
end

local function customControls(panel, y, index)
    local selected, draft = 0, ""
    local function entries() return ns.db.bars[index].entries end
    local function options()
        local values, labels = { 0 }, { "Select an entry" }
        for i, entry in ipairs(entries()) do
            values[#values + 1], labels[#labels + 1] = i, entryName(entry)
        end
        return values, labels
    end
    local function repaint()
        HC.Profiles.RefreshSettings()
    end

    local box
    _, y = UI.Header(panel, "Entries", y)
    _, y, box = UI.TextInput(panel, "Add by ID", "Type item:123, spell:123, or toy:123 and click Add entry. You can also drop a bag item here.", y,
        function() return draft end, function(value) draft = value end)
    box:SetScript("OnReceiveDrag", function()
        if not GetCursorInfo then return end
        local kind, id, _, spellID = GetCursorInfo()
        if kind == "spell" then id = spellID end
        if kinds[kind] and type(id) == "number" and addEntry(index, kind, id) then
            if ClearCursor then ClearCursor() end
            repaint()
        end
    end)
    _, y = UI.ActionButton(panel, y, "Add entry", function()
        local kind, id = (box:GetText() or ""):lower():match("^%s*(%a+):(%d+)%s*$")
        id = tonumber(id)
        if not (kinds[kind] and id and id > 0 and id <= 2147483647) then
            return HC.Print("Enter item:123, spell:123, or toy:123.")
        end
        if addEntry(index, kind, id) then
            draft = ""
            box:SetText("")
            repaint()
        end
    end, "Add an item, spell, or toy to the bar.")
    _, y = UI.DynamicDropdown(panel, "Entry to remove", "Select an entry already on this bar.", y, options,
        function() return selected end, function(value) selected = value end)
    _, y = UI.ActionButton(panel, y, "Remove entry", function()
        if not entries()[selected] then return end
        table.remove(entries(), selected)
        selected = 0
        ns.Refresh()
        repaint()
    end, "Remove the selected entry from this bar.")
    return y
end

local function buildBar(index, panel, y)
    local get, set = setting(index, "enabled")
    _, y = UI.Check(panel, "Enable bar", "Show this bar when it has entries and matches its visibility settings.", y, get, set)
    if index > ns.presetCount then
        _, y = UI.TextInput(panel, "Bar name", "The name shown on the drag handle.", y,
            function() return ns.db.bars[index].label or "" end, function(value)
                local name = value:match("^%s*(.-)%s*$"):sub(1, 24)
                ns.db.bars[index].label = name ~= "" and name or nil
                ns.Refresh()
            end)
        y = customControls(panel, y, index)
    end

    _, y = UI.Header(panel, "Layout", y)
    get, set = setting(index, "direction")
    _, y = UI.Dropdown(panel, "Direction", nil, y, directions, directionLabels, get, set)
    get, set = setting(index, "size")
    _, y = UI.Slider(panel, "Icon size", "Change this bar's button size.", y, 24, 56, 2, get, set)
    if index <= ns.presetCount then
        get, set = setting(index, "flyout")
        _, y = UI.Dropdown(panel, "Flyout direction", "Choose where right-click alternatives open.", y, flyouts, flyoutLabels, get, set)
    end
    _, y = UI.ActionButton(panel, y, "Reset position", function() ns.ResetPosition(index) end, "Move this bar to its starting position.")

    _, y = UI.Header(panel, "Visibility", y)
    get, set = setting(index, "match")
    _, y = UI.Dropdown(panel, "Match conditions", "Require every selected condition or show when any matches.", y,
        { "ALL", "ANY" }, { "All", "Any" }, get, set)
    for _, option in ipairs(ns.visibilityOptions) do
        get, set = setting(index, option.key)
        _, y = UI.Dropdown(panel, option.label, "Choose when this bar is shown.", y, option.values, option.labels, get, set)
    end
    get, set = setting(index, "vehicle")
    _, y = UI.Check(panel, "Hide in vehicles", "Hide this bar when the vehicle action bar is active.", y, get, set)
    if not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
        get, set = setting(index, "petBattle")
        _, y = UI.Check(panel, "Hide in pet battles", "Hide this bar while a pet battle is in progress.", y, get, set)
    end
    get, set = setting(index, "mouseover")
    _, y = UI.Check(panel, "Fade until mouseover", "Keep this bar faint until the pointer is over the bar or its flyout.", y, get, set)
    return y
end

local function addBarPage(name, description, first, last, icon)
    local tabs = {}
    for i = first, last do
        local index = i
        tabs[#tabs + 1] = { name = ns.barNames[index], build = function(panel, y) return buildBar(index, panel, y) end }
    end
    HC.Settings:NewPage({ name = name, description = description, tabs = tabs, columns = 1, icon = icon })
end

addBarPage("Starter Bars", "Position and configure the five starter bars.", 1, 5, "Interface\\Icons\\INV_Potion_51")
addBarPage("More Bars", "Enable additional presets and choose when they show.", 6, 10, "Interface\\Icons\\Ability_Mount_RidingHorse")
addBarPage("Custom Bars", "Make bars with your own items, spells, and toys.", 11, 14, "Interface\\Icons\\INV_Misc_Bag_10")

local function buildPlacement(panel, y)
    local values, labels = { 0 }, { "Off" }
    for i = 1, ns.presetCount do
        values[#values + 1], labels[#labels + 1] = i, ns.barNames[i]
    end
    _, y = UI.Header(panel, "Category placement", y)
    for _, category in ipairs(ns.categories) do
        local key = category.key
        _, y = UI.Dropdown(panel, category.label, "Pick a bar, or turn this category off. Enable the destination bar to show its categories.", y,
            values, labels, function() return ns.db.routes[key] end, function(value)
                ns.db.routes[key] = value
                ns.Refresh()
            end)
    end
    return y
end

local function buildPrimaryChoices(panel, y)
    local values = { "PRIORITY", "LAST", "SHUFFLE" }
    local labels = { "Default priority", "Remember last used", "Shuffle on use" }
    _, y = UI.Header(panel, "Primary choice", y)
    for _, category in ipairs(ns.categories) do
        local key = category.key
        _, y = UI.Dropdown(panel, category.label, "Remember the last confirmed use, or pick a different choice after each use. Changes wait until combat ends.", y,
            values, labels, function() return ns.db.primaryModes[key] or "PRIORITY" end, function(value)
                if value ~= ns.db.primaryModes[key] then ns.db.primaryHistory[key] = nil end
                ns.db.primaryModes[key] = value
                ns.Refresh()
            end)
    end
    return y
end

HC.Settings:NewPage({ name = "Categories", description = "Place categories and choose what each button shows first.", columns = 1,
    icon = "Interface\\Icons\\INV_Misc_Key_03",
    tabs = { { name = "Placement", build = buildPlacement }, { name = "Primary choice", build = buildPrimaryChoices } } })

HC.spec.visibility = function(panel, y)
    _, y = UI.Header(panel, "All bars", y)
    _, y = UI.Check(panel, "Show bars", "Show or hide every Sundry bar.", y,
        function() return ns.db.enabled end, function(value) ns.db.enabled = value; ns.Refresh() end)
    _, y = UI.Check(panel, "Show drag handles", "Unlock bars and drag each named handle to a spot on your screen.", y,
        function() return not ns.db.locked end, function(value) ns.SetLocked(not value) end)
    _, y = UI.Check(panel, "Show item tooltips", "Show Blizzard tooltips when you hover over a bar button.", y,
        function() return ns.db.tooltips end, function(value) ns.db.tooltips = value end)
    _, y = UI.Slider(panel, "Flyout choices", "How many alternatives to show when you right-click a category.", y, 1, 8, 1,
        function() return ns.db.alternatives end, function(value) ns.db.alternatives = value; ns.Refresh() end)
    return y
end

HC.Profiles:NewPage({ extra = function(panel, y)
    _, y = UI.Text(panel, "Profiles save bar positions, visibility, categories, and custom entries.", y, "muted")
    return y
end })
