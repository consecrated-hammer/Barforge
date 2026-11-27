package.path = "./tests/hammercore/?.lua;" .. package.path
local wow = require("wow")
local function equal(actual, expected, label)
    if actual ~= expected then
        error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function run(forever)
    wow.Install({ Sundry = { Version = "0.1.0-dev2" } })
    WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, forever and 23 or 1
    SundryDB = nil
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
    }
    local ready = false
    local bag = { {11, 2}, {10, 3}, {11, 4}, {12, 2}, {13, 7}, {14, 1}, {6948, 1}, {15, 1}, {16, 1}, {17, 1} }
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
        GetItemSpell = function(id) if id ~= 16 then return "Use", id + 1000 end end,
    }
    C_TooltipInfo = { GetItemByID = function(id)
        return id == 13 and { lines = { { leftText = "You will become Well Fed for 20 min." } } }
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
    SecureHandlerWrapScript = function(button, _, owner, body)
        local handler = assert(loadstring("return function(self, control, button)\n" .. body .. "\nend"))()
        button.secureClick = function(_, key) handler(button, owner, key) end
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
    equal(wow.LastPrint(), "Sundry v0.1.0-dev2 loaded - type /sundry for settings, /sundry help for commands",
        "standard login line")
    SlashCmdList.SUNDRY("")
    local settings = ns.HammerCore.Settings
    equal(settings:IsShown(), true, "slash command opens settings")
    equal(next(settings.errors), nil, "every page and tab builds")
    local matches = settings:Search("Match conditions", 40)
    assert(#matches >= 14, "every bar has searchable visibility settings")

    local potions = ns.frames[1]
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "higher level potion selected")
    equal(potions.buttons[1].count:GetText(), 6, "stacks merge")
    equal(ns.frames[2].buttons[1]:GetAttribute("item1"), "item:14", "flasks get their own bar")
    equal(ns.frames[3].buttons[1]:GetAttribute("item1"), "item:6948", "bag hearthstone is first")
    equal(ns.frames[4].buttons[1]:GetAttribute("item1"), "item:12", "ordinary food")
    equal(ns.frames[5].buttons[1]:GetAttribute("item1"), "item:13", "Well Fed food")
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

    settings:Select("Custom Bars", "Custom 1")
    local input
    for _, frame in ipairs(wow.frames) do
        if frame.kind == "EditBox" and frame.scripts.OnReceiveDrag and wow.Visible(frame) then input = frame end
    end
    assert(input, "custom entry field exists")
    input:SetText("spell:123")
    local add
    for _, frame in ipairs(wow.frames) do
        if frame:GetText() == "Add entry" and wow.Visible(frame) then add = frame end
    end
    assert(add, "add entry button exists")
    wow.Click(add)
    local custom = ns.frames[11]
    equal(custom.buttons[1]:GetAttribute("spell1"), 123, "custom spell is assigned")
    GetCursorInfo = function() return "item", 14 end
    input.scripts.OnReceiveDrag(input)
    equal(custom.buttons[2]:GetAttribute("item1"), "item:14", "dragged item gets a secure button")
    input.scripts.OnReceiveDrag(input)
    equal(#ns.db.bars[11].entries, 2, "duplicates are rejected")

    ns.db.bars[8].enabled = true
    ns.db.bars[8].combat = "OUT"
    ns.db.bars[8].mount = "ON"
    ns.Refresh()
    local quests = ns.frames[8]
    equal(quests.buttons[1]:GetAttribute("item1"), "item:15", "quest preset shows usable quest items")
    equal(#quests.buttons, 1, "inert quest item stays out")
    assert(quests.driver:find("[combat] hide; [nomounted] hide; show", 1, true))
    equal(quests.driver:find("[petbattle]", 1, true) ~= nil, not forever, "pet battle clause is Retail only")
    ns.db.bars[8].match = "ANY"
    ns.Refresh()
    assert(quests.driver:find("[nocombat] show; [mounted] show; hide", 1, true))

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

    local profiles = ns.HammerCore.Profiles
    ns.db.bars[1].x = 100
    assert(profiles:SaveAs("Alt"))
    assert(profiles:Switch("Default"))
    profiles:SetPerCharacter(true)
    assert(profiles:Switch("Alt"))
    ns.db.bars[1].x = 300
    UnitName = function() return "Other" end
    equal(profiles:Active(), "Default", "different character uses account default")
    assert(profiles:Switch("Default"))
    equal(ns.db.bars[1].x, 100, "account profile keeps its own position")
    UnitName = function() return "Test" end
    GetRealmName = function() return "Realm" end
    assert(profiles:Switch(profiles:Active()))
    equal(ns.db.bars[1].x, 300, "character layout restored")

    SlashCmdList.SUNDRY("unlock")
    equal(ns.frames[1].grip:IsShown(), true, "unlock makes each handle visible")
    SlashCmdList.SUNDRY("lock")
    equal(ns.frames[1].grip:IsShown(), false, "lock hides the handles")
end

run(false)
run(true)
io.write("Sundry Retail and Forever prototype tests passed\n")
