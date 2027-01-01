local addonName, ns = ...
local HC = ns.HammerCore
local ICON = "Interface\\Icons\\INV_Misc_Bag_10"

ns.maxBars = 16
ns.maxFlyoutChoices = 60
ns.maxEntries = ns.maxFlyoutChoices + 1
ns.maxFlyoutRows = 6
ns.maxManualFlyouts = 12
local legacyNames = {
    "Potions", "Flasks", "Hearths", "Food", "Buff Food",
    "Mounts", "Toys", "Quests", "First Aid", "Utility",
    "Custom 1", "Custom 2", "Custom 3", "Custom 4", "Drink", "Combined Bar",
}
local legacyStarter = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [15] = true }

local function barDefaults()
    return {
        created = false, enabled = true, locked = false, size = 42, direction = "RIGHT", flyout = "AUTO",
        when = { match = "ALL", show = {}, hide = { vehicle = true, petBattle = true } }, mouseover = false, entries = {}, categories = {}, excluded = {},
        manualFlyouts = {}, expanded = {},
        splitCategories = true, handle = "START",
        showHandle = true, handleRightClick = "MENU", tooltips = true, hoverFlyouts = true, alternatives = 4, flyoutRows = 1,
        clickLeft = true, clickRight = true, hideMissing = true,
        buttonOutline = "BARFORGE", spacing = 4, fadeOpacity = 18,
    }
end

local function defaults()
    local db = { enabled = true, bars = {}, primaryModes = {}, primaryHistory = {}, toyMode = "AUTO",
        fishingAutoEquip = true, editWithSettings = true, addBarWizard = true, wizardSparkle = true, combinedPotionTypes = {} }
    for i = 1, ns.maxBars do db.bars[i] = barDefaults() end
    return db
end

local function normalizeDirection(bar)
    if bar.direction == "HORIZONTAL" then bar.direction = "RIGHT"
    elseif bar.direction == "VERTICAL" then bar.direction = "DOWN" end
end

-- Each bar once had a preset, a choice per rule and two hide switches. They
-- become ticks in bar.when that show the bar at the same times.
local legacyRules = { match = "ALL", combat = "ANY", target = "ANY", group = "ANY", mount = "ANY", vehicle = true, petBattle = true }
local ruleTicks = {
    combat = { IN = { "inCombat" }, OUT = { "outOfCombat" } },
    target = { TARGET = { "anyTarget" }, ENEMY = { "enemy" }, FRIEND = { "friend" }, NONE = { "noTarget" } },
    -- The old Party rule also matched in a raid, as WoW's own condition does.
    group = { SOLO = { "solo" }, GROUP = { "party", "raidGroup" }, PARTY = { "party", "raidGroup" }, RAID = { "raidGroup" } },
    mount = { ON = { "mounted" }, OFF = { "notMounted" } },
}
local function rulesToTicks(layout)
    for _, bar in ipairs(layout.bars or {}) do
        if type(bar) == "table" and type(bar.when) ~= "table" then
            local when = { match = bar.match == "ANY" and "ANY" or "ALL", show = {}, hide = {} }
            when.hide.vehicle = bar.vehicle ~= false or nil
            when.hide.petBattle = bar.petBattle ~= false or nil
            local mode = bar.visibilityMode
            if mode ~= "ALWAYS" and mode ~= "MOUSEOVER" then
                for rule, choices in pairs(ruleTicks) do
                    for _, key in ipairs(choices[bar[rule]] or {}) do when.show[key] = true end
                end
            end
            if mode == "MOUSEOVER" then bar.mouseover = true
            elseif mode == "ALWAYS" then bar.mouseover = false end
            bar.when, bar.visibilityMode = when, nil
            for key in pairs(legacyRules) do bar[key] = nil end
        end
        if type(bar) == "table" then bar.when = HC.ShowWhen.Clean(bar.when) end
    end
end

ns.RulesToTicks = rulesToTicks

