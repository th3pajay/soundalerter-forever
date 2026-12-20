SA_HitListModel = {}

local Model = SA_HitListModel

Model.PREFIX = "SoundAlerterW"
Model.KEEP = 200
Model.SHOW = 50
Model.VOTERS = 300
Model.OWN = "@self"
Model.DAILY = 3
Model.LIFE = 7
Model.MINE = 40
Model.TAKES = 10
Model.MAX_LENGTH = 240
Model.MAX_ITEMS = 16
Model.LIMITS = 2000
Model.TRAIL = 32
Model.TRAIL_KEYS = 60
Model.TRAIL_GAP = 10
Model.TRAIL_NEAR = 0.01
Model.KILLERS = 50
Model.WEEK = 7
Model.NEMESIS = 2
Model.REVENGE = 2
Model.REPORT_GAP = 120
Model.REPORT_SEEN = 500

local CLASSES = {
    WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, DEATHKNIGHT = true, SHAMAN = true,
    MAGE = true, WARLOCK = true, MONK = true, DRUID = true, DEMONHUNTER = true, EVOKER = true,
}
Model.CLASSES = CLASSES

local string_find, string_sub, string_match, string_gsub = string.find, string.sub, string.match, string.gsub
local type, pairs, next, math_abs, tonumber = type, pairs, next, math.abs, tonumber
local table_concat, table_sort = table.concat, table.sort

local function Trim(text)
    return (string_match(text, "^%s*(.-)%s*$"))
end

function Model.Display(kind, name)
    if type(name) ~= "string" then return nil end
    if kind == "g" then
        local value = string_gsub(Trim(name), "%s+", " ")
        if value == "" then return nil end
        return value
    end
    if kind ~= "p" then return nil end
    local main, rest = string_match(name, "^%s*([^%s%-]+)%s*([^%-]*)")
    if not main then return nil end
    rest = string_gsub(Trim(rest), "%s+", " ")
    if rest == "" then return main end
    return main .. " " .. rest
end

function Model.Main(key)
    return string_match(key, "^(%S+) ")
end

function Model.Covers(entryKey, key)
    return entryKey == key or Model.Main(key) == entryKey
end

function Model.Find(map, key)
    local hit = map[key]
    if hit ~= nil then return hit end
    local main = Model.Main(key)
    return main and map[main] or nil
end

local function Wide(kind, name)
    return kind == "p" and string_find(name, " ", 1, true) ~= nil
end

function Model.Head(letter, name)
    return (name and Wide("p", name) and "W2|" or "W1|") .. letter .. "|"
end

function Model.Letter(text)
    return type(text) == "string" and string_match(text, "^W[12]|(%u)|") or nil
end

