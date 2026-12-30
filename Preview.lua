local _, ns = ...

-- The live preview window, as in Salve: an actual-size picture of the bar
-- being edited in its own window, docked to the settings frame (or dragged
-- anywhere).  It draws plain textures only, never the secure bar, so it can
-- change at any time and never casts anything.

ns.Preview = { icons = {} }
local Preview = ns.Preview

local WINDOW_MIN_WIDTH, WINDOW_PAD, WINDOW_HEADER, WINDOW_CONTROLS = 480, 16, 40, 80
local NOTE_H = 22

local function windowSwitch(parent, label, hint)
    local HC = ns.HammerCore
    local switch = HC.UI.Switch(parent)
    switch:SetSize(220, 26)
    switch.Text:SetText(label)
    HC.UI.AttachHint(switch, label, hint)
    return switch
end

function Preview:Create()
    if self.window then return self.window end
    local HC = ns.HammerCore
    local UI, T = HC.UI, HC.Theme

    local win = CreateFrame("Frame", "BarforgeLivePreview", UIParent, "BackdropTemplate")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    T.Surface(win, "outer", "edge")
    win:Hide()
    self.dock = HC.Settings:PreviewDock(win, {
        getPoint = function() return ns.db.previewWindowPoint or { "TOPLEFT", "TOPLEFT", 40, -120 } end,
        setPoint = function(point) ns.db.previewWindowPoint = point end,
        canDrag = function() return not ns.InCombat() end,
    })
    -- It starts docked to the left of settings, tops level, so it sits at
    -- the settings window's top left.  Dragging it away undocks it for good.
    local state = ns.HammerCore.State()
    if state and not ns.db.previewDockSeeded then
        state.previewDockSide, state.previewDockOffset = "LEFT", 0
        ns.db.previewDockSeeded = true
    end
    self.dock:Restore()
    win:SetScript("OnShow", function() Preview.dock:Restore() end)

    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(WINDOW_HEADER)
    T.Header(bar)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() Preview.dock:BeginDrag() end)
    bar:SetScript("OnDragStop", function() Preview.dock:EndDrag() end)
    local title = T.Font(UI.FontString(bar, "GameFontNormalLarge", "text"), 16)
    title:SetPoint("LEFT", WINDOW_PAD, 0)
    title:SetText("Live preview")
    local close = UI.CloseButton(bar, function() Preview:Hide() end, 24)
    close:SetPoint("RIGHT", -8, 0)

    local controls = CreateFrame("Frame", nil, win)
    controls:SetPoint("TOPLEFT", 0, -WINDOW_HEADER)
    controls:SetPoint("TOPRIGHT", 0, -WINDOW_HEADER)
    controls:SetHeight(WINDOW_CONTROLS)
    local openWith = windowSwitch(controls, "Open with settings", "Open this window whenever Barforge settings open. On by default.")
    openWith:SetPoint("TOPLEFT", WINDOW_PAD - 14, -8)
    local inFront = windowSwitch(controls, "Keep in front", "Keep this window above the settings window.")
    inFront:SetPoint("TOPLEFT", controls, "TOP", 0, -8)
    local onScreen = windowSwitch(controls, "Show on screen too",
        "Also draw the bar where it sits on screen, even when its visibility rules hide it.")
    onScreen:SetPoint("TOPLEFT", WINDOW_PAD - 14, -40)
    openWith:SetScript("OnClick", function()
        ns.db.previewWindowOpen = ns.db.previewWindowOpen == false
        Preview:RefreshControls()
    end)
    inFront:SetScript("OnClick", function()
        ns.db.previewWindowOnTop = ns.db.previewWindowOnTop == false
        Preview:ApplyLayer()
        Preview:RefreshControls()
    end)
    onScreen:SetScript("OnClick", function()
        ns.SetPreview(not ns.PreviewOn())
        Preview:RefreshControls()
    end)

    local note = UI.FontString(win, "GameFontHighlightSmall", "muted")
    note:SetPoint("TOPLEFT", WINDOW_PAD, -(WINDOW_HEADER + WINDOW_CONTROLS))
    note:SetPoint("RIGHT", -WINDOW_PAD, 0)
    note:SetJustifyH("LEFT")

    -- A very large bar scrolls inside a capped window: the wheel scrolls
    -- up and down, Shift-wheel sideways.
    local viewport = CreateFrame("ScrollFrame", nil, win)
    viewport:SetPoint("TOPLEFT", WINDOW_PAD, -(WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H))
    T.Fill(viewport:CreateTexture(nil, "BACKGROUND"), "rail"):SetAllPoints()
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local canvas = CreateFrame("Frame", nil, viewport)
    canvas:SetSize(1, 1)
    viewport:SetScrollChild(canvas)
    -- Thin scroll bars like the settings pages': one at the right, one along
    -- the bottom, each shown only when there's more to see that way.
    local function scrollBar(vertical)
        local bar = CreateFrame("Slider", nil, win)
        bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
        if vertical then
            bar:SetWidth(4)
            bar:SetPoint("TOPLEFT", viewport, "TOPRIGHT", 6, 0)
            bar:SetPoint("BOTTOMLEFT", viewport, "BOTTOMRIGHT", 6, 0)
        else
            bar:SetHeight(4)
            bar:SetPoint("TOPLEFT", viewport, "BOTTOMLEFT", 0, -6)
            bar:SetPoint("TOPRIGHT", viewport, "BOTTOMRIGHT", 0, -6)
        end
        T.Fill(bar:CreateTexture(nil, "BACKGROUND"), "edge"):SetAllPoints()
        local thumb = T.Fill(bar:CreateTexture(nil, "ARTWORK"), "accent")
        if vertical then thumb:SetSize(4, 36) else thumb:SetSize(36, 4) end
        if bar.SetThumbTexture then bar:SetThumbTexture(thumb) end
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        bar:Hide()
        bar:SetScript("OnValueChanged", function(_, value)
            if Preview.syncing then return end
            if vertical then Preview:ScrollTo(Preview.scrollX, value)
            else Preview:ScrollTo(value, Preview.scrollY) end
        end)
        return bar
    end
    local vbar, hbar = scrollBar(true), scrollBar(false)
    -- Moves the view and keeps both bars in step with it.
    function Preview:ScrollTo(x, y)
        local rx, ry = self.rangeX or 0, self.rangeY or 0
        x = math.max(0, math.min(rx, x or 0))
        y = math.max(0, math.min(ry, y or 0))
        if viewport.SetHorizontalScroll then viewport:SetHorizontalScroll(x) end
        viewport:SetVerticalScroll(y)
        self.syncing = true
        hbar:SetMinMaxValues(0, math.max(1, rx)); hbar:SetValue(x); hbar:SetShown(rx > 1)
        vbar:SetMinMaxValues(0, math.max(1, ry)); vbar:SetValue(y); vbar:SetShown(ry > 1)
        self.syncing = false
        self.scrollX, self.scrollY = x, y
    end
    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel", function(_, delta)
        local sideways = (IsShiftKeyDown and IsShiftKeyDown()) or (Preview.rangeY or 0) <= 1
        if sideways then Preview:ScrollTo((Preview.scrollX or 0) - delta * 40, Preview.scrollY)
        else Preview:ScrollTo(Preview.scrollX, (Preview.scrollY or 0) - delta * 40) end
    end)
    local frame = CreateFrame("Frame", nil, canvas)
    frame:EnableMouse(false)
    local handle = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    T.Surface(handle, "raised", "edge", "flat")
    handle:SetBackdropColor(ns.Look.Unpack("handleGold"))
    handle:SetBackdropBorderColor(ns.Look.Unpack("handleEdge"))
    handle:SetSize(ns.BarGeometry.HANDLE_SIZE, ns.BarGeometry.HANDLE_SIZE)

    self.window, self.note, self.viewport, self.canvas, self.frame, self.handle = win, note, viewport, canvas, frame, handle
    self.vbar, self.hbar = vbar, hbar
    self.openWith, self.inFront, self.onScreen = openWith, inFront, onScreen
    -- Hover flyouts close a moment after the pointer leaves, as on the bar.
    win:SetScript("OnUpdate", function(_, elapsed) Preview:CheckHover(elapsed) end)
    self:ApplyLayer()
    return win
