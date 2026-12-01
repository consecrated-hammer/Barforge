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
print("categories: potion and flask splits passed")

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
