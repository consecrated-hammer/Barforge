local _, ns = ...
local HC = ns.HammerCore
local UI, T = HC.UI, HC.Theme
local Look = ns.Look

-- Barforge's settings: one Bars page for whichever bar is picked, and a
-- Categories table. HammerCore adds Visibility, Profiles and
-- the shared reference pages. Every control writes the same saved settings
-- the bars read; protected buttons change after combat via ns.Refresh.

local PAGE_BARS, PAGE_CATEGORIES = "Bars", "Categories"
local TAB_CONTENTS, TAB_LAYOUT, TAB_BUTTONS, TAB_VISIBILITY = "Contents", "Layout", "Buttons", "Visibility"
local ROW_H, MAX_ENTRIES, MAX_FLYOUTS = 56, ns.maxEntries, ns.maxManualFlyouts

local directions = { "RIGHT", "LEFT", "DOWN", "UP" }
local directionLabels = { "Left (grow right)", "Right (grow left)", "Top (grow down)", "Bottom (grow up)" }
local flyouts, flyoutLabels = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" }, { "Automatic", "Up", "Down", "Left", "Right" }
-- What "best first" means differs by category, so each names it plainly.
local bestLabels = {
    healthPotions = "Heals most", stones = "Heals most", bandages = "Heals most",
    combinedPotions = "One of each type first",
    manaPotions = "Most mana", food = "Restores most", drink = "Restores most",
    hearth = "Hearthstone first", mounts = "Fixed order", toys = "Fixed order", professions = "Fixed order",
    classBuffs = "Fixed order", resurrection = "Spells first",
}
local function choiceLabel(key, mode)
    if mode == "LAST" then return "Last used" end
    if mode == "SHUFFLE" then return "Shuffle after use" end
    return bestLabels[key] or "Highest level"
end
local CHOICE_HINT = "What this category's button offers first, plus any settings only this category has. Buttons used in combat update after combat ends."
local kinds = { item = true, spell = true, toy = true, outfit = true, mount = true }
local kindLabels = { item = "Item", spell = "Spell", toy = "Toy", outfit = "Transmog outfit" }

ns.selectedBar = ns.selectedBar or 1

local function selected() return ns.db.bars[ns.selectedBar] end
local function hasSelectedBar() return selected().created end

local function refreshPage()
    local settings = HC.Settings
    local page = settings.pages and settings.selected and settings.pages[settings.selected]
    if page and page.hcRefreshAll then page.hcRefreshAll() end
    if settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

-- ── New bar wizard ────────────────────────────────────────────────────────
-- Add bar can walk a new bar through the Bars tabs in order. Each step is
-- that tab's own controls; the wizard only adds the step strip, Back, Next
-- and Cancel above them, and a Start from choice on Contents. Cancel
-- deletes the bar. Picking another bar ends the wizard and keeps this one.
local WIZARD_STEPS = { TAB_CONTENTS, TAB_LAYOUT, TAB_BUTTONS, TAB_VISIBILITY }
local WIZARD_BLURBS = {
    "Choose what goes on it. Start from a preset, then add or remove.",
    "Which way it grows and how big the icons are. Drag it to place it.",
    "Outlines, tooltips and how its flyouts open.",
    "When it shows: combat, groups, mounts and more.",
}
local WIZARD_ICON = "Interface\\Icons\\INV_Staff_13"
local presets = {
    { key = "blank", label = "Nothing", categories = {} },
    { key = "healing", label = "Healing", name = "Healing",
        categories = { "healthPotions", "manaPotions", "potions", "stones", "bandages" } },
    { key = "supplies", label = "Supplies", name = "Supplies",
        categories = { "food", "drink", "buffFood", "flasks", "elixirs", "scrolls", "enhancements" } },
    { key = "travel", label = "Travel", name = "Travel", categories = { "hearth", "mounts", "toys" } },
    { key = "professions", label = "Professions", name = "Professions", categories = { "professions" } },
    { key = "classBuffs", label = "Class buffs", name = "Buffs", categories = { "classBuffs" } },
    { key = "resurrection", label = "Resurrection", name = "Resurrection", categories = { "resurrection" } },
    { key = "outfits", label = "Transmog outfits", name = "Outfits", categories = { "outfits" } },
}
local presetKeys, presetLabels, presetByKey = {}, {}, {}
for index, preset in ipairs(presets) do
    presetKeys[index], presetLabels[index], presetByKey[preset.key] = preset.key, preset.label, preset
end

-- Swaps the previous preset's categories for this one's, and its name too
-- unless the bar has been given a name of its own.
function ns.ApplyWizardPreset(key)
    local bar, preset = ns.db.bars[ns.selectedBar], presetByKey[key]
    if not (ns.wizard and preset) then return end
    local previous = presetByKey[ns.wizard.preset or "blank"]
    for _, old in ipairs(previous.categories) do bar.categories[old] = nil end
    for _, new in ipairs(preset.categories) do bar.categories[new] = true end
    if bar.label == nil or bar.label == previous.name then bar.label = preset.name end
    ns.wizard.preset = key
    ns.Refresh()
    refreshPage()
end

