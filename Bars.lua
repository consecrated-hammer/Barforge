local _, ns = ...
local Theme = ns.HammerCore.Theme
local Look = ns.Look
local GAP, HANDLE_GAP, HANDLE_SIZE = 4, 2, 10
local EMPTY_ICON = 134400
ns.maxButtonSpacing = 20
ns.defaultFadeOpacity = 18

-- Pixels between this bar's buttons, and between its flyout choices.
function ns.ButtonSpacing(config)
    local value = math.floor(tonumber(config and config.spacing) or GAP)
    return math.max(0, math.min(ns.maxButtonSpacing, value))
end

-- How visible a faded bar stays, from 0 to 1.
function ns.FadeAlpha(config)
    local value = tonumber(config and config.fadeOpacity) or ns.defaultFadeOpacity
    return math.max(0, math.min(100, value)) / 100
end

function ns.BarOpacity(config)
    return math.max(5, math.min(100, tonumber(config.opacity) or 100)) / 100
end

function ns.SwipeOpacity(config)
    local value = tonumber(config.swipeOpacity)
    if value then return math.max(0, math.min(100, value)) / 100 end
    return 0.8
end

function ns.CountTextSize(config)
    local _, defaultSize
    if NumberFontNormalSmall then _, defaultSize = NumberFontNormalSmall:GetFont() end
    return math.max(8, math.min(24, tonumber(config.countTextSize) or defaultSize or 10))
end

-- A category or subgroup can lay every choice out on the bar as its own
-- button instead of a flyout. Keyed by the button's key, per bar.
function ns.ShowsEveryItem(index, key)
    local expanded = ns.db.bars[index].expanded
    return type(expanded) == "table" and expanded[key] == true
end

function ns.SetShowsEveryItem(index, key, on)
    local bar = ns.db.bars[index]
    if type(bar.expanded) ~= "table" then bar.expanded = {} end
    bar.expanded[key] = on or nil
    ns.Refresh()
end

