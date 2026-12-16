local SoundAlerter = SoundAlerter
local Model = SA_HitListModel
local Messaging = SA_Messaging
local HitList = SoundAlerter.HitList

HitList.SHARE_MIN, HitList.SHARE_MAX = 60, 900
HitList.ANSWER_MIN, HitList.ANSWER_MAX = 20, 300
HitList.ASK_MIN, HitList.ASK_MAX = 120, 900
HitList.ASK_WAIT = 1800
HitList.TOLD_GAP = 120
HitList.ECHO = 900

local want, ready, scheduled = {}, false, false
local toldAt, echoes = {}, {}
local coveredAt, askedBy = {}, {}
local heard, asked, missing, order, used = {}, {}, {}, {}, {}
local seenWeek, seenMonth, askAt

local function Sharing()
    local db = HitList.db
    return HitList:Mode() == "vote" and db ~= nil and db.hitListShareTakedowns ~= false
end

local function Release()
    scheduled = false
    if next(want) == nil then return end
    ready = true
    HitList:SendSoon()
end

local function Schedule(low, high)
    if ready or scheduled or next(want) == nil then return end
    scheduled = true
    C_Timer.After(math.random(low, high), Release)
end

local function Echo(id, name, voter, now)
    local echo = echoes[id]
    if not echo or now - echo.at > HitList.ECHO then
        echo = { at = now, voters = {}, names = {} }
        echoes[id] = echo
    end
    local key = name:lower()
    local before = echo.voters[voter]
    if before == key then return end
    if before then echo.names[before] = echo.names[before] - 1 end
    echo.voters[voter] = key
    echo.names[key] = (echo.names[key] or 0) + 1
end

local function Enough(id, key, now)
    local echo = echoes[id]
    if not echo or now - echo.at > HitList.ECHO then return false end
    local mine, other = echo.names[key] or 0, 0
    for name, count in pairs(echo.names) do
        if name ~= key and count > other then other = count end
    end
    return mine - other >= Model.AGREE
end

local function Newest(a, b)
    local letterA, keyA = Model.HistoryParts(a)
    local letterB, keyB = Model.HistoryParts(b)
    if letterA ~= letterB then return letterA == "m" end
    return keyA > keyB
end

local function Told(data, id)
    want[id] = nil
    local item = Model.TitleItem(data, Model.HistoryParts(id))
    if item then item.told = true end
end

function HitList:HistoryWaiting()
    return ready and next(want) ~= nil
end

function HitList:HistoryPart()
    if not ready then return nil end
    local data = self:Local()
    if not data or not Sharing() then
        self:ClearHistory()
        return nil
    end
    Model.Board(data)
    local now, count = GetTime(), 0
    for id in pairs(want) do
        local item = Model.TitleItem(data, Model.HistoryParts(id))
        if not item then
            want[id] = nil
        elseif Enough(id, item.hk, now) then
            Told(data, id)
        else
            count = count + 1
            order[count] = id
        end
    end
    for index = count + 1, #order do order[index] = nil end
    table.sort(order, Newest)
    local text = Model.EncodeHistory(data, order, used)
    if not text then
        for id in pairs(want) do want[id] = nil end
        ready = false
    end
    return text
end

function HitList:HistorySent()
    local data, now = self:Local(), GetTime()
    for _, id in ipairs(used) do
        Told(data, id)
        toldAt[id] = now
    end
    if next(want) == nil then ready = false end
end

function HitList:ClearHistory()
    for id in pairs(want) do want[id] = nil end
    ready = false
end

function HitList:OnHistory(text, voter)
    local count = Model.DecodeHistory(text, heard)
    if not count then return "rejected" end
    local data = self:Local()
    if not data or not voter then return "ignored" end
    local week, month = self:Season(), self:Month()
    local now, stamp, added = GetTime(), GetServerTime(), false
    for index = 1, count do
        local item = heard[index]
        if Model.Finished(item.letter, item.key, week, month) then
            Echo(item.id, item.name, voter, now)
            if Model.HearHistory(data, item, voter, stamp, week, month) then added = true end
        end
    end
    return added and "added" or "ignored"
