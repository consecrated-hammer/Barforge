local addonName, ns = ...
local HC = ns.HammerCore
local ICON = "Interface\\Icons\\INV_Misc_Bag_10"

ns.presetCount = 10
ns.maxBars = 14
ns.barNames = {
    "Potions", "Flasks", "Hearths", "Food", "Buff Food",
    "Mounts", "Toys", "Quests", "First Aid", "Utility",
    "Custom 1", "Custom 2", "Custom 3", "Custom 4",
}

local function defaults()
    local db = { enabled = true, locked = true, tooltips = true, alternatives = 4, bars = {}, routes = {}, primaryModes = {}, primaryHistory = {} }
    for i = 1, ns.maxBars do
        db.bars[i] = {
            enabled = i <= 5, size = 36, direction = "HORIZONTAL", flyout = "AUTO",
            match = "ALL", combat = "ANY", target = "ANY", group = "ANY", mount = "ANY",
            vehicle = true, petBattle = true, mouseover = false, entries = {},
        }
    end
    for _, category in ipairs(ns.categories) do db.routes[category.key] = category.bar end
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
        keys = { "bars", "routes", "enabled", "locked", "tooltips", "alternatives", "primaryModes", "primaryHistory" }, default = true } },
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
