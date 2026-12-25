local _, ns = ...

local forever = WOW_PROJECT_ID and WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE

ns.categories = {
    { key = "healthPotions", label = "Health potions", legacyBar = 1 },
    { key = "manaPotions", label = "Mana potions", legacyBar = 1 },
    { key = "potions", label = "Other potions", legacyBar = 1 },
    { key = "combinedPotions", label = forever and "Potions (shared cooldown)" or "Potions" },
    { key = "stones", label = "Healthstones", legacyBar = 1 },
    { key = "flasks", label = "Flasks", legacyBar = 2 },
    { key = "elixirs", label = "Elixirs", legacyBar = 2 },
    { key = "hearth", label = "Hearthstones", legacyBar = 3 },
    { key = "food", label = "Food", legacyBar = 4 },
    { key = "drink", label = "Drink", legacyBar = 15 },
    { key = "buffFood", label = "Buff Food", legacyBar = 5 },
    { key = "mounts", label = "Mounts", legacyBar = 6 },
    { key = "outfits", label = "Transmog outfits" },
    { key = "toys", label = "Toys", legacyBar = 7 },
    { key = "professions", label = "Professions", legacyBar = 0 },
    { key = "classBuffs", label = "Class buffs" },
    { key = "resurrection", label = "Resurrection" },
    { key = "quest", label = "Quest items", legacyBar = 8 },
    { key = "bandages", label = "Bandages", legacyBar = 9 },
    { key = "scrolls", label = "Scrolls", legacyBar = 10 },
    { key = "enhancements", label = "Item enhancements", legacyBar = 10 },
    { key = "utility", label = "Other usable items", legacyBar = 0 },
}

ns.potionTypes = {
    { key = "healthPotions", label = "Health potions" },
    { key = "manaPotions", label = "Mana potions" },
    { key = "potions", label = "Other potions" },
}

function ns.PotionTypeEnabled(key)
    local types = ns.db and ns.db.combinedPotionTypes
    return not types or types[key] ~= false
end

