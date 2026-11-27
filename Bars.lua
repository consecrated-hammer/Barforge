local _, ns = ...
local Theme = ns.HammerCore.Theme
local GAP, HANDLE_GAP = 4, 2
local EMPTY_ICON = 134400

ns.frames = {}

ns.visibilityOptions = {
    { key = "combat", label = "Combat", values = { "ANY", "IN", "OUT" },
        labels = { "Any time", "In combat", "Out of combat" }, hide = { IN = "nocombat", OUT = "combat" }, show = { IN = "combat", OUT = "nocombat" } },
    { key = "target", label = "Target", values = { "ANY", "TARGET", "ENEMY", "FRIEND", "NONE" },
        labels = { "Any target", "Has a target", "Enemy target", "Friendly target", "No target" },
        hide = { TARGET = "@target,noexists", ENEMY = "@target,noharm",
            FRIEND = "@target,nohelp", NONE = "@target,exists" },
        show = { TARGET = "@target,exists", ENEMY = "@target,harm", FRIEND = "@target,help", NONE = "@target,noexists" } },
    { key = "group", label = "Group", values = { "ANY", "SOLO", "GROUP", "PARTY", "RAID" },
        labels = { "Any group", "Solo", "Grouped", "Party", "Raid" },
        hide = { SOLO = "group", GROUP = "nogroup", PARTY = "nogroup:party", RAID = "nogroup:raid" },
        show = { SOLO = "nogroup", GROUP = "group", PARTY = "group:party", RAID = "group:raid" } },
    { key = "mount", label = "Mounted", values = { "ANY", "ON", "OFF" },
        labels = { "Either", "While mounted", "While dismounted" }, hide = { ON = "nomounted", OFF = "mounted" },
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

-- The restricted handler changes only visibility. Item assignments are built
-- outside combat, so the same click continues to use the same item in combat.
local TOGGLE_ALTERNATIVES = [=[
    if button == "RightButton" then
        local key = self:GetAttribute("sundryFlyout")
        local open = control:GetAttribute("sundryOpen")
        local previous = open and control:GetFrameRef(open)
        if previous then previous:Hide() end
        control:SetAttribute("sundryOpen", nil)
        if key and key ~= open then
            local panel = control:GetFrameRef(key)
            if panel then panel:Show(); control:SetAttribute("sundryOpen", key) end
        end
    end
]=]

local function tooltip(button)
    local entry = button.entry
    if not entry or not ns.db.tooltips or not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if entry.kind == "spell" then
        GameTooltip:SetSpellByID(entry.id)
    elseif entry.kind == "toy" and GameTooltip.SetToyByItemID then
        GameTooltip:SetToyByItemID(entry.id)
    else
        GameTooltip:SetItemByID(entry.id)
    end
    if button:GetAttribute("sundryFlyout") then
        GameTooltip:AddLine("Right-click for other choices.")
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
    if owner then SecureHandlerWrapScript(button, "OnClick", owner, TOGGLE_ALTERNATIVES) end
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
    Theme.Text(title, "accent")
    grip.title = title
    grip:SetScript("OnDragStart", function(self)
        if ns.InCombat() then return end
        self.moving = true
        self:StartMoving()
    end)
    grip:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving = nil
        local x, y = UIParent:GetCenter()
        local left, bottom = self:GetLeft(), self:GetBottom()
        if x and y and left and bottom then
            local config = ns.db.bars[index]
            config.x, config.y = left - x, bottom - y - HANDLE_GAP
        end
        ns.Refresh()
    end)
    grip:SetScript("OnHide", function(self)
        if self.moving then
            self:StopMovingOrSizing()
            self.moving = nil
        end
    end)
    frame.grip = grip

    local probe = CreateFrame("Frame", nil, frame)
    probe:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.08 then return end
        self.elapsed = 0
        local hover = frame:IsMouseOver()
        local open = frame:GetAttribute("sundryOpen")
        local flyout = open and frame.flyouts[open]
        frame:SetAlpha((hover or (flyout and flyout:IsMouseOver())) and 1 or 0.18)
    end)
    probe:Hide()
    frame.probe = probe
    ns.frames[index] = frame
    return frame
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
    if key == oldOpen then frame:SetAttribute("sundryOpen", key) end
end

local function renderBar(index, config, groups)
    local frame = ns.frames[index]
    local active = ns.db.enabled and config.enabled
    if not frame and not active then return end
    frame = frame or createBar(index)

    local size = config.size
    local step = size + GAP
    local horizontal = config.direction == "HORIZONTAL"
    local oldOpen = frame:GetAttribute("sundryOpen")
    frame:SetAttribute("sundryOpen", nil)
    for _, panel in pairs(frame.flyouts) do panel:Hide() end

    local used = active and #groups or 0
    local length = math.max(1, used) * step - GAP
    local width, height = horizontal and length or size, horizontal and size or length
    local x = config.x or (-190 + ((index - 1) % 5) * 82)
    local y = config.y or (-140 + math.floor((index - 1) / 5) * 82)
    local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if halfW > 0 and halfH > 0 then
        x = math.max(-halfW, math.min(halfW - math.max(width, 112), x))
        y = math.min(halfH - 22, math.max(-halfH + height, y))
    end
    frame:SetSize(width, height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "CENTER", x, y)
    if not frame.grip.moving then
        frame.grip:ClearAllPoints()
        frame.grip:SetPoint("BOTTOMLEFT", UIParent, "CENTER", x, y + HANDLE_GAP)
    end
    frame.grip.title:SetText(config.label or ns.barNames[index])
    frame.grip:SetShown(active and not ns.db.locked)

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
    frame:SetAlpha(config.mouseover and 0.18 or 1)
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
        for _, category in ipairs(ns.categories) do
            local groups = byBar[ns.db.routes[category.key]]
            local list = inventory[category.key]
            if groups and #list > 0 then
                ns.PrioritizeChoice(category.key, list)
                groups[#groups + 1] = { key = category.key, entries = list }
            end
        end
        for i = ns.presetCount + 1, ns.maxBars do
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