local function changedLegacyBar(bar, baseline)
    if bar.enabled or bar.label or bar.x or bar.y or next(bar.entries or {}) then return true end
    for key, value in pairs(baseline) do
        if type(value) ~= "table" and key ~= "created" and key ~= "enabled"
            and bar[key] ~= nil and bar[key] ~= value then return true end
    end
    for key, value in pairs(legacyRules) do
        if bar[key] ~= nil and bar[key] ~= value then return true end
    end
    return false
end

-- Migrate every named layout before HammerCore can load it into the flat keys.
-- Keep the legacy slots so existing positions and custom entries carry over.
function ns.BarStrata(bar)
    local strata = bar.strata
    if strata == "BACKGROUND" or strata == "MEDIUM" or strata == "HIGH" then return strata end
    return "LOW"
end

local function migrateLayout(layout)
    local bars = layout.bars
    if not bars or (bars[1] and bars[1].created ~= nil) then return end
    for index, bar in ipairs(bars) do
        local baseline = barDefaults()
        normalizeDirection(bar)
        bar.created = changedLegacyBar(bar, baseline)
        bar.categories = bar.categories or {}
        for _, category in ipairs(ns.categories) do
            local route = layout.routes and layout.routes[category.key]
            if route == nil then
                if category.key == "drink" and not bars[15] then
                    route = layout.routes and layout.routes.food or 4
                else
                    route = category.legacyBar
                end
            end
            if index == 16 then
                local included = bar.categories[category.key]
                if included ~= nil and included ~= (legacyStarter[category.legacyBar] == true) then bar.created = true end
            elseif route == index then
                bar.categories[category.key] = true
                if route ~= category.legacyBar then bar.created = true end
            end
        end
        if bar.created then bar.label = bar.label or legacyNames[index]
        else bars[index] = baseline end
    end
    layout.routes = nil
    layout.locked = nil
end

-- Drag handles, handle right-click and the button settings were once one
-- setting for every bar.  Each bar starts from whatever that setting was.
local perBar = { showHandles = "showHandle", handleRightClick = "handleRightClick",
    tooltips = "tooltips", hoverFlyouts = "hoverFlyouts", alternatives = "alternatives" }
local function settingsPerBar(layout)
    for old, new in pairs(perBar) do
        if layout[old] ~= nil then
            for _, bar in ipairs(layout.bars or {}) do
                if type(bar) == "table" and bar[new] == nil then bar[new] = layout[old] end
            end
            layout[old] = nil
        end
    end
end

-- Potions became Health, Mana and Other potions, and Flasks and elixirs
-- became Flasks and Elixirs.  Each new category starts wherever its parent
-- was, once per bar, so later choices to remove it stick.
local splits = { potions = { "healthPotions", "manaPotions" }, flasks = { "elixirs" } }
local function splitCategories(layout)
    -- Bars no longer lock one at a time; the drag handles are the lock.
    for _, bar in ipairs(layout.bars or {}) do
        if type(bar) == "table" then bar.locked = nil end
    end
    for _, bar in ipairs(layout.bars or {}) do
        if type(bar) == "table" and not bar.splitCategories then
            bar.categories = bar.categories or {}
            for parent, children in pairs(splits) do
                for _, child in ipairs(children) do
                    if bar.categories[child] == nil then bar.categories[child] = bar.categories[parent] end
                    -- Items hidden from the old category stay hidden from its parts.
                    local hidden = bar.excluded and bar.excluded[parent]
                    if type(hidden) == "table" and bar.excluded[child] == nil then
                        local copy = {}
                        for key, entry in pairs(hidden) do
                            copy[key] = type(entry) == "table" and { kind = entry.kind, id = entry.id, label = entry.label } or entry
                        end
                        bar.excluded[child] = copy
                    end
                end
            end
            bar.splitCategories = true
        end
    end
    local modes = layout.primaryModes
    if type(modes) == "table" then
        for parent, children in pairs(splits) do
            for _, child in ipairs(children) do
                if modes[child] == nil then modes[child] = modes[parent] end
            end
        end
    end
end

