package.path = "./tests/hammercore/?.lua;" .. package.path
local wow = require("wow")
local function equal(actual, expected, label)
    if actual ~= expected then
        error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

-- A dev2 save: 14 bar slots, food and drink sharing Food, a moved bar and a
-- custom bar with entries. Drink (slot 15) didn't exist yet.
local function dev2Save()
    local bars = {}
    for i = 1, 14 do
        bars[i] = { enabled = i <= 5, size = 36, direction = "HORIZONTAL", flyout = "AUTO",
            match = "ALL", combat = "ANY", target = "ANY", group = "ANY", mount = "ANY",
            vehicle = true, petBattle = true, mouseover = false, entries = {} }
    end
    bars[2].x, bars[2].y = 321, -45
    bars[3].direction = "VERTICAL"
    bars[12].enabled, bars[12].label = true, "Mine"
    bars[12].entries = { { kind = "spell", id = 123 }, { kind = "item", id = 14 } }
    return { enabled = true, locked = true, tooltips = true, alternatives = 4, bars = bars,
        routes = { potions = 1, stones = 1, flasks = 7, hearth = 3, food = 4, buffFood = 5, mounts = 6,
            toys = 7, quest = 8, bandages = 9, scrolls = 10, enhancements = 10, utility = 0 },
        primaryModes = { potions = "LAST" }, primaryHistory = {} }
end

