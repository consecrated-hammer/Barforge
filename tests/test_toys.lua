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
assert(loadfile("Inventory.lua"))("Sundry", ns)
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