end

function Preview:ApplyLayer()
    if not self.window then return end
    self.window:SetFrameStrata(ns.db.previewWindowOnTop ~= false and "FULLSCREEN" or "DIALOG")
    if self.window.Raise then self.window:Raise() end
end

function Preview:RefreshControls()
    if not self.window then return end
    self.openWith:SetChecked(ns.db.previewWindowOpen ~= false)
    self.inFront:SetChecked(ns.db.previewWindowOnTop ~= false)
    self.onScreen:SetChecked(ns.PreviewOn())
end

function Preview:IsShown()
    return self.window and self.window:IsShown() or false
end

function Preview:Show()
    self:Create()
    self.window:Show()
    self:ApplyLayer()
    self:RefreshControls()
    self:Refresh()
    local settings = ns.HammerCore.Settings
    if settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

function Preview:Hide()
    if self.window then self.window:Hide() end
    self:Refresh()
    local settings = ns.HammerCore.Settings
    if settings and settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

-- Changing the theme rebuilds the window in the new one.
ns.HammerCore.Skin.Own({ owner = Preview, fields = { "window", "dock", "note", "viewport", "canvas", "frame", "handle",
        "vbar", "hbar", "openWith", "inFront", "onScreen", "ScrollTo", "groups", "scrollX", "scrollY",
        "rangeX", "rangeY", "open", "pinned" }, fresh = { "icons" },
    shown = function() return Preview:IsShown() end,
    hide = function() Preview:Hide() end,
    show = function() Preview:Show() end })

