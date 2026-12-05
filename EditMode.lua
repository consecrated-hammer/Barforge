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

local function tooltip(overlay)
    if not GameTooltip then return end
    GameTooltip:SetOwner(overlay, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.BarLabel(overlay.index))
    GameTooltip:AddLine("Drag: move this bar", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Click: edit this bar", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Right-click: menu", 0.85, 0.85, 0.85)
    GameTooltip:Show()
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
    overlay:RegisterForDrag("LeftButton")
    overlay:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Theme.Surface(overlay, "transparent", "edge")
    overlay.icons = {}
    overlay.label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    overlay.label:SetPoint("BOTTOMLEFT", overlay, "TOPLEFT", 0, 3)
    overlay:SetScript("OnEnter", function(self)
        self.hover = true
        EditMode:Paint(self)
        tooltip(self)
    end)
    overlay:SetScript("OnLeave", function(self)
        self.hover = nil
        EditMode:Paint(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    overlay:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            return ns.HammerCore.Menu:Open(ns.BarMenuItems(self.index, self), self)
        end
        ns.OpenBar(self.index)
    end)
    overlay:SetScript("OnDragStart", function(self)
        if ns.InCombat() then return end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        self.moving = true
        ns.editDragging = self.index
        local frame = ns.frames[self.index]
        if frame then frame:SetAlpha(0) end
        EditMode:Paint(self)
        self:StartMoving()
    end)
    overlay:SetScript("OnDragStop", function(self) EditMode:Drop(self) end)
    overlay:SetScript("OnHide", function(self)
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

local function place(overlay, index, config)
    local G = ns.BarGeometry
    local frame = ns.frames[index]
    local live = frame and frame:IsShown() and (frame.used or 0) > 0
    local icons = live and {} or ns.PreviewIcons(index)
    local sample = not live and #icons == 0
    if sample then icons = { G.EMPTY_ICON } end
    local count = live and frame.used or #icons
    local baseX, baseY = ns.BarPosition(index)
    local layout = G.layout(config, count, baseX, baseY)
    overlay.firstX, overlay.firstY = layout.firstX, layout.firstY
    if not overlay.moving then
        overlay:ClearAllPoints()
        overlay:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    end
    overlay:SetSize(layout.width, layout.height)
    overlay.label:SetText(ns.BarLabel(index) .. (sample and "  (empty)" or ""))
    -- A bar its rules hide right now is drawn from its icons, faintly.
    for i = 1, math.max(#icons, #overlay.icons) do
        local texture = overlay.icons[i]
        if not texture then
            texture = overlay:CreateTexture(nil, "ARTWORK")
            texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            overlay.icons[i] = texture
        end
        if icons[i] then
            texture:SetTexture(icons[i])
            texture:SetAlpha(sample and 0.35 or 0.6)
            texture:SetSize(config.size - 2, config.size - 2)
            texture:ClearAllPoints()
            local offsetX, offsetY = G.offset(layout, i)
            texture:SetPoint("TOPLEFT", overlay, "TOPLEFT", offsetX + 1, offsetY - 1)
            texture:Show()
        else
            texture:Hide()
        end
    end
    overlay.live = live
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
