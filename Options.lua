local _, ns = ...
local HC = ns.HammerCore
local UI, T = HC.UI, HC.Theme
local Look = ns.Look

-- Sundry's settings: a Bars overview, one Edit bar page for whichever bar is
-- picked, and a Categories table. HammerCore adds Visibility, Profiles and
-- the shared reference pages. Every control writes the same saved settings
-- the bars read; protected buttons change after combat via ns.Refresh.

local PAGE_BARS, PAGE_EDIT, PAGE_CATEGORIES = "Bars", "Edit bar", "Categories"
local TAB_CONTENTS, TAB_LAYOUT, TAB_VISIBILITY = "Contents", "Layout", "Visibility"
local ROW_H, MAX_ENTRIES = 56, 12

local directions, directionLabels = { "HORIZONTAL", "VERTICAL" }, { "Horizontal", "Vertical" }
local flyouts, flyoutLabels = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" }, { "Automatic", "Up", "Down", "Left", "Right" }
local choiceValues = { "PRIORITY", "LAST", "SHUFFLE" }
local choiceLabels = { "Default priority", "Remember last used", "Shuffle on use" }
local CHOICE_HINT = "Default priority shows the best choice first. Remember last used keeps whatever you last used from Sundry. Shuffle on use picks a different choice after each use. Buttons change after combat ends."
local kinds = { item = true, spell = true, toy = true }
local kindLabels = { item = "Item", spell = "Spell", toy = "Toy" }

ns.selectedBar = ns.selectedBar or 1

local function selected() return ns.db.bars[ns.selectedBar] end
local function selectedKind() return ns.BarKind(ns.selectedBar) end
local function isCombined() return ns.selectedBar == ns.COMBINED_BAR end
local function isPreset() return selectedKind() ~= "custom" and not isCombined() end
local function isCustom() return selectedKind() == "custom" end

local function refreshPage()
    local settings = HC.Settings
    local page = settings.pages and settings.selected and settings.pages[settings.selected]
    if page and page.hcRefreshAll then page.hcRefreshAll() end
    if settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

function ns.SelectBar(index)
    ns.selectedBar = index
    if not ns.db.locked then
        ns.placing = index
        for _, frame in pairs(ns.frames) do ns.PaintGrip(frame.grip) end
    end
end

-- Opens the editor on one bar. The on-screen handles call this on click.
function ns.OpenBar(index, tab)
    ns.SelectBar(index)
    return HC.Settings:Show(PAGE_EDIT, tab)
end

local MOVE_ACTION = {
    text = function() return ns.db.locked and "Move bars" or "Lock bars" end,
    onClick = function()
        ns.SetLocked(not ns.db.locked)
        refreshPage()
    end,
    hint = "Show a handle above every bar. Drag a handle to move its bar, or click it to edit that bar.",
}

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

local function kindTag(kind, enabled)
    local name = enabled == false and "off" or kind
    return Look.Hex(name) .. Look.kinds[kind].label:upper() .. "|r"
end

local function shiftStep(small, big)
    return (IsShiftKeyDown and IsShiftKeyDown()) and big or small
end

-- ── Entries ───────────────────────────────────────────────────────────────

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

