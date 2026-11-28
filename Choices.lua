local _, ns = ...
local pending = {}

function ns.EntryKey(entry)
    return (entry.kind or "item") .. ":" .. entry.id
end

function ns.PrioritizeChoice(category, list)
    local mode = ns.db.primaryModes[category]
    local preferred = mode and mode ~= "PRIORITY" and ns.db.primaryHistory[category]
    if not preferred then return end
    for index, entry in ipairs(list) do
        if ns.EntryKey(entry) == preferred then
            table.remove(list, index)
            table.insert(list, 1, entry)
            return
        end
    end
end

function ns.BeginUse(category, entry, barIndex)
    local mode = category and ns.db.primaryModes[category]
    if not mode or mode == "PRIORITY" then return end
    local bagItem = not entry.kind or entry.kind == "item"
    local count = bagItem and ns.ItemCount(entry.id)
    pending[category] = {
        entry = entry, barIndex = barIndex, spell = ns.EntrySpell(entry), count = count,
        started = GetTime(), profile = ns.db.primaryHistory,
    }
end

local function confirm(category, attempt)
    local primary = ns.EntryKey(attempt.entry)
    local mode = ns.db.primaryModes[category]
    if mode == "SHUFFLE" then
        local alternatives = {}
        for _, entry in ipairs(ns.currentInventory[category] or {}) do
            if ns.EntryKey(entry) ~= primary and not ns.IsCategoryEntryExcluded(attempt.barIndex, category, entry) then
                local bagItem = not entry.kind or entry.kind == "item"
                local count = bagItem and ns.ItemCount(entry.id)
                if count ~= 0 then alternatives[#alternatives + 1] = entry end
            end
        end
        if #alternatives > 0 then primary = ns.EntryKey(alternatives[math.random(#alternatives)]) end
    end
    pending[category] = nil
    if mode and mode ~= "PRIORITY" then attempt.profile[category] = primary end
end

local function newestMatch(predicate, maxAge)
    local now = GetTime()
    local match, category
    for key, attempt in pairs(pending) do
        if now - attempt.started > 30 or attempt.profile ~= ns.db.primaryHistory then
            pending[key] = nil
        elseif now - attempt.started <= maxAge and predicate(attempt)
            and (not match or attempt.started > match.started) then
            match, category = attempt, key
        end
    end
    return category, match
end

function ns.ConfirmSpellUse(spellID)
    if not spellID then return end
    local category, attempt = newestMatch(function(value) return value.spell == spellID end, 30)
    if attempt then
        confirm(category, attempt)
        ns.QueueRefresh()
    end
end

function ns.ConfirmConsumedItems()
    local category, attempt = newestMatch(function(value)
        if not value.count or value.count == 0 then return false end
        local current = ns.ItemCount(value.entry.id)
        return current and current < value.count
    end, 2)
    if attempt then confirm(category, attempt) end
end
