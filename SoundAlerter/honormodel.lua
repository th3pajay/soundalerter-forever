local Model = {}

Model.DAYS = 90
Model.DAY = 86400
Model.PACE_DAYS = 14
Model.BARS = 30
Model.RANGES = { 7, 30, 0 }
Model.CURRENCY = 1792
Model.SAMPLES = 600
Model.MERGE = 300
Model.CAP_SHOW = 0.6
Model.CAP_WARN = 0.9
Model.GOALS = 5
Model.GOAL_NAME = 40
Model.SPLIT = 2
Model.KILL_WINDOW = 1.5
Model.HONOR_FIELD = 7

local DAYS, DAY, SAMPLES, MERGE = Model.DAYS, Model.DAY, Model.SAMPLES, Model.MERGE
local floor = math.floor
local HONOR_FIELD = Model.HONOR_FIELD

function Model.Pattern(format)
    if type(format) ~= "string" or not format:find("%d", 1, true) and not format:find("%%%d+%$d") then return nil end
    local text = format:gsub("%%%d+%$", "%%")
    text = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    text = text:gsub("%%d", "(%%d+)")
    text = text:gsub("%%s", ".-")
    return "^" .. text .. "$"
end

function Model.Patterns(gain, gainNoRank, award)
    local list = {}
    local sources = { gain, gainNoRank, award }
    for index = 1, 3 do
        local pattern = Model.Pattern(sources[index])
        if pattern then list[#list + 1] = pattern end
    end
    return list
end

function Model.Parse(patterns, message)
    if type(message) ~= "string" then return nil end
    for index = 1, #patterns do
        local amount = message:match(patterns[index])
        if amount then return tonumber(amount) end
    end
    local last = message:match("(%d+)%D*$")
    if last then return tonumber(last) end
    return nil
end

function Model.DayOf(at, offset)
    return floor((at + (offset or 0)) / DAY)
end

local function newWallet()
    return { at = {}, value = {}, head = 0, count = 0, day = {}, close = {} }
end

function Model.Store(saved)
    saved = saved or {}
    saved.day = saved.day or {}
    saved.bg = saved.bg or {}
    saved.world = saved.world or {}
    saved.before = saved.before or 0
    saved.gains = saved.gains or 0
    saved.best = saved.best or 0
    saved.wallet = saved.wallet or newWallet()
    saved.goals = saved.goals or {}
    local old = saved.goal
    if old then
        saved.goal = nil
        if type(old.target) == "number" and old.target > 0 then Model.AddGoal(saved, "Honor goal", old.target) end
    end
    return saved
end

local function slotFor(store, day)
    local slot = day % DAYS + 1
    local held = store.day[slot]
    if held ~= day and (held == nil or held < day) then
        if held then store.before = store.before + (store.bg[slot] or 0) + (store.world[slot] or 0) end
        store.day[slot], store.bg[slot], store.world[slot] = day, 0, 0
    end
    return slot
end

function Model.Add(store, day, amount, world)
    if type(amount) ~= "number" or amount == 0 then return false end
    local slot = slotFor(store, day)
    if world then
        store.world[slot] = math.max(0, store.world[slot] + amount)
    else
        store.bg[slot] = math.max(0, store.bg[slot] + amount)
    end
    store.gains = math.max(0, store.gains + amount)
    if not store.since or day < store.since then store.since = day end
    return true
end

function Model.DayTotal(store, day)
    local slot = day % DAYS + 1
    if store.day[slot] ~= day then return 0, 0 end
    return store.bg[slot] or 0, store.world[slot] or 0
end

function Model.Settle(store, day, honor, seen)
    if type(honor) ~= "number" then return false end
    if honor > store.best then store.best = honor end
    return Model.Add(store, day, honor - (seen or 0), false)
end

local function honorOf(record)
    return record.me and record.me[HONOR_FIELD] or 0
end
Model.HonorOf = honorOf

function Model.Record(store, at, value, day)
    local wallet = store.wallet
    local count, head = wallet.count, wallet.head
    local values, ats = wallet.value, wallet.at
    if count > 0 then
        local last = values[head]
        if last == value then return false end
        if count > 1 and at - ats[head] < MERGE then
            local before = values[(head - 2) % SAMPLES + 1]
            if (value > last) == (last > before) then
                values[head], ats[head] = value, at
                local slot = day % DAYS + 1
                wallet.day[slot], wallet.close[slot] = day, value
                return true
            end
        end
    end
    head = head % SAMPLES + 1
    ats[head], values[head] = at, value
    wallet.head = head
    if count < SAMPLES then wallet.count = count + 1 end
    local slot = day % DAYS + 1
    wallet.day[slot], wallet.close[slot] = day, value
    return true
end

function Model.Balance(store)
    local wallet = store and store.wallet
    if not wallet or wallet.count == 0 then return nil end
    return wallet.value[wallet.head]
end

function Model.NewSeries()
    return { at = {}, value = {}, count = 0, base = nil }
end

function Model.Series(store, from, offset, out)
    out = out or Model.NewSeries()
    offset = offset or 0
    local ats, values = out.at, out.value
    local count, base = 0, nil
    local wallet = store and store.wallet
    if wallet and wallet.count > 0 then
        local first = (wallet.head - wallet.count) % SAMPLES + 1
        local oldestDay = Model.DayOf(wallet.at[first], offset)
        local days, closes = wallet.day, wallet.close
        for day = oldestDay - DAYS + 1, oldestDay - 1 do
            local slot = day % DAYS + 1
            if days[slot] == day then
                local at = (day + 1) * DAY - offset - 1
                if from and at < from then
                    base = closes[slot]
                else
                    count = count + 1
                    ats[count], values[count] = at, closes[slot]
                end
            end
        end
        local wAt, wValue = wallet.at, wallet.value
        for step = 0, wallet.count - 1 do
            local index = (first - 1 + step) % SAMPLES + 1
            local at = wAt[index]
            if from and at < from then
                base = wValue[index]
            else
                count = count + 1
                ats[count], values[count] = at, wValue[index]
            end
        end
    end
    for extra = count + 1, out.count do ats[extra], values[extra] = nil, nil end
    out.count, out.base = count, base
    return out
end

function Model.ValueAt(series, at)
    local count = series.count
    if count == 0 or series.at[1] > at then return series.base end
    local low, high = 1, count
    while low < high do
        local mid = floor((low + high + 1) / 2)
        if series.at[mid] <= at then low = mid else high = mid - 1 end
    end
    return series.value[low]
end

function Model.Bars(history, map, limit, out)
    out = out or {}
    for index = #out, 1, -1 do out[index] = nil end
    limit = limit or Model.BARS
    if not history then return out end
    for index = 1, #history do
        local record = history[index]
        if map == nil or map == "all" or record.map == map then
            out[#out + 1] = record
            if #out >= limit then break end
        end
    end
    return out
end

function Model.Split(record)
    local honor = honorOf(record)
    if record.split ~= Model.SPLIT then return honor, nil end
    local kills = record.kills
    kills = type(kills) == "number" and math.max(0, math.min(kills, honor)) or 0
    return honor, kills, honor - kills
end

function Model.NewKills()
    return { lineAt = nil, lineAmount = 0, killAt = nil, owed = 0 }
end

function Model.KillLine(kills, now, amount)
    if kills.owed > 0 and now - kills.killAt <= Model.KILL_WINDOW then
        kills.owed = kills.owed - 1
        return true
    end
    kills.owed = 0
    kills.lineAt, kills.lineAmount = now, amount
    return false
end

function Model.KillCount(kills, now, gained)
    if gained <= 0 then return 0 end
    local moved = 0
    if kills.lineAt and now - kills.lineAt <= Model.KILL_WINDOW then
        moved = kills.lineAmount
        gained = gained - 1
    end
    kills.lineAt, kills.lineAmount = nil, 0
    if gained > 0 then
        if not kills.killAt or now - kills.killAt > Model.KILL_WINDOW then kills.owed = 0 end
        kills.owed, kills.killAt = kills.owed + gained, now
    end
    return moved
end

function Model.Pace(store, today, days)
    days = days or Model.PACE_DAYS
    local since = store.since
    if not since or since > today then return nil end
    local count = math.min(days, today - since + 1)
    local sum = 0
    for day = today - count + 1, today do
        local bg, world = Model.DayTotal(store, day)
        sum = sum + bg + world
    end
    return sum / count, count
end

function Model.Cut(text, limit)
    if #text <= limit then return text end
    local stop = limit
    while stop > 0 do
        local byte = text:byte(stop + 1)
        if not byte or byte < 0x80 or byte >= 0xC0 then break end
        stop = stop - 1
    end
    return text:sub(1, stop)
end

function Model.AddGoal(store, name, cost)
    cost = tonumber(cost)
    if not cost or cost <= 0 then return false end
    cost = floor(cost + 0.5)
    local goals = store.goals
    if #goals >= Model.GOALS then return false end
    name = type(name) == "string" and name:match("^%s*(.-)%s*$") or ""
    if name == "" then name = Model.Short(cost) .. " honor" end
    name = Model.Cut(name, Model.GOAL_NAME)
    local index = #goals + 1
    while index > 1 and goals[index - 1].cost > cost do
        goals[index] = goals[index - 1]
        index = index - 1
    end
    goals[index] = { name = name, cost = cost }
    return true
end

function Model.RemoveGoal(store, index)
    local goals = store.goals
    if not goals[index] then return false end
    table.remove(goals, index)
    return true
end

function Model.GoalDays(balance, cost, mean)
    if balance >= cost then return 0 end
    if not mean or mean <= 0 then return nil end
    return math.ceil((cost - balance) / mean)
end

function Model.CapState(balance, cap)
    if not balance or not cap or cap <= 0 then return nil end
    return cap - balance, balance >= cap * Model.CAP_WARN
end

function Model.Summary(store, history, today, offset, out)
    out = out or {}
    local bg, world = Model.DayTotal(store, today)
    local todaySum, week = bg + world, 0
    for day = today - 6, today do
        local b, w = Model.DayTotal(store, day)
        week = week + b + w
    end
    local since = store.since or (today + 1)
    local honor, seconds, n, best = 0, 0, 0, store.best or 0
    if history then
        for index = 1, #history do
            local record = history[index]
            local value = honorOf(record)
            if value > best then best = value end
            if n < Model.BARS then
                n = n + 1
                honor = honor + value
                seconds = seconds + (record.length or 0)
            end
            local day = Model.DayOf(record.at or 0, offset)
            if day < since then
                if day == today then todaySum = todaySum + value end
                if day > today - 7 then week = week + value end
            end
        end
    end
    out.today, out.week, out.best = todaySum, week, best
    out.perMatch = n > 0 and honor / n or nil
    out.perHour = seconds > 0 and honor / (seconds / 3600) or nil
    out.matches = n
    return out
end

function Model.Nice(top)
    if not top or top <= 0 then return 1, 1 end
    local power = 10 ^ floor(math.log10(top))
    local steps = { 1, 2, 2.5, 5, 10 }
    for index = 1, #steps do
        local step = steps[index] * power
        if step * 4 >= top then return step, math.ceil(top / step) * step end
    end
    return 10 * power, math.ceil(top / (10 * power)) * 10 * power
end

function Model.Short(value)
    value = value or 0
    if value >= 1000000 then return string.format("%.1fm", value / 1000000) end
    if value >= 10000 then return string.format("%.1fk", value / 1000) end
    return tostring(floor(value + 0.5))
end

function Model.Comma(value)
    local text = tostring(floor((value or 0) + 0.5))
    local sign, digits = text:match("^(-?)(%d+)$")
    if not digits then return text end
    local head = #digits % 3
    local out = head > 0 and digits:sub(1, head) or ""
    for index = head + 1, #digits, 3 do
        out = out .. (out ~= "" and "," or "") .. digits:sub(index, index + 2)
    end
    return sign .. out
end

do
    Model.SNAP_DAYS = 30
    Model.SNAP_WEEK = 7
    Model.SNAP_CALENDAR = 14
    Model.SNAP_MIN = 3
    Model.SNAP_EARNERS = 5
    Model.snapshotBuilds = 0
    local SPAN, WEEK, CALENDAR, MIN, EARNERS = Model.SNAP_DAYS, Model.SNAP_WEEK, Model.SNAP_CALENDAR, Model.SNAP_MIN, Model.SNAP_EARNERS
    local ceil = math.ceil

    local function newDays(count)
        local days = {}
        for index = 1, count do days[index] = { bg = 0, kills = 0, world = 0, total = 0 } end
        return days
    end

    local function newSnapshot()
        return {
            build = 0,
            span = newDays(SPAN),
            today = { goal = {} },
            sources = {},
            earners = { rows = {}, pool = {} },
            calendar = {},
        }
    end

    local snapshots = setmetatable({}, { __mode = "k" })
    local EMPTY = Model.Store({})
    local NO_HISTORY = {}

    local function earnerRow(earners, name)
        local rows, pool = earners.rows, earners.pool
        for index = 1, #rows do
            if rows[index].map == name then return rows[index] end
        end
        local row = pool[#rows + 1]
        if not row then
            row = {}
            pool[#rows + 1] = row
        end
        row.map, row.n, row.honor, row.seconds = name, 0, 0, 0
        rows[#rows + 1] = row
        return row
    end

    local function byEarning(a, b)
        if a.ranked ~= b.ranked then return a.ranked end
        if a.ranked and a.perHour ~= b.perHour then return a.perHour > b.perHour end
        if a.n ~= b.n then return a.n > b.n end
        return a.map < b.map
    end

    local function build(out, store, history, today, offset)
        out.build = out.build + 1
        Model.snapshotBuilds = Model.snapshotBuilds + 1
        local span = out.span
        local since = store.since
        for index = 1, SPAN do
            local day = span[index]
            local bg, world = Model.DayTotal(store, today - index + 1)
            day.bg, day.kills, day.world = bg, 0, world
        end
        local earners = out.earners
        local rows = earners.rows
        for index = #rows, 1, -1 do rows[index] = nil end
        local matchesToday, bestToday = 0, 0
        for index = 1, #history do
            local record = history[index]
            local honor, kills = Model.Split(record)
            local day = Model.DayOf(record.at or 0, offset)
            local slot = today - day + 1
            local entry = slot >= 1 and slot <= SPAN and span[slot] or nil
            if entry then
                if since == nil or day < since then entry.bg = entry.bg + honor end
                if kills then entry.kills = entry.kills + kills end
            end
            if slot == 1 then
                matchesToday = matchesToday + 1
                if honor > bestToday then bestToday = honor end
            end
            local row = earnerRow(earners, record.map or "?")
            row.n = row.n + 1
            row.honor = row.honor + honor
            row.seconds = row.seconds + (record.length or 0)
        end
        local bg30, kills30, world30 = 0, 0, 0
        local paceSum, paceCount, prevSum, prevCount = 0, 0, 0, 0
        local calTotal, calPlayed, calMax, weekMax = 0, 0, 0, 0
        local reach = since and (today - since + 1) or 0
        for index = 1, SPAN do
            local day = span[index]
            if day.kills > day.bg then day.kills = day.bg end
            day.bg = day.bg - day.kills
            day.total = day.bg + day.kills + day.world
            bg30, kills30, world30 = bg30 + day.bg, kills30 + day.kills, world30 + day.world
            if index <= Model.PACE_DAYS and index <= reach then
                paceSum, paceCount = paceSum + day.total, paceCount + 1
            end
            if index >= 2 and index <= Model.PACE_DAYS + 1 and index <= reach then
                prevSum, prevCount = prevSum + day.total, prevCount + 1
            end
            if index <= CALENDAR then
                calTotal = calTotal + day.total
                if day.total > 0 then calPlayed = calPlayed + 1 end
                if day.total > calMax then calMax = day.total end
            end
            if index <= WEEK and day.total > weekMax then weekMax = day.total end
        end
        local pace = paceCount > 0 and paceSum / paceCount or nil
        local first = span[1]
        local now = out.today
        now.total, now.bg, now.kills, now.world = first.total, first.bg, first.kills, first.world
        now.average = prevCount > 0 and prevSum / prevCount or nil
        now.delta = now.average and now.average > 0 and (first.total - now.average) / now.average or nil
        now.pace = pace
        now.matches, now.best = matchesToday, bestToday
        local balance = Model.Balance(store)
        local cap = store.wallet and store.wallet.cap
        now.balance, now.cap = balance, cap
        local left, warn = Model.CapState(balance, cap)
        now.capLeft, now.capWarn = left, warn
        now.capShown = left ~= nil and balance >= cap * Model.CAP_SHOW
        now.capDays = left and left > 0 and pace and pace > 0 and ceil(left / pace) or nil
        local goal, goals = now.goal, store.goals or NO_HISTORY
        goal.name, goal.cost, goal.left, goal.days, goal.fraction, goal.index = nil, nil, nil, nil, nil, nil
        now.goalCount = #goals
        for index = 1, #goals do
            local item = goals[index]
            if (balance or 0) < item.cost then
                goal.name, goal.cost, goal.index = item.name, item.cost, index
                goal.left = item.cost - (balance or 0)
                goal.days = Model.GoalDays(balance or 0, item.cost, pace)
                goal.fraction = item.cost > 0 and (balance or 0) / item.cost or 0
                break
            end
        end
        local sources = out.sources
        sources.bg, sources.kills, sources.world = bg30, kills30, world30
        sources.total = bg30 + kills30 + world30
        sources.max = weekMax
        local calendar = out.calendar
        calendar.total, calendar.played, calendar.max = calTotal, calPlayed, calMax
        calendar.average = calTotal / CALENDAR
        for index = 1, #rows do
            local row = rows[index]
            row.ranked = row.n >= MIN and row.seconds > 0
            row.perHour = row.seconds > 0 and row.honor / (row.seconds / 3600) or 0
            row.perMatch = row.n > 0 and row.honor / row.n or 0
            row.length = row.n > 0 and row.seconds / row.n or 0
        end
        table.sort(rows, byEarning)
        for index = #rows, EARNERS + 1, -1 do rows[index] = nil end
        earners.best = rows[1] and rows[1].ranked and rows[1] or nil
        earners.matches = #history
    end

    function Model.Snapshot(store, history, today, offset, version)
        store = store or EMPTY
        history = history or NO_HISTORY
        local cached = snapshots[store]
        if not cached then
            cached = { out = newSnapshot() }
            snapshots[store] = cached
        elseif cached.history == history and cached.head == history[1] and cached.count == #history
            and cached.today == today and cached.version == version and cached.offset == offset then
            return cached.out
        end
        cached.history, cached.head, cached.count = history, history[1], #history
        cached.today, cached.version, cached.offset = today, version, offset
        build(cached.out, store, history, today, offset)
        return cached.out
    end
end

SA_HonorModel = Model

SA_Honor = {}

do
local Tracker = SA_Honor
local Plain = SA_COMPAT.Plain
local version, day, offset = 0, nil, nil
local patterns, listener, match, frame, stored, lastKills
local walletRead, watching, watchingKills = false, false, false
local kills = Model.NewKills()

local function Saved()
    local profile = SoundAlerter.db1 and SoundAlerter.db1.profile
    return profile and profile.statistics
end

local function Bump()
    version = version + 1
    if listener then listener() end
end

function Tracker.Day(now)
    now = now or time()
    if offset then
        local current = Model.DayOf(now, offset)
        if current == day then return day, offset end
    end
    offset = now - time(date("!*t", now))
    day = Model.DayOf(now, offset)
    return day, offset
end

function Tracker.Store()
    local saved = Saved()
    local honor = saved.honor
    if honor and honor == stored then return honor end
    stored = Model.Store(honor)
    saved.honor = stored
    return stored
end

function Tracker.Version()
    return version
end

function Tracker.Listen(fn)
    listener = fn
end

function Tracker.AddGoal(name, cost)
    if not Model.AddGoal(Tracker.Store(), name, cost) then return false end
    Bump()
    return true
end

function Tracker.RemoveGoal(index)
    if not Model.RemoveGoal(Tracker.Store(), index) then return false end
    Bump()
    return true
end

function Tracker.Read(out, history, matches)
    local saved = Saved()
    out.honor = saved and saved.honor and Tracker.Store() or nil
    out.now = time()
    out.today, out.offset = Tracker.Day(out.now)
    out.honorVersion, out.matches = version, matches
    out.honorSnapshot = Model.Snapshot(out.honor, history, out.today, out.offset, version)
    return out
end

local function OnGain(message)
    message = Plain(message)
    if type(message) ~= "string" then return end
    patterns = patterns or Model.Patterns(COMBATLOG_HONORGAIN, COMBATLOG_HONORGAIN_NO_RANK, COMBATLOG_HONORAWARD)
    local amount = Model.Parse(patterns, message)
    if not amount or amount <= 0 then return end
    if match and match.bgCaptured then return end
    if not Model.Add(Tracker.Store(), Tracker.Day(), amount, not match) then return end
    if match then
        match.honorSeen = (match.honorSeen or 0) + amount
        if Model.KillLine(kills, GetTime(), amount) then match.honorKills = (match.honorKills or 0) + amount end
    end
    Bump()
end

local function SessionKills()
    if not GetPVPSessionStats then return nil end
    local ok, count = pcall(GetPVPSessionStats)
    count = ok and Plain(count) or nil
    return type(count) == "number" and count or nil
end

local function OnKills()
    local count = SessionKills()
    if not count then return end
    local gained = lastKills and count - lastKills or 0
    lastKills = count
    if gained <= 0 or not match or match.bgCaptured then return end
    local moved = Model.KillCount(kills, GetTime(), gained)
    if moved > 0 then
        match.honorKills = (match.honorKills or 0) + moved
        Bump()
    end
end

local function Balance(quantity)
    local now = time()
    if Model.Record(Tracker.Store(), now, quantity, Tracker.Day(now)) then Bump() end
end

local function OnCurrency(currency, quantity)
    if Plain(currency) ~= Model.CURRENCY then return end
    quantity = Plain(quantity)
    if type(quantity) == "number" then Balance(quantity) end
end

local function ReadWallet()
    if walletRead then return end
    local api = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
    if not api then return end
    local ok, info = pcall(api, Model.CURRENCY)
    if not ok or type(info) ~= "table" then return end
    local quantity, cap = Plain(info.quantity), Plain(info.maxQuantity)
    if type(quantity) ~= "number" or type(cap) ~= "number" or cap <= 0 then return end
    walletRead = true
    Tracker.Store().wallet.cap = cap
    Balance(quantity)
end

local ON = { CHAT_MSG_COMBAT_HONOR_GAIN = OnGain, CURRENCY_DISPLAY_UPDATE = OnCurrency, PLAYER_PVP_KILLS_CHANGED = OnKills }

local function Listening(on, event)
    pcall(on and frame.RegisterEvent or frame.UnregisterEvent, frame, event)
end

local function CountKills(on)
    if on == watchingKills then return end
    watchingKills = on
    if on then
        kills = Model.NewKills()
        lastKills = SessionKills()
    end
    Listening(on, "PLAYER_PVP_KILLS_CHANGED")
end

function Tracker.Follow(on, current)
    match = on and current and current.kind == "battleground" and current or nil
    if on and not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event, ...) ON[event](...) end)
    end
    if on ~= watching then
        watching = on
        Listening(on, "CHAT_MSG_COMBAT_HONOR_GAIN")
        Listening(on, "CURRENCY_DISPLAY_UPDATE")
    end
    if on then ReadWallet() end
    CountKills(match ~= nil and not match.bgCaptured)
end

function Tracker.Settle(record, current)
    CountKills(false)
    record.split = Model.SPLIT
    if (current.honorKills or 0) > 0 then record.kills = current.honorKills end
    Model.Settle(Tracker.Store(), Tracker.Day(record.at), record.me[Model.HONOR_FIELD], current.honorSeen)
    Bump()
end
end

do
local SoundAlerter = SoundAlerter
local Tracker, Honor, BG = SA_Honor, Model, SA_BGResult
local HV = {
    DAY = Honor.DAY,
    KPI_LABELS = { "Today", "This week", "Per match", "Per BG hour", "Best match" },
    RANGES = { { 7, "7 days" }, { 30, "30 days" }, { 0, "All" } },
    GAP = 6,
    KPI_HEIGHT = 40,
    DISC = "Interface\\AddOns\\SoundAlerter\\Textures\\circle",
    AXIS = 40,
    RIGHT = 6,
    HEAD = 24,
    A_HEIGHT = 150,
    B_HEIGHT = 110,
    FOOT = 16,
    LEGEND = 16,
    LINE = 2,
    DOT = 6,
    BUCKET = 2,
    GRID = 6,
    RAIL_MIN = 200,
    RAIL_MAX = 250,
    RAIL_SHARE = 0.34,
    STACK = 600,
    CARD_HEIGHT = 62,
    PAD = 8,
    CAP_BAR = 4,
    GOAL_TITLE = 20,
    GOAL_ROW = 40,
    GOAL_TRACK = 6,
    GOAL_LINE = 16,
    ADD_HEIGHT = 22,
    COST_WIDTH = 58,
    REMOVE = 16,
    DASH = 5,
    DASH_GAP = 3,
    BG_SLACK = 60,
    REFRESH_DELAY = 0.2,
    KIND_BG = 1,
    KIND_WORLD = 2,
    KIND_SPEND = 3,
}
local HC = {
    KILL = { 1, 0.49, 0.04 },
    BONUS = { 1, 0.82, 0 },
    WORLD = { 0.435, 0.659, 1 },
    SPEND = { 1, 0.36, 0.36 },
    SOLID = { 0.604, 0.478, 0.333 },
    LOSS = { 1, 0.36, 0.36 },
    TRACK = { 0.059, 0.067, 0.082 },
    WARN_FILL = { 0.165, 0.141, 0.063 },
}
HV.KIND_COLOR = { HC.KILL, HC.WORLD, HC.SPEND }
local HONOR_EMPTY_STORE = Honor.Store({})
local NO_MATCHES = {}
local honorUI = { range = 30, map = "all" }

local function honorPool(state, name, parent, color, alpha, layer, texture)
    local pool = state[name]
    local used = pool.used + 1
    pool.used = used
    local region = pool[used]
    if not region then
        region = SoundAlerter.Page.Kit.Paint(parent, color, alpha, layer)
        if texture then region:SetTexture(texture) end
        pool[used] = region
    end
    return region
end

local function honorPools(state, ...)
    for index = 1, select("#", ...) do
        local pool = state[select(index, ...)]
        for slot = pool.used + 1, pool.shown do pool[slot]:Hide() end
        pool.shown = pool.used
    end
end

local function honorBegin(state, ...)
    for index = 1, select("#", ...) do state[select(index, ...)].used = 0 end
end

local function honorRect(region, parent, x, y, w, h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    region:SetSize(math.max(1, w), math.max(1, h))
    region:Show()
end

local function honorAxis(state, plot, gridName, labelName, width, height, top)
    local step, ceiling = Honor.Nice(top)
    local Kit = SoundAlerter.Page.Kit
    local lines, labels = state[gridName], state[labelName]
    local used = 0
    local value = 0
    while value <= ceiling + 1e-6 and used < HV.GRID do
        used = used + 1
        local y = height - value / ceiling * height
        local line = lines[used]
        if not line then
            line = Kit.Paint(plot, Kit.COLOR.line, 1, "BACKGROUND")
            lines[used] = line
        end
        honorRect(line, plot, HV.AXIS, y, width, 1)
        local label = labels[used]
        if not label then
            label = Kit.Text(plot, 10, Kit.COLOR.muted, "RIGHT")
            label:SetWidth(HV.AXIS - 6)
            labels[used] = label
        end
        label:ClearAllPoints()
        label:SetPoint("RIGHT", plot, "TOPLEFT", HV.AXIS - 6, -y)
        label:SetText(Honor.Short(value))
        label:Show()
        value = value + step
    end
    for index = used + 1, #lines do
        lines[index]:Hide()
        labels[index]:Hide()
    end
    return ceiling
end

local function honorChip(list, index, parent, onClick)
    local chip = list[index]
    if chip then return chip end
    chip = SoundAlerter.Page.Kit.MakeChip(parent, "", function() onClick(list[index]) end)
    chip.frame:SetHeight(HV.HEAD - 4)
    list[index] = chip
    return chip
end

local function honorHover(plot, find, show)
    local index
    local function track(self)
        local scale = self:GetEffectiveScale()
        local x = GetCursorPosition() / scale - (self:GetLeft() or 0)
        local found = find(x)
        if found == index then return end
        index = found
        if found then show(self, found) else SoundAlerter.Page.Kit.HideTip() end
    end
    plot:EnableMouse(true)
    plot:SetScript("OnEnter", function(self)
        index = nil
        self:SetScript("OnUpdate", track)
    end)
    plot:SetScript("OnLeave", function(self)
        self:SetScript("OnUpdate", nil)
        index = nil
        SoundAlerter.Page.Kit.HideTip()
    end)
end

local function nearest(xs, count, x)
    if count == 0 then return nil end
    local low, high = 1, count
    while low < high do
        local mid = math.floor((low + high) / 2)
        if xs[mid] < x then low = mid + 1 else high = mid end
    end
    if low > 1 and math.abs(xs[low - 1] - x) < math.abs(xs[low] - x) then low = low - 1 end
    return low
end

local function honorResultText(record)
    local result = record.result
    if result == "won" then return "|cff3ddc97Victory|r" end
    if result == "lost" then return "|cffff5c5cDefeat|r" end
    return "Match over"
end

local function matchAround(history, at)
    for index = 1, #history do
        local record = history[index]
        local ends = record.at or 0
        if ends + HV.BG_SLACK < at then return nil end
        if at >= ends - (record.length or 0) - HV.BG_SLACK then return record end
    end
    return nil
end

local function showStep(state, plot, index)
    local kind, gain = state.drawKind[index], state.drawGain[index]
    local title
    if kind == HV.KIND_SPEND then
        title = "|cffff5c5cSpent " .. Honor.Comma(-gain) .. "|r"
    elseif kind == HV.KIND_WORLD then
        title = "|cff6fa8ffWorld PvP|r · +" .. Honor.Comma(gain)
    else
        local record = matchAround(state.history, state.drawAt[index])
        title = (record and (honorResultText(record) .. " · " .. (record.map or "?")) or "Battleground") .. " · +" .. Honor.Comma(gain)
    end
    SoundAlerter.Page.Kit.ShowTip(plot, title, date("%d %b %H:%M", state.drawAt[index]) .. " · balance " .. Honor.Comma(state.drawValue[index]))
end

local function showBar(state, plot, index)
    local record = state.list[index]
    if not record then return end
    local honor, kills, bonus = Honor.Split(record)
    local body = kills and ("Kills " .. kills .. " + bonus " .. bonus) or "Saved before the kill split fix"
    local hours = (record.length or 0) / 3600
    if hours > 0 then body = body .. "\n" .. math.floor(honor / hours + 0.5) .. " honor per hour" end
    SoundAlerter.Page.Kit.ShowTip(plot, honorResultText(record) .. " · " .. (record.map or "?") .. " · +" .. honor, (record.when or "") .. "\n" .. body)
end

function Tracker.Build(frame, page)
    local state = SoundAlerter.Page.Kit.WatchWidth({ frame = frame, page = page, built = false, height = 0, width = 0, pending = false }, frame, page)
    local queued = false
    local function redraw()
        queued = false
        if frame:IsVisible() then page:Refresh() end
    end
    state.changed = function()
        if queued or not state.built then return end
        queued = true
        C_Timer.After(HV.REFRESH_DELAY, redraw)
    end
    frame:HookScript("OnShow", function() Tracker.Listen(state.changed) end)
    frame:HookScript("OnHide", function() Tracker.Listen(nil) end)
    return state
end

local function newGoalRow(state, card)
    local Kit = SoundAlerter.Page.Kit
    local row = {}
    row.name = Kit.Text(card, 11.5, Kit.COLOR.text)
    row.have = Kit.Text(card, 10.5, Kit.COLOR.muted, "RIGHT")
    row.track = Kit.Paint(card, HC.TRACK, 1, "ARTWORK")
    row.fill = Kit.Paint(card, HC.KILL, 1, "OVERLAY")
    row.eta = Kit.Text(card, 10, Kit.COLOR.muted)
    local remove = CreateFrame("Button", nil, card)
    remove:SetSize(HV.REMOVE, HV.REMOVE)
    local fill = Kit.Paint(remove, Kit.COLOR.line, 1)
    fill:SetAllPoints(remove)
    local mark = Kit.Text(remove, 11, Kit.COLOR.muted, "CENTER")
    mark:SetPoint("CENTER", remove, "CENTER", 0, 0)
    mark:SetText("x")
    remove:SetScript("OnClick", function()
        if row.index and Tracker.RemoveGoal(row.index) then state.page:Refresh() end
    end)
    SA_MenuFX.Press(remove, fill, mark)
    row.remove = remove
    return row
end

local function fillHonor(state)
    local Kit = SoundAlerter.Page.Kit
    local frame, page = state.frame, state.page
    state.built = true
    state.kpis, state.rangeChips, state.mapChips, state.maps, state.list, state.goalRows = {}, {}, {}, {}, {}, {}
    state.series = Honor.NewSeries()
    state.summary = {}
    state.drawX, state.drawAt, state.drawValue, state.drawGain, state.drawKind = {}, {}, {}, {}, {}
    state.drawCount, state.barCount, state.barSlot = 0, 0, 1
    for _, name in ipairs({ "hz", "vt", "fill", "dots", "cap", "kill", "bonus", "tick" }) do state[name] = { used = 0, shown = 0 } end
    state.gridA, state.labelA, state.gridB, state.labelB = {}, {}, {}, {}

    local card = Kit.Box(frame)
    state.card = card
    state.cardWarn = Kit.Paint(card, HC.WARN_FILL, 1, "BORDER")
    state.cardWarn:SetAllPoints(card)
    state.balance = Kit.Text(card, 22, Kit.COLOR.text)
    state.balance:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD + 2, -HV.PAD)
    state.balanceLabel = Kit.Text(card, 10.5, Kit.COLOR.muted)
    state.balanceLabel:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD + 2, -(HV.PAD + 28))
    state.capTrack = Kit.Paint(card, HC.TRACK, 1, "ARTWORK")
    state.capFill = Kit.Paint(card, HC.KILL, 1, "OVERLAY")

    for index = 1, #HV.KPI_LABELS do
        local tile = Kit.Box(frame)
        tile.value = Kit.Text(tile, 15, Kit.COLOR.text)
        tile.value:SetPoint("TOPLEFT", tile, "TOPLEFT", 7, -5)
        tile.label = Kit.Text(tile, 10.5, index == #HV.KPI_LABELS and HC.BONUS or Kit.COLOR.muted)
        tile.label:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 7, 5)
        tile.label:SetText(HV.KPI_LABELS[index])
        state.kpis[index] = tile
    end

    local goals = Kit.Box(frame)
    state.goalCard = goals
    state.goalTitle = Kit.Text(goals, 10.5, Kit.COLOR.accent)
    state.goalTitle:SetPoint("TOPLEFT", goals, "TOPLEFT", HV.PAD, -HV.PAD)
    state.goalTitle:SetText("GOALS")
    state.goalNote = Kit.Text(goals, 10.5, Kit.COLOR.muted)
    state.goalTotal = Kit.Text(goals, 10.5, Kit.COLOR.muted)
    state.goalName = Kit.MakeText(goals, {}, function() end)
    state.goalCost = Kit.MakeText(goals, {}, function() end)
    state.goalAdd = Kit.MakeButton(goals, "Add", function()
        local nameBox, costBox = state.goalName.frame, state.goalCost.frame
        if not Tracker.AddGoal(nameBox:GetText(), (costBox:GetText() or ""):gsub("%D", "")) then return end
        nameBox:SetText("")
        costBox:SetText("")
        page:Refresh()
    end)
    state.goalAdd.frame:SetHeight(HV.ADD_HEIGHT)
    state.goalAdd.frame:SetWidth(46)

    state.titleA = Kit.Text(frame, 10.5, Kit.COLOR.accent)
    state.titleA:SetText("HONOR POINTS")
    for index, range in ipairs(HV.RANGES) do
        local chip = honorChip(state.rangeChips, index, frame, function(own)
            honorUI.range = own.range
            page:Refresh()
        end)
        chip.range = range[1]
        chip:SetLabel(range[2])
    end
    state.plotA = CreateFrame("Frame", nil, frame)
    state.paceLabel = Kit.Text(state.plotA, 10.5, HC.BONUS, "RIGHT")
    state.capLabel = Kit.Text(state.plotA, 10, HC.BONUS)
    state.fromLabel = Kit.Text(state.plotA, 10, Kit.COLOR.muted)
    state.nowLabel = Kit.Text(state.plotA, 10, Kit.COLOR.muted, "RIGHT")
    state.nowLabel:SetText("now")
    state.legendA = Kit.Text(frame, 10.5, Kit.COLOR.muted)
    state.legendA:SetText("|cffff7d0aBattlegrounds|r   |cff6fa8ffWorld PvP|r   |cffff5c5cSpent|r   |cff3ddc97Won|r   |cffff5c5cLost|r")
    state.emptyA = Kit.Text(frame, 12, Kit.COLOR.muted)
    state.emptyA:SetText("Your Honor Points are drawn from the next change.")
    honorHover(state.plotA, function(x) return nearest(state.drawX, state.drawCount, x) end, function(plot, index) showStep(state, plot, index) end)

    state.titleB = Kit.Text(frame, 10.5, Kit.COLOR.accent)
    state.titleB:SetText("PER MATCH")
    state.plotB = CreateFrame("Frame", nil, frame)
    state.avgLine = Kit.Paint(state.plotB, Kit.COLOR.text, 0.45, "OVERLAY")
    state.avgLabel = Kit.Text(state.plotB, 10, Kit.COLOR.text)
    state.legendB = Kit.Text(frame, 10.5, Kit.COLOR.muted)
    state.legendB:SetText("|cffff7d0aKills|r   |cffffd100Bonus|r   |cffff5c5cLost match bonus|r   |cff9a7a55Before the fix|r")
    state.emptyB = Kit.Text(frame, 12, Kit.COLOR.muted)
    state.emptyB:SetText("No battlegrounds yet. Each match adds a bar when it ends.")
    honorHover(state.plotB, function(x)
        if state.barCount == 0 then return nil end
        local slot = math.floor((x - HV.AXIS) / state.barSlot)
        local index = Honor.BARS - slot
        if index < 1 or index > state.barCount then return nil end
        return index
    end, function(plot, index) showBar(state, plot, index) end)
end

local function placeBalance(state, width)
    local Kit = SoundAlerter.Page.Kit
    local card = state.card
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 0, 0)
    card:SetSize(width, HV.CARD_HEIGHT)
    local balance = Honor.Balance(state.store)
    local cap = state.store.wallet.cap
    local left, warn = Honor.CapState(balance, cap)
    state.balanceLabel:SetWidth(width - HV.PAD * 2 - 2)
    state.cardWarn:SetShown(warn == true)
    Kit.Tint(state.balanceLabel, warn and HC.BONUS or Kit.COLOR.muted)
    if not balance then
        state.balance:SetText("-")
        state.balanceLabel:SetText("Honor Points · shown after the next change")
    elseif left then
        state.balance:SetText(Honor.Comma(balance))
        state.balanceLabel:SetText("Honor Points · " .. (warn and "only " or "") .. Honor.Comma(math.max(0, left)) .. " to cap")
    else
        state.balance:SetText(Honor.Comma(balance))
        state.balanceLabel:SetText("Honor Points")
    end
    local barWidth = width - HV.PAD * 2
    local barY = HV.CARD_HEIGHT - HV.PAD - HV.CAP_BAR
    if balance and cap and cap > 0 then
        honorRect(state.capTrack, card, HV.PAD, barY, barWidth, HV.CAP_BAR)
        Kit.Tint(state.capFill, warn and HC.BONUS or HC.KILL)
        honorRect(state.capFill, card, HV.PAD, barY, barWidth * math.min(1, balance / cap), HV.CAP_BAR)
        state.capFill:SetShown(balance > 0)
    else
        state.capTrack:Hide()
        state.capFill:Hide()
    end
    return HV.CARD_HEIGHT + HV.GAP
end

local function placeHonorKpis(state, width, y)
    local summary = state.summary
    local half = (width - HV.GAP) / 2
    local values = {
        Honor.Short(summary.today),
        Honor.Short(summary.week),
        summary.perMatch and Honor.Short(summary.perMatch) or "-",
        summary.perHour and Honor.Short(summary.perHour) or "-",
        summary.best > 0 and Honor.Short(summary.best) or "-",
    }
    local count = #state.kpis
    for index, tile in ipairs(state.kpis) do
        local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
        local full = index == count and count % 2 == 1
        tile:ClearAllPoints()
        tile:SetSize(full and width or half, HV.KPI_HEIGHT)
        tile:SetPoint("TOPLEFT", state.frame, "TOPLEFT", full and 0 or column * (half + HV.GAP), -(y + row * (HV.KPI_HEIGHT + HV.GAP)))
        tile.value:SetText(values[index])
    end
    local rows = math.ceil(count / 2)
    return y + rows * (HV.KPI_HEIGHT + HV.GAP)
end

local function placeGoals(state, settings, width, y)
    local Kit = SoundAlerter.Page.Kit
    local card = state.goalCard
    local goals = state.store.goals
    local balance = Honor.Balance(state.store) or 0
    local mean = Honor.Pace(state.store, settings.today)
    local inner = width - HV.PAD * 2
    local rowY = HV.PAD + HV.GOAL_TITLE
    local rows = state.goalRows
    local sum = 0
    for index = 1, #goals do
        local goal = goals[index]
        local row = rows[index]
        if not row then
            row = newGoalRow(state, card)
            rows[index] = row
        end
        row.index = index
        sum = sum + goal.cost
        local done = balance >= goal.cost
        row.remove:ClearAllPoints()
        row.remove:SetPoint("TOPRIGHT", card, "TOPRIGHT", -HV.PAD, -rowY)
        row.remove:Show()
        row.have:ClearAllPoints()
        row.have:SetPoint("TOPRIGHT", card, "TOPRIGHT", -(HV.PAD + HV.REMOVE + 4), -(rowY + 2))
        row.have:SetText(Honor.Comma(math.min(balance, goal.cost)) .. " / " .. Honor.Comma(goal.cost))
        row.have:Show()
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD, -(rowY + 1))
        row.name:SetWidth(math.max(20, inner - HV.REMOVE - 8 - row.have:GetStringWidth()))
        row.name:SetText(goal.name)
        row.name:Show()
        honorRect(row.track, card, HV.PAD, rowY + 18, inner, HV.GOAL_TRACK)
        Kit.Tint(row.fill, done and Kit.COLOR.on or HC.KILL)
        honorRect(row.fill, card, HV.PAD, rowY + 18, inner * math.min(1, balance / goal.cost), HV.GOAL_TRACK)
        row.fill:SetShown(balance > 0)
        row.eta:ClearAllPoints()
        row.eta:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD, -(rowY + 27))
        row.eta:SetWidth(inner)
        if done then
            Kit.Tint(row.eta, Kit.COLOR.on)
            row.eta:SetText("Ready to buy")
        else
            Kit.Tint(row.eta, Kit.COLOR.muted)
            local days = Honor.GoalDays(balance, goal.cost, mean)
            local text = Honor.Comma(goal.cost - balance) .. " to go"
            row.eta:SetText(days and (text .. " · about " .. days .. (days == 1 and " day" or " days")) or text)
        end
        row.eta:Show()
        rowY = rowY + HV.GOAL_ROW
    end
    for index = #goals + 1, #rows do
        local row = rows[index]
        row.index = nil
        row.name:Hide()
        row.have:Hide()
        row.track:Hide()
        row.fill:Hide()
        row.eta:Hide()
        row.remove:Hide()
    end
    state.goalNote:ClearAllPoints()
    state.goalTotal:ClearAllPoints()
    state.goalNote:SetWidth(inner)
    state.goalTotal:SetWidth(inner)
    if #goals == 0 then
        state.goalNote:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD, -rowY)
        state.goalNote:SetText("Add an item and its honor cost.")
        state.goalNote:Show()
        rowY = rowY + HV.GOAL_LINE
    else
        state.goalNote:Hide()
    end
    if #goals > 1 then
        state.goalTotal:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD, -rowY)
        local days = Honor.GoalDays(balance, sum, mean)
        local text = "All " .. #goals .. ": " .. Honor.Comma(sum)
        if balance >= sum then
            text = text .. " · you can buy them all"
        elseif days then
            text = text .. " · about " .. days .. (days == 1 and " day" or " days")
        end
        state.goalTotal:SetText(text)
        state.goalTotal:Show()
        rowY = rowY + HV.GOAL_LINE
    else
        state.goalTotal:Hide()
    end
    local nameBox, costBox, add = state.goalName.frame, state.goalCost.frame, state.goalAdd.frame
    if #goals < Honor.GOALS then
        local addWidth = add:GetWidth()
        nameBox:ClearAllPoints()
        nameBox:SetPoint("TOPLEFT", card, "TOPLEFT", HV.PAD, -(rowY + 2))
        nameBox:SetSize(math.max(40, inner - HV.COST_WIDTH - addWidth - 8), HV.ADD_HEIGHT)
        costBox:ClearAllPoints()
        costBox:SetPoint("TOPLEFT", nameBox, "TOPRIGHT", 4, 0)
        costBox:SetSize(HV.COST_WIDTH, HV.ADD_HEIGHT)
        add:ClearAllPoints()
        add:SetPoint("TOPLEFT", costBox, "TOPRIGHT", 4, 0)
        nameBox:Show()
        costBox:Show()
        add:Show()
        rowY = rowY + HV.ADD_HEIGHT + 4
    else
        nameBox:Hide()
        costBox:Hide()
        add:Hide()
    end
    local height = rowY + HV.PAD - 2
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 0, -y)
    card:SetSize(width, height)
    return y + height + HV.GAP
