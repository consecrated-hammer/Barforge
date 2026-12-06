local _, ns = ...
local HC = ns.HammerCore

-- First run: a welcome window offers starter bars, so a new install shows
-- something straight away.  Healing (potions and healthstones) sits along
-- the bottom and Supplies (everything else you carry) runs up the right
-- edge; One bar puts the lot along the bottom.  Players who already have
-- bars never get any, and Empty just opens settings on Bars.
local HEALING = { "healthPotions", "manaPotions", "potions", "stones" }
local SUPPLIES = { "food", "drink", "buffFood", "flasks", "elixirs", "bandages", "scrolls",
    "enhancements", "hearth", "mounts", "toys", "professions" }

local function everything()
    local list = {}
    for _, key in ipairs(HEALING) do list[#list + 1] = key end
    for _, key in ipairs(SUPPLIES) do list[#list + 1] = key end
    return list
end

-- Positions are the first icon's top-left from the screen centre; Bars
-- keeps them on screen whatever the resolution.
local function starters(choice)
    local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if choice == "pair" then
        return {
            { label = "Healing", categories = HEALING, direction = "RIGHT", flyout = "UP",
                x = -90, y = -halfH + 200 },
            { label = "Supplies", categories = SUPPLIES, direction = "UP", flyout = "LEFT",
                x = halfW - 60, y = -halfH + 170 },
        }
    elseif choice == "one" then
        return { { label = "Supplies", categories = everything(), direction = "RIGHT", flyout = "UP",
            x = -368, y = -halfH + 200 } }
    end
    return {}
end

function ns.HasBars()
    for _, bar in ipairs(ns.db.bars) do
        if bar.created then return true end
    end
    return false
end

-- Makes the starter bars for a choice ("pair", "one" or "none"), only when
-- there are no bars yet.  Returns the first new bar's index.
function ns.CreateStarterBars(choice)
    if ns.HasBars() then return nil end
    local first
    for _, spec in ipairs(starters(choice)) do
        local index = ns.NewBar()
        if not index then break end
        local bar = ns.db.bars[index]
        bar.label, bar.direction, bar.flyout, bar.x, bar.y = spec.label, spec.direction, spec.flyout, spec.x, spec.y
        for _, key in ipairs(spec.categories) do bar.categories[key] = true end
        first = first or index
    end
    ns.Refresh()
    return first
end

-- Core calls this before HC:Start: anyone without bars who hasn't had the
-- offer yet gets the welcome, including updates from before it existed.
function ns.StarterPending()
    local state = HC.State and HC.State()
    if state and not ns.db.starterOffered and not ns.HasBars() then state.welcomePending = true end
end

-- Done, Esc and the close button all apply the shown choice.  Settings then
-- opens on the new bars, which edit mode outlines for dragging.
local function finish()
    if ns.HasBars() then return end
    local choice = ns.db.starterChoice or "pair"
    local first = ns.CreateStarterBars(choice)
    local offered = ns.db.starterOffered
    ns.db.starterOffered = true
    if first or not offered then ns.OpenBar(first) end
end

local Welcome = HC.Welcome
Welcome:Register({
    icon = "Interface\\Icons\\INV_Misc_Bag_10",
    intro = "Bars that fill themselves from your bags, spellbook, mounts and toys.",
    rows = {
        { key = "starter", label = "Start with",
            subtext = "Drag bars anywhere while settings is open.",
            choices = {
                { value = "pair", label = "Healing and Supplies", sub = "Two bars",
                    tip = "Healing: potions and healthstones along the bottom. Supplies: food, drink, flasks, hearthstones, mounts, toys and more up the right side." },
                { value = "one", label = "One bar", sub = "Everything together",
                    tip = "Everything from both on a single bar along the bottom." },
                { value = "none", label = "Empty", sub = "Build your own",
                    tip = "No bars yet. Settings opens so you can add your first." },
            },
            get = function() return ns.db and ns.db.starterChoice or "pair" end,
            set = function(value) ns.db.starterChoice = value end },
    },
    footer = "Change anything later in settings.",
})

local closed = Welcome.Closed
function Welcome:Closed(...)
    local combat = self.combatHidden
    closed(self, ...)
    if not combat and ns.db then finish() end
end
