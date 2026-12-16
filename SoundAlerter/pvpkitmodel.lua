SA_PvPKit = {}

local Kit = SA_PvPKit
local Catalog, Sources, Rules = {}, {}, {}
Kit.Catalog, Kit.Sources, Kit.Rules = Catalog, Sources, Rules

local find, lower, sort = string.find, string.lower, table.sort

Kit.EFFECTS = { "stun", "incap", "root", "fear", "silence", "charm", "disarm", "slow" }
Kit.EFFECT_LABEL = { stun = "Stun", incap = "Incap", root = "Root", fear = "Fear", silence = "Silence", charm = "Charm", disarm = "Disarm", slow = "Slow" }
Kit.KINDS = { "drop", "schem", "vendor", "quest", "pvp", "craft", "none", "gone" }
Kit.KIND_LABEL = { drop = "Drop", schem = "Drop schematic", vendor = "Vendor", quest = "Quest", pvp = "Honor", craft = "Crafted", none = "Unknown", gone = "Not obtainable" }
Kit.CONF_LABEL = { db2 = "game data", site = "foreverchanges.pro", wiki = "wiki", list = "your list", classic = "classic", none = "unknown" }
Kit.DR_LABEL = { stun = "Stun", incap = "Incap", charm = "Charm", silence = "Silence", fear = "Fear", procstun = "Proc stun", kidney = "Kidney Shot", root = "Root", procroot = "Proc root" }
Kit.COLUMNS = { "name", "effect", "dur", "radius", "cd", "use", "src" }
Kit.FIRST_DESC = { dur = true, radius = true }
Kit.SHARED_LINE = "Shared 60 s cooldown with all throwables"
Kit.SHARED_SECONDS = 60

local PROC_COOLDOWN = 1e9
local GLOBAL_COOLDOWN = 1.5

local items, byId, kitIds = {}, {}, {}
local effectIndex, kindIndex = {}, {}
for i, key in ipairs(Kit.EFFECTS) do effectIndex[key] = i end
for i, key in ipairs(Kit.KINDS) do kindIndex[key] = i end

local function ByDefault(a, b)
    local ka, kb = a.keys, b.keys
    if ka.effect ~= kb.effect then return ka.effect < kb.effect end
    if ka.dur ~= kb.dur then return ka.dur > kb.dur end
    if ka.name ~= kb.name then return ka.name < kb.name end
    return a.id < b.id
end

local ascending, descending = {}, {}
for _, column in ipairs(Kit.COLUMNS) do
    ascending[column] = function(a, b)
        local left, right = a.keys[column], b.keys[column]
        if left ~= right then return left < right end
        return ByDefault(a, b)
    end
    descending[column] = function(a, b)
        local left, right = a.keys[column], b.keys[column]
        if left ~= right then return left > right end
        return ByDefault(a, b)
    end
end
Catalog.comparators = { ascending = ascending, descending = descending, default = ByDefault }