-- The controls each step wants used get a pulsing accent ring with a
-- turning star at one corner. A control calms down once it's been used;
-- Next keeps sparkling. Visibility can switch the effect off.
local wizardGlows = {}
ns.wizardGlows = wizardGlows
local function wizardSparkle(target, tab, action)
    local glow = CreateFrame("Frame", nil, target, "BackdropTemplate")
    glow:SetPoint("TOPLEFT", -4, 4)
    glow:SetPoint("BOTTOMRIGHT", 4, -4)
    glow:SetFrameLevel(target:GetFrameLevel() + 8)
    glow:EnableMouse(false)
    if glow.SetBackdrop then
        glow:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
        glow:SetBackdropBorderColor(T.Unpack("accent"))
    end
    local wash = glow:CreateTexture(nil, "BACKGROUND")
    wash:SetPoint("TOPLEFT", 2, -2)
    wash:SetPoint("BOTTOMRIGHT", -2, 2)
    wash:SetColorTexture(T.Unpack("accent"))
    wash:SetAlpha(0.12)
    local star = glow:CreateTexture(nil, "OVERLAY")
    star:SetTexture("Interface\\Cooldown\\star4")
    if star.SetBlendMode then star:SetBlendMode("ADD") end
    star:SetVertexColor(T.Unpack("accent"))
    star:SetSize(30, 30)
    star:SetPoint("CENTER", glow, "TOPRIGHT", -3, -3)
    local clock = 0
    glow:SetScript("OnUpdate", function(self, elapsed)
        clock = clock + (elapsed or 0)
        self:SetAlpha(0.6 + 0.4 * math.sin(clock * 4))
        if star.SetRotation then star:SetRotation(clock * 1.5) end
        star:SetSize(26 + 8 * math.abs(math.sin(clock * 2)), 26 + 8 * math.abs(math.sin(clock * 2)))
    end)
    glow:Hide()
    if action then
        target:HookScript(action, function()
            if ns.wizard then
                ns.wizard.used = ns.wizard.used or {}
                ns.wizard.used[glow] = true
            end
            glow:Hide()
        end)
    end
    wizardGlows[#wizardGlows + 1] = { glow = glow, tab = tab, calms = action ~= nil }
    return glow
end

local function wizardActive()
    return ns.wizard ~= nil and ns.wizard.bar == ns.selectedBar and selected().created
end

local function wizardStep()
    local page = HC.Settings.pages and HC.Settings.pages[PAGE_BARS]
    for step, tab in ipairs(WIZARD_STEPS) do
        if page and page.selectedTab == tab then return step end
    end
    return 1
end

function ns.SelectBar(index)
    if not index or not ns.db.bars[index].created then
        for i, bar in ipairs(ns.db.bars) do
            if bar.created then index = i; break end
        end
    end
    ns.selectedBar = index or 1
    if ns.wizard and ns.wizard.bar ~= ns.selectedBar then ns.wizard = nil end
    ns.RefreshPreview()
end

-- Opens the editor on one bar. The on-screen handles call this on click.
function ns.OpenBar(index, tab)
    ns.SelectBar(index)
    return HC.Settings:Show(PAGE_BARS, tab)
end

-- ── Shared pieces ─────────────────────────────────────────────────────────

-- Child frames share the page's refresh list and search index.
local function plumb(child, parent, parentRow)
    child.hcRefresh, child.hcRefreshAll = parent.hcRefresh, parent.hcRefreshAll
    child.hcHeaderOwner = parent.hcHeaderOwner or parent
    child.hcParentRow = parentRow
    return child
end

local function section(panel)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetSize(UI.CONTENT_WIDTH + UI.PAD * 2, 1)
    frame.hcColumns = 1
    return plumb(frame, panel)
end

-- Stacks sections top to bottom, skipping the ones that don't apply to the
-- bar being edited. Re-run on every refresh, so a new pick re-flows the tab.
local function flow(panel)
    local entries = {}
    local function add(fill, visible)
        local frame = section(panel)
        local bottom = fill(frame, -4)
        entries[#entries + 1] = { frame = frame, height = -UI.Flush(frame, bottom) + 4, visible = visible }
        return frame
    end
    local function layout()
        local y = -8
        for _, entry in ipairs(entries) do
            local shown = not entry.visible or entry.visible()
            entry.frame:SetShown(shown)
            if shown then
                entry.frame:ClearAllPoints()
                entry.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, y)
                entry.frame:SetHeight(entry.height)
                y = y - entry.height
            end
        end
        panel.hcSetBottom(y - 8)
        return y - 8
    end
    UI.OnRefresh(panel, layout)
    return add, layout
end

local function icon(parent, size)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetSize(size, size)
    if texture.SetTexCoord then texture:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    return texture
end

local function singleLine(fontString)
    fontString:SetJustifyH("LEFT")
    if fontString.SetWordWrap then fontString:SetWordWrap(false) end
    return fontString
end

local function forwardWheel(frame, handler)
    if not frame:GetScript("OnMouseWheel") then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", handler)
    end
    for _, child in ipairs({ frame:GetChildren() }) do forwardWheel(child, handler) end
end

local function scrollBody(_, delta)
    local page = HC.Settings.pages[PAGE_BARS]
    local body = page and page.bodies[page.selectedTab]
    if body and body:IsShown() then
        local scroll = body.scroll
        scroll:GetScript("OnMouseWheel")(scroll, delta)
    end
end

local function shiftStep(small, big)
    return (IsShiftKeyDown and IsShiftKeyDown()) and big or small
end

-- ── Entries ───────────────────────────────────────────────────────────────

local function entryName(entry)
    local id, kind = entry.id, entry.kind
    local name
    if kind == "outfit" then
        local outfit = ns.CustomEntry(entry)
        name = outfit and outfit.name
    elseif kind == "spell" then
        local getter = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        if getter then name = getter(id) end
    elseif kind == "toy" then
        if C_ToyBox and C_ToyBox.GetToyInfo then
            local _, toyName = C_ToyBox.GetToyInfo(id)
            name = toyName
        end
    else
        local getter = C_Item and (C_Item.GetItemNameByID or C_Item.GetItemInfo) or GetItemInfo
        if getter then name = getter(id) end
    end
    return ns.Plain(name) or ((kind or "item") .. ":" .. id)
end
ns.EntryName = entryName

-- A learned toy no longer sits in the bags, so use it from the Toy Box.
local function normalise(kind, id)
    if kind == "item" and PlayerHasToy and PlayerHasToy(id) and (ns.ItemCount(id) or 0) == 0 then
        return "toy", id
    end
    return kind, id
end

local function validId(id)
    return type(id) == "number" and id > 0 and id <= 2147483647
end

-- Accepts typed entry IDs, a pasted link, a bare item ID, or
-- the name of a known spell or an item the client has seen.
function ns.ParseEntry(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    local kind, id = text:match("|H(%a+):(%d+)")
    if not kind then kind, id = text:lower():match("^(%a+):(%d+)$") end
    if not kind and text:match("^%d+$") then kind, id = "item", text end
    id = tonumber(id)
    if kind then
        if kind == "mount" and validId(id) then
            local spell = ns.MountSpellID(id)
            if spell then return "spell", spell end
            return nil, nil, "Barforge couldn't find that mount ID in the Mount Journal."
        end
        if kinds[kind] and validId(id) then return normalise(kind, id) end
        return nil
    end
    if text == "" then return nil end
    local spellID
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(text)
        spellID = type(info) == "table" and info.spellID or nil
    elseif GetSpellInfo then
        spellID = select(7, GetSpellInfo(text))
    end
    spellID = ns.Plain(spellID)
    if validId(spellID) then return "spell", spellID end
    local getter = C_Item and C_Item.GetItemInfo or GetItemInfo
    local link = getter and ns.Plain(select(2, getter(text)))
    local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if validId(itemID) then return normalise("item", itemID) end
end

function ns.AddEntry(index, kind, id)
    local bar = ns.db.bars[index]
    if not bar.created then return false end
    if kind == "outfit" and not ns.CustomEntry({ kind = kind, id = id }) then
        HC.Print("That transmog outfit isn't available.")
        return false
    end
    for _, entry in ipairs(bar.entries) do
        if entry.kind == kind and entry.id == id then
            HC.Print("That entry is already on this bar.")
            return false
        end
    end
    if #bar.entries >= MAX_ENTRIES then
        HC.Print("This bar is full.")
        return false
    end
    bar.entries[#bar.entries + 1] = { kind = kind, id = id }
    bar.enabled = true
    ns.Refresh()
    return true
end

local function addSelected(kind, id)
    return ns.AddEntry(ns.selectedBar, kind, id)
end

-- ── Subgroups ─────────────────────────────────────────────────────────────
-- A subgroup is a named set of this bar's own buttons sharing one slot: the
-- first member sits on the bar and the rest go on its flyout. Saved as
-- bar.manualFlyouts (names by id) and entry.flyout (membership).

local function freeSubgroup(bar)
    for id = 1, MAX_FLYOUTS do
        if not bar.manualFlyouts[id] then return id end
    end
end

local function subgroupKey(id) return "group:" .. id end

-- Saves the bar's current order with keys put at anchorKey: in its place
-- when replace is set, otherwise straight after it. Call before changing
-- membership, so the moved buttons aren't listed twice.
local function placeKeys(index, anchorKey, keys, replace)
    local order = {}
    for _, button in ipairs(ns.BarButtons(index)) do
        if button.key == anchorKey then
            if not replace then order[#order + 1] = button.key end
            for _, key in ipairs(keys) do order[#order + 1] = key end
        else
            order[#order + 1] = button.key
        end
    end
    ns.db.bars[index].order = order
end

local function nameSubgroup(bar, title, id, onName)
    HC.Dialog:Prompt({ title = title, text = "Name this subgroup.", maxLetters = 24, default = bar.manualFlyouts[id],
        onAccept = function(name)
            name = name:match("^%s*(.-)%s*$")
            if name == "" then return "Enter a name for the subgroup." end
            for other, existing in pairs(bar.manualFlyouts) do
                if other ~= id and existing:lower() == name:lower() then return "This bar already has a subgroup with that name." end
            end
            onName(name)
            ns.Refresh()
            refreshPage()
        end })
end

-- Starts a subgroup, optionally with one entry in it. An entry with its own
-- button hands its place on the bar to the new subgroup.
local function newSubgroup(index, entry)
    local bar = ns.db.bars[index]
    local id = freeSubgroup(bar)
    if not id then return HC.Print("This bar has no room for another subgroup.") end
    nameSubgroup(bar, "New subgroup", id, function(name)
        if entry then
            local current = bar.manualFlyouts[entry.flyout] and subgroupKey(entry.flyout) or ns.EntryKey(entry)
            placeKeys(index, current, { subgroupKey(id) }, current == ns.EntryKey(entry))
            entry.flyout = id
        end
        if type(bar.expanded) == "table" then bar.expanded[subgroupKey(id)] = nil end
        bar.manualFlyouts[id] = name
    end)
end

local function renameSubgroup(index, id)
    local bar = ns.db.bars[index]
    nameSubgroup(bar, "Rename subgroup", id, function(name) bar.manualFlyouts[id] = name end)
end

-- Gives a member its own button again, just after its old subgroup.
local function takeOut(index, entry)
    local bar = ns.db.bars[index]
    if bar.manualFlyouts[entry.flyout] then
        placeKeys(index, subgroupKey(entry.flyout), { ns.EntryKey(entry) })
    end
    entry.flyout = nil
    ns.Refresh()
    refreshPage()
end

local function moveInto(index, entry, id)
    entry.flyout = id
    ns.Refresh()
    refreshPage()
end

-- One menu for an entry: join a subgroup, move to another, or come out.
local function openEntrySubgroups(index, entry, anchor)
    local bar = ns.db.bars[index]
    local inside = bar.manualFlyouts[entry.flyout] ~= nil
    local items = { { text = inside and "Move to" or "Add to subgroup", title = true } }
    if inside then
        items[#items + 1] = { text = "Own button on the bar", func = function() takeOut(index, entry) end }
    end
    for id = 1, MAX_FLYOUTS do
        local name = bar.manualFlyouts[id]
        if name and id ~= entry.flyout then
            items[#items + 1] = { text = name, func = function() moveInto(index, entry, id) end }
        end
    end
    if freeSubgroup(bar) then
        if #items > 1 then items[#items + 1] = { separator = true } end
        items[#items + 1] = { text = "New subgroup...", func = function() newSubgroup(index, entry) end }
    end
    HC.Menu:Open(items, anchor, 220)
end

-- "Show as" choices at the end of a category or subgroup's Items menu.
local function addShowAs(menu, index, buttonKey, reopen)
    local every = ns.ShowsEveryItem(index, buttonKey)
    menu[#menu + 1] = { separator = true }
    menu[#menu + 1] = { text = "Show as", title = true }
    menu[#menu + 1] = { text = "Flyout", checked = not every, func = function()
        ns.SetShowsEveryItem(index, buttonKey, false); refreshPage(); reopen()
    end }
    menu[#menu + 1] = { text = "Row of choices on the bar", checked = every, func = function()
        ns.SetShowsEveryItem(index, buttonKey, true); refreshPage(); reopen()
    end }
end

-- Ticks which of this bar's own buttons belong to one subgroup.
function ns.OpenSubgroupItems(index, id, anchor)
    local bar = ns.db.bars[index]
    local menu = { { text = bar.manualFlyouts[id], title = true } }
    for _, entry in ipairs(bar.entries) do
        local here = entry.flyout == id
        local elsewhere = not here and bar.manualFlyouts[entry.flyout]
        menu[#menu + 1] = { text = entryName(entry) .. (elsewhere and ("  (" .. elsewhere .. ")") or ""),
            checked = here, func = function()
                if here then takeOut(index, entry) else moveInto(index, entry, id) end
                ns.OpenSubgroupItems(index, id, anchor)
            end }
    end
    if #menu == 1 then menu[2] = { text = "Add buttons to this bar first", disabled = true } end
    addShowAs(menu, index, subgroupKey(id), function() ns.OpenSubgroupItems(index, id, anchor) end)
    menu[#menu + 1] = { separator = true }
    menu[#menu + 1] = { text = "Done", func = function() end }
    return HC.Menu:Open(menu, anchor, 260)
end

-- Removing a subgroup asks what happens to its buttons.
local function openRemoveSubgroup(index, id, anchor)
    local bar = ns.db.bars[index]
    local function remove(keep)
        local keys = {}
        for _, entry in ipairs(bar.entries) do
            if entry.flyout == id then keys[#keys + 1] = ns.EntryKey(entry) end
        end
        placeKeys(index, subgroupKey(id), keep and keys or {}, true)
        for position = #bar.entries, 1, -1 do
            local entry = bar.entries[position]
            if entry.flyout == id then
                if keep then entry.flyout = nil else table.remove(bar.entries, position) end
            end
        end
        bar.manualFlyouts[id] = nil
        ns.Refresh()
        refreshPage()
    end
    HC.Menu:Open({
        { text = "Remove " .. bar.manualFlyouts[id], title = true },
        { text = "Keep its buttons on the bar", func = function() remove(true) end },
        { text = "Remove its buttons too", func = function() remove(false) end },
    }, anchor, 240)
end

local function isMountCursor(kind, detail)
    return kind == "mount" or (kind == "companion" and detail == "MOUNT")
end

local function cursorInfo()
    if not GetCursorInfo then return end
    local kind, id, detail, spellID = GetCursorInfo()
    return ns.Plain(kind), ns.Plain(id), ns.Plain(detail), ns.Plain(spellID)
end

local pickedMount, pendingMount
local function sameMountCursor(kind, id, detail)
    return pickedMount and pickedMount.kind == kind and pickedMount.id == id and pickedMount.detail == detail
end

function ns.CheckMountCursor()
    if not (pickedMount or pendingMount) then return end
    local kind, id, detail = cursorInfo()
    if not sameMountCursor(kind, id, detail) then pickedMount = nil end
    if pendingMount and kind then
        if isMountCursor(kind, detail) then
            pickedMount = { kind = kind, id = id, detail = detail, spell = pendingMount.spell }
        end
        pendingMount = nil
    end
end

-- A mount picked up as a spell can put an opaque companion index on the
-- cursor. Remember the summon spell while the pickup source still has it.
local function rememberMount(spell)
    pickedMount, pendingMount = nil, nil
    if not validId(spell) then return end
    local kind, id, detail = cursorInfo()
    if isMountCursor(kind, detail) then
        pickedMount = { kind = kind, id = id, detail = detail, spell = spell }
    elseif not kind and C_Timer and C_Timer.After then
        local pickup = { spell = spell }
        pendingMount = pickup
        C_Timer.After(0.5, function()
            if pendingMount ~= pickup then return end
            ns.CheckMountCursor()
            pendingMount = nil
        end)
    end
end

if hooksecurefunc and C_MountJournal then
    if C_MountJournal.Pickup then
        hooksecurefunc(C_MountJournal, "Pickup", function(displayIndex)
            rememberMount(ns.MountSpellID(nil, ns.Plain(displayIndex)))
        end)
    end
    if C_MountJournal.GetMountFromSpell then
        local function rememberSpellPickup(spell)
            spell = ns.Plain(spell)
            if type(spell) == "string" and C_Spell and C_Spell.GetSpellInfo then
                local info = C_Spell.GetSpellInfo(spell)
                spell = info and ns.Plain(info.spellID)
            end
            local mountID = validId(spell) and ns.Plain(C_MountJournal.GetMountFromSpell(spell))
            rememberMount(validId(mountID) and spell or nil)
        end
        if C_Spell and C_Spell.PickupSpell then
            hooksecurefunc(C_Spell, "PickupSpell", rememberSpellPickup)
        end
        if PickupSpell and PickupSpell ~= (C_Spell and C_Spell.PickupSpell) then
            hooksecurefunc("PickupSpell", rememberSpellPickup)
        end
        if C_SpellBook and C_SpellBook.PickupSpellBookItem and C_SpellBook.GetSpellBookItemInfo then
            hooksecurefunc(C_SpellBook, "PickupSpellBookItem", function(slot, bank)
                local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                rememberSpellPickup(info and info.spellID)
            end)
        end
    end
end

local function cursorEntry(mountOnly)
    if pendingMount then ns.CheckMountCursor() end
    local kind, id, detail, spellID = cursorInfo()
    local isMount = isMountCursor(kind, detail)
    if mountOnly and not isMount then return end
    if kind == "spell" then
        id = spellID
    elseif isMount then
        local summonSpell
        if sameMountCursor(kind, id, detail) then
            summonSpell = pickedMount.spell
        elseif kind == "mount" then
            summonSpell = ns.MountSpellID(id, detail)
        end
        if not validId(summonSpell) then return nil, nil, "Barforge couldn't read that mount. Try entering its mount ID." end
        kind, id = "spell", summonSpell
    end
    if kinds[kind] and validId(id) then return normalise(kind, id) end
end

local function acceptCursor(mountOnly)
    local kind, id, problem = cursorEntry(mountOnly)
    if problem then HC.Print(problem) end
    if not kind then return false end
    if addSelected(kind, id) then
        pickedMount, pendingMount = nil, nil
        if ClearCursor then ClearCursor() end
    end
    return true
end

local function ownedChoices()
    local list = { { value = "", label = "Search your bags and collections" } }
    local seen = {}
    for _, category in ipairs(ns.categories) do
        for _, entry in ipairs(ns.currentInventory and ns.currentInventory[category.key] or {}) do
            local kind = entry.kind or "item"
            local key = kind .. ":" .. entry.id
            if not seen[key] then
                seen[key] = true
                list[#list + 1] = { value = key,
                    label = entryName({ kind = kind, id = entry.id }) .. "  (" .. category.label .. ")" }
            end
        end
    end
    return list
end

-- ── Summaries ─────────────────────────────────────────────────────────────

local function plural(count, one, many)
    return count .. " " .. (count == 1 and one or many)
end

local function inBags(key)
    local list = ns.currentInventory and ns.currentInventory[key]
    return list or {}
end

function ns.BarSummary(index)
    local names = {}
    for _, category in ipairs(ns.BarCategories(index)) do names[#names + 1] = category.label end
    local entries = #ns.db.bars[index].entries
    if entries > 0 then names[#names + 1] = plural(entries, "manual entry", "manual entries") end
    return #names > 0 and table.concat(names, ", ") or "Empty"
end

local function categorySummary(key)
    local list = inBags(key)
    if key == "outfits" and #list == 0 then return "No saved outfits available" end
    if key == "classBuffs" and #list == 0 then return "No class buffs known" end
    if key == "resurrection" and #list == 0 then return "No resurrection spells or items" end
    if #list == 0 then return "None in your bags right now" end
    return plural(#list, "choice", "choices") .. " available"
end

-- ── Category rows ─────────────────────────────────────────────────────────

local function setChoice(key, value)
    if value ~= ns.db.primaryModes[key] then ns.db.primaryHistory[key] = nil end
    ns.db.primaryModes[key] = value
    ns.Refresh()
end

local function barsWith(key)
    local names = {}
    for index in ipairs(ns.db.bars) do
        if ns.BarHasCategory(index, key) then names[#names + 1] = ns.BarLabel(index) end
    end
    if #names == 0 then return "Not on a bar" end
    if #names == 1 then return "On " .. names[1] end
    return "On " .. #names .. " bars"
end

-- Ticks which bars show one category; the menu reopens after each tick.
function ns.OpenCategoryBars(key, anchor)
    local menu = { { text = "Show on", title = true } }
    for index, bar in ipairs(ns.db.bars) do
        if bar.created then
            local on = ns.BarHasCategory(index, key)
            menu[#menu + 1] = { text = ns.BarLabel(index), checked = on, func = function()
                ns.SetBarCategory(index, key, not on)
                refreshPage()
                ns.OpenCategoryBars(key, anchor)
            end }
        end
    end
    if #menu == 1 then menu[2] = { text = "No bars yet. Add one on Bars.", disabled = true } end
    menu[#menu + 1] = { separator = true }
    menu[#menu + 1] = { text = "Done", func = function() end }
    return HC.Menu:Open(menu, anchor, 200)
end

-- One row per category: what's in the bags, which bars show it, and what
-- its button offers first. Bars choose their categories on Edit bar.
local function categoryRow(frame, y, category)
    local key = category.key
    local row = plumb(UI.Row(frame, y, ROW_H), frame)
    row.hcHintTitle = category.label
    UI.RegisterRow(frame, row, category.label)
    local glyph = icon(row, 30)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    glyph:SetTexture(Look.categoryIcons[key])
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 10, 0)
    name:SetText(category.label)
    local detail = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    detail:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 10, 1)
    local barsWidth, gearSize, gap = 150, 26, 6
    local barsX = row.hcWidth - UI.CELL_INSET - barsWidth - gap - gearSize
    detail:SetPoint("RIGHT", row, "LEFT", barsX - 10, 0)
    name:SetPoint("RIGHT", row, "LEFT", barsX - 10, 0)
    local barsTitle = UI.FontString(row, "GameFontHighlightSmall", "muted")
    barsTitle:SetPoint("TOPLEFT", barsX, -6)
    barsTitle:SetText("Bars")
    local bars = UI.SelectButton(row, barsWidth, gearSize)
    bars:SetPoint("TOPLEFT", barsX, -21)
    UI.AttachHint(bars, category.label .. " bars", "Tick every bar that should show this category.")
    bars:SetScript("OnClick", function(self) ns.OpenCategoryBars(key, self) end)
    local options = UI.Button(row, gearSize, gearSize)
    options:SetPoint("LEFT", bars, "RIGHT", gap, 0)
    local gear = options:CreateTexture(nil, "ARTWORK")
    gear:SetTexture("Interface\\WorldMap\\GEAR_64GREY")
    gear:SetSize(16, 16)
    gear:SetPoint("CENTER")
    local function summary()
        local text = choiceLabel(key, ns.db.primaryModes[key])
        if key == "toys" then
            local mode, order = ns.db.toyMode or "AUTO", ns.db.primaryModes[key]
            for index, value in ipairs(ns.toyModes) do
                if value == mode then text = ns.toyModeShort[index] end
            end
            if order == "LAST" then text = text .. ", last used" elseif order == "SHUFFLE" then text = text .. ", shuffled" end
        end
        return text
    end
    UI.AttachHint(options, category.label .. " options", function()
        local text = summary()
        if key == "professions" then
            text = text .. "\nAuto-equip fishing pole " .. (ns.db.fishingAutoEquip == false and "off" or "on")
        end
        return text .. "\n" .. CHOICE_HINT
    end)
    local function open()
        local current = ns.db.primaryModes[key] or "PRIORITY"
        local menu = { { text = "Show first", title = true } }
        for _, mode in ipairs({ "PRIORITY", "LAST", "SHUFFLE" }) do
            menu[#menu + 1] = { text = choiceLabel(key, mode), checked = current == mode, func = function()
                setChoice(key, mode); refreshPage()
            end }
        end
        if key == "toys" then
            local toyMode = ns.db.toyMode or "AUTO"
            menu[#menu + 1] = { separator = true }
            menu[#menu + 1] = { text = "Toys to show", title = true }
            for index, mode in ipairs(ns.toyModes) do
                menu[#menu + 1] = { text = ns.toyModeLabels[index], checked = toyMode == mode, func = function()
                    ns.db.toyMode = mode; ns.Refresh(); refreshPage()
                end }
            end
        elseif key == "combinedPotions" then
            menu[#menu + 1] = { separator = true }
            menu[#menu + 1] = { text = "Potion types to show", title = true }
            for _, kind in ipairs(ns.potionTypes) do
                local potionKey = kind.key
                menu[#menu + 1] = { text = kind.label, checked = ns.PotionTypeEnabled(potionKey), func = function()
                    ns.db.combinedPotionTypes[potionKey] = not ns.PotionTypeEnabled(potionKey)
                    ns.Refresh()
                    refreshPage()
                    open()
                end }
            end
        elseif key == "professions" then
            local autoEquip = ns.db.fishingAutoEquip ~= false
            menu[#menu + 1] = { separator = true }
            menu[#menu + 1] = { text = "Fishing", title = true }
            menu[#menu + 1] = { text = "Auto-equip fishing pole", checked = autoEquip, func = function()
                ns.db.fishingAutoEquip = not autoEquip
                ns.Refresh()
                refreshPage()
            end }
        end
        HC.Menu:Open(menu, options, 220)
    end
    options:SetScript("OnClick", open)
    if key == "outfits" then options:Hide() end
    row.options, row.bars = options, bars
    UI.OnRefresh(frame, function()
        detail:SetText(categorySummary(key))
        bars:SetText(barsWith(key))
    end)
    ns.categoryOptions = ns.categoryOptions or {}
    ns.categoryOptions[key] = row
    ns.categoryDetails = ns.categoryDetails or {}
    ns.categoryDetails[key] = detail
    return row.hcNextY
end

-- Ticks which of a category's items this bar shows. Unticking hides an item
-- from this bar only; hidden items not in the bags stay listed to restore.
function ns.OpenItemsMenu(index, key, anchor)
    local bar = ns.db.bars[index]
    local hidden = bar.excluded[key] or {}
    local label
    for _, category in ipairs(ns.categories) do if category.key == key then label = category.label end end
    local menu = { { text = (label or key) .. " on " .. ns.BarLabel(index), title = true } }
    local seen = {}
    for _, entry in ipairs(inBags(key)) do
        local itemKey = ns.EntryKey(entry)
        if not seen[itemKey] then
            seen[itemKey] = true
            local itemName = entryName({ kind = entry.kind or "item", id = entry.id })
            menu[#menu + 1] = { text = itemName, checked = not hidden[itemKey], func = function()
                if hidden[itemKey] then ns.RestoreToBar(index, key, itemKey)
                else ns.HideFromBar(index, key, entry, itemName) end
                refreshPage()
                ns.OpenItemsMenu(index, key, anchor)
            end }
        end
    end
    for itemKey, entry in pairs(hidden) do
        if not seen[itemKey] then
            menu[#menu + 1] = { text = (entry.label or entryName(entry)) .. "  (not in bags)", checked = false, func = function()
                ns.RestoreToBar(index, key, itemKey)
                refreshPage()
                ns.OpenItemsMenu(index, key, anchor)
            end }
        end
    end
    if #menu == 1 then menu[2] = { text = "None in your bags right now", disabled = true } end
    addShowAs(menu, index, "category:" .. key, function() ns.OpenItemsMenu(index, key, anchor) end)
    menu[#menu + 1] = { separator = true }
    menu[#menu + 1] = { text = "Done", func = function() end }
    return HC.Menu:Open(menu, anchor, 260)
end

local function firstBar()
    for index, bar in ipairs(ns.db.bars) do
        if bar.created then return index end
    end
end

local function hasRoom()
    for _, bar in ipairs(ns.db.bars) do
        if not bar.created then return true end
    end
end

-- ── Edit bar: picker ──────────────────────────────────────────────────────

local function pickerChoices()
    local values, labels = {}, {}
    for index, bar in ipairs(ns.db.bars) do
        if bar.created then
            values[#values + 1] = index
            labels[#labels + 1] = ns.BarLabel(index) .. (bar.enabled and "" or " (off)")
        end
    end
    return values, labels
end

local PICKER_H = 112
local CARD_H = 64

-- A small "Your bars" heading with Add bar at its right, then the bar being
-- edited: the dropdown is its name, what's on it sits underneath, and its
-- on/off switch is at the right.
local function buildPicker(frame)
    local heading = UI.FontString(frame, "GameFontHighlightSmall", "muted")
    heading:SetPoint("TOPLEFT", UI.PAD + 2, -14)
    heading:SetText("YOUR BARS")
    local addBar = UI.Button(frame, 100, 24, "primary")
    addBar:SetPoint("TOPRIGHT", frame, "TOPLEFT", UI.PAD + UI.CONTENT_WIDTH, -6)
    addBar:SetText("+ Add bar")
    UI.AttachHint(addBar, "Add bar", function()
        return ns.db.addBarWizard ~= false and "Create a bar and set it up step by step." or "Create a bar and give it a name."
    end)
    addBar:SetScript("OnClick", function() ns.NewBarAndOpen() end)
    ns.addBarButton = addBar


    local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    card:SetPoint("TOPLEFT", UI.PAD, -38)
    card:SetSize(UI.CONTENT_WIDTH, CARD_H)
    T.Surface(card, "raised", "edge")
    plumb(card, frame)
    local tag = card:CreateTexture(nil, "ARTWORK")
    tag:SetPoint("TOPLEFT", 1, -1)
    tag:SetPoint("BOTTOMLEFT", 1, 1)
    tag:SetWidth(4)
    local glyph = icon(card, 40)
    glyph:SetPoint("LEFT", 14, 0)

    local pick = UI.CompactSelect(card, "Bar", "Pick the bar to edit. You can also right-click a bar's gold handle on screen.",
        0, 0, 220, pickerChoices, function() return select(2, pickerChoices()) end,
        function() return ns.selectedBar end, function(value) ns.SelectBar(value) end)
    pick:ClearAllPoints()
    pick:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, 4)
    if pick.hcTitle then pick.hcTitle:Hide() end
    local empty = singleLine(T.Font(UI.FontString(card, "GameFontHighlight"), 14))
    empty:SetPoint("LEFT", glyph, "RIGHT", 12, 0)
    empty:SetText("No bars yet")

    ns.NewBarAndOpen = function()
        local index = ns.NewBar(true)
        if index then
            ns.wizard = ns.db.addBarWizard ~= false and { bar = index } or nil
            ns.OpenBar(index, TAB_CONTENTS)
            refreshPage()
        else HC.Print("every bar slot is in use - delete one to add another") end
    end

    -- Delete sits at the far right as a bin that turns red on hover.
    local bin = CreateFrame("Button", nil, card)
    bin:SetSize(28, 28)
    bin:SetPoint("RIGHT", -12, 0)
    local binIcon = bin:CreateTexture(nil, "ARTWORK")
    binIcon:SetTexture("Interface\\AddOns\\Barforge\\Textures\\Bin.tga")
    binIcon:SetSize(18, 18)
    binIcon:SetPoint("CENTER")
    binIcon:SetVertexColor(T.Unpack("muted"))
    bin.icon = binIcon
    bin:SetScript("OnEnter", function(self)
        binIcon:SetVertexColor(T.Unpack("danger"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Delete this bar")
        GameTooltip:AddLine("Removes the bar, its categories and its items. Asks first.", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    bin:SetScript("OnLeave", function(self)
        binIcon:SetVertexColor(T.Unpack("muted"))
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    bin:SetScript("OnClick", function()
        local index = ns.selectedBar
        HC.Dialog:Confirm({ title = "Delete " .. ns.BarLabel(index), text = "Remove this bar, its categories and its items?",
            accept = "Delete", onAccept = function()
                ns.DeleteBar(index)
                ns.SelectBar(firstBar())
                refreshPage()
            end })
    end)
    ns.deleteBarButton = bin

    local switch = UI.Switch(card)
    switch:SetSize(70, 28)
    switch:SetPoint("RIGHT", bin, "LEFT", -4, 0)
    switch.Text:Hide()
    UI.AttachHint(switch, "On or off", "Turn this bar on or off. A bar shows once it has something to use.")
    switch:SetScript("OnClick", function()
        selected().enabled = not selected().enabled
        ns.Refresh()
        refreshPage()
    end)

    local note = singleLine(UI.FontString(card, "GameFontHighlightSmall", "muted"))
    note:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 14, -2)
    note:SetPoint("RIGHT", switch, "LEFT", -12, 0)
    card.pick, card.switch = pick, switch
    ns.editPicker = card
    frame.hcRestore = function() ns.editPicker = card end

    UI.OnRefresh(card, function()
        local bar = selected()
        UI.SetEnabled(addBar, hasRoom())
        pick:SetShown(bar.created)
        switch:SetShown(bar.created)
        bin:SetShown(bar.created)
        empty:SetShown(not bar.created)
        if not bar.created then
            tag:SetColorTexture(Look.Unpack("off"))
            glyph:SetTexture(Look.barIcon)
            glyph:SetDesaturated(true)
            note:SetText("Click Add bar to make your first one.")
            return
        end
        tag:SetColorTexture(Look.Unpack(bar.enabled and "barforge" or "off"))
        glyph:SetTexture(Look.BarIcon(ns.selectedBar))
        glyph:SetDesaturated(not bar.enabled)
        note:SetText(ns.BarSummary(ns.selectedBar))
        switch:SetChecked(bar.enabled)
    end)
    -- While the wizard runs, a banner covers Your bars and the picker, and the
    -- header tabs hide: its numbered steps and Back/Next lead the way instead.
    local banner = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    banner:SetPoint("TOPLEFT", UI.PAD, -4)
    banner:SetSize(UI.CONTENT_WIDTH, PICKER_H - 8)
    banner:SetFrameLevel(frame:GetFrameLevel() + 10)
    banner:EnableMouse(true)
    T.Surface(banner, "raised", "accent")
    plumb(banner, frame)
    local glow = banner:CreateTexture(nil, "BORDER")
    glow:SetPoint("TOPLEFT", 2, -2)
    glow:SetPoint("BOTTOMRIGHT", -2, 2)
    glow:SetColorTexture(T.Unpack("accent"))
    glow:SetAlpha(0.07)
    local wand = icon(banner, 34)
    wand:SetPoint("TOPLEFT", 12, -12)
    wand:SetTexture(WIZARD_ICON)
    local title = T.Text(T.Font(UI.FontString(banner, "GameFontHighlight"), 16), "accent")
    title:SetPoint("TOPLEFT", wand, "TOPRIGHT", 10, -1)
    title:SetText("Set up your new bar")
    local blurb = singleLine(UI.FontString(banner, "GameFontHighlightSmall", "muted"))
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    blurb:SetPoint("RIGHT", banner, "RIGHT", -12, 0)
    local cancel = UI.Button(banner, 70, 22)
    cancel:SetPoint("TOPRIGHT", -10, -10)
    cancel:SetText("Cancel")
    UI.AttachHint(cancel, "Cancel", "Stop setting up and delete this new bar.")
    local nextStep = UI.Button(banner, 84, 24, "primary")
    nextStep:SetPoint("BOTTOMRIGHT", -10, 10)
    local back = UI.Button(banner, 64, 24)
    back:SetPoint("RIGHT", nextStep, "LEFT", -6, 0)
    back:SetText("Back")
    UI.AttachHint(back, "Back", "The previous step.")
    UI.AttachHint(nextStep, "Next", function()
        return wizardStep() == #WIZARD_STEPS and "Finish setting up this bar." or "The next step. Everything here can be changed later."
    end)
    local function goStep(step)
        HC.Settings:Select(PAGE_BARS, WIZARD_STEPS[step])
        refreshPage()
    end
    -- Numbered steps along the bottom: done ones tick and can be revisited.
    local markers, x = {}, 12
    for step, tab in ipairs(WIZARD_STEPS) do
        local marker = CreateFrame("Button", nil, banner)
        marker:SetHeight(22)
        marker:SetPoint("BOTTOMLEFT", x, 11)
        local dot = T.Icon(marker:CreateTexture(nil, "ARTWORK"), "Circle.tga")
        dot:SetSize(20, 20)
        dot:SetPoint("LEFT")
        local number = T.Font(UI.FontString(marker, "GameFontHighlightSmall"), 11)
        number:SetPoint("CENTER", dot, "CENTER", 0, 0)
        number:SetText(step)
        local tick = marker:CreateTexture(nil, "OVERLAY")
        tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        tick:SetSize(14, 14)
        tick:SetPoint("CENTER", dot, "CENTER")
        local label = UI.FontString(marker, "GameFontHighlightSmall")
        label:SetPoint("LEFT", dot, "RIGHT", 5, 0)
        label:SetText(tab)
        local width = 25 + math.max(32, (label.GetStringWidth and label:GetStringWidth() or 0) or 0)
        marker:SetWidth(width)
        marker:SetScript("OnClick", function() if step < wizardStep() then goStep(step) end end)
        x = x + width + 8
        if step < #WIZARD_STEPS then
            local line = marker:CreateTexture(nil, "ARTWORK")
            line:SetSize(12, 2)
            line:SetPoint("LEFT", marker, "RIGHT", -2, 0)
            marker.line = line
            x = x + 10
        end
        marker.dot, marker.number, marker.tick, marker.label = dot, number, tick, label
        markers[step] = marker
    end
    back:SetScript("OnClick", function() goStep(math.max(1, wizardStep() - 1)) end)
    nextStep:SetScript("OnClick", function()
        local step = wizardStep()
        if step < #WIZARD_STEPS then return goStep(step + 1) end
        ns.wizard = nil
        HC.Print(ns.BarLabel(ns.selectedBar) .. " is ready. Drag it into place while settings is open.")
        goStep(1)
    end)
    cancel:SetScript("OnClick", function()
        local index = ns.wizard and ns.wizard.bar
        ns.wizard = nil
        if index then ns.DeleteBar(index) end
        ns.SelectBar()
        goStep(1)
    end)
    UI.OnRefresh(frame, function()
        local on, step = wizardActive(), wizardStep()
        banner:SetShown(on)
        heading:SetShown(not on)
        addBar:SetShown(not on)
        card:SetShown(not on)
        if on then
            for _, tabButton in ipairs(HC.Settings.tabButtons or {}) do tabButton:Hide() end
        end
        title:SetText(("Set up %s"):format(ns.BarLabel(ns.selectedBar)))
        blurb:SetText(("Step %d of %d.  %s"):format(step, #WIZARD_STEPS, WIZARD_BLURBS[step]))
        nextStep:SetText(step == #WIZARD_STEPS and "Finish" or "Next")
        UI.SetEnabled(back, step > 1)
        local sparkle, used = on and ns.db.wizardSparkle ~= false, ns.wizard and ns.wizard.used or {}
        for _, item in ipairs(wizardGlows) do
            item.glow:SetShown(sparkle and (item.tab == nil or item.tab == WIZARD_STEPS[step])
                and not (item.calms and used[item.glow]))
        end
        for index, marker in ipairs(markers) do
            local done, current = index < step, index == step
            marker.dot:SetVertexColor(T.Unpack((done or current) and "accent" or "edge"))
            marker.dot:SetAlpha(current and 1 or done and 0.55 or 1)
            marker.number:SetShown(not done)
            T.Text(marker.number, current and "raised" or "muted")
            marker.tick:SetShown(done)
            T.Text(marker.label, current and "text" or done and "accent" or "muted")
            if marker.line then marker.line:SetColorTexture(T.Unpack(done and "accent" or "edge")) end
        end
    end)
    wizardSparkle(nextStep)
    ns.wizardButtons = { next = nextStep, back = back, cancel = cancel, banner = banner, title = title,
        blurb = blurb, markers = markers }
    forwardWheel(frame, scrollBody)
end

-- ── Edit bar: contents ────────────────────────────────────────────────────

local function dropZone(frame, y)
    local zone = CreateFrame("Button", nil, frame, "BackdropTemplate")
    zone:SetPoint("TOPLEFT", UI.PAD, y - 4)
    zone:SetSize(UI.CONTENT_WIDTH, 58)
    zone:EnableMouse(true)
    T.Surface(zone, "field", "edge")
    zone:SetBackdropBorderColor(Look.Unpack("handleEdge"))
    local glyph = icon(zone, 30)
    glyph:SetPoint("LEFT", 14, 0)
    glyph:SetTexture(Look.barIcon)
    local title = singleLine(UI.FontString(zone, "GameFontHighlight"))
    title:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, 0)
    title:SetText("Drop an item, spell, toy, mount, or outfit here")
    title:SetTextColor(Look.Unpack("barforge"))
    local hint = singleLine(UI.FontString(zone, "GameFontHighlightSmall", "muted"))
    hint:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 12, 1)
    hint:SetText("Drag from your bags, spellbook, collections or transmog window.")
    zone:SetScript("OnReceiveDrag", function()
        if acceptCursor() then refreshPage() end
    end)
    zone:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and acceptCursor() then refreshPage() end
    end)
    -- A Mount Journal drag starts on another frame. Accept the release when
    -- this box is the topmost target, even if it never gets OnReceiveDrag.
    zone:RegisterEvent("GLOBAL_MOUSE_UP")
    zone:SetScript("OnEvent", function(self, _, button)
        if button == "LeftButton" and self:IsVisible() and GetMouseFoci and GetMouseFoci()[1] == self
            and acceptCursor(true) then
            refreshPage()
        end
    end)
    zone:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(Look.Unpack(cursorEntry() and "barforgeHover" or "barforge"))
    end)
    zone:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(Look.Unpack("handleEdge")) end)
    UI.RegisterRow(frame, zone, "Drop an item, spell, toy, mount, or outfit")
    ns.dropZone = zone
    return y - 72
end

local function contentsRows()
    local rows, buttons = {}, ns.BarButtons(ns.selectedBar)
    for position, button in ipairs(buttons) do
        button.position, button.count = position, #buttons
        rows[#rows + 1] = button
        for memberIndex, entry in ipairs(button.members or {}) do
            rows[#rows + 1] = { key = ns.EntryKey(entry), entry = entry, siblings = button.members,
                position = memberIndex, count = #button.members }
        end
    end
    return rows, #buttons
end

local function moveContentsRow(button, offset)
    if not button then return end
    if not button.siblings then
        if ns.MoveBarButton(ns.selectedBar, button.key, offset) then refreshPage() end
        return
    end
    local nextEntry = button.siblings[button.position + offset]
    if not nextEntry then return end
    local entries, from, to = selected().entries
    for index, entry in ipairs(entries) do
        if entry == button.entry then from = index
        elseif entry == nextEntry then to = index end
    end
    if from and to then
        entries[from], entries[to] = entries[to], entries[from]
        ns.Refresh()
        refreshPage()
    end
end

-- Rows come in three kinds: categories, a bar's own buttons, and subgroups.
-- Subgroup members follow their subgroup, inset behind a guide line, and
-- keep their own controls so each can be reordered or moved directly.
local NAME_RIGHT = 318
local function buttonRow(frame, y, slot, current)
    local row = plumb(UI.Row(frame, y, 48), frame)
    local guide = row:CreateTexture(nil, "ARTWORK")
    guide:SetPoint("TOPLEFT", UI.CELL_INSET + 6, 0)
    guide:SetPoint("BOTTOMLEFT", UI.CELL_INSET + 6, 0)
    guide:SetWidth(2)
    guide:SetColorTexture(T.Unpack("muted"))
    guide:SetAlpha(0.5)
    local glyph = icon(row, 28)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 10, 1)
    name:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT, 0)
    local detail = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    detail:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 10, -1)
    detail:SetPoint("RIGHT", row, "RIGHT", -NAME_RIGHT, 0)
    local remove = UI.Button(row, 74, 24, "danger")
    remove:SetPoint("RIGHT", -UI.CELL_INSET, 0)
    remove:SetText("Remove")
    UI.AttachHint(remove, "Remove", function()
        local button = current()
        if button and button.manualFlyout then return "Take this subgroup off the bar. Choose whether its buttons stay." end
        if button and button.siblings then return "Take this button out of the subgroup and off the bar." end
        return "Take this button off the bar."
    end)
    remove:SetScript("OnClick", function(self)
        local button = current()
        if not button then return end
        if button.manualFlyout then return openRemoveSubgroup(ns.selectedBar, button.manualFlyout, self) end
        if button.category then
            ns.SetBarCategory(ns.selectedBar, button.category.key, false)
        else
            local entries = selected().entries
            for position, entry in ipairs(entries) do
                if entry == button.entry then table.remove(entries, position); break end
            end
            ns.Refresh()
        end
        refreshPage()
    end)
    local function arrow(button, up)
        local chevron = T.Icon(button:CreateTexture(nil, "OVERLAY"), "Chevron.tga", "text")
        chevron:SetSize(12, 12)
        chevron:SetPoint("CENTER")
        if up and chevron.SetRotation then chevron:SetRotation(math.pi) end
        button.arrow = chevron
    end
    local down = UI.Button(row, 28, 24)
    down:SetPoint("RIGHT", remove, "LEFT", -8, 0)
    arrow(down, false)
    UI.AttachHint(down, "Move later", "One place later on the bar, or in its subgroup.")
    down:SetScript("OnClick", function()
        moveContentsRow(current(), 1)
    end)
    local up = UI.Button(row, 28, 24)
    up:SetPoint("RIGHT", down, "LEFT", -4, 0)
    arrow(up, true)
    UI.AttachHint(up, "Move earlier", "One place earlier on the bar, or in its subgroup. A subgroup's first button sits on the bar.")
    up:SetScript("OnClick", function()
        moveContentsRow(current(), -1)
    end)
    local items = UI.Button(row, 64, 24)
    items:SetPoint("RIGHT", up, "LEFT", -10, 0)
    items:SetText("Items")
    UI.AttachHint(items, "Items", function()
        local button = current()
        if button and button.manualFlyout then return "Tick this bar's buttons that belong in this subgroup." end
        return "Choose the entries shown in this flyout, and show them as a flyout or a row on the bar."
    end)
    items:SetScript("OnClick", function(self)
        local button = current()
        if not button then return end
        if button.category then ns.OpenItemsMenu(ns.selectedBar, button.category.key, self)
        elseif button.manualFlyout then ns.OpenSubgroupItems(ns.selectedBar, button.manualFlyout, self) end
    end)
    local rename = UI.Button(row, 72, 24)
    rename:SetPoint("RIGHT", items, "LEFT", -6, 0)
    rename:SetText("Rename")
    UI.AttachHint(rename, "Rename", "Give this subgroup a new name.")
    rename:SetScript("OnClick", function()
        local button = current()
        if button and button.manualFlyout then renameSubgroup(ns.selectedBar, button.manualFlyout) end
    end)
    local subgroup = UI.Button(row, 96, 24)
    subgroup:SetPoint("RIGHT", up, "LEFT", -10, 0)
    UI.AttachHint(subgroup, "Subgroup", function()
        local button = current()
        if button and button.siblings then return "Move this button to another subgroup, or give it its own button on the bar." end
        return "Put this button in a subgroup, or start a new one with it."
    end)
    subgroup:SetScript("OnClick", function(self)
        local button = current()
        if button and button.entry then openEntrySubgroups(ns.selectedBar, button.entry, self) end
    end)
    UI.OnRefresh(frame, function()
        local button = current()
        if not button then return end
        local member = button.siblings ~= nil
        glyph:ClearAllPoints()
        glyph:SetPoint("LEFT", UI.CELL_INSET + (member and 20 or 0), 0)
        guide:SetShown(member)
        if button.category then
            local key = button.category.key
            local hidden = 0
            for _ in pairs(selected().excluded[key] or {}) do hidden = hidden + 1 end
            glyph:SetTexture(Look.categoryIcons[key])
            glyph:SetDesaturated(#inBags(key) == 0)
            name:SetText(button.category.label)
            detail:SetText("Category  ·  " .. categorySummary(key) .. (hidden > 0 and ("  ·  " .. hidden .. " hidden") or "")
                .. (ns.ShowsEveryItem(ns.selectedBar, button.key) and "  ·  Row on the bar" or ""))
        elseif button.manualFlyout then
            local first = button.members[1]
            local live = first and ns.CustomEntry(first)
            glyph:SetTexture(live and live.icon or Look.barIcon)
            glyph:SetDesaturated(live == nil)
            name:SetText(selected().manualFlyouts[button.manualFlyout])
            detail:SetText("Subgroup  ·  " .. (#button.members > 0 and plural(#button.members, "button", "buttons") or "Empty")
                .. (ns.ShowsEveryItem(ns.selectedBar, button.key) and "  ·  Row on the bar" or ""))
        else
            local live = ns.CustomEntry(button.entry)
            glyph:SetTexture(live and live.icon or 134400)
            glyph:SetDesaturated(live == nil)
            name:SetText(entryName(button.entry))
            local where = ""
            if member then where = button.position == 1 and "  ·  On the bar" or "  ·  In the flyout" end
            detail:SetText((kindLabels[button.entry.kind] or "Item") .. where)
            subgroup:SetText(member and "Move" or "Subgroup")
        end
        items:SetShown(button.category ~= nil or button.manualFlyout ~= nil)
        rename:SetShown(button.manualFlyout ~= nil)
        subgroup:SetShown(button.entry ~= nil)
        UI.SetEnabled(up, button.position > 1)
        UI.SetEnabled(down, button.position < button.count)
        up.arrow:SetAlpha(button.position > 1 and 1 or 0.3)
        down.arrow:SetAlpha(button.position < button.count and 1 or 0.3)
    end)
    row.remove, row.up, row.down, row.items, row.rename, row.subgroup = remove, up, down, items, rename, subgroup
    ns.buttonRows = ns.buttonRows or {}
    ns.buttonRows[slot] = row
    return row.hcNextY
end

local function buildContents(panel)
    local scroll, setBottom = panel:GetParent(), panel.hcSetBottom
    scroll:HookScript("OnScrollRangeChanged", function(self)
        self:GetScript("OnVerticalScroll")(self)
    end)
    panel.hcSetBottom = function(bottom)
        setBottom(bottom)
        scroll:UpdateScrollChildRect()
    end
    local rows, count = contentsRows()
    UI.OnRefresh(panel, function() rows, count = contentsRows() end)
    local add, layout = flow(panel)
    add(function(frame, y)
        _, y = UI.Text(frame, "Add a bar above to start.", y)
        return y
    end, function() return not hasSelectedBar() end)
    add(function(frame, y)
        local row, startButton
        row, y, startButton = UI.Dropdown(frame, "Start from", "Fill this bar with a ready-made set of categories. Change anything afterwards.", y,
            presetKeys, presetLabels, function() return ns.wizard and ns.wizard.preset or "blank" end, ns.ApplyWizardPreset)
        ns.wizardStartFrom = row
        wizardSparkle(startButton, TAB_CONTENTS, "OnClick")
        return y
    end, wizardActive)
    add(function(frame, y)
        _, y = UI.TextInput(frame, "Bar name", "Shown in settings and in the handle menu.", y,
            function() return selected().label or "" end, function(value)
                local name = value:match("^%s*(.-)%s*$"):sub(1, 24)
                selected().label = name ~= "" and name or nil
                ns.Refresh()
                refreshPage()
            end)
        local heading
        heading, y = UI.Header(frame, "Buttons on this bar", y, Look.barIcon)
        UI.OnRefresh(frame, function()
            heading:SetText(("Buttons on this bar  %d"):format(count):upper())
        end)
        local categories
        categories, y = UI.ActionButton(frame, y, "Choose categories", function(self)
            ns.OpenCategoryMenu(ns.selectedBar, self)
        end, "Tick the categories this bar shows. Each becomes one button, with the rest of its items on a flyout.", "primary")
        ns.categoryPicker = categories
        wizardSparkle(categories, TAB_CONTENTS, "OnClick")
        local subgroup = UI.Button(frame, 160, 26)
        subgroup:SetPoint("LEFT", categories, "RIGHT", 8, 0)
        subgroup:SetText("New subgroup")
        UI.AttachHint(subgroup, "New subgroup", "Group some of this bar's own buttons on one button with a flyout.")
        subgroup:SetScript("OnClick", function() newSubgroup(ns.selectedBar) end)
        UI.OnRefresh(frame, function() UI.SetEnabled(subgroup, freeSubgroup(selected()) ~= nil) end)
        ns.newSubgroupButton = subgroup
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        _, y = UI.Text(frame, "Nothing here yet. Choose categories, or add a button below.", y)
        return y
    end, function() return hasSelectedBar() and count == 0 end)
    for slot = 1, #ns.categories + MAX_ENTRIES + MAX_FLYOUTS do
        local function current() return rows[slot] end
        add(function(frame, y) return buttonRow(frame, y, slot, current) end,
            function() return hasSelectedBar() and current() ~= nil end)
    end
    add(function(frame, y)
        _, y = UI.Header(frame, "Add a button", y, Look.barIcon)
        y = dropZone(frame, y)
        _, y = UI.SearchPicker(frame, "Pick something you own", "Search bag items, mounts, toys and saved transmog outfits.", y, {
            items = ownedChoices, width = 300,
            get = function() return "" end,
            set = function(value)
                local kind, id = value:match("^(%a+):(%d+)$")
                if kind then addSelected(kind, tonumber(id)) end
            end,
        })
        local draft = ""
        local row, box
        row, y, box = UI.TextInput(frame, "Add by ID, link, or name",
            "Paste a link or enter an item, spell, toy, mount or outfit ID with its prefix, such as mount:439.", y,
            function() return draft end, function(value) draft = value end, nil, 220)
        local addButton = UI.Button(row, 60, 24, "primary")
        addButton:SetPoint("RIGHT", -UI.CELL_INSET, 0)
        addButton:SetText("Add")
        box:ClearAllPoints()
        box:SetPoint("RIGHT", addButton, "LEFT", -8, 0)
        local function submit()
            local kind, id, problem = ns.ParseEntry(box:GetText())
            if not kind then return HC.Print(problem or "Barforge couldn't find that. Try an item, spell, toy, mount or outfit ID with its prefix.") end
            if addSelected(kind, id) then
                draft = ""
                box:SetText("")
                refreshPage()
            end
        end
        addButton:SetScript("OnClick", submit)
        box:SetScript("OnEnterPressed", function(self) submit(); self:ClearFocus() end)
        box:SetScript("OnReceiveDrag", function() if acceptCursor() then refreshPage() end end)
        ns.entryInput, ns.entryAdd = box, addButton
        return y
    end, hasSelectedBar)
    forwardWheel(panel, scrollBody)
    return layout()
end

-- ── Edit bar: layout ──────────────────────────────────────────────────────

local function barSetting(key)
    return function() return selected()[key] end, function(value)
        selected()[key] = value
        ns.Refresh()
    end
end

local function buildLayout(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Layout", y, Look.barIcon)
        local get, set = barSetting("size")
        local sizeRow
        sizeRow, y = UI.Slider(frame, "Icon size", "Change this bar's button size.", y, 24, 56, 2, get, set,
            function(value) return value .. " px" end)
        if sizeRow.hcSlider then wizardSparkle(sizeRow.hcSlider, TAB_LAYOUT, "OnMouseDown") end
        local _, spacingSet = barSetting("spacing")
        _, y = UI.Slider(frame, "Button spacing", "Gap between buttons and flyout choices.", y,
            0, ns.maxButtonSpacing, 1, function() return ns.ButtonSpacing(selected()) end, spacingSet,
            function(value) return value .. " px" end)
        get, set = barSetting("direction")
        local _, growButton
        _, y, growButton = UI.Dropdown(frame, "Grow from", "The first icon stays at this end as the bar fills.", y,
            directions, directionLabels, get, set)
        wizardSparkle(growButton, TAB_LAYOUT, "OnClick")
        local _, setStrata = barSetting("strata")
        _, y = UI.Dropdown(frame, "Display level", "Controls whether this bar and its flyouts appear above other UI.", y,
            { "BACKGROUND", "LOW", "MEDIUM", "HIGH" }, { "Background", "Low", "Medium", "High" },
            function() return ns.BarStrata(selected()) end, setStrata)
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Moving the bar", y, Look.barIcon)
        _, y = UI.Check(frame, "Show drag handle", "Show the gold handle for moving the bar without Shift.", y,
            function() return not ns.IsLocked(ns.selectedBar) end, function(value) ns.SetLocked(not value, ns.selectedBar) end)
        local shiftGet, shiftSet = barSetting("shiftDrag")
        _, y = UI.Check(frame, "Shift-drag to move", "Hold Shift and drag any button to move this bar.", y,
            function() return shiftGet() ~= false end, shiftSet)
        local handleGet, handleSet = barSetting("handle")
        _, y = UI.Dropdown(frame, "Handle position", "Where this bar's drag handle sits.", y,
            ns.handlePositions, ns.handlePositionLabels, function() return handleGet() or "START" end, handleSet)
        local clickGet, clickSet = barSetting("handleRightClick")
        _, y = UI.Dropdown(frame, "Handle right-click", "Menu has this bar's options, then the minimap button's menu. Open settings goes straight to this bar.", y,
            { "MENU", "SETTINGS" }, { "Menu", "Open settings" }, function() return clickGet() or "MENU" end, clickSet)
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        _, y = UI.Header(frame, "Position", y, Look.barIcon)
        _, y = UI.Text(frame, "Drag the bar's gold handle on screen, or nudge it here. Shift-click nudges 10 px.", y)
        local where
        where, y = UI.Text(frame, "", y, "text")
        UI.OnRefresh(frame, function()
            local x, yy = ns.BarPosition(ns.selectedBar)
            where:SetText(("Offset from the screen centre: %d, %d"):format(x, yy))
        end)
        local row = UI.Row(frame, y, UI.CELL_H, "Nudge", "Move the bar 1 px, or 10 px with Shift held.")
        local last
        -- The chevron points down; rotate it to face each way.
        for _, step in ipairs({ { "Right", 1, 0, math.pi / 2 }, { "Left", -1, 0, -math.pi / 2 },
            { "Down", 0, -1, 0 }, { "Up", 0, 1, math.pi } }) do
            local button = UI.Button(row, 28, 24)
            if last then button:SetPoint("RIGHT", last, "LEFT", -4, 0)
            else button:SetPoint("RIGHT", -UI.CELL_INSET, 0) end
            local chevron = T.Icon(button:CreateTexture(nil, "OVERLAY"), "Chevron.tga", "text")
            chevron:SetSize(12, 12)
            chevron:SetPoint("CENTER")
            if chevron.SetRotation then chevron:SetRotation(step[4]) end
            button.arrow = chevron
            UI.AttachHint(button, "Nudge " .. step[1]:lower(), "1 px, or 10 px with Shift held.")
            local dx, dy = step[2], step[3]
            button:SetScript("OnClick", function()
                local amount = shiftStep(1, 10)
                ns.NudgeBar(ns.selectedBar, dx * amount, dy * amount)
                refreshPage()
            end)
            last = button
        end
        y = row.hcNextY
        _, y = UI.ActionButton(frame, y, "Reset position", function()
            ns.ResetPosition(ns.selectedBar)
            refreshPage()
        end, "Move this bar back to its starting spot.")
        return y
    end, hasSelectedBar)
    return layout()
end

-- ── Edit bar: buttons ─────────────────────────────────────────────────────

local function outlineChoices()
    local values, labels = ns.HammerCore.Masque.OutlineChoices("Barforge")
    values[1] = "BARFORGE" -- the saved name for Barforge's own edge
    return values, labels
end

local function buildButtons(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Appearance", y, Look.barIcon)
        local outlineGet, outlineSet = barSetting("buttonOutline")
        local _, outlineButton
        _, y, outlineButton = UI.Dropdown(frame, "Button outline",
            "The shape and border of this bar's buttons and flyouts. When Masque is enabled, choose Masque here and pick a skin in /msq.", y,
            function() return (outlineChoices()) end,
            function() return select(2, outlineChoices()) end, outlineGet, outlineSet)
        wizardSparkle(outlineButton, TAB_BUTTONS, "OnClick")
        local missingGet, missingSet = barSetting("hideMissing")
        _, y = UI.Check(frame, "Hide missing items", "Hide custom items this character has none of, and spells or mounts it doesn't know.", y,
            function() return missingGet() ~= false end, missingSet)
        _, y = UI.Header(frame, "Cooldown effects", y)
        local get, set = barSetting("desaturateCooldown")
        _, y = UI.Check(frame, "Grey out on cooldown", "Desaturate buttons during visible cooldowns.", y, get, set)
        local _, swipeSet = barSetting("swipeOpacity")
        _, y = UI.Slider(frame, "Swipe opacity", "How dark the cooldown sweep appears.", y, 0, 100, 5,
            function() return ns.SwipeOpacity(selected()) * 100 end, swipeSet, function(value) return value .. "%" end)
        _, y = UI.Header(frame, "Text", y)
        local countGet, countSet = barSetting("showItemCounts")
        _, y = UI.Check(frame, "Item counts", "Show the number of items available on buttons and flyout choices.", y,
            function() return countGet() ~= false end, countSet)
        local _, sizeSet = barSetting("countTextSize")
        _, y = UI.Slider(frame, "Count text size", "Text size for the item count on buttons and flyout choices.", y,
            8, 24, 1, function() return ns.CountTextSize(selected()) end, sizeSet)
        local cooldownGet, cooldownSet = barSetting("showCooldownNumbers")
        _, y = UI.Check(frame, "Cooldown numbers", "Allow Blizzard cooldown numbers when enabled in the client.", y,
            function() return cooldownGet() ~= false end, cooldownSet)
        _, y = UI.Header(frame, "Mouse behavior", y, Look.barIcon)
        get, set = barSetting("clickLeft")
        _, y = UI.Check(frame, "Use on left-click", "Use this bar's buttons and flyout choices with the left mouse button.", y, get, set)
        get, set = barSetting("clickRight")
        _, y = UI.Check(frame, "Use on right-click", "Use this bar's buttons with the right mouse button. Shift-right-click pins flyouts while this is on.", y, get, set)
        get, set = barSetting("tooltips")
        _, y = UI.Check(frame, "Show item tooltips", "Show Blizzard tooltips on hover, including in Edit Mode.", y, get, set)
        _, y = UI.Header(frame, "Flyouts", y, Look.barIcon)
        local hoverGet, hoverSet = barSetting("hoverFlyouts")
        _, y = UI.Check(frame, "Show choices on hover", "Open the other choices when you hover over a button with a flyout.", y,
            function() return hoverGet() ~= false end, hoverSet)
        local countGet, countSet = barSetting("alternatives")
        _, y = UI.Slider(frame, "Flyout choices", "Maximum alternatives per flyout, or per row on the bar. Long flyouts wrap to fit on screen.", y,
            1, ns.maxFlyoutChoices, 1, function() return ns.FlyoutLimit(countGet()) end, countSet)
        local rowsGet, rowsSet = barSetting("flyoutRows")
        _, y = UI.Slider(frame, "Flyout rows", "Shares a flyout's choices between this many rows, so 10 choices in 2 rows is 5 each. Rows run the way the flyout opens.", y,
            1, ns.maxFlyoutRows, 1, function() return ns.FlyoutRows(rowsGet()) end, rowsSet)
        get, set = barSetting("flyout")
        local _, flyoutButton
        _, y, flyoutButton = UI.Dropdown(frame, "Flyout direction", "Direction for flyouts and rows of choices. Automatic rows follow Grow from. Flyouts can change sides to fit.", y,
            flyouts, flyoutLabels, get, set)
        wizardSparkle(flyoutButton, TAB_BUTTONS, "OnClick")
        return y
    end, hasSelectedBar)
    return layout()
end

-- ── Edit bar: visibility ──────────────────────────────────────────────────

local function buildVisibility(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        local card = UI.Card(frame, y, 74)
        local first = singleLine(UI.FontString(card, "GameFontHighlight"))
        first:SetPoint("TOPLEFT", 14, -12)
        first:SetPoint("RIGHT", -14, 0)
        first:SetTextColor(Look.Unpack("barforge"))
        local second = singleLine(UI.FontString(card, "GameFontHighlightSmall", "text"))
        second:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, -6)
        second:SetPoint("RIGHT", -14, 0)
        local status = singleLine(UI.FontString(card, "GameFontHighlightSmall", "muted"))
        status:SetPoint("TOPLEFT", second, "BOTTOMLEFT", 0, -4)
        status:SetPoint("RIGHT", -14, 0)
        local function updateStatus()
            local bar = ns.frames[ns.selectedBar]
            local visible = bar and bar:IsShown() and (bar.used or 0) > 0
            local label = visible and "Currently visible" or "Currently hidden"
            if status:GetText() ~= label then status:SetText(label) end
        end
        -- Secure visibility drivers can change without refreshing settings.
        card:SetScript("OnUpdate", updateStatus)
        UI.OnRefresh(frame, function()
            local when, extras = ns.VisibilitySummary(selected())
            first:SetText(when)
            second:SetText(extras ~= "" and extras or "Shows in vehicles and pet battles.")
            updateStatus()
        end)
        ns.visibilitySummary = first
        return y - 88
    end, hasSelectedBar)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Visibility & fading", y, Look.barIcon)
        _, y = UI.Dropdown(frame, "Visibility", "Choose when the bar appears. Vehicle and pet battle settings still apply.", y,
            { "ALWAYS", "MOUSEOVER", "RULES", "NEVER" }, { "Always", "Mouseover", "Conditional", "Never" },
            function() return ns.VisibilityMode(selected()) end, function(mode)
                local bar = selected()
                bar.enabled = mode ~= "NEVER"
                if bar.enabled then bar.visibilityMode = mode end
                ns.Refresh()
            end)
        local _, opacitySet = barSetting("opacity")
        _, y = UI.Slider(frame, "Bar opacity", "Opacity of the bar and flyout before fading.", y, 5, 100, 5,
            function() return ns.BarOpacity(selected()) * 100 end, opacitySet, function(value) return value .. "%" end)
        local get, set = barSetting("vehicle")
        _, y = UI.Check(frame, "Hide in vehicles", "Hide this bar when the vehicle action bar is active.", y, get, set)
        if not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
            get, set = barSetting("petBattle")
            _, y = UI.Check(frame, "Hide in pet battles", "Hide this bar while a pet battle is in progress.", y, get, set)
        end
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Conditional visibility", y)
        _, y = UI.Text(frame, "Conditional shows the bar when its rules match. All requires every rule. Any needs just one.", y)
        _, y = UI.Text(frame, "Rules left on Any or Either are ignored.", y)
        local get, set = barSetting("match")
        local _, whenButton
        _, y, whenButton = UI.Dropdown(frame, "Show when",
            "All rules must match, or any one rule can show the bar. Rules set to Any or Either are ignored.", y,
            { "ALL", "ANY" }, { "All rules match", "Any rule matches" }, get, function(value)
                selected().visibilityMode = "RULES"
                set(value)
            end)
        wizardSparkle(whenButton, TAB_VISIBILITY, "OnClick")
        for _, option in ipairs(ns.visibilityOptions) do
            local optionGet, optionSet = barSetting(option.key)
            _, y = UI.Dropdown(frame, option.label, "Choose when this bar is shown. Changing a rule selects Conditional visibility.", y,
                option.values, option.labels, optionGet, function(value)
                    selected().visibilityMode = "RULES"
                    optionSet(value)
                end)
        end
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        frame.hcColumns = 2
        _, y = UI.Header(frame, "Mouseover fading", y)
        local get, set = barSetting("mouseover")
        _, y = UI.Check(frame, "Fade with conditions", "When visibility is Conditional, keep the bar faint until the pointer is over it or its flyout.", y, get, function(value)
            local bar = selected()
            local mode = ns.VisibilityMode(bar)
            if mode ~= "NEVER" then bar.visibilityMode = mode end
            set(value)
        end)
        local _, fadeSet = barSetting("fadeOpacity")
        _, y = UI.Slider(frame, "Faded opacity", "Opacity when faded, capped by Bar opacity.", y, 0, 100, 5,
            function() return math.floor(ns.FadeAlpha(selected()) * 100 + 0.5) end, fadeSet,
            function(value) return value .. "%" end)
        return y
    end, hasSelectedBar)
    return layout()
end

-- As in Salve: the header opens the live preview window.
local PREVIEW_ACTION = {
    text = function() return ns.Preview:IsShown() and "Hide live preview" or "Show live preview" end,
    onClick = function() ns.Preview:Toggle() end,
    hint = "An actual-size preview of the bar you're editing in its own window. It docks to settings, or drag it anywhere.",
}

HC.Settings:NewPage({ name = PAGE_BARS, description = "Each bar's buttons, layout, and visibility.",
    icon = "Interface\\Icons\\INV_Misc_Bag_10", columns = 1, headerAction = PREVIEW_ACTION,
    pinned = { height = PICKER_H, build = buildPicker },
    tabs = {
        { name = TAB_CONTENTS, build = buildContents },
        { name = TAB_LAYOUT, build = buildLayout },
        { name = TAB_BUTTONS, build = buildButtons },
        { name = TAB_VISIBILITY, build = buildVisibility },
    } })

-- ── Categories ────────────────────────────────────────────────────────────

local function buildCategories(panel, y)
    _, y = UI.Text(panel, "Which bars show each category, what its button offers first, and settings only that category has.", y)
    _, y = UI.Header(panel, "Categories", y, "Interface\\Icons\\INV_Misc_Key_03")
    for _, category in ipairs(ns.categories) do y = categoryRow(panel, y, category) end
    return y
end

HC.Settings:NewPage({ name = PAGE_CATEGORIES, description = "Which bars show each category, and its own settings.",
    columns = 1, icon = "Interface\\Icons\\INV_Misc_Key_03", build = buildCategories })

-- The one setting for every bar sits on the standard Visibility page.
HC.spec.visibility = function(panel, y)
    _, y = UI.Header(panel, "Bars", y)
    _, y = UI.Check(panel, "Show Barforge bars", "Hide or show every Barforge bar at once, as /barforge toggle does.", y,
        function() return ns.db.enabled end, function(value) ns.db.enabled = value; ns.Refresh() end)
    _, y = UI.Check(panel, "Move bars while settings is open", "Show every bar with an overlay you can drag, click to edit, or right-click for its menu.", y,
        function() return ns.db.editWithSettings ~= false end, function(value) ns.db.editWithSettings = value; ns.RefreshPreview() end)
    _, y = UI.Check(panel, "Add bar opens the wizard", "Set up each new bar step by step: contents, layout, buttons, then visibility.", y,
        function() return ns.db.addBarWizard ~= false end, function(value) ns.db.addBarWizard = value end)
    _, y = UI.Check(panel, "Sparkle in the wizard", "Make the controls each wizard step wants, and its Next button, glow and sparkle.", y,
        function() return ns.db.wizardSparkle ~= false end, function(value) ns.db.wizardSparkle = value end)
    return y
end

HC.Profiles:NewPage({ extra = function(panel, y)
    _, y = UI.Text(panel, "Profiles save your bars, category assignments, and manual entries.", y, "muted")
    return y
end })