function Preview:Toggle()
    if self:IsShown() then self:Hide() else self:Show() end
end

-- The preview works like the bar: hover a category for its flyout (when the
-- bar opens flyouts on hover), right-click to pin or unpin it, and tooltips
-- and fading follow the bar's own settings.  Clicks never use anything.
local GRACE = 0.3

local function cell(self, i)
    local button = self.icons[i]
    if button then return button end
    local T = ns.HammerCore.Theme
    button = CreateFrame("Button", nil, self.frame, "BackdropTemplate")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.icon = ns.Look.ButtonIcon(button)
    local labels = CreateFrame("Frame", nil, button)
    labels:SetAllPoints()
    labels:SetFrameLevel(button:GetFrameLevel() + 1)
    labels:EnableMouse(false)
    button.marker = labels:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.marker:SetPoint("TOPRIGHT", -2, -1)
    T.Text(button.marker, "accent")
    button:SetScript("OnEnter", function(b) Preview:Enter(b) end)
    button:SetScript("OnLeave", function(b) Preview:Leave(b) end)
    button:SetScript("OnClick", function(b, mouse) Preview:Click(b, mouse) end)
    self.icons[i] = button
    return button
end

local function config() return ns.db.bars[ns.selectedBar] end

function Preview:ShowTooltip(button)
    local bar = config()
    local entry = button.entry
    if not (bar and bar.tooltips and ns.SetEntryTooltip(button, entry)) then return end
    local pole = ns.FishingEquipTarget(entry, ns.selectedBar)
    if pole then GameTooltip:AddLine("Click to equip " .. pole.name .. ". Click again to fish.") end
    if button.flyout then
        local pin = ns.FlyoutPinLabel(bar)
        GameTooltip:AddLine(bar.hoverFlyouts ~= false and ("Hover for other choices. " .. pin .. " keeps them open.")
            or (pin .. " for other choices."))
    end
    GameTooltip:Show()
end

function Preview:Open(group, pinned)
    for index, other in ipairs(self.groups or {}) do
        for _, choice in ipairs(other.choices) do choice:SetShown(index == group) end
    end
    self.open, self.pinned, self.idle = group, pinned and group or nil, 0