local function Lines(item, spots)
    local lines = {}
    if item.shared then lines[#lines + 1] = Kit.SHARED_LINE end
    if item.dr ~= "" then
        lines[#lines + 1] = "DR: " .. (Kit.DR_LABEL[item.dr] or item.dr)
    else
        lines[#lines + 1] = "DR: none, chains freely"
    end
    lines[#lines + 1] = "PvP Kit: " .. Kit.KIND_LABEL[item.kind] .. (spots and ", map on its page" or "")
    return lines
end

function Catalog.Load(data)
    for i = #items, 1, -1 do items[i] = nil end
    for id in pairs(byId) do byId[id] = nil end
    for i = #kitIds, 1, -1 do kitIds[i] = nil end
    Sources.spots = data and data.SPOTS or {}
    if not data then return 0 end
    for index, item in ipairs(data.ITEMS) do
        item.keys = {
            name = lower(item.name),
            effect = effectIndex[item.effect] or 99,
            dur = item.dur,
            radius = item.radius,
            cd = item.proc and PROC_COOLDOWN or item.cd,
            use = item.useRank,
            src = kindIndex[item.kind] or 99,
        }
        item.order = index
        item.spots = Sources.spots[item.id]
        item.lines = Lines(item, item.spots)
        items[#items + 1] = item
        byId[item.id] = item
        if not item.proc then kitIds[#kitIds + 1] = item.id end
    end
    return #items
end

function Catalog.Item(id)
    return byId[id]
end

function Catalog.All()
    return items
end

function Catalog.Count()
    return #items
end

function Catalog.KitIDs()
    return kitIds
end

function Catalog.Lines(id)
    local item = byId[id]
    return item and item.lines
end

function Catalog.NextSort(key, currentKey, currentDesc)
    if not ascending[key] then return "", false end
    local first = Kit.FIRST_DESC[key] == true
    if currentKey ~= key then return key, first end
    if currentDesc == first then return key, not first end
    return "", false
end

local function Matches(item, query, text, counts)
    if query.effect ~= "all" and item.effect ~= query.effect then return false end
    if query.anyone and item.useRank > 0 then return false end
    if query.players and item.only ~= "" and item.only ~= "Humanoids" then return false end
    if query.known and (item.kind == "none" or item.kind == "gone") then return false end
    if query.maps and not item.spots then return false end
    if query.bags and not (counts and (counts[item.id] or 0) > 0) then return false end
    if text ~= "" and not find(item.keys.name, text, 1, true) then return false end
    return true
end

function Catalog.Rows(query, out, counts)
    local raw = query.text or ""
    if query.textRaw ~= raw then
        query.textRaw, query.textLower = raw, lower(raw)
    end
    local text = query.textLower
    local n = 0
    for i = 1, #items do
        local item = items[i]
        if Matches(item, query, text, counts) then
            n = n + 1
            out[n] = item
        end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    local key = query.sortKey
    local compare = (key and key ~= "") and (query.sortDesc and descending[key] or ascending[key]) or ByDefault
    sort(out, compare)
    return out, n
end

function Sources.Of(id)
    local item = byId[id]
    return item and item.spots
end

function Sources.Zones(id, out)
    local n = 0
    local spots = Sources.Of(id)
    if spots then
        for i = 1, #spots do
            local mapID, seen = spots[i].mapID, false
            for j = 1, n do if out[j] == mapID then seen = true break end end
            if not seen then
                n = n + 1
                out[n] = mapID
            end
        end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out, n
end

function Sources.Spots(id, mapID, out)
    local n = 0
    local spots = Sources.Of(id)
    if spots then
        for i = 1, #spots do
            if spots[i].mapID == mapID then
                n = n + 1
                out[n] = spots[i]
            end
        end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out, n
end

function Sources.Label(spot)
    if spot.instance ~= "" then return spot.instance .. " entrance" end
    return spot.name .. " area"
end

function Sources.Point(spot)
    return spot.mapID, spot.x / 100, spot.y / 100, Sources.Label(spot)
end

function Rules.Lockout(start, duration, now)
    if type(start) ~= "number" or type(duration) ~= "number" or type(now) ~= "number" then return 0 end
    if start <= 0 or duration <= GLOBAL_COOLDOWN then return 0 end
    local left = start + duration - now
    if left <= 0 then return 0 end
    return left
end

function Rules.Low(counts, threshold, out)
    local n = 0
    for i = 1, #items do
        local item = items[i]
        local count = counts[item.id] or 0
        if item.shared and count > 0 and count <= threshold then
            n = n + 1
            out[n] = item
        end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out, n
end

function Rules.NewlyQueued(known, statuses)
    local fresh = false
    for index = 1, #statuses do
        local status = statuses[index]
        if status == "queued" and known[index] ~= "queued" then fresh = true end
        known[index] = status
    end
    for index = #statuses + 1, #known do known[index] = nil end
    return fresh
end

function Rules.RestockLine(low, n, counts, nameOf)
    local parts = {}
    for i = 1, n do
        local item = low[i]
        parts[i] = (nameOf and nameOf(item.id) or item.name) .. " (" .. (counts[item.id] or 0) .. ")"
    end
    return "Restock before the fight: " .. table.concat(parts, ", ") .. "."
end

Catalog.Load(SA_PvPKitData)
