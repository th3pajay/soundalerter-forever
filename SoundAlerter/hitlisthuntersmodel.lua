local Model = SA_HitListModel

Model.TAKEDOWNS = 1000
Model.CLAIM_SKEW = 10
Model.CLAIM_DAILY = 20
Model.CLAIM_REPEAT = 10
Model.CONFIRM = 1
Model.WEDNESDAY = 6
Model.HUNTER_KEEP = 200
Model.PEOPLE = 300
Model.TARGET_KEEP = 20
Model.ZONE_KEEP = 12
Model.TITLE_LOG = 80
Model.MAX_LEVEL = 100
Model.MAX_RACE = 200
Model.TOP_RANK = 5
Model.HALL_RANKS = 100
Model.HALL_TARGETS = 30
Model.HALL_WINS = 100

Model.RANKS = {
    { name = "Tracker", at = 1, color = { 0.62, 0.65, 0.7 } },
    { name = "Stalker", at = 5, color = { 0.12, 1, 0 } },
    { name = "Bounty Hunter", at = 15, color = { 0, 0.56, 1 } },
    { name = "Manhunter", at = 40, color = { 0.69, 0.33, 1 } },
    { name = "Headhunter", at = 100, color = { 1, 0.5, 0 } },
    { name = "Legend of the Hunt", at = 250, color = { 1, 0.82, 0.2 } },
}

local PERIODS = { "week", "month", "all" }
Model.PERIODS = PERIODS

local CLASSES = Model.CLASSES
local Cell = Model.Cell
local string_match = string.match
local type, pairs, ipairs, tonumber, math_abs, math_floor = type, pairs, ipairs, tonumber, math.abs, math.floor
local table_sort, table_remove = table.sort, table.remove

local checked = setmetatable({}, { __mode = "k" })

local function Valid(item, fields)
    if type(item) ~= "table" then return false end
    for field, kind in pairs(fields) do
        if type(item[field]) ~= kind then return false end
    end
    return true
end

local NAMED = { name = "string", n = "number" }
local RANKED = { name = "string", rank = "number", at = "number" }
local RECORD = { name = "string", n = "number", key = "number" }

local function Clean(map, fields)
    for key, item in pairs(map) do
        if not Valid(item, fields) then map[key] = nil end
    end
end

local function Mark(map, key, name, class, limit)
    local item = map[key]
    if item then
        item.n = item.n + 1
        item.c = class or item.c
        return item
    end
    local size, low, lowKey = 0, nil, nil
    for other, value in pairs(map) do
        size = size + 1
        if not low or value.n < low then low, lowKey = value.n, other end
    end
    if size >= limit and lowKey ~= nil then map[lowKey] = nil end
    item = { name = name, c = class, n = 1 }
    map[key] = item
    return item
end

Model.Mark = Mark

local function CheckHall(data)
    local hall = data.hall
    local fresh = type(hall) ~= "table"
    if fresh then hall = {} end
    for _, field in ipairs({ "wins", "ranks", "hunted", "records" }) do
        if type(hall[field]) ~= "table" then hall[field] = {} end
    end
    Clean(hall.wins, NAMED)
    Clean(hall.hunted, NAMED)
    Clean(hall.ranks, RANKED)
    Clean(hall.records, RECORD)
    data.hall = hall
    if not fresh then return end
    for _, item in ipairs(data.titleLog) do
        if item.kind == "week" then Mark(hall.wins, item.name:lower(), item.name, nil, Model.HALL_WINS) end
    end
end

local function NewBook()
    return { rows = {}, head = 0 }
end

