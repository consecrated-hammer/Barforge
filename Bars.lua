local _, ns = ...
local Theme = ns.HammerCore.Theme
local Look = ns.Look
local GAP, HANDLE_GAP = 4, 2
local EMPTY_ICON = 134400

ns.frames = {}

ns.visibilityOptions = {
    { key = "combat", label = "Combat", values = { "ANY", "IN", "OUT" },
        labels = { "Any time", "In combat", "Out of combat" },
        phrases = { IN = "in combat", OUT = "out of combat" }, hide = { IN = "nocombat", OUT = "combat" }, show = { IN = "combat", OUT = "nocombat" } },
    { key = "target", label = "Target", values = { "ANY", "TARGET", "ENEMY", "FRIEND", "NONE" },
        labels = { "Any target", "Has a target", "Enemy target", "Friendly target", "No target" },
        phrases = { TARGET = "you have a target", ENEMY = "your target is an enemy",
            FRIEND = "your target is friendly", NONE = "you have no target" },
        hide = { TARGET = "@target,noexists", ENEMY = "@target,noharm",
            FRIEND = "@target,nohelp", NONE = "@target,exists" },
        show = { TARGET = "@target,exists", ENEMY = "@target,harm", FRIEND = "@target,help", NONE = "@target,noexists" } },
    { key = "group", label = "Group", values = { "ANY", "SOLO", "GROUP", "PARTY", "RAID" },
        labels = { "Any group", "Solo", "Grouped", "Party", "Raid" },
        phrases = { SOLO = "you're solo", GROUP = "you're in a group", PARTY = "you're in a party", RAID = "you're in a raid" },
        hide = { SOLO = "group", GROUP = "nogroup", PARTY = "nogroup:party", RAID = "nogroup:raid" },
        show = { SOLO = "nogroup", GROUP = "group", PARTY = "group:party", RAID = "group:raid" } },
    { key = "mount", label = "Mounted", values = { "ANY", "ON", "OFF" },
        labels = { "Either", "While mounted", "While dismounted" },
        phrases = { ON = "you're mounted", OFF = "you're on foot" }, hide = { ON = "nomounted", OFF = "mounted" },
        show = { ON = "mounted", OFF = "nomounted" } },
}

