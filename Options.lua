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
local TAB_ASSIGNMENTS, TAB_ITEMS = "Assignments", "Items"
local ROW_H, MAX_ENTRIES = 56, 12

local directions = { "RIGHT", "LEFT", "DOWN", "UP" }
local directionLabels = { "Left (grow right)", "Right (grow left)", "Top (grow down)", "Bottom (grow up)" }
local flyouts, flyoutLabels = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" }, { "Automatic", "Up", "Down", "Left", "Right" }
local choiceValues = { "PRIORITY", "LAST", "SHUFFLE" }
local choiceLabels = { "Highest priority", "Last used", "Shuffle after use" }
local CHOICE_HINT = "Choose what the category button offers first. Buttons used in combat update after combat ends."
local kinds = { item = true, spell = true, toy = true }
local kindLabels = { item = "Item", spell = "Spell", toy = "Toy" }

ns.selectedBar = ns.selectedBar or 1

local function selected() return ns.db.bars[ns.selectedBar] end
local function hasSelectedBar() return selected().created end

local function refreshPage()
    local settings = HC.Settings
    local page = settings.pages and settings.selected and settings.pages[settings.selected]
    if page and page.hcRefreshAll then page.hcRefreshAll() end
    if settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

function ns.SelectBar(index)
    if not index or not ns.db.bars[index].created then
        for i, bar in ipairs(ns.db.bars) do
            if bar.created then index = i; break end
        end
    end
    ns.selectedBar = index or 1
end

-- Opens the editor on one bar. The on-screen handles call this on click.
function ns.OpenBar(index, tab)
    ns.SelectBar(index)
    return HC.Settings:Show(PAGE_EDIT, tab)
end