local function run(forever, saved)
    wow.Install({ Sundry = { Version = "0.1.0-dev6" } })
    WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, forever and 23 or 1
    SundryDB = saved
    UIParent:SetSize(1280, 800)
    UnitName = function() return "Test" end
    GetRealmName = function() return "Realm" end
    local combat = false
    GetTime = function() return 100 end
    InCombatLockdown = function() return combat end
    local catalog = {
        [10] = { "Minor Potion", 5, 0, 1 },
        [11] = { "Greater Potion", 10, 0, 1 },
        [12] = { "Cheese", 5, 0, 5 },
        [13] = { "Spiced Muffin", 5, 0, 5 },
        [14] = { "Flask", 10, 0, 3 },
        [6948] = { "Hearthstone", 1, 15, 0 },
        [15] = { "Quest Horn", 1, 12, 0 },
        [16] = { "Inert Quest Letter", 1, 12, 0 },
        [17] = { "Uncached Potion", 60, 0, 1 },
        [18] = { "Morning Glory Dew", 5, 0, 5 },
        [19] = { "Conjured Mana Strudel", 1, 0, 5 },
        [20] = { "Ice Cold Milk", 3, 0, 5 },
    }
    local ready = false
    local bag = { {11, 2}, {10, 3}, {11, 4}, {12, 2}, {13, 7}, {14, 1}, {6948, 1}, {15, 1}, {16, 1}, {17, 1}, {18, 4}, {19, 2}, {20, 5} }
    C_Container = {
        GetContainerNumSlots = function(n) return n == 0 and #bag or 0 end,
        GetContainerItemInfo = function(_, slot)
            local stack = bag[slot]
            return { itemID = stack[1], stackCount = stack[2] }
        end,
    }
    C_Item = {
        GetItemInfo = function(id)
            local entry = catalog[id]
            if not entry or (id == 17 and not ready) then return end
            return entry[1], nil, nil, entry[2], nil, nil, nil, nil, nil, 134400, nil, entry[3], entry[4]
        end,
        GetItemSpell = function(id)
            if id == 20 then return "Drink", 1020 end
            if id ~= 16 then return "Use", id + 1000 end
        end,
    }
    C_TooltipInfo = { GetItemByID = function(id)
        if id == 13 then return { lines = { { leftText = "Use: Restores 500 health. You will become Well Fed for 20 min." } } } end
        if id == 18 then return { lines = { { leftText = "Use: Restores 4200 mana over 18 sec. Must remain seated while drinking." } } } end
        if id == 21 then return { lines = { { leftText = "Use: Restores health and mana while drinking." } } } end
        if id == 19 then return { lines = { { leftText = "Use: Restores 7000 health and 7000 mana over 20 sec. Must remain seated while eating." } } } end
    end }
    C_ToyBox, C_MountJournal, PlayerHasToy = nil, nil, nil
    if not forever then
        PlayerHasToy = function(id) return id == 140192 or id == 99 end
        C_ToyBox = {
            GetNumFilteredToys = function() return 1 end,
            GetToyFromIndex = function() return 99 end,
            GetToyInfo = function(id) return id, "Toy", 132344, true end,
        }
        C_MountJournal = {
            GetMountIDs = function() return { 123, 124 } end,
            GetMountInfoByID = function(id)
                return "Mount", id + 333, 132344, false, true, nil, id == 123, false, nil, false, true
            end,
        }
    end

    RegisterStateDriver = function(frame, state, rule)
        assert(not combat, "state driver changed during combat")
        equal(state, "visibility", "driver controls visibility")
        frame:SetShown(rule ~= "hide")
    end
    SecureHandlerWrapScript = function(button, script, owner, body)
        local handler = assert(loadstring("return function(self, control, button)\n" .. body .. "\nend"))()
        button.secure = button.secure or {}
        button.secure[script] = function(_, key) handler(button, owner, key) end
        if script == "OnClick" then button.secureClick = button.secure.OnClick end
    end
    SecureHandlerSetFrameRef = function(frame, key, ref)
        frame.refs = frame.refs or {}
        frame.refs[key] = ref
        frame.GetFrameRef = function(self, id) return self.refs[id] end
    end

    local ns = wow.LoadHammerCore("Libs/HammerCore", "Sundry")
    local toc = forever and "Sundry_Camelot.toc" or "Sundry.toc"
    for line in assert(io.open(toc)):lines() do
        local file = line:match("^(.+%.lua)$")
        if file then assert(loadfile(file))("Sundry", ns) end
    end
    local loader = wow.frames[#wow.frames]
    local function event(name, ...) loader.scripts.OnEvent(loader, name, ...) end
    event("ADDON_LOADED", "Sundry")
    event("PLAYER_ENTERING_WORLD")
    equal(ns.Classify(21, 0, 5, "Mixed recovery", false), "food", "health and mana stay Food even with drinking wording")
    equal(wow.LastPrint(), "Sundry v0.1.0-dev6 loaded - type /sundry for settings, /sundry help for commands",
        "standard login line")
    if saved then
        local db = ns.db
        equal(#db.bars, 16, "dev2 save gains Drink and Combined Bar slots")
        equal(db.bars[ns.COMBINED_BAR].enabled, false, "existing profiles stay in separate-bar mode")
        equal(db.bars[2].x, 321, "dev2 bar position kept")
        equal(db.bars[2].y, -45, "dev2 bar position kept")
        equal(db.bars[3].direction, "VERTICAL", "dev2 layout kept")
        equal(db.routes.flasks, 7, "dev2 route kept")
        equal(db.primaryModes.potions, "LAST", "dev2 first choice kept")
        equal(db.bars[12].label, "Mine", "dev2 custom name kept in its slot")
        equal(#db.bars[12].entries, 2, "dev2 custom entries kept in their slot")
        equal(ns.frames[12].buttons[1]:GetAttribute("spell1"), 123, "dev2 custom bar still works")
        equal(db.bars[15].enabled, true, "Drink starts on for a dev2 save")
        equal(db.routes.drink, 15, "Drink routes to its own bar")
        equal(db.bars[15].x, nil, "Drink starts at its own spot")
        equal(ns.frames[15].buttons[1]:GetAttribute("item1"), "item:18", "dev2 drinks move to the Drink bar")
        equal(ns.frames[4].buttons[1]:GetAttribute("item1"), "item:12", "dev2 food stays on Food")
        SlashCmdList.SUNDRY("")
        equal(next(ns.HammerCore.Settings.errors), nil, "settings build for a dev2 save")
        return
    end
    SlashCmdList.SUNDRY("")
    local settings = ns.HammerCore.Settings
    equal(settings:IsShown(), true, "slash command opens settings")
    equal(next(settings.errors), nil, "every page and tab builds")
    assert(#settings:Search("Show when", 40) >= 1, "bar visibility rules are searchable")
    assert(#settings:Search("New custom bar", 40) >= 1, "making a custom bar is searchable")
    equal(#settings:Search("Pick something you own", 40), 0, "custom-only rows hide while a preset is picked")
    equal(#settings.pages["Edit bar"].tabs, 3, "editor has contents, layout and visibility tabs")
    settings:Select("Bars")
    equal(wow.Visible(ns.barRows[1]), true, "starter bar row is listed")
    equal(wow.Visible(ns.barRows[6]), true, "optional preset row is listed")
    equal(wow.Visible(ns.barRows[15]), true, "Drink is listed with the starter bars")
    equal(wow.Visible(ns.barRows[11]), false, "unused custom slots stay out of the list")

    local potions = ns.frames[1]
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "higher level potion selected")
    equal(potions.buttons[1].count:GetText(), 6, "stacks merge")
    equal(ns.frames[2].buttons[1]:GetAttribute("item1"), "item:14", "flasks get their own bar")
    equal(ns.frames[3].buttons[1]:GetAttribute("item1"), "item:6948", "bag hearthstone is first")
    equal(ns.frames[4].buttons[1]:GetAttribute("item1"), "item:12", "ordinary food")
    equal(ns.frames[5].buttons[1]:GetAttribute("item1"), "item:13", "Well Fed food")
    equal(ns.frames[15].buttons[1]:GetAttribute("item1"), "item:18", "mana-only drink gets the Drink bar")
    equal(ns.frames[15].flyouts.drink.buttons[1]:GetAttribute("item1"), "item:20", "drink found by its use spell")
    equal(ns.frames[4].flyouts.food.buttons[1]:GetAttribute("item1"), "item:19", "food that also restores mana stays Food")
    equal(#ns.frames[4].flyouts.food.buttons, 1, "drinks are not offered as food")
    equal(ns.BarKind(15), "starter", "Drink is a starter bar")
    local _, _, _, drinkX, drinkY = ns.frames[15]:GetPoint()
    local _, _, _, foodX, foodY = ns.frames[4]:GetPoint()
    assert(drinkX ~= foodX or drinkY ~= foodY, "Drink has its own position")
    equal(ns.frames[8], nil, "optional preset starts disabled")
    local _, _, _, potionX = potions:GetPoint()
    local _, _, _, flaskX = ns.frames[2]:GetPoint()
    assert(potionX ~= flaskX, "bar anchors are independent")

    local flyout = potions.flyouts.potions
    equal(flyout:IsShown(), false, "flyout starts closed")
    combat = true
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), true, "secure right-click opens flyout")
    equal(flyout.buttons[1]:GetAttribute("item1"), "item:10", "alternate has its own secure action")
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), false, "secure right-click closes flyout")

    -- Hover runs in the restricted environment, so it works in combat too.
    flyout.RegisterAutoHide = function(self, delay) self.autoHide = delay end
    flyout.UnregisterAutoHide = function(self) self.autoHide = nil end
    flyout.AddToAutoHide = function(self, other) self.autoHideWith = other end
    potions.buttons[1].secure.OnEnter(potions.buttons[1])
    equal(flyout:IsShown(), true, "hover opens the flyout in combat")
    equal(flyout.autoHide, ns.FLYOUT_GRACE, "hover flyout closes after a short delay")
    equal(flyout.autoHideWith, potions.buttons[1], "the primary button keeps the flyout open")
    flyout:Hide()
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), true, "right-click after an autohide opens rather than closes")
    equal(flyout.autoHide, nil, "right-click pins the flyout")
    potions.buttons[1].secure.OnEnter(potions.buttons[1])
    equal(flyout.autoHide, nil, "hovering a pinned flyout keeps it pinned")
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), false, "right-click closes a pinned flyout")
    potions:SetAttribute("sundryHover", false)
    potions.buttons[1].secure.OnEnter(potions.buttons[1])
    equal(flyout:IsShown(), false, "hover can be turned off")
    potions:SetAttribute("sundryHover", true)
    equal(ns.frames[2].buttons[1]:GetAttribute("sundryFlyout"), nil, "a single choice has no flyout")
    ns.frames[2].buttons[1].secure.OnEnter(ns.frames[2].buttons[1])
    ready = true
    event("GET_ITEM_INFO_RECEIVED", 17, true)
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "combat keeps previous action")
    equal(ns.pendingRefresh, true, "new item is queued")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "queued action assigned after combat")

    ns.db.primaryModes.potions = "LAST"
    local alternative = potions.flyouts.potions.buttons[2]
    equal(alternative:GetAttribute("item1"), "item:10", "lower priority remains in the flyout")
    alternative.scripts.PreClick(alternative, "LeftButton")
    event("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 1010)
    equal(ns.db.primaryHistory.potions, nil, "another player's cast does not confirm")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "click alone does not promote an item")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1010)
    equal(potions.buttons[1]:GetAttribute("item1"), "item:10", "successful use promotes the alternate")
    event("BAG_UPDATE_DELAYED")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:10", "later bag updates retain it")

    ns.db.primaryModes.potions = "SHUFFLE"
    combat = true
    local primary = potions.buttons[1]
    primary.scripts.PreClick(primary, "LeftButton")
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1010)
    equal(primary:GetAttribute("item1"), "item:10", "shuffle defers reassigning while in combat")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    assert(primary:GetAttribute("item1") ~= "item:10", "shuffle chooses another available item")
    ns.db.primaryModes.potions = nil
    ns.Refresh()
    equal(primary:GetAttribute("item1"), "item:17", "default priority remains available")

    local function pick(row, label)
        local select
        for _, frame in ipairs(wow.frames) do
            if frame.parent == row and rawget(frame, "chevron") then select = frame end
        end
        assert(select, "row has a select")
        wow.Click(select)
        for _, frame in ipairs(wow.frames) do
            local text = rawget(frame, "label")
            if type(text) == "table" and text.text == label and frame.shown then return wow.Click(frame) end
        end
        error("no menu choice " .. label)
    end
    ns.OpenBar(1, "Contents")
    equal(wow.Visible(ns.editCategoryRows.potions), true, "editor lists the bar's categories")
    equal(wow.Visible(ns.editCategoryRows.flasks), false, "other bars' categories stay out")
    pick(settings.pages["Edit bar"].bodies.Contents.hcRows["Add a category"], "Flasks and elixirs (on Flasks)")
    equal(ns.db.routes.flasks, 1, "add a category moves it onto the bar")
    equal(wow.Visible(ns.editCategoryRows.flasks), true, "moved category appears in the editor")
    equal(potions.buttons[2]:GetAttribute("item1"), "item:14", "moved category gets a secure button")
    ns.db.routes.flasks = 2
    ns.Refresh()

    settings:Select("Bars")
    wow.Click(ns.barsActions.newButton)
    equal(ns.selectedBar, 11, "new custom bar takes the first free slot")
    equal(ns.db.bars[11].enabled, true, "new custom bar is on")
    equal(settings.selected, "Edit bar", "new custom bar opens the editor")
    equal(settings.pages["Edit bar"].selectedTab, "Contents", "editor opens on contents")
    equal(wow.Visible(ns.dropZone), true, "custom bar shows the drop zone")
    assert(#settings:Search("Pick something you own", 40) >= 1, "owned picker is searchable for a custom bar")
    equal(wow.Visible(ns.entryRows[1]), false, "empty bar has no entry rows")
    settings:Select("Bars")
    equal(wow.Visible(ns.barRows[11]), true, "new custom bar is listed")
    settings:Select("Edit bar", "Contents")
    ns.entryInput:SetText("spell:123")
    wow.Click(ns.entryAdd)
    local custom = ns.frames[11]
    equal(custom.buttons[1]:GetAttribute("spell1"), 123, "custom spell is assigned")
    GetCursorInfo = function() return "item", 14 end
    ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
    equal(custom.buttons[2]:GetAttribute("item1"), "item:14", "dragged item gets a secure button")
    ns.dropZone.scripts.OnClick(ns.dropZone)
    equal(#ns.db.bars[11].entries, 2, "duplicates are rejected")
    GetCursorInfo = function() end
    ns.entryInput:SetText("|cffffffff|Hitem:12:0:0|h[Cheese]|h|r")
    ns.entryInput.scripts.OnEnterPressed(ns.entryInput)
    equal(custom.buttons[3]:GetAttribute("item1"), "item:12", "pasted link adds an item")
    equal(wow.Visible(ns.entryRows[3]), true, "each entry gets a row")
    wow.Click(ns.entryRows[3].up)
    equal(custom.buttons[2]:GetAttribute("item1"), "item:12", "earlier moves a button up the bar")
    wow.Click(ns.entryRows[1].remove)
    equal(#ns.db.bars[11].entries, 2, "remove takes the entry off")
    equal(custom.buttons[1]:GetAttribute("item1"), "item:12", "remaining entries keep their order")
    equal(ns.ParseEntry("nonsense:5"), nil, "unknown kinds are rejected")
    equal(select(2, ns.ParseEntry("6948")), 6948, "a bare number is an item")
    equal(ns.ParseEntry("item:99"), forever and "item" or "toy", "a learned toy is used from the Toy Box")
    equal(ns.BarSummary(11), "2 entries of 12", "custom summary counts entries")
    assert(ns.BarSummary(1):find("Potions, Healthstones", 1, true), "preset summary lists its categories")

    combat = true
    ns.AddEntry(11, "item", 10)
    equal(custom.buttons[3] and custom.buttons[3]:IsShown() and custom.buttons[3]:GetAttribute("item1") == "item:10", false,
        "combat edits do not touch secure buttons")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(custom.buttons[3]:GetAttribute("item1"), "item:10", "combat edit applies after combat")

    ns.DeleteCustomBar(11)
    equal(ns.CustomInUse(11), false, "deleting frees the custom slot")
    equal(#ns.db.bars[11].entries, 0, "deleting clears entries")
    equal(custom:IsShown(), false, "deleted bar hides")

    local grip = ns.frames[2].grip
    grip.scripts.OnMouseDown(grip)
    grip.scripts.OnClick(grip)
    equal(ns.selectedBar, 2, "clicking a handle picks its bar")
    equal(settings.selected, "Edit bar", "clicking a handle opens the editor")
    ns.SelectBar(1)
    grip.dragged = true
    grip.scripts.OnClick(grip)
    equal(ns.selectedBar, 1, "finishing a drag does not count as a click")

    -- The drag preview follows the handle and matches where the bar lands.
    ns.SetLocked(false)
    ns.db.routes.drink = 4
    ns.Refresh()
    local food = ns.frames[4]
    equal(food.used, 2, "food and drink share a bar for the preview check")
    local foodGrip = food.grip
    foodGrip.GetLeft, foodGrip.GetBottom = function() return 900 end, function() return 300 end
    UIParent.GetCenter = function() return 640, 400 end
    foodGrip.scripts.OnDragStart(foodGrip)
    local view = ns.dragPreview
    equal(view:IsShown(), true, "dragging shows a preview")
    equal(view:IsMouseEnabled(), false, "the preview never takes the mouse")
    equal(food.ghost:IsShown(), false, "the footprint gives way to the preview")
    equal(food:GetAlpha(), 0, "only the preview draws the dragged bar")
    equal(ns.frames[2]:GetAlpha(), 1, "other bars remain visible")
    ns.db.bars[4].mouseover = true
    food.IsMouseOver = function() return true end
    ns.Refresh()
    food.probe.scripts.OnUpdate(food.probe, 0.1)
    equal(food:GetAlpha(), 0, "refresh and mouseover fade cannot reveal the old bar")
    equal(#view.icons, 2, "preview has a slot per button")
    equal(view.icons[1].texture, food.buttons[1].icon.texture, "preview shows the bar's icons")
    foodGrip.GetLeft = function() return 1270 end
    foodGrip.scripts.OnUpdate(foodGrip, 0.02)
    local _, _, _, previewX, previewY = view:GetPoint()
    equal(previewX, 640 - 112, "the preview clamps to the screen edge")
    combat = true
    foodGrip.scripts.OnUpdate(foodGrip, 0.02)
    equal(view:IsShown(), true, "the preview keeps following in combat")
    combat = false
    foodGrip.scripts.OnDragStop(foodGrip)
    equal(view:IsShown(), false, "dropping hides the preview")
    equal(food:GetAlpha(), 1, "dropping restores the bar's hovered alpha")
    food.IsMouseOver = nil
    food.probe.scripts.OnUpdate(food.probe, 0.1)
    equal(food:GetAlpha(), 0.18, "the bar still fades when the pointer leaves")
    ns.db.bars[4].mouseover = false
    local _, _, _, barX, barY = food:GetPoint()
    equal(barX, previewX, "the bar lands where the preview showed")
    equal(barY, previewY, "the bar lands where the preview showed")
    ns.db.bars[4].direction = "VERTICAL"
    ns.Refresh()
    foodGrip.GetLeft, foodGrip.GetBottom = function() return 100 end, function() return 700 end
    foodGrip.scripts.OnDragStart(foodGrip)
    local _, _, _, vx, vy = view:GetPoint()
    equal(view:GetWidth(), 36, "a vertical preview is one button wide")
    equal(view:GetHeight(), food.used * 40 - 4, "a vertical preview is as tall as the bar")
    equal(view.icons[2]:GetPoint(), "TOPLEFT", "vertical preview stacks icons")
    equal(select(5, view.icons[2]:GetPoint()), -41, "the second icon sits one button down")
    foodGrip.scripts.OnDragStop(foodGrip)
    local _, _, _, bx, by = food:GetPoint()
    equal(bx, vx, "vertical bar lands on its preview")
    equal(by, vy, "vertical bar lands on its preview")
    foodGrip.scripts.OnDragStart(foodGrip)
    ns.SetLocked(true)
    equal(food:GetAlpha(), 1, "locking during a drag restores the bar")
    equal(view:IsShown(), false, "locking during a drag hides the preview")
    ns.SetLocked(false)
    ns.db.bars[4].direction = "HORIZONTAL"
    ns.db.routes.drink = 15
    ns.ResetPosition(4)
    ns.db.bars[13].enabled = true
    ns.Refresh()
    local empty = ns.frames[13].grip
    empty.scripts.OnDragStart(empty)
    equal(view.icons[1].texture, 134400, "an empty bar previews one blank slot")
    equal(view.icons[2]:IsShown(), false, "an empty bar has no extra slots")
    empty.scripts.OnDragStop(empty)
    ns.DeleteCustomBar(13)
    combat = true
    foodGrip.scripts.OnDragStart(foodGrip)
    equal(foodGrip.moving, nil, "a handle can't start a drag in combat")
    combat = false
    UIParent.GetCenter = nil

    ns.PlaceBar(4)
    equal(ns.db.locked, false, "placing a bar shows the handles")
    equal(ns.placing, 4, "placing marks the bar")
    equal(ns.frames[4].ghost:IsShown(), true, "the bar footprint shows while placing")
    local beforeX = ns.BarPosition(4)
    ns.NudgeBar(4, 5, 0)
    equal(ns.BarPosition(4), beforeX + 5, "nudge moves the bar")
    ns.ResetPosition(4)
    ns.SetLocked(true)
    equal(ns.placing, nil, "locking ends placement")
    equal(ns.frames[4].ghost:IsShown(), false, "footprint hides when locked")

    ns.db.bars[8].enabled = true
    ns.db.bars[8].combat = "OUT"
    ns.db.bars[8].mount = "ON"
    ns.Refresh()
    local quests = ns.frames[8]
    equal(quests.buttons[1]:GetAttribute("item1"), "item:15", "quest preset shows usable quest items")
    equal(#quests.buttons, 1, "inert quest item stays out")
    assert(quests.driver:find("[combat] hide; [nomounted] hide; show", 1, true))
    equal(ns.VisibilitySummary(ns.db.bars[8]), "Shows when out of combat and you're mounted.", "plain visibility summary")
    equal(quests.driver:find("[petbattle]", 1, true) ~= nil, not forever, "pet battle clause is Retail only")
    ns.db.bars[8].match = "ANY"
    ns.Refresh()
    assert(quests.driver:find("[nocombat] show; [mounted] show; hide", 1, true))
    equal(ns.VisibilitySummary(ns.db.bars[8]), "Shows when out of combat or you're mounted.", "any-match summary")

    ns.db.bars[6].enabled = true
    ns.db.bars[7].enabled = true
    ns.Refresh()
    if not forever then
        equal(ns.frames[6].buttons[1]:GetAttribute("spell1"), 456, "favorite Mount Journal spell")
        equal(ns.frames[7].buttons[1]:GetAttribute("toy1"), 99, "favorite Toy Box item")
        equal(ns.frames[3].flyouts.hearth.buttons[1]:GetAttribute("toy1"), 140192, "retail toy hearth")
    else
        equal(ns.frames[6]:IsShown(), false, "mount preset safe without journal")
        equal(ns.frames[7]:IsShown(), false, "toy preset safe without toy box")
    end

    local combinedIndex = ns.COMBINED_BAR
    settings:Select("Bars")
    local combinedRow = ns.barRows[combinedIndex]
    equal(wow.Visible(combinedRow), true, "Combined Bar appears in the Bars page")
    equal(ns.db.bars[combinedIndex].enabled, false, "Combined Bar starts off")
    local customIndex = ns.NewCustomBar()
    ns.AddEntry(customIndex, "item", 14)
    local originalX = ns.db.bars[1].x
    local originalFlaskRoute = ns.db.routes.flasks
    wow.Click(combinedRow.switch)
    local combined = ns.frames[combinedIndex]
    equal(combined:IsShown(), true, "Combined Bar shows alongside separate bars")
    equal(combined.buttons[1]:GetAttribute("item1"), "item:17", "Combined Bar shows selected potion category")
    equal(combined.flyouts.potions.buttons[1]:GetAttribute("item1"), "item:11", "Combined Bar offers category alternatives")
    equal(potions:IsShown(), true, "separate Potions bar stays on")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "the same category can appear on both bars")
    equal(ns.frames[customIndex]:IsShown(), true, "separate custom bar stays on")

    ns.OpenBar(combinedIndex, "Contents")
    local function clickCategory(label)
        for _, row in ipairs(wow.frames) do
            if row.hcHintTitle == label and row.hcCheckbox and wow.Visible(row) then
                return wow.Click(row.hcCheckbox)
            end
        end
        error("missing Combined Bar setting " .. label)
    end
    assert(#settings:Search("Include flasks and elixirs", 40) >= 1, "Combined Bar category choices are searchable")
    clickCategory("Include potions")
    clickCategory("Include quest items")
    equal(potions:IsShown(), true, "removing combined potions leaves the dedicated bar visible")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "removing combined potions leaves the dedicated button intact")
    equal(ns.BarHasCategory(combinedIndex, "potions"), false, "unchecking a category removes it")
    equal(combined.buttons[1]:GetAttribute("item1"), "item:14", "excluded potion no longer occupies first slot")
    equal(combined.buttons[combined.used]:GetAttribute("item1"), "item:15", "checked quest category is included")
    equal(ns.db.routes.flasks, originalFlaskRoute, "combined edits leave individual routing intact")

    settings:Select("Bars")
    wow.Click(ns.barRows[1].switch)
    equal(potions:IsShown(), false, "turning off a separate bar leaves Combined Bar independent")
    equal(combined:IsShown(), true, "Combined Bar stays visible")
    wow.Click(ns.barRows[1].switch)
    combat = true
    wow.Click(combinedRow.switch)
    equal(combined:IsShown(), true, "switching layouts waits during combat")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(combined:IsShown(), false, "turning Combined Bar off hides only that bar")
    equal(potions:IsShown(), true, "separate presets stay visible")
    equal(ns.frames[customIndex]:IsShown(), true, "custom contents survive the switch")
    equal(ns.db.bars[1].x, originalX, "separate position survives the switch")
    ns.DeleteCustomBar(customIndex)

    local profiles = ns.HammerCore.Profiles
    ns.db.bars[1].x = 100
    assert(profiles:SaveAs("Alt"))
    assert(profiles:Switch("Default"))
    profiles:SetPerCharacter(true)
    assert(profiles:Switch("Alt"))
    ns.db.bars[1].x = 300
    ns.db.bars[combinedIndex].categories.quest = false
    UnitName = function() return "Other" end
    equal(profiles:Active(), "Default", "different character uses account default")
    assert(profiles:Switch("Default"))
    equal(ns.db.bars[1].x, 100, "account profile keeps its own position")
    equal(ns.BarHasCategory(combinedIndex, "quest"), true, "account profile keeps its combined categories")
    UnitName = function() return "Test" end
    GetRealmName = function() return "Realm" end
    assert(profiles:Switch(profiles:Active()))
    equal(ns.db.bars[1].x, 300, "character layout restored")
    equal(ns.BarHasCategory(combinedIndex, "quest"), false, "character profile restores its combined categories")

    SlashCmdList.SUNDRY("unlock")
    equal(ns.frames[1].grip:IsShown(), true, "unlock makes each handle visible")
    SlashCmdList.SUNDRY("lock")
    equal(ns.frames[1].grip:IsShown(), false, "lock hides the handles")
end

run(false)
run(true)
run(false, dev2Save())
run(true, dev2Save())
io.write("Sundry Retail and Forever prototype tests passed\n")