end

local function placeHead(state, title, chips, active, x0, y, width)
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0, -(y + 5))
    local x = x0 + width
    for index = #chips, 1, -1 do
        local chip = chips[index]
        if chip.visible ~= false then
            x = x - chip.frame:GetWidth()
            chip.frame:ClearAllPoints()
            chip.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x, -y)
            chip:Set(active(chip))
            x = x - 4
        end
    end
    return y + HV.HEAD
end

local function collapse(state, series, plotWidth, start, span, base)
    local xs, ats, values, gains, kinds = state.drawX, state.drawAt, state.drawValue, state.drawGain, state.drawKind
    local history = state.history
    local cursor = #history
    local count, previous = 0, base
    for index = 1, series.count do
        local at, value = series.at[index], series.value[index]
        local x = HV.AXIS + math.min(1, math.max(0, (at - start) / span)) * plotWidth
        local kind = HV.KIND_SPEND
        if value >= previous then
            while cursor > 0 and (history[cursor].at or 0) + HV.BG_SLACK < at do cursor = cursor - 1 end
            local record = history[cursor]
            kind = (record and at >= (record.at or 0) - (record.length or 0) - HV.BG_SLACK) and HV.KIND_BG or HV.KIND_WORLD
        end
        if count > 0 and x - xs[count] < HV.BUCKET and kinds[count] == kind then
            gains[count] = gains[count] + value - previous
            values[count], ats[count] = value, at
        else
            count = count + 1
            xs[count], ats[count], values[count], gains[count], kinds[count] = x, at, value, value - previous, kind
        end
        previous = value
    end
    for extra = count + 1, state.drawCount do
        xs[extra], ats[extra], values[extra], gains[extra], kinds[extra] = nil, nil, nil, nil, nil
    end
    state.drawCount = count
    return count