local MOVE_ACTION = {
    text = function() return ns.db.showHandles and "Hide handles" or "Show handles" end,
    onClick = function()
        ns.db.showHandles = not ns.db.showHandles
        ns.Refresh()
        refreshPage()
    end,
    hint = "Show a gold handle above every bar. Right-click a handle for bar options.",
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
    if not bar.created then return false end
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
    local names = {}
    for _, category in ipairs(ns.BarCategories(index)) do names[#names + 1] = category.label end
    local entries = #ns.db.bars[index].entries
    if entries > 0 then names[#names + 1] = plural(entries, "manual entry", "manual entries") end
    return #names > 0 and table.concat(names, ", ") or "Empty"
end

local function categorySummary(key)
    local list = inBags(key)
    if #list == 0 then return "None in your bags right now" end
    return plural(#list, "choice", "choices") .. " available"
end

-- ── Category rows ─────────────────────────────────────────────────────────

local function categoryAssignmentButton(frame, row, key, x)
    local hint = "Tick or untick individual bars. Choose None to clear all assignments for this category."
    local title = UI.FontString(row, "GameFontHighlightSmall", "muted")
    title:SetPoint("TOPLEFT", x, -6)
    title:SetText("Bars")
    local button = UI.SelectButton(row, 150, 26)
    button:SetPoint("TOPLEFT", x, -21)
    UI.AttachHint(button, "Bars", hint)
    local function render()
        local labels = {}
        for index in ipairs(ns.db.bars) do
            if ns.BarHasCategory(index, key) then labels[#labels + 1] = ns.BarLabel(index) end
        end
        local count = #labels
        button:SetText(count == 0 and "None" or (count == 1 and labels[1] or (count .. " bars")))
    end
    local function open(self)
        local menu, assigned = {}, false
        for index, bar in ipairs(ns.db.bars) do
            if bar.created then
                local checked = ns.BarHasCategory(index, key)
                assigned = assigned or checked
                menu[#menu + 1] = { text = ns.BarLabel(index), checked = checked,
                    func = function()
                        bar.categories[key] = not bar.categories[key] or nil
                        ns.Refresh()
                        render()
                        open(self)
                    end }
            end
        end
        if #menu == 0 then menu[1] = { text = "Add a bar in Bars first", title = true } end
        menu[#menu + 1] = { text = "None", checked = not assigned, func = function()
            if not assigned then return end
            for _, bar in ipairs(ns.db.bars) do bar.categories[key] = nil end
            ns.Refresh()
            render()
        end }
        HC.Menu:Open(menu, self, 190)
    end
    button:SetScript("OnClick", open)
    UI.OnRefresh(frame, render)
    render()
    return button
end

local function setChoice(key, value)
    if value ~= ns.db.primaryModes[key] then ns.db.primaryHistory[key] = nil end
    ns.db.primaryModes[key] = value
    ns.Refresh()
end

-- Icon, name and what is showing, with controls for priority and assignments.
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
    local width = row.hcWidth
    local barX = width - UI.CELL_INSET - 150
    local choiceX = barX - 12 - 170
    detail:SetPoint("RIGHT", row, "LEFT", choiceX - 10, 0)
    UI.CompactSelect(row, "Show first", CHOICE_HINT, choiceX, -6, 170, choiceValues, choiceLabels,
        function() return ns.db.primaryModes[key] or "PRIORITY" end,
        function(value) setChoice(key, value) end)
    local bars = categoryAssignmentButton(frame, row, key, barX)
    ns.categoryBarControls = ns.categoryBarControls or {}
    ns.categoryBarControls[key] = bars
    UI.OnRefresh(frame, function()
        detail:SetText(categorySummary(key))
    end)
    return row.hcNextY
end

-- ── Bars overview ─────────────────────────────────────────────────────────

local function barRow(frame, y, index)
    local row = plumb(UI.Row(frame, y, ROW_H), frame)
    row.hcHintTitle = "Bar " .. index
    UI.RegisterRow(frame, row, row.hcHintTitle)
    local tag = row:CreateTexture(nil, "ARTWORK")
    tag:SetPoint("TOPLEFT")
    tag:SetPoint("BOTTOMLEFT")
    tag:SetWidth(3)
    local glyph = icon(row, 32)
    glyph:SetPoint("LEFT", UI.CELL_INSET, 0)
    local name = singleLine(UI.FontString(row, "GameFontHighlight"))
    name:SetPoint("TOPLEFT", glyph, "TOPRIGHT", 12, 0)
    local summary = singleLine(UI.FontString(row, "GameFontHighlightSmall", "muted"))
    summary:SetPoint("BOTTOMLEFT", glyph, "BOTTOMRIGHT", 12, 1)

    local place = UI.Button(row, 70, 24)
    place:SetPoint("RIGHT", -UI.CELL_INSET, 0)
    place:SetText("Place")
    UI.AttachHint(place, "Place", "Show the gold handle and unlock this bar so you can drag it.")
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
        local bar = ns.db.bars[index]
        tag:SetColorTexture(Look.Unpack(bar.enabled and "sundry" or "off"))
        glyph:SetTexture(Look.BarIcon(index))
        glyph:SetDesaturated(not bar.enabled)
        name:SetText(ns.BarLabel(index))
        T.Text(name, bar.enabled and "text" or "muted")
        summary:SetText(ns.BarSummary(index))
        switch:SetChecked(bar.enabled)
        switch.Text:SetText(bar.enabled and "On" or "Off")
    end)
    ns.barRows = ns.barRows or {}
    ns.barRows[index] = row
    return row.hcNextY
end

local function firstBar()
    for index, bar in ipairs(ns.db.bars) do
        if bar.created then return index end
    end
end

local function buildBars(panel)
    local add, layout = flow(panel)
    add(function(frame, y)
        local new
        new, y = UI.ActionButton(frame, y, "Add bar", function()
            local index = ns.NewBar()
            if index then ns.OpenBar(index, TAB_CONTENTS) end
        end, "Create a bar and give it a name.", "primary")
        UI.OnRefresh(frame, function()
            local room = false
            for _, bar in ipairs(ns.db.bars) do
                if not bar.created then room = true; break end
            end
            UI.SetEnabled(new, room)
        end)
        ns.addBarButton = new
        return y
    end)
    add(function(frame, y)
        _, y = UI.Text(frame, "Add a bar, then open Categories to choose what goes on it.", y)
        return y
    end, function() return not firstBar() end)
    for index = 1, ns.maxBars do
        add(function(frame, y) return barRow(frame, y, index) end, function() return ns.db.bars[index].created end)
    end
    return layout()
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
    local pick = UI.CompactSelect(card, "Editing", "Pick the bar to edit. You can also right-click a bar's gold handle on screen.",
        pickX, -8, 200, pickerChoices, function() return select(2, pickerChoices()) end,
        function() return ns.selectedBar end, function(value) ns.SelectBar(value) end)
    note:SetPoint("RIGHT", card, "LEFT", pickX - 12, 0)
    name:SetPoint("RIGHT", card, "LEFT", pickX - 12, 0)
    card.pick, card.switch = pick, switch
    ns.editPicker = card

    UI.OnRefresh(card, function()
        local bar = selected()
        card:SetShown(bar.created)
        tag:SetColorTexture(Look.Unpack(bar.enabled and "sundry" or "off"))
        glyph:SetTexture(Look.BarIcon(ns.selectedBar))
        glyph:SetDesaturated(not bar.enabled)
        name:SetText(ns.BarLabel(ns.selectedBar))
        note:SetText(ns.BarSummary(ns.selectedBar))
        switch:SetChecked(bar.enabled)
        switch.Text:SetText(bar.enabled and "On" or "Off")
    end)
end

-- ── Edit bar: contents ────────────────────────────────────────────────────

local function dropZone(frame, y)
    local zone = CreateFrame("Button", nil, frame, "BackdropTemplate")
    zone:SetPoint("TOPLEFT", UI.PAD, y - 4)
    zone:SetSize(UI.CONTENT_WIDTH, 58)
    T.Surface(zone, "field", "edge")
    zone:SetBackdropBorderColor(Look.Unpack("handleEdge"))
    local glyph = icon(zone, 30)
    glyph:SetPoint("LEFT", 14, 0)
    glyph:SetTexture(Look.barIcon)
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
        _, y = UI.PageLink(frame, y, "Add a bar first", PAGE_BARS)
        return y
    end, function() return not hasSelectedBar() end)
    add(function(frame, y)
        _, y = UI.TextInput(frame, "Bar name", "Shown in settings and in the handle menu.", y,
            function() return selected().label or "" end, function(value)
                local name = value:match("^%s*(.-)%s*$"):sub(1, 24)
                selected().label = name ~= "" and name or nil
                ns.Refresh()
                refreshPage()
            end)
        _, y = UI.ActionButton(frame, y, "Assign categories", function()
            HC.Settings:Show(PAGE_CATEGORIES, TAB_ASSIGNMENTS)
        end, "Open the Bars list next to a category and tick the bar you just named.", "primary")
        _, y = UI.Header(frame, "Add an item, spell, or toy", y, Look.barIcon)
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
        heading, y = UI.Header(frame, "On this bar", y, Look.barIcon)
        UI.OnRefresh(frame, function()
            heading:SetText(("On this bar  %d / %d"):format(#selected().entries, MAX_ENTRIES):upper())
        end)
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        _, y = UI.Text(frame, "Nothing here yet. Drop something above to make the first button.", y)
        return y
    end, function() return hasSelectedBar() and #selected().entries == 0 end)
    for slot = 1, MAX_ENTRIES do
        add(function(frame, y) return entryRow(frame, y, slot) end,
            function() return hasSelectedBar() and selected().entries[slot] ~= nil end)
    end
    add(function(frame, y)
        _, y = UI.ActionButton(frame, y, "Delete this bar", function()
            local index = ns.selectedBar
            HC.Dialog:Confirm({ title = "Delete " .. ns.BarLabel(index), text = "Remove this bar, its assignments and its manual entries?",
                accept = "Delete", onAccept = function()
                    ns.DeleteBar(index)
                    if firstBar() then ns.OpenBar(firstBar()) else HC.Settings:Show(PAGE_BARS) end
                    refreshPage()
                end })
        end, "Remove this bar from the current profile.", "danger")
        return y
    end, hasSelectedBar)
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
        _, y = UI.Header(frame, "Buttons", y, Look.barIcon)
        local get, set = barSetting("direction")
        _, y = UI.Dropdown(frame, "Grow from", "The first icon and handle stay at this end as the bar fills.", y, directions, directionLabels, get, set)
        get, set = barSetting("size")
        _, y = UI.Slider(frame, "Icon size", "Change this bar's button size.", y, 24, 56, 2, get, set,
            function(value) return value .. " px" end)
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        local get, set = barSetting("flyout")
        _, y = UI.Dropdown(frame, "Flyout direction", "Where right-click choices open. Automatic picks the side with more room.", y,
            flyouts, flyoutLabels, get, set)
        return y
    end, hasSelectedBar)
    add(function(frame, y)
        _, y = UI.Header(frame, "Position", y, Look.barIcon)
        local handleGet, handleSet = barSetting("handle")
        _, y = UI.Dropdown(frame, "Handle position", "Where this bar's drag handle sits.", y,
            ns.handlePositions, ns.handlePositionLabels, function() return handleGet() or "START" end, handleSet)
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
        end, "Show this bar's gold handle and unlock its position.", "primary")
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
    end, hasSelectedBar)
    return layout()
end

-- ── Edit bar: visibility ──────────────────────────────────────────────────

local function liveState()
    local bar = selected()
    if not ns.db.enabled then return "All Sundry bars are hidden. Turn them back on under Visibility." end
    if not bar.enabled then return "This bar is off." end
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
    end, hasSelectedBar)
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
    end, hasSelectedBar)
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
    end, hasSelectedBar)
    return layout()
end

HC.Settings:NewPage({ name = PAGE_BARS, description = "Create bars and choose their layout and visibility.",
    icon = "Interface\\Icons\\INV_Misc_Bag_10", headerAction = MOVE_ACTION, columns = 1, build = buildBars })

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
    _, y = UI.Text(panel, "Pick which bars each category appears on and what its button shows first.", y)
    _, y = UI.Header(panel, "Categories", y, "Interface\\Icons\\INV_Misc_Key_03")
    for _, category in ipairs(ns.categories) do y = categoryRow(panel, y, category) end
    return y
end

local function buildCategoryItems(panel, y)
    -- Open on the first category with something in the bags.
    local category = ns.categories[1].key
    for _, item in ipairs(ns.categories) do
        local list = ns.currentInventory and ns.currentInventory[item.key]
        if list and #list > 0 then category = item.key; break end
    end
    local barIndex
    local keys, labels = {}, {}
    for _, item in ipairs(ns.categories) do
        keys[#keys + 1], labels[#labels + 1] = item.key, item.label
    end

    local function barChoices()
        local values, names = {}, {}
        for index in ipairs(ns.db.bars) do
            if ns.BarHasCategory(index, category) then
                values[#values + 1], names[#names + 1] = index, ns.BarLabel(index)
            end
        end
        if #values == 0 then return { 0 }, { "No assigned bars" } end
        return values, names
    end

    local function currentBar()
        if barIndex and ns.BarHasCategory(barIndex, category) then return barIndex end
        local values = barChoices()
        return values[1]
    end

    _, y = UI.Dropdown(panel, "Category", nil, y, keys, labels,
        function() return category end, function(value) category = value end)
    _, y = UI.Dropdown(panel, "Bar", "Choose which bar to change.", y, barChoices,
        function() return select(2, barChoices()) end, currentBar, function(value) barIndex = value end)

    local function choices(restore)
        local index = currentBar()
        local items = {}
        if index == 0 then return items end
        local excluded = ns.db.bars[index].excluded[category]
        if restore then
            for key, entry in pairs(excluded or {}) do
                items[#items + 1] = { value = key, label = entry.label or entryName(entry) }
            end
        else
            local inventory = ns.db.enabled and ns.currentInventory or ns.ScanInventory()
            for _, entry in ipairs(inventory and inventory[category] or {}) do
                local key = ns.EntryKey(entry)
                if not (excluded and excluded[key]) then
                    items[#items + 1] = { value = key, label = entryName(entry) }
                end
            end
        end
        table.sort(items, function(first, second) return first.label < second.label end)
        return items
    end

    local function update(value, restore)
        local index = currentBar()
        if index == 0 or value == "" then return end
        local bar = ns.db.bars[index]
        bar.excluded[category] = bar.excluded[category] or {}
        local excluded = bar.excluded[category]
        if restore then
            excluded[value] = nil
            if next(excluded) == nil then bar.excluded[category] = nil end
        else
            local kind, id = value:match("^(%a+):(%d+)$")
            local entry = { kind = kind, id = tonumber(id) }
            entry.label = entryName(entry)
            excluded[value] = entry
        end
        ns.Refresh()
    end

    for _, action in ipairs({
        { label = "Remove item", hint = "Hide this choice from the selected bar's category button and flyout." },
        { label = "Restore item", hint = "Let an item appear on this bar's category again.", restore = true },
    }) do
        local restore = action.restore
        _, y = UI.SearchPicker(panel, action.label, action.hint, y, {
            width = 280,
            items = function()
                local values = choices(restore)
                local prompt = #values > 0 and "Choose an item" or "No items"
                table.insert(values, 1, { value = "", label = prompt })
                return values
            end,
            get = function() return "" end,
            set = function(value) update(value, restore) end,
        })
    end
    return y
end

HC.Settings:NewPage({ name = PAGE_CATEGORIES, description = "Assign categories and choose which items appear on each bar.",
    columns = 1, icon = "Interface\\Icons\\INV_Misc_Key_03", tabs = {
        { name = TAB_ASSIGNMENTS, build = buildCategories },
        { name = TAB_ITEMS, build = buildCategoryItems },
    } })

HC.spec.visibility = function(panel, y)
    _, y = UI.Header(panel, "All bars", y)
    _, y = UI.Check(panel, "Show bars", "Show or hide every Sundry bar.", y,
        function() return ns.db.enabled end, function(value) ns.db.enabled = value; ns.Refresh() end)
    _, y = UI.Check(panel, "Show drag handles", "Show small gold handles for moving bars and opening their options.", y,
        function() return ns.db.showHandles end, function(value) ns.db.showHandles = value; ns.Refresh() end)
    _, y = UI.Check(panel, "Show item tooltips", "Show Blizzard tooltips when you hover over a bar button.", y,
        function() return ns.db.tooltips end, function(value) ns.db.tooltips = value end)
    _, y = UI.Check(panel, "Show choices on hover", "Open a category's other choices when you hover its button, as Buffsmith does. Right-click still keeps them open.", y,
        function() return ns.db.hoverFlyouts ~= false end, function(value) ns.db.hoverFlyouts = value; ns.Refresh() end)
    _, y = UI.Dropdown(panel, "Toys", "Which Toy Box toys fill the Toys category.", y, ns.toyModes, ns.toyModeLabels,
        function() return ns.db.toyMode or "AUTO" end, function(value) ns.db.toyMode = value; ns.Refresh() end)
    _, y = UI.Slider(panel, "Flyout choices", "How many alternatives to show when you right-click a category.", y, 1, 8, 1,
        function() return ns.db.alternatives end, function(value) ns.db.alternatives = value; ns.Refresh() end)
    return y
end

HC.Profiles:NewPage({ extra = function(panel, y)
    _, y = UI.Text(panel, "Profiles save your bars, category assignments, and manual entries.", y, "muted")
    return y
end })
