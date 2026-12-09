package.path = "./tests/hammercore/?.lua;" .. package.path
local wow = require("wow")
local function equal(actual, expected, label)
    if actual ~= expected then
        error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

-- First run: the welcome window offers starter bars.
-- The loader below matches test_barforge.lua's run() up to login.
local function load(forever, saved)
    wow.Install({ Barforge = { Version = "0.1.0-dev13" } })
    WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, forever and 23 or 1
    BarforgeDB = saved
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
    local equippedPole
    local fishingSkillMet = false
    local fishingTooltipReady = false
    GetInventorySlotInfo = function(slot)
        if slot == "FishingToolSlot" and not forever then return 30 end
    end
    GetInventoryItemID = function(_, slot)
        if slot == (forever and 16 or 30) then return equippedPole end
    end
    UnitLevel = function() return 20 end
    local bag = { {11, 2}, {10, 3}, {11, 4}, {12, 2}, {13, 7}, {14, 1}, {6948, 1}, {15, 1}, {16, 1}, {17, 1}, {18, 4}, {19, 2}, {20, 5} }
    C_Container = {
        GetContainerNumSlots = function(n) return n == 0 and #bag or 0 end,
        GetContainerItemInfo = function(_, slot)
            local stack = bag[slot]
            return { itemID = stack[1], stackCount = stack[2] }
        end,
    }
    C_Item = {
        GetItemCount = function(id)
            local count = 0
            for _, slot in ipairs(bag) do
                if slot[1] == id then count = count + slot[2] end
            end
            return count
        end,
        GetItemInfo = function(id)
            local entry = catalog[id]
            if not entry or (id == 17 and not ready) then return end
            return entry[1], nil, nil, entry[2], entry[6], nil, nil, nil, entry[5], 134400, nil, entry[3], entry[4]
        end,
        GetItemInfoInstant = function(id)
            local entry = catalog[id]
            if entry then return id, nil, nil, entry[5], 134400, entry[3], entry[4] end
        end,
        IsEquippableItem = function(id) return catalog[id] ~= nil end,
        GetItemSpell = function(id)
            if id == 20 then return "Drink", 1020 end
            if id == 6289 then return "Food", 5004 end
            if id ~= 16 and id ~= 12225 and id ~= 191239 and id ~= 193550 then return "Use", id + 1000 end
        end,
    }
    C_TooltipInfo = { GetItemByID = function(id)
        if id == 6256 or id == 190008 or ((id == 12225 or id == 191239) and fishingTooltipReady) then
            return { lines = { { leftText = "Fishing Pole" } } }
        end
        if id == 45991 then
            return { lines = { { type = 43, leftColor = fishingSkillMet and { r = 1, g = 1, b = 1 }
                or { r = 1, g = 0.1, b = 0.1 } } } }
        end
        if id == 4541 then return { lines = { { leftText = "Use: Restores 243.6 health over 21 sec. Must remain seated while eating." } } } end
        if id == 6289 or id == 414 then return { lines = { { leftText = "Use: Restores 61.2 health over 18 sec. Must remain seated while eating." } } } end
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

    local ns = wow.LoadHammerCore("Libs/HammerCore", "Barforge")
    local toc = forever and "Barforge_Camelot.toc" or "Barforge.toc"
    for line in assert(io.open(toc)):lines() do
        local file = line:match("^(.+%.lua)$")
        if file then assert(loadfile(file))("Barforge", ns) end
    end
    local loader = wow.frames[#wow.frames]
    local function event(name, ...) loader.scripts.OnEvent(loader, name, ...) end
    event("ADDON_LOADED", "Barforge")
    event("PLAYER_ENTERING_WORLD")
    return ns, event
end

local function welcomeOpens(ns)
    local welcome = ns.HammerCore.Welcome
    local frame = welcome.eventFrame
    frame.scripts.OnEvent(frame, "PLAYER_ENTERING_WORLD")
    return welcome:IsShown()
end

local function labels(ns)
    local list = {}
    for _, bar in ipairs(ns.db.bars) do if bar.created then list[#list + 1] = bar.label end end
    return table.concat(list, ",")
end

for _, forever in ipairs({ false, true }) do
    -- A new install: the welcome opens and Done makes Healing and Supplies.
    local ns = load(forever)
    equal(ns.HammerCore.Welcome.Busy(), true, "a new install queues the welcome")
    equal(welcomeOpens(ns), true, "the welcome opens after login")
    equal(ns.HasBars(), false, "no bars until the welcome closes")
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Healing,Supplies", "the default makes Healing and Supplies")
    equal(ns.BarHasCategory(1, "healthPotions"), true, "Healing has health potions")
    equal(ns.BarHasCategory(1, "food"), false, "Healing keeps to healing")
    equal(ns.BarHasCategory(2, "hearth"), true, "Supplies has hearthstones")
    equal(ns.BarHasCategory(2, "stones"), false, "Supplies leaves healthstones to Healing")
    equal(ns.db.bars[2].direction, "UP", "Supplies runs up the side")
    equal(ns.db.starterOffered, true, "the offer is recorded")
    equal(ns.HammerCore.Settings:IsShown(), true, "settings opens on the new bars")
    equal(ns.EditMode:IsActive(), true, "edit mode outlines them for dragging")
    ns.HammerCore.Settings.window:Hide()
    local saved = BarforgeDB
    ns = load(forever, saved)
    equal(ns.HammerCore.Welcome.Busy(), false, "the login offer comes once")
    ns.HammerCore.Welcome:Show(true)
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Healing,Supplies", "setup by hand with bars defaults to Empty")
    ns.HammerCore.Commands.byName.setup.run()
    ns.db.starterChoice = "one"
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Healing,Supplies,Supplies", "the setup command adds the pick alongside")
    equal(ns.db.starterChoice, nil, "the pick isn't remembered")
    ns.HammerCore.Commands.byName.setup.run()
    ns.db.starterChoice = "pair"
    ns.HammerCore.Welcome:Hide()
    assert(ns.db.bars[4].y > ns.db.bars[1].y, "the second Healing bar sits above the first")
    assert(ns.db.bars[5].x < ns.db.bars[2].x, "the second Supplies bar sits to the left of the first")

    -- One bar puts everything together.
    ns = load(forever)
    welcomeOpens(ns)
    ns.db.starterChoice = "one"
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Supplies", "One bar makes a single bar")
    equal(ns.BarHasCategory(1, "stones") and ns.BarHasCategory(1, "mounts"), true, "with everything on it")

    -- Empty makes nothing, opens Bars, and doesn't ask again.
    ns = load(forever)
    welcomeOpens(ns)
    ns.db.starterChoice = "none"
    ns.HammerCore.Welcome:Hide()
    equal(ns.HasBars(), false, "Empty makes no bars")
    equal(ns.HammerCore.Settings:IsShown(), true, "Empty opens settings to add one")
    ns = load(forever, BarforgeDB)
    equal(ns.HammerCore.Welcome.Busy(), false, "Empty isn't asked again")
    ns.HammerCore.Welcome:Show(true)
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Healing,Supplies", "setup by hand later still makes the starters")

    -- Updating with bars: no welcome.  Updating with none: the offer comes.
    ns = load(forever, { bars = { { created = true, label = "Mine", categories = { food = true } } },
        hammerCore = { whatsNewSeen = "1.1.1" } })
    equal(ns.HammerCore.Welcome.Busy(), false, "players with bars aren't offered starters")
    ns = load(forever, { bars = {}, hammerCore = { whatsNewSeen = "1.1.1" } })
    equal(ns.HammerCore.Welcome.Busy(), true, "players without bars get the offer on update")
    welcomeOpens(ns)
    ns.HammerCore.Welcome:Hide()
    equal(labels(ns), "Healing,Supplies", "and get the starter bars")

    -- Dismissed in combat it isn't an answer, so the offer stays.
    ns = load(forever)
    welcomeOpens(ns)
    ns.HammerCore.Welcome.combatHidden = true
    ns.HammerCore.Welcome:Hide()
    ns.HammerCore.Welcome.combatHidden = nil
    equal(ns.HasBars() or ns.db.starterOffered == true, false, "combat's hide makes nothing")
end
io.write("Barforge starter bars tests passed\n")