local consumableClass = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
local tradeGoodsClass = Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods or 7
local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
local miscClass = Enum and Enum.ItemClass and Enum.ItemClass.Miscellaneous or 15
local weaponClass = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
local professionClass = Enum and Enum.ItemClass and Enum.ItemClass.Profession or 19
local fishingPoleSubclass = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20
local fishingToolSubclass = Enum and Enum.ItemProfessionSubclass and Enum.ItemProfessionSubclass.Fishing or 9
local consumable = Enum and Enum.ItemConsumableSubclass or {}
local bySubclass = {
    [consumable.Potion or 1] = "potions",
    [consumable.Elixir or 2] = "elixirs",
    [consumable.Flask or 3] = "flasks",
    [consumable.Scroll or 4] = "scrolls",
    [consumable.Fooddrink or 5] = "food",
    [consumable.Itemenhancement or 6] = "enhancements",
    [consumable.Bandage or 7] = "bandages",
}
-- Garrison and Dalaran hearthstones go somewhere else, so the generated list
-- (toys that teleport to your bind point) doesn't include them.
local hearthToys = { 110560, 140192 }
for _, id in ipairs(ns.hearthToys or { 64488 }) do hearthToys[#hearthToys + 1] = id end
local hearthItems = { [6948] = true }
for _, id in ipairs(hearthToys) do hearthItems[id] = true end

function ns.Plain(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

-- Lower-case item tooltip text, when the client provides it.
local function tooltipText(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local info = C_TooltipInfo.GetItemByID(id)
    local parts = {}
    for _, line in ipairs(info and info.lines or {}) do
        local left, right = ns.Plain(line.leftText), ns.Plain(line.rightText)
        if type(left) == "string" then parts[#parts + 1] = left:lower() end
        if type(right) == "string" then parts[#parts + 1] = right:lower() end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, "\n")
end

-- Most buff food says Well Fed, in the client's language; some older food only
-- names the stat it adds.
local WELL_FED = 19705
local function hasWellFed(text)
    if not text then return false end
    if text:find("well fed", 1, true) or text:find("also increases your", 1, true) then return true end
    local localized = C_Spell and C_Spell.GetSpellName and ns.Plain(C_Spell.GetSpellName(WELL_FED))
    return type(localized) == "string" and localized ~= "" and text:find(localized:lower(), 1, true) ~= nil
end

-- Food and drink share one item subclass. A plain drink restores only mana
-- ("while drinking"); anything that also restores health, like a mage's
-- conjured food, stays Food. Without tooltip text, the use spell's name
-- (Drink, Food, Refreshment) decides. Both checks read English text.
local function isDrink(text, spell)
    if text then
        local drinking, eating = text:find("drinking", 1, true), text:find("eating", 1, true)
        local mana, health = text:find("mana", 1, true), text:find("health", 1, true)
        if eating or health then return false end
        if drinking or mana then return true end
    end
    return spell == "drink"
end

local function isMeal(text, spell)
    return spell == "food" or spell == "drink" or spell == "refreshment"
        or (text and (text:find("while eating", 1, true) or text:find("while drinking", 1, true)))
end

-- A potion that restores only health or only mana gets its own category;
-- rejuvenation, resistance and utility potions stay Other potions.  The
-- tooltip decides, then the English name.
function ns.PotionKind(text, name)
    local health, mana
    if text and text:find("restores", 1, true) then
        health, mana = text:find("health", 1, true) ~= nil, text:find("mana", 1, true) ~= nil
    else
        name = (name or ""):lower()
        health, mana = name:find("healing potion", 1, true) ~= nil, name:find("mana potion", 1, true) ~= nil
    end
    if health and not mana then return "healthPotions" end
    if mana and not health then return "manaPotions" end
    return "potions"
end

-- The generated ItemCategories file for this client knows what each
-- consumable's use spell does, in any language. English tooltip text covers
-- items it doesn't list. Older data can put edible items outside the Food &
-- Drink subclass.
function ns.Classify(id, class, subclass, name, quest, spell)
    if hearthItems[id] or name:lower():find("hearthstone", 1, true) then return "hearth" end
    if quest or class == questClass then return "quest" end
    if class == miscClass and subclass == 5 then return "mounts" end
    local known = ns.ItemCategory and ns.ItemCategory[id]
    if known then return known end
    spell = type(spell) == "string" and spell:lower() or nil
    local category = class == consumableClass and bySubclass[subclass]
    local text
    if category == "food" or category == "potions" or class == tradeGoodsClass or (class == consumableClass and not category) then
        text = tooltipText(id)
    end
    if class == consumableClass then
        name = name:lower()
        if name:find("healthstone", 1, true) then return "stones" end
        if category == "food" then
            if hasWellFed(text) then return "buffFood" end
            return isDrink(text, spell) and "drink" or "food"
        end
        if category == "potions" then return ns.PotionKind(text, name) end
        if category then return category end
        if hasWellFed(text) then return "buffFood" end
        if name:find("bandage", 1, true) then return "bandages" end
        if name:find("%f[%a]poison%f[%A]") or name:find("sharpening stone", 1, true) or name:find("whetstone", 1, true)
            or name:find("weightstone", 1, true) or name:match(" oil$") or name:match("^oil of ") then
            return "enhancements"
        end
        if name:match("^scroll of ") then return "scrolls" end
        if name:match("^flask of ") then return "flasks" end
        if name:match("^elixir of ") then return "elixirs" end
        if name:find("potion", 1, true) then return ns.PotionKind(text, name) end
    end
    if isMeal(text, spell) then
        if hasWellFed(text) then return "buffFood" end
        return isDrink(text, spell) and "drink" or "food"
    end
    return "utility"
end

local bags = C_Container or {}
local items = C_Item or {}
local slots = bags.GetContainerNumSlots or GetContainerNumSlots
local itemInfo = items.GetItemInfo or GetItemInfo
local itemSpell = items.GetItemSpell or GetItemSpell
local itemCount = items.GetItemCount or GetItemCount
local itemCooldown = items.GetItemCooldown or GetItemCooldown
local itemInfoInstant = items.GetItemInfoInstant or GetItemInfoInstant
local isEquippable = items.IsEquippableItem or IsEquippableItem

local function isFishingPole(class, subclass, equipLocation)
    return (class == weaponClass and subclass == fishingPoleSubclass)
        or (class == professionClass and subclass == fishingToolSubclass and equipLocation == "INVTYPE_PROFESSION_TOOL")
end

local function fishingPoleEquipped()
    if not GetInventoryItemID then return false end
    if GetInventorySlotInfo then
        local ok, slot = pcall(GetInventorySlotInfo, "FishingToolSlot")
        slot = ok and ns.Plain(slot)
        if type(slot) == "number" and ns.Plain(GetInventoryItemID("player", slot)) then return true end
    end
    local id = ns.Plain(GetInventoryItemID("player", INVSLOT_MAINHAND or 16))
    if not (id and itemInfoInstant) then return false end
    local _, _, _, equipLocation, _, class, subclass = itemInfoInstant(id)
    return isFishingPole(ns.Plain(class), ns.Plain(subclass), ns.Plain(equipLocation))
end

local function canEquipPole(id, minimumLevel)
    local level = UnitLevel and ns.Plain(UnitLevel("player"))
    if minimumLevel and minimumLevel > 0 and (not level or level < minimumLevel) then return false end
    if not (isEquippable and ns.Plain(isEquippable(id))) then return false end
    local lineTypes = Enum and Enum.TooltipDataLineType
    local requirementType = lineTypes and lineTypes.UsageRequirement or 43
    local getTooltip = C_TooltipInfo and C_TooltipInfo.GetItemByID
    if not getTooltip then return false end
    local tooltip = getTooltip(id)
    local lines = tooltip and ns.Plain(tooltip.lines)
    if not lines or #lines == 0 then return nil end
    -- The client colors unmet skill and other equipment requirements red.
    for _, line in ipairs(lines) do
        if ns.Plain(line.type) == requirementType then
            local color = ns.Plain(line.leftColor)
            local r, g, b = color and ns.Plain(color.r), color and ns.Plain(color.g), color and ns.Plain(color.b)
            if not (r and g and b) or (r > 0.8 and g < 0.3 and b < 0.3) then return false end
        end
    end
    return true
end

function ns.ItemCount(id)
    return itemCount and ns.Plain(itemCount(id))
end

function ns.EntrySpell(entry)
    if entry.kind == "spell" then return entry.id end
    if not itemSpell then return end
    local _, spellID = itemSpell(entry.id)
    return ns.Plain(spellID)
end

function ns.ItemCooldown(id)
    if not itemCooldown then return end
    local start, duration, enabled = itemCooldown(id)
    return ns.Plain(start), ns.Plain(duration), ns.Plain(enabled)
end

function ns.SpellCooldown(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(id)
        if issecretvalue and issecretvalue(info) then return nil, nil, nil, nil, true end
        if info then
            local start, duration, enabled, rate = info.startTime, info.duration, info.isEnabled, info.modRate
            if issecretvalue and (issecretvalue(start) or issecretvalue(duration)
                or issecretvalue(enabled) or issecretvalue(rate)) then
                return nil, nil, nil, nil, true
            end
            return start, duration, enabled, rate, nil, ns.Plain(info.isOnGCD)
        end
    elseif GetSpellCooldown then
        local start, duration, enabled, rate = GetSpellCooldown(id)
        return ns.Plain(start), ns.Plain(duration), ns.Plain(enabled), ns.Plain(rate)
    end
end

local function readSlot(bag, slot)
    if bags.GetContainerItemInfo then
        local info = bags.GetContainerItemInfo(bag, slot)
        if info then return ns.Plain(info.itemID), ns.Plain(info.stackCount) end
    elseif GetContainerItemInfo then
        local _, count, _, _, _, _, _, _, _, id = GetContainerItemInfo(bag, slot)
        return ns.Plain(id), ns.Plain(count)
    end
end

local function isQuestSlot(bag, slot)
    if bags.GetContainerItemQuestInfo then
        local info = bags.GetContainerItemQuestInfo(bag, slot)
        return info and ns.Plain(info.isQuestItem)
    elseif GetContainerItemQuestInfo then
        return ns.Plain(GetContainerItemQuestInfo(bag, slot))
    end
end

-- The largest number on the "Use:" line, in any language. Languages group
-- thousands with commas, full stops or spaces, and put the duration first or last.
local function useLineAmount(text)
    local prefix = (ITEM_SPELL_TRIGGER_ONUSE or "Use:"):lower()
    local best
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, #prefix) == prefix then
            line = line:sub(#prefix + 1):gsub("\194\160", " "):gsub("\226\128\175", " ")
            local groups
            repeat line, groups = line:gsub("(%d)[,%. ](%d%d%d)%f[%D]", "%1%2") until groups == 0
            for amount in line:gmatch("%d+") do
                local value = tonumber(amount)
                if value and (not best or value > best) then best = value end
            end
        end
    end
    return best
end

-- The largest amount a food or drink tooltip says it restores, or nil, which
-- falls back to item level.
function ns.RestoreAmount(text)
    if not text then return nil end
    local best
    for amount in text:gmatch("restores ([%d,%.]+)") do
        local value = tonumber((amount:gsub(",", "")))
        if value and (not best or value > best) then best = value end
    end
    return best or useLineAmount(text)
end

local mealCategories = { food = true, drink = true, buffFood = true, healthPotions = true, manaPotions = true }

-- Best first: the bag hearthstone, then whatever restores the most, then
-- prepared food ahead of edible cooking reagents, then item level.  Among
-- equals the smaller stack goes first so it clears out of the bags.
local function priority(first, second)
    if (first.id == 6948) ~= (second.id == 6948) then return first.id == 6948 end
    local firstRestore, secondRestore = first.restore or 0, second.restore or 0
    if firstRestore ~= secondRestore then return firstRestore > secondRestore end
    if (first.reagent == true) ~= (second.reagent == true) then return not first.reagent end
    if first.level ~= second.level then return first.level > second.level end
    local firstCount, secondCount = first.count or math.huge, second.count or math.huge
    if firstCount ~= secondCount then return firstCount < secondCount end
    return first.id < second.id
end

-- Spells lead, in their own order, then any items in the same category.
local spellsFirst = { professions = true, classBuffs = true, resurrection = true }
local function professionPriority(first, second)
    if (first.kind == "spell") ~= (second.kind == "spell") then return first.kind == "spell" end
    return priority(first, second)
end

-- Toy modes: FAVOURITES, ALL, or AUTO (favourites, or every owned toy when
-- none are favourited).  Every owned toy the Toy Box has ever listed is
-- remembered, so a search or filter in the Toy Box never empties the bar.
ns.toyModes = { "AUTO", "FAVOURITES", "ALL" }
ns.toyModeLabels = { "Favourites, or all if none", "Favourites only", "All owned" }
ns.toyModeShort = { "Favourites or all", "Favourites only", "All toys" }

local function collectToys(grouped, found)
    if not (C_ToyBox and C_ToyBox.GetToyInfo and PlayerHasToy) then return end
    local db = ns.db or {}
    if type(db.toyCache) ~= "table" then db.toyCache = {} end
    local cache = db.toyCache
    local added = {}
    local function owned(id)
        if not id or id <= 0 or added[id] or found[id] or not PlayerHasToy(id) then return end
        if C_ToyBox.IsToyUsable and C_ToyBox.IsToyUsable(id) == false then return end
        local _, name, icon, favorite = C_ToyBox.GetToyInfo(id)
        if not name then return end
        return { id = id, icon = icon, level = 0, kind = "toy" }, favorite
    end
    for _, id in ipairs(hearthToys) do
        local entry = owned(id)
        if entry then added[id] = true; grouped.hearth[#grouped.hearth + 1] = entry end
    end
    if C_ToyBox.GetNumFilteredToys and C_ToyBox.GetToyFromIndex then
        for i = 1, C_ToyBox.GetNumFilteredToys() or 0 do
            local id = C_ToyBox.GetToyFromIndex(i)
            if id and id > 0 and not hearthItems[id] and PlayerHasToy(id) then cache[id] = true end
        end
    end
    local favourites, all = {}, {}
    for id in pairs(cache) do
        if not hearthItems[id] then
            local entry, favorite = owned(id)
            if entry then
                added[id] = true
                all[#all + 1] = entry
                if favorite then favourites[#favourites + 1] = entry end
            end
        end
    end
    local mode = db.toyMode or "AUTO"
    local chosen = mode == "ALL" and all or mode == "FAVOURITES" and favourites
        or (#favourites > 0 and favourites or all)
    for _, entry in ipairs(chosen) do grouped.toys[#grouped.toys + 1] = entry end
end

-- Class spells that work like a hearthstone. Each shows only once known.
local hearthSpells = {
    18960,  -- Teleport: Moonglade (Druid)
    193753, -- Dreamwalk (Druid, Retail)
    556,    -- Astral Recall (Shaman)
    50977,  -- Death Gate (Death Knight)
    126892, -- Zen Pilgrimage (Monk)
}

local function collectHearthSpells(list, known, icon)
    for _, id in ipairs(hearthSpells) do
        if known(id) then list[#list + 1] = { id = id, icon = icon(id), level = 0, kind = "spell" } end
    end
end

function ns.MountSpellID(id, displayIndex)
    local journal = C_MountJournal
    if not journal then return end
    if type(id) == "number" and id > 0 and journal.GetMountInfoByID then
        local spell = ns.Plain(select(2, journal.GetMountInfoByID(id)))
        if type(spell) == "number" and spell > 0 then return spell end
    end
    if type(displayIndex) == "number" and displayIndex > 0 and journal.GetDisplayedMountInfo then
        local spell = ns.Plain(select(2, journal.GetDisplayedMountInfo(displayIndex)))
        if type(spell) == "number" and spell > 0 then return spell end
    end
end

-- Manual mounts from older saves are stored by their summon spell ID.
function ns.JournalMountID(entry)
    local journal = C_MountJournal
    if not (journal and journal.SummonByID) then return end
    local id = entry.mountID or (journal.GetMountFromSpell and ns.Plain(journal.GetMountFromSpell(entry.id)))
    if type(id) == "number" and id > 0 then return id end
end

local function collectMounts(list)
    local journal = C_MountJournal
    if not (journal and journal.GetMountIDs and journal.GetMountInfoByID) then return end
    for _, id in ipairs(journal.GetMountIDs() or {}) do
        local _, spell, icon, _, _, _, favorite, _, _, hidden, collected = journal.GetMountInfoByID(id)
        if collected and favorite and not hidden and spell then
            list[#list + 1] = { id = spell, icon = icon, level = 0, kind = "spell", mountID = id }
        end
    end
end

-- Profession spells: what opens each profession window, plus the ones you
-- cast from it (Smelting, Disenchant, Basic Campfire).  Each list runs from
-- highest rank to lowest, and the highest one known is used when the
-- profession spellbook does not list that spell.
local fishingRanks = { 131474, 1240983, 18248, 1240970, 7732, 1240959, 7731, 1240948, 7620 }
local fishingSpells = {}
for _, id in ipairs(fishingRanks) do fishingSpells[id] = true end

function ns.FishingEquipTarget(entry, barIndex)
    if not (entry and entry.kind == "spell" and fishingSpells[entry.id]) then return end
    if ns.db.fishingAutoEquip == false then return end
    local best
    for _, pole in ipairs(ns.currentInventory and ns.currentInventory.professions or {}) do
        if pole.autoEquip and not ns.IsCategoryEntryExcluded(barIndex, "professions", pole)
            and (not best or priority(pole, best)) then
            best = pole
        end
    end
    return best
end

local professionSpells = {
    { 11611, 3464, 3101, 2259 },       -- Alchemy
    { 9785, 3538, 3100, 2018 },        -- Blacksmithing
    { 18260, 3413, 3102, 2550 },       -- Cooking
    { 13920, 7413, 7412, 7411 },       -- Enchanting
    { 12656, 4038, 4037, 4036 },       -- Engineering
    { 10846, 7924, 3274, 3273 },       -- First Aid
    fishingRanks,
    { 10662, 3811, 3104, 2108 },       -- Leatherworking
    { 12180, 3910, 3909, 3908 },       -- Tailoring
    { 45357 },                         -- Inscription
    { 25229 },                         -- Jewelcrafting
    { 2656 },                          -- Smelting
    { 13262 },                         -- Disenchant
    { 31252 },                         -- Prospecting
    { 51005 },                         -- Milling
    { 818 },                           -- Basic Campfire
    { 80451 },                         -- Survey
}

local function spellKnown(id)
    local book = C_SpellBook
    return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id))
        or (book and book.IsSpellKnown and ns.Plain(book.IsSpellKnown(id))) or false
end

local function spellIcon(id)
    local getter = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    return getter and ns.Plain(getter(id))
end

-- Both clients can list profession abilities in the spellbook; read those too,
-- so newer profession spells this list doesn't name still show.
local function spellbookProfessions(add)
    if not (GetProfessions and GetProfessionInfo) then return end
    local book = C_SpellBook
    local professions = { GetProfessions() }
    -- Missing primary professions leave holes before secondary skills like Fishing.
    for position = 1, 5 do
        local index = professions[position]
        if index then
            local _, _, _, _, count, offset = GetProfessionInfo(index)
            for slot = (offset or 0) + 1, (offset or 0) + (count or 0) do
                local id, passive
                if book and book.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
                    local info = book.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
                    id, passive = info and info.spellID, info and info.isPassive
                elseif GetSpellBookItemInfo then
                    local _, spell = GetSpellBookItemInfo(slot, BOOKTYPE_PROFESSION or "professions")
                    id = spell
                    passive = IsPassiveSpell and IsPassiveSpell(slot, BOOKTYPE_PROFESSION or "professions")
                end
                if id and not passive then add(ns.Plain(id)) end
            end
        end
    end
end

local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then return ns.Plain(C_Spell.GetSpellName(id)) end
    if GetSpellInfo then return ns.Plain((GetSpellInfo(id))) end
end

-- Forever has the newer spellbook API too, so both paths can find the same
-- spell under different IDs (ranks); one button per spell name.
local function collectProfessions(list)
    local added = {}
    local addedFishing = false
    local function add(id)
        if not id or added[id] then return end
        if fishingSpells[id] and addedFishing then return end
        local name = spellName(id)
        if name and added[name] then return end
        added[id] = true
        if name then added[name] = true end
        if fishingSpells[id] then addedFishing = true end
        list[#list + 1] = { id = id, icon = spellIcon(id), level = 0, kind = "spell" }
    end
    spellbookProfessions(add)
    for _, ranks in ipairs(professionSpells) do
        for _, id in ipairs(ranks) do
            if spellKnown(id) then add(id); break end
        end
    end
end

-- Class buffs and Resurrection: the generated ClassSpells file lists each
-- spell's ranks, highest first. Show the best rank this character knows, in
-- list order and ahead of any items in the same category.
local function collectClassSpells(list, key)
    local spells = ns.classSpells and ns.classSpells[key] or {}
    for index, ranks in ipairs(spells) do
        for _, id in ipairs(ranks) do
            if spellKnown(id) then
                list[#list + 1] = { id = id, icon = spellIcon(id), level = #spells - index, kind = "spell" }
                break
            end
        end
    end
end

local function outfitEntry(info)
    info = ns.Plain(info)
    if type(info) ~= "table" or ns.Plain(info.isDisabled) == true then return end
    local id, index = ns.Plain(info.outfitID), ns.Plain(info.playerFacingOutfitIndex)
    if type(id) ~= "number" or id <= 0 or type(index) ~= "number" or index <= 0 then return end
    return { kind = "outfit", id = id, outfitIndex = index, name = ns.Plain(info.name), icon = ns.Plain(info.icon) }
end

function ns.OutfitEntries()
    local api, entries = C_TransmogOutfitInfo, {}
    if api and api.ChangeToOutfit and api.GetOutfitsInfo then
        for _, info in ipairs(api.GetOutfitsInfo() or {}) do
            local entry = outfitEntry(info)
            if entry then entries[#entries + 1] = entry end
        end
    end
    table.sort(entries, function(a, b) return a.outfitIndex < b.outfitIndex end)
    return entries
end

function ns.CustomEntry(entry)
    local id, kind = entry.id, entry.kind
    local icon
    if kind == "outfit" then
        local api = C_TransmogOutfitInfo
        if api and api.ChangeToOutfit and api.GetOutfitInfo then return outfitEntry(api.GetOutfitInfo(id)) end
        return
    elseif kind == "spell" then
        local getter = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
        icon = getter and getter(id)
    elseif kind == "toy" then
        if not (PlayerHasToy and PlayerHasToy(id) and C_ToyBox and C_ToyBox.GetToyInfo) then return end
        local _, _, texture = C_ToyBox.GetToyInfo(id)
        icon = texture
    else
        local getter = items.GetItemIconByID or GetItemIcon
        icon = getter and getter(id)
    end
    return { kind = kind, id = id, icon = ns.Plain(icon) }
end

-- Profiles are shared, so a custom button can name an item this character
-- has none of or a spell or mount it never learned.
function ns.EntryAvailable(entry)
    local kind = entry.kind
    if not kind or kind == "item" then
        return not itemCount or (ns.ItemCount(entry.id) or 0) > 0
    elseif kind == "spell" then
        local mountID = ns.JournalMountID(entry)
        local journal = C_MountJournal
        if mountID and journal.GetMountInfoByID then
            return ns.Plain(select(11, journal.GetMountInfoByID(mountID))) == true
        end
        local book = C_SpellBook
        if not (IsPlayerSpell or IsSpellKnown or (book and book.IsSpellKnown)) then return true end
        return spellKnown(entry.id) and true or false
    end
    return true
end

ns.waitingItems = {}

function ns.ScanInventory()
    local found, grouped, uncached = {}, {}, {}
    for _, category in ipairs(ns.categories) do grouped[category.key] = {} end
    grouped.outfits = ns.OutfitEntries()
    if not (slots and itemInfo) then return grouped end

    -- Backpack and equipped bags, including the Retail reagent bag when present.
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, ns.Plain(slots(bag)) or 0 do
            local id, count = readSlot(bag, slot)
            if id then
                local entry = found[id]
                if not entry then
                    entry = { id = id, count = 0 }
                    found[id] = entry
                end
                entry.count = entry.count + (count or 1)
                entry.quest = entry.quest or isQuestSlot(bag, slot)
            end
        end
    end

    local autoEquip = (not ns.db or ns.db.fishingAutoEquip ~= false) and not fishingPoleEquipped()
    for id, entry in pairs(found) do
        local name, _, _, level, minimumLevel, _, _, _, equipLocation, icon, _, class, subclass = itemInfo(id)
        name = ns.Plain(name)
        if not name then
            uncached[id] = true
        else
            class, subclass = ns.Plain(class), ns.Plain(subclass)
            local pole = isFishingPole(class, subclass, ns.Plain(equipLocation))
            local spell = not pole and itemSpell and ns.Plain(itemSpell(id))
            -- A listed consumable is usable even before its spell name loads.
            if pole or spell or (ns.ItemCategory and ns.ItemCategory[id]) then
                entry.icon, entry.level = ns.Plain(icon), ns.Plain(level) or 0
                local category = pole and "professions" or ns.Classify(id, class, subclass, name, entry.quest, spell)
                if pole and autoEquip then
                    local usable = canEquipPole(id, ns.Plain(minimumLevel))
                    if usable then entry.autoEquip, entry.name = true, name end
                    if usable == nil then uncached[id] = true end
                end
                if mealCategories[category] then
                    entry.restore = ns.RestoreAmount(tooltipText(id))
                    entry.reagent = class == tradeGoodsClass
                end
                local list = grouped[category]
                list[#list + 1] = entry
            end
        end
    end
    collectToys(grouped, found)
    collectHearthSpells(grouped.hearth, spellKnown, spellIcon)
    collectMounts(grouped.mounts)
    collectProfessions(grouped.professions)
    collectClassSpells(grouped.classBuffs, "classBuffs")
    collectClassSpells(grouped.resurrection, "resurrection")
    ns.waitingItems = uncached
    for category, list in pairs(grouped) do
        if category ~= "outfits" then table.sort(list, spellsFirst[category] and professionPriority or priority) end
    end
    -- Give each type a slot before adding more of any one type. This keeps
    -- mana and utility options visible when the flyout has a short limit.
    local lists, longest = {}, 0
    for _, kind in ipairs(ns.potionTypes) do
        if ns.PotionTypeEnabled(kind.key) then
            local list = grouped[kind.key]
            lists[#lists + 1] = list
            longest = math.max(longest, #list)
        end
    end
    local potions = grouped.combinedPotions
    for index = 1, longest do
        for _, list in ipairs(lists) do
            if list[index] then potions[#potions + 1] = list[index] end
        end
    end
    return grouped
end