end

local function placeChartA(state, settings, x0, width, y)
    local Kit = SoundAlerter.Page.Kit
    local store = state.store
    local plot = state.plotA
    local range = honorUI.range
    local from = range > 0 and ((settings.today - range + 1) * HV.DAY - settings.offset) or nil
    local series = Honor.Series(store, from, settings.offset, state.series)
    honorBegin(state, "hz", "vt", "fill", "dots", "cap")
    if series.count == 0 and not series.base then
        state.drawCount = 0
        plot:Hide()
        state.legendA:Hide()
        state.capLabel:Hide()
        honorPools(state, "hz", "vt", "fill", "dots", "cap")
        state.emptyA:ClearAllPoints()
        state.emptyA:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0, -y)
        state.emptyA:Show()
        return y + 24
    end
    state.emptyA:Hide()
    local plotWidth = width - HV.AXIS - HV.RIGHT
    local height = HV.A_HEIGHT
    plot:ClearAllPoints()
    plot:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0, -y)
    plot:SetSize(width, height + HV.FOOT)
    plot:Show()
    local now = settings.now
    local base = series.base or series.value[1]
    local start = from or series.at[1]
    local span = math.max(1, now - start)
    local top = base
    for index = 1, series.count do if series.value[index] > top then top = series.value[index] end end
    local cap = store.wallet.cap
    local showCap = cap and cap > 0 and top >= cap * Honor.CAP_SHOW
    local ceiling = honorAxis(state, plot, "gridA", "labelA", plotWidth, height, showCap and cap or math.max(top, 1))
    local function Y(value) return height - math.min(value, ceiling) / ceiling * height end
    local count = collapse(state, series, plotWidth, start, span, base)
    local xs, values, kinds = state.drawX, state.drawValue, state.drawKind
    local prevX, prevY = HV.AXIS, Y(base)
    for index = 1, count + 1 do
        local x = index <= count and xs[index] or (HV.AXIS + plotWidth)
        honorRect(honorPool(state, "fill", plot, HC.KILL, 0.1, "BACKGROUND"), plot, prevX, prevY, x - prevX, height - prevY)
        honorRect(honorPool(state, "hz", plot, HC.KILL, 1, "ARTWORK"), plot, prevX, prevY - HV.LINE / 2, x - prevX + HV.LINE / 2, HV.LINE)
        if index <= count then
            local y2 = Y(values[index])
            local upper, lower = math.min(prevY, y2), math.max(prevY, y2)
            local vertical = honorPool(state, "vt", plot, HC.KILL, 1, "ARTWORK")
            Kit.Tint(vertical, HV.KIND_COLOR[kinds[index]])
            honorRect(vertical, plot, x - HV.LINE / 2, upper - HV.LINE / 2, HV.LINE, lower - upper + HV.LINE)
            prevX, prevY = x, y2
        end
    end
    local history = state.history
    for index = 1, #history do
        local record = history[index]
        local at = record.at or 0
        if at < start then break end
        local value = Honor.ValueAt(series, at) or base
        local dot = honorPool(state, "dots", plot, Kit.COLOR.on, 1, "OVERLAY", HV.DISC)
        Kit.Tint(dot, record.result == "lost" and HC.LOSS or Kit.COLOR.on)
        local x = HV.AXIS + math.min(1, (at - start) / span) * plotWidth
        honorRect(dot, plot, x - HV.DOT / 2, Y(value) - HV.DOT / 2, HV.DOT, HV.DOT)
    end
    if showCap then
        local capY = Y(cap)
        for x = HV.AXIS, HV.AXIS + plotWidth - HV.DASH, HV.DASH + HV.DASH_GAP do
            honorRect(honorPool(state, "cap", plot, HC.BONUS, 0.8, "OVERLAY"), plot, x, capY, HV.DASH, 1)
        end
        state.capLabel:ClearAllPoints()
        state.capLabel:SetPoint("BOTTOMLEFT", plot, "TOPLEFT", HV.AXIS + 4, -capY + 2)
        state.capLabel:SetText("Cap " .. Honor.Comma(cap))
        state.capLabel:Show()
    else
        state.capLabel:Hide()
    end
    honorPools(state, "hz", "vt", "fill", "dots", "cap")
    local mean = Honor.Pace(store, settings.today)
    if mean and mean > 0 and not showCap then
        state.paceLabel:ClearAllPoints()
        state.paceLabel:SetPoint("TOPRIGHT", plot, "TOPLEFT", HV.AXIS + plotWidth, -2)
        state.paceLabel:SetText("about " .. Honor.Short(mean) .. " a day")
        state.paceLabel:Show()
    else
        state.paceLabel:Hide()
    end
    state.fromLabel:ClearAllPoints()
    state.fromLabel:SetPoint("TOPLEFT", plot, "TOPLEFT", HV.AXIS, -(height + 3))
    state.fromLabel:SetText(range > 0 and (range .. " days ago") or date("%d %b", start))
    state.nowLabel:ClearAllPoints()
    state.nowLabel:SetPoint("TOPRIGHT", plot, "TOPLEFT", HV.AXIS + plotWidth, -(height + 3))
    y = y + height + HV.FOOT
    state.legendA:ClearAllPoints()
    state.legendA:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0 + HV.AXIS, -y)
    state.legendA:Show()
    return y + HV.LEGEND + HV.GAP
