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
    T.Fill(bar:CreateTexture(nil, "BACKGROUND"), "header"):SetAllPoints()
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
    local flyouts = windowSwitch(controls, "Show flyouts", "Draw each category's other choices, the way they open on the bar.")
    flyouts:SetPoint("TOPLEFT", controls, "TOP", 0, -40)
    flyouts:SetScript("OnClick", function()
        ns.db.previewFlyouts = ns.db.previewFlyouts == false
        Preview:Refresh()
    end)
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
    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel", function(self, delta)
        local sideways = IsShiftKeyDown and IsShiftKeyDown()
        if sideways and self.SetHorizontalScroll then
            local range = self:GetHorizontalScrollRange() or 0
            self:SetHorizontalScroll(math.max(0, math.min(range, (self:GetHorizontalScroll() or 0) - delta * 40)))
        else
            local range = self:GetVerticalScrollRange() or 0
            self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40)))
        end
    end)
    local frame = CreateFrame("Frame", nil, canvas)
    frame:EnableMouse(false)
    local handle = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    T.Surface(handle, "raised", "edge")
    handle:SetBackdropColor(ns.Look.Unpack("handleGold"))
    handle:SetBackdropBorderColor(ns.Look.Unpack("handleEdge"))
    handle:SetSize(ns.BarGeometry.HANDLE_SIZE, ns.BarGeometry.HANDLE_SIZE)

    self.window, self.note, self.viewport, self.canvas, self.frame, self.handle = win, note, viewport, canvas, frame, handle
    self.openWith, self.inFront, self.onScreen, self.flyouts = openWith, inFront, onScreen, flyouts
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
    self.flyouts:SetChecked(ns.db.previewFlyouts ~= false)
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
    local settings = ns.HammerCore.Settings
    if settings and settings.RefreshHeaderAction then settings:RefreshHeaderAction() end
end

function Preview:Toggle()
    if self:IsShown() then self:Hide() else self:Show() end
end

-- One square per button, laid out exactly as the bar lays them out.
local function square(self, i)
    local square = self.icons[i]
    if square then return square end
    local T = ns.HammerCore.Theme
    square = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
    T.Surface(square, "field", "edge")
    square.icon = square:CreateTexture(nil, "ARTWORK")
    square.icon:SetPoint("TOPLEFT", 1, -1)
    square.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    square.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    square.marker = square:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    square.marker:SetPoint("TOPRIGHT", -2, -1)
    T.Text(square.marker, "accent")
    self.icons[i] = square
    return square
end

local function capped()
    local width = UIParent.GetWidth and UIParent:GetWidth() or 0
    local height = UIParent.GetHeight and UIParent:GetHeight() or 0
    if width <= 0 then width = 1920 end
    if height <= 0 then height = 1080 end
    return width * 0.6, height * 0.5
end

function Preview:Refresh()
    if not self:IsShown() then return end
    self:RefreshControls()
    local index = ns.selectedBar
    local config = index and ns.db.bars[index]
    if not (config and config.created) then
        self.note:SetText("Add a bar to preview it.")
        self.frame:Hide()
        self.viewport:SetSize(WINDOW_MIN_WIDTH - WINDOW_PAD * 2, 80)
        self.window:SetSize(WINDOW_MIN_WIDTH, WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H + 80 + WINDOW_PAD)
        self.dock:Refresh()
        return
    end
    local geometry = ns.BarGeometry
    local groups = ns.PreviewGroups(index)
    local sample = #groups == 0
    if sample then
        for i = 1, 3 do groups[i] = { icons = { geometry.EMPTY_ICON }, sample = true } end
    end

    local size, step = config.size, config.size + geometry.GAP
    local baseX, baseY = ns.BarPosition(index)
    local layout = geometry.layout(config, #groups, 0, 0)
    local side = ns.FlyoutSide(config, geometry.layout(config, #groups, baseX, baseY))
    local showFlyouts = ns.db.previewFlyouts ~= false
    local limit = config.alternatives or 4
    local dx = ({ LEFT = -1, RIGHT = 1 })[side] or 0
    local dy = ({ UP = 1, DOWN = -1 })[side] or 0

    -- Extents in the frame's own units, y growing downwards.
    local left, top, right, bottom = 0, 0, layout.width, layout.height
    local used = 0
    local function place(x, y, texture, alpha, marker)
        used = used + 1
        local cell = square(self, used)
        cell:SetSize(size, size)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, y)
        cell.icon:SetTexture(texture)
        cell:SetAlpha(alpha)
        cell.marker:SetText(marker or "")
        cell:Show()
        left, right = math.min(left, x), math.max(right, x + size)
        top, bottom = math.min(top, -y), math.max(bottom, -y + size)
    end
    for i, group in ipairs(groups) do
        local x, y = geometry.offset(layout, i)
        local choices = #group.icons - 1
        local alpha = group.sample and 0.35 or (group.category and choices < 0 and 0.35 or 1)
        place(x, y, group.icons[1], alpha, group.category and choices > 0 and "+" or nil)
        if showFlyouts and group.category then
            for k = 1, math.min(choices, limit) do
                place(x + dx * k * step, y + dy * k * step, group.icons[k + 1], 0.6)
            end
        end
    end
    for i = used + 1, #self.icons do self.icons[i]:Hide() end
    local flyoutCount = used - #groups
    self.note:SetText(ns.BarLabel(index) .. (sample and "  ·  nothing on it yet" or "")
        .. (config.enabled and "" or "  ·  turned off"))

    local width, height = layout.width, layout.height
    local showHandle = config.showHandle and true or false
    self.handle:SetShown(showHandle)
    if showHandle then
        local hx, hy = geometry.grip(config, width, height, layout.firstX, layout.firstY)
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
    if self.scrolls then
        self.note:SetText(self.note:GetText() .. "  ·  scroll to see it all, Shift-scroll sideways")
    end
    self.frame:SetSize(width, height)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.canvas, "TOPLEFT",
        (canvasWidth - contentWidth) / 2 - left, -((canvasHeight - contentHeight) / 2 - top))
    self.frame:Show()
    self.flyoutCells = flyoutCount
    self.window:SetSize(viewWidth + WINDOW_PAD * 2, WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H + viewHeight + WINDOW_PAD)
    self.dock:Refresh()
end
