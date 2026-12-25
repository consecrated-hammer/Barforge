-- Toy modes and the remembered toy list.
local function equal(actual, expected, message)
    if actual ~= expected then error(message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end
end

local favourites, owned, listed = { [201] = true }, { [201] = true, [202] = true, [203] = true }, { 201, 202, 203 }
C_Container = { GetContainerNumSlots = function() return 0 end }
C_Item = { GetItemInfo = function() end, GetItemSpell = function() end }
PlayerHasToy = function(id) return owned[id] == true end
C_ToyBox = {
    GetToyInfo = function(id) return id, "Toy " .. id, 134400, favourites[id] == true end,
    GetNumFilteredToys = function() return #listed end,
    GetToyFromIndex = function(index) return listed[index] end,
    IsToyUsable = function(id) return id ~= 203 end,
}

local ns = { db = {} }
assert(loadfile("Inventory.lua"))("Barforge", ns)
local function toys()
    local ids = {}
    for _, entry in ipairs(ns.ScanInventory().toys) do ids[#ids + 1] = entry.id end
    table.sort(ids)
    return table.concat(ids, ",")
end

equal(toys(), "201", "automatic mode shows favourites when there are some")
favourites = {}
equal(toys(), "201,202", "automatic mode shows every usable owned toy without favourites")
ns.db.toyMode = "FAVOURITES"
equal(toys(), "", "favourites-only mode shows nothing without favourites")
ns.db.toyMode = "ALL"
favourites = { [201] = true }
equal(toys(), "201,202", "all-owned mode ignores favourites and skips unusable toys")
listed = {}
equal(toys(), "201,202", "a Toy Box search or filter does not empty the bar")
owned[202] = nil
equal(toys(), "201", "a toy no longer owned drops off")
print("toys: modes, usability and the remembered list passed")

-- Potions split by what they restore; flasks and elixirs split by kind.
equal(ns.PotionKind("use: restores 140 to 180 health.", "Healing Potion"), "healthPotions", "a healing potion")
equal(ns.PotionKind("use: restores 280 to 360 mana.", "Mana Potion"), "manaPotions", "a mana potion")
equal(ns.PotionKind("use: restores 90 to 150 mana and 60 to 100 health.", "Minor Rejuvenation Potion"), "potions", "rejuvenation stays Other")
equal(ns.PotionKind("use: increases your fire resistance.", "Fire Protection Potion"), "potions", "protection stays Other")
equal(ns.PotionKind(nil, "Major Healing Potion"), "healthPotions", "the name decides without a tooltip")
equal(ns.PotionKind(nil, "Superior Mana Potion"), "manaPotions", "a mana potion by name")
equal(ns.Classify(1, 0, 3, "Flask of the Titans", false), "flasks", "flasks keep their category")
equal(ns.Classify(2, 0, 2, "Elixir of the Mongoose", false), "elixirs", "elixirs get their own category")
equal(ns.Classify(3, 0, 1, "Major Healing Potion", false), "healthPotions", "potion subclass splits by kind")
-- English fallback for weapon enhancements and older buff food wording.
equal(ns.Classify(2862, 0, 8, "Rough Sharpening Stone", false, "Sharpen Blade"), "enhancements", "sharpening stones")
equal(ns.Classify(1177, 0, 8, "Oil of Olaf", false, "Oil of Olaf"), "enhancements", "oils named Oil of")
equal(ns.Classify(6947, 0, 8, "Instant Poison", false, "Instant Poison"), "enhancements", "poisons")
equal(ns.Classify(5823, 0, 8, "Poisonous Mushroom", false, "Poison Mushroom") ~= "enhancements", true,
    "a poisonous mushroom isn't a weapon poison")
local tooltipBefore = C_TooltipInfo
C_TooltipInfo = { GetItemByID = function() return { lines = { { leftText =
    "Use: Restores 1933 health over 27 sec. Must remain seated while eating. Also increases your Strength by 10 for 10 min." } } } end }
equal(ns.Classify(13810, 0, 5, "Blessed Sunfruit", false, "Blessed Sunfruit"), "buffFood", "buff food that names its stat")
local spellBefore = C_Spell
C_Spell = { GetSpellName = function(id) return id == 19705 and "Satt" or nil end }
C_TooltipInfo = { GetItemByID = function() return { lines = { { leftText = "Benutzen: Danach seid Ihr 'Satt'." } } } end }
equal(ns.Classify(9000001, 0, 5, "Neuer Eintopf", false, "Essen"), "buffFood", "new German buff food")
C_TooltipInfo, C_Spell = tooltipBefore, spellBefore

-- How much a food or potion restores, for putting the strongest first. The
-- Use: line decides when the text isn't English, whatever order it's in.
equal(ns.RestoreAmount("item level 45\nuse: restores 1,392 health over 30 sec."), 1392, "an English amount")
ITEM_SPELL_TRIGGER_ONUSE = "Benutzen:"
equal(ns.RestoreAmount("gegenstandsstufe 4500\nbenutzen: stellt im verlauf von 30 sek. 1.392 gesundheit wieder her."), 1392, "a German amount")
ITEM_SPELL_TRIGGER_ONUSE = "Utilise :"
equal(ns.RestoreAmount("niveau 80 requis\nutilise : rend 12\194\160500 points de vie en 20 s"), 12500, "a French amount")
equal(ns.RestoreAmount("utilise : rend 1\226\128\175250\226\128\175000 points de vie"), 1250000, "narrow spaces between thousands")
equal(ns.RestoreAmount("niveau 80 requis"), nil, "no use line")
ITEM_SPELL_TRIGGER_ONUSE = nil

-- The generated table decides by item, whatever the client's language.
WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, 2
assert(loadfile("ItemCategories_Retail.lua"))("Barforge", ns)
equal(ns.ItemCategory, nil, "Forever skips the Retail table")
assert(loadfile("ItemCategories_Forever.lua"))("Barforge", ns)
equal(ns.Classify(929, 0, 1, "Potion de soins", false, "Potion de soins"), "healthPotions", "a French healing potion")
equal(ns.Classify(2455, 0, 1, "Potion de mana mineure", false, "Rendre de la mana"), "manaPotions", "a French mana potion")
equal(ns.Classify(3385, 0, 1, "Potion de mana inférieure", false, "Rendre de la mana"), "manaPotions",
    "a mana potion whose spell a drink shares")
equal(ns.Classify(1017, 0, 5, "Kebab de loup assaisonné", false, "Nourriture nutritive"), "buffFood", "French buff food")
equal(ns.Classify(4540, 0, 5, "Gros morceau de pain", false, "Nourriture"), "food", "French plain food")
equal(ns.Classify(1179, 0, 5, "Lait glacé", false, "Boisson"), "drink", "French drink")
equal(ns.Classify(2862, 0, 8, "Pierre à aiguiser brute", false, "Aiguiser la lame"), "enhancements", "French sharpening stone")
equal(ns.Classify(5997, 0, 2, "Élixir de défense mineure", false, "Défense mineure"), "elixirs",
    "an elixir sharing an oil's spell keeps its own category")
equal(ns.Classify(16896, 0, 8, "Pierre d'âme majeure", false, "Résurrection de pierre d'âme"), "resurrection",
    "a soulstone resurrects")
equal(ns.Classify(8546, 0, 0, "Sels très odorants", false, "Sels"), "resurrection", "so do smelling salts")
equal(ns.Classify(7148, 4, 0, "Câbles de démarrage gobelins", false, "Défibrillation"), "resurrection",
    "jumper cables, which Forever files as armour")
equal(ns.Classify(5512, 0, 8, "Pierre de soins mineure", false, "Pierre de soins mineure"), "stones", "a French healthstone")
equal(ns.Classify(6947, 0, 8, "Poison instantané", false, "Poison instantané"), "enhancements", "a French poison")
equal(ns.Classify(277491, 0, 8, "Parchemin", false, "Parchemin"), "scrolls", "a French scroll filed as Other")
equal(ns.Classify(6948, 15, 0, "Pierre de foyer", false, "Pierre de foyer"), "hearth", "the hearthstone still wins")
equal(ns.Classify(118, 12, 0, "Potion de soins mineure", true, "Potion de soins"), "quest", "quest items still win")
WOW_PROJECT_ID = WOW_PROJECT_MAINLINE
ns.ItemCategory = nil
assert(loadfile("ItemCategories_Forever.lua"))("Barforge", ns)
equal(ns.ItemCategory, nil, "Retail skips the Forever table")
assert(loadfile("ItemCategories_Retail.lua"))("Barforge", ns)
equal(ns.Classify(211880, 0, 1, "Algarischer Heiltrank", false, "Heiltrank"), "healthPotions", "a German Retail healing potion")
equal(ns.Classify(5512, 0, 8, "Gesundheitsstein", false, "Gesundheitsstein"), "stones", "a German Retail healthstone")
equal(ns.Classify(954, 0, 8, "Rolle der Stärke", false, "Stärke"), "scrolls", "a German Retail scroll")
assert(#ns.hearthToys >= 20, "Retail lists its hearthstone toys")
do
    local mode, saved = ns.db.toyMode, {}
    for id, value in pairs(owned) do saved[id] = value end
    owned[212337], owned[110560], owned[202], ns.db.toyMode = true, true, true, "ALL"
    assert(loadfile("Inventory.lua"))("Barforge", ns)
    local found, hearth = ns.ScanInventory(), {}
    for _, entry in ipairs(found.hearth) do hearth[entry.id] = true end
    assert(hearth[212337] and hearth[110560], "a hearthstone toy and the Garrison Hearthstone go to Hearthstones")
    for _, entry in ipairs(found.toys) do assert(entry.id ~= 212337, "hearthstone toys stay out of Toys") end
    for id in pairs(owned) do owned[id] = saved[id] end
    ns.db.toyMode, ns.hearthToys = mode, nil
    assert(loadfile("Inventory.lua"))("Barforge", ns)
end
ns.ItemCategory, WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = nil, nil, nil
print("categories: potion and flask splits passed")

-- Class buffs: the best known rank of each, in the generated order.
do
    local known = { [1460] = true, [1243] = true, [1244] = true, [5697] = true }
    local oldKnown = IsPlayerSpell
    IsPlayerSpell = function(id) return known[id] == true end
    ns.classSpells = { classBuffs = { { 1461, 1460, 1459 }, { 9999 }, { 1244, 1243 }, { 5697 } } }
    local list = ns.ScanInventory().classBuffs
    equal(#list, 3, "only buffs this character knows")
    equal(list[1].id, 1460, "the highest known rank, not the highest rank")
    equal(list[2].id, 1244, "list order is kept")
    equal(list[3].id, 5697, "single-rank buffs work")
    equal(list[1].kind, "spell", "buffs are cast as spells")
    WOW_PROJECT_MAINLINE, WOW_PROJECT_ID = 1, 2
    ns.classSpells = nil
    assert(loadfile("ClassSpells_Retail.lua"))("Barforge", ns)
    equal(ns.classSpells, nil, "Forever skips the Retail list")
    assert(loadfile("ClassSpells_Forever.lua"))("Barforge", ns)
    equal(ns.classSpells.classBuffs[1][#ns.classSpells.classBuffs[1]], 1459, "Forever starts with Arcane Intellect rank 1 last")
    known = { [10157] = true, [1459] = true, [10880] = true, [2006] = true }
    equal(ns.ScanInventory().classBuffs[1].id, 10157, "a max-rank mage gets rank 5")
    local rez = ns.ScanInventory().resurrection
    equal(#rez, 1, "one resurrection spell known")
    equal(rez[1].id, 10880, "Resurrection at the best known rank")
    WOW_PROJECT_ID = WOW_PROJECT_MAINLINE
    ns.classSpells = nil
    assert(loadfile("ClassSpells_Retail.lua"))("Barforge", ns)
    assert(#ns.classSpells.classBuffs >= 15, "Retail has its own list")
    assert(#ns.classSpells.resurrection >= 10, "Retail has resurrection spells")
    ns.classSpells, WOW_PROJECT_ID, WOW_PROJECT_MAINLINE, IsPlayerSpell = nil, nil, nil, oldKnown
end
print("class buffs: ranks and order passed")

-- Professions: the highest known rank of each, plus spellbook abilities.
local known = { [3102] = true, [2550] = true, [2656] = true, [13262] = true }
IsPlayerSpell = function(id) return known[id] == true end
local function professions()
    local ids = {}
    for _, entry in ipairs(ns.ScanInventory().professions) do
        equal(entry.kind, "spell", "professions are spells")
        ids[#ids + 1] = entry.id
    end
    table.sort(ids)
    return table.concat(ids, ",")
end
equal(professions(), "2656,3102,13262", "Classic Era finds the highest Cooking rank, Smelting and Disenchant")
GetProfessions = function() return 1, nil, nil, 2 end
GetProfessionInfo = function(index) return "P" .. index, 0, 0, 0, index == 1 and 2 or 1, index == 1 and 10 or 20 end
C_SpellBook = { GetSpellBookItemInfo = function(slot)
    return ({ [11] = { spellID = 900001 }, [12] = { spellID = 900002, isPassive = true },
        [21] = { spellID = 131474 } })[slot]
end }
Enum = { SpellBookSpellBank = { Player = 0 } }
equal(professions(), "2656,3102,13262,131474,900001", "spellbook Fishing survives gaps in the profession list")
known[7620] = true
equal(professions(), "2656,3102,13262,131474,900001", "spellbook Fishing supersedes fallback ranks without spell names")
C_Spell = { GetSpellName = function(id) return (id == 900001 or id == 3102) and "Cooking" or ("Spell " .. id) end }
equal(professions(), "2656,13262,131474,900001", "the same spell under another ID shows once")
C_Spell = nil
known, GetProfessions, GetProfessionInfo, C_SpellBook = {}, nil, nil, nil
equal(professions(), "", "no professions, no buttons")
IsPlayerSpell = nil
C_SpellBook = { IsSpellKnown = function(id) return id == 7620 end }
equal(professions(), "7620", "known apprentice Fishing works without profession offsets")
C_SpellBook.IsSpellKnown = function(id) return id == 7620 or id == 7731 end
equal(professions(), "7731", "only the highest known Fishing rank is offered")
print("professions: ranks and the spellbook passed")