end

local function placeChartB(state, settings, x0, width, y)
    local Kit = SoundAlerter.Page.Kit
    local maps = BG.Maps(settings.bg, state.maps)
    local valid = honorUI.map == "all"
    for index = 1, #maps do if maps[index] == honorUI.map then valid = true end end
    if not valid then honorUI.map = "all" end
    local chips = state.mapChips
    local used = 0
    if #maps > 1 then
        for index = 0, #maps do
            used = used + 1
            local chip = honorChip(chips, used, state.frame, function(own)
                honorUI.map = own.map
                state.page:Refresh()
            end)
            chip.map = index == 0 and "all" or maps[index]
            chip:SetLabel(index == 0 and "All" or BG.ShortMap(maps[index]))
            chip.visible = true
            chip.frame:Show()
        end
    end
    for index = used + 1, #chips do
        chips[index].visible = false
        chips[index].frame:Hide()
    end
    y = placeHead(state, state.titleB, chips, function(chip) return chip.map == honorUI.map end, x0, y, width)
    local list = Honor.Bars(state.history, honorUI.map, Honor.BARS, state.list)
    honorBegin(state, "kill", "bonus", "tick")
    local plot = state.plotB
    state.barCount = #list
    if #list == 0 then
        plot:Hide()
        state.legendB:Hide()
        honorPools(state, "kill", "bonus", "tick")
        state.emptyB:ClearAllPoints()
        state.emptyB:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0, -y)
        state.emptyB:Show()
        return y + 24
    end
    state.emptyB:Hide()
    local plotWidth = width - HV.AXIS - HV.RIGHT
    local height = HV.B_HEIGHT
    plot:ClearAllPoints()
    plot:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0, -y)
    plot:SetSize(width, height + 6)
    plot:Show()
    local top, sum = 1, 0
    for index = 1, #list do
        local honor = Honor.HonorOf(list[index])
        sum = sum + honor
        if honor > top then top = honor end
    end
    local ceiling = honorAxis(state, plot, "gridB", "labelB", plotWidth, height, top)
    local function Y(value) return height - math.min(value, ceiling) / ceiling * height end
    local slot = plotWidth / Honor.BARS
    state.barSlot = slot
    local barWidth = math.max(1, slot - 2)
    for index = 1, #list do
        local record = list[index]
        local x = HV.AXIS + (Honor.BARS - index) * slot + 1
        local honor, kills = Honor.Split(record)
        local lost = record.result == "lost"
        if kills then
            if kills > 0 then
                local killBar = honorPool(state, "kill", plot, HC.KILL, 1, "ARTWORK")
                Kit.Tint(killBar, HC.KILL)
                honorRect(killBar, plot, x, Y(kills), barWidth, height - Y(kills))
            end
            if honor > kills then
                local bonus = honorPool(state, "bonus", plot, HC.BONUS, 1, "ARTWORK")
                Kit.Tint(bonus, lost and HC.LOSS or HC.BONUS, lost and 0.6 or 1)
                honorRect(bonus, plot, x, Y(honor), barWidth, Y(kills) - Y(honor))
            end
        elseif honor > 0 then
            local solid = honorPool(state, "kill", plot, HC.SOLID, 1, "ARTWORK")
            Kit.Tint(solid, HC.SOLID)
            honorRect(solid, plot, x, Y(honor), barWidth, height - Y(honor))
        end
        local tick = honorPool(state, "tick", plot, Kit.COLOR.on, 1, "ARTWORK")
        Kit.Tint(tick, lost and HC.LOSS or Kit.COLOR.on)
        honorRect(tick, plot, x, height + 3, barWidth, 2)
    end
    honorPools(state, "kill", "bonus", "tick")
    local average = sum / #list
    honorRect(state.avgLine, plot, HV.AXIS, Y(average), plotWidth, 1)
    state.avgLabel:ClearAllPoints()
    state.avgLabel:SetPoint("BOTTOMLEFT", plot, "TOPLEFT", HV.AXIS + 4, -Y(average) + 2)
    state.avgLabel:SetText("average " .. Honor.Short(average))
    y = y + height + 6 + 4
    state.legendB:ClearAllPoints()
    state.legendB:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x0 + HV.AXIS, -y)
    state.legendB:Show()
    return y + HV.LEGEND