function Model.Valid(kind, name)
    if type(name) ~= "string" then return false end
    if kind == "p" then
        local main, rest = string_match(name, "^([%a\128-\255]+)(.*)$")
        if not main or #main < 2 or #main > 36 then return false end
        return rest == "" or (#rest <= 49 and string_find(rest, "^ [%a\128-\255'][%a\128-\255' ]*$") ~= nil)
    end
    if kind == "g" then
        return #name >= 2 and #name <= 72 and string_find(name, "^[%a\128-\255][%a\128-\255 ]*$") ~= nil
    end
    return false
end

function Model.Id(kind, name)
    local display = Model.Display(kind, name)
    if not display or not Model.Valid(kind, display) then return nil end
    return kind .. ":" .. display:lower(), display
end

function Model.NewStore()
    return { entries = {}, count = 0, version = 0, mine = { day = 0, ups = 0, downs = 0, votes = {} } }
end

function Model.Entry(store, kind, name)
    local id = Model.Id(kind, name)
    if not id then return nil end
    if store.entries[id] then return store.entries[id] end
    local main = kind == "p" and Model.Main(string_sub(id, 3))
    return main and store.entries["p:" .. main] or nil
end

function Model.Resolve(store, name)
    local id, display = Model.Id("p", name)
    if not id or store.entries[id] or Model.Main(string_sub(id, 3)) then return display or name end
    local key, found = string_sub(id, 3), nil
    for _, entry in pairs(store.entries) do
        if entry.kind == "p" and Model.Main(entry.name:lower()) == key then
            if found then return display end
            found = entry.name
        end
    end
    return found or display
end

local function Rescore(store, id, entry)
    local score, ups, downs, voters, last = 0, 0, 0, 0, 0
    for _, value in pairs(entry.votes) do
        voters = voters + 1
        if value > 0 then
            ups = ups + 1
            score = score + 1
        else
            downs = downs + 1
            score = score - 1
        end
        local day = math_abs(value)
        if day > last then last = day end
    end
    store.version = store.version + 1
    if voters == 0 then
        store.entries[id] = nil
        store.count = store.count - 1
        return
    end
    entry.score, entry.ups, entry.downs, entry.voters, entry.last = score, ups, downs, voters, last
end

function Model.Check(store)
    if type(store) ~= "table" then return Model.NewStore() end
    if type(store.entries) ~= "table" then store.entries = {} end
    store.version = type(store.version) == "number" and store.version or 0
    store.count = 0
    local count = 0
    for id, entry in pairs(store.entries) do
        if type(entry) ~= "table" or type(entry.votes) ~= "table" or type(entry.name) ~= "string" then
            store.entries[id] = nil
        else
            entry.id = id
            for voter, value in pairs(entry.votes) do
                if type(value) ~= "number" then entry.votes[voter] = nil end
            end
            Rescore(store, id, entry)
            if store.entries[id] then count = count + 1 end
        end
    end
    store.count = count
    local mine = store.mine
    if type(mine) ~= "table" or type(mine.votes) ~= "table" then
        mine = { day = 0, ups = 0, downs = 0, votes = {} }
        store.mine = mine
    end
    for id, vote in pairs(mine.votes) do
        if type(vote) ~= "table" or type(vote.d) ~= "number" then mine.votes[id] = nil end
    end
    if type(mine.owed) ~= "table" then mine.owed = nil end
    for char, list in pairs(mine.owed or {}) do
        if type(list) ~= "table" then
            mine.owed[char] = nil
        else
            for id, take in pairs(list) do
                if type(take) == "number" then list[id] = { d = take } elseif type(take) ~= "table" or type(take.d) ~= "number" then list[id] = nil end
            end
        end
    end
    mine.day = type(mine.day) == "number" and mine.day or 0
    mine.ups = type(mine.ups) == "number" and mine.ups or 0
    mine.downs = type(mine.downs) == "number" and mine.downs or 0
    return store
end

local function Evict(store)
    local victim, low, old
    for id, entry in pairs(store.entries) do
        local score, last = entry.score or 0, entry.last or 0
        if not victim or score < low or (score == low and last < old) then
            victim, low, old = id, score, last
        end
    end
    if victim then
        store.entries[victim] = nil
        store.count = store.count - 1
        store.version = store.version + 1
    end
end

local function DropOldestVote(entry)
    local oldest, at
    for voter, value in pairs(entry.votes) do
        local day = math_abs(value)
        if voter ~= Model.OWN and (not at or day < at) then oldest, at = voter, day end
    end
    if oldest then entry.votes[oldest] = nil end
end

function Model.Apply(store, voter, kind, name, class, sign, day)
    local id, display = Model.Id(kind, name)
    if not id or type(voter) ~= "string" or voter == "" or type(day) ~= "number" or day < 1 then return false end
    local entry = store.entries[id]
    if sign == 0 then
        if not entry or entry.votes[voter] == nil then return false end
        entry.votes[voter] = nil
        Rescore(store, id, entry)
        return true, true
    end
    if sign ~= 1 and sign ~= -1 then return false end
    if not entry then
        if store.count >= Model.KEEP then
            if sign < 0 then return false end
            Evict(store)
        end
        entry = { id = id, kind = kind, name = display, votes = {}, score = 0, ups = 0, downs = 0, voters = 0, last = day }
        store.entries[id] = entry
        store.count = store.count + 1
    end
    local reclassed = kind == "p" and CLASSES[class] and entry.class ~= class or false
    if reclassed then entry.class = class end
    local old = entry.votes[voter]
    if old and (old > 0) == (sign > 0) then
        local newer = day > entry.last
        entry.votes[voter] = sign * day
        if newer then entry.last = day end
        if newer or reclassed then store.version = store.version + 1 end
        return true, newer or reclassed
    end
    local full = old == nil and (entry.voters or 0) >= Model.VOTERS
    if full then DropOldestVote(entry) end
    entry.votes[voter] = sign * day
    if full then
        Rescore(store, id, entry)
        return true, true
    end
    if old == nil then
        entry.voters = entry.voters + 1
    elseif old > 0 then
        entry.ups = entry.ups - 1
    else
        entry.downs = entry.downs - 1
    end
    if sign > 0 then entry.ups = entry.ups + 1 else entry.downs = entry.downs + 1 end
    entry.score = entry.ups - entry.downs
    if day > entry.last then entry.last = day end
    store.version = store.version + 1
    return true, true
end

function Model.Rekey(entry, old, new)
    local votes = entry.votes
    if votes[old] == nil or votes[new] ~= nil then return false end
    votes[new], votes[old] = votes[old], nil
    return true
end

function Model.Prune(store, day)
    local cutoff = day - Model.LIFE
    for id, entry in pairs(store.entries) do
        local dropped = false
        for voter, value in pairs(entry.votes) do
            if math_abs(value) <= cutoff then
                entry.votes[voter] = nil
                dropped = true
            end
        end
        if dropped then Rescore(store, id, entry) end
    end
end

local function ByRank(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if a.ups ~= b.ups then return a.ups > b.ups end
    if a.last ~= b.last then return a.last > b.last end
    return a.id < b.id
end

function Model.Ranked(store, out)
    local count = 0
    for _, entry in pairs(store.entries) do
        if entry.ups > 0 then
            count = count + 1
            out[count] = entry
        else
            entry.rank = nil
        end
    end
    for index = count + 1, #out do out[index] = nil end
    table_sort(out, ByRank)
    for index = 1, count do out[index].rank = index end
    return count
end

function Model.Mine(store, day)
    local mine = store.mine
    if mine.day ~= day then
        mine.day, mine.ups, mine.downs = day, 0, 0
    end
    return mine
end

function Model.Left(store, day)
    local mine = Model.Mine(store, day)
    return Model.DAILY - mine.ups, Model.DAILY - mine.downs
end

local function DropOldestMine(mine)
    local count, oldest, at = 0, nil, nil
    for id, vote in pairs(mine.votes) do
        count = count + 1
        if not at or vote.d < at then oldest, at = id, vote.d end
    end
    if count >= Model.MINE and oldest then mine.votes[oldest] = nil end
end

function Model.Owes(mine, char, id, name, day)
    local owed = mine.owed or {}
    mine.owed = owed
    owed[char] = owed[char] or {}
    owed[char][id] = { d = day, n = name }
end

function Model.Owed(mine, char)
    return char and mine.owed and mine.owed[char] or nil
end

function Model.NextTake(mine, char)
    local list = Model.Owed(mine, char)
    if not list then return nil end
    for id, take in pairs(list) do
        if not take.sent then return id, take end
    end
    return nil
end

function Model.NextAgain(mine, char, again)
    local list = again[1] and Model.Owed(mine, char)
    if not list then return nil end
    for index = #again, 1, -1 do
        local id = again[index]
        if list[id] then return id, list[id] end
        again[index] = nil
    end
    return nil
end

function Model.TakeSent(mine, char, id, again)
    local list = Model.Owed(mine, char)
    if list and list[id] then list[id].sent = true end
    if again[#again] == id then again[#again] = nil end
end

function Model.TakesAgain(mine, char, out)
    for index = #out, 1, -1 do out[index] = nil end
    local list = Model.Owed(mine, char)
    if not list then return out end
    for id, take in pairs(list) do
        if take.sent then out[#out + 1] = id end
    end
    table_sort(out, function(a, b)
        if list[a].d ~= list[b].d then return list[a].d > list[b].d end
        return a < b
    end)
    for index = #out, Model.TAKES + 1, -1 do out[index] = nil end
    return out
end

function Model.Paid(mine, char, id)
    local list = Model.Owed(mine, char)
    if not list then return end
    list[id] = nil
    if next(list) == nil then mine.owed[char] = nil end
end

function Model.Renew(mine, char, day)
    for id, vote in pairs(mine.votes) do
        vote.by = vote.by or char
        if vote.by == char then
            vote.r = day
        elseif (vote.r or vote.d) <= day - Model.LIFE then
            mine.votes[id] = nil
        end
    end
    for other, list in pairs(mine.owed or {}) do
        for id, take in pairs(list) do
            if take.d <= day - Model.LIFE then Model.Paid(mine, other, id) end
        end
    end
end

local function Narrow(store, mine, voter, id, day, char)
    local main = Model.Main(string_sub(id, 3))
    local broad = main and "p:" .. main
    local vote = broad and mine.votes[broad]
    if not vote then return end
    mine.votes[broad] = nil
    local caster = vote.by or char
    if caster then Model.Owes(mine, caster, broad, vote.n, day) end
    Model.Apply(store, voter, "p", vote.n, nil, 0, day)
end

function Model.Vote(store, voter, kind, name, class, sign, day, char)
    local id, display = Model.Id(kind, name)
    if not id then return "bad" end
    local mine = Model.Mine(store, day)
    local current = mine.votes[id]
    if sign == 0 then
        if not current then return "none" end
        mine.votes[id] = nil
        local caster = current.by or char
        if caster then Model.Owes(mine, caster, id, display, day) end
        Model.Apply(store, voter, kind, display, nil, 0, day)
        return "removed"
    end
    if current and current.s == sign then return "same" end
    if sign < 0 and not store.entries[id] then return "bad" end
    if sign > 0 then
        if mine.ups >= Model.DAILY then return "capped" end
        mine.ups = mine.ups + 1
    else
        if mine.downs >= Model.DAILY then return "capped" end
        mine.downs = mine.downs + 1
    end
    if not current then DropOldestMine(mine) end
    if not CLASSES[class] then class = current and current.c or nil end
    mine.votes[id] = { s = sign, k = kind, n = display, c = kind == "p" and class or nil, d = day, by = char }
    if not Model.Apply(store, voter, kind, display, class, sign, day) then
        mine.votes[id] = current
        if sign > 0 then mine.ups = mine.ups - 1 else mine.downs = mine.downs - 1 end
        return "bad"
    end
    if current and current.by and current.by ~= char then Model.Owes(mine, current.by, id, display, day) end
    if char then Model.Paid(mine, char, id) end
    if kind == "p" then Narrow(store, mine, voter, id, day, char) end
    return current and "switched" or "added"
end

local function Item(vote)
    local text = (vote.s > 0 and "+" or "-") .. vote.k .. ":" .. vote.n
    if vote.k == "p" then text = text .. ":" .. (vote.c or "") end
    return text
end

function Model.EncodeOne(vote)
    if not vote then return nil end
    local text = (Wide(vote.k, vote.n) and "W2|V|" or "W1|V|") .. Item(vote)
    if #text > Model.MAX_LENGTH then return nil end
    return text
end

function Model.EncodeTake(id, take)
    local kind, name = string_sub(id, 1, 1), take.n or string_sub(id, 3)
    return (Wide(kind, name) and "W2|U|" or "W1|U|") .. kind .. ":" .. name
end

local items = {}

local function Pack(mine, out, char, wide, parts)
    local count, used = 0, 5
    local function Flush()
        if count == 0 then return end
        parts = parts + 1
        out[parts] = (wide and "W2|V|" or "W1|V|") .. table_concat(items, ",", 1, count)
        count, used = 0, 5
    end
    for _, vote in pairs(mine.votes) do
        if type(vote) == "table" and (vote.s == 1 or vote.s == -1) and (not char or not vote.by or vote.by == char) and Model.Valid(vote.k, vote.n) and Wide(vote.k, vote.n) == wide then
            local item = Item(vote)
            if count >= Model.MAX_ITEMS or used + #item + (count > 0 and 1 or 0) > Model.MAX_LENGTH then Flush() end
            count = count + 1
            items[count] = item
            used = used + #item + (count > 1 and 1 or 0)
        end
    end
    Flush()
    return parts
end

function Model.EncodeAll(mine, out, char)
    for index = #out, 1, -1 do out[index] = nil end
    return Pack(mine, out, char, true, Pack(mine, out, char, false, 0))
end

local function Parse(text, out, index)
    local sign = string_sub(text, 1, 1)
    local kind = string_sub(text, 2, 2)
    if string_sub(text, 3, 3) ~= ":" then return false end
    if sign ~= "+" and sign ~= "-" then return false end
    local name, class
    if kind == "p" then
        name, class = string_match(text, "^..:([^:]+):(%u*)$")
        if not name or (class ~= "" and not CLASSES[class]) then return false end
    elseif kind == "g" then
        name = string_sub(text, 4)
        class = ""
    else
        return false
    end
    if not Model.Valid(kind, name) then return false end
    local item = out[index]
    if not item then
        item = {}
        out[index] = item
    end
    item.sign, item.kind, item.name, item.class = sign == "+" and 1 or -1, kind, name, class ~= "" and class or nil
    return true
end

function Model.Decode(text, out)
    if type(text) ~= "string" or #text > Model.MAX_LENGTH or #text < 9 then return nil end
    local letter = Model.Letter(text)
    local body = string_sub(text, 6)
    if letter == "U" then
        if not Parse("-" .. body .. (string_sub(body, 1, 1) == "p" and ":" or ""), out, 1) then return nil end
        out[1].sign = 0
        return "U", 1
    end
    if letter ~= "V" then return nil end
    local count, start = 0, 1
    while true do
        local stop = string_find(body, ",", start, true)
        local part = stop and string_sub(body, start, stop - 1) or string_sub(body, start)
        count = count + 1
        if count > Model.MAX_ITEMS or not Parse(part, out, count) then return nil end
        if not stop then break end
        start = stop + 1
    end
    return "V", count
end

function Model.Admit(store, voter, kind, name, sign)
    if sign == 0 then return true end
    local id = Model.Id(kind, name)
    if not id then return false end
    local entry = store.entries[id]
    if entry and entry.votes[voter] then return true end
    local count = 0
    for _, other in pairs(store.entries) do
        if other.votes[voter] then count = count + 1 end
    end
    return count < Model.MINE
end

function Model.Others(store)
    for _, entry in pairs(store.entries) do
        for voter in pairs(entry.votes) do
            if voter ~= Model.OWN then return true end
        end
    end
    return false
end

function Model.Empty(store)
    return next(store.entries) == nil
end

function Model.NewLocal()
    return { trails = {}, trailCount = 0, killers = {}, killerCount = 0, offered = {} }
end

function Model.CheckLocal(data)
    if type(data) ~= "table" then return Model.NewLocal() end
    if type(data.trails) ~= "table" then data.trails = {} end
    if type(data.killers) ~= "table" then data.killers = {} end
    if type(data.offered) ~= "table" then data.offered = {} end
    local trails, killers = 0, 0
    for key, trail in pairs(data.trails) do
        if type(trail) ~= "table" or type(trail.points) ~= "table" or type(trail.last) ~= "number" then data.trails[key] = nil else trails = trails + 1 end
    end
    for key, killer in pairs(data.killers) do
        if type(killer) ~= "table" or type(killer.days) ~= "table" or type(killer.name) ~= "string" then data.killers[key] = nil else killers = killers + 1 end
    end
    data.trailCount, data.killerCount = trails, killers
    return data
end

local function Oldest(list)
    local key, at
    for id, item in pairs(list) do
        if not at or item.last < at then key, at = id, item.last end
    end
    return key
end

function Model.AddPoint(data, key, mapID, x, y, minute)
    if type(key) ~= "string" or type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" or type(minute) ~= "number" then return false end
    if x < 0 or x > 1 or y < 0 or y > 1 then return false end
    local trail = data.trails[key]
    if not trail then
        if data.trailCount >= Model.TRAIL_KEYS then
            local old = Oldest(data.trails)
            if old then
                data.trails[old] = nil
                data.trailCount = data.trailCount - 1
            end
        end
        trail = { points = {}, head = 0, last = minute }
        data.trails[key] = trail
        data.trailCount = data.trailCount + 1
    end
    local top = trail.points[trail.head]
    if top and top[1] == mapID and math_abs(top[2] - x) < Model.TRAIL_NEAR and math_abs(top[3] - y) < Model.TRAIL_NEAR and minute - top[4] < Model.TRAIL_GAP then
        if minute > top[4] then top[4] = minute end
        trail.last = math.max(trail.last, minute)
        return false
    end
    trail.head = trail.head % Model.TRAIL + 1
    trail.points[trail.head] = { mapID, math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000, minute }
    trail.last = math.max(trail.last, minute)
    return true
end

function Model.Points(data, key, since, out)
    local count = 0
    local trail = type(key) == "string" and data.trails[key]
    if trail then
        local index = trail.head
        for _ = 1, Model.TRAIL do
            local point = trail.points[index]
            if not point then break end
            if point[4] >= since then
                count = count + 1
                out[count] = point
            end
            index = index - 1
            if index < 1 then index = Model.TRAIL end
            if index == trail.head then break end
        end
    end
    for index = count + 1, #out do out[index] = nil end
    return count
end

local function WeekCount(killer, day)
    local total, today = 0, 0
    for at, count in pairs(killer.days) do
        if at <= day - Model.WEEK then
            killer.days[at] = nil
        else
            total = total + count
            if at == day then today = count end
        end
    end
    return total, today
end

function Model.AddDeath(data, name, class, day, now, mapID, x, y, likely)
    local display = Model.Display("p", name)
    if not display or not Model.Valid("p", display) or type(day) ~= "number" then return nil end
    local key = display:lower()
    local killer = data.killers[key]
    if not killer then
        if data.killerCount >= Model.KILLERS then
            local old = Oldest(data.killers)
            if old then
                data.killers[old] = nil
                data.killerCount = data.killerCount - 1
            end
        end
        killer = { name = display, days = {}, last = now }
        data.killers[key] = killer
        data.killerCount = data.killerCount + 1
    end
    if CLASSES[class] then killer.class = class end
    killer.days[day] = (killer.days[day] or 0) + 1
    killer.last, killer.likely = now, likely and true or nil
    killer.mapID, killer.x, killer.y = mapID, x, y
    local week, today = WeekCount(killer, day)
    return killer, today, week
end

function Model.Deaths(data, name, day)
    local display = Model.Display("p", name)
    if not display then return 0, 0 end
    local want, today, week = display:lower(), 0, 0
    for key, killer in pairs(data.killers) do
        if Model.Covers(want, key) then
            local weekOf, todayOf = WeekCount(killer, day)
            today, week = today + todayOf, week + weekOf
        end
    end
    return today, week
end

function Model.Nemesis(data, day)
    local best, most
    for _, killer in pairs(data.killers) do
        local week = WeekCount(killer, day)
        if week >= Model.NEMESIS and (not most or week > most or (week == most and killer.last > best.last)) then
            best, most = killer, week
        end
    end
    return best, most or 0
end

function Model.Offer(data, name, day, today)
    if today < Model.REVENGE then return false end
    local key = type(name) == "string" and name:lower()
    if not key or data.offered[key] == day then return false end
    for other, at in pairs(data.offered) do
        if at ~= day then data.offered[other] = nil end
    end
    data.offered[key] = day
    return true
end

local function Cell(value)
    return math.max(0, math.min(999, math.floor(value * 1000)))
end

Model.Cell = Cell

function Model.EncodeKill(name, class, mapID, x, y)
    local display = Model.Display("p", name)
    if not display or not Model.Valid("p", display) or type(mapID) ~= "number" or mapID < 1 or mapID ~= math.floor(mapID) then return nil end
    local text = Model.Head("K", display) .. display .. ":" .. (CLASSES[class] and class or "") .. "|" .. mapID
    if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        text = text .. "|" .. Cell(x) .. "|" .. Cell(y)
    end
    return text
end

function Model.DecodeKill(text, out)
    if type(text) ~= "string" or #text > Model.MAX_LENGTH or Model.Letter(text) ~= "K" then return nil end
    local name, class, mapID, cx, cy = string_match(text, "^W[12]|K|([^:|]+):(%u*)|(%d+)|?(%d*)|?(%d*)$")
    if not name or not Model.Valid("p", name) or (class ~= "" and not CLASSES[class]) then return nil end
    mapID = tonumber(mapID)
    if not mapID or mapID < 1 or mapID > 100000 then return nil end
    out.name, out.class, out.mapID = name, class ~= "" and class or nil, mapID
    out.x = cx ~= "" and tonumber(cx) / 1000 or nil
    out.y = out.x and cy ~= "" and tonumber(cy) / 1000 or nil
    if not out.y then out.x = nil end
    return out
end

function Model.AddReport(store, kind, name, day, now, mapID, x, y)
    local entry = Model.Entry(store, kind, name)
    if not entry then return nil end
    local report = entry.report
    if type(report) ~= "table" or report.day ~= day then
        report = { day = day, count = 0 }
        entry.report = report
    end
    report.count = report.count + 1
    report.at, report.mapID, report.x, report.y = now, mapID, x, y
    return report
end

function Model.ReportFresh(seen, voter, id, now)
    local key = voter .. id
    local last = seen[key]
    if last and now - last < Model.REPORT_GAP then return false end
    if not last then
        seen.count = (seen.count or 0) + 1
        if seen.count > Model.REPORT_SEEN then
            for item in pairs(seen) do seen[item] = nil end
            seen.count = 1
        end
    end
    seen[key] = now
    return true
end