end

function Preview:Close()
    for _, other in ipairs(self.groups or {}) do
        for _, choice in ipairs(other.choices) do choice:Hide() end
    end
    self.open, self.pinned = nil, nil
end

function Preview:Enter(button)
    self.hovering = true
    self:ShowTooltip(button)
    local bar = config()
    if button.flyout and bar and bar.hoverFlyouts ~= false and self.pinned ~= button.group then
        self:Open(button.group, false)
    end
    self.idle = 0
    self:ApplyFade()
end

function Preview:Leave(button)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    self.idle = 0
end

function Preview:Click(button, mouse)
    local bar = config()
    if mouse ~= "RightButton" or not button.flyout or not bar or not ns.IsFlyoutPinClick(bar.clickRight ~= false) then return end
    if self.pinned == button.group then self:Close() else self:Open(button.group, true) end
end

local function over(frame) return frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() end

-- A hover flyout stays while the pointer is on its button or its choices.
function Preview:CheckHover(elapsed)
    local group = self.open and self.groups and self.groups[self.open]
    local inside = false
    if group then
        inside = over(group.main)
        for _, choice in ipairs(group.choices) do inside = inside or over(choice) end
    end
    if group and not self.pinned then
        if inside then self.idle = 0
        else
            self.idle = (self.idle or 0) + (elapsed or 0)
            if self.idle >= GRACE then self:Close() end
        end
    end
    self:ApplyFade()
end

-- "Fade until mouseover" previews too: faint until the pointer is over it.
function Preview:ApplyFade()
    local bar = config()
    if not (self.frame and bar) then return end
    local near = self.frame.IsMouseOver and self.frame:IsMouseOver()
    for _, group in ipairs(self.groups or {}) do
        near = near or over(group.main)
        for _, choice in ipairs(group.choices) do near = near or over(choice) end
    end
    local opacity = ns.BarOpacity(bar)
    self.frame:SetAlpha(ns.FadesOnMouseout(bar) and not near and math.min(opacity, ns.FadeAlpha(bar)) or opacity)
end

local function capped()
    local width = UIParent.GetWidth and UIParent:GetWidth() or 0
    local height = UIParent.GetHeight and UIParent:GetHeight() or 0
    if width <= 0 then width = 1920 end
    if height <= 0 then height = 1080 end
    return width * 0.6, height * 0.5
end