end

function Tracker.Update(state, settings, width)
    if not state.built then fillHonor(state) end
    local version, matches = settings.honorVersion or 0, settings.matches or 0
    local key = version .. "|" .. matches .. "|" .. width .. "|" .. honorUI.range .. "|" .. honorUI.map .. "|" .. (settings.today or 0)
    if key == state.key then return state.height end
    state.key, state.width, state.honorVersion = key, width, version
    state.layouts = (state.layouts or 0) + 1
    state.store = settings.honor or HONOR_EMPTY_STORE
    state.history = settings.bg and settings.bg.history or NO_MATCHES
    Honor.Summary(state.store, state.history, settings.today, settings.offset, state.summary)
    local stacked = width < HV.STACK
    local rail = stacked and width or math.max(HV.RAIL_MIN, math.min(HV.RAIL_MAX, math.floor(width * HV.RAIL_SHARE)))
    local left = placeBalance(state, rail)
    left = placeHonorKpis(state, rail, left)
    left = placeGoals(state, settings, rail, left)
    local x0 = stacked and 0 or rail + HV.GAP
    local chartWidth = width - x0
    local y = stacked and left or 0
    y = placeHead(state, state.titleA, state.rangeChips, function(chip) return chip.range == honorUI.range end, x0, y, chartWidth)
    y = placeChartA(state, settings, x0, chartWidth, y)
    y = placeChartB(state, settings, x0, chartWidth, y)
    state.height = (stacked and y or math.max(left, y)) + HV.GAP
    return state.height
end
end