function ns.VisibilityDriver(bar)
    local clauses = {}
    if bar.vehicle then clauses[#clauses + 1] = "[vehicleui] hide" end
    if bar.petBattle and (not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) then
        clauses[#clauses + 1] = "[petbattle] hide"
    end
    local matchAny = bar.match == "ANY"
    local mode, action = matchAny and "show" or "hide", matchAny and " show" or " hide"
    local filtered = false
    for _, option in ipairs(ns.visibilityOptions) do
        local clause = option[mode][bar[option.key]]
        if clause then
            clauses[#clauses + 1] = "[" .. clause .. "]" .. action
            filtered = true
        end
    end
    clauses[#clauses + 1] = matchAny and filtered and "hide" or "show"
    return table.concat(clauses, "; ")
end

-- Plain words for the settings page: when the bar shows, then the extras.
function ns.VisibilitySummary(bar)
    local rules = {}
    for _, option in ipairs(ns.visibilityOptions) do
        local phrase = option.phrases[bar[option.key]]
        if phrase then rules[#rules + 1] = phrase end
    end
    local when
    if #rules == 0 then
        when = "Shows any time it has something to use."
    else
        when = "Shows when " .. table.concat(rules, bar.match == "ANY" and " or " or " and ") .. "."
    end
    local extras = {}
    local retail = not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
    if bar.vehicle and bar.petBattle and retail then extras[#extras + 1] = "Hides in vehicles and pet battles."
    elseif bar.vehicle then extras[#extras + 1] = "Hides in vehicles."
    elseif bar.petBattle and retail then extras[#extras + 1] = "Hides in pet battles." end
    if bar.mouseover then extras[#extras + 1] = "Stays faint until you mouse over it." end
    return when, table.concat(extras, " ")
end

-- The restricted handlers change only visibility. Item assignments are built
-- outside combat, so the same click continues to use the same item in combat.
-- Hover opens a category's flyout with a short autohide, which covers the gap
-- to the flyout and closes it once the pointer has left both. Right-click
-- pins it open, or closes it, without the timer. Both run in combat.
local FLYOUT_GRACE = 0.35
ns.FLYOUT_GRACE = FLYOUT_GRACE

local TOGGLE_ALTERNATIVES = [=[
    if button == "RightButton" then
        local key = self:GetAttribute("sundryFlyout")
        local open = control:GetAttribute("sundryOpen")
        local previous = open and control:GetFrameRef(open)
        local wasPinned = previous and previous:IsShown() and control:GetAttribute("sundryPinned") == open
        if previous then previous:UnregisterAutoHide(); previous:Hide() end
        control:SetAttribute("sundryOpen", nil)
        control:SetAttribute("sundryPinned", nil)
        if key and not (key == open and wasPinned) then
            local panel = control:GetFrameRef(key)
            if panel then
                panel:UnregisterAutoHide()
                panel:Show()
                control:SetAttribute("sundryOpen", key)
                control:SetAttribute("sundryPinned", key)
            end
        end
    end
]=]

local HOVER_ALTERNATIVES = [=[
    if not control:GetAttribute("sundryHover") then return end
    local key = self:GetAttribute("sundryFlyout")
    if not key then return end
    local open = control:GetAttribute("sundryOpen")
    local previous = open and control:GetFrameRef(open)
    if open == key and previous and previous:IsShown() then
        if control:GetAttribute("sundryPinned") ~= key then
            previous:RegisterAutoHide(]=] .. FLYOUT_GRACE .. [=[)
            previous:AddToAutoHide(self)
        end
        return
    end
    if previous then previous:UnregisterAutoHide(); previous:Hide() end
    control:SetAttribute("sundryPinned", nil)
    local panel = control:GetFrameRef(key)
    if panel then
        panel:Show()
        panel:RegisterAutoHide(]=] .. FLYOUT_GRACE .. [=[)
        panel:AddToAutoHide(self)
        control:SetAttribute("sundryOpen", key)
    end
]=]

local function tooltip(button)
    local entry = button.entry
    if not entry or not ns.db.tooltips or not GameTooltip then return end
    GameTooltip:SetOwner(button, button.tooltipAnchor or "ANCHOR_RIGHT")
    if entry.kind == "spell" then
        GameTooltip:SetSpellByID(entry.id)
    elseif entry.kind == "toy" and GameTooltip.SetToyByItemID then
        GameTooltip:SetToyByItemID(entry.id)
    else
        GameTooltip:SetItemByID(entry.id)
    end
    if button:GetAttribute("sundryFlyout") then
        GameTooltip:AddLine(ns.db.hoverFlyouts ~= false and "Hover for other choices. Right-click keeps them open."
            or "Right-click for other choices.")
    end
    GameTooltip:Show()
end

local function createButton(parent, owner)
    local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate,BackdropTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Theme.Surface(button, "field", "edge")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 1, -1)
    button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button.cooldown:EnableMouse(false)
    button.count = button.cooldown:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    button.count:SetPoint("BOTTOMRIGHT", -2, 2)
    button.marker = button.cooldown:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.marker:SetPoint("TOPRIGHT", -2, -1)
    Theme.Text(button.marker, "accent")
    button:SetScript("OnEnter", tooltip)
    button:HookScript("PreClick", function(self, key)
        if key == "LeftButton" and self.entry then ns.BeginUse(self.category, self.entry) end
    end)
    button:SetScript("OnLeave", function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    if owner then
        SecureHandlerWrapScript(button, "OnClick", owner, TOGGLE_ALTERNATIVES)
        SecureHandlerWrapScript(button, "OnEnter", owner, HOVER_ALTERNATIVES)
    end
    return button
end

local function updateDetails(button)
    local entry = button.entry
    if not entry then return end
    local isItem = not entry.kind or entry.kind == "item"
    local count = isItem and (ns.ItemCount(entry.id) or entry.count or 0)
    button.count:SetText(count and count > 1 and count or "")
    button.icon:SetDesaturated(count == 0)
    local start, duration, enabled
    if isItem or entry.kind == "toy" then
        start, duration, enabled = ns.ItemCooldown(entry.id)
    end
    if start and duration and start > 0 and duration > 0 and enabled ~= 0 and enabled ~= false then
        button.cooldown:SetCooldown(start, duration)
    else
        button.cooldown:SetCooldown(0, 0)
    end
end

local function setEntry(button, entry, size, category)
    button.entry, button.category = entry, category
    button:SetSize(size, size)
    local kind = entry and (entry.kind or "item")
    button:SetAttribute("type1", kind)
    button:SetAttribute("item1", kind == "item" and ("item:" .. entry.id) or nil)
    button:SetAttribute("toy1", kind == "toy" and entry.id or nil)
    button:SetAttribute("spell1", kind == "spell" and entry.id or nil)
    button:SetAttribute("sundryFlyout", nil)
    button.marker:SetText("")
    button.icon:SetTexture(entry and (entry.icon or EMPTY_ICON))
    if entry then updateDetails(button) end
    button:SetShown(entry ~= nil)
end

-- Where a bar's top-left lands for a handle at its current spot.
local function gripPosition(grip)
    local cx, cy = UIParent:GetCenter()
    local left, bottom = grip:GetLeft(), grip:GetBottom()
    if not (cx and cy and left and bottom) then return nil end
    return left - cx, bottom - cy - HANDLE_GAP
end

-- A bar's size for a number of buttons; an empty bar keeps one slot.
function ns.BarSize(config, count)
    local length = math.max(1, count) * (config.size + GAP) - GAP
    if config.direction == "HORIZONTAL" then return length, config.size end
    return config.size, length
end

-- Keeps the bar and its handle on screen, as rendering does.
function ns.ClampPosition(x, y, width, height)
    local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if halfW > 0 and halfH > 0 then
        x = math.max(-halfW, math.min(halfW - math.max(width, 112), x))
        y = math.min(halfH - 22, math.max(-halfH + height, y))
    end
    return x, y
end

-- The drag preview is a plain frame of textures. It never takes the mouse and
-- never touches the protected bar, so it can follow the handle at any time.
local preview
local function ensurePreview()
    if preview then return preview end
    preview = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    preview:SetFrameStrata("HIGH")
    preview:EnableMouse(false)
    preview:Hide()
    Theme.Surface(preview, "transparent", "edge")
    preview.icons = {}
    ns.dragPreview = preview
    return preview
end

function ns.UpdateDragPreview(index)
    local frame, config = ns.frames[index], ns.db.bars[index]
    if not (frame and config) then return end
    local x, y = gripPosition(frame.grip)
    if not x then return end
    local count = frame.used or 0
    local width, height = ns.BarSize(config, count)
    x, y = ns.ClampPosition(x, y, width, height)
    local view = ensurePreview()
    view:ClearAllPoints()
    view:SetPoint("TOPLEFT", UIParent, "CENTER", x, y)
    view:SetSize(width, height)
    view:SetBackdropColor(Look.Unpack("ghost"))
    view:SetBackdropBorderColor(Look.Unpack("sundry"))
    local horizontal, step = config.direction == "HORIZONTAL", config.size + GAP
    for i = 1, math.max(1, count, #view.icons) do
        local texture = view.icons[i]
        if not texture and i <= math.max(1, count) then
            texture = view:CreateTexture(nil, "ARTWORK")
            texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            view.icons[i] = texture
        end
        if texture then
            if i <= math.max(1, count) then
                local button = count > 0 and frame.buttons[i]
                texture:SetTexture(button and button.icon:GetTexture() or EMPTY_ICON)
                texture:SetAlpha(count > 0 and 0.85 or 0.35)
                texture:SetSize(config.size - 2, config.size - 2)
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT", view, "TOPLEFT",
                    (horizontal and (i - 1) * step or 0) + 1, -(horizontal and 0 or (i - 1) * step) - 1)
                texture:Show()
            else
                texture:Hide()
            end
        end
    end
    view.index, view.x, view.y = index, x, y
    view:Show()
end

function ns.HideDragPreview()
    if preview then preview:Hide() end
end

local function updateBarAlpha(frame, fade)
    if frame.grip.moving then
        frame:SetAlpha(0)
        return
    end
    local alpha = 1
    if fade then
        local open = frame:GetAttribute("sundryOpen")
        local flyout = open and frame.flyouts[open]
        if not (frame:IsMouseOver() or (flyout and flyout:IsShown() and flyout:IsMouseOver())) then
            alpha = 0.18
        end
    end
    frame:SetAlpha(alpha)
end

local function createBar(index)
    local frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    frame:Hide()
    frame.buttons, frame.flyouts = {}, {}

    -- Independent of the protected bar, so a drag can safely finish if combat
    -- starts mid-move. The handle previews the position until you drop it.
    local grip = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    grip:Hide()
    grip:SetSize(112, 19)
    grip:SetMovable(true)
    grip:SetClampedToScreen(true)
    grip:RegisterForDrag("LeftButton")
    Theme.Surface(grip, "raised", "edge")
    local title = grip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("CENTER")
    grip.title = title
    grip.index = index
    grip:SetScript("OnMouseDown", function(self) self.dragged = nil end)
    grip:SetScript("OnClick", function(self)
        if self.dragged or not ns.OpenBar then return end
        ns.OpenBar(index)
    end)
    grip:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(Look.Unpack("sundryHover"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.BarLabel(index), Look.Unpack("sundry"))
        GameTooltip:AddLine("Drag to move this bar.", 1, 1, 1)
        GameTooltip:AddLine("Click to edit it in settings.", 1, 1, 1)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        ns.PaintGrip(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    local function followDrag() ns.UpdateDragPreview(index) end
    local function endDrag(self)
        self:StopMovingOrSizing()
        self.moving = nil
        self:SetScript("OnUpdate", nil)
        ns.HideDragPreview()
        updateBarAlpha(frame, ns.db.bars[index].mouseover)
    end
    grip:SetScript("OnDragStart", function(self)
        if ns.InCombat() then return end
        self.moving, self.dragged = true, true
        ns.placing = index
        ns.PaintGrip(self)
        self:StartMoving()
        updateBarAlpha(frame, ns.db.bars[index].mouseover)
        frame.ghost:Hide()
        self:SetScript("OnUpdate", followDrag)
        followDrag()
    end)
    grip:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        local x, y = gripPosition(self)
        endDrag(self)
        if x then
            local config = ns.db.bars[index]
            config.x, config.y = x, y
        end
        ns.Refresh()
    end)
    grip:SetScript("OnHide", function(self)
        if self.moving then endDrag(self) end
    end)
    frame.grip = grip

    -- The bar's footprint while handles show, so an empty bar can still be
    -- placed. It copies the bar's position rather than anchoring to it.
    local ghost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    ghost:Hide()
    ghost:SetFrameStrata("LOW")
    ghost:EnableMouse(false)
    Theme.Surface(ghost, "transparent", "edge")
    frame.ghost = ghost

    local probe = CreateFrame("Frame", nil, frame)
    probe:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.08 then return end
        self.elapsed = 0
        updateBarAlpha(frame, true)
    end)
    probe:Hide()
    frame.probe = probe
    ns.frames[index] = frame
    return frame
end

-- The bar being placed or edited is bright; the others step back.
function ns.PaintGrip(grip)
    local focus = ns.placing == grip.index
    grip:SetBackdropColor(Look.Unpack(focus and "handle" or "handleIdle"))
    grip:SetBackdropBorderColor(Look.Unpack(focus and "sundry" or "handleEdge"))
    grip.title:SetTextColor(Look.Unpack(focus and "sundryHover" or "sundry"))
    local ghost = ns.frames[grip.index] and ns.frames[grip.index].ghost
    if ghost then
        ghost:SetBackdropColor(Look.Unpack(focus and "ghost" or "ghostIdle"))
        ghost:SetBackdropBorderColor(Look.Unpack(focus and "sundry" or "handleEdge"))
    end
end

-- The saved position, or the starting grid spot for a bar never moved.
-- Slots 1-14 keep their dev2 spots; Drink starts at the end of the starter row.
local startSlot = { [15] = { 5, 0 } }
function ns.BarPosition(index)
    local config = ns.db.bars[index]
    local slot = startSlot[index]
    local column, row = slot and slot[1] or (index - 1) % 5, slot and slot[2] or math.floor((index - 1) / 5)
    return config.x or (-190 + column * 82), config.y or (-140 + row * 82)
end

local function placeFlyout(frame, button, side, size, entries, oldOpen)
    local key = button.flyoutKey
    local panel = frame.flyouts[key]
    local limit = math.min(#entries - 1, ns.db.alternatives)
    if limit == 0 then
        if panel then panel:Hide() end
        return
    end
    if not panel then
        panel = CreateFrame("Frame", nil, frame, "SecureHandlerBaseTemplate")
        panel:SetFrameLevel(frame:GetFrameLevel() + 6)
        panel.buttons = {}
        frame.flyouts[key] = panel
        SecureHandlerSetFrameRef(frame, key, panel)
    end
    local sideways = side == "LEFT" or side == "RIGHT"
    local reverse = side == "LEFT" or side == "DOWN"
    local edge = ({ LEFT = "RIGHT", RIGHT = "LEFT", UP = "BOTTOM", DOWN = "TOP" })[side]
    local target = ({ LEFT = "LEFT", RIGHT = "RIGHT", UP = "TOP", DOWN = "BOTTOM" })[side]
    local length = limit * (size + GAP) - GAP
    panel:ClearAllPoints()
    panel:SetPoint(edge, button, target, sideways and (reverse and -GAP or GAP) or 0,
        sideways and 0 or (reverse and -GAP or GAP))
    panel:SetSize(sideways and length or size, sideways and size or length)
    for i = 1, math.max(limit, #panel.buttons) do
        local option = panel.buttons[i]
        if not option then
            option = createButton(panel)
            panel.buttons[i] = option
        end
        setEntry(option, i <= limit and entries[i + 1] or nil, size, key)
        option:ClearAllPoints()
        local shift = (i - 1) * (size + GAP) * (reverse and -1 or 1)
        option:SetPoint(edge, panel, edge, sideways and shift or 0, sideways and 0 or shift)
    end
    button:SetAttribute("sundryFlyout", key)
    button.marker:SetText("+")
    panel:SetShown(key == oldOpen)
    if key == oldOpen then
        frame:SetAttribute("sundryOpen", key)
        frame:SetAttribute("sundryPinned", key)
    end
end

local function renderBar(index, config, groups)
    local frame = ns.frames[index]
    local active = ns.db.enabled and config.enabled
    if not frame and not active then return end
    frame = frame or createBar(index)

    local size = config.size
    local step = size + GAP
    local horizontal = config.direction == "HORIZONTAL"
    -- Only a pinned flyout survives a rebuild; a hover flyout closes.
    local pinned = frame:GetAttribute("sundryPinned")
    local oldOpen = pinned and frame.flyouts[pinned] and frame.flyouts[pinned]:IsShown() and pinned or nil
    frame:SetAttribute("sundryOpen", nil)
    frame:SetAttribute("sundryPinned", nil)
    frame:SetAttribute("sundryHover", ns.db.hoverFlyouts ~= false)
    for _, panel in pairs(frame.flyouts) do panel:Hide() end

    local used = active and #groups or 0
    frame.used = used
    local width, height = ns.BarSize(config, used)
    local baseX, baseY = ns.BarPosition(index)
    local x, y = ns.ClampPosition(baseX, baseY, width, height)
    frame:SetSize(width, height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "CENTER", x, y)
    if not frame.grip.moving then
        frame.grip:ClearAllPoints()
        frame.grip:SetPoint("BOTTOMLEFT", UIParent, "CENTER", x, y + HANDLE_GAP)
    end
    frame.grip.title:SetText(config.label or ns.barNames[index])
    frame.grip:SetShown(active and not ns.db.locked)
    local ghost = frame.ghost
    ghost:ClearAllPoints()
    ghost:SetPoint("TOPLEFT", UIParent, "CENTER", x, y)
    ghost:SetSize(math.max(width, size), height)
    ghost:SetShown(active and not ns.db.locked and not frame.grip.moving)
    ns.PaintGrip(frame.grip)

    local side = config.flyout
    if side == "AUTO" then
        if horizontal then side = y > 0 and "DOWN" or "UP"
        else side = x > 0 and "LEFT" or "RIGHT" end
    end
    for i = 1, math.max(used, #frame.buttons) do
        local group = i <= used and groups[i]
        local button = frame.buttons[i]
        if not button then
            button = createButton(frame, frame)
            frame.buttons[i] = button
        end
        setEntry(button, group and group.entries[1] or nil, size, group and group.key)
        button.tooltipAnchor = group and #group.entries > 1 and side == "RIGHT" and "ANCHOR_LEFT" or nil
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT",
            horizontal and (i - 1) * step or 0, horizontal and 0 or -(i - 1) * step)
        if group then
            button.flyoutKey = group.key
            placeFlyout(frame, button, side, size, group.entries, oldOpen)
        end
    end

    local driver = used > 0 and ns.VisibilityDriver(config) or "hide"
    if driver ~= frame.driver then
        frame.driver = driver
        if RegisterStateDriver then RegisterStateDriver(frame, "visibility", driver)
        else frame:SetShown(driver ~= "hide") end
    end
    frame.probe:SetShown(config.mouseover)
    updateBarAlpha(frame, config.mouseover)
end

function ns.UpdateButtonDetails()
    for _, frame in pairs(ns.frames) do
        for _, button in ipairs(frame.buttons) do updateDetails(button) end
        for _, flyout in pairs(frame.flyouts) do
            for _, button in ipairs(flyout.buttons) do updateDetails(button) end
        end
    end
end

function ns.Refresh()
    if ns.InCombat() then
        ns.pendingRefresh = true
        ns.UpdateButtonDetails()
        return
    end
    ns.pendingRefresh = nil
    local byBar = {}
    for i = 1, ns.maxBars do byBar[i] = {} end
    if ns.db.enabled then
        local inventory = ns.ScanInventory()
        ns.currentInventory = inventory
        local combined = ns.db.bars[ns.COMBINED_BAR].enabled and byBar[ns.COMBINED_BAR]
        for _, category in ipairs(ns.categories) do
            local key = category.key
            local separate = byBar[ns.db.routes[key]]
            local includeCombined = combined and ns.BarHasCategory(ns.COMBINED_BAR, key)
            local list = inventory[key]
            if #list > 0 and (separate or includeCombined) then
                ns.PrioritizeChoice(key, list)
                local group = { key = key, entries = list }
                if separate then separate[#separate + 1] = group end
                if includeCombined then combined[#combined + 1] = group end
            end
        end
        for _, i in ipairs(ns.customBars) do
            for _, stored in ipairs(ns.db.bars[i].entries) do
                local entry = ns.CustomEntry(stored)
                if entry then byBar[i][#byBar[i] + 1] = { entries = { entry } } end
            end
        end
    end
    for i, groups in ipairs(byBar) do renderBar(i, ns.db.bars[i], groups) end
end

function ns.QueueRefresh()
    if ns.queued then return end
    ns.queued = true
    local function run()
        ns.queued = nil
        ns.Refresh()
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end