local function initDefaults()
    if type(BarforgeDB) ~= "table" then BarforgeDB = {} end
    local db, initial = BarforgeDB, defaults()
    ns.db = db
    migrateLayout(db)
    splitCategories(db)
    settingsPerBar(db)
    rulesToTicks(db)
    local profiles = db.hcProfiles
    for _, layout in pairs(profiles and profiles.list or {}) do
        if type(layout) == "table" then
            migrateLayout(layout)
            splitCategories(layout)
            settingsPerBar(layout)
            rulesToTicks(layout)
        end
    end
    for key, value in pairs(initial) do
        if db[key] == nil then db[key] = value end
    end
    for index, values in ipairs(initial.bars) do
        db.bars[index] = db.bars[index] or {}
        normalizeDirection(db.bars[index])
        for key, value in pairs(values) do
            if db.bars[index][key] == nil then db.bars[index][key] = value end
        end
    end
end

function ns.InCombat()
    return InCombatLockdown and InCombatLockdown()
end

-- Legacy lock commands control drag handle visibility. Shift-drag is separate.
-- With no index, these act on every bar.
function ns.SetLocked(locked, index)
    for i, bar in ipairs(ns.db.bars) do
        if not index or i == index then bar.showHandle = not locked end
    end
    ns.Refresh()
    return locked
end

function ns.IsLocked(index)
    if index then return not ns.db.bars[index].showHandle end
    for _, bar in ipairs(ns.db.bars) do
        if bar.created and bar.showHandle then return false end
    end
    return true
end

-- Category membership and per-bar hidden items, shared by settings and menus.
function ns.SetBarCategory(index, key, on)
    local bar = ns.db.bars[index]
    if not (bar and bar.created) then return end
    bar.categories[key] = on and true or nil
    ns.Refresh()
end

function ns.HideFromBar(index, category, entry, label)
    local bar = ns.db.bars[index]
    if not (bar and category and entry) then return end
    bar.excluded[category] = bar.excluded[category] or {}
    bar.excluded[category][ns.EntryKey(entry)] = { kind = entry.kind or "item", id = entry.id, label = label }
    ns.Refresh()
end

function ns.RestoreToBar(index, category, key)
    local bar = ns.db.bars[index]
    local hidden = bar and bar.excluded[category]
    if not hidden then return end
    hidden[key] = nil
    if next(hidden) == nil then bar.excluded[category] = nil end
    ns.Refresh()
end

function ns.BarLabel(index)
    local bar = ns.db.bars[index]
    return bar.label or ("Bar " .. index)
end

function ns.NewBar(besideSettings)
    for index, bar in ipairs(ns.db.bars) do
        if not bar.created then
            if besideSettings then bar.x, bar.y = ns.EditMode:NewBarPosition(bar) end
            bar.created = true
            ns.Refresh()
            return index
        end
    end
end

function ns.DeleteBar(index)
    ns.db.bars[index] = barDefaults()
    ns.Refresh()
end

function ns.BarHasCategory(index, key)
    local bar = ns.db.bars[index]
    return bar.created and bar.categories[key] == true
end

function ns.IsCategoryEntryExcluded(index, category, entry)
    local bar = ns.db.bars[index]
    local excluded = bar and bar.excluded[category]
    return excluded and excluded[ns.EntryKey(entry)] ~= nil
end

