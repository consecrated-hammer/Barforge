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
    bars[1].excluded = { potions = { ["item:10"] = { kind = "item", id = 10, label = "Minor Potion" } } }
    return { enabled = true, locked = true, tooltips = false, alternatives = 6, hoverFlyouts = false,
        showHandles = false, handleRightClick = "SETTINGS", bars = bars,
        routes = { potions = 1, stones = 1, flasks = 7, hearth = 3, food = 4, buffFood = 5, mounts = 6,
            toys = 7, quest = 8, bandages = 9, scrolls = 10, enhancements = 10, utility = 0 },
        primaryModes = { potions = "LAST" }, primaryHistory = {} }
end

local function run(forever, saved)
    wow.Install({ Barforge = { Version = "0.1.0-dev13" } })
    local shift, control = false, false
    IsShiftKeyDown = function() return shift end
    IsControlKeyDown = function() return control end
    IsAltKeyDown = function() return false end
    local createFrame, children = CreateFrame, {}
    CreateFrame = function(kind, name, parent, ...)
        local frame = createFrame(kind, name, parent, ...)
        frame.GetObjectType = function() return kind end
        children[frame] = {}
        if children[parent] then
            local siblings = children[parent]
            siblings[#siblings + 1] = frame
        end
        frame.GetChildren = function(self) return unpack(children[self]) end
        return frame
    end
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
    C_MountJournal = C_MountJournal or {}
    C_MountJournal.Pickup = function()
        GetCursorInfo = function() return "companion", 137, "MOUNT" end
    end
    C_MountJournal.GetMountFromSpell = function(spell)
        if spell == 23214 then return 84 end
    end
    C_Spell = { PickupSpell = C_MountJournal.Pickup }
    C_SpellBook = {
        PickupSpellBookItem = function() GetCursorInfo = function() end end,
        GetSpellBookItemInfo = function(slot)
            if slot == 2 then return { spellID = 23214 } end
        end,
    }
    local secureHook = hooksecurefunc
    hooksecurefunc = function(target, method, callback)
        if target == C_MountJournal or target == C_Spell or target == C_SpellBook then
            local original = target[method]
            target[method] = function(...)
                original(...)
                callback(...)
            end
        elseif secureHook then
            secureHook(target, method, callback)
        end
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
    equal(ns.Classify(21, 0, 5, "Mixed recovery", false), "food", "health and mana stay Food even with drinking wording")
    equal(wow.LastPrint(), "Barforge v0.1.0-dev13 loaded - type /barforge for settings, /barforge help for commands",
        "standard login line")
    SlashCmdList.BARFORGE("")
    local settings = ns.HammerCore.Settings
    equal(settings:IsShown(), true, "slash command opens settings")
    equal(next(settings.errors), nil, "every page and tab builds")
    if saved then
        local db = ns.db
        equal(db.bars[2].x, 321, "legacy bar position kept")
        equal(db.bars[3].direction, "DOWN", "legacy vertical layout still grows down")
        equal(ns.BarHasCategory(7, "flasks"), true, "legacy route kept")
        equal(db.primaryModes.potions, "LAST", "legacy priority kept")
        equal(ns.BarHasCategory(7, "elixirs"), true, "elixirs start on the old flasks bar")
        equal(db.primaryModes.healthPotions, "LAST", "split potion categories inherit the potion priority")
        equal(db.bars[1].excluded.healthPotions["item:10"].id, 10, "items hidden from Potions stay hidden from Health potions")
        for _, field in ipairs({ { "tooltips", false }, { "alternatives", 6 }, { "hoverFlyouts", false },
            { "showHandle", false }, { "handleRightClick", "SETTINGS" } }) do
            equal(db.bars[1][field[1]], field[2], "each bar starts from the old shared " .. field[1])
            equal(db.bars[12][field[1]], field[2], "custom bars also start from the old shared " .. field[1])
        end
        equal(db.tooltips, nil, "the shared tooltips setting is retired")
        equal(db.showHandles, nil, "the shared handle setting is retired")
        equal(db.bars[1].excluded.manaPotions["item:10"].id, 10, "items hidden from Potions stay hidden from Mana potions")
        equal(db.bars[12].label, "Mine", "custom bar name kept")
        equal(ns.frames[12].buttons[1]:GetAttribute("spell1"), 123, "custom spell still works")
        if db.bars[16].created then
            equal(ns.BarHasCategory(16, "potions"), true, "category assignments migrate into a plain bar")
            equal(ns.BarHasCategory(1, "potions"), true, "duplicate legacy category carries over")
            local profiles = ns.HammerCore.Profiles
            assert(profiles:Switch("Copy"))
            equal(ns.BarHasCategory(16, "potions"), true, "inactive named profile migrates")
            equal(ns.db.bars[16].size, 48, "combined icon size carries over")
        else
            equal(ns.BarHasCategory(4, "drink"), true, "dev2 drinks follow the Food bar")
            equal(db.bars[15].created, false, "dev2 does not gain a preset bar")
        end
        return
    end

    settings:Select("Bars")
    equal(next(ns.frames), nil, "fresh settings start with no bars")
    equal(ns.editPicker.switch:IsShown(), false, "with no bars the picker only offers Add bar")
    equal(wow.Visible(ns.addBarButton), true, "Add bar sits above the bar picker")
    equal(ns.deleteBarButton:IsShown(), false, "there is nothing to delete without a bar")
    settings.window.GetLeft = function() return 160 end
    settings.window.GetBottom = function() return 100 end
    UIParent.GetCenter = function() return 640, 400 end
    wow.Click(ns.addBarButton)
    assert(ns.db.bars[1].x >= 160 + settings.window:GetWidth() - 640 + 12,
        "new bar is placed in the free space beside settings")
    settings.window.GetLeft, settings.window.GetBottom, UIParent.GetCenter = nil, nil, nil
    equal(ns.selectedBar, 1, "Add bar opens the new bar")
    equal(settings.selected, "Bars", "new bar opens on the same page")
    equal(ns.editPicker.switch:IsShown(), true, "a picked bar shows its on/off switch")
    equal(wow.Visible(ns.categoryPicker), true, "a new bar offers its categories on the same page")
    wow.Click(ns.categoryPicker)
    equal(ns.HammerCore.Menu.items[1].spec.text, "Categories on Bar 1", "the category menu belongs to the new bar")
    ns.HammerCore.Menu:Close()
    equal(settings.selected, "Bars", "choosing categories stays on the bar")
    do
        local wizard = ns.wizardButtons
        equal(wow.Visible(wizard.next), true, "Add bar starts the wizard")
        equal(wow.Visible(wizard.banner), true, "the wizard banner covers the bar picker")
        equal(wow.Visible(ns.addBarButton), false, "the wizard hides Add bar")
        equal(wow.Visible(ns.editPicker), false, "and the bar picker")
        for _, tab in ipairs(settings.tabButtons) do equal(tab:IsShown(), false, "the wizard hides the header tabs") end
        equal(wizard.blurb:GetText():sub(1, 12), "Step 1 of 4.", "the wizard starts on step 1")
        equal(wizard.markers[1].tick:IsShown(), false, "the current step isn't ticked")
        local function lit(tab)
            local count = 0
            for _, item in ipairs(ns.wizardGlows) do
                if item.tab == tab and item.glow:IsShown() then count = count + 1 end
            end
            return count
        end
        local nextGlow
        for _, item in ipairs(ns.wizardGlows) do if item.tab == nil then nextGlow = item.glow end end
        equal(lit("Contents"), 1, "Start from sparkles; Choose categories was already used")
        equal(lit("Layout"), 0, "later steps wait their turn")
        equal(nextGlow:IsShown(), true, "Next sparkles")
        ns.db.wizardSparkle = false
        settings.pages.Bars.hcRefreshAll()
        equal(nextGlow:IsShown(), false, "the sparkle can be switched off")
        ns.db.wizardSparkle = nil
        settings.pages.Bars.hcRefreshAll()
        equal(wow.Visible(ns.wizardStartFrom), true, "Contents offers Start from during the wizard")
        ns.ApplyWizardPreset("travel")
        local bar = ns.db.bars[1]
        equal(bar.label, "Travel", "a preset names an unnamed bar")
        equal(bar.categories.mounts, true, "a preset ticks its categories")
        ns.ApplyWizardPreset("healing")
        equal(bar.categories.mounts, nil, "a new preset replaces the last one's categories")
        equal(bar.label, "Healing", "and its name")
        bar.label = "Mine"
        ns.ApplyWizardPreset("blank")
        equal(bar.label, "Mine", "a preset keeps a name you chose")
        equal(next(bar.categories), nil, "Nothing clears the preset's categories")
        bar.label = nil
        wow.Click(wizard.next)
        equal(settings.pages.Bars.selectedTab, "Layout", "Next moves to Layout")
        equal(lit("Layout"), 2, "Grow from and Icon size sparkle on Layout")
        local growGlow
        for _, item in ipairs(ns.wizardGlows) do
            if item.tab == "Layout" and item.glow:IsShown() and item.glow.parent and item.glow.parent.scripts.OnClick then growGlow = item.glow end
        end
        assert(growGlow, "Grow from has a sparkle")
        growGlow.parent.scripts.OnClick(growGlow.parent)
        settings.pages.Bars.hcRefreshAll()
        equal(lit("Layout"), 1, "a used control stops sparkling")
        equal(lit("Contents"), 0, "Contents stops sparkling once you move on")
        equal(wow.Visible(ns.wizardStartFrom), false, "Start from stays on Contents")
        equal(wizard.markers[1].tick:IsShown(), true, "a finished step is ticked")
        wow.Click(wizard.markers[1])
        equal(settings.pages.Bars.selectedTab, "Contents", "a ticked step can be revisited")
        wow.Click(wizard.next)
        wow.Click(wizard.markers[4])
        equal(settings.pages.Bars.selectedTab, "Layout", "a later step can't be skipped to")
        wow.Click(wizard.back)
        equal(settings.pages.Bars.selectedTab, "Contents", "Back returns to Contents")
        wow.Click(wizard.next); wow.Click(wizard.next); wow.Click(wizard.next)
        equal(wizard.next:GetText(), "Finish", "the last step finishes")
        wow.Click(wizard.next)
        equal(ns.wizard, nil, "Finish ends the wizard")
        equal(bar.created, true, "Finish keeps the bar")
        equal(wow.Visible(ns.addBarButton), true, "Add bar returns after the wizard")
        equal(wow.Visible(wizard.banner), false, "the banner goes after the wizard")
        equal(nextGlow:IsShown(), false, "nothing sparkles after the wizard")
        equal(settings.tabButtons[1]:IsShown(), true, "the header tabs come back")
        equal(wow.Visible(ns.wizardStartFrom), false, "Start from only shows during the wizard")
        wow.Click(ns.addBarButton)
        local second = ns.selectedBar
        equal(ns.wizard.bar, second, "a second bar starts its own wizard")
        wow.Click(wizard.cancel)
        equal(ns.db.bars[second].created, false, "Cancel deletes the new bar")
        equal(ns.selectedBar, 1, "Cancel goes back to an existing bar")
        ns.db.addBarWizard = false
        wow.Click(ns.addBarButton)
        equal(ns.wizard, nil, "the wizard can be switched off")
        ns.DeleteBar(ns.selectedBar)
        ns.db.addBarWizard = nil
        ns.SelectBar(1)
        settings:Select("Bars", "Contents")
    end
    local found = settings:Search("Show Barforge bars", 40)
    equal(#found, 1, "the every-bar switch appears once")
    equal(found[1].page, "Visibility", "on the standard Visibility page, not inside one bar")
    -- The live preview is a window docked to settings, as in Salve. It opens
    -- with settings by default, docked at their top left.
    local previewWindow = ns.Preview.window
    equal(previewWindow:IsShown(), true, "the preview opens with settings by default")
    equal(ns.HammerCore.State().previewDockSide, "LEFT", "it starts docked beside settings")
    equal(ns.HammerCore.State().previewDockOffset, 0, "level with the top of settings")
    equal(settings.headerAction:GetText(), "Hide live preview", "the header button hides it")
    wow.Click(settings.headerAction)
    equal(previewWindow:IsShown(), false, "the header button closes it")
    equal(settings.headerAction:GetText(), "Show live preview", "and offers it again")
    wow.Click(settings.headerAction)
    equal(previewWindow:IsShown(), true, "the header opens the preview window")
    equal(ns.Preview.note:GetText(), "Bar 1  ·  nothing on it yet", "an empty bar previews sample slots")
    equal(ns.Preview.icons[1]:IsShown(), true, "sample slots are drawn")
    ns.SetBarCategory(1, "potions", true)
    equal(ns.Preview.note:GetText(), "Bar 1  ·  hover a + to open its choices, shift-right-click to pin", "the preview follows changes to the bar")
    local previewGroups = ns.PreviewGroups(1)
    local choices = #previewGroups[1].icons - 1
    assert(choices > 0, "the potion fixture has alternatives to preview")
    -- The preview behaves like the bar: hover opens, leaving closes, and
    -- Shift-right-click pins while right-click use is enabled.
    local group = ns.Preview.groups[1]
    equal(#group.choices, math.min(choices, ns.db.bars[1].alternatives), "the flyout holds the bar's number of choices")
    equal(group.choices[1]:IsShown(), false, "flyouts start closed, as on the bar")
    local main = group.main
    main.IsMouseOver = function() return true end
    main.scripts.OnEnter(main)
    equal(group.choices[1]:IsShown(), true, "hovering a + opens its flyout")
    main.IsMouseOver = function() return false end
    main.scripts.OnLeave(main)
    ns.Preview:CheckHover(0.1)
    equal(group.choices[1]:IsShown(), true, "the flyout waits a moment after the pointer leaves")
    ns.Preview:CheckHover(0.3)
    equal(group.choices[1]:IsShown(), false, "then closes")
    main.scripts.OnClick(main, "RightButton")
    equal(group.choices[1]:IsShown(), false, "plain right-click does not pin by default")
    shift = true
    main.scripts.OnClick(main, "RightButton")
    shift = false
    ns.Preview:CheckHover(1)
    equal(group.choices[1]:IsShown(), true, "Shift-right-click pins it open")
    ns.Refresh()
    equal(ns.Preview.groups[1].choices[1]:IsShown(), true, "a pinned flyout survives a refresh")
    main = ns.Preview.groups[1].main
    shift = true
    main.scripts.OnClick(main, "RightButton")
    shift = false
    equal(ns.Preview.groups[1].choices[1]:IsShown(), false, "Shift-right-click again unpins it")
    ns.db.bars[1].hoverFlyouts = false
    ns.Preview:Refresh()
    main = ns.Preview.groups[1].main
    main.scripts.OnEnter(main)
    equal(ns.Preview.groups[1].choices[1]:IsShown(), false, "with hover flyouts off, hovering does nothing")
    ns.db.bars[1].hoverFlyouts = true
    ns.db.bars[1].mouseover = true
    ns.Preview:Refresh()
    equal(ns.Preview.frame:GetAlpha(), 0.18, "Fade until mouseover previews too")
    ns.db.bars[1].fadeOpacity = 40
    ns.Preview:Refresh()
    equal(ns.Preview.frame:GetAlpha(), 0.4, "the preview uses the bar's faded opacity")
    ns.db.bars[1].opacity = 25
    ns.Preview:Refresh()
    equal(ns.Preview.frame:GetAlpha(), 0.25, "fading never makes the preview brighter than bar opacity")
    ns.db.bars[1].mouseover = false
    ns.db.bars[1].opacity = 60
    ns.Preview:Refresh()
    equal(ns.Preview.frame:GetAlpha(), 0.6, "without fading, the configured opacity is used")
    ns.db.bars[1].opacity = nil
    ns.db.bars[1].fadeOpacity = 18
    ns.db.bars[1].mouseover = false
    ns.Preview:Refresh()
    equal(ns.Preview.scrolls, false, "a small bar doesn't scroll")
    equal(ns.Preview.hbar:IsShown() or ns.Preview.vbar:IsShown(), false, "and shows no scroll bars")
    local realWidth = UIParent.GetWidth
    UIParent.GetWidth = function() return 300 end
    ns.Preview:Refresh()
    equal(ns.Preview.scrolls, true, "a preview wider than the screen allows scrolls")
    equal(ns.Preview.hbar:IsShown(), true, "a sideways scroll bar shows when the preview is too wide")
    equal(ns.Preview.vbar:IsShown(), false, "no up-and-down bar when the height fits")
    ns.Preview.viewport.scripts.OnMouseWheel(ns.Preview.viewport, -1)
    equal(ns.Preview.hbar:GetValue(), 40, "the wheel scrolls sideways when only the width overflows, and the bar follows")
    ns.Preview.hbar:SetValue(10)
    equal(ns.Preview.scrollX, 10, "dragging the bar scrolls the preview")
    UIParent.GetWidth = realWidth
    ns.Preview:Refresh()
    do
        local oldTooltip = GameTooltip
        local owner, item
        GameTooltip = {
            SetOwner = function(_, button) owner, item = button, nil end,
            IsOwned = function(_, button) return owner == button end,
            SetItemByID = function(_, id) item = id end,
            SetText = function() end,
            AddLine = function() end,
            Show = function() end,
            Hide = function() owner, item = nil, nil end,
        }
        local frame, edit = ns.frames[1], ns.EditMode.overlays[1]
        local slot = edit.buttons[1]
        slot.scripts.OnEnter(slot)
        equal(item, frame.buttons[1].entry.id, "edit hover describes the actual live item")
        equal(slot:GetAttribute("type1"), nil, "edit slots are never item actions")
        ns.db.bars[1].tooltips = false
        ns.RefreshPreview()
        equal(item, nil, "edit hover respects the per-bar tooltip switch")
        ns.db.bars[1].tooltips = true
        frame:Hide()
        ns.EditMode:Refresh()
        equal(item, ns.PreviewGroups(1)[1].entries[1].id, "hover describes the ghost bar's visible icon")
        slot.scripts.OnLeave(slot)
        equal(owner, nil, "leaving an edit slot dismisses its tooltip")
        frame:Show()
        ns.EditMode:Refresh()
        slot.scripts.OnEnter(slot)
        slot.scripts.OnDragStart(slot)
        equal(owner, nil, "dragging from the icon dismisses its tooltip")
        equal(ns.editDragging, 1, "dragging an icon moves its whole bar")
        edit.GetLeft, edit.GetTop = function() return 700 end, function() return 300 end
        slot.scripts.OnDragStop(slot)
        edit.GetLeft, edit.GetTop = nil, nil
        ns.SelectBar(2)
        wow.Click(slot)
        equal(ns.selectedBar, 1, "clicking the icon still edits the bar")
        local menu = ns.HammerCore.Menu
        local originalOpen = menu.Open
        local menuAnchor
        menu.Open = function(_, _, anchor) menuAnchor = anchor end
        slot.scripts.OnClick(slot, "RightButton")
        equal(menuAnchor, edit, "right-clicking an icon still opens the bar menu")
        menu.Open = originalOpen
        slot.scripts.OnEnter(slot)
        ns.EditMode:CombatStarted()
        equal(owner, nil, "ending edit mode dismisses an icon tooltip")
        ns.RefreshPreview()
        GameTooltip = oldTooltip
    end
    ns.SetBarCategory(1, "potions", false)
    -- Edit mode: with settings open every bar gets an overlay to drag.
    local overlay = ns.EditMode.overlays[1]
    equal(ns.EditMode:IsActive(), true, "settings open puts the bars in edit mode")
    equal(overlay and overlay:IsShown(), true, "the bar has a draggable overlay")
    equal(overlay:GetFrameStrata(), "HIGH", "the overlay sits over the bar, under settings")
    equal(overlay.label:GetText():find("Bar 1", 1, true) ~= nil, true, "the overlay names its bar")
    equal(ns.frames[1].grip:IsShown(), false, "the handle steps aside in edit mode")
    overlay.GetLeft, overlay.GetTop = function() return 700 end, function() return 300 end
    overlay.scripts.OnDragStart(overlay)
    equal(ns.frames[1]:GetAlpha(), 0, "the real bar hides while its overlay moves")
    overlay.scripts.OnDragStop(overlay)
    local cx, cy = UIParent:GetCenter()
    equal(ns.db.bars[1].x, 700 - cx + overlay.firstX, "dropping the overlay saves the new spot")
    equal(ns.db.bars[1].y, 300 - cy + overlay.firstY, "in both directions")
    equal(ns.frames[1]:GetAlpha(), 1, "the bar is back after the drop")
    overlay.GetLeft, overlay.GetTop = nil, nil
    ns.SelectBar(2)
    wow.Click(overlay)
    equal(ns.selectedBar, 1, "clicking an overlay opens its bar")
    combat = true
    event("PLAYER_REGEN_DISABLED")
    equal(overlay:IsShown(), false, "combat drops edit mode")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(overlay:IsShown(), true, "and it comes back after combat")
    ns.db.editWithSettings = false
    ns.RefreshPreview()
    equal(overlay:IsShown(), false, "Move bars while settings is open can be turned off")
    equal(ns.frames[1].grip:IsShown(), true, "the handle returns with edit mode off")
    wow.Click(ns.Preview.onScreen)
    equal(ns.settingsPreview:IsShown(), true, "Show on screen too draws the bar where it sits")
    wow.Click(ns.Preview.onScreen)
    equal(ns.settingsPreview:IsShown(), false, "and stops again")
    ns.db.editWithSettings = true
    ns.RefreshPreview()
    local found = settings:Search("Move bars while settings is open", 40)
    equal(#found, 1, "the edit mode switch is searchable")
    equal(found[1].page, "Visibility", "on the Visibility page")
    settings.window:Hide()
    equal(previewWindow:IsShown(), false, "closing settings closes the preview")
    equal(overlay:IsShown(), false, "closing settings ends edit mode")
    do
        ns.SetBarCategory(1, "potions", true)
        local bar, button = ns.db.bars[1], ns.frames[1].buttons[1]
        local oldX, oldY = bar.x, bar.y
        equal(button:GetAttribute("shift-type1"), "", "Shift-left reserves the move gesture")
        button.scripts.OnMouseDown(button, "LeftButton")
        equal(overlay:IsShown(), false, "unmodified clicks leave the bar alone")
        shift = true
        button.scripts.OnMouseDown(button, "RightButton")
        equal(overlay:IsShown(), false, "Shift-right is still available to pin flyouts")
        button.scripts.OnMouseDown(button, "LeftButton")
        equal(overlay:IsShown(), true, "Shift-left selects the bar")
        equal(overlay:IsMouseEnabled(), false, "the highlight leaves the mouse with the button")
        shift = false
        button.scripts.OnMouseUp(button, "LeftButton")
        button.scripts.PreClick(button, "LeftButton", false)
        equal(button:GetAttribute("type1"), "", "releasing Shift first still suppresses the action")
        button.scripts.PostClick(button, "LeftButton", false)
        equal(button:GetAttribute("type1"), "item", "normal use resumes after the click")
        equal(overlay:IsShown(), false, "a click clears the highlight")
        equal(bar.x, oldX, "a click keeps the position")
        shift = true
        button.scripts.OnMouseDown(button, "LeftButton")
        button.scripts.OnDragStart(button)
        equal(ns.editDragging, 1, "the bar moves from its button")
        overlay.GetLeft, overlay.GetTop = function() return 680 end, function() return 290 end
        local cx, cy = UIParent:GetCenter()
        button.scripts.OnDragStop(button)
        equal(bar.x, 680 - cx + overlay.firstX, "Shift-drag saves the first icon position")
        equal(bar.y, 290 - cy + overlay.firstY, "Shift-drag saves both axes")
        equal(overlay:IsShown(), false, "dropping clears the highlight")
        button.scripts.OnMouseDown(button, "LeftButton")
        button.scripts.OnDragStart(button)
        combat = true
        event("PLAYER_REGEN_DISABLED")
        equal(ns.editDragging, nil, "combat cancels a Shift-drag")
        equal(overlay:IsShown(), false, "combat hides the highlight")
        button.scripts.OnMouseDown(button, "LeftButton")
        equal(overlay:IsShown(), false, "Shift-drag cannot start in combat")
        combat, shift = false, false
        event("PLAYER_REGEN_ENABLED")
        overlay.GetLeft, overlay.GetTop = nil, nil
        bar.x, bar.y = oldX, oldY
        bar.shiftDrag = false
        ns.Refresh()
        equal(button:GetAttribute("shift-type1"), nil, "turning Shift-drag off restores Shift-left use")
        bar.shiftDrag = nil
        ns.SetBarCategory(1, "potions", false)
    end
    settings:Show("Bars")
    equal(previewWindow:IsShown(), true, "Open with settings reopens it")
    wow.Click(ns.Preview.openWith)
    equal(ns.db.previewWindowOpen, false, "Open with settings can be turned off")
    settings.window:Hide()
    settings:Show("Bars")
    equal(previewWindow:IsShown(), false, "then settings open without it")
    wow.Click(ns.Preview.openWith)
    assert(#settings:Search("Show when", 40) >= 1, "bar visibility settings are searchable")
    assert(#settings:Search("Icon size", 40) >= 1, "icon size is searchable")
    assert(#settings:Search("Grow from", 40) >= 1, "growth setting is searchable")
    local created = { [1] = { "Potions", "potions", "stones" }, [2] = { "Flasks", "flasks" },
        [3] = { "Hearths", "hearth" }, [4] = { "Food", "food" }, [5] = { "Buff Food", "buffFood" },
        [6] = { "Mounts", "mounts" }, [7] = { "Toys", "toys" }, [8] = { "Quests", "quest" },
        [9] = { "First Aid", "bandages" }, [10] = { "Utility", "scrolls" }, [15] = { "Drink", "drink" } }
    for index, fields in pairs(created) do
        local bar = ns.db.bars[index]
        bar.created, bar.label, bar.enabled = true, fields[1], index <= 5 or index == 15
        for i = 2, #fields do bar.categories[fields[i]] = true end
    end
    ns.Refresh()
    local potions = ns.frames[1]
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "higher level potion selected")
    equal(potions.buttons[1].count:GetText(), 6, "stacks merge")
    equal(ns.frames[2].buttons[1].count:GetText(), 1, "a single item shows its count")
    local alternativeCount = potions.flyouts.potions.buttons[1]
    do
        -- Edit mode: hovering a live icon opens its real flyout.
        ns.EditMode:Refresh()
        local edit, panel = ns.EditMode.overlays[1], potions.flyouts.potions
        local icon = edit.buttons[1]
        panel:Hide()
        icon.scripts.OnEnter(icon)
        equal(panel:IsShown(), true, "hovering an icon in Edit Mode opens its flyout")
        icon.IsMouseOver = function() return true end
        ns.EditMode.flyoutWatcher.scripts.OnUpdate(ns.EditMode.flyoutWatcher, 1)
        equal(panel:IsShown(), true, "the flyout stays while the pointer is on the icon")
        icon.IsMouseOver = nil
        ns.EditMode.flyoutWatcher.scripts.OnUpdate(ns.EditMode.flyoutWatcher, 0.1)
        equal(panel:IsShown(), true, "it waits a moment after the pointer leaves")
        ns.EditMode.flyoutWatcher.scripts.OnUpdate(ns.EditMode.flyoutWatcher, 0.2)
        equal(panel:IsShown(), false, "then closes")
        ns.db.bars[1].hoverFlyouts = false
        icon.scripts.OnEnter(icon)
        equal(panel:IsShown(), false, "it follows the bar's Show choices on hover")
        ns.db.bars[1].hoverFlyouts = nil
        icon.scripts.OnEnter(icon)
        icon.scripts.OnDragStart(icon)
        equal(panel:IsShown(), false, "dragging the bar closes it")
        icon.scripts.OnDragStop(icon)
        if GameTooltip then GameTooltip:Hide() end
    end
    do
        local textureAPI = C_Texture
        local previousBar, previewShown = ns.selectedBar, ns.Preview:IsShown()
        ns.SelectBar(1)
        ns.Preview:Show()
        C_Texture = { GetAtlasInfo = function(atlas)
            if atlas:find("^UI%-HUD%-ActionBar%-IconFrame") then return {} end
        end }
        equal(potions.buttons[1].outlineStyle, "BARFORGE", "existing bars keep their outline")
        ns.db.bars[1].buttonOutline = "BLIZZARD"
        ns.Refresh()
        equal(potions.buttons[1].hcActionFrame:IsShown(), true, "Blizzard outline draws on live buttons")
        equal(alternativeCount.hcActionFrame:IsShown(), true, "Blizzard outline draws on flyout choices")
        equal(ns.Preview.groups[1].main.hcActionFrame:IsShown(), true, "Blizzard outline draws in the live preview")
        potions:Hide()
        ns.EditMode:Refresh()
        equal(ns.EditMode.overlays[1].buttons[1].art.hcActionFrame:IsShown(), true, "hidden bars use the same outline in Edit Mode")
        potions:Show()
        ns.db.bars[1].buttonOutline = "NONE"
        ns.Refresh()
        equal(potions.buttons[1].hcActionFrame:IsShown(), false, "None removes the Blizzard outline")
        equal(potions.buttons[1].backdrop.edgeFile, nil, "None leaves no flat edge")
        ns.db.bars[1].buttonOutline = "SOFT"
        ns.Refresh()
        equal(potions.buttons[1].outlineStyle, "SOFT", "icon styles reach live buttons")
        equal(next(potions.buttons[1].icon.masks) ~= nil, true, "Soft rounds the icon")
        equal(ns.Preview.groups[1].main.outlineStyle, "SOFT", "and the preview")

        local oldLibStub, groups = LibStub, {}
        local masque = {}
        function masque:Group(addon, label, id)
            equal(addon, "Barforge", "Masque settings appear under Barforge")
            assert(not groups[id], "a bar reuses its Masque group")
            local group = { label = label, buttons = {}, reskins = 0 }
            function group:AddButton(button, regions) self.buttons[button] = regions end
            function group:RemoveButton(button) self.buttons[button] = nil end
            function group:ReSkin(button)
                assert(self.buttons[button], "only registered buttons are reskinned")
                self.reskins = self.reskins + 1
            end
            function group:SetName(name) self.label = name end
            groups[id] = group
            return group
        end
        LibStub = nil
        ns.db.bars[1].buttonOutline = "MASQUE"
        ns.Refresh()
        local main = potions.buttons[1]
        equal(main.outlineStyle, "BARFORGE", "an unavailable Masque style falls back")
        equal(ns.db.bars[1].buttonOutline, "MASQUE", "fallback preserves the saved choice")
        local originalIcon, originalCooldown = main.icon, main.cooldown
        local leftAction, rightAction = main:GetAttribute("item1"), main:GetAttribute("item2")
        LibStub = function(name) if name == "Masque" then return masque end end
        event("ADDON_LOADED", "Masque")
        local group = assert(groups["bar-1"])
        local previewMain = ns.Preview.groups[1].main
        for _, button in ipairs({ main, alternativeCount, previewMain, ns.Preview.groups[1].choices[1] }) do
            local art = button.hcMasque.frame
            equal(group.buttons[art].Icon, button.icon, "live and preview buttons share their bar's skin")
            equal(art:IsMouseEnabled(), false, "the Masque art cannot intercept input")
        end
        equal(group.buttons[main.hcMasque.frame].Cooldown, main.cooldown, "live cooldowns use the skinned region")
        equal(main:GetAttribute("item1"), leftAction, "skinning preserves the secure left-click action")
        equal(main:GetAttribute("item2"), rightAction, "skinning preserves the secure right-click action")
        local bar, otherBar = ns.db.bars[1], ns.db.bars[2]
        local oldLabel, oldSize = bar.label, bar.size
        bar.label, bar.size, otherBar.buttonOutline = "Renamed", 44, "MASQUE"
        local otherFrame = ns.frames[2]
        local oldCount = #otherFrame.buttons
        otherBar.entries[#otherBar.entries + 1] = { kind = "item", id = 15 }
        ns.Refresh()
        local fresh = assert(otherFrame.buttons[oldCount + 1])
        equal(fresh.outlineStyle, "MASQUE", "a new live button starts directly in Masque")
        equal(fresh.hcMasque.icon:GetPoint(), "TOPLEFT", "a fresh skinned button's label anchor has bounds")
        table.remove(otherBar.entries)
        equal(group.label, "Renamed", "renaming keeps the same skin group")
        assert(group.reskins > 0, "resizing reapplies the skin")
        local art = main.hcMasque.frame
        equal(art:GetWidth(), 44, "the skin art carries the button's size before layout runs")
        equal(art:GetHeight(), 44, "the skin art height matches the button")
        equal(art.points[1][1], "CENTER", "the skin art is centred rather than sized by anchors")
        assert(previewMain.marker:GetParent():GetFrameLevel() > previewMain.hcMasque.frame:GetFrameLevel(),
            "the preview flyout marker sits above the skin")
        combat = true
        ns.SelectBar(2)
        equal(group.buttons[previewMain.hcMasque.frame], nil, "switching previews removes stale group membership")
        equal(previewMain.hcMasque.group, groups["bar-2"], "the preview adopts the selected bar's group")
        ns.Preview:Hide()
        equal(previewMain.hcMasque.group, nil, "closing the preview unregisters its buttons")
        combat = false
        bar.label, bar.size, otherBar.buttonOutline = oldLabel, oldSize, "BARFORGE"
        ns.SelectBar(1)
        ns.Preview:Show()
        ns.db.bars[1].buttonOutline = "BLIZZARD"
        ns.Refresh()
        equal(group.buttons[main.hcMasque.frame], nil, "switching outlines unregisters the live button")
        equal(main.hcMasque.frame:IsShown(), false, "the entire Masque art is hidden after switching")
        equal(main.icon, originalIcon, "the built-in icon is restored")
        equal(main.cooldown, originalCooldown, "the built-in cooldown is restored")
        equal(main.hcActionFrame:IsShown(), true, "the selected built-in outline is restored")
        LibStub = oldLibStub
        ns.db.bars[1].buttonOutline = "BARFORGE"
        ns.Refresh()
        C_Texture = textureAPI
        if not previewShown then ns.Preview:Hide() end
        ns.SelectBar(previousBar)
    end
    equal(alternativeCount.count:GetText(), 3, "the flyout shows its own stack count")
    bag[2][2] = 1
    event("BAG_UPDATE_COOLDOWN")
    equal(alternativeCount.count:GetText(), 1, "a flyout shows a count of one")
    for _, button in ipairs({ potions.buttons[1], alternativeCount }) do
        local labels = button.count:GetParent()
        assert(labels:GetFrameLevel() > button.cooldown:GetFrameLevel(), "counts sit above cooldowns")
        equal(labels:IsMouseEnabled(), false, "count overlay leaves hover and clicks to the button")
    end
    bag[2][2] = 0
    event("BAG_UPDATE_COOLDOWN")
    equal(alternativeCount.count:GetText(), 0, "a depleted assigned item shows zero while awaiting refresh")
    bag[2][2] = 3
    event("BAG_UPDATE_COOLDOWN")
    equal(ns.frames[2].buttons[1]:GetAttribute("item1"), "item:14", "flasks get their own bar")
    equal(ns.frames[3].buttons[1]:GetAttribute("item1"), "item:6948", "bag hearthstone is first")
    equal(ns.frames[4].buttons[1]:GetAttribute("item1"), "item:19", "food that restores the most leads, and food with mana stays Food")
    equal(ns.frames[5].buttons[1]:GetAttribute("item1"), "item:13", "Well Fed food")
    equal(ns.frames[15].buttons[1]:GetAttribute("item1"), "item:18", "mana-only drink gets the Drink bar")
    equal(ns.frames[15].flyouts.drink.buttons[1]:GetAttribute("item1"), "item:20", "drink found by its use spell")
    equal(ns.frames[4].flyouts.food.buttons[1]:GetAttribute("item1"), "item:12", "ordinary food is the alternative")
    equal(#ns.frames[4].flyouts.food.buttons, 1, "drinks are not offered as food")
    local foodList
    catalog[6289] = { "Raw Longjaw Mud Snapper", 15, forever and 7 or 0, 0 }
    catalog[414] = { "Dalaran Sharp", 15, 0, 5 }
    bag[#bag + 1] = { 414, 5 }
    bag[#bag + 1] = { 6289, 2 }
    ns.Refresh()
    -- Rank among the tied pair only; better food elsewhere in the bags leads.
    local function tied()
        local list = {}
        for _, entry in ipairs(ns.currentInventory.food) do
            if entry.id == 6289 or entry.id == 414 then list[#list + 1] = entry end
        end
        return list
    end
    foodList = tied()
    if forever then
        -- Raw fish is a cooking reagent there, so prepared food goes first.
        equal(foodList[1].id, 414, "prepared food beats an edible reagent of the same level")
        equal(foodList[2].id, 6289, "edible raw fish and cheese share Food")
    else
        equal(foodList[1].id, 6289, "smaller stack wins the item-level tie")
        equal(foodList[2].id, 414, "edible raw fish and cheese share Food")
    end
    equal(#ns.currentInventory.food, 4, "fish and cheese join the one Food list")
    equal(#ns.currentInventory.utility, 0, "edible raw fish does not get a separate utility cell")
    bag[#bag][2] = 5
    ns.Refresh()
    equal(tied()[1].id, 414, "lower item ID breaks a tie in both level and count")
    -- Food that restores more health goes first, whatever its stack size.
    catalog[4541] = { "Freshly Baked Bread", 15, 0, 5 }
    bag[#bag + 1] = { 4541, 20 }
    ns.Refresh()
    local order = {}
    for index, entry in ipairs(ns.currentInventory.food) do order[entry.id] = index end
    assert(order[4541] < order[6289] and order[4541] < order[414], "bread that restores more beats fish and cheese despite its larger stack")
    assert(order[19] < order[4541], "the food that restores the most is the default")
    table.remove(bag)
    table.remove(bag)
    table.remove(bag)
    ns.Refresh()
    local _, _, _, drinkX, drinkY = ns.frames[15]:GetPoint()
    local _, _, _, foodX, foodY = ns.frames[4]:GetPoint()
    assert(drinkX ~= foodX or drinkY ~= foodY, "Drink has its own position")
    do
        -- A row of choices on the bar: one button per food, no flyout.
        local foodBar, foods = ns.frames[4], #ns.currentInventory.food
        assert(foods >= 2, "the food bar has alternatives to lay out")
        local size = ns.db.bars[4].size
        equal(foodBar.used, 1, "food starts as one button with a flyout")
        equal(foodBar.buttons[1]:GetAttribute("barforgeFlyout"), "food", "the food button opens a flyout")
        equal(foodBar:GetWidth(), size, "one button wide")
        ns.SetShowsEveryItem(4, "category:food", true)
        equal(foodBar.used, foods, "every food gets its own button")
        equal(foodBar.buttons[1]:GetAttribute("barforgeFlyout"), nil, "expanded buttons have no flyout")
        equal(foodBar.buttons[1].flyoutKey, nil, "and forget the old flyout key")
        equal(foodBar.buttons[2]:GetAttribute("item1"), "item:" .. ns.currentInventory.food[2].id, "the alternative sits on the bar")
        equal(foodBar:GetWidth(), foods * size + (foods - 1) * 4, "default spacing is 4 px")
        equal(#ns.PreviewGroups(4), foods, "the preview lays out every item too")
        local config = ns.db.bars[4]
        local oldDirection = config.flyout
        config.flyout = "UP"
        ns.Refresh()
        local _, _, _, firstX, firstY = foodBar.buttons[1]:GetPoint()
        local _, _, _, nextX, nextY = foodBar.buttons[2]:GetPoint()
        equal(nextX, firstX, "upward choices share a column")
        equal(nextY - firstY, size + 4, "flyout direction controls the row")
        equal(foodBar:GetHeight(), foods * size + (foods - 1) * 4, "bar bounds include the column")
        local geometry = ns.BarGeometry
        local mixed = geometry.layout({ size = size, direction = "RIGHT", flyout = "LEFT" }, 5, 0, 0,
            { {}, { rowCount = 3 }, {}, {}, {} })
        local before = geometry.offset(mixed, 1)
        local start = geometry.offset(mixed, 2)
        local last = geometry.offset(mixed, 4)
        local after = geometry.offset(mixed, 5)
        equal(start - last, 2 * (size + 4), "a mixed row can extend against bar growth")
        equal(last - before, size + 4, "a backward row clears the preceding button")
        equal(after - start, size + 4, "the next button clears the backward row")
        local upward = geometry.layout({ size = size, direction = "RIGHT", flyout = "UP" }, 2, 0, 0,
            { { rowCount = 2 }, {} })
        assert(upward.gripY + geometry.HANDLE_SIZE <= -upward.height, "an upward row clears the start handle")
        config.flyout = oldDirection
        ns.db.bars[4].spacing = 0
        ns.Refresh()
        equal(foodBar:GetWidth(), foods * size, "no spacing packs the buttons together")
        ns.db.bars[4].spacing = 99
        ns.Refresh()
        equal(foodBar:GetWidth(), foods * size + (foods - 1) * ns.maxButtonSpacing, "spacing is capped")
        ns.db.bars[4].spacing = 4
        local oldLimit = ns.db.bars[4].alternatives
        ns.db.bars[4].alternatives = 1
        ns.Refresh()
        equal(foodBar.used, 2, "the flyout choices limit caps every-item buttons")
        ns.db.bars[4].alternatives = oldLimit
        ns.SetShowsEveryItem(4, "category:food", false)
        equal(foodBar.used, 1, "back to a flyout")
        equal(foodBar.buttons[1]:GetAttribute("barforgeFlyout"), "food", "and its flyout returns")
        equal(ns.FadeAlpha({}), 0.18, "faded bars default to 18%")
        equal(ns.FadeAlpha({ fadeOpacity = 150 }), 1, "faded opacity is capped at 100%")
    end
    equal(ns.frames[8], nil, "optional preset starts disabled")
    local _, _, _, potionX = potions:GetPoint()
    local _, _, _, flaskX = ns.frames[2]:GetPoint()
    assert(potionX ~= flaskX, "bar anchors are independent")

    do
        local owner = potions.buttons[1]
        local screenRight = UIParent.GetRight
        UIParent.GetRight = function() return 1200 end
        owner.GetLeft, owner.GetRight = function() return 1150 end, function() return 1192 end
        equal(ns.TooltipAnchor(owner), "ANCHOR_LEFT", "tooltips face inward at the right edge")
        owner.GetLeft, owner.GetRight = function() return 8 end, function() return 50 end
        equal(ns.TooltipAnchor(owner, "ANCHOR_LEFT"), "ANCHOR_RIGHT", "tooltips face inward at the left edge")
        owner.GetLeft, owner.GetRight = function() return 500 end, function() return 542 end
        equal(ns.TooltipAnchor(owner, "ANCHOR_LEFT"), "ANCHOR_LEFT", "tooltips prefer the side away from flyouts")
        owner.GetLeft, owner.GetRight = nil, nil
        UIParent.GetRight = screenRight
    end
    local flyout = potions.flyouts.potions
    equal(potions:GetFrameStrata(), "LOW", "bars default to Low")
    ns.db.bars[1].strata = "BACKGROUND"
    ns.Refresh()
    equal(potions:GetFrameStrata(), "BACKGROUND", "display level changes the bar")
    equal(potions.buttons[1]:GetFrameStrata(), "BACKGROUND", "primary buttons follow the display level")
    equal(flyout:GetFrameStrata(), "BACKGROUND", "existing flyouts follow the display level")
    equal(flyout.buttons[1]:GetFrameStrata(), "BACKGROUND", "flyout buttons follow the display level")
    equal(potions.grip:GetFrameStrata(), "BACKGROUND", "handles follow the display level")
    ns.db.bars[1].strata = nil
    ns.Refresh()
    equal(flyout:IsShown(), false, "flyout starts closed")
    equal(potions.buttons[1]:GetAttribute("item2"), potions.buttons[1]:GetAttribute("item1"), "both clicks use the same entry by default")
    equal(potions.buttons[1]:GetAttribute("shift-type2"), "", "pinning suppresses the secure use action")
    combat = true
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), false, "plain right-click uses the entry without pinning")
    shift, control = true, true
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), false, "adding another modifier does not pin the flyout")
    control = false
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), true, "secure Shift-right-click opens flyout")
    equal(flyout.buttons[1]:GetAttribute("item1"), "item:10", "alternate has its own secure action")
    equal(flyout.buttons[1]:GetAttribute("item2"), "item:10", "alternates can also be used with right-click")
    equal(flyout.buttons[1]:GetAttribute("shift-type2"), nil, "alternates do not reserve a pin gesture")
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
    shift = false
    potions:SetAttribute("barforgeHover", false)
    potions.buttons[1].secure.OnEnter(potions.buttons[1])
    equal(flyout:IsShown(), false, "hover can be turned off")
    potions:SetAttribute("barforgeHover", true)
    equal(ns.frames[2].buttons[1]:GetAttribute("barforgeFlyout"), nil, "a single choice has no flyout")
    ns.frames[2].buttons[1].secure.OnEnter(ns.frames[2].buttons[1])
    ready = true
    event("GET_ITEM_INFO_RECEIVED", 17, true)
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "combat keeps previous action")
    equal(ns.pendingRefresh, true, "new item is queued")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "queued action assigned after combat")

    local config = ns.db.bars[1]
    config.clickLeft = false
    ns.Refresh()
    equal(potions.buttons[1]:GetAttribute("type1"), nil, "left-click use can be turned off independently")
    equal(potions.buttons[1]:GetAttribute("item2"), "item:17", "right-click remains enabled")
    config.clickLeft, config.clickRight = true, false
    ns.Refresh()
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "left-click still uses the entry")
    equal(potions.buttons[1]:GetAttribute("type2"), nil, "disabled right-click cannot use the entry")
    equal(flyout.buttons[1]:GetAttribute("type2"), nil, "disabled right-click applies to flyout choices too")
    potions.buttons[1]:secureClick("RightButton")
    equal(flyout:IsShown(), true, "plain right-click pins when right-click use is off")
    potions.buttons[1]:secureClick("RightButton")
    config.clickRight = true
    ns.Refresh()

    ns.db.primaryModes.potions = "LAST"
    local alternative = potions.flyouts.potions.buttons[2]
    equal(alternative:GetAttribute("item1"), "item:10", "lower priority remains in the flyout")
    alternative.scripts.PreClick(alternative, "RightButton")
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

    local function menuChoice(label)
        for _, row in ipairs(ns.HammerCore.Menu.items) do
            if row:IsShown() and row.spec.text == label then return wow.Click(row) end
        end
        error("missing menu choice " .. label)
    end
    -- Category menu entries read "Flasks  (1)" while something is in the bags.
    local function menuStarting(prefix)
        for _, row in ipairs(ns.HammerCore.Menu.items) do
            if row:IsShown() and row.spec.text:sub(1, #prefix) == prefix then return row end
        end
        error("missing menu choice starting " .. prefix)
    end
    local function assign(key, index)
        local label
        for _, category in ipairs(ns.categories) do if category.key == key then label = category.label end end
        ns.OpenCategoryMenu(index)
        wow.Click(menuStarting(label))
        ns.HammerCore.Menu:Close()
    end
    assign("flasks", 1)
    equal(ns.BarHasCategory(1, "flasks"), true, "the bar's category menu adds a category")
    equal(ns.BarHasCategory(2, "flasks"), true, "another bar keeps the same category")
    equal(potions.buttons[2]:GetAttribute("item1"), "item:14", "second category gets a secure button")
    ns.OpenCategoryMenu(1)
    equal(menuStarting("Flasks").spec.checked, true, "the menu ticks categories already on the bar")
    wow.Click(menuStarting("Flasks"))
    equal(ns.BarHasCategory(1, "flasks"), false, "the category menu also removes a category")
    equal(menuStarting("Flasks").spec.checked, false, "the menu reopens with the new state")
    ns.HammerCore.Menu:Close()
    settings:Select("Categories")
    equal(ns.categoryOptions.flasks.bars:GetText(), "On Flasks", "Categories shows which bar uses a category")
    -- The Bars menu on a category ticks it onto any number of bars.
    ns.OpenCategoryBars("flasks")
    menuChoice("Potions")
    equal(ns.BarHasCategory(1, "flasks"), true, "the category's Bars menu adds it to a bar")
    equal(ns.categoryOptions.flasks.bars:GetText(), "On 2 bars", "more than one bar shows a count")
    menuChoice("Potions")
    equal(ns.BarHasCategory(1, "flasks"), false, "the menu reopens and removes it again")
    ns.HammerCore.Menu:Close()
    -- Each category's options say what best means for it; Toys also picks which toys.
    assert(ns.categoryOptions.food.options.hcHint():find("Restores most", 1, true), "food names its best-first order")
    assert(ns.categoryOptions.healthPotions.options.hcHint():find("Heals most", 1, true), "health potions name their order")
    local _, gearAnchor = ns.categoryOptions.food.options:GetPoint()
    equal(gearAnchor, ns.categoryOptions.food.bars, "the options gear sits beside the Bars selector")
    wow.Click(ns.categoryOptions.toys.options)
    menuChoice("Favourites only")
    equal(ns.db.toyMode, "FAVOURITES", "the Toys row sets which toys show")
    assert(ns.categoryOptions.toys.options.hcHint():find("Favourites only", 1, true), "the Toys gear shows its toy choice")
    wow.Click(ns.categoryOptions.toys.options)
    menuChoice("Shuffle after use")
    equal(ns.db.primaryModes.toys, "SHUFFLE", "the same menu sets what shows first")
    assert(ns.categoryOptions.toys.options.hcHint():find("Favourites only, shuffled", 1, true), "the Toys gear sums up both")
    wow.Click(ns.categoryOptions.food.options)
    for _, row in ipairs(ns.HammerCore.Menu.items) do
        assert(not (row:IsShown() and (row.spec.text == "Favourites only" or row.spec.text == "Auto-equip fishing pole")),
            "the gear only shows options for its category")
    end
    ns.HammerCore.Menu:Close()
    ns.db.toyMode, ns.db.primaryModes.toys = "AUTO", nil
    ns.Refresh()

    settings:Select("Bars")
    wow.Click(ns.addBarButton)
    equal(ns.selectedBar, 11, "new custom bar takes the first free slot")
    equal(ns.db.bars[11].enabled, true, "new custom bar is on")
    equal(settings.selected, "Bars", "new custom bar opens on the Bars page")
    equal(settings.pages.Bars.selectedTab, "Contents", "editor opens on contents")
    equal(wow.Visible(ns.dropZone), true, "custom bar shows the drop zone")
    assert(#settings:Search("Pick something you own", 40) >= 1, "owned picker is searchable for a custom bar")
    equal(wow.Visible(ns.buttonRows[1]), false, "empty bar has no button rows")
    equal(ns.editPicker.pick:GetText(), ns.BarLabel(11), "the picker shows the new bar")
    settings:Select("Bars", "Contents")
    ns.entryInput:SetText("spell:123")
    wow.Click(ns.entryAdd)
    local custom = ns.frames[11]
    equal(custom.buttons[1]:GetAttribute("spell1"), 123, "custom spell is assigned")
    GetCursorInfo = function() return "item", 14 end
    ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
    equal(custom.buttons[2]:GetAttribute("item1"), "item:14", "dragged item gets a secure button")
    ns.dropZone.scripts.OnMouseUp(ns.dropZone, "LeftButton")
    equal(#ns.db.bars[11].entries, 2, "duplicates are rejected")
    GetCursorInfo = function() end
    ns.entryInput:SetText("|cffffffff|Hitem:12:0:0|h[Cheese]|h|r")
    ns.entryInput.scripts.OnEnterPressed(ns.entryInput)
    equal(custom.buttons[3]:GetAttribute("item1"), "item:12", "pasted link adds an item")
    equal(wow.Visible(ns.buttonRows[3]), true, "each entry gets a row")
    wow.Click(ns.buttonRows[3].up)
    equal(custom.buttons[2]:GetAttribute("item1"), "item:12", "earlier moves a button up the bar")
    wow.Click(ns.buttonRows[1].remove)
    equal(#ns.db.bars[11].entries, 2, "remove takes the entry off")
    equal(custom.buttons[1]:GetAttribute("item1"), "item:12", "remaining entries keep their order")
    equal(ns.ParseEntry("nonsense:5"), nil, "unknown kinds are rejected")
    equal(select(2, ns.ParseEntry("6948")), 6948, "a bare number is an item")
    equal(ns.ParseEntry("item:99"), forever and "item" or "toy", "a learned toy is used from the Toy Box")
    equal(ns.BarSummary(11), "2 manual entries", "custom summary counts entries")
    assert(ns.BarSummary(1):find("Other potions, Healthstones", 1, true), "preset summary lists its categories")
    do
        local oldJournal, oldOutfits = C_MountJournal, C_TransmogOutfitInfo
        local outfit = { outfitID = 501, playerFacingOutfitIndex = 3, name = "Seafarer", icon = 132344 }
        local second = { outfitID = 901, playerFacingOutfitIndex = 1, name = "Rider", icon = 132345 }
        local summons = {}
        C_MountJournal = {
            Pickup = oldJournal.Pickup,
            GetMountFromSpell = function(spell)
                if spell == 107203 then return 439 end
                return oldJournal.GetMountFromSpell(spell)
            end,
            SummonByID = function(id) summons[#summons + 1] = id end,
            GetMountInfoByID = function(id)
                if id == 28 then return "Warband mount", 456, 132344, nil, nil, nil, nil, nil, nil, nil, true end
                if id == 439 then return "Tyrael's Charger", 107203, 574565, nil, nil, nil, nil, nil, nil, nil, true end
                if id == 84 then return "Charger", 23214, 132345, nil, nil, nil, nil, nil, nil, nil, true end
                if id == 137 then return "Swift Red Gryphon", 32289, 132344, nil, nil, nil, nil, nil, nil, nil, true end
            end,
            GetDisplayedMountInfo = function(index)
                if index == 5 then return "Charger", 23214, 132345 end
                if index == 8 then return "Another mount", 459, 132345 end
            end,
        }
        C_TransmogOutfitInfo = {
            GetOutfitsInfo = function() return { outfit, second } end,
            GetOutfitInfo = function(id) if id == outfit.outfitID then return outfit end end,
            ChangeToOutfit = function() error("only the native secure action should switch outfits") end,
        }
        equal(ns.OutfitEntries()[1].name, "Rider", "outfits are listed in slot order")
        GetCursorInfo = function() return "mount", 28, 5 end
        ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
        equal(custom.buttons[3]:GetAttribute("spell1"), 456, "mount drag resolves the journal ID to a summon spell")
        GetCursorInfo = function() return "mount", 999, 8 end
        ns.dropZone.scripts.OnMouseUp(ns.dropZone, "LeftButton")
        equal(custom.buttons[4]:GetAttribute("spell1"), 459, "releasing over the drop zone resolves the displayed mount")
        ns.entryInput:SetText("mount:439")
        wow.Click(ns.entryAdd)
        local mountButton = custom.buttons[5]
        equal(mountButton.entry.id, 107203, "typed mount IDs retain the existing summon spell save format")
        equal(mountButton:GetAttribute("spell1"), nil, "journal mounts do not also try to cast a spell")
        mountButton.scripts.PostClick(mountButton, "LeftButton", true)
        combat = true
        mountButton.scripts.PostClick(mountButton, "LeftButton")
        combat = false
        equal(#summons, 0, "press and combat do not summon")
        mountButton.scripts.PostClick(mountButton, "LeftButton")
        equal(summons[1], 439, "clicking Tyrael's Charger calls the Mount Journal with its ID")
        mountButton.scripts.PostClick(mountButton, "RightButton")
        equal(summons[2], 439, "right-click also summons the mount")
        local bar = ns.db.bars[11]
        bar.manualFlyouts[1] = "Mounts"
        bar.entries[3].flyout, bar.entries[5].flyout = 1, 1
        ns.Refresh()
        local choice = custom.flyouts["group:1"].buttons[1]
        choice.scripts.PostClick(choice, "LeftButton")
        equal(summons[3], 439, "the existing saved mount also summons from a subgroup flyout")
        bar.entries[3].flyout, bar.entries[5].flyout = nil, nil
        bar.manualFlyouts[1] = nil
        table.remove(ns.db.bars[11].entries)
        ns.Refresh()
        local oldFoci, oldClearCursor = GetMouseFoci, ClearCursor
        local cleared = 0
        ClearCursor = function() cleared = cleared + 1 end
        GetCursorInfo = function() return "mount", 439 end
        GetMouseFoci = function() return { settings.window, ns.dropZone } end
        ns.dropZone.scripts.OnEvent(ns.dropZone, "GLOBAL_MOUSE_UP", "LeftButton")
        equal(#ns.db.bars[11].entries, 4, "release over a covering frame doesn't add a mount")
        GetMouseFoci = function() return { ns.dropZone } end
        ns.dropZone.scripts.OnEvent(ns.dropZone, "GLOBAL_MOUSE_UP", "LeftButton")
        equal(custom.buttons[5].mountID, 439, "a journal release adds the same mount as its typed ID")
        equal(cleared, 1, "the focused drop clears the mount cursor")
        table.remove(ns.db.bars[11].entries)
        ns.Refresh()
        C_MountJournal.Pickup(5)
        ns.dropZone.scripts.OnEvent(ns.dropZone, "GLOBAL_MOUSE_UP", "LeftButton")
        equal(custom.buttons[5].mountID, 84, "companion 137 MOUNT uses the journal pickup row")
        equal(cleared, 2, "the companion mount drop clears the cursor")
        table.remove(ns.db.bars[11].entries)
        ns.Refresh()
        C_Spell.PickupSpell(23214)
        ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
        equal(custom.buttons[5].mountID, 84, "spell pickup preserves the mount behind the companion cursor")
        table.remove(ns.db.bars[11].entries)
        ns.Refresh()
        local oldTimer = C_Timer
        local expirePickup
        C_Timer = { After = function(delay, callback)
            if delay == 0.5 then expirePickup = callback else callback() end
        end }
        C_SpellBook.PickupSpellBookItem(2, 0)
        assert(expirePickup, "a pickup with an empty cursor waits for the client")
        GetCursorInfo = function() return "companion", 137, "MOUNT" end
        event("CURSOR_CHANGED")
        expirePickup()
        ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
        equal(custom.buttons[5].mountID, 84, "a delayed spellbook cursor binds to its original mount")
        C_Timer = oldTimer
        GetCursorInfo = function() return "companion", 137, "CRITTER" end
        ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
        equal(#ns.db.bars[11].entries, 5, "pet companions aren't added as mounts")
        ClearCursor, GetMouseFoci = oldClearCursor, oldFoci
        table.remove(ns.db.bars[11].entries)
        ns.Refresh()
        GetCursorInfo = function() return "outfit", 501 end
        ns.dropZone.scripts.OnReceiveDrag(ns.dropZone)
        local action = custom.buttons[5]
        equal(action:GetAttribute("type1"), "outfit", "outfit drag creates a secure outfit action")
        equal(action:GetAttribute("type2"), "outfit", "right-click also uses the secure outfit action")
        equal(action:GetAttribute("action1"), "change", "outfit clicks select the outfit")
        equal(action:GetAttribute("action2"), "change", "right-click selects the outfit without toggling it off")
        equal(action:GetAttribute("outfit-index1"), 3, "outfit action points at its current slot")
        equal(ns.db.bars[11].entries[5].id, 501, "the stable outfit ID is persisted")
        outfit.playerFacingOutfitIndex = 5
        event("TRANSMOG_OUTFITS_CHANGED")
        equal(action:GetAttribute("outfit-index1"), 5, "outfit action follows slot changes")
        equal(ns.AddEntry(11, "outfit", 999), false, "a missing outfit can't be added")
        outfit.isDisabled = true
        event("TRANSMOG_OUTFITS_CHANGED")
        equal(action:IsShown(), false, "a disabled outfit has no live button")
        equal(action:GetAttribute("outfit-index1"), nil, "disabled outfit clears the secure slot")
        outfit.isDisabled = false
        ns.OpenCategoryBars("outfits")
        menuChoice(ns.BarLabel(11))
        ns.HammerCore.Menu:Close()
        assert(ns.AddEntry(11, "spell", 123))
        local categoryButton
        for _, button in ipairs(custom.buttons) do
            if button:GetAttribute("barforgeFlyout") == "outfits" then categoryButton = button end
        end
        equal(assert(categoryButton):GetAttribute("outfit-index1"), 1, "the outfits category starts with the first saved slot")
        local outfitChoice = custom.flyouts.outfits.buttons[1]
        equal(outfitChoice:GetAttribute("outfit-index1"), 5, "other saved outfits are secure flyout choices")
        local timestamp, activeID = 100, 901
        local oldGetTime = GetTime
        GetTime = function() return timestamp end
        C_TransmogOutfitInfo.GetActiveOutfitID = function() return activeID end
        local spellButton
        for _, button in ipairs(custom.buttons) do
            if button.entry and button.entry.id == 123 then spellButton = button end
        end
        assert(spellButton, "fixture has a regular spell on the same bar")
        for _, button in ipairs({ categoryButton, outfitChoice, spellButton }) do
            button.cooldown.SetCooldown = function(self, start, duration, rate)
                self.start, self.duration, self.rate = start, duration, rate
            end
        end
        C_Spell.GetSpellCooldown = function(id)
            if id == 123 then return { startTime = 99, duration = 20, isEnabled = true, modRate = 1.5 } end
        end
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldown.duration, 20, "regular spells use the game-reported cooldown")
        equal(spellButton.cooldown.rate, 1.5, "the game-reported spell cooldown rate is preserved")
        local oldCooldown = C_Spell.GetSpellCooldown
        ns.db.bars[11].desaturateCooldown = true
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldownGrey, true, "a readable spell cooldown can grey out the button")
        spellButton.cooldown.scripts.OnCooldownDone()
        equal(spellButton.cooldownGrey, nil, "the sweep restores the icon when it finishes")
        C_Spell.GetSpellCooldown = function(id)
            if id == 123 then return { startTime = 99, duration = 1.5, isEnabled = true, isOnGCD = true } end
        end
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldownGrey, false, "a global cooldown leaves the spell in colour")
        ns.db.bars[11].desaturateCooldown = nil
        C_Spell.GetSpellCooldown = oldCooldown
        event("SPELL_UPDATE_COOLDOWN")
        local hidden, durationObject = {}, {}
        local oldSecretCheck, oldSpellCooldown = issecretvalue, C_Spell.GetSpellCooldown
        issecretvalue = function(value) return value == hidden end
        C_Spell.GetSpellCooldown = function() return { duration = hidden } end
        combat = true
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldown.duration, 20, "unreadable cooldown fields leave the running sweep intact")
        C_Spell.GetSpellCooldownDuration = function(id) if id == 123 then return durationObject end end
        spellButton.cooldown.SetCooldownFromDurationObject = function(self, object) self.durationObject = object end
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldown.durationObject, durationObject, "combat cooldowns can use the native opaque duration object")
        C_Spell.GetSpellCooldownDuration = function() end
        event("SPELL_UPDATE_COOLDOWN")
        equal(spellButton.cooldown.duration, 0, "the native duration API can clear a missing cooldown")
        combat = false
        issecretvalue, C_Spell.GetSpellCooldown = oldSecretCheck, oldSpellCooldown
        C_Spell.GetSpellCooldownDuration = nil
        event("TRANSMOG_DISPLAYED_OUTFIT_CHANGED")
        equal(outfitChoice.cooldown.duration, 0, "the initial outfit does not start a cooldown")
        activeID = 501
        event("TRANSMOG_DISPLAYED_OUTFIT_CHANGED")
        equal(categoryButton.cooldown.duration, 3, "a confirmed swap puts the category button on cooldown")
        equal(outfitChoice.cooldown.duration, 3, "the shared outfit cooldown is visible in the flyout")
        timestamp = 101
        event("TRANSMOG_DISPLAYED_OUTFIT_CHANGED")
        equal(outfitChoice.cooldown.start, 100, "a repeated notification cannot extend the cooldown")
        timestamp = 103
        event("SPELL_UPDATE_COOLDOWN")
        equal(outfitChoice.cooldown.duration, 0, "an expired outfit cooldown is cleared on refresh")
        C_Spell.GetSpellCooldown, GetTime = nil, oldGetTime
        ns.SetBarCategory(11, "outfits", false)
        table.remove(ns.db.bars[11].entries)
        table.remove(ns.db.bars[11].entries)
        table.remove(ns.db.bars[11].entries)
        table.remove(ns.db.bars[11].entries)
        GetCursorInfo = function() end
        C_MountJournal, C_TransmogOutfitInfo = oldJournal, oldOutfits
        ns.Refresh()
    end
    do
        local bar = ns.db.bars[11]
        local function dialog() return ns.HammerCore.Dialog.frame end
        wow.Click(ns.buttonRows[1].subgroup)
        menuChoice("New subgroup...")
        dialog().box:SetText("Travel")
        wow.Click(dialog().accept)
        equal(bar.manualFlyouts[1], "Travel", "creating a subgroup saves its name on this bar")
        equal(bar.entries[2].flyout, 1, "the item that started the subgroup joins it")
        equal(bar.order[1], "group:1", "the subgroup takes the starting item's place on the bar")
        equal(ns.buttonRows[1].subgroup:IsShown(), false, "a subgroup row has no Subgroup button")
        equal(ns.buttonRows[1].rename:IsShown(), true, "a subgroup row can be renamed")
        equal(ns.buttonRows[2].subgroup:GetText(), "Move", "a member's button moves it")
        equal(ns.buttonRows[3].subgroup:GetText(), "Subgroup", "an own button can join a subgroup")
        wow.Click(ns.buttonRows[3].subgroup)
        menuChoice("Travel")
        equal(bar.entries[1].flyout, 1, "a second item joins from its own row")
        equal(custom.used, 1, "two grouped entries share one slot")
        local flyout = custom.flyouts["group:1"]
        equal(custom.buttons[1]:GetAttribute("item1"), "item:14", "first subgroup member is the main action")
        equal(flyout.buttons[1]:GetAttribute("item1"), "item:12", "second subgroup member is a secure flyout choice")
        custom.buttons[1].secure.OnEnter(custom.buttons[1])
        equal(flyout:IsShown(), true, "a subgroup opens with the bar's hover flyout settings")
        wow.Click(ns.buttonRows[1].rename)
        dialog().box:SetText("Away")
        wow.Click(dialog().accept)
        equal(bar.manualFlyouts[1], "Away", "Rename changes the subgroup's name")
        wow.Click(ns.buttonRows[3].subgroup)
        menuChoice("Own button on the bar")
        local freed
        for _, entry in ipairs(bar.entries) do if entry.id == 12 then freed = entry end end
        equal(freed.flyout, nil, "Move can give a member its own button again")
        equal(custom.used, 2, "moving a member out gives it an independent slot")
        equal(bar.order[2], "item:12", "the freed button sits just after its old subgroup")
        wow.Click(ns.buttonRows[1].items)
        menuChoice(ns.EntryName(freed))
        equal(freed.flyout, 1, "the subgroup's Items menu ticks a button in")
        ns.HammerCore.Menu:Close()
        wow.Click(ns.buttonRows[1].remove)
        menuChoice("Keep its buttons on the bar")
        equal(bar.manualFlyouts[1], nil, "Remove takes the subgroup away")
        equal(#bar.entries, 2, "keeping the buttons keeps every entry")
        equal(custom.used, 2, "entries get their own buttons after the subgroup goes")
        wow.Click(ns.newSubgroupButton)
        dialog().box:SetText("Spare")
        wow.Click(dialog().accept)
        equal(bar.manualFlyouts[1], "Spare", "New subgroup starts an empty subgroup")
        local function spareRow()
            for _, row in ipairs(ns.buttonRows) do
                if wow.Visible(row) and row.rename:IsShown() then return row end
            end
            error("missing subgroup row")
        end
        wow.Click(spareRow().items)
        menuChoice(ns.EntryName(bar.entries[2]))
        ns.HammerCore.Menu:Close()
        wow.Click(spareRow().remove)
        menuChoice("Remove its buttons too")
        equal(bar.manualFlyouts[1], nil, "the second Remove choice takes the subgroup away")
        equal(#bar.entries, 1, "and its buttons with it")
        bar.entries[2] = { kind = "item", id = 14 }
        bar.order = nil
        ns.Refresh()
        settings.pages.Bars.hcRefreshAll()
    end
    do
        -- Profiles are shared: another character's custom items aren't here.
        local bar = ns.db.bars[11]
        local saved, oldKnown, oldJournal = bar.entries, IsPlayerSpell, C_MountJournal
        IsPlayerSpell = function(id) return id == 7001 end
        C_MountJournal = { SummonByID = function() end,
            GetMountFromSpell = function(spell) if spell == 7003 then return 70 end end,
            GetMountInfoByID = function() return "Unowned", 7003, 132344, nil, nil, nil, nil, nil, nil, nil, false end }
        bar.entries = { { kind = "item", id = 4242 }, { kind = "spell", id = 7002 }, { kind = "spell", id = 7003 },
            { kind = "item", id = 14 }, { kind = "spell", id = 7001 } }
        ns.Refresh()
        equal(custom.used, 2, "missing items, unknown spells and uncollected mounts are hidden")
        equal(custom.buttons[1]:GetAttribute("item1"), "item:14", "items in the bags still show")
        equal(custom.buttons[2]:GetAttribute("spell1"), 7001, "known spells still show")
        bar.hideMissing = false
        ns.Refresh()
        equal(custom.used, 5, "turning the setting off shows every entry")
        equal(custom.buttons[1].count:GetText(), 0, "a missing item shows a zero count when shown")
        bar.hideMissing = nil
        IsPlayerSpell, C_MountJournal, bar.entries = oldKnown, oldJournal, saved
        ns.Refresh()
    end
    do
        local bar = ns.db.bars[11]
        local entries, x, y, direction, alternatives = bar.entries, bar.x, bar.y, bar.flyout, bar.alternatives
        bar.entries, bar.x, bar.y, bar.flyout = {}, 0, 250, "UP"
        bar.manualFlyouts[1] = "Collection"
        for i = 1, 61 do
            bar.entries[i] = { kind = "spell", id = 2000 + i, flyout = 1 }
        end
        ns.OpenBar(11, "Buttons")
        for _, row in ipairs(wow.frames) do
            if row.hcHintTitle == "Flyout choices" and row.hcSlider and wow.Visible(row) then
                row.hcSlider:SetValue(60)
                break
            end
        end
        equal(bar.alternatives, 60, "settings accept sixty alternatives")
        ns.Preview:Show()
        local flyout = custom.flyouts["group:1"]
        local preview = ns.Preview.groups[1]
        local _, _, _, left, top = flyout:GetPoint()
        local _, _, _, baseX, baseY = custom:GetPoint()
        local _, _, _, previewX, previewY = preview.main:GetPoint()
        equal(#preview.choices, 60, "preview renders all sixty choices")
        equal(#flyout.buttons, 60, "live flyout renders all sixty choices")
        equal(flyout.buttons[60]:GetAttribute("spell1"), 2061, "the last choice has a secure action")
        for i, button in ipairs(flyout.buttons) do
            local _, _, _, dx, dy = button:GetPoint()
            local _, _, _, px, py = preview.choices[i]:GetPoint()
            equal(px - previewX, dx + left, "preview matches the live choice x")
            equal(py - previewY, dy + top, "preview matches the live choice y")
            local screenX, screenY = baseX + dx + left, baseY + dy + top
            assert(screenX >= -640 and screenX + bar.size <= 640, "flyout choice stays inside the screen width")
            assert(screenY <= 400 and screenY - bar.size >= -400, "flyout choice stays inside the screen height")
        end
        assert(select(4, flyout.buttons[4]:GetPoint()) ~= select(4, flyout.buttons[1]:GetPoint()),
            "the upward flyout starts another column at the screen edge")
        -- Rows share the choices evenly, whichever way the flyout opens.
        local function rows(count, asked, side, atX, atY)
            local spot = { size = bar.size, spacing = bar.spacing, flyout = side, flyoutRows = asked }
            local lanes, order = {}, {}
            local found = ns.FlyoutPositions(spot, { x = atX or 0, y = atY or 0, width = bar.size, height = bar.size, horizontal = true }, 0, 0, count)
            for _, position in ipairs(found) do
                local lane = (side == "UP" or side == "DOWN") and position.x or position.y
                if not lanes[lane] then order[#order + 1] = lane end
                lanes[lane] = (lanes[lane] or 0) + 1
            end
            for i, lane in ipairs(order) do order[i] = lanes[lane] end
            return table.concat(order, " "), found
        end
        equal(rows(10, 2, "RIGHT"), "5 5", "ten in two rows is five each")
        equal(rows(10, 2, "UP", 0, -300), "5 5", "and the same going up")
        equal(rows(10, 3, "LEFT"), "4 4 2", "the last row takes what's left")
        equal(rows(10, nil, "RIGHT"), "10", "one row unless asked")
        equal(rows(3, 6, "RIGHT"), "1 1 1", "no empty rows")
        equal(select(2, rows(3, 2, "RIGHT"))[1].x > 0, true, "the first choice is still beside the button")
        local _, tight = rows(60, 6, "UP", 590, 300)
        equal(#tight, 60, "near a corner every choice still fits")
        for _, row in ipairs(wow.frames) do
            if row.hcHintTitle == "Flyout rows" and row.hcSlider and wow.Visible(row) then row.hcSlider:SetValue(2); break end
        end
        equal(bar.flyoutRows, 2, "the slider sets the rows")
        bar.flyoutRows = nil
        bar.entries, bar.x, bar.y, bar.flyout, bar.alternatives = entries, x, y, direction, alternatives
        bar.manualFlyouts[1] = nil
        ns.Preview:Hide()
        ns.OpenBar(11, "Contents")
        ns.Refresh()
    end
    do
        local contents = settings.pages.Bars.bodies.Contents
        local scroll = contents.scroll
        local offset, rectUpdates = 0, 0
        scroll.GetVerticalScrollRange = function() return math.max(0, contents.content:GetHeight() - 280) end
        scroll.GetVerticalScroll = function() return offset end
        scroll.SetVerticalScroll = function(_, value) offset = value end
        scroll.UpdateScrollChildRect = function() rectUpdates = rectUpdates + 1 end
        settings.pages.Bars.hcRefreshAll()
        assert(rectUpdates > 0, "the Contents scroll range is recalculated after the layout changes")
        assert(scroll:GetVerticalScrollRange() > 48, "the fixture has room to scroll")
        ns.buttonRows[1].subgroup.scripts.OnMouseWheel(ns.buttonRows[1].subgroup, -1)
        equal(offset, 48, "the Subgroup button forwards wheel input to Contents")
        ns.editPicker.pick.scripts.OnMouseWheel(ns.editPicker.pick, 1)
        equal(offset, 0, "the pinned bar picker forwards wheel input to Contents")
    end

    combat = true
    ns.AddEntry(11, "item", 10)
    equal(custom.buttons[3] and custom.buttons[3]:IsShown() and custom.buttons[3]:GetAttribute("item1") == "item:10", false,
        "combat edits do not touch secure buttons")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(custom.buttons[3]:GetAttribute("item1"), "item:10", "combat edit applies after combat")

    ns.DeleteBar(11)
    equal(ns.db.bars[11].created, false, "deleting frees the custom slot")
    equal(#ns.db.bars[11].entries, 0, "deleting clears entries")
    equal(custom:IsShown(), false, "deleted bar hides")

    local grip = ns.frames[2].grip
    equal(grip:GetWidth(), 10, "the handle is a small square")
    equal(grip:GetHeight(), 10, "the handle is a small square")
    grip.scripts.OnClick(grip, "RightButton")
    menuChoice("Edit this bar")
    equal(ns.selectedBar, 2, "the handle menu opens its own bar")
    grip.scripts.OnClick(grip, "RightButton")
    menuChoice("Barforge settings")
    equal(grip:IsShown(), false, "open settings hand moving to the edit overlays")
    settings.window:Hide()
    equal(grip:IsShown(), true, "closing settings brings the handle back")
    grip.scripts.OnClick(grip, "RightButton")
    menuChoice("Hide this handle")
    equal(ns.IsLocked(2), true, "the handle menu hides this bar's handle")
    equal(grip:IsShown(), false, "a hidden handle locks its bar")
    equal(ns.IsLocked(4), false, "other bars keep their handles")
    grip.scripts.OnDragStart(grip)
    equal(grip.moving, nil, "a hidden handle cannot start a drag")
    ns.SetLocked(false)
    grip.scripts.OnClick(grip, "RightButton")
    menuChoice("Hide drag handles")
    equal(ns.IsLocked(), true, "the minimap part of the menu hides every handle, as in Salve")
    equal(ns.frames[4].grip:IsShown(), false, "hidden handles lock every bar")
    grip.scripts.OnDragStart(grip)
    equal(grip.moving, nil, "a hidden handle cannot start a drag")
    equal(ns.MenuItems()[1].text, "Show drag handles", "the minimap menu offers them back")
    ns.MenuItems()[1].func()
    equal(grip:IsShown(), true, "the minimap menu shows the handles again")
    ns.db.bars[2].handleRightClick = "SETTINGS"
    ns.selectedBar = 1
    grip.scripts.OnClick(grip, "RightButton")
    equal(ns.selectedBar, 2, "Open settings mode goes straight to the bar")
    equal(settings.selected, "Bars", "Open settings mode opens the bar's settings")
    ns.db.bars[2].handleRightClick = "MENU"
    -- Button settings are per bar too.
    settings:Select("Bars", "Buttons")
    assert(#settings:Search("Show item tooltips", 40) >= 1, "per-bar tooltips are searchable")
    assert(#settings:Search("Show drag handle", 40) >= 1, "the per-bar handle switch is searchable")

    -- The drag preview follows the handle and matches where the bar lands.
    -- These layout checks use 36 px icons (new bars start at 42).
    ns.db.bars[4].size = 36
    ns.SetLocked(false)
    ns.db.bars[4].categories.drink = true
    ns.Refresh()
    settings.window:Hide()
    local food = ns.frames[4]
    equal(food.used, 2, "food and drink share a bar for the preview check")
    local foodGrip = food.grip
    foodGrip.GetLeft, foodGrip.GetBottom = function() return 900 end, function() return 300 end
    UIParent.GetCenter = function() return 640, 400 end
    foodGrip.scripts.OnDragStart(foodGrip)
    local view = ns.dragPreview
    equal(view:IsShown(), true, "dragging shows a preview")
    equal(view:IsMouseEnabled(), false, "the preview never takes the mouse")
    equal(food:GetAlpha(), 0, "only the preview draws the dragged bar")
    equal(ns.frames[2]:GetAlpha(), 1, "other bars remain visible")
    ns.db.bars[4].mouseover = true
    food.IsMouseOver = function() return true end
    ns.Refresh()
    food.probe.scripts.OnUpdate(food.probe, 0.1)
    equal(food:GetAlpha(), 0, "refresh and mouseover fade cannot reveal the old bar")
    equal(#view.icons, 2, "preview has a slot per button")
    equal(view.icons[1].icon.texture, food.buttons[1].icon.texture, "preview shows the bar's icons")
    foodGrip.GetLeft = function() return 1270 end
    foodGrip.scripts.OnUpdate(foodGrip, 0.02)
    local _, _, _, previewX, previewY = view:GetPoint()
    equal(previewX, 640 - food:GetWidth(), "the preview clamps to the screen edge")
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
    ns.db.bars[4].direction = "DOWN"
    ns.Refresh()
    foodGrip.GetLeft, foodGrip.GetBottom = function() return 100 end, function() return 700 end
    foodGrip.scripts.OnDragStart(foodGrip)
    local _, _, _, vx, vy = view:GetPoint()
    equal(view:GetWidth(), 36, "a vertical preview is one button wide")
    equal(view:GetHeight(), food.used * 40 - 4, "a vertical preview is as tall as the bar")
    equal(view.icons[2]:GetPoint(), "TOPLEFT", "vertical preview stacks icons")
    equal(select(5, view.icons[2]:GetPoint()), -40, "the second icon sits one button down")
    foodGrip.scripts.OnDragStop(foodGrip)
    local _, _, _, bx, by = food:GetPoint()
    equal(bx, vx, "vertical bar lands on its preview")
    equal(by, vy, "vertical bar lands on its preview")
    local config = ns.db.bars[4]
    config.x, config.y = -100, -60
    for _, fixture in ipairs({ { "UP", 0, 40 }, { "LEFT", -40, 0 } }) do
        local direction, stepX, stepY = unpack(fixture)
        config.direction = direction
        ns.Refresh()
        local _, _, _, frameX, frameY = food:GetPoint()
        local _, _, _, firstX, firstY = food.buttons[1]:GetPoint()
        local _, _, _, secondX, secondY = food.buttons[2]:GetPoint()
        equal(frameX + firstX, config.x, direction .. " keeps the first icon's x")
        equal(frameY + firstY, config.y, direction .. " keeps the first icon's y")
        equal(secondX - firstX, stepX, direction .. " uses the expected x stride")
        equal(secondY - firstY, stepY, direction .. " uses the expected y stride")
        local _, _, _, handleX, handleY = foodGrip:GetPoint()
        if direction == "UP" then equal(handleY, config.y - 48, "handle stays below upward growth") end
        config.categories.drink = nil
        ns.Refresh()
        equal(select(4, foodGrip:GetPoint()), handleX, direction .. " keeps the handle still as contents change")
        equal(select(5, foodGrip:GetPoint()), handleY, direction .. " keeps the handle still as contents change")
        config.categories.drink = true
        ns.Refresh()
        foodGrip.GetLeft = function() return 640 + handleX + 30 end
        foodGrip.GetBottom = function() return 400 + handleY + 20 end
        foodGrip.scripts.OnDragStart(foodGrip)
        local _, _, _, dragX, dragY = view:GetPoint()
        equal(select(4, view.icons[2]:GetPoint()), secondX, direction .. " preview uses the same x offset")
        equal(select(5, view.icons[2]:GetPoint()), secondY, direction .. " preview uses the same y offset")
        foodGrip.scripts.OnDragStop(foodGrip)
        equal(select(4, food:GetPoint()), dragX, direction .. " lands at preview x")
        equal(select(5, food:GetPoint()), dragY, direction .. " lands at preview y")
    end

    -- Every handle position keeps the bar still when the handle is dropped
    -- where it already sits, and the side positions sit beside the bar.
    config.direction, config.x, config.y = "RIGHT", -100, -60
    for _, position in ipairs(ns.handlePositions) do
        config.handle = position
        ns.Refresh()
        local _, _, _, handleX, handleY = foodGrip:GetPoint()
        local _, _, _, frameX, frameY = food:GetPoint()
        if position == "RIGHT" then equal(handleX, frameX + food:GetWidth() + 2, "a right handle sits past the last icon") end
        if position == "LEFT" then equal(handleX, frameX - 12, "a left handle sits before the first icon") end
        if position == "BOTTOM" then equal(handleY, frameY - food:GetHeight() - 12, "a bottom handle sits under the bar") end
        foodGrip.GetLeft = function() return 640 + handleX end
        foodGrip.GetBottom = function() return 400 + handleY end
        foodGrip.scripts.OnDragStart(foodGrip)
        foodGrip.scripts.OnDragStop(foodGrip)
        equal(config.x, -100, position .. " handle keeps the saved x")
        equal(config.y, -60, position .. " handle keeps the saved y")
    end
    config.handle = nil
    ns.Refresh()

    foodGrip.scripts.OnDragStart(foodGrip)
    ns.SetLocked(true)
    equal(food:GetAlpha(), 1, "locking during a drag restores the bar")
    equal(view:IsShown(), false, "locking during a drag hides the preview")
    ns.SetLocked(false)
    ns.db.bars[4].direction = "RIGHT"
    ns.db.bars[4].categories.drink = nil
    ns.ResetPosition(4)
    ns.db.bars[13].created = true
    ns.Refresh()
    local empty = ns.frames[13].grip
    empty.scripts.OnDragStart(empty)
    equal(view.icons[1].icon.texture, 134400, "an empty bar previews one blank slot")
    equal(view.icons[2]:IsShown(), false, "an empty bar has no extra slots")
    empty.scripts.OnDragStop(empty)
    ns.DeleteBar(13)
    combat = true
    foodGrip.scripts.OnDragStart(foodGrip)
    equal(foodGrip.moving, nil, "a handle can't start a drag in combat")
    combat = false
    UIParent.GetCenter = nil

    ns.SetLocked(false)
    equal(ns.db.bars[4].showHandle, true, "unlocking shows the handles")
    local beforeX = ns.BarPosition(4)
    ns.NudgeBar(4, 5, 0)
    equal(ns.BarPosition(4), beforeX + 5, "nudge moves the bar")
    ns.ResetPosition(4)
    ns.SetLocked(true)
    equal(ns.frames[4].grip:IsShown(), false, "locking hides the handle")
    ns.SetLocked(false)

    ns.db.bars[8].enabled = true
    local when = ns.db.bars[8].when
    when.show.outOfCombat, when.show.mounted = true, true
    ns.Refresh()
    local quests = ns.frames[8]
    equal(quests.buttons[1]:GetAttribute("item1"), "item:15", "quest preset shows usable quest items")
    equal(#quests.buttons, 1, "inert quest item stays out")
    assert(quests.driver:find("[nocombat,mounted] show; hide", 1, true), quests.driver)
    equal(ns.VisibilitySummary(ns.db.bars[8]), "Shows when you're out of combat, and mounted.", "plain visibility summary")
    equal(quests.driver:find("[petbattle]", 1, true) ~= nil, not forever, "pet battle clause is Retail only")
    when.match = "ANY"
    ns.Refresh()
    assert(quests.driver:find("[nocombat] show; [mounted] show; hide", 1, true), quests.driver)
    equal(ns.VisibilitySummary(ns.db.bars[8]), "Shows when you're out of combat, or mounted.", "any-match summary")
    ns.db.bars[8].mouseover = true
    ns.Refresh()
    equal(quests:GetAlpha(), 0.18, "Fade until mouseover fades the live bar")
    ns.db.bars[8].mouseover = false
    ns.db.bars[8].enabled = false
    equal(ns.VisibilityDriver(ns.db.bars[8]), "hide", "Never hides the bar")
    ns.db.bars[8].enabled = true

    -- Every old combination of rules shows the bar at the same times once it
    -- has become ticks. The old driver is rebuilt here to compare with.
    do
        local old = {
            { "combat", { IN = { "combat", "nocombat" }, OUT = { "nocombat", "combat" } } },
            { "target", { TARGET = { "@target,exists", "@target,noexists" }, ENEMY = { "@target,harm", "@target,noharm" },
                FRIEND = { "@target,help", "@target,nohelp" }, NONE = { "@target,noexists", "@target,exists" } } },
            { "group", { SOLO = { "nogroup", "group" }, GROUP = { "group", "nogroup" }, PARTY = { "group:party", "nogroup:party" },
                RAID = { "group:raid", "nogroup:raid" } } },
            { "mount", { ON = { "mounted", "nomounted" }, OFF = { "nomounted", "mounted" } } },
        }
        local function oldDriver(bar)
            local any, filtered, clauses = bar.match == "ANY", false, {}
            if bar.vehicle then clauses[1] = "[vehicleui] hide" end
            for _, rule in ipairs(old) do
                local pair = bar.visibilityMode == "RULES" and rule[2][bar[rule[1]]]
                if pair then
                    filtered = true
                    clauses[#clauses + 1] = "[" .. pair[any and 1 or 2] .. "]" .. (any and " show" or " hide")
                end
            end
            clauses[#clauses + 1] = any and filtered and "hide" or "show"
            return table.concat(clauses, "; ")
        end
        -- Each driver is turned into a list of required facts once.
        local function parse(driver)
            local list = {}
            for clause in (driver .. "; "):gmatch("(.-); ") do
                local conds, action = clause:match("^%[(.-)%] (%a+)$")
                local needs = {}
                for word in (conds or ""):gmatch("[^,]+") do
                    if word ~= "@target" then
                        local no = word:match("^no(.+)$")
                        needs[#needs + 1] = { no or word, no == nil }
                    end
                end
                list[#list + 1] = { needs, (action or clause) == "show" }
            end
            return list
        end
        local function shown(list, state)
            for _, clause in ipairs(list) do
                local met = true
                for _, need in ipairs(clause[1]) do
                    if (state[need[1]] or false) ~= need[2] then met = false; break end
                end
                if met then return clause[2] end
            end
        end
        local states = {}
        for _, combat in ipairs({ true, false }) do for _, mounted in ipairs({ true, false }) do for _, vehicle in ipairs({ true, false }) do
            for target = 0, 3 do for group = 0, 2 do
                states[#states + 1] = { combat = combat, mounted = mounted, vehicleui = vehicle, exists = target > 0,
                    harm = target == 1, help = target == 2, group = group > 0, ["group:party"] = group > 0, ["group:raid"] = group == 2 }
            end end
        end end end
        local bar, compared = ns.db.bars[8], 0
        local saved = bar.when
        for _, match in ipairs({ "ALL", "ANY" }) do for _, mode in ipairs({ "RULES", "ALWAYS" }) do for _, vehicle in ipairs({ true, false }) do
            for _, combat in ipairs({ "ANY", "IN", "OUT" }) do for _, target in ipairs({ "ANY", "TARGET", "ENEMY", "FRIEND", "NONE" }) do
                for _, group in ipairs({ "ANY", "SOLO", "GROUP", "PARTY", "RAID" }) do for _, mount in ipairs({ "ANY", "ON", "OFF" }) do
                    bar.when, bar.match, bar.visibilityMode, bar.vehicle, bar.petBattle = nil, match, mode, vehicle, false
                    bar.combat, bar.target, bar.group, bar.mount = combat, target, group, mount
                    local before = oldDriver(bar)
                    ns.RulesToTicks(ns.db)
                    local a, b = parse(before), parse(ns.VisibilityDriver(bar))
                    for _, state in ipairs(states) do
                        if shown(a, state) ~= shown(b, state) then
                            error("carried over differently: " .. before .. " became " .. ns.VisibilityDriver(bar))
                        end
                    end
                    compared = compared + 1
                end end
            end end
        end end end
        equal(compared, 1800, "every old combination compared")
        equal(bar.combat, nil, "the old fields are gone")
        bar.when, bar.visibilityMode, bar.mouseover = nil, "MOUSEOVER", false
        ns.RulesToTicks(ns.db)
        equal(bar.mouseover, true, "the Mouseover preset becomes fading")
        equal(bar.when.hide.vehicle, true, "vehicles stay hidden by default")
        bar.when.hide.vehicle = nil
        ns.RulesToTicks(ns.db)
        equal(bar.when.hide.vehicle, nil, "a cleared tick stays cleared")
        bar.when, bar.mouseover = saved, false
        when.match, when.show = "ALL", {}
        ns.Refresh()
    end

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

    settings:Select("Bars")
    wow.Click(ns.addBarButton)
    local everyday = ns.selectedBar
    ns.db.bars[everyday].label = "Everyday"
    ns.OpenBar(everyday, "Buttons")
    local useRight
    for _, row in ipairs(wow.frames) do
        if row.hcHintTitle == "Use on right-click" and row.hcCheckbox and wow.Visible(row) then
            useRight = row.hcCheckbox
            break
        end
    end
    assert(#settings:Search("Cooldown numbers", 40) > 0, "button text settings are searchable")
    assert(#settings:Search("Bar opacity", 40) > 0, "opacity is searchable")
    assert(useRight and useRight:GetChecked(), "right-click use is enabled in the settings by default")
    wow.Click(useRight)
    equal(ns.db.bars[everyday].clickRight, false, "the setting disables right-click use for this bar")
    equal(ns.db.bars[1].clickRight, true, "other bars keep their setting")
    wow.Click(useRight)
    ns.OpenBar(everyday, "Layout")
    for _, row in ipairs(wow.frames) do
        if row.hcHintTitle == "Icon size" and row.hcSlider and wow.Visible(row) then
            row.hcSlider:SetValue(48)
            break
        end
    end
    equal(ns.db.bars[everyday].size, 48, "settings changes this bar's icon size")
    ns.AddEntry(everyday, "item", 14)
    assign("potions", everyday)
    assign("quest", everyday)
    equal(ns.frames[everyday].buttons[1]:GetAttribute("item1"), "item:17", "category on a second bar")
    equal(ns.frames[everyday].buttons[1]:GetWidth(), 48, "each bar has its own icon size")
    equal(potions.buttons[1]:GetWidth(), 42, "the other bar keeps the 42 px default")
    equal(ns.frames[everyday].buttons[3]:GetAttribute("item1"), "item:14", "a bar can mix categories and manual entries")
    -- One order mixes categories and items, and the bar follows it.
    ns.OpenBar(everyday, "Contents")
    local order = ns.BarButtons(everyday)
    equal(order[3].key, "item:14", "manual entries start after the categories")
    wow.Click(ns.buttonRows[3].up)
    equal(ns.BarButtons(everyday)[2].key, "item:14", "Earlier moves an item ahead of a category")
    equal(ns.frames[everyday].buttons[2]:GetAttribute("item1"), "item:14", "the bar follows the mixed order")
    wow.Click(ns.buttonRows[1].down)
    equal(ns.BarButtons(everyday)[1].key, "item:14", "Later moves a category behind an item")
    equal(ns.frames[everyday].buttons[1]:GetAttribute("item1"), "item:14", "the first button follows the order")
    equal(wow.Visible(ns.buttonRows[1].items), false, "an item row has no Items menu")
    equal(wow.Visible(ns.buttonRows[2].items), true, "a category row has an Items menu")
    ns.db.bars[everyday].order = nil
    ns.Refresh()
    ns.OpenItemsMenu(1, "potions")
    menuChoice("Uncached Potion")
    ns.HammerCore.Menu:Close()
    equal(ns.BarHasCategory(1, "potions"), true, "removing an item keeps its category assigned")
    equal(potions.buttons[1]:GetAttribute("item1"), "item:11", "excluded primary no longer appears")
    equal(potions.flyouts.potions.buttons[1]:GetAttribute("item1"), "item:10", "excluded item is gone from the flyout")
    equal(ns.frames[everyday].buttons[1]:GetAttribute("item1"), "item:17", "other bars keep the item")
    ready = false
    ns.Refresh()
    ns.OpenItemsMenu(1, "potions")
    menuChoice("Uncached Potion  (not in bags)")
    ns.HammerCore.Menu:Close()
    ready = true
    ns.Refresh()
    equal(potions.buttons[1]:GetAttribute("item1"), "item:17", "an item can be restored while away and returns when available")
    assign("potions", everyday)
    equal(ns.BarHasCategory(1, "potions"), true, "removing a duplicate leaves the first bar alone")

    local fishingSpell = forever and 7620 or 131474
    local pole = forever and 12225 or 191239
    IsPlayerSpell = function(id) return id == fishingSpell end
    catalog[12225] = { "Blump Family Fishing Pole", 10, 2, 20, "INVTYPE_2HWEAPON" }
    catalog[191239] = { "Fishing Tool", 10, 19, 9, "INVTYPE_PROFESSION_TOOL" }
    catalog[6256] = { "Starter Fishing Pole", 1, 2, 20, "INVTYPE_2HWEAPON" }
    catalog[45991] = { "Higher Skill Pole", 30, 2, 20, "INVTYPE_2HWEAPON" }
    catalog[190008] = { "Higher Level Pole", 40, 2, 20, "INVTYPE_2HWEAPON", 21 }
    catalog[193550] = { "Fishing Accessory", 10, 19, 9, "INVTYPE_PROFESSION_ACCESSORY" }
    catalog[6529] = { "Shiny Bauble", 10, 0, 6 }
    local firstFishingSlot = #bag + 1
    for _, id in ipairs({ pole, 6256, 45991, 190008, 193550, 6529 }) do bag[#bag + 1] = { id, 1 } end
    ns.SetBarCategory(2, "flasks", false)
    ns.SetBarCategory(2, "professions", true)
    local professionBar = ns.frames[2]
    local fishingButton = professionBar.buttons[1]
    equal(fishingButton.entry.id, fishingSpell, "the button keeps the Fishing icon")
    equal(fishingButton:GetAttribute("item1"), "item:6256", "poles without requirement data wait for item info")
    fishingTooltipReady = true
    event("GET_ITEM_INFO_RECEIVED", pole, true)
    equal(fishingButton:GetAttribute("item1"), "item:" .. pole, "Fishing equips the highest eligible pole")
    equal(fishingButton:GetAttribute("spell1"), nil, "equipping is the only first-click action")
    equal(#ns.currentInventory.professions, 5, "the fishing cast and poles include neither lures nor accessories")
    local poleButton = professionBar.flyouts.professions.buttons[1]
    equal(poleButton:GetAttribute("type1"), "item", "bagged pole uses the secure item action")
    equal(poleButton:GetAttribute("item1"), "item:190008", "the flyout retains explicit pole choices")
    settings:Select("Categories")
    wow.Click(ns.categoryOptions.professions.options)
    equal(menuStarting("Auto-equip fishing pole").spec.checked, true, "Fishing auto-equip defaults on")
    menuChoice("Auto-equip fishing pole")
    equal(ns.db.fishingAutoEquip, false, "the gear menu saves the opt-out")
    equal(fishingButton:GetAttribute("item1"), nil, "opting out clears the secure equip action")
    equal(fishingButton:GetAttribute("spell1"), fishingSpell, "opting out keeps the cast action")
    equal(poleButton:GetAttribute("item1"), "item:190008", "manual pole choices survive the opt-out")
    wow.Click(ns.categoryOptions.professions.options)
    equal(menuStarting("Auto-equip fishing pole").spec.checked, false, "the menu reflects the opt-out")
    menuChoice("Auto-equip fishing pole")
    equal(fishingButton:GetAttribute("item1"), "item:" .. pole, "the toggle can restore equip mode")
    local hidden = { kind = "item", id = pole }
    ns.db.bars[2].excluded.professions = { [ns.EntryKey(hidden)] = hidden }
    ns.Refresh()
    equal(fishingButton:GetAttribute("item1"), "item:6256", "excluded poles are skipped for auto-equip")
    ns.db.bars[2].excluded.professions = nil
    fishingSkillMet = true
    event("SKILL_LINES_CHANGED")
    equal(fishingButton:GetAttribute("item1"), "item:45991", "newly usable poles enter the choice")
    equippedPole = 6256
    combat = true
    event("PLAYER_EQUIPMENT_CHANGED")
    equal(fishingButton:GetAttribute("item1"), "item:45991", "combat defers changing the secure action")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    equal(fishingButton:GetAttribute("spell1"), fishingSpell, "the existing equipped pole takes priority over upgrades")
    equal(fishingButton:GetAttribute("item1"), nil, "cast mode clears the equip action")
    equippedPole = nil
    event("PLAYER_EQUIPMENT_CHANGED")
    equal(fishingButton:GetAttribute("item1"), "item:45991", "unequipping restores equip mode")
    while #bag >= firstFishingSlot do table.remove(bag) end
    event("BAG_UPDATE_DELAYED")
    equal(#ns.currentInventory.professions, 1, "the poles leave the flyout when they leave the bags")
    equal(fishingButton:GetAttribute("spell1"), fishingSpell, "the cast remains available without bagged poles")
    ns.SetBarCategory(2, "professions", false)
    ns.SetBarCategory(2, "flasks", true)
    IsPlayerSpell = function(id) return id == 18960 end
    ns.Refresh()
    local hearths = {}
    for _, entry in ipairs(ns.currentInventory.hearth) do hearths[(entry.kind or "item") .. entry.id] = true end
    equal(hearths.spell18960, true, "a known Teleport: Moonglade joins the hearthstones")
    equal(hearths.spell556, nil, "class teleports you don't know stay off")
    equal(ns.currentInventory.hearth[1].id, 6948, "the bag hearthstone still comes first")
    IsPlayerSpell = nil

    -- Use real bag contexts for all three potion lists without changing the old ones.
    catalog[5100], catalog[5101] = { "Major Healing Potion", 30, 0, 1 }, { "Major Mana Potion", 50, 0, 1 }
    catalog[5102] = { "Lesser Healing Potion", 10, 0, 1 }
    bag[#bag + 1] = {5100, 1}
    bag[#bag + 1] = {5101, 1}
    bag[#bag + 1] = {5102, 1}
    ns.Refresh()
    local function offers(key, id)
        for _, entry in ipairs(ns.currentInventory[key]) do if entry.id == id then return true end end
        return false
    end
    equal(ns.BarHasCategory(everyday, "combinedPotions"), false, "Potions is available without changing existing bars")
    equal(ns.categoryOptions.combinedPotions.hcHintTitle, forever and "Potions (shared cooldown)" or "Potions",
        "only Forever describes the grouped potions as sharing a timer")
    local combined = ns.currentInventory.combinedPotions
    equal(combined[1].id, 5100, "combined first choice starts with health before mana")
    equal(combined[2].id, 5101, "mana comes before a second healing potion")
    assert(offers("combinedPotions", 11), "the default also includes Other potions")
    ns.SetBarCategory(everyday, "combinedPotions", true)
    local flyout = ns.frames[everyday].flyouts.combinedPotions
    equal(flyout.buttons[1]:GetAttribute("item1"), "item:5101", "Mana is a secure flyout choice on Potions")
    ns.HideFromBar(everyday, "combinedPotions", combined[1], "Major Healing Potion")
    equal(#ns.CategoryEntries(everyday, "combinedPotions", combined), #combined - 1, "Potions honors its own per-bar item exclusions")
    equal(#ns.CategoryEntries(everyday, "healthPotions", ns.currentInventory.healthPotions), 2,
        "excluding an item from Potions keeps the split category's choice")
    ns.RestoreToBar(everyday, "combinedPotions", "item:5100")
    wow.Click(ns.categoryOptions.combinedPotions.options)
    equal(menuStarting("Other potions").spec.checked, true, "Other potions is checked by default")
    menuChoice("Other potions")
    equal(menuStarting("Other potions").spec.checked, false, "the gear menu keeps the updated selection visible")
    equal(offers("combinedPotions", 11), false, "unticking Other removes it from the grouped choices")
    equal(offers("potions", 11), true, "the original Other potions category remains independent")
    menuChoice("Health potions")
    equal(ns.currentInventory.combinedPotions[1].id, 5101, "unticking Health changes the primary choice")
    equal(offers("healthPotions", 5100), true, "the original Health category remains independent")
    ns.SetBarCategory(everyday, "combinedPotions", false)
    ns.HammerCore.Menu:Close()
    table.remove(bag)
    table.remove(bag)
    table.remove(bag)
    ns.db.combinedPotionTypes = {}
    ns.Refresh()

    local profiles = ns.HammerCore.Profiles
    ns.db.bars[1].x = 100
    assert(profiles:SaveAs("Alt"))
    assert(profiles:Switch("Default"))
    profiles:SetPerCharacter(true)
    assert(profiles:Switch("Alt"))
    wow.Click(ns.categoryOptions.professions.options)
    menuChoice("Auto-equip fishing pole")
    equal(ns.db.fishingAutoEquip, false, "Alt opts out of Fishing auto-equip")
    wow.Click(ns.categoryOptions.combinedPotions.options)
    menuChoice("Mana potions")
    equal(ns.PotionTypeEnabled("manaPotions"), false, "Alt opts out of Mana potions")
    ns.HammerCore.Menu:Close()
    ns.db.bars[1].x = 300
    ns.db.bars[everyday].categories.quest = false
    UnitName = function() return "Other" end
    equal(profiles:Active(), "Default", "different character uses account default")
    assert(profiles:Switch("Default"))
    equal(ns.db.fishingAutoEquip, true, "the other profile keeps Fishing auto-equip")
    equal(ns.PotionTypeEnabled("manaPotions"), true, "the other profile still shows Mana potions")
    equal(ns.db.bars[1].x, 100, "account profile keeps its own position")
    equal(ns.BarHasCategory(everyday, "quest"), true, "account profile keeps its category assignments")
    UnitName = function() return "Test" end
    GetRealmName = function() return "Realm" end
    assert(profiles:Switch(profiles:Active()))
    equal(ns.db.fishingAutoEquip, false, "switching back restores the opt-out")
    equal(ns.PotionTypeEnabled("manaPotions"), false, "switching back restores the potion type selection")
    equal(ns.db.bars[1].x, 300, "character layout restored")
    equal(ns.BarHasCategory(everyday, "quest"), false, "character profile restores its category assignments")

    settings.window:Hide()
    SlashCmdList.BARFORGE("unlock")
    equal(ns.frames[1].grip:IsShown(), true, "unlock makes each handle visible")
    equal(SLASH_BARFORGE2, "/bf", "/bf is a short alias, like /bs and /cm")
    SlashCmdList.BARFORGE("lock")
    equal(ns.IsLocked(), true, "lock hides the handles")
    equal(ns.frames[1].grip:IsShown(), false, "lock prevents dragging")
    local reloads = wow.reloads
    -- Changing the theme rebuilds settings and the preview, and back again.
    do
        local HC = ns.HammerCore
        HC.Skin.Choose("ivy")
        HC.Settings:Show("Bars", "Contents")
        ns.Preview:Show()
        local window, picker, cell = ns.Preview.window, ns.editPicker, ns.Preview.icons[1]
        equal(window.hcSkin ~= nil, true, "the preview is painted")
        equal(HC.Skin.Choose("forge"), true, "the theme changes")
        equal(ns.Preview.window ~= window and ns.Preview.icons[1] ~= cell, true, "the preview is rebuilt")
        equal(ns.Preview:IsShown(), true, "and still open")
        HC.Settings:Show("Bars", "Contents")
        equal(ns.editPicker ~= picker, true, "the new page owns the bar picker")
        for _, spec in ipairs(HC.Settings.order) do
            HC.Settings:Show(spec.name)
            for _, tab in ipairs(HC.Settings.pages[spec.name].tabs or {}) do HC.Settings:Show(spec.name, tab) end
        end
        equal(next(HC.Settings.errors), nil, "every page builds in the new theme")
        HC.Skin.Choose("ivy")
        equal(ns.Preview.window, window, "changing back returns the first preview")
        equal(ns.Preview.icons[1], cell, "with its buttons")
        equal(ns.editPicker, picker, "and the first page's picker")
        HC.Settings:Hide()
    end

    SlashCmdList.BARFORGE("reset settings")
    equal(type(BarforgeDB), "table", "factory reset waits for confirmation")
    local reset = wow.popups[#wow.popups]
    assert(reset, "factory reset confirmation opens")
    StaticPopupDialogs[reset].OnAccept()
    equal(BarforgeDB, nil, "factory reset clears the saved layout and profiles")
    equal(wow.reloads, reloads + 1, "factory reset reloads the client")
end

local function dev6Save()
    local db = dev2Save()
    db.bars[15] = { enabled = true, entries = {} }
    db.bars[16] = { enabled = true, entries = {}, size = 48, categories = { potions = true } }
    db.routes.drink = 15
    local copy = dev2Save()
    copy.bars[15] = { enabled = true, entries = {} }
    copy.bars[16] = { enabled = true, entries = {}, size = 48, categories = { potions = true } }
    copy.routes.drink = 15
    db.hcProfiles = { active = "Default", loaded = "Default", groups = { layout = true },
        list = { Default = {}, Copy = copy } }
    return db
end

run(false)
run(true)
run(false, dev6Save())
run(true, dev6Save())
run(false, dev2Save())
run(true, dev2Save())
io.write("Barforge Retail and Forever prototype tests passed\n")
