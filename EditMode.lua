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
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.BarLabel(overlay.index))
        GameTooltip:AddLine("Drag: move this bar", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Click: edit this bar", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Right-click: menu", 0.85, 0.85, 0.85)
    end
    GameTooltip:Show()
end

local function bindControls(button, overlay)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnEnter", function(self)
        overlay.hover = self
        EditMode:Paint(overlay)
        if not overlay.moving then tooltip(self, overlay) end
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
        overlay.moving = true
        ns.editDragging = overlay.index
        local frame = ns.frames[overlay.index]
        if frame then frame:SetAlpha(0) end
        EditMode:Paint(overlay)
        overlay:StartMoving()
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
    Theme.Surface(overlay, "transparent", "edge")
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
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.icon:SetPoint("TOPLEFT", 1, -1)
    button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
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
    local layout = G.layout(config, count, baseX, baseY)
    overlay.firstX, overlay.firstY = layout.firstX, layout.firstY
    if not overlay.moving then
        overlay:ClearAllPoints()
        overlay:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    end
    overlay:SetSize(layout.width, layout.height)
    overlay.label:SetText(ns.BarLabel(index) .. (sample and "  (empty)" or ""))
    for i = 1, count do
        local button = slot(overlay, i)
        button:SetSize(config.size, config.size)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", overlay, "TOPLEFT", G.offset(layout, i))
        if live then
            button.entry = frame.buttons[i].entry
            button.icon:Hide()
        else
            local group = groups[i]
            button.entry = group and group.entries[1]
            button.icon:SetTexture(group and group.icons[1] or G.EMPTY_ICON)
            button.icon:SetAlpha(sample and 0.35 or 0.6)
            button.icon:Show()
        end
        button:Show()
    end
    for i = count + 1, #overlay.buttons do
        local button = overlay.buttons[i]
        button.entry = nil
        if overlay.hover == button then button:GetScript("OnLeave")(button) end
        button:Hide()
    end
end

function EditMode:Refresh()
    local wanted = self:Wanted()
    self.active = wanted or nil
    for index, config in ipairs(ns.db and ns.db.bars or {}) do
        local overlay = self.overlays[index]
        local show = wanted and config.created and config.enabled
        if show then
            overlay = overlay or create(index)
            place(overlay, index, config)
            self:Paint(overlay)
            overlay:Show()
            if GameTooltip and overlay.hover and not overlay.moving and GameTooltip:IsOwned(overlay.hover) then
                tooltip(overlay.hover, overlay)
            end
        elseif overlay then
            overlay:Hide()
        end
    end
end

-- Core's event frame calls this as combat starts; InCombatLockdown may still
-- read false then, so the overlays go straight away.
function EditMode:CombatStarted()
    for _, overlay in pairs(self.overlays) do overlay:Hide() end
    if self.active then
        self.active = nil
        ns.RefreshHandles()
    end
end