-- The first choice plus as many alternatives as the flyout would offer.
local function everyItem(index, entries)
    local limit = 1 + ns.FlyoutLimit(ns.db.bars[index].alternatives)
    local list = {}
    for i = 1, math.min(#entries, limit) do list[i] = entries[i] end
    return list
end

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

-- Saved bars without a preset keep their existing conditional behavior.
function ns.VisibilityMode(bar)
    if bar.enabled == false then return "NEVER" end
    if bar.visibilityMode == "ALWAYS" or bar.visibilityMode == "MOUSEOVER"
        or bar.visibilityMode == "RULES" then return bar.visibilityMode end
    for _, option in ipairs(ns.visibilityOptions) do
        if option.show[bar[option.key]] then return "RULES" end
    end
    return bar.mouseover and "MOUSEOVER" or "ALWAYS"
end

function ns.FadesOnMouseout(bar)
    local mode = ns.VisibilityMode(bar)
    return mode == "MOUSEOVER" or (mode == "RULES" and bar.mouseover)
end

function ns.VisibilityDriver(bar)
    local visibility = ns.VisibilityMode(bar)
    if visibility == "NEVER" then return "hide" end
    local clauses = {}
    if bar.vehicle then clauses[#clauses + 1] = "[vehicleui] hide" end
    if bar.petBattle and (not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) then
        clauses[#clauses + 1] = "[petbattle] hide"
    end
    local matchAny = bar.match == "ANY"
    local mode, action = matchAny and "show" or "hide", matchAny and " show" or " hide"
    local filtered = false
    for _, option in ipairs(ns.visibilityOptions) do
        local clause = visibility == "RULES" and option[mode][bar[option.key]]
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
    local mode = ns.VisibilityMode(bar)
    for _, option in ipairs(ns.visibilityOptions) do
        local phrase = mode == "RULES" and option.phrases[bar[option.key]]
        if phrase then rules[#rules + 1] = phrase end
    end
    local when
    if mode == "NEVER" then
        when = "This bar is hidden."
    elseif #rules == 0 then
        when = "Shows any time it has something to use."
    else
        when = "Shows when " .. table.concat(rules, bar.match == "ANY" and " or " or " and ") .. "."
    end
    local extras = {}
    local retail = not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
    if bar.vehicle and bar.petBattle and retail then extras[#extras + 1] = "Hides in vehicles and pet battles."
    elseif bar.vehicle then extras[#extras + 1] = "Hides in vehicles."
    elseif bar.petBattle and retail then extras[#extras + 1] = "Hides in pet battles." end
    if ns.FadesOnMouseout(bar) then extras[#extras + 1] = "Stays faint until you mouse over it." end
    return when, table.concat(extras, " ")
end

-- The restricted handlers change only visibility. Item assignments are built
-- outside combat, so the same click continues to use the same item in combat.
-- Hover opens a category's flyout with a short autohide, which covers the gap
-- to the flyout and closes it once the pointer has left both. Pinning the
-- flyout keeps it open without the timer. Both run in combat.
local FLYOUT_GRACE = 0.35
ns.FLYOUT_GRACE = FLYOUT_GRACE

local shiftOnly = "IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown()"
local function isShiftOnly()
    return IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown()
end

function ns.FlyoutPinLabel(bar)
    return bar.clickRight ~= false and "Shift-right-click" or "Right-click"
end

function ns.IsFlyoutPinClick(rightClickUsesEntry)
    return not rightClickUsesEntry or isShiftOnly()
end

local TOGGLE_ALTERNATIVES = [=[
    if button == "RightButton" then
        local key = self:GetAttribute("barforgeFlyout")
        if control:GetAttribute("barforgeUseRight") and not (key and ]=] .. shiftOnly .. [=[) then return end
        local open = control:GetAttribute("barforgeOpen")
        local previous = open and control:GetFrameRef(open)
        local wasPinned = previous and previous:IsShown() and control:GetAttribute("barforgePinned") == open
        if previous then previous:UnregisterAutoHide(); previous:Hide() end
        control:SetAttribute("barforgeOpen", nil)
        control:SetAttribute("barforgePinned", nil)
        if key and not (key == open and wasPinned) then
            local panel = control:GetFrameRef(key)
            if panel then
                panel:UnregisterAutoHide()
                panel:Show()
                control:SetAttribute("barforgeOpen", key)
                control:SetAttribute("barforgePinned", key)
            end
        end
    end
]=]

local HOVER_ALTERNATIVES = [=[
    if not control:GetAttribute("barforgeHover") then return end
    local key = self:GetAttribute("barforgeFlyout")
    if not key then return end
    local open = control:GetAttribute("barforgeOpen")
    local previous = open and control:GetFrameRef(open)
    if open == key and previous and previous:IsShown() then
        if control:GetAttribute("barforgePinned") ~= key then
            previous:RegisterAutoHide(]=] .. FLYOUT_GRACE .. [=[)
            previous:AddToAutoHide(self)
        end
        return
    end
    if previous then previous:UnregisterAutoHide(); previous:Hide() end
    control:SetAttribute("barforgePinned", nil)
    local panel = control:GetFrameRef(key)
    if panel then
        panel:Show()
        panel:RegisterAutoHide(]=] .. FLYOUT_GRACE .. [=[)
        panel:AddToAutoHide(self)
        control:SetAttribute("barforgeOpen", key)
    end
]=]

function ns.TooltipAnchor(owner, preferred)
    preferred = preferred or "ANCHOR_RIGHT"
    local left, right = owner:GetLeft(), owner:GetRight()
    local screenLeft, screenRight = UIParent:GetLeft(), UIParent:GetRight()
    if not (left and right and screenLeft and screenRight and screenRight > screenLeft) then return preferred end
    local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local leftRoom, rightRoom = left * scale - screenLeft, screenRight - right * scale
    local reserve = 280
    if preferred == "ANCHOR_RIGHT" and rightRoom < reserve and leftRoom > rightRoom then
        return "ANCHOR_LEFT"
    end
    if preferred == "ANCHOR_LEFT" and leftRoom < reserve and rightRoom > leftRoom then
        return "ANCHOR_RIGHT"
    end
    return preferred
end

function ns.SetEntryTooltip(owner, entry, anchor)
    if not (entry and GameTooltip) then return false end
    GameTooltip:SetOwner(owner, ns.TooltipAnchor(owner, anchor))
    if entry.kind == "spell" then
        GameTooltip:SetSpellByID(entry.id)
    elseif entry.kind == "outfit" then
        GameTooltip:SetText(entry.name or "Transmog outfit")
    elseif entry.kind == "toy" and GameTooltip.SetToyByItemID then
        GameTooltip:SetToyByItemID(entry.id)
    else
        GameTooltip:SetItemByID(entry.id)
    end
    return true
end

local function tooltip(button)
    local bar = ns.db.bars[button.barIndex]
    if not (bar and bar.tooltips and ns.SetEntryTooltip(button, button.entry, button.tooltipAnchor)) then return end
    if button.fishingPole then
        GameTooltip:AddLine("Click to equip " .. button.fishingPole.name .. ". Click again to fish.")
    end
    if button:GetAttribute("barforgeFlyout") then
        local pin = ns.FlyoutPinLabel(bar)
        GameTooltip:AddLine(bar.hoverFlyouts ~= false and ("Hover for other choices. " .. pin .. " keeps them open.")
            or (pin .. " for other choices."))
    end
    GameTooltip:Show()
end

local function usesEntry(button, key, down)
    if down then return false end
    if key == "LeftButton" then
        return button.useLeft and not (button.shiftDrag and (button.dragPress or isShiftOnly()))
    end
    return key == "RightButton" and button.useRight
        and not (button:GetAttribute("barforgeFlyout") and isShiftOnly())
end

local function selectForDrag(button, key, index)
    return key == "LeftButton" and isShiftOnly() and ns.EditMode:SelectForDrag(button, index) or false
end

local function releaseDragPress(button)
    if not button.dragPress or not C_Timer then return end
    -- OnClick can follow OnMouseUp. Keep the press marked until that
    -- dispatch finishes, including when the cursor was released off-bar.
    C_Timer.After(0, function() button.dragPress = nil end)
end

local function createButton(parent, index, owner)
    local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate,BackdropTemplate")
    button.barIndex = index
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:HookScript("OnMouseDown", function(self, key)
        if key == "LeftButton" then self.dragPress = selectForDrag(self, key, index) end
    end)
    button:HookScript("OnMouseUp", function(self, key)
        if key ~= "LeftButton" then return end
        ns.EditMode:FinishQuickDrag(self)
        releaseDragPress(self)
    end)
    button:SetScript("OnDragStart", function(self) ns.EditMode:StartQuickDrag(self) end)
    button:SetScript("OnDragStop", function(self)
        ns.EditMode:FinishQuickDrag(self)
        releaseDragPress(self)
    end)
    button:HookScript("OnHide", function(self)
        ns.EditMode:FinishQuickDrag(self, true)
        self.dragPress = nil
    end)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.icon = Look.ButtonIcon(button)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button.cooldown:EnableMouse(false)
    button.cooldown:HookScript("OnCooldownDone", function()
        if button.cooldownGrey then
            button.cooldownGrey = nil
            button.icon:SetDesaturated(button.noItems)
        end
    end)
    local labels = CreateFrame("Frame", nil, button)
    labels:SetAllPoints(button.icon)
    labels:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
    labels:EnableMouse(false)
    button.count = labels:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    button.count:SetPoint("BOTTOMRIGHT", -2, 2)
    button.marker = labels:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.marker:SetPoint("TOPRIGHT", -2, -1)
    Theme.Text(button.marker, "accent")
    button:SetScript("OnEnter", tooltip)
    button:HookScript("PreClick", function(self, key, down)
        -- A press that began with Shift stays a move gesture if Shift is
        -- released before the mouse button.
        if key == "LeftButton" and self.dragPress and not isShiftOnly() and not ns.InCombat() then
            self.restoreLeftAction = self:GetAttribute("type1")
            self:SetAttribute("type1", "")
        end
        if self.entry and not self.fishingPole and not self.mountID and usesEntry(self, key, down) then
            ns.BeginUse(self.category, self.entry, index)
        end
    end)
    button:HookScript("PostClick", function(self, key, down)
        if self.restoreLeftAction then
            self:SetAttribute("type1", self.restoreLeftAction)
            self.restoreLeftAction = nil
        end
        local use = usesEntry(self, key, down)
        if key == "LeftButton" and not down then self.dragPress = nil end
        if not self.mountID or ns.InCombat() or not use then return end
        ns.BeginUse(self.category, self.entry, index)
        C_MountJournal.SummonByID(self.mountID)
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

local activeOutfit, outfitChangedAt
-- The outfit API reports the active outfit, but does not expose a cooldown query.
local OUTFIT_COOLDOWN = 3

function ns.UpdateOutfitCooldown()
    local outfits = C_TransmogOutfitInfo
    if not (outfits and outfits.GetActiveOutfitID) then return end
    local id = ns.Plain(outfits.GetActiveOutfitID())
    if type(id) ~= "number" or id < 0 or id == activeOutfit then return end
    local changed = activeOutfit ~= nil
    activeOutfit = id
    if changed then
        outfitChangedAt = GetTime()
        ns.UpdateButtonDetails()
    end
end

local function updateDetails(button)
    local entry = button.entry
    if not entry then return end
    local isItem = not entry.kind or entry.kind == "item"
    local count = isItem and (ns.ItemCount(entry.id) or entry.count or 0)
    button.count:SetText(count or "")
    local start, duration, enabled, rate, onGCD
    button.noItems, button.cooldownGrey = count == 0, nil
    if isItem or entry.kind == "toy" then
        start, duration, enabled = ns.ItemCooldown(entry.id)
    elseif entry.kind == "outfit" then
        if outfitChangedAt and GetTime() < outfitChangedAt + OUTFIT_COOLDOWN then
            start, duration = outfitChangedAt, OUTFIT_COOLDOWN
        end
    elseif entry.kind == "spell" and not button.mountID then
        local hidden
        start, duration, enabled, rate, hidden, onGCD = ns.SpellCooldown(entry.id)
        if hidden then
            button.icon:SetDesaturated(count == 0)
            if C_Spell and C_Spell.GetSpellCooldownDuration and button.cooldown.SetCooldownFromDurationObject then
                local object = C_Spell.GetSpellCooldownDuration(entry.id)
                if object then
                    button.cooldown:SetCooldownFromDurationObject(object)
                else
                    button.cooldown:SetCooldown(0, 0)
                end
            end
            -- On clients without an opaque setter, an existing sweep expires on its own.
            return
        end
    end
    local cooling = start and duration and start > 0 and duration > 0 and enabled ~= 0 and enabled ~= false
    local config = ns.db.bars[button.barIndex]
    if cooling and config.desaturateCooldown then
        if entry.kind == "spell" and onGCD == nil then
            local gcdStart, gcdDuration = ns.SpellCooldown(61304)
            onGCD = start == gcdStart and duration == gcdDuration
        end
        button.cooldownGrey = not onGCD
    end
    button.icon:SetDesaturated(button.noItems or button.cooldownGrey or false)
    if cooling then
        button.cooldown:SetCooldown(start, duration, rate or 1)
    else
        button.cooldown:SetCooldown(0, 0)
    end
end

local function setEntry(button, entry, size, category)
    local previous, cooldown = button.entry, button.cooldown
    button.entry, button.category = entry, category
    button.fishingPole = ns.FishingEquipTarget(entry, button.barIndex)
    button:SetSize(size, size)
    local bar = ns.db.bars[button.barIndex]
    Look.StyleButton(button, entry and bar.buttonOutline, button.barIndex)
    button.count:SetShown(bar.showItemCounts ~= false)
    if button.count.GetFont and button.count.SetFont then
        local font, _, flags = button.count:GetFont()
        if font then button.count:SetFont(font, ns.CountTextSize(bar), flags) end
    end
    if cooldown.SetHideCountdownNumbers then cooldown:SetHideCountdownNumbers(bar.showCooldownNumbers == false) end
    if cooldown.SetSwipeColor then cooldown:SetSwipeColor(0, 0, 0, ns.SwipeOpacity(bar)) end
    if cooldown ~= button.cooldown or not (previous and entry and previous.kind == entry.kind and previous.id == entry.id) then
        button.cooldown:SetCooldown(0, 0)
    end
    local action = button.fishingPole or entry
    local kind = action and (action.kind or "item")
    button.mountID = kind == "spell" and ns.JournalMountID(action) or nil
    if button.mountID then kind = nil end
    button.useLeft, button.useRight = bar.clickLeft ~= false, bar.clickRight ~= false
    for suffix = 1, 2 do
        local enabled = suffix == 1 and button.useLeft or suffix == 2 and button.useRight
        button:SetAttribute("type" .. suffix, enabled and kind or nil)
        button:SetAttribute("item" .. suffix, enabled and kind == "item" and ("item:" .. action.id) or nil)
        button:SetAttribute("toy" .. suffix, enabled and kind == "toy" and entry.id or nil)
        button:SetAttribute("spell" .. suffix, enabled and kind == "spell" and entry.id or nil)
        -- Save the stable outfit ID; the secure action expects its current slot number.
        button:SetAttribute("outfit-index" .. suffix, enabled and kind == "outfit" and entry.outfitIndex or nil)
        button:SetAttribute("action" .. suffix, enabled and kind == "outfit" and "change" or nil)
    end
    button.shiftDrag = bar.shiftDrag ~= false
    button:SetAttribute("shift-type1", button.shiftDrag and "" or nil)
    button:SetAttribute("shift-type2", nil)
    button:SetAttribute("barforgeFlyout", nil)
    button.marker:SetText("")
    button.icon:SetTexture(entry and (entry.icon or EMPTY_ICON))
    if entry then updateDetails(button) end
    button:SetShown(entry ~= nil)
end

-- Where the handle sits: START keeps it at the first icon, on the side
-- away from growth; the rest are sides and corners of the whole bar.
ns.handlePositions = { "START", "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
ns.handlePositionLabels = { "Start of bar", "Top", "Bottom", "Left", "Right", "Top left", "Top right", "Bottom left", "Bottom right" }

-- The handle's bottom-left corner relative to the bar's top-left corner.
local function gripOffset(config, width, height, firstX, firstY)
    local size, h, g = config.size, HANDLE_SIZE, HANDLE_GAP
    local position = config.handle or "START"
    local inset = (size - h) / 2
    local top, bottom, middle = g, -height - g - h, -height / 2 - h / 2
    if position == "TOP" then return (width - h) / 2, top end
    if position == "BOTTOM" then return (width - h) / 2, bottom end
    if position == "LEFT" then return -g - h, middle end
    if position == "RIGHT" then return width + g, middle end
    if position == "TOPLEFT" then return inset, top end
    if position == "TOPRIGHT" then return width - size + inset, top end
    if position == "BOTTOMLEFT" then return inset, bottom end
    if position == "BOTTOMRIGHT" then return width - size + inset, bottom end
    return firstX + inset, firstY + (config.direction == "UP" and -(size + h + g) or g)
end

local function barShape(config, count)
    local direction, size = config.direction, config.size
    local horizontal = direction == "RIGHT" or direction == "LEFT"
    local gap = ns.ButtonSpacing(config)
    local length = math.max(1, count) * (size + gap) - gap
    local width, height = horizontal and length or size, horizontal and size or length
    local firstX = direction == "LEFT" and width - size or 0
    local firstY = direction == "UP" and size - height or 0
    return width, height, firstX, firstY, horizontal
end

-- Positions are saved at the first icon, even when the bar grows backwards
-- or the handle sits elsewhere.
local function gripPosition(grip)
    local cx, cy = UIParent:GetCenter()
    local left, bottom = grip:GetLeft(), grip:GetBottom()
    if not (cx and cy and left and bottom) then return nil end
    local frame = ns.frames[grip.index]
    local layout = frame.layout
    return left - cx - layout.gripX + layout.firstX, bottom - cy - layout.gripY + layout.firstY
end

local vectors = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

local function barLayout(config, count, anchorX, anchorY, groups)
    local direction, size = config.direction, config.size
    local width, height, firstX, firstY, horizontal = barShape(config, count)
    local step = size + ns.ButtonSpacing(config)
    local offsets
    if groups and #groups > 0 and count > 0 then
        local grow = vectors[direction] or vectors.DOWN
        local row = vectors[config.flyout] or grow
        local parallel = grow[1] * row[1] + grow[2] * row[2]
        local cursor, left, right, top, bottom = 0, 0, 0, 0, 0
        offsets = {}
        -- Reserve the full span of a row along the bar's axis. Perpendicular
        -- rows only use one slot on that axis.
        for i = 1, count do
            local extra = (groups[i].rowCount or 1) - 1
            if not offsets[i] then
                local start = cursor
                if i > 1 and parallel == -1 then start = start + extra end
                for j = 0, extra do
                    local ox = (start * grow[1] + j * row[1]) * step
                    local oy = (start * grow[2] + j * row[2]) * step
                    offsets[i + j] = { x = ox, y = oy }
                    left, right = math.min(left, ox), math.max(right, ox)
                    bottom, top = math.min(bottom, oy), math.max(top, oy)
                end
                cursor = start + (parallel == 1 and extra or 0) + 1
            end
        end
        width, height, firstX, firstY = right - left + size, top - bottom + size, -left, -top
    end
    local x, y = anchorX - firstX, anchorY - firstY
    local gripX, gripY = gripOffset(config, width, height, firstX, firstY)
    if offsets and (not config.handle or config.handle == "START") then
        for _, offset in ipairs(offsets) do
            local bx, by = firstX + offset.x, firstY + offset.y
            if gripX < bx + size and gripX + HANDLE_SIZE > bx
                and gripY < by and gripY + HANDLE_SIZE > by - size then
                local above = gripY >= firstY
                gripY = above and -height - HANDLE_GAP - HANDLE_SIZE or HANDLE_GAP
                break
            end
        end
    end
    local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if halfW > 0 and halfH > 0 then
        -- Keep the bar and its handle on screen together.
        x = math.max(-halfW - math.min(0, gripX), math.min(halfW - math.max(width, gripX + HANDLE_SIZE), x))
        y = math.min(halfH - math.max(0, gripY + HANDLE_SIZE), math.max(-halfH + math.max(height, -gripY), y))
    end
    return {
        gripX = gripX, gripY = gripY,
        x = x, y = y, width = width, height = height, firstX = firstX, firstY = firstY,
        horizontal = horizontal, offsets = offsets,
        stepX = horizontal and (direction == "LEFT" and -step or step) or 0,
        stepY = horizontal and 0 or (direction == "UP" and step or -step),
    }
end

local function buttonOffset(layout, index)
    local offset = layout.offsets and layout.offsets[index]
    if offset then return layout.firstX + offset.x, layout.firstY + offset.y end
    return layout.firstX + (index - 1) * layout.stepX, layout.firstY + (index - 1) * layout.stepY
end

-- Shared with the settings preview window (Preview.lua).
ns.BarGeometry = { layout = barLayout, offset = buttonOffset, grip = gripOffset, shape = barShape,
    HANDLE_SIZE = HANDLE_SIZE, EMPTY_ICON = EMPTY_ICON }

-- The drag preview is a plain frame of textures. It never takes the mouse and
-- never touches the protected bar, so it can follow the handle at any time.
local preview
local function ensurePreview()
    if preview then return preview end
    preview = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    preview:SetFrameStrata("HIGH")
    preview:EnableMouse(false)
    preview:Hide()
    Theme.Surface(preview, "transparent", "edge", "flat")
    preview.icons = {}
    ns.dragPreview = preview
    return preview
end

local function drawGhost(view, index, barIndex, config, layout, icon, alpha)
    local button = view.icons[index]
    if not icon then
        if button then
            Look.ClearMasque(button)
            button:Hide()
        end
        return
    end
    if not button then
        button = Look.GhostButton(view)
        view.icons[index] = button
    end
    button:SetSize(config.size, config.size)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", view, "TOPLEFT", buttonOffset(layout, index))
    Look.StyleButton(button, config.buttonOutline, barIndex)
    button.icon:SetTexture(icon)
    button:SetAlpha(alpha)
    button:Show()
end

function ns.UpdateDragPreview(index)
    local frame, config = ns.frames[index], ns.db.bars[index]
    if not (frame and config) then return end
    local x, y = gripPosition(frame.grip)
    if not x then return end
    local count = frame.used or 0
    local layout = barLayout(config, count, x, y, frame.groups)
    local view = ensurePreview()
    view:ClearAllPoints()
    view:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    view:SetSize(layout.width, layout.height)
    view:SetBackdropColor(Look.Unpack("ghost"))
    view:SetBackdropBorderColor(Look.Unpack("barforge"))
    for i = 1, math.max(1, count, #view.icons) do
        local button = i <= count and frame.buttons[i]
        local icon = i <= math.max(1, count) and (button and button.icon:GetTexture() or EMPTY_ICON)
        drawGhost(view, i, index, config, layout, icon, count > 0 and 0.85 or 0.35)
    end
    view.index, view.x, view.y = index, layout.x, layout.y
    view:Show()
end

function ns.HideDragPreview()
    if preview then
        for _, button in ipairs(preview.icons) do Look.ClearMasque(button) end
        preview:Hide()
    end
end

-- The settings preview, as in Salve and Buffsmith: while settings are open
-- and the preview is on, the bar being edited is drawn where it sits, with
-- its own icons in bar order, even when its visibility rules hide it.  When
-- the live bar is already showing, only the outline is drawn on top so the
-- icons don't appear twice.  Like the drag preview it is plain textures.
local settingsPreview
local function previewIcons(index)
    local icons = {}
    local groups = ns.PreviewGroups(index)
    for _, group in ipairs(groups) do
        icons[#icons + 1] = group.icons[1]
    end
    return icons, groups
end

function ns.PreviewOn() return ns.previewOn == true end

function ns.SetPreview(on)
    ns.previewOn = on and true or nil
    ns.RefreshPreview()
end

function ns.RefreshPreview()
    if ns.Preview then ns.Preview:Refresh() end
    local editing
    if ns.EditMode then
        local was = ns.EditMode:IsActive()
        ns.EditMode:Refresh()
        editing = ns.EditMode:IsActive()
        if was ~= editing then ns.RefreshHandles() end
    end
    local index = ns.selectedBar
    local config = index and ns.db.bars[index]
    local settings = ns.HammerCore.Settings
    local open = settings and settings.IsShown and settings:IsShown()
    -- Edit mode already draws every bar where it sits.
    if editing or not (ns.previewOn and open and config and config.created) then
        if settingsPreview then
            for _, button in ipairs(settingsPreview.icons) do Look.ClearMasque(button) end
            settingsPreview:Hide()
        end
        return
    end
    if not settingsPreview then
        settingsPreview = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        settingsPreview:SetFrameStrata("FULLSCREEN")
        settingsPreview:EnableMouse(false)
        Theme.Surface(settingsPreview, "transparent", "edge", "flat")
        settingsPreview.icons = {}
        settingsPreview.label = settingsPreview:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        settingsPreview.label:SetPoint("BOTTOMLEFT", settingsPreview, "TOPLEFT", 0, 4)
        ns.settingsPreview = settingsPreview
    end
    local view, frame = settingsPreview, ns.frames[index]
    local icons, groups = previewIcons(index)
    local sample = #icons == 0
    if sample then
        icons, groups = { EMPTY_ICON, EMPTY_ICON, EMPTY_ICON }, nil
    end
    local live = frame and frame:IsShown() and (frame.used or 0) > 0
    local baseX, baseY = ns.BarPosition(index)
    local layout = live and frame.layout or barLayout(config, #icons, baseX, baseY, groups)
    view:ClearAllPoints()
    view:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    view:SetSize(layout.width, layout.height)
    if live then view:SetBackdropColor(0, 0, 0, 0) else view:SetBackdropColor(Look.Unpack("ghost")) end
    view:SetBackdropBorderColor(Look.Unpack("barforge"))
    view.label:SetText(ns.BarLabel(index) .. (sample and "  (empty)" or ""))
    for i = 1, math.max(#icons, #view.icons) do
        drawGhost(view, i, index, config, layout, not live and icons[i], sample and 0.35 or 0.9)
    end
    view.index, view.live = index, live
    view:Show()
end

local function updateBarAlpha(frame)
    local config = ns.db.bars[frame.index]
    if frame.grip.moving or ns.editDragging == frame.index then
        frame:SetAlpha(0)
        return
    end
    local editing = ns.EditMode and ns.EditMode:IsActive()
    local alpha = editing and 1 or ns.BarOpacity(config)
    if not editing and ns.FadesOnMouseout(config) then
        local open = frame:GetAttribute("barforgeOpen")
        local flyout = open and frame.flyouts[open]
        if not (frame:IsMouseOver() or (flyout and flyout:IsShown() and flyout:IsMouseOver())) then
            alpha = math.min(alpha, ns.FadeAlpha(config))
        end
    end
    frame:SetAlpha(alpha)
end

-- Edit mode's overlays take over moving, so the handles step aside.
local function updateHandle(frame)
    local editing = ns.EditMode and ns.EditMode:IsActive()
    frame.grip:SetShown(frame.active and not editing and ns.db.bars[frame.index].showHandle
        and (frame.used == 0 or frame:IsShown()))
end

function ns.RefreshHandles()
    for _, frame in pairs(ns.frames) do
        updateHandle(frame)
        updateBarAlpha(frame)
    end
end

-- One saved order per bar mixes categories ("category:food") and manual
-- entries ("item:123"). Anything not yet ordered keeps the default order:
-- categories in catalogue order, then entries in the order they were added.
function ns.SortByBarOrder(index, list, keyOf)
    local order, rank = ns.db.bars[index].order, {}
    for position, key in ipairs(type(order) == "table" and order or {}) do rank[key] = position end
    local base = {}
    for position, item in ipairs(list) do base[item] = position end
    table.sort(list, function(a, b)
        local ra, rb = rank[keyOf(a)], rank[keyOf(b)]
        if ra and rb then return ra < rb end
        if ra or rb then return ra ~= nil end
        return base[a] < base[b]
    end)
    return list
end

-- Every button this bar can show, in order, whether or not it has
-- something in the bags right now.
function ns.BarButtons(index)
    local bar, list = ns.db.bars[index], {}
    for _, category in ipairs(ns.categories) do
        if bar.categories[category.key] then
            list[#list + 1] = { key = "category:" .. category.key, category = category }
        end
    end
    local flyouts = {}
    for _, entry in ipairs(bar.entries) do
        local id = entry.flyout
        if id and bar.manualFlyouts[id] then
            if not flyouts[id] then flyouts[id] = {} end
            local members = flyouts[id]
            members[#members + 1] = entry
        else
            list[#list + 1] = { key = ns.EntryKey(entry), entry = entry }
        end
    end
    for id = 1, ns.maxManualFlyouts do
        if bar.manualFlyouts[id] then
            list[#list + 1] = { key = "group:" .. id, manualFlyout = id, members = flyouts[id] or {} }
        end
    end
    return ns.SortByBarOrder(index, list, function(item) return item.key end)
end

-- Moves one button earlier (-1) or later (1), saving the whole order.
function ns.MoveBarButton(index, key, offset)
    local list = ns.BarButtons(index)
    for position, item in ipairs(list) do
        local target = list[position + offset]
        if item.key == key and target then
            list[position], list[position + offset] = target, item
            local order = {}
            for i, button in ipairs(list) do order[i] = button.key end
            ns.db.bars[index].order = order
            ns.Refresh()
            return true
        end
    end
    return false
end

-- Barforge's part of the minimap menu, as in Salve: the drag handle toggle.
function ns.MenuItems()
    return { { text = ns.IsLocked() and "Show drag handles" or "Hide drag handles",
        func = function()
            ns.SetLocked(not ns.IsLocked())
            ns.HammerCore.Print(ns.IsLocked() and "drag handles hidden"
                or "drag handles shown - grab the small gold square by each bar")
        end } }
end

-- Ticks categories on and off for one bar; the menu reopens after each tick.
function ns.OpenCategoryMenu(index, anchor)
    local menu = { { text = "Categories on " .. ns.BarLabel(index), title = true } }
    for _, category in ipairs(ns.categories) do
        local on = ns.BarHasCategory(index, category.key)
        local count = #((ns.currentInventory and ns.currentInventory[category.key]) or {})
        menu[#menu + 1] = { text = category.label .. (count > 0 and ("  (" .. count .. ")") or ""), checked = on,
            func = function()
                ns.SetBarCategory(index, category.key, not on)
                ns.OpenCategoryMenu(index, anchor)
            end }
    end
    menu[#menu + 1] = { separator = true }
    menu[#menu + 1] = { text = "Done", func = function() end }
    return ns.HammerCore.Menu:Open(menu, anchor, 220)
end

-- The handle's right-click menu: this bar's actions, then the minimap menu.
function ns.BarMenuItems(index, anchor)
    local items = {
        { text = ns.BarLabel(index), title = true },
        { text = "Edit this bar", func = function() ns.OpenBar(index) end },
        { text = "Categories on this bar", func = function() ns.OpenCategoryMenu(index, anchor) end },
        { text = "Reset position", func = function() ns.ResetPosition(index) end },
        { text = "Hide this handle", func = function()
            ns.SetLocked(true, index)
            ns.HammerCore.Print(ns.BarLabel(index) .. ": drag handle hidden. Show it again in Layout.")
        end },
        { separator = true },
    }
    for _, item in ipairs(ns.HammerCore.Minimap:MenuItems()) do items[#items + 1] = item end
    return items
end

local function createBar(index)
    local frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    frame:Hide()
    frame.index = index
    frame.buttons, frame.flyouts = {}, {}

    -- Independent of the protected bar, so a drag can safely finish if combat
    -- starts mid-move. The handle previews the position until you drop it.
    local grip = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    grip:Hide()
    grip:SetSize(HANDLE_SIZE, HANDLE_SIZE)
    grip:SetMovable(true)
    grip:SetClampedToScreen(true)
    grip:RegisterForDrag("LeftButton")
    grip:RegisterForClicks("RightButtonUp")
    Theme.Surface(grip, "raised", "edge", "flat")
    grip:SetBackdropColor(Look.Unpack("handleGold"))
    grip:SetBackdropBorderColor(Look.Unpack("handleEdge"))
    grip.index = index
    grip:SetScript("OnClick", function(self)
        if ns.db.bars[index].handleRightClick == "SETTINGS" then return ns.OpenBar(index) end
        ns.HammerCore.Menu:Open(ns.BarMenuItems(index, self), self)
    end)
    grip:SetScript("OnEnter", function(self)
        self:SetBackdropColor(Look.Unpack("handleGoldHover"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, ns.TooltipAnchor(self))
        GameTooltip:SetText(ns.BarLabel(index))
        GameTooltip:AddLine("Drag: move this bar", 0.85, 0.85, 0.85)
        GameTooltip:AddLine(ns.db.bars[index].handleRightClick == "SETTINGS" and "Right-click: edit this bar"
            or "Right-click: menu", 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        self:SetBackdropColor(Look.Unpack("handleGold"))
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    local function followDrag() ns.UpdateDragPreview(index) end
    local function endDrag(self)
        self:StopMovingOrSizing()
        self.moving = nil
        self:SetScript("OnUpdate", nil)
        ns.HideDragPreview()
        updateBarAlpha(frame)
    end
    grip:HookScript("OnMouseDown", function(self, key)
        if key == "LeftButton" then self.dragPress = selectForDrag(self, key, index) end
    end)
    grip:HookScript("OnMouseUp", function(self, key)
        if key == "LeftButton" then ns.EditMode:FinishQuickDrag(self) end
    end)
    grip:SetScript("OnDragStart", function(self)
        if self.dragPress then return ns.EditMode:StartQuickDrag(self) end
        if ns.InCombat() or ns.IsLocked(index) then return end
        self.moving = true
        self:StartMoving()
        updateBarAlpha(frame)
        self:SetScript("OnUpdate", followDrag)
        followDrag()
    end)
    grip:SetScript("OnDragStop", function(self)
        if self.dragPress then
            self.dragPress = nil
            return ns.EditMode:FinishQuickDrag(self)
        end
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
        ns.EditMode:FinishQuickDrag(self, true)
        if self.moving then endDrag(self) end
    end)
    frame.grip = grip

    grip.cancelDrag = endDrag
    frame:HookScript("OnShow", updateHandle)
    frame:HookScript("OnHide", updateHandle)

    local probe = CreateFrame("Frame", nil, frame)
    probe:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.08 then return end
        self.elapsed = 0
        updateBarAlpha(frame)
    end)
    probe:Hide()
    frame.probe = probe
    ns.frames[index] = frame
    return frame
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

-- Which way flyouts open: the bar's setting, or for Automatic the side of
-- the screen with more room.
local opposite = { LEFT = "RIGHT", RIGHT = "LEFT", UP = "DOWN", DOWN = "UP" }

local function flyoutSide(config, layout)
    local side = config.flyout
    if vectors[side] then return side end
    if layout.horizontal then return layout.y - layout.height / 2 > 0 and "DOWN" or "UP" end
    return layout.x + layout.width / 2 > 0 and "LEFT" or "RIGHT"
end

function ns.FlyoutLimit(value)
    return math.max(1, math.min(ns.maxFlyoutChoices, math.floor(tonumber(value) or 4)))
end

-- How many rows to share a flyout's choices between.
function ns.FlyoutRows(value)
    return math.max(1, math.min(ns.maxFlyoutRows, math.floor(tonumber(value) or 1)))
end

-- Lay out the first lane away from the button and wrap across the remaining
-- screen space. The live flyout and the preview use the same coordinates.
function ns.FlyoutPositions(config, layout, x, y, count)
    local positions = {}
    if count <= 0 then return positions end
    local step, halfW, halfH = config.size + ns.ButtonSpacing(config), UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    x, y = layout.x + x, layout.y + y
    local room = { LEFT = halfW + x, RIGHT = halfW - x - config.size,
        UP = halfH - y, DOWN = halfH + y - config.size }
    for side, pixels in pairs(room) do room[side] = math.max(0, math.floor(pixels / step)) end

    local preferred = flyoutSide(config, layout)
    local horizontal = vectors[preferred][1] ~= 0
    local side, cross, capacity = preferred, nil, 0
    for _, candidate in ipairs({ preferred, opposite[preferred], horizontal and "UP" or "RIGHT",
        horizontal and "DOWN" or "LEFT" }) do
        local a, b = "LEFT", "RIGHT"
        if vectors[candidate][1] ~= 0 then a, b = "DOWN", "UP" end
        local slots = room[candidate] * (1 + room[a] + room[b])
        if slots > capacity then
            side, cross, capacity = candidate, room[a] > room[b] and a or b, slots
        end
        if capacity >= count then break end
    end
    if capacity == 0 then return positions end

    local dx, dy = unpack(vectors[side])
    local cx, cy = unpack(vectors[cross])
    -- Split evenly between the rows asked for, with longer rows if there isn't
    -- room beside them and more rows if there isn't room along them.
    local shown, lanes = math.min(count, capacity), 1 + room[cross] + room[opposite[cross]]
    local length = math.min(room[side], math.ceil(shown / math.min(ns.FlyoutRows(config.flyoutRows), lanes)))
    for index = 0, shown - 1 do
        local forward = index % length + 1
        local lane = math.floor(index / length)
        if lane > room[cross] then lane = room[cross] - lane end
        positions[#positions + 1] = { x = (dx * forward + cx * lane) * step,
            y = (dy * forward + cy * lane) * step }
    end
    return positions, side
end

local function buttonEntries(index, button)
    if button.category then
        local key = button.category.key
        local list = ns.currentInventory and ns.currentInventory[key] or {}
        return ns.CategoryEntries(index, key, list)
    end
    local entries = {}
    local hideMissing = ns.db.bars[index].hideMissing ~= false
    for _, stored in ipairs(button.members or { button.entry }) do
        local entry = ns.CustomEntry(stored)
        if entry and (not hideMissing or ns.EntryAvailable(entry)) then entries[#entries + 1] = entry end
    end
    return entries
end

-- The main icon first, then its flyout choices. Empty buttons get a
-- placeholder when we're showing where a bar would sit.
function ns.PreviewGroups(index)
    local groups = {}
    for _, button in ipairs(ns.BarButtons(index)) do
        local icons, entries = {}, buttonEntries(index, button)
        if #entries > 0 and ns.ShowsEveryItem(index, button.key) then
            local row = everyItem(index, entries)
            for i, entry in ipairs(row) do
                groups[#groups + 1] = { icons = { entry.icon or EMPTY_ICON }, entries = { entry }, flyout = false, rowCount = i == 1 and #row or nil }
            end
        else
            for _, entry in ipairs(entries) do icons[#icons + 1] = entry.icon or EMPTY_ICON end
            if #icons == 0 then icons[1] = button.category and Look.categoryIcons[button.category.key] or EMPTY_ICON end
            groups[#groups + 1] = { icons = icons, entries = entries,
                flyout = button.category ~= nil or button.manualFlyout ~= nil, empty = #entries == 0 }
        end
    end
    return groups
end

local function placeFlyout(frame, button, config, layout, x, y, group, oldOpen)
    local key = button.flyoutKey
    local entries = group.entries
    local panel = frame.flyouts[key]
    local size = config.size
    local positions, side = ns.FlyoutPositions(config, layout, x, y, math.min(#entries - 1, ns.FlyoutLimit(config.alternatives)))
    if #positions == 0 then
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
    local left, right, top, bottom = math.huge, -math.huge, -math.huge, math.huge
    for _, position in ipairs(positions) do
        left, right = math.min(left, position.x), math.max(right, position.x + size)
        top, bottom = math.max(top, position.y), math.min(bottom, position.y - size)
    end
    local strata = frame:GetFrameStrata()
    panel:SetFrameStrata(strata)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", button, "TOPLEFT", left, top)
    panel:SetSize(right - left, top - bottom)
    for i = 1, math.max(#positions, #panel.buttons) do
        local option = panel.buttons[i]
        if not option then
            option = createButton(panel, frame.index)
            panel.buttons[i] = option
        end
        local position = positions[i]
        option:SetFrameStrata(strata)
        setEntry(option, position and entries[i + 1] or nil, size, group.category)
        if position then
            option:ClearAllPoints()
            option:SetPoint("TOPLEFT", panel, "TOPLEFT", position.x - left, position.y - top)
        end
    end
    button:SetAttribute("barforgeFlyout", key)
    button:SetAttribute("shift-type2", "") -- Pin the flyout without also using its primary action.
    button.marker:SetText("+")
    panel:SetShown(key == oldOpen)
    if key == oldOpen then
        frame:SetAttribute("barforgeOpen", key)
        frame:SetAttribute("barforgePinned", key)
    end
    return side
end

local function renderBar(index, config, groups)
    local frame = ns.frames[index]
    local active = ns.db.enabled and config.created and config.enabled
    if not frame and not active then return end
    frame = frame or createBar(index)

    local size = config.size
    -- Only a pinned flyout survives a rebuild; a hover flyout closes.
    local pinned = frame:GetAttribute("barforgePinned")
    local oldOpen = pinned and frame.flyouts[pinned] and frame.flyouts[pinned]:IsShown() and pinned or nil
    frame:SetAttribute("barforgeOpen", nil)
    frame:SetAttribute("barforgePinned", nil)
    frame:SetAttribute("barforgeHover", config.hoverFlyouts ~= false)
    frame:SetAttribute("barforgeUseRight", config.clickRight ~= false)
    for _, panel in pairs(frame.flyouts) do panel:Hide() end

    local used = active and #groups or 0
    frame.used, frame.active = used, active
    if frame.grip.moving and (not active or ns.IsLocked(index)) then frame.grip:cancelDrag() end
    local baseX, baseY = ns.BarPosition(index)
    local layout = barLayout(config, used, baseX, baseY, groups)
    frame.layout, frame.groups = layout, groups
    local strata = ns.BarStrata(config)
    frame:SetFrameStrata(strata)
    frame.grip:SetFrameStrata(strata)
    frame:SetSize(layout.width, layout.height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "CENTER", layout.x, layout.y)
    if not frame.grip.moving then
        frame.grip:ClearAllPoints()
        frame.grip:SetPoint("BOTTOMLEFT", UIParent, "CENTER", layout.x + layout.gripX, layout.y + layout.gripY)
    end
    local usedFlyouts = {}
    for i = 1, math.max(used, #frame.buttons) do
        local group = i <= used and groups[i]
        local button = frame.buttons[i]
        if not button then
            button = createButton(frame, index, frame)
            frame.buttons[i] = button
        end
        button:SetFrameStrata(strata)
        setEntry(button, group and group.entries[1] or nil, size, group and group.category)
        local x, y = buttonOffset(layout, i)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
        local side
        button.flyoutKey = nil
        if group and group.key then
            button.flyoutKey = group.key
            side = placeFlyout(frame, button, config, layout, x, y, group, oldOpen)
            if side then usedFlyouts[group.key] = true end
        end
        button.tooltipAnchor = side == "RIGHT" and "ANCHOR_LEFT" or nil
    end
    for key, panel in pairs(frame.flyouts) do
        if not usedFlyouts[key] then
            for _, button in ipairs(panel.buttons) do Look.ClearMasque(button) end
        end
    end

    local driver = used > 0 and ns.VisibilityDriver(config) or "hide"
    if driver ~= frame.driver then
        frame.driver = driver
        if RegisterStateDriver then RegisterStateDriver(frame, "visibility", driver)
        else frame:SetShown(driver ~= "hide") end
    end
    updateHandle(frame)
    frame.probe:SetShown(ns.FadesOnMouseout(config))
    updateBarAlpha(frame)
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
    if ns.EditMode.quick and ns.EditMode.quick.overlay.moving then
        ns.pendingRefresh = true
        return
    end
    ns.pendingRefresh = nil
    if ns.db.enabled then
        ns.currentInventory = ns.ScanInventory()
        for _, category in ipairs(ns.categories) do
            ns.PrioritizeChoice(category.key, ns.currentInventory[category.key])
        end
    end
    for index, bar in ipairs(ns.db.bars) do
        local groups = {}
        if ns.db.enabled and bar.created and bar.enabled then
            for _, button in ipairs(ns.BarButtons(index)) do
                local entries = buttonEntries(index, button)
                local category = button.category and button.category.key
                if #entries > 0 and ns.ShowsEveryItem(index, button.key) then
                    local row = everyItem(index, entries)
                    for i, entry in ipairs(row) do
                        groups[#groups + 1] = { entries = { entry }, category = category,
                            rowCount = i == 1 and #row or nil }
                    end
                elseif #entries > 0 then
                    groups[#groups + 1] = { entries = entries, category = category,
                        key = category or (button.manualFlyout and button.key) }
                end
            end
        end
        renderBar(index, bar, groups)
    end
    ns.RefreshPreview()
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