function ns.CategoryEntries(index, category, entries)
    if not ns.db.bars[index].excluded[category] then return entries end
    local available = {}
    for _, entry in ipairs(entries) do
        if not ns.IsCategoryEntryExcluded(index, category, entry) then
            available[#available + 1] = entry
        end
    end
    return available
end

function ns.BarCategories(index)
    local list = {}
    for _, category in ipairs(ns.categories) do
        if ns.BarHasCategory(index, category.key) then list[#list + 1] = category end
    end
    return list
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
    name = "Barforge",
    command = "barforge",
    aliases = { "bf" },
    savedVariable = "BarforgeDB",
    icon = ICON,
    db = function() return ns.db end,
    -- Painted window themes; the player picks in the settings footer.
    skins = { default = "ivy" },
    -- Takeoff and landing only, so a bar can hide on a flight.
    flights = { estimates = false },
    whatsNew = ns.WHATS_NEW,
    onSettingsShown = function()
        if ns.db.previewWindowOpen ~= false then ns.Preview:Show() end
        ns.RefreshPreview()
    end,
    onSettingsHidden = function()
        ns.Preview:Hide()
        ns.RefreshPreview()
    end,
    status = function()
        return ns.db.enabled and "Bars enabled" or "Bars hidden"
    end,
    diagnostics = function()
        return "Bars enabled: " .. tostring(ns.db.enabled)
            .. "\nDrag handles: " .. (ns.IsLocked() and "all hidden" or "shown")
            .. "\nRefresh pending: " .. tostring(ns.pendingRefresh == true)
    end,
    about = {
        note = "Auto-filling utility bars for your items, spells and toys.",
    },
    resetPosition = function() ns.ResetPosition() end,
    toggle = { help = "Show or hide all bars", run = function()
        ns.db.enabled = not ns.db.enabled
        ns.Refresh()
    end },
    minimap = { menu = function() return ns.MenuItems() end },
    lock = { help = "Hide the drag handles", run = function()
        ns.SetLocked(true)
        HC.Print("drag handles hidden")
    end },
    unlock = { help = "Show the drag handles", run = function()
        ns.SetLocked(false)
        HC.Print("drag handles shown - grab the small gold square by each bar")
    end },
})

HC.Profiles:Setup({
    groups = { { key = "layout", label = "Bar layout and categories",
        keys = { "bars", "enabled", "toyMode", "primaryModes", "primaryHistory", "fishingAutoEquip", "combinedPotionTypes" }, default = true } },
    defaults = defaults,
    apply = function()
        initDefaults()
        ns.SelectBar(ns.selectedBar)
        ns.Refresh()
    end,
    unsafe = ns.InCombat,
})

local frame = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
    "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "TOYS_UPDATED", "NEW_MOUNT_ADDED",
    "MOUNT_JOURNAL_USABILITY_CHANGED", "SPELLS_CHANGED", "UNIT_SPELLCAST_SUCCEEDED",
    "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "TRANSMOG_OUTFITS_CHANGED",
    "TRANSMOG_DISPLAYED_OUTFIT_CHANGED", "CURSOR_CHANGED",
}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
        frame:RegisterEvent(event)
    end
end
frame:SetScript("OnEvent", function(self, event, arg, detail, spellID)
    if event == "ADDON_LOADED" then
        if arg == "Masque" and ns.db then ns.QueueRefresh() end
        if arg ~= addonName then return end
        initDefaults()
        HC.Profiles:Ready()
        initDefaults()
        ns.StarterPending()
        HC:Start()
    elseif ns.db then
        if event == "CURSOR_CHANGED" then
            ns.CheckMountCursor()
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            if ns.Plain(arg) == "player" then ns.ConfirmSpellUse(ns.Plain(spellID)) end
        elseif event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then
            ns.UpdateButtonDetails()
        elseif event == "TRANSMOG_DISPLAYED_OUTFIT_CHANGED" then
            ns.UpdateOutfitCooldown()
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            if ns.waitingItems[arg] then
                ns.waitingItems[arg] = nil
                if detail then ns.QueueRefresh() end
            end
        elseif event == "PLAYER_REGEN_DISABLED" then
            ns.EditMode:CombatStarted()
        elseif event == "PLAYER_REGEN_ENABLED" and not ns.pendingRefresh then
            ns.RefreshPreview()
        elseif event ~= "PLAYER_REGEN_ENABLED" or ns.pendingRefresh then
            if event == "BAG_UPDATE_DELAYED" then ns.ConfirmConsumedItems() end
            if event == "PLAYER_ENTERING_WORLD" or event == "TRANSMOG_OUTFITS_CHANGED" then ns.UpdateOutfitCooldown() end
            ns.QueueRefresh()
        end
    end
end)