function Preview:Refresh()
    if not self:IsShown() then
        for _, button in ipairs(self.icons or {}) do ns.Look.ClearMasque(button) end
        return
    end
    self:RefreshControls()
    local index = ns.selectedBar
    local bar = index and ns.db.bars[index]
    if not (bar and bar.created) then
        for _, button in ipairs(self.icons) do ns.Look.ClearMasque(button) end
        self.note:SetText("Add a bar to preview it.")
        self.frame:Hide()
        self.groups = {}
        self.rangeX, self.rangeY = 0, 0
        self:ScrollTo(0, 0)
        self.viewport:SetSize(WINDOW_MIN_WIDTH - WINDOW_PAD * 2, 80)
        self.window:SetSize(WINDOW_MIN_WIDTH, WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H + 80 + WINDOW_PAD)
        self.dock:Refresh()
        return
    end
    local geometry = ns.BarGeometry
    local groups = ns.PreviewGroups(index)
    local sample = #groups == 0
    if sample then
        for i = 1, 3 do groups[i] = { icons = { geometry.EMPTY_ICON }, entries = {}, sample = true } end
    end
    local openBefore, pinnedBefore = self.open, self.pinned

    local size = bar.size
    local baseX, baseY = ns.BarPosition(index)
    local layout = geometry.layout(bar, #groups, baseX, baseY, groups)
    local limit = ns.FlyoutLimit(bar.alternatives)

    -- Extents cover every flyout's reach, so opening one never resizes the
    -- window; y grows downwards here.
    local left, top, right, bottom = 0, 0, layout.width, layout.height
    local used = 0
    local function place(x, y, texture, entry)
        used = used + 1
        local button = cell(self, used)
        button:SetSize(size, size)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, y)
        ns.Look.StyleButton(button, bar.buttonOutline, index)
        button.icon:SetTexture(texture)
        button.entry, button.flyout, button.group = entry, nil, nil
        button.marker:SetText("")
        button:SetAlpha(1)
        left, right = math.min(left, x), math.max(right, x + size)
        top, bottom = math.min(top, -y), math.max(bottom, -y + size)
        return button
    end
    self.groups = {}
    for i, group in ipairs(groups) do
        local x, y = geometry.offset(layout, i)
        local main = place(x, y, group.icons[1], group.entries[1])
        main:SetAlpha((group.sample or group.empty) and 0.35 or 1)
        main:Show()
        local choices = {}
        local positions = group.flyout and ns.FlyoutPositions(bar, layout, x, y, math.min(#group.entries - 1, limit))
        if positions and #positions > 0 then
            main.flyout, main.group = true, i
            main.marker:SetText("+")
            for k, position in ipairs(positions) do
                local choice = place(x + position.x, y + position.y, group.icons[k + 1], group.entries[k + 1])
                choice.group = i
                choice:Hide()
                choices[k] = choice
            end
        end
        self.groups[i] = { main = main, choices = choices }
    end
    for i = used + 1, #self.icons do
        ns.Look.ClearMasque(self.icons[i])
        self.icons[i]:Hide()
    end
    self.open, self.pinned = nil, nil
    -- A pinned flyout survives a refresh, as on the bar.
    if pinnedBefore and self.groups[pinnedBefore] and #self.groups[pinnedBefore].choices > 0 then
        self:Open(pinnedBefore, true)
    elseif openBefore and self.groups[openBefore] and #self.groups[openBefore].choices > 0 then
        self:Open(openBefore, false)
    end

    local pin = ns.FlyoutPinLabel(bar):lower()
    local hint = bar.hoverFlyouts ~= false and ("hover a + to open its choices, " .. pin .. " to pin")
        or (pin .. " a + to open its choices")
    self.note:SetText(ns.BarLabel(index) .. (sample and "  ·  nothing on it yet" or ("  ·  " .. hint))
        .. (bar.enabled and "" or "  ·  turned off"))

    local showHandle = bar.showHandle and true or false
    self.handle:SetShown(showHandle)
    if showHandle then
        local hx, hy = layout.gripX, layout.gripY
        local h = geometry.HANDLE_SIZE
        self.handle:ClearAllPoints()
        self.handle:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", hx, hy)
        left, right = math.min(left, hx), math.max(right, hx + h)
        top, bottom = math.min(top, -(hy + h)), math.max(bottom, -hy)
    end

    -- The canvas holds everything; the viewport shows as much as fits.
    local contentWidth, contentHeight = right - left, bottom - top
    local canvasWidth = math.max(WINDOW_MIN_WIDTH - WINDOW_PAD * 2, contentWidth + 32)
    local canvasHeight = math.max(80, contentHeight + 32)
    local maxWidth, maxHeight = capped()
    local viewWidth, viewHeight = math.min(canvasWidth, maxWidth), math.min(canvasHeight, maxHeight)
    self.canvas:SetSize(canvasWidth, canvasHeight)
    self.viewport:SetSize(viewWidth, viewHeight)
    self.scrolls = canvasWidth > viewWidth or canvasHeight > viewHeight
    self.rangeX, self.rangeY = canvasWidth - viewWidth, canvasHeight - viewHeight
    self:ScrollTo(self.scrollX, self.scrollY)
    self.frame:SetSize(layout.width, layout.height)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.canvas, "TOPLEFT",
        (canvasWidth - contentWidth) / 2 - left, -((canvasHeight - contentHeight) / 2 - top))
    self.frame:Show()
    self:ApplyFade()
    self.window:SetSize(viewWidth + WINDOW_PAD * 2, WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H + viewHeight + WINDOW_PAD)
    self.dock:Refresh()
end
