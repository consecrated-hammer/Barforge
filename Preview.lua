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

    local viewport = CreateFrame("Frame", nil, win)
    viewport:SetPoint("TOPLEFT", WINDOW_PAD, -(WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H))
    T.Fill(viewport:CreateTexture(nil, "BACKGROUND"), "rail"):SetAllPoints()
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local frame = CreateFrame("Frame", nil, viewport)
    frame:EnableMouse(false)
    local handle = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    T.Surface(handle, "raised", "edge")
    handle:SetBackdropColor(ns.Look.Unpack("handleGold"))
    handle:SetBackdropBorderColor(ns.Look.Unpack("handleEdge"))
    handle:SetSize(ns.BarGeometry.HANDLE_SIZE, ns.BarGeometry.HANDLE_SIZE)

    self.window, self.note, self.viewport, self.frame, self.handle = win, note, viewport, frame, handle
    self.openWith, self.inFront, self.onScreen = openWith, inFront, onScreen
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
    local buttons = ns.BarButtons(index)
    local icons = ns.PreviewIcons(index)
    local sample = #icons == 0
    if sample then icons = { geometry.EMPTY_ICON, geometry.EMPTY_ICON, geometry.EMPTY_ICON } end
    self.note:SetText(ns.BarLabel(index) .. (sample and "  ·  nothing on it yet" or "")
        .. (config.enabled and "" or "  ·  turned off"))

    local layout = geometry.layout(config, #icons, 0, 0)
    local size = config.size
    for i = 1, math.max(#icons, #self.icons) do
        local cell = icons[i] and square(self, i) or self.icons[i]
        if icons[i] then
            cell:SetSize(size, size)
            cell:ClearAllPoints()
            local x, y = geometry.offset(layout, i)
            cell:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, y)
            cell.icon:SetTexture(icons[i])
            cell.icon:SetAlpha(sample and 0.35 or 1)
            local button = buttons[i]
            local list = button and button.category and ns.currentInventory and ns.currentInventory[button.category.key]
            cell.marker:SetText(list and #list > 1 and "+" or "")
            cell:Show()
        else
            cell:Hide()
        end
    end

    -- The bar, plus its handle when shown, measured from the bar's corner.
    local width, height = layout.width, layout.height
    local left, top, right, bottom = 0, 0, width, height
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
    local contentWidth, contentHeight = right - left, bottom - top
    local innerWidth = math.max(WINDOW_MIN_WIDTH - WINDOW_PAD * 2, contentWidth + 32)
    local innerHeight = math.max(80, contentHeight + 32)
    self.viewport:SetSize(innerWidth, innerHeight)
    self.frame:SetSize(width, height)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.viewport, "TOPLEFT",
        (innerWidth - contentWidth) / 2 - left, -((innerHeight - contentHeight) / 2 - top))
    self.frame:Show()
    self.window:SetSize(innerWidth + WINDOW_PAD * 2, WINDOW_HEADER + WINDOW_CONTROLS + NOTE_H + innerHeight + WINDOW_PAD)
    self.dock:Refresh()
end
