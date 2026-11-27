local addonName, ns = ...
local HC = ns.HammerCore
local ICON = "Interface\\Icons\\INV_Misc_Bag_10"

-- Bar slots are saved by number, so a new bar takes the next free number and
-- existing slots never move. Drink arrived after dev2 as slot 15.
ns.DRINK_BAR = 15
ns.COMBINED_BAR = 16
ns.maxBars = 16
ns.barNames = {
    "Potions", "Flasks", "Hearths", "Food", "Buff Food",
    "Mounts", "Toys", "Quests", "First Aid", "Utility",
    "Custom 1", "Custom 2", "Custom 3", "Custom 4", "Drink", "Combined Bar",
}
ns.starterBars = { 1, 2, 3, 4, ns.DRINK_BAR, 5 }
ns.moreBars = { 6, 7, 8, 9, 10 }
ns.customBars = { 11, 12, 13, 14 }
ns.presetBars, ns.barOrder = {}, {}
for _, list in ipairs({ ns.starterBars, ns.moreBars }) do
    for _, index in ipairs(list) do ns.presetBars[#ns.presetBars + 1] = index end
end
for _, list in ipairs({ { ns.COMBINED_BAR }, ns.presetBars, ns.customBars }) do
    for _, index in ipairs(list) do ns.barOrder[#ns.barOrder + 1] = index end
end
local kindOf = { [ns.COMBINED_BAR] = "combined" }
for _, index in ipairs(ns.starterBars) do kindOf[index] = "starter" end
for _, index in ipairs(ns.moreBars) do kindOf[index] = "preset" end
for _, index in ipairs(ns.customBars) do kindOf[index] = "custom" end

local function barDefaults(i)
    return {
        enabled = kindOf[i] == "starter", size = 36, direction = "HORIZONTAL", flyout = "AUTO",
        match = "ALL", combat = "ANY", target = "ANY", group = "ANY", mount = "ANY",
        vehicle = true, petBattle = true, mouseover = false, entries = {},
    }
end

local function defaults()
    local db = { enabled = true, locked = true, tooltips = true, hoverFlyouts = true, alternatives = 4, bars = {}, routes = {}, primaryModes = {}, primaryHistory = {} }
    for i = 1, ns.maxBars do db.bars[i] = barDefaults(i) end
    local combined = {}
    db.bars[ns.COMBINED_BAR].categories = combined
    for _, category in ipairs(ns.categories) do
        db.routes[category.key] = category.bar
        combined[category.key] = kindOf[category.bar] == "starter"
    end
    return db
end

local function initDefaults()
    if type(SundryDB) ~= "table" then SundryDB = {} end
    local db, initial = SundryDB, defaults()
    ns.db = db
    for key, value in pairs(initial) do
        if db[key] == nil then db[key] = value end
    end
    for i, values in ipairs(initial.bars) do
        db.bars[i] = db.bars[i] or {}
        for key, value in pairs(values) do
            if db.bars[i][key] == nil then db.bars[i][key] = value end
        end
    end
    for category, bar in pairs(initial.routes) do
        if db.routes[category] == nil then db.routes[category] = bar end
    end
end

function ns.InCombat()
    return InCombatLockdown and InCombatLockdown()
end

function ns.SetLocked(locked)
    ns.db.locked = locked
    if locked then ns.placing = nil end
    ns.Refresh()
end

-- Starter presets start on, the other presets start off, and custom bars
-- hold the player's own entries.
function ns.BarKind(index)
    return kindOf[index] or "custom"
end

function ns.BarLabel(index)
    return ns.db.bars[index].label or ns.barNames[index]
end

-- A custom slot counts as used once it is on, named, or holds an entry.
function ns.CustomInUse(index)
    local bar = ns.db.bars[index]
    return bar.enabled or bar.label ~= nil or #bar.entries > 0
end

function ns.NewCustomBar()
    for _, i in ipairs(ns.customBars) do
        if not ns.CustomInUse(i) then
            ns.db.bars[i].enabled = true
            ns.Refresh()
            return i
        end
    end
end

function ns.DeleteCustomBar(index)
    if ns.BarKind(index) ~= "custom" then return end
    ns.db.bars[index] = barDefaults(index)
    ns.Refresh()
end

function ns.IsBarSuppressed(index)
    return index ~= ns.COMBINED_BAR and ns.db.bars[ns.COMBINED_BAR].enabled
end

function ns.BarHasCategory(index, key)
    if index == ns.COMBINED_BAR then return ns.db.bars[index].categories[key] == true end
    return ns.db.routes[key] == index
end

function ns.BarCategories(index)
    local list = {}
    for _, category in ipairs(ns.categories) do
        if ns.BarHasCategory(index, category.key) then list[#list + 1] = category end
    end
    return list
end

-- Unlocks the handles and marks one bar as the one being placed.
function ns.PlaceBar(index)
    if ns.IsBarSuppressed(index) then return end
    ns.placing = index
    ns.db.bars[index].enabled = true
    ns.SetLocked(false)
end

function ns.NudgeBar(index, dx, dy)
    local bar = ns.db.bars[index]
    local x, y = ns.BarPosition(index)
    bar.x, bar.y = math.floor(x + dx + 0.5), math.floor(y + dy + 0.5)
    ns.Refresh()
end

function ns.ResetPosition(index)
    for i, bar in ipairs(ns.db.bars) do
        if not index or index == i then bar.x, bar.y = nil, nil end
    end
    ns.Refresh()
end

HC:Init({
    name = "Sundry",
    command = "sundry",
    savedVariable = "SundryDB",
    icon = ICON,
    db = function() return ns.db end,
    status = function()
        return ns.db.enabled and "Bars enabled" or "Bars hidden"
    end,
    diagnostics = function()
        return "Bars enabled: " .. tostring(ns.db.enabled)
            .. "\nBars locked: " .. tostring(ns.db.locked)
            .. "\nRefresh pending: " .. tostring(ns.pendingRefresh == true)
    end,
    about = {
        note = "Auto-filling utility bars for your bag items.",
    },
    resetPosition = function() ns.ResetPosition() end,
    toggle = { help = "Show or hide all bars", run = function()
        ns.db.enabled = not ns.db.enabled
        ns.Refresh()
    end },
    lock = { help = "Lock bar positions", run = function() ns.SetLocked(true) end },
    unlock = { help = "Show the drag handles", run = function() ns.SetLocked(false) end },
})

HC.Profiles:Setup({
    groups = { { key = "layout", label = "Bar layout and categories",
        keys = { "bars", "routes", "enabled", "locked", "tooltips", "hoverFlyouts", "alternatives", "primaryModes", "primaryHistory" }, default = true } },
    defaults = defaults,
    apply = function()
        initDefaults()
        ns.Refresh()
    end,
    unsafe = ns.InCombat,
})

local frame = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
    "BAG_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "TOYS_UPDATED", "NEW_MOUNT_ADDED",
    "MOUNT_JOURNAL_USABILITY_CHANGED", "SPELLS_CHANGED", "UNIT_SPELLCAST_SUCCEEDED",
}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
        frame:RegisterEvent(event)
    end
end
frame:SetScript("OnEvent", function(self, event, arg, detail, spellID)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        initDefaults()
        HC.Profiles:Ready()
        initDefaults()
        HC:Start()
        self:UnregisterEvent(event)
    elseif ns.db then
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if ns.Plain(arg) == "player" then ns.ConfirmSpellUse(ns.Plain(spellID)) end
        elseif event == "BAG_UPDATE_COOLDOWN" then
            ns.UpdateButtonDetails()
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            if ns.waitingItems[arg] then
                ns.waitingItems[arg] = nil
                if detail then ns.QueueRefresh() end
            end
        elseif event ~= "PLAYER_REGEN_ENABLED" or ns.pendingRefresh then
            if event == "BAG_UPDATE_DELAYED" then ns.ConfirmConsumedItems() end
            ns.QueueRefresh()
        end
    end
end)