-- Accepts item:123, spell:123, toy:123, a pasted link, a bare item ID, or
-- the name of a known spell or an item the client has seen.
function ns.ParseEntry(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    local kind, id = text:match("|H(%a+):(%d+)")
    if not kind then kind, id = text:lower():match("^(%a+):(%d+)$") end
    if not kind and text:match("^%d+$") then kind, id = "item", text end
    id = tonumber(id)
    if kind then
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
    for _, entry in ipairs(bar.entries) do
        if entry.kind == kind and entry.id == id then
            HC.Print("That entry is already on this bar.")
            return false
        end
    end
    if #bar.entries >= MAX_ENTRIES then
        HC.Print("This custom bar is full.")
        return false
    end
    bar.entries[#bar.entries + 1] = { kind = kind, id = id }
    bar.enabled = true
    ns.Refresh()
    return true
end

local function cursorEntry()
    if not GetCursorInfo then return end
    local kind, id, _, spellID = GetCursorInfo()
    if kind == "spell" then id = spellID end
    if kinds[kind] and validId(id) then return normalise(kind, id) end
end

local function acceptCursor()
    local kind, id = cursorEntry()
    if not kind then return false end
    if ns.AddEntry(ns.selectedBar, kind, id) and ClearCursor then ClearCursor() end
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
    local bar = ns.db.bars[index]
    if ns.IsBarSuppressed(index) and bar.enabled then return "Hidden while Combined Bar is on." end
    if ns.BarKind(index) == "custom" then
        if #bar.entries == 0 then return "Empty. Edit it to add items, spells, or toys." end
        return plural(#bar.entries, "entry", "entries") .. " of " .. MAX_ENTRIES
    end
    local names, showing = {}, 0
    for _, category in ipairs(ns.BarCategories(index)) do
        names[#names + 1] = category.label
        if #inBags(category.key) > 0 then showing = showing + 1 end
    end
    if #names == 0 then return "No categories selected." end
    local text = table.concat(names, ", ")
    if not bar.enabled then return text end
    if showing == 0 then return text .. " · nothing in your bags yet" end
    return text .. " · " .. plural(showing, "button", "buttons") .. " now"
end

local function categorySummary(key)
    local list = inBags(key)
    if #list == 0 then return "None in your bags right now" end
    return "Showing " .. entryName(list[1]) .. " · " .. plural(#list, "choice", "choices")
end

-- ── Category rows ─────────────────────────────────────────────────────────

local function barChoices()
    local values, labels = { 0 }, { "Off" }
    for _, i in ipairs(ns.presetBars) do
        values[#values + 1] = i
        labels[#labels + 1] = ns.BarLabel(i) .. (ns.db.bars[i].enabled and "" or " (off)")
    end
    return values, labels
end

local function routeCategory(key, index)
    ns.db.routes[key] = index
    -- Moving a category onto a bar that is off turns that bar on.
    if index > 0 then ns.db.bars[index].enabled = true end
    ns.Refresh()
end

local function setChoice(key, value)
    if value ~= ns.db.primaryModes[key] then ns.db.primaryHistory[key] = nil end
    ns.db.primaryModes[key] = value
    ns.Refresh()
end

-- Icon, name and what is showing, then First choice and Bar selects.
local function categoryRow(frame, y, category, searchable)
    local key = category.key
    local row = plumb(UI.Row(frame, y, ROW_H), frame)
    if searchable then
        row.hcHintTitle = category.label
        UI.RegisterRow(frame, row, category.label)
    end
    local glyph = icon(row, 30)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    glyph:SetTexture(Look.categoryIcons[key])
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 10, 0)
    name:SetText(category.label)
    local detail = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    detail:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 10, 1)
    local width = row.hcWidth
    local barX = width - UI.CELL_INSET - 150
    local choiceX = barX - 12 - 170
    detail:SetPoint("RIGHT", row, "LEFT", choiceX - 10, 0)
    UI.CompactSelect(row, "First choice", CHOICE_HINT, choiceX, -6, 170, choiceValues, choiceLabels,
        function() return ns.db.primaryModes[key] or "PRIORITY" end,
        function(value) setChoice(key, value) end)
    UI.CompactSelect(row, searchable and "Bar" or "Move to",
        "Pick the bar this category fills, or turn it off. A bar that is off turns on.", barX, -6, 150,
        barChoices, function() return select(2, barChoices()) end,
        function() return ns.db.routes[key] end,
        function(value) routeCategory(key, value) end)
    if not searchable then
        ns.editCategoryRows = ns.editCategoryRows or {}
        ns.editCategoryRows[key] = row
    end
    UI.OnRefresh(frame, function()
        local off = (ns.db.routes[key] or 0) == 0
        glyph:SetDesaturated(off)
        T.Text(name, off and "muted" or "text")
        detail:SetText(off and "Off" or categorySummary(key))
    end)
    return row.hcNextY
end

-- ── Bars overview ─────────────────────────────────────────────────────────

local function barRow(frame, y, index)
    local row = plumb(UI.Row(frame, y, ROW_H), frame)
    row.hcHintTitle = ns.barNames[index]
    UI.RegisterRow(frame, row, ns.barNames[index])
    local tag = row:CreateTexture(nil, "ARTWORK")
    tag:SetPoint("TOPLEFT")
    tag:SetPoint("BOTTOMLEFT")
    tag:SetWidth(3)
    local glyph = icon(row, 32)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, 0)
    local kind = singleLine(UI.FontString(row, "GameFontHighlightSmall"))
    kind:SetPoint("LEFT", name, "RIGHT", 10, 0)
    local summary = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    summary:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 12, 1)

    local place = UI.Button(row, 70, 24)
    place:SetPoint("RIGHT", -UI.CELL_INSET, 0)
    place:SetText("Place")
    UI.AttachHint(place, "Place", "Show the handles and highlight this bar. Drag its handle to move it.")
    place:SetScript("OnClick", function()
        ns.PlaceBar(index)
        ns.SelectBar(index)
        refreshPage()
    end)
    local edit = UI.Button(row, 70, 24, "primary")
    edit:SetPoint("RIGHT", place, "LEFT", -8, 0)
    edit:SetText("Edit")
    UI.AttachHint(edit, "Edit", "Change this bar's contents, layout, and when it shows.")
    edit:SetScript("OnClick", function() ns.OpenBar(index) end)
    local switch = UI.Switch(row)
    switch:SetSize(110, 28)
    switch:SetPoint("RIGHT", edit, "LEFT", -10, 0)
    UI.AttachHint(switch, "On or off", "Turn this bar on or off. A bar shows once it has something to use.")
    switch:SetScript("OnClick", function()
        local bar = ns.db.bars[index]
        bar.enabled = not bar.enabled
        ns.Refresh()
        refreshPage()
    end)
    summary:SetPoint("RIGHT", switch, "LEFT", -10, 0)
    row.edit, row.place, row.switch = edit, place, switch

    UI.OnRefresh(frame, function()
        local bar, barKind = ns.db.bars[index], ns.BarKind(index)
        tag:SetColorTexture(Look.Unpack(bar.enabled and barKind or "off"))
        glyph:SetTexture(Look.BarIcon(index))
        glyph:SetDesaturated(not bar.enabled)
        name:SetText(ns.BarLabel(index))
        T.Text(name, bar.enabled and "text" or "muted")
        kind:SetText(kindTag(barKind, bar.enabled))
        summary:SetText(ns.BarSummary(index))
        switch:SetChecked(bar.enabled)
        switch.Text:SetText(bar.enabled and "On" or "Off")
        UI.SetEnabled(place, not ns.IsBarSuppressed(index))
    end)
    ns.barRows = ns.barRows or {}
    ns.barRows[index] = row
    return row.hcNextY
end

local function customCount()
    local used = 0
    for _, i in ipairs(ns.customBars) do
        if ns.CustomInUse(i) then used = used + 1 end
    end
    return used
end

local function newCustomBar()
    local index = ns.NewCustomBar()
    if not index then return HC.Print("All four custom bars are in use. Delete one to make room.") end
    ns.OpenBar(index, TAB_CONTENTS)
end

local function buildBars(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        local new = UI.Button(frame, 170, 26, "primary")
        new:SetPoint("TOPLEFT", UI.PAD, y - 6)
        new:SetText("New custom bar")
        UI.AttachHint(new, "New custom bar", "Make a bar for the items, spells, and toys you choose.")
        new:SetScript("OnClick", newCustomBar)
        UI.RegisterRow(frame, new, "New custom bar")
        local move = UI.Button(frame, 170, 26)
        move:SetPoint("LEFT", new, "RIGHT", 10, 0)
        UI.AttachHint(move, "Move bars", MOVE_ACTION.hint)
        move:SetScript("OnClick", MOVE_ACTION.onClick)
        UI.RegisterRow(frame, move, "Move bars")
        UI.OnRefresh(frame, function()
            move:SetText(MOVE_ACTION.text())
            UI.SetEnabled(new, customCount() < #ns.customBars)
        end)
        frame.newButton, frame.moveButton = new, move
        ns.barsActions = frame
        y = y - 44
        _, y = UI.Text(frame, "Preset bars fill themselves from your bags. Custom bars hold what you put on them.", y)
        _, y = UI.Text(frame, "Turn a bar on, then Edit it to change its contents, layout, and when it shows.", y)
        return y
    end)
    add(function(frame, y)
        _, y = UI.Header(frame, "One bar", y, Look.BarIcon(ns.COMBINED_BAR))
        _, y = UI.Text(frame, "Turn on Combined Bar to show one bar in place of your separate bars.", y)
        y = barRow(frame, y, ns.COMBINED_BAR)
        _, y = UI.Header(frame, "Starter bars", y, Look.barIcons[1])
        for _, i in ipairs(ns.starterBars) do y = barRow(frame, y, i) end
        _, y = UI.Header(frame, "More presets", y, Look.barIcons[6])
        for _, i in ipairs(ns.moreBars) do y = barRow(frame, y, i) end
        _, y = UI.Header(frame, "Custom bars", y, Look.customIcon)
        return y
    end)
    for _, i in ipairs(ns.customBars) do
        local index = i
        add(function(frame, y) return barRow(frame, y, index) end, function() return ns.CustomInUse(index) end)
    end
    add(function(frame, y)
        local text
        text, y = UI.Text(frame, "", y)
        UI.OnRefresh(frame, function()
            local used = customCount()
            local free = #ns.customBars - used
            if used == 0 then text:SetText("No custom bars yet. Choose New custom bar to make one.")
            elseif free == 0 then text:SetText("All four custom bars are in use.")
            else text:SetText(plural(free, "custom bar", "custom bars") .. " left to make.") end
        end)
        _, y = UI.ActionButton(frame, y, "Reset all positions", function()
            HC.Dialog:Confirm({ title = "Reset all positions", text = "Move every Sundry bar back to its starting spot?",
                accept = "Reset", onAccept = function() ns.ResetPosition() end })
        end, "Move every bar back to its starting spot.", "danger")
        return y
    end)
    return layout()
end

-- ── Edit bar: picker ──────────────────────────────────────────────────────

local function pickerChoices()
    local values, labels = {}, {}
    for _, i in ipairs(ns.barOrder) do
        if ns.BarKind(i) ~= "custom" or ns.CustomInUse(i) or i == ns.selectedBar then
            values[#values + 1] = i
            labels[#labels + 1] = ns.BarLabel(i) .. (ns.db.bars[i].enabled and "" or " (off)")
        end
    end
    return values, labels
end

local PICKER_H = 76

local function buildPicker(frame)
    local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    card:SetPoint("TOPLEFT", UI.PAD, -4)
    card:SetSize(UI.CONTENT_WIDTH, PICKER_H - 10)
    T.Surface(card, "raised", "edge")
    plumb(card, frame)
    local tag = card:CreateTexture(nil, "ARTWORK")
    tag:SetPoint("TOPLEFT", 1, -1)
    tag:SetPoint("BOTTOMLEFT", 1, 1)
    tag:SetWidth(4)
    local glyph = icon(card, 40)
    glyph:SetPoint("LEFT", 16, 0)
    local name = singleLine(T.Font(UI.FontString(card, "GameFontHighlightLarge"), 16))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, -1)
    local note = singleLine(UI.FontString(card, "GameFontHighlightSmall", "muted"))
    note:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 12, 1)

    local switch = UI.Switch(card)
    switch:SetSize(110, 28)
    switch:SetPoint("RIGHT", -4, -6)
    UI.AttachHint(switch, "On or off", "Turn this bar on or off. A bar shows once it has something to use.")
    switch:SetScript("OnClick", function()
        selected().enabled = not selected().enabled
        ns.Refresh()
        refreshPage()
    end)
    local pickX = UI.CONTENT_WIDTH - 110 - 8 - 200
    local pick = UI.CompactSelect(card, "Editing", "Pick the bar to edit. You can also click a bar's handle on screen.",
        pickX, -8, 200, pickerChoices, function() return select(2, pickerChoices()) end,
        function() return ns.selectedBar end, function(value) ns.SelectBar(value) end)
    note:SetPoint("RIGHT", card, "LEFT", pickX - 12, 0)
    name:SetPoint("RIGHT", card, "LEFT", pickX - 12, 0)
    card.pick, card.switch = pick, switch
    ns.editPicker = card

    UI.OnRefresh(card, function()
        local bar, kind = selected(), selectedKind()
        tag:SetColorTexture(Look.Unpack(bar.enabled and kind or "off"))
        glyph:SetTexture(Look.BarIcon(ns.selectedBar))
        glyph:SetDesaturated(not bar.enabled)
        name:SetText(ns.BarLabel(ns.selectedBar))
        note:SetText(kindTag(kind, bar.enabled) .. "  " .. Look.kinds[kind].note)
        switch:SetChecked(bar.enabled)
        switch.Text:SetText(bar.enabled and "On" or "Off")
    end)
end

-- ── Edit bar: contents ────────────────────────────────────────────────────

local function addCategoryChoices()
    local values, labels = { "" }, { "Choose a category" }
    for _, category in ipairs(ns.categories) do
        local route = ns.db.routes[category.key] or 0
        if route ~= ns.selectedBar then
            values[#values + 1] = category.key
            labels[#labels + 1] = category.label .. (route == 0 and " (off)" or (" (on " .. ns.BarLabel(route) .. ")"))
        end
    end
    return values, labels
end

local function dropZone(frame, y)
    local zone = CreateFrame("Button", nil, frame, "BackdropTemplate")
    zone:SetPoint("TOPLEFT", UI.PAD, y - 4)
    zone:SetSize(UI.CONTENT_WIDTH, 58)
    T.Surface(zone, "field", "edge")
    zone:SetBackdropBorderColor(Look.Unpack("handleEdge"))
    local glyph = icon(zone, 30)
    glyph:SetPoint("LEFT", 14, 0)
    glyph:SetTexture(Look.customIcon)
    local title = singleLine(UI.FontString(zone, "GameFontHighlight"))
    title:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, 0)
    title:SetText("Drop an item, spell, or toy here")
    title:SetTextColor(Look.Unpack("sundry"))
    local hint = singleLine(UI.FontString(zone, "GameFontHighlightSmall", "muted"))
    hint:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 12, 1)
    hint:SetText("Drag from your bags, spellbook, or Toy Box, or pick from the list below.")
    zone:SetScript("OnReceiveDrag", function()
        if acceptCursor() then refreshPage() end
    end)
    zone:SetScript("OnClick", function()
        if acceptCursor() then refreshPage() end
    end)
    zone:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(Look.Unpack(cursorEntry() and "sundryHover" or "sundry"))
    end)
    zone:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(Look.Unpack("handleEdge")) end)
    UI.RegisterRow(frame, zone, "Drop an item, spell, or toy")
    ns.dropZone = zone
    return y - 72
end

local function entryRow(frame, y, slot)
    local row = plumb(UI.Row(frame, y, 44), frame)
    local glyph = icon(row, 28)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("LEFT", glyph, "RIGHT", 10, 0)
    local kind = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    kind:SetPoint("LEFT", name, "RIGHT", 10, 0)
    local function entries() return selected().entries end
    local function move(offset)
        local list, target = entries(), slot + offset
        if not (list[slot] and list[target]) then return end
        list[slot], list[target] = list[target], list[slot]
        ns.Refresh()
        refreshPage()
    end
    local remove = UI.Button(row, 74, 24, "danger")
    remove:SetPoint("RIGHT", -UI.CELL_INSET, 0)
    remove:SetText("Remove")
    remove:SetScript("OnClick", function()
        if not entries()[slot] then return end
        table.remove(entries(), slot)
        ns.Refresh()
        refreshPage()
    end)
    local down = UI.Button(row, 56, 24)
    down:SetPoint("RIGHT", remove, "LEFT", -8, 0)
    down:SetText("Later")
    UI.AttachHint(down, "Later", "Move this button one place later on the bar.")
    down:SetScript("OnClick", function() move(1) end)
    local up = UI.Button(row, 56, 24)
    up:SetPoint("RIGHT", down, "LEFT", -6, 0)
    up:SetText("Earlier")
    UI.AttachHint(up, "Earlier", "Move this button one place earlier on the bar.")
    up:SetScript("OnClick", function() move(-1) end)
    name:SetPoint("RIGHT", up, "LEFT", -80, 0)
    UI.OnRefresh(frame, function()
        local entry = entries()[slot]
        if not entry then return end
        local live = ns.CustomEntry(entry)
        glyph:SetTexture(live and live.icon or 134400)
        glyph:SetDesaturated(live == nil)
        name:SetText(entryName(entry))
        kind:SetText(kindLabels[entry.kind] or "Item")
        UI.SetEnabled(up, slot > 1)
        UI.SetEnabled(down, slot < #entries())
    end)
    row.remove, row.up, row.down = remove, up, down
    ns.entryRows = ns.entryRows or {}
    ns.entryRows[slot] = row
    return row.hcNextY
end

local function buildContents(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        _, y = UI.Header(frame, "Included categories", y, Look.BarIcon(ns.COMBINED_BAR))
        for _, category in ipairs(ns.categories) do
            local key = category.key
            _, y = UI.Check(frame, "Include " .. category.label:lower(),
                "Give this category a button on Combined Bar when it has something to use.", y,
                function() return ns.BarHasCategory(ns.COMBINED_BAR, key) end,
                function(value)
                    ns.db.bars[ns.COMBINED_BAR].categories[key] = value
                    ns.Refresh()
                end)
        end
        return y
    end, isCombined)
    add(function(frame, y)
        _, y = UI.Text(frame, "Each category gets one button. Right-click a button with a + for the other choices.", y)
        _, y = UI.Header(frame, "Categories on this bar", y, Look.categoryIcons.potions)
        return y
    end, isPreset)
    add(function(frame, y)
        _, y = UI.Text(frame, "No categories use this bar yet. Add one below.", y)
        return y
    end, function() return isPreset() and #ns.BarCategories(ns.selectedBar) == 0 end)
    for _, category in ipairs(ns.categories) do
        local key = category.key
        add(function(frame, y) return categoryRow(frame, y, category, false) end,
            function() return isPreset() and ns.db.routes[key] == ns.selectedBar end)
    end
    add(function(frame, y)
        y = y - 6
        _, y = UI.Dropdown(frame, "Add a category", "Move another category onto this bar. It leaves the bar it was on.", y,
            addCategoryChoices, function() return select(2, addCategoryChoices()) end,
            function() return "" end,
            function(value)
                if value ~= "" then routeCategory(value, ns.selectedBar) end
            end, nil, nil, 260)
        _, y = UI.PageLink(frame, y, "See every category", PAGE_CATEGORIES)
        return y
    end, isPreset)

    add(function(frame, y)
        _, y = UI.Text(frame, "Holds up to " .. MAX_ENTRIES .. " items, spells, or toys, one button each, in the order below.", y)
        _, y = UI.TextInput(frame, "Bar name", "The name on the bar's handle and in these settings.", y,
            function() return selected().label or "" end, function(value)
                local name = value:match("^%s*(.-)%s*$"):sub(1, 24)
                selected().label = name ~= "" and name or nil
                ns.Refresh()
                refreshPage()
            end)
        _, y = UI.Header(frame, "Add to this bar", y, Look.customIcon)
        y = dropZone(frame, y)
        _, y = UI.SearchPicker(frame, "Pick something you own", "Bag items, favourite mounts, and favourite toys Sundry can see.", y, {
            items = ownedChoices, width = 300,
            get = function() return "" end,
            set = function(value)
                local kind, id = value:match("^(%a+):(%d+)$")
                if kind then ns.AddEntry(ns.selectedBar, kind, tonumber(id)) end
            end,
        })
        local draft = ""
        local row, box
        row, y, box = UI.TextInput(frame, "Add by ID, link, or name",
            "Type item:123, spell:123, or toy:123, paste a link, or type a spell or item name. Press Enter or Add.", y,
            function() return draft end, function(value) draft = value end, nil, 220)
        local addButton = UI.Button(row, 60, 24, "primary")
        addButton:SetPoint("RIGHT", -UI.CELL_INSET, 0)
        addButton:SetText("Add")
        box:ClearAllPoints()
        box:SetPoint("RIGHT", addButton, "LEFT", -8, 0)
        local function submit()
            local kind, id = ns.ParseEntry(box:GetText())
            if not kind then return HC.Print("Sundry couldn't find that. Try item:123, spell:123, or toy:123.") end
            if ns.AddEntry(ns.selectedBar, kind, id) then
                draft = ""
                box:SetText("")
                refreshPage()
            end
        end
        addButton:SetScript("OnClick", submit)
        box:SetScript("OnEnterPressed", function(self) submit(); self:ClearFocus() end)
        box:SetScript("OnReceiveDrag", function() if acceptCursor() then refreshPage() end end)
        ns.entryInput, ns.entryAdd = box, addButton
        local heading
        heading, y = UI.Header(frame, "On this bar", y, Look.customIcon)
        UI.OnRefresh(frame, function()
            heading:SetText(("On this bar  %d / %d"):format(#selected().entries, MAX_ENTRIES):upper())
        end)
        return y
    end, isCustom)
    add(function(frame, y)
        _, y = UI.Text(frame, "Nothing here yet. Drop something above to make the first button.", y)
        return y
    end, function() return isCustom() and #selected().entries == 0 end)
    for slot = 1, MAX_ENTRIES do
        add(function(frame, y) return entryRow(frame, y, slot) end,
            function() return isCustom() and selected().entries[slot] ~= nil end)
    end
    add(function(frame, y)
        _, y = UI.ActionButton(frame, y, "Delete this bar", function()
            local index = ns.selectedBar
            HC.Dialog:Confirm({ title = "Delete " .. ns.BarLabel(index), text = "Remove this custom bar and everything on it?",
                accept = "Delete", onAccept = function()
                    ns.DeleteCustomBar(index)
                    ns.SelectBar(1)
                    refreshPage()
                end })
        end, "Clear this custom bar's entries, name, layout, and visibility.", "danger")
        return y
    end, isCustom)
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
        _, y = UI.Header(frame, "Buttons", y, Look.barIcons[10])
        local get, set = barSetting("direction")
        _, y = UI.Dropdown(frame, "Direction", "Which way the bar grows from its handle.", y, directions, directionLabels, get, set)
        get, set = barSetting("size")
        _, y = UI.Slider(frame, "Icon size", "Change this bar's button size.", y, 24, 56, 2, get, set,
            function(value) return value .. " px" end)
        return y
    end)
    add(function(frame, y)
        local get, set = barSetting("flyout")
        _, y = UI.Dropdown(frame, "Flyout direction", "Where right-click choices open. Automatic picks the side with more room.", y,
            flyouts, flyoutLabels, get, set)
        return y
    end, function() return not isCustom() end)
    add(function(frame, y)
        _, y = UI.Header(frame, "Position", y, Look.barIcons[3])
        _, y = UI.Text(frame, "Drag the bar's handle on screen, or nudge it here. Shift-click nudges 10 px.", y)
        local where
        where, y = UI.Text(frame, "", y, "text")
        UI.OnRefresh(frame, function()
            local x, yy = ns.BarPosition(ns.selectedBar)
            where:SetText(("Offset from the screen centre: %d, %d"):format(x, yy))
        end)
        local row = UI.Row(frame, y, UI.CELL_H, "Nudge", "Move the bar 1 px, or 10 px with Shift held.")
        local last
        for _, step in ipairs({ { "Right", 1, 0 }, { "Left", -1, 0 }, { "Down", 0, -1 }, { "Up", 0, 1 } }) do
            local button = UI.Button(row, 56, 24)
            if last then button:SetPoint("RIGHT", last, "LEFT", -6, 0)
            else button:SetPoint("RIGHT", -UI.CELL_INSET, 0) end
            button:SetText(step[1])
            local dx, dy = step[2], step[3]
            button:SetScript("OnClick", function()
                local amount = shiftStep(1, 10)
                ns.NudgeBar(ns.selectedBar, dx * amount, dy * amount)
                refreshPage()
            end)
            last = button
        end
        y = row.hcNextY
        local place
        place, y = UI.ActionButton(frame, y, "Move on screen", function()
            ns.PlaceBar(ns.selectedBar)
            refreshPage()
        end, "Show the handles and highlight this bar. Drag its handle, then choose Lock bars.", "primary")
        UI.OnRefresh(frame, function() UI.SetEnabled(place, not ns.IsBarSuppressed(ns.selectedBar)) end)
        local reset = UI.Button(frame, 160, 26)
        reset:SetPoint("LEFT", place, "RIGHT", 10, 0)
        reset:SetText("Reset position")
        UI.AttachHint(reset, "Reset position", "Move this bar back to its starting spot.")
        reset:SetScript("OnClick", function()
            ns.ResetPosition(ns.selectedBar)
            refreshPage()
        end)
        UI.RegisterRow(frame, reset, "Reset position")
        return y
    end)
    return layout()
end

-- ── Edit bar: visibility ──────────────────────────────────────────────────

local function liveState()
    local bar = selected()
    if not ns.db.enabled then return "All Sundry bars are hidden. Turn them back on under Visibility." end
    if not bar.enabled then return "This bar is off." end
    if ns.IsBarSuppressed(ns.selectedBar) then return "Hidden while Combined Bar is on." end
    if not SecureCmdOptionParse then return nil end
    local result = SecureCmdOptionParse(ns.VisibilityDriver(bar))
    return result == "hide" and "Right now: hidden by these rules." or "Right now: these rules let it show."
end

local function buildVisibility(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        local card = UI.Card(frame, y, 74)
        local first = singleLine(UI.FontString(card, "GameFontHighlight"))
        first:SetPoint("TOPLEFT", 14, -12)
        first:SetPoint("RIGHT", -14, 0)
        first:SetTextColor(Look.Unpack("sundry"))
        local second = singleLine(UI.FontString(card, "GameFontHighlightSmall", "text"))
        second:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, -6)
        second:SetPoint("RIGHT", -14, 0)
        local third = singleLine(UI.FontString(card, "GameFontHighlightSmall", "muted"))
        third:SetPoint("TOPLEFT", second, "BOTTOMLEFT", 0, -4)
        third:SetPoint("RIGHT", -14, 0)
        UI.OnRefresh(frame, function()
            local when, extras = ns.VisibilitySummary(selected())
            first:SetText(when)
            second:SetText(extras ~= "" and extras or "Shows in vehicles and pet battles.")
            third:SetText(liveState() or "")
        end)
        ns.visibilitySummary = first
        return y - 88
    end)
    add(function(frame, y)
        _, y = UI.Header(frame, "Rules", y, "Interface\\Icons\\Ability_EyeOfTheOwl")
        local get, set = barSetting("match")
        _, y = UI.Dropdown(frame, "Show when",
            "All: every rule you set must match. Any: one matching rule is enough. Rules on Any time, Any target, Any group, or Either are ignored.", y,
            { "ALL", "ANY" }, { "All rules match", "Any rule matches" }, get, set)
        for _, option in ipairs(ns.visibilityOptions) do
            get, set = barSetting(option.key)
            _, y = UI.Dropdown(frame, option.label, "Choose when this bar is shown.", y, option.values, option.labels, get, set)
        end
        return y
    end)
    add(function(frame, y)
        _, y = UI.Header(frame, "Always", y, "Interface\\Icons\\Spell_Holy_MagicalSentry")
        local get, set = barSetting("vehicle")
        _, y = UI.Check(frame, "Hide in vehicles", "Hide this bar when the vehicle action bar is active.", y, get, set)
        if not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE then
            get, set = barSetting("petBattle")
            _, y = UI.Check(frame, "Hide in pet battles", "Hide this bar while a pet battle is in progress.", y, get, set)
        end
        get, set = barSetting("mouseover")
        _, y = UI.Check(frame, "Fade until mouseover", "Keep this bar faint until the pointer is over the bar or its flyout.", y, get, set)
        _, y = UI.SettingLink(frame, y, "Hide every bar at once", "Visibility", "Show bars")
        return y
    end)
    return layout()
end

HC.Settings:NewPage({ name = PAGE_BARS, description = "Turn bars on, make your own, and pick one to edit.",
    icon = "Interface\\Icons\\INV_Misc_Bag_10", columns = 1, build = buildBars })

HC.Settings:NewPage({ name = PAGE_EDIT, description = "Contents, layout, and visibility for one bar.",
    icon = "Interface\\Icons\\INV_Misc_Gear_01", columns = 1, headerAction = MOVE_ACTION,
    pinned = { height = PICKER_H, build = buildPicker },
    tabs = {
        { name = TAB_CONTENTS, build = buildContents },
        { name = TAB_LAYOUT, build = buildLayout },
        { name = TAB_VISIBILITY, build = buildVisibility },
    } })

-- ── Categories ────────────────────────────────────────────────────────────

local function buildCategories(panel, y)
    _, y = UI.Text(panel, "Every category, the bar it fills, and what its button shows first.", y)
    _, y = UI.Text(panel, "Default priority: the best choice. Remember last used: what you used last. Shuffle on use: a new pick each time.", y)
    _, y = UI.Text(panel, "Buttons used in combat change once combat ends.", y)
    _, y = UI.Header(panel, "Categories", y, "Interface\\Icons\\INV_Misc_Key_03")
    for _, category in ipairs(ns.categories) do y = categoryRow(panel, y, category, true) end
    return y
end

HC.Settings:NewPage({ name = PAGE_CATEGORIES, description = "Choose where each category goes and what it shows first.",
    columns = 1, icon = "Interface\\Icons\\INV_Misc_Key_03", build = buildCategories })

HC.spec.visibility = function(panel, y)
    _, y = UI.Header(panel, "All bars", y)
    _, y = UI.Check(panel, "Show bars", "Show or hide every Sundry bar.", y,
        function() return ns.db.enabled end, function(value) ns.db.enabled = value; ns.Refresh() end)
    _, y = UI.Check(panel, "Show drag handles", "Unlock bars and drag each named handle to a spot on your screen. Click a handle to edit its bar.", y,
        function() return not ns.db.locked end, function(value) ns.SetLocked(not value) end)
    _, y = UI.Check(panel, "Show item tooltips", "Show Blizzard tooltips when you hover over a bar button.", y,
        function() return ns.db.tooltips end, function(value) ns.db.tooltips = value end)
    _, y = UI.Check(panel, "Show choices on hover", "Open a category's other choices when you hover its button, as Buffsmith does. Right-click still keeps them open.", y,
        function() return ns.db.hoverFlyouts ~= false end, function(value) ns.db.hoverFlyouts = value; ns.Refresh() end)
    _, y = UI.Slider(panel, "Flyout choices", "How many alternatives to show when you right-click a category.", y, 1, 8, 1,
        function() return ns.db.alternatives end, function(value) ns.db.alternatives = value; ns.Refresh() end)
    return y
end

HC.Profiles:NewPage({ extra = function(panel, y)
    _, y = UI.Text(panel, "Profiles save bar positions, visibility, categories, and custom entries.", y, "muted")
    return y
end })
