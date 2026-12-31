do
local Runs = {}

Runs.HOUR, Runs.EMPTY, Runs.DAY, Runs.CAP, Runs.LIMIT = 3600, 1800, 86400, 40, 5

function Runs.Prune(list, now)
    local kept = 0
    for i = 1, #list do
        local entry = list[i]
        local age = now - entry.at
        if age < Runs.HOUR or (entry.open and age < Runs.DAY) then
            kept = kept + 1
            list[kept] = entry
        end
    end
    for i = #list, kept + 1, -1 do list[i] = nil end
    while #list > Runs.CAP do table.remove(list, 1) end
end

local function openFor(list, map)
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry.map == map and entry.open then return entry end
    end
    return nil
end

function Runs.Add(list, map, name, now)
    list[#list + 1] = { map = map, name = name, at = now, seen = now, open = true }
    Runs.Prune(list, now)
end

function Runs.Enter(list, map, name, now)
    local entry = openFor(list, map)
    if entry then
        if now - entry.seen <= Runs.EMPTY then
            entry.seen = now
            return false
        end
        entry.open = nil
    end
    Runs.Add(list, map, name, now)
    return true
end

function Runs.Leave(list, map, now)
    local entry = openFor(list, map)
    if entry then entry.seen = now end
end

function Runs.Reset(list, name)
    local found = false
    for i = 1, #list do
        if list[i].open and list[i].name == name then list[i].open, found = nil, true end
    end
    if found then return end
    for i = 1, #list do list[i].open = nil end
end

function Runs.HasOpen(list)
    for i = 1, #list do if list[i].open then return true end end
    return false
end

function Runs.RemoveLast(list, now)
    local entry = list[#list]
    if not entry or now - entry.at >= Runs.HOUR then return false end
    list[#list] = nil
    return true
end

function Runs.AddAgain(list, now)
    local entry = list[#list]
    if not entry then return false end
    Runs.Add(list, entry.map, entry.name, now)
    return true
end

function Runs.Used(list, map, now)
    local used, oldest = 0, nil
    for i = 1, #list do
        local entry = list[i]
        if now - entry.at < Runs.HOUR and (map == nil or entry.map == map) then
            used = used + 1
            if not oldest or entry.at < oldest then oldest = entry.at end
        end
    end
    return used, oldest and oldest + Runs.HOUR or nil
end

function Runs.State(list, map, limit, shared, now)
    local used, free = Runs.Used(list, map, now)
    local counted, freed = used, free
    if shared then counted, freed = Runs.Used(list, nil, now) end
    return used, math.max(0, limit - counted), freed
end

local function byNewest(a, b) return a.last > b.last end

function Runs.Rows(list, limit, shared, now, out)
    local pool, n = out.pool or {}, 0
    out.pool = pool
    for i = #out, 1, -1 do out[i] = nil end
    for i = #list, 1, -1 do
        local entry = list[i]
        if now - entry.at < Runs.HOUR then
            local known = false
            for k = 1, n do if out[k].map == entry.map then known = true end end
            if not known then
                n = n + 1
                local row = pool[n] or {}
                pool[n], out[n] = row, row
                row.map, row.name, row.last = entry.map, entry.name, entry.at
                row.used, row.left, row.free = Runs.State(list, entry.map, limit, shared, now)
            end
        end
    end
    table.sort(out, byNewest)
    return out
end

function Runs.Line(name, used, left, limit, free, clock)
    if left > 0 then return string.format("%s: %d of %d entries used this hour, %d left.", name, used, limit, left) end
    return string.format("%s: no entries left this hour. The next one frees up at about %s.", name, clock(free))
end

function Runs.Span(seconds)
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return minutes .. "m" end
    if minutes < 6000 then return string.format("%dh %02dm", math.floor(minutes / 60), minutes % 60) end
    return "100h+"
end

function Runs.XPRows(store, limit, out)
    local pool, n = out.pool or {}, 0
    out.pool = pool
    for i = #out, 1, -1 do out[i] = nil end
    local function add(session)
        local xp = session and session.gold and session.gold.xp or 0
        if n >= limit or xp <= 0 then return end
        n = n + 1
        local row = pool[n] or {}
        pool[n], out[n] = row, row
        row.name, row.xp, row.seconds = session.name or "Dungeon", xp, math.max(0, session.lastAt - session.start)
        row.rate = row.seconds >= SA_MeterGold.XP_MIN and xp / row.seconds * 3600 or nil
    end
    add(store.current.run)
    local list = store.history.run
    for i = #list, 1, -1 do add(list[i].full) end
    return out
end

SA_DungeonRuns = Runs
end