end

local function Admit(voter, now)
    local last = askedBy[voter]
    if last and now - last < HitList.ECHO then return false end
    return true
end

function HitList:OnAsk(text, voter)
    local count = Model.DecodeAsk(text, asked)
    if not count then return "rejected" end
    local now = GetTime()
    local data = self:Local()
    if not data or not voter or not Sharing() or not Admit(voter, now) then return "ignored" end
    Model.Board(data)
    local week, month = self:Season(), self:Month()
    local answering = false
    for index = 1, count do
        local id = asked[index]
        local letter, key = Model.HistoryParts(id)
        if Model.Finished(letter, key, week, month) then
            coveredAt[id] = now
            echoes[id] = nil
            local told = toldAt[id]
            if (not told or now - told >= HitList.TOLD_GAP) and Model.TitleItem(data, letter, key) then
                want[id] = true
                answering = true
            end
        end
    end
    if not answering then return "ignored" end
    askedBy[voter] = now
    Schedule(HitList.ANSWER_MIN, HitList.ANSWER_MAX)
    return "added"
end

local function ShareNew(data, week, month)
    for _, item in ipairs(data.titleLog) do
        if not item.told and not item.shared then
            local id = Model.HistoryId(item.kind, item.key)
            if Model.Finished(string.sub(id, 1, 1), item.key, week, month) then want[id] = true end
        end
    end
    Schedule(HitList.SHARE_MIN, HitList.SHARE_MAX)
end

local function Ask(data, history, day, week, month, now)
    if not askAt then askAt = now + math.random(HitList.ASK_MIN, HitList.ASK_MAX) end
    if now < askAt or day < history.askDay or InCombatLockdown() then return end
    if Model.MissingHistory(data, week, month, missing) == 0 then
        history.askDay = day + 1
        return
    end
    local count, total = 0, #missing
    for index = 1, total do
        local id = missing[index]
        local covered = coveredAt[id]
        if not covered or now - covered > HitList.ASK_WAIT then
            count = count + 1
            missing[count] = id
        end
    end
    for index = count + 1, total do missing[index] = nil end
    if count > 0 and not HitList:SendQuiet(Model.EncodeAsk(missing)) then return end
    history.asks = history.asks + 1
    history.askDay = day + math.min(Model.ASK_MAX, 2 ^ (history.asks - 1))
end

function HitList:TickHistory()
    local data = self:Local()
    if not data then return end
    Model.Board(data)
    local history = Model.CheckedHistory(data)
    local week, _, unsure = self:Season()
    if unsure then return end
    local month, day, now = self:Month(), self:Day(), GetTime()
    if Model.SettleHistory(data, GetServerTime(), week, month) > 0 then
        history.asks, history.askDay = 0, day + 1
        self:Touch()
        if SoundAlerter.RefreshHitListPage then SoundAlerter:RefreshHitListPage() end
    end
    if history.week ~= week then
        history.askDay = history.week == week - Model.WEEK and day + 1 or day
        history.week, history.asks = week, 0
    end
    for id, echo in pairs(echoes) do
        if now - echo.at > HitList.ECHO then echoes[id] = nil end
    end
    for voter, at in pairs(askedBy) do
        if now - at > HitList.ECHO then askedBy[voter] = nil end
    end
    if not Sharing() then return self:ClearHistory() end
    local crownedWeek, crownedMonth = data.titles and data.titles.season, data.champion and data.champion.season
    if seenWeek ~= crownedWeek or seenMonth ~= crownedMonth then
        seenWeek, seenMonth = crownedWeek, crownedMonth
        ShareNew(data, week, month)
    end
    if Messaging.RealmReady() then Ask(data, history, day, week, month, now) end
end