local function CheckBook(book)
    if type(book) ~= "table" or type(book.rows) ~= "table" then return NewBook() end
    local rows, kept = book.rows, {}
    for index = 1, math.min(#rows, Model.TAKEDOWNS) do
        local row = rows[index]
        if type(row) == "table" and type(row.h) == "string" and type(row.t) == "string" and type(row.k) == "string" and type(row.m) == "number" and type(row.s) == "number" then
            row.hk = row.h:lower()
            kept[#kept + 1] = row
        end
    end
    if #kept == #rows and type(book.head) == "number" and book.head >= 0 and book.head <= #rows then return book end
    local head = type(book.head) == "number" and book.head or #kept
    return { rows = kept, head = math.max(0, math.min(head, #kept)) }
end

local function Bucket(key)
    return { key = key, hunters = {}, count = 0 }
end

local function CheckBucket(bucket)
    if type(bucket) ~= "table" or type(bucket.hunters) ~= "table" or type(bucket.key) ~= "number" then return nil end
    local count = 0
    for key, hunter in pairs(bucket.hunters) do
        if type(hunter) ~= "table" or type(hunter.name) ~= "string" or type(hunter.count) ~= "number" or type(hunter.zones) ~= "table" or type(hunter.targets) ~= "table" then
            bucket.hunters[key] = nil
        else
            count = count + 1
        end
    end
    bucket.count = count
    return bucket
end

function Model.Board(data)
    if checked[data] then return data.board end
    checked[data] = true
    data.takedowns = CheckBook(data.takedowns)
    local board = type(data.board) == "table" and data.board or {}
    for _, period in ipairs(PERIODS) do
        board[period] = CheckBucket(board[period]) or Bucket(period == "all" and 0 or -1)
        local prev = period .. "Prev"
        if board[prev] ~= nil then board[prev] = CheckBucket(board[prev]) end
    end
    data.board = board
    if type(data.people) ~= "table" then data.people = {} end
    local people = 0
    for key, person in pairs(data.people) do
        if type(person) ~= "table" or type(person.name) ~= "string" or type(person.at) ~= "number" then data.people[key] = nil else people = people + 1 end
    end
    data.peopleCount = people
    if type(data.titleLog) ~= "table" then data.titleLog = {} end
    for index = #data.titleLog, 1, -1 do
        local item = data.titleLog[index]
        if type(item) ~= "table" or type(item.name) ~= "string" or type(item.key) ~= "number" then table_remove(data.titleLog, index) end
    end
    CheckHall(data)
    if data.titles ~= nil and (type(data.titles) ~= "table" or type(data.titles.season) ~= "number") then data.titles = nil end
    if data.champion ~= nil and (type(data.champion) ~= "table" or type(data.champion.season) ~= "number") then data.champion = nil end
    return board
end

function Model.Season(day, resetDay)
    if type(resetDay) == "number" then return resetDay - Model.WEEK end
    return day - (day - Model.WEDNESDAY) % Model.WEEK
end

function Model.Month(year, month)
    return year * 12 + month - 1
end

function Model.MonthParts(key)
    return math_floor(key / 12), key % 12 + 1
end

function Model.DaysIn(year, month)
    if month == 2 then
        local leap = (year % 4 == 0 and year % 100 ~= 0) or year % 400 == 0
        return leap and 29 or 28
    end
    if month == 4 or month == 6 or month == 9 or month == 11 then return 30 end
    return 31
end

function Model.MonthLeft(clock)
    local days = Model.DaysIn(clock.year, clock.month) - clock.day
    return days * 86400 + 86400 - (clock.hour * 3600 + clock.min * 60 + clock.sec)
end

local function Person(info)
    if type(info) ~= "table" then return nil, nil, nil, nil end
    local class = CLASSES[info.class] and info.class or nil
    local race = type(info.race) == "number" and info.race >= 1 and info.race <= Model.MAX_RACE and math_floor(info.race) or nil
    local level = type(info.level) == "number" and info.level >= 1 and info.level <= Model.MAX_LEVEL and math_floor(info.level) or nil
    local guild = type(info.guild) == "string" and Model.Valid("g", info.guild) and info.guild or nil
    return class, race, level, guild
end

function Model.EncodeClaim(name, class, minute, mapID, x, y, guild, me)
    local display = Model.Display("p", name)
    if not display or not Model.Valid("p", display) or type(minute) ~= "number" or minute < 1 then return nil end
    if type(mapID) ~= "number" or mapID < 1 or mapID ~= math_floor(mapID) then return nil end
    local spot = "|||"
    if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        spot = "|" .. Cell(x) .. "|" .. Cell(y) .. "|"
    end
    local head = Model.Head("T", display) .. display .. ":" .. (CLASSES[class] and class or "") .. "|" .. math_floor(minute) .. "|" .. mapID .. spot
    local target = type(guild) == "string" and Model.Valid("g", guild) and guild or ""
    local tail = ""
    local hclass, hrace, hlevel, hguild = Person(me)
    if type(me) == "table" then
        tail = "|" .. (hclass or "") .. ":" .. (hrace or "") .. ":" .. (hlevel or "") .. ":"
        if hguild and #head + #target + #tail + #hguild <= Model.MAX_LENGTH then tail = tail .. hguild end
    end
    if #head + #target + #tail > Model.MAX_LENGTH then target = "" end
    return head .. target .. tail
end

function Model.DecodeClaim(text, out)
    if type(text) ~= "string" or #text > Model.MAX_LENGTH or Model.Letter(text) ~= "T" then return nil end
    local name, class, minute, mapID, cx, cy, guild, rest = string_match(text, "^W[12]|T|([^:|]+):(%u*)|(%d+)|(%d+)|(%d*)|(%d*)|([^|]*)(.*)$")
    if not name or not Model.Valid("p", name) or (class ~= "" and not CLASSES[class]) then return nil end
    if guild ~= "" and not Model.Valid("g", guild) then return nil end
    local hclass, hrace, hlevel, hguild = "", "", "", ""
    if rest ~= "" then
        hclass, hrace, hlevel, hguild = string_match(rest, "^|(%u*):(%d*):(%d*):([^|]*)$")
        if not hclass or (hclass ~= "" and not CLASSES[hclass]) or (hguild ~= "" and not Model.Valid("g", hguild)) then return nil end
    end
    mapID, minute = tonumber(mapID), tonumber(minute)
    if not mapID or mapID < 1 or mapID > 100000 or not minute then return nil end
    out.name, out.class, out.minute, out.mapID = name, class ~= "" and class or nil, minute, mapID
    out.guild = guild ~= "" and guild or nil
    out.x = cx ~= "" and tonumber(cx) / 1000 or nil
    out.y = out.x and cy ~= "" and tonumber(cy) / 1000 or nil
    if not out.y then out.x = nil end
    local me = out.me or {}
    out.me = me
    me.class, me.race, me.level, me.guild = Person({ class = hclass, race = tonumber(hrace), level = tonumber(hlevel), guild = hguild })
    out.shared = rest ~= ""
    return out
end

function Model.ClaimAdmit(limits, hunter, day)
    local limit = limits[hunter]
    if not limit or limit.day ~= day then
        if not limit then
            limits.count = (limits.count or 0) + 1
            if limits.count > Model.LIMITS then
                for key in pairs(limits) do limits[key] = nil end
                limits.count = 1
            end
            limit = {}
            limits[hunter] = limit
        end
        limit.day, limit.claims = day, 0
    end
    if limit.claims >= Model.CLAIM_DAILY then return false end
    limit.claims = limit.claims + 1
    return true
end

local function Move(map, main, key, name)
    local item = map[main]
    if not item or map[key] then return end
    item.name = name
    map[key], map[main] = item, nil
end

function Model.AdoptHunter(data, name, own)
    local key = type(name) == "string" and name:lower()
    local main = key and Model.Main(key)
    if not main then return false end
    local board = Model.Board(data)
    local known = board.all.hunters[main]
    if not known and not data.people[main] then return false end
    if known and known.me and not own then return false end
    for _, period in ipairs(PERIODS) do
        Move(board[period].hunters, main, key, name)
        local prev = board[period .. "Prev"]
        if prev then Move(prev.hunters, main, key, name) end
    end
    Move(data.people, main, key, name)
    Move(data.hall.ranks, main, key, name)
    for _, row in ipairs(data.takedowns.rows) do
        if row.hk == main then row.h, row.hk = name, key end
    end
    return true
end

function Model.DayCount(data, name, minute)
    local hunter = Model.Board(data).all.hunters[name:lower()]
    return hunter and hunter.day == math_floor(minute / 1440) and hunter.dayCount or 0
end

function Model.Person(data, name, info, now)
    local display = Model.Display("p", name)
    if not display or not Model.Valid("p", display) or type(now) ~= "number" then return nil end
    Model.Board(data)
    local key = display:lower()
    local person = data.people[key]
    if not person then
        if data.peopleCount >= Model.PEOPLE then
            local oldest, at
            for other, item in pairs(data.people) do
                if not at or item.at < at then oldest, at = other, item.at end
            end
            if oldest then
                data.people[oldest] = nil
                data.peopleCount = data.peopleCount - 1
            end
        end
        person = { name = display }
        data.people[key] = person
        data.peopleCount = data.peopleCount + 1
    end
    local class, race, level, guild = Person(info)
    person.class = class or person.class
    person.race = race or person.race
    person.level = level or person.level
    if type(info) == "table" then person.guild = guild end
    person.at = now
    return person
end

local function Count(map, key, limit)
    if map[key] then
        map[key] = map[key] + 1
        return
    end
    local size, low, lowKey = 0, nil, nil
    for other, value in pairs(map) do
        size = size + 1
        if not low or value < low then low, lowKey = value, other end
    end
    if size >= limit and lowKey ~= nil then map[lowKey] = nil end
    map[key] = 1
end

local function Hunter(bucket, key, name)
    local hunter = bucket.hunters[key]
    if hunter then return hunter end
    if bucket.count >= Model.HUNTER_KEEP then
        local victim, low, old
        for other, item in pairs(bucket.hunters) do
            if not item.me and (not victim or item.count < low or (item.count == low and item.last < old)) then victim, low, old = other, item.count, item.last end
        end
        if victim then
            bucket.hunters[victim] = nil
            bucket.count = bucket.count - 1
        end
    end
    hunter = { name = name, count = 0, confirmed = 0, last = -1, day = -1, dayCount = 0, best = 0, zones = {}, targets = {} }
    bucket.hunters[key] = hunter
    bucket.count = bucket.count + 1
    return hunter
end

local function Tally(bucket, row)
    local hunter = Hunter(bucket, row.hk, row.h)
    hunter.count = hunter.count + 1
    if row.ok then hunter.confirmed = hunter.confirmed + 1 end
    if row.m > hunter.last then hunter.last, hunter.lastTarget, hunter.lastClass = row.m, row.t, row.c end
    if row.me then hunter.me = true end
    local day = math_floor(row.m / 1440)
    if hunter.day ~= day then hunter.day, hunter.dayCount = day, 0 end
    hunter.dayCount = hunter.dayCount + 1
    if hunter.dayCount > hunter.best then hunter.best, hunter.bestDay = hunter.dayCount, day end
    if row.map then Count(hunter.zones, row.map, Model.ZONE_KEEP) end
    Mark(hunter.targets, row.k, row.t, row.c, Model.TARGET_KEEP)
    return hunter
end

function Model.Rank(count)
    local index = 0
    for slot, rank in ipairs(Model.RANKS) do
        if (count or 0) < rank.at then break end
        index = slot
    end
    return index, Model.RANKS[index], Model.RANKS[index + 1]
end

local function Record(records, kind, hunter, n, key)
    local item = records[kind]
    if item and item.n >= n then return end
    item = item or {}
    item.name, item.n, item.key = hunter.name, n, key
    records[kind] = item
end

local function Milestone(ranks, hk, hunter, minute)
    local index = Model.Rank(hunter.count)
    if index < Model.TOP_RANK then return end
    local entry = ranks[hk]
    if not entry then
        local size, victim, low, old = 0, nil, nil, nil
        for other, item in pairs(ranks) do
            size = size + 1
            if not victim or item.rank < low or (item.rank == low and item.at > old) then victim, low, old = other, item.rank, item.at end
        end
        if size >= Model.HALL_RANKS and victim then ranks[victim] = nil end
        entry = { name = hunter.name, rank = 0, at = minute }
        ranks[hk] = entry
    end
    if entry.rank < index then entry.name, entry.rank, entry.at = hunter.name, index, minute end
end

local function Remember(hall, row, week, month, all)
    local records = hall.records
    Record(records, "day", all, all.dayCount, all.day)
    if week then Record(records, "week", week, week.count, row.s) end
    if month then Record(records, "month", month, month.count, row.mo) end
    Mark(hall.hunted, row.k, row.t, row.c, Model.HALL_TARGETS)
    Milestone(hall.ranks, row.hk, all, row.m)
end

local function BucketOf(board, period, key)
    if period == "all" or board[period].key == key then return board[period] end
    local prev = board[period .. "Prev"]
    return prev and prev.key == key and prev or nil
end

local function Confirmed(board, row)
    for _, period in ipairs(PERIODS) do
        local bucket = BucketOf(board, period, period == "week" and row.s or row.mo)
        local hunter = bucket and bucket.hunters[row.hk]
        if hunter then hunter.confirmed = hunter.confirmed + 1 end
    end
end

function Model.Roll(board, period, key)
    local bucket = board[period]
    if period == "all" then return bucket end
    if period == "week" and key < bucket.key and bucket.key - key < Model.WEEK then bucket.key = key end
    if key <= bucket.key then return bucket end
    if bucket.key ~= -1 then board[period .. "Prev"] = bucket end
    bucket = Bucket(key)
    board[period] = bucket
    return bucket
end

local function SameTarget(a, b)
    return a == b or Model.Main(a) == b or Model.Main(b) == a
end

function Model.AddTakedown(data, claim)
    local board = Model.Board(data)
    local name = Model.Display("p", claim.target)
    local hunter = claim.hunter
    if not name or not Model.Valid("p", name) or type(hunter) ~= "string" or hunter == "" then return nil end
    if type(claim.minute) ~= "number" or type(claim.week) ~= "number" or type(claim.month) ~= "number" then return nil end
    Model.AdoptHunter(data, hunter, claim.own)
    local key, hk, minute, mapID = name:lower(), hunter:lower(), claim.minute, claim.map
    local rows = data.takedowns.rows
    local confirm = false
    for index = 1, #rows do
        local row = rows[index]
        if math_abs(row.m - minute) <= Model.CLAIM_REPEAT and SameTarget(row.k, key) then
            if row.hk == hk then return nil end
            if math_abs(row.m - minute) <= Model.CONFIRM and row.map == mapID then confirm = true end
        end
    end
    if confirm then
        for index = 1, #rows do
            local row = rows[index]
            if math_abs(row.m - minute) <= Model.CONFIRM and SameTarget(row.k, key) and row.map == mapID and not row.ok then
                row.ok = true
                if not row.u then Confirmed(board, row) end
            end
        end
    end
    local book = data.takedowns
    book.head = book.head % Model.TAKEDOWNS + 1
    local x, y = claim.x, claim.y
    local row = {
        h = hunter, hk = hk, t = name, k = key, c = CLASSES[claim.class] and claim.class or nil,
        g = type(claim.guild) == "string" and Model.Valid("g", claim.guild) and claim.guild or nil,
        m = minute, map = type(mapID) == "number" and mapID or nil,
        x = type(x) == "number" and math_floor(x * 1000 + 0.5) / 1000 or nil,
        y = type(y) == "number" and math_floor(y * 1000 + 0.5) / 1000 or nil,
        s = claim.week, mo = claim.month, me = claim.own and true or nil, ok = confirm or nil,
        u = claim.unranked and true or nil,
    }
    rows[book.head] = row
    if row.u then return row end
    Model.Roll(board, "week", claim.week)
    Model.Roll(board, "month", claim.month)
    local weekBucket, monthBucket = BucketOf(board, "week", claim.week), BucketOf(board, "month", claim.month)
    local week = weekBucket and Tally(weekBucket, row)
    local month = monthBucket and Tally(monthBucket, row)
    Remember(data.hall, row, week, month, Tally(board.all, row))
    return row
end

local function ByHunter(a, b)
    if a.count ~= b.count then return a.count > b.count end
    if a.confirmed ~= b.confirmed then return a.confirmed > b.confirmed end
    if a.last ~= b.last then return a.last > b.last end
    return a.name < b.name
end
Model.ByHunter = ByHunter

local function Current(board, period, key)
    local bucket = board[period]
    if period ~= "all" and bucket.key ~= key then return nil end
    return bucket
end

function Model.Hunters(data, period, key, out)
    local bucket = Current(Model.Board(data), period, key)
    local count = 0
    if bucket then
        for _, hunter in pairs(bucket.hunters) do
            count = count + 1
            out[count] = hunter
        end
    end
    for index = count + 1, #out do out[index] = nil end
    table_sort(out, ByHunter)
    return count
end

function Model.HunterOf(data, period, key, name)
    local bucket = Current(Model.Board(data), period, key)
    return bucket and type(name) == "string" and Model.Find(bucket.hunters, name:lower()) or nil
end

function Model.Recent(data, out, limit, field, value, hunter)
    Model.Board(data)
    local book, count = data.takedowns, 0
    local rows, index = book.rows, book.head
    for _ = 1, #rows do
        if count >= limit then break end
        local row = rows[index]
        if not row then break end
        if (not field or row[field] == value) and (not hunter or row.hk == hunter) then
            count = count + 1
            out[count] = row
        end
        index = index - 1
        if index < 1 then index = #rows end
    end
    for slot = count + 1, #out do out[slot] = nil end
    return count
end

function Model.Taken(data, season, field, value)
    if type(value) ~= "string" then return 0, nil end
    Model.Board(data)
    local want = value:lower()
    local count, newest = 0, nil
    local rows = data.takedowns.rows
    for index = 1, #rows do
        local row = rows[index]
        local hit = false
        if row.s == season then
            if field == "g" then hit = row.g ~= nil and row.g:lower() == want else hit = Model.Covers(want, row.k) end
        end
        if hit then
            count = count + 1
            if not newest or row.m > newest.m then newest = row end
        end
    end
    return count, newest
end

local function Top(bucket)
    local best
    for _, hunter in pairs(bucket.hunters) do
        if not best or ByHunter(hunter, best) then best = hunter end
    end
    return best
end

function Model.TrimWeeks(log)
    local weeks = 0
    for index = #log, 1, -1 do
        if log[index].kind == "week" then
            weeks = weeks + 1
            if weeks > Model.TITLE_LOG then table_remove(log, index) end
        end
    end
end

local function Log(data, kind, key, best)
    local log = data.titleLog
    local hk = best.name:lower()
    log[#log + 1] = { kind = kind, key = key, name = best.name, hk = hk, count = best.count, confirmed = best.confirmed }
    if kind ~= "week" then return end
    Mark(data.hall.wins, hk, best.name, nil, Model.HALL_WINS)
    Model.TrimWeeks(log)
end

local function Logged(log, kind, key)
    for index = #log, 1, -1 do
        if log[index].kind == kind and log[index].key == key then return true end
    end
    return false
end

local function Winner(data, period, key, step)
    Model.Roll(data.board, period, key)
    local last = data.board[period .. "Prev"]
    if not last or last.key >= key then return nil end
    local best = Top(last)
    if best and not Logged(data.titleLog, period, last.key) then Log(data, period, last.key, best) end
    return last.key == key - step and best or nil
end

function Model.Titles(data, week, month, wanted)
    Model.Board(data)
    local titles, champion = data.titles, data.champion
    local weekSay, monthSay = false, false
    local lastWeek = type(titles) == "table" and titles.season == week - Model.WEEK
    if type(titles) ~= "table" or titles.season ~= week then
        weekSay = type(titles) == "table"
        local best = Winner(data, "week", week, Model.WEEK)
        titles = { season = week }
        if best then
            titles.hunter, titles.hunterKey, titles.count = best.name, best.name:lower(), best.count
        end
        if lastWeek and type(wanted) == "table" and type(wanted.name) == "string" then
            titles.wanted, titles.wantedKey, titles.wantedClass = wanted.name, wanted.name:lower(), wanted.class
        end
        data.titles = titles
    end
    if type(champion) ~= "table" or champion.season ~= month then
        monthSay = type(champion) == "table"
        local best = Winner(data, "month", month, 1)
        champion = { season = month }
        if best then
            champion.hunter, champion.hunterKey, champion.count = best.name, best.name:lower(), best.count
        end
        data.champion = champion
    end
    local board = data.board
    if board.weekPrev and board.weekPrev.key < titles.season then board.weekPrev = nil end
    if board.monthPrev and board.monthPrev.key < champion.season then board.monthPrev = nil end
    return titles, champion, weekSay and (titles.hunter ~= nil or titles.wanted ~= nil), monthSay and champion.hunter ~= nil
end

function Model.TitlesOf(data, name, months)
    for index = #months, 1, -1 do months[index] = nil end
    if type(name) ~= "string" then return 0 end
    Model.Board(data)
    local key = name:lower()
    for _, item in ipairs(data.titleLog) do
        if item.kind == "month" and Model.Covers(item.hk, key) then months[#months + 1] = item.key end
    end
    local win, main = data.hall.wins[key], Model.Main(key)
    local early = main and data.hall.wins[main]
    return (win and win.n or 0) + (early and early.n or 0)
end

function Model.Champions(data, kind, out)
    Model.Board(data)
    local count, log = 0, data.titleLog
    for index = #log, 1, -1 do
        if log[index].kind == kind then
            count = count + 1
            out[count] = log[index]
        end
    end
    for slot = count + 1, #out do out[slot] = nil end
    return count
end

local function ByRank(a, b)
    if a.rank ~= b.rank then return a.rank > b.rank end
    if a.at ~= b.at then return a.at < b.at end
    return a.name < b.name
end

function Model.TopRanks(data, out)
    Model.Board(data)
    local count = 0
    for _, item in pairs(data.hall.ranks) do
        count = count + 1
        out[count] = item
    end
    for slot = count + 1, #out do out[slot] = nil end
    table_sort(out, ByRank)
    return count
end

function Model.Favourite(map)
    local best, most
    for key, value in pairs(map) do
        local count = type(value) == "table" and value.n or value
        if not most or count > most or (count == most and tostring(key) < tostring(best)) then best, most = key, count end
    end
    return best, most or 0
end
