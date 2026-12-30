local _, ns = ...
local Theme = ns.HammerCore.Theme
local Look = ns.Look

-- Edit mode: while settings are open, every bar gets a tinted overlay you can
-- drag from anywhere, handle or not.  The overlays are plain frames on
-- UIParent, never the protected bar, and they sit over the bar so a click
-- moves or edits it instead of using an item.  They stand down in combat.
local EditMode = { overlays = {} }
ns.EditMode = EditMode

local function settingsOpen()
    local settings = ns.HammerCore.Settings
    return settings and settings.IsShown and settings:IsShown() or false
end

function EditMode:Wanted()
    return ns.db and ns.db.enabled and ns.db.editWithSettings ~= false and settingsOpen() and not ns.InCombat()
end

function EditMode:IsActive() return self.active == true end

local function screenBounds(frame)
    if not (frame and frame:IsShown()) then return end
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    if not (left and bottom) then return end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local cx, cy = UIParent:GetCenter()
    return { left = left * scale - cx, right = (left + frame:GetWidth()) * scale - cx,
        bottom = bottom * scale - cy, top = (bottom + frame:GetHeight()) * scale - cy }
end

function EditMode:NewBarPosition(bar)
    local window = screenBounds(ns.HammerCore.Settings.window)
    if not window then return end
    local obstacles = { window }
    local preview = screenBounds(ns.Preview and ns.Preview.window)
    if preview then obstacles[#obstacles + 1] = preview end
    for index, frame in pairs(ns.frames) do
        local bounds = screenBounds(self.overlays[index]) or screenBounds(frame)
        if bounds then obstacles[#obstacles + 1] = bounds end
    end

    local gap, size = 12, bar.size
    local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    local xMin, xMax = -halfW + gap, halfW - gap - size
    local yMin, yMax = -halfH + gap + size, halfH - gap
    if xMin > xMax or yMin > yMax then return end
    local wantedX = math.min(xMax, window.right + gap)
    local wantedY = math.min(yMax, math.max(yMin, (window.top + window.bottom + size) / 2))
    local columns, rows = { wantedX, xMin, xMax }, { wantedY, yMin, yMax }
    for _, bounds in ipairs(obstacles) do
        columns[#columns + 1] = bounds.right + gap
        columns[#columns + 1] = bounds.left - size - gap
        rows[#rows + 1] = bounds.top + size + gap
        rows[#rows + 1] = bounds.bottom - gap
    end

    local x, y, best = wantedX, wantedY, math.huge
    for _, column in ipairs(columns) do
        for _, row in ipairs(rows) do
            local distance = (column - wantedX)^2 + (row - wantedY)^2
            if distance < best and column >= xMin and column <= xMax and row >= yMin and row <= yMax then
                local free = true
                for _, bounds in ipairs(obstacles) do
                    if column < bounds.right + gap and column + size > bounds.left - gap
                        and row > bounds.bottom - gap and row - size < bounds.top + gap then
                        free = false
                        break
                    end
                end
                if free then x, y, best = column, row, distance end
            end
        end
    end
    return x, y
end

-- Saved positions are the first icon's spot, so undo barLayout's offset.
local function droppedPosition(overlay)
    local cx, cy = UIParent:GetCenter()
    local left, top = overlay:GetLeft(), overlay:GetTop()
    if not (cx and cy and left and top) then return nil end
    return math.floor(left - cx + overlay.firstX + 0.5), math.floor(top - cy + overlay.firstY + 0.5)
end

local function tooltip(button, overlay)
    if not GameTooltip then return end
    if not (ns.db.bars[overlay.index].tooltips and ns.SetEntryTooltip(button, button.entry)) then
        GameTooltip:SetOwner(button, ns.TooltipAnchor(button))
        GameTooltip:SetText(ns.BarLabel(overlay.index))
        GameTooltip:AddLine("Drag: move this bar", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Click: edit this bar", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Right-click: menu", 0.85, 0.85, 0.85)
    end
    GameTooltip:Show()
end

-- Hovering a live icon opens its real flyout, as hovering the bar does
-- outside edit mode, when the bar opens flyouts on hover. It closes a
-- moment after the pointer leaves both the icon and the flyout. A flyout
-- that was already pinned open is left alone.
local CLOSE_DELAY = 0.2
local watcher = CreateFrame("Frame")
watcher:Hide()

function EditMode:CloseFlyout()
    local open = self.flyout
    self.flyout = nil
    watcher:Hide()
    if open and not ns.InCombat() then open.panel:Hide() end
end

function EditMode:OpenFlyout(button, overlay)
    self:CloseFlyout()
    if overlay.moving or ns.InCombat() or not button.live then return end
    local frame, config = ns.frames[overlay.index], ns.db.bars[overlay.index]
    if not frame or config.hoverFlyouts == false then return end
    local live = frame.buttons[button.slotIndex]
    local key = live and live:GetAttribute("barforgeFlyout")
    local panel = key and frame.flyouts[key]
    if not panel or panel:IsShown() then return end
    panel:Show()
    self.flyout = { panel = panel, button = button, away = 0 }
    watcher:Show()
end

watcher:SetScript("OnUpdate", function(_, elapsed)
    local open = EditMode.flyout
    if not open then return watcher:Hide() end
    if ns.InCombat() then return EditMode:CloseFlyout() end
    if open.button:IsMouseOver() or open.panel:IsMouseOver() then
        open.away = 0
    else
        open.away = open.away + (elapsed or 0)
        if open.away >= CLOSE_DELAY then EditMode:CloseFlyout() end
    end
end)
EditMode.flyoutWatcher = watcher

local function startMoving(overlay)
    EditMode:CloseFlyout()
    overlay.moving = true
    ns.editDragging = overlay.index
    local frame = ns.frames[overlay.index]
    if frame then frame:SetAlpha(0) end
    EditMode:Paint(overlay)
    overlay:StartMoving()
end

local function bindControls(button, overlay)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnEnter", function(self)
        overlay.hover = self
        EditMode:Paint(overlay)
        if not overlay.moving then tooltip(self, overlay) end
        if self ~= overlay then EditMode:OpenFlyout(self, overlay) end
    end)
    button:SetScript("OnLeave", function(self)
        if overlay.hover == self then overlay.hover = nil end
        EditMode:Paint(overlay)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", function(self, mouse)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        if mouse == "RightButton" then
            return ns.HammerCore.Menu:Open(ns.BarMenuItems(overlay.index, overlay), overlay)
        end
        ns.OpenBar(overlay.index)
    end)
    button:SetScript("OnDragStart", function(self)
        if ns.InCombat() then return end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        startMoving(overlay)
    end)
    button:SetScript("OnDragStop", function() EditMode:Drop(overlay) end)
end

local function create(index)
    local overlay = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    overlay:Hide()
    overlay.index = index
    -- Above the bars and their flyouts (HIGH), below the settings window.
    overlay:SetFrameStrata("HIGH")
    overlay:SetFrameLevel(100)
    overlay:SetMovable(true)
    overlay:SetClampedToScreen(true)
    bindControls(overlay, overlay)
    Theme.Surface(overlay, "transparent", "edge", "flat")
    overlay.buttons = {}
    overlay.label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    overlay.label:SetPoint("BOTTOMLEFT", overlay, "TOPLEFT", 0, 3)
    overlay:SetScript("OnHide", function(self)
        if GameTooltip and self.hover and GameTooltip:IsOwned(self.hover) then GameTooltip:Hide() end
        self.hover = nil
        if self.moving then EditMode:Drop(self, true) end
    end)
    EditMode.overlays[index] = overlay
    return overlay
end

function EditMode:Drop(overlay, cancel)
    if not overlay.moving then return end
    overlay:StopMovingOrSizing()
    overlay.moving = nil
    ns.editDragging = nil
    local x, y = droppedPosition(overlay)
    if x and not cancel then
        local config = ns.db.bars[overlay.index]
        config.x, config.y = x, y
    end
    ns.Refresh()
end

function EditMode:Paint(overlay)
    local selected = overlay.index == ns.selectedBar
    local fill = { Look.Unpack("ghost") }
    fill[4] = (overlay.hover or overlay.moving) and 0.32 or selected and 0.24 or 0.16
    overlay:SetBackdropColor(unpack(fill))
    local edge = { Look.Unpack((overlay.hover or overlay.moving) and "barforgeHover" or "barforge") }
    edge[4] = (selected or overlay.hover or overlay.moving) and 1 or 0.6
    overlay:SetBackdropBorderColor(unpack(edge))
    overlay.label:SetTextColor(unpack(edge))
end

local function slot(overlay, index)
    local button = overlay.buttons[index]
    if button then return button end
    button = CreateFrame("Button", nil, overlay)
    button:SetFrameLevel(overlay:GetFrameLevel() + 1)
    button.art = Look.GhostButton(button)
    button.art:SetAllPoints()
    bindControls(button, overlay)
    overlay.buttons[index] = button
    return button
end

local function place(overlay, index, config)
    local G = ns.BarGeometry
    local frame = ns.frames[index]
    local live = frame and frame:IsShown() and (frame.used or 0) > 0
    local groups = not live and ns.PreviewGroups(index)
    local sample = groups and #groups == 0
    local count = live and frame.used or math.max(1, #groups)
    local baseX, baseY = ns.BarPosition(index)
    local layout = live and frame.layout or G.layout(config, count, baseX, baseY, groups)
    overlay.firstX, overlay.firstY = layout.firstX, layout.firstY
    if not overlay.moving then
        overlay:ClearAllPoints()
        overlay:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    end
    overlay:SetSize(layout.width, layout.height)
    overlay.label:SetText(ns.BarLabel(index) .. (sample and "  (empty)" or ""))
    for i = 1, count do
        local button = slot(overlay, i)
        button.live, button.slotIndex = live, i
        button:SetSize(config.size, config.size)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", overlay, "TOPLEFT", G.offset(layout, i))
        if live then
            button.entry = frame.buttons[i].entry
            Look.ClearMasque(button.art)
            button.art:Hide()
        else
            local group = groups[i]
            button.entry = group and group.entries[1]
            Look.StyleButton(button.art, config.buttonOutline, index)
            button.art.icon:SetTexture(group and group.icons[1] or G.EMPTY_ICON)
            button.art:SetAlpha(sample and 0.35 or 0.6)
            button.art:Show()
        end
        button:Show()
    end
    for i = count + 1, #overlay.buttons do
        local button = overlay.buttons[i]
        button.entry = nil
        Look.ClearMasque(button.art)
        if overlay.hover == button then button:GetScript("OnLeave")(button) end
        button:Hide()
    end
end

function EditMode:SelectForDrag(source, index)
    local frame = ns.frames[index]
    if self:IsActive() or ns.InCombat() or not frame or not frame:IsShown()
        or ns.db.bars[index].shiftDrag == false then return false end
    if self.quick then self:FinishQuickDrag(self.quick.source, true) end
    local overlay = self.overlays[index] or create(index)
    overlay:SetFrameStrata(frame:GetFrameStrata())
    overlay:EnableMouse(false)
    place(overlay, index, ns.db.bars[index])
    for _, button in ipairs(overlay.buttons) do button:EnableMouse(false) end
    overlay.hover = source
    self.quick = { source = source, overlay = overlay }
    self:Paint(overlay)
    overlay:Show()
    return true
end

function EditMode:StartQuickDrag(source)
    local quick = self.quick
    if not quick or quick.source ~= source or ns.InCombat() then return end
    if GameTooltip and GameTooltip:IsOwned(source) then GameTooltip:Hide() end
    local frame = ns.frames[quick.overlay.index]
    local key = frame:GetAttribute("barforgeOpen")
    local panel = key and frame.flyouts[key]
    if panel and panel:IsShown() then panel:UnregisterAutoHide() end
    startMoving(quick.overlay)
end

function EditMode:FinishQuickDrag(source, cancel)
    local quick = self.quick
    if not quick or quick.source ~= source then return end
    self.quick = nil
    local overlay = quick.overlay
    self:Drop(overlay, cancel)
    if not self:IsActive() then overlay:Hide() end
end

function EditMode:Refresh()
    local wanted = self:Wanted()
    self.active = wanted or nil
    if wanted and self.quick then self:FinishQuickDrag(self.quick.source, true) end
    for index, config in ipairs(ns.db and ns.db.bars or {}) do
        local overlay = self.overlays[index]
        local show = wanted and config.created and config.enabled
        if show then
            overlay = overlay or create(index)
            overlay:SetFrameStrata("HIGH")
            overlay:EnableMouse(true)
            place(overlay, index, config)
            for _, button in ipairs(overlay.buttons) do button:EnableMouse(true) end
            self:Paint(overlay)
            overlay:Show()
            if GameTooltip and overlay.hover and not overlay.moving and GameTooltip:IsOwned(overlay.hover) then
                tooltip(overlay.hover, overlay)
            end
        elseif overlay and (not self.quick or self.quick.overlay ~= overlay) then
            overlay:Hide()
        end
    end
    if not wanted then self:CloseFlyout() end
end

-- Core's event frame calls this as combat starts; InCombatLockdown may still
-- read false then, so the overlays go straight away.
function EditMode:CombatStarted()
    if self.quick then self:FinishQuickDrag(self.quick.source, true) end
    self:CloseFlyout()
    for _, overlay in pairs(self.overlays) do overlay:Hide() end
    if self.active then
        self.active = nil
        ns.RefreshHandles()
    end
end
