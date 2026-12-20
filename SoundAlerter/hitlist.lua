local SoundAlerter = SoundAlerter
local Model = SA_HitListModel
local Messaging = SA_Messaging
local Plain = SA_COMPAT.Plain

local HitList = {}
SoundAlerter.HitList = HitList

HitList.TICK = 60
HitList.FIRST = 150
HitList.SPREAD = 600
HitList.AGAIN = 2 * 3600
HitList.JITTER = 600
HitList.PART_GAP = 11
HitList.PART_RETRY = 20
HitList.SOON = 1
HitList.CLAIM_KEEP = 540
HitList.RECEIVE = 10
HitList.SENDER_LIMIT = 12
HitList.SENDER_SPAN = 60
HitList.NOTIFY_GAP = 1
HitList.NAMESAKES = 5
HitList.MODES = { off = true, view = true, vote = true }
HitList.REPORT_SPACING = 300

local SETTINGS = { "watchlistEnabled", "watchNamesText", "watchGuildsText", "hitListGlobal", "hitListGlobalAlerts", "hitListMigrated", "hitListRevenge", "hitListKillReports", "hitListLocked", "hitListStripPositionX", "hitListStripPositionY", "hitListShareTakedowns", "hitListWantedRange", "hitListNews", "hitListWaypoint", "hitListTooltips", "hitListMapIcons" }

local EMPTY = setmetatable({}, { __newindex = function() error("read-only", 2) end })
local active, ticker = false, nil
local store
local ranked, names, guilds = {}, {}, {}
local topPlayer
local others = false
local builtVersion, version, setsVersion, shownSets = -1, 0, 0, -1
local nextAnnounce = 0
local senderKeys, senderKeyCount = {}, 0
local earlyKeys = {}
local decoded = {}
local queue = { parts = {}, at = 1, again = {}, claims = {}, waiting = false }
local notifyPending = false
local counters = { merged = 0, rejected = 0, sent = 0, kills = 0, claims = 0 }
local localData
local intel = 0
local reportSeen, reportSaid = {}, {}
local kill = {}
local POINTED = { "target", "mouseover" }
local VOTES = { V = true, U = true }

local function Today()
    return SA_GlobalSight.Day(GetServerTime())
end

local function Say(text)
    SoundAlerter:Print(text)
end

local function RealmKey()
    local realm = Plain(GetRealmName and GetRealmName())
    local faction = Plain(UnitFactionGroup and UnitFactionGroup("player"))
    if not realm or not faction then return nil end
    return realm .. "|" .. faction
end

local function Store()
    if store then return store end
    local global = SoundAlerter.db1 and SoundAlerter.db1.global
    local key = RealmKey()
    if not global or not key then return nil end
    local root = global.hitList
    if type(root) ~= "table" then
        root = {}
        global.hitList = root
    end
    local guid = Plain(UnitGUID and UnitGUID("player"))
    Model.AdoptRealm(root, key, guid)
    store = Model.Check(root[key])
    root[key] = store
    Model.StampRealm(store, guid)
    Model.Prune(store, Today())
    return store
end

function HitList:Local()
    if localData then return localData end
    local global = SoundAlerter.db1 and SoundAlerter.db1.global
    local key = RealmKey()
    if not global or not key then return nil end
    local root = global.hitListLocal
    if type(root) ~= "table" then
        root = {}
        global.hitListLocal = root
    end
    local guid = Plain(UnitGUID and UnitGUID("player"))
    Model.AdoptRealm(root, key, guid)
    localData = Model.CheckLocal(root[key])
    root[key] = localData
    Model.StampRealm(localData, guid)
    Model.AdoptHunter(localData, SA_EnemyUnit.Name("player"), true)
    return localData
end

function HitList:Day()
    return Today()
end

function HitList:Intel()
    return intel
end

function HitList:Touch()
    intel = intel + 1
end

function HitList:Trail(key, mapID, x, y, at)
    local data = self:Local()
    if not data or type(key) ~= "string" then return false end
    local minute = math.floor((type(at) == "number" and at or time()) / 60)
    if not Model.AddPoint(data, key, mapID, x, y, minute) then return false end
    intel = intel + 1
    if self.OnTrail then self:OnTrail(key) end
    return true
end

function HitList:Points(name, since, out)
    local data = self:Local()
    local key = SA_Watchlist.Normalize(name, false)
    if not data or not key then
        for index = #out, 1, -1 do out[index] = nil end
        return 0
    end
    return Model.Points(data, SoundAlerter:WatchSeenKey(key), since, out)
end

local function OwnKey()
    return Model.OWN
end

local function Char()
    return Plain(UnitGUID and UnitGUID("player"))
end

local function NameHash(name)
    return string.sub(SA_UpdateCheck.Sha256("SAW1" .. name:lower()), 1, 12)
end

local function VoterKey(sender)
    local key = senderKeys[sender]
    if key then return key end
    local full = Messaging.FullName(sender) or sender
    if type(full) ~= "string" or full == "" then return nil end
    key = NameHash(full)
    if senderKeyCount >= 2000 then
        senderKeys, senderKeyCount, earlyKeys = {}, 0, {}
    end
    senderKeys[sender] = key
    senderKeyCount = senderKeyCount + 1
    return key
end

local function FullVoter(sender, voter, entry)
    if not entry or entry.votes[voter] ~= nil then return end
    local main = Messaging.MainName(sender)
    if not main or main == Messaging.FullName(sender) then return end
    local early = earlyKeys[sender]
    if not early then
        early = NameHash(main)
        earlyKeys[sender] = early
    end
    Model.Rekey(entry, early, voter)
end

local function SameKeys(old, new)
    for key in pairs(new) do if not old[key] then return false end end
    for key in pairs(old) do if not new[key] then return false end end
    return true
end

local function Rebuild()
    if not store then
        if builtVersion ~= -1 then
            builtVersion = -1
            for index = #ranked, 1, -1 do ranked[index] = nil end
            names, guilds, topPlayer, others = {}, {}, nil, false
            version, setsVersion = version + 1, setsVersion + 1
        end
        return
    end
    if builtVersion == store.version then return end
    builtVersion = store.version
    others = Model.Others(store)
    Model.Ranked(store, ranked)
    local newNames, newGuilds = {}, {}
    topPlayer = nil
    for index = 1, math.min(#ranked, Model.SHOW) do
        local entry = ranked[index]
        if entry.score > 0 then
            local key = entry.name:lower()
            if entry.kind == "p" then
                newNames[key] = entry
                topPlayer = topPlayer or entry
            else
                newGuilds[key] = entry
            end
        end
    end
    version = version + 1
    if SameKeys(names, newNames) and SameKeys(guilds, newGuilds) then
        for key, entry in pairs(newNames) do names[key] = entry end
        for key, entry in pairs(newGuilds) do guilds[key] = entry end
        return
    end
    names, guilds = newNames, newGuilds
    setsVersion = setsVersion + 1
end

local function Notify(now)
    Rebuild()
    if now or shownSets ~= setsVersion then
        shownSets = setsVersion
        if SoundAlerter.RefreshWatched then SoundAlerter:RefreshWatched(true) end
        if SoundAlerter.RefreshGlobalMarks then SoundAlerter:RefreshGlobalMarks() end
    end
    if SoundAlerter.RefreshHitListPage then SoundAlerter:RefreshHitListPage() end
end

local function NotifyLater()
    notifyPending = false
    Notify(false)
end

local function Changed(now)
    if now then
        Notify(true)
        return
    end
    if notifyPending then return end
    notifyPending = true
    C_Timer.After(HitList.NOTIFY_GAP, NotifyLater)
end

function HitList:Mode()
    local db = self.db
    if not db or not db.watchlistEnabled then return "off" end
    if not db.globalSightings or not Messaging.Supported() then return "off" end
    local mode = db.hitListGlobal
    return HitList.MODES[mode] and mode or "view"
end

function HitList:WantedMode()
    local db = self.db
    local mode = db and db.hitListGlobal
    return HitList.MODES[mode] and mode or "view"
end

function HitList:GlobalSets()
    if not active then return EMPTY, EMPTY, 0, 0, nil end
    Rebuild()
    return names, guilds, setsVersion, version, topPlayer
end

function HitList:Global(name)
    if not active or type(name) ~= "string" then return nil end
    Rebuild()
    local key = SA_Watchlist.NameKey(name)
    return key and SA_Watchlist.Find(names, key) or nil
end

function HitList:Wanted(name, guild)
    local entry = self:Global(name)
    if entry or not active then return entry end
    local display = Model.Display("g", guild)
    return display and guilds[display:lower()] or nil
end

function HitList:HasMarks()
    if self.IsHunting and self:IsHunting() then return true end
    if not active then return false end
    Rebuild()
    return next(names) ~= nil or next(guilds) ~= nil
end

function HitList:OnlyMine()
    if not active then return false end
    Rebuild()
    return not others
end

function HitList:Ranked()
    if not active then return EMPTY end
    Rebuild()
    return ranked
end

function HitList:Entry(kind, name)
    if not active or not store then return nil end
    local id = Model.Id(kind, name)
    return id and store.entries[id] or nil
end

function HitList:MyVote(kind, name)
    if not active or not store then return 0 end
    local id = Model.Id(kind, name)
    local vote = id and store.mine.votes[id]
    return vote and vote.s or 0
end

function HitList:Left()
    if not active or not store then return 0, 0 end
    return Model.Left(store, Today())
end

local function ClearQueue()
    queue.parts, queue.at, queue.again, queue.claims = {}, 1, {}, {}
    if HitList.ClearHistory then HitList:ClearHistory() end
end

local function NextTake()
    if not store then return nil end
    return Model.NextTake(store.mine, Char())
end

local function NextAgain()
    if not store then return nil end
    return Model.NextAgain(store.mine, Char(), queue.again)
end

local function Queued()
    return queue.claims[1] ~= nil or queue.parts[queue.at] ~= nil or NextTake() ~= nil or NextAgain() ~= nil or (HitList.HistoryWaiting ~= nil and HitList:HistoryWaiting())
end

local function NextClaim()
    local claims, now = queue.claims, GetTime()
    local sharing = HitList.db.hitListShareTakedowns ~= false
    while claims[1] and (not sharing or now > claims[1].till) do table.remove(claims, 1) end
    return claims[1]
end

local SendPart

local function Later(delay)
    if queue.waiting or not Queued() then return end
    queue.waiting = true
    C_Timer.After(delay, SendPart)
end

function HitList:SendSoon()
    Later(HitList.SOON)
end

function SendPart()
    queue.waiting = false
    if not active or HitList:Mode() ~= "vote" then return ClearQueue() end
    local waiting = NextClaim()
    local id, take, text
    local history = false
    if waiting then
        text = waiting.text
    else
        id, take = NextTake()
        if not id and not queue.parts[queue.at] then id, take = NextAgain() end
        text = id and Model.EncodeTake(id, take) or queue.parts[queue.at]
    end
    if not text and HitList.HistoryPart then
        if InCombatLockdown() then return Later(HitList.PART_RETRY) end
        text = HitList:HistoryPart()
        history = true
    end
    if not text then return end
    if not Messaging.RealmReady() or not Messaging.SendRealm(Model.PREFIX, text, false) then return Later(HitList.PART_RETRY) end
    counters.sent = counters.sent + 1
    if waiting then
        table.remove(queue.claims, 1)
    elseif id then
        Model.TakeSent(store.mine, Char(), id, queue.again)
    elseif history then
        HitList:HistorySent()
    else
        queue.at = queue.at + 1
    end
    Later(HitList.PART_GAP)
end

local function Requeue(text)
    if queue.parts[queue.at] then
        Model.EncodeAll(store.mine, queue.parts, Char())
        queue.at = 1
    elseif text then
        queue.parts, queue.at = { text }, 1
    end
    Later(HitList.PART_RETRY)
end

local function Announce()
    if not store or InCombatLockdown() or not Messaging.RealmReady() or queue.waiting then return false end
    local day, own, char = Today(), OwnKey(), Char()
    Model.Renew(store.mine, char, day)
    Model.TakesAgain(store.mine, char, queue.again)
    for _, vote in pairs(store.mine.votes) do
        if not char or vote.by == char then Model.Apply(store, own, vote.k, vote.n, vote.c, vote.s, day) end
    end
    local parts = {}
    if Model.EncodeAll(store.mine, parts, char) == 0 and not NextTake() and not NextAgain() then return true end
    queue.parts, queue.at = parts, 1
    SendPart()
    return true
end

local function Send(text, quiet)
    if not text then return false end
    if not Messaging.RealmReady() then return false end
    local sent = Messaging.SendRealm(Model.PREFIX, text, not quiet)
    if sent then counters.sent = counters.sent + 1 end
    return sent
end

function HitList:SendQuiet(text)
    return Send(text, true)
end

local function Zone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

local function OnKill(text, sender)
    if not Model.DecodeKill(text, kill) then
        counters.rejected = counters.rejected + 1
        return false
    end
    if HitList.db and HitList.db.hitListKillReports == false then return true end
    local voter = VoterKey(sender)
    local entry = voter and Model.Entry(store, "p", kill.name)
    if not entry or (entry.score or 0) <= 0 then return true end
    local id = entry.id
    if not Model.ReportFresh(reportSeen, voter, id, GetTime()) then return true end
    Model.AddReport(store, "p", entry.name, Today(), time(), kill.mapID, kill.x, kill.y)
    SoundAlerter:NoteSpot(kill.name, kill.class or entry.class, kill.mapID, kill.x, kill.y, time(), Messaging.FullName(sender))
    counters.kills = counters.kills + 1
    intel = intel + 1
    local now = GetTime()
    local said = reportSaid[id]
    if HitList.db.hitListNews ~= false and (not said or now - said >= HitList.REPORT_SPACING) then
        reportSaid[id] = now
        Rebuild()
        local zone = Zone(kill.mapID)
        Say(string.format("|cffFFB03BWanted #%d:|r %s killed a player of your faction%s.", entry.rank or 0, kill.name, zone and (" in " .. zone) or ""))
    end
    return true
end

function HitList:ShareClaim(text)
    if not text then return false end
    if Send(text) then return "sent" end
    queue.claims[#queue.claims + 1] = { text = text, till = GetTime() + HitList.CLAIM_KEEP }
    Later(HitList.PART_RETRY)
    return "queued"
end

function HitList:ReportKill(name, class, mapID, x, y)
    if self:Mode() ~= "vote" or not self.db or self.db.hitListKillReports == false then return false end
    if not self:Global(name) then return false end
    return Send(Model.EncodeKill(name, class, mapID, x, y))
end

local function OnMessage(text, sender)
    if not store then return true end
    local letter = Model.Letter(text)
    if letter == "K" then return OnKill(text, sender) end
    if letter == "T" then
        local result = HitList.OnClaim and HitList:OnClaim(text, sender)
        if result == "rejected" then
            counters.rejected = counters.rejected + 1
            return false
        end
        if result == "added" then counters.claims = counters.claims + 1 end
        return true
    end
    if letter == "H" or letter == "Q" then
        if not HitList.OnHistory then return true end
        local result
        if letter == "H" then result = HitList:OnHistory(text, VoterKey(sender)) else result = HitList:OnAsk(text, VoterKey(sender)) end
        if result ~= "rejected" then return true end
        counters.rejected = counters.rejected + 1
        return false
    end
    if not VOTES[letter] and string.find(text or "", "^W%d+|%u|") then return true end
    local kind, count = Model.Decode(text, decoded)
    if not kind then
        counters.rejected = counters.rejected + 1
        return false
    end
    local voter = VoterKey(sender)
    if not voter then return true end
    local day = Today()
    local merged = false
    for index = 1, count do
        local item = decoded[index]
        local sign = item.sign
        local id = Model.Id(item.kind, item.name)
        FullVoter(sender, voter, id and store.entries[id])
        if Model.Admit(store, voter, item.kind, item.name, sign) then
            local _, changed = Model.Apply(store, voter, item.kind, item.name, item.class, sign, day)
            if changed then merged = true end
        end
    end
    if merged then
        counters.merged = counters.merged + 1
        Changed(false)
    end
    return true
end

local function Tick()
    if not active then return end
    local now = GetTime()
    local day = Today()
    if store and store.pruned ~= day then
        store.pruned = day
        Model.Prune(store, day)
    end
    if HitList.CheckSeason then HitList:CheckSeason() end
    if HitList.TickHistory then HitList:TickHistory() end
    if now >= nextAnnounce and HitList:Mode() == "vote" then
        if Announce() then nextAnnounce = now + HitList.AGAIN + math.random(0, HitList.JITTER) end
    end
end

local function Start()
    if active then return end
    if not Store() then return end
    active = true
    Messaging.Listen(Model.PREFIX, {
        chats = { realm = true },
        receive = HitList.RECEIVE,
        perSender = { limit = HitList.SENDER_LIMIT, span = HitList.SENDER_SPAN, offend = true },
        inCombat = true,
        handler = OnMessage,
    })
    nextAnnounce = GetTime() + HitList.FIRST + math.random(0, HitList.SPREAD)
    ticker = C_Timer.NewTicker(HitList.TICK, Tick)
    builtVersion = -1
    Changed(false)
end

local function Stop()
    if not active then return end
    active = false
    Messaging.Stop(Model.PREFIX)
    if ticker then ticker:Cancel() end
    ticker = nil
    ClearQueue()
    store = nil
    Rebuild()
    Changed(false)
end

function HitList:Sync()
    if self:Mode() ~= "off" then Start() else Stop() end
end

function HitList:Migrate(profile)
    if type(profile) ~= "table" or rawget(profile, "hitListMigrated") then return end
    local hasNames = (rawget(profile, "watchNamesText") or "") ~= "" or (rawget(profile, "watchGuildsText") or "") ~= ""
    if hasNames and rawget(profile, "watchlistEnabled") == nil then profile.watchlistEnabled = false end
    profile.hitListMigrated = true
end

function HitList:Initialize()
end

function HitList:Apply(changedKey)
    if changedKey == nil then self:Migrate(self.db) end
    if changedKey == nil or changedKey == "watchlistEnabled" or changedKey == "hitListGlobal" then self:Sync() end
    if changedKey == "hitListGlobal" and self:Mode() == "vote" then self:SendSoon() end
    if self.ApplyHunt then self:ApplyHunt(changedKey) end
    if SoundAlerter.UpdateGlobalMap and (changedKey == nil or changedKey == "watchlistEnabled" or changedKey == "hitListMapIcons") then SoundAlerter:UpdateGlobalMap() end
    if self.ApplyTakedowns then self:ApplyTakedowns(changedKey) end
    if changedKey == "watchlistEnabled" or changedKey == "hitListGlobal" or changedKey == "hitListGlobalAlerts" then Changed(true) end
end

function HitList:Vote(kind, name, class, sign)
    local mode = self:Mode()
    local db = self.db
    if mode == "off" then
        if not (db and db.watchlistEnabled) then
            Say("The Hit List is off: turn it on under /sa -> Hit List.")
        else
            Say("The global Hit List needs Global sightings on and the Global list set to View and vote (/sa -> Hit List -> Settings).")
        end
        return nil
    end
    if mode ~= "vote" then
        Say("Voting is off: set the Global list to View and vote under /sa -> Hit List -> Settings.")
        return nil
    end
    local own = OwnKey()
    if not own or not store then return nil end
    local display = Model.Display(kind, name)
    if not display or not Model.Valid(kind, display) then
        Say("That name cannot go on the global Hit List.")
        return nil
    end
    if sign < 0 and not self:Entry(kind, display) then
        Say(display .. " is not on the global Hit List.")
        return nil
    end
    local day = Today()
    local result = Model.Vote(store, own, kind, display, class, sign, day, Char())
    if result == "capped" then
        Say(string.format("You have used your %d %s for today. More tomorrow.", Model.DAILY, sign > 0 and "upvotes" or "downvotes"))
    elseif result == "same" then
        Say("You already " .. (sign > 0 and "upvoted " or "downvoted ") .. display .. ".")
    elseif result == "none" then
        Say("You have no vote on " .. display .. ".")
    elseif result == "removed" then
        local char, id = Char(), Model.Id(kind, display)
        local owed = Model.Owed(store.mine, char)
        if owed and owed[id] and Send(Model.EncodeTake(id, owed[id])) then Model.TakeSent(store.mine, char, id, queue.again) end
        Requeue()
        Say("Vote on " .. display .. " taken back.")
    elseif result == "added" or result == "switched" then
        local id = Model.Id(kind, display)
        local text = Model.EncodeOne(store.mine.votes[id])
        Requeue(not Send(text) and text or nil)
        local up, down = Model.Left(store, day)
        Say(string.format("%s %s on the global Hit List (%d up and %d down left today).", sign > 0 and "Upvoted" or "Downvoted", display, up, down))
    else
        Say("That vote did not go through.")
    end
    Changed(true)
    return result
end

local function Personal(kind, name)
    if kind == "g" then return SoundAlerter:IsWatchedGuild(name) and true or false end
    return SoundAlerter:IsWatchedName(name) and true or false
end

function HitList:OnMyList(kind, name)
    if type(name) ~= "string" then return false end
    return Personal(kind == "g" and "g" or "p", name)
end

function HitList:TogglePersonal(kind, name, record, guid)
    if type(name) ~= "string" then return nil end
    if kind == "g" then
        return SoundAlerter:HandleWatchCommand(Personal("g", name) and "unwatch" or "watch", "guild " .. name)
    end
    return SoundAlerter:ToggleWatchName(name, record, guid)
end

function HitList:Toggle(kind, name, class, sign)
    if type(name) ~= "string" or (sign ~= 1 and sign ~= -1) then return nil end
    kind = kind == "g" and "g" or "p"
    local mine = self:MyVote(kind, name)
    if mine * sign > 0 then return self:Vote(kind, name, class, 0) end
    return self:Vote(kind, name, class, sign)
end

function HitList:VoteNote()
    local mode = self:Mode()
    if mode == "vote" then return nil end
    local db = self.db
    if not (db and db.watchlistEnabled) then return "the Hit List is off" end
    if mode == "view" then return "view only, voting is set in Settings" end
    if db.hitListGlobal == "off" then return "the global list is off in Settings" end
    return "the global list needs Global sightings"
end

function HitList:AddMenu(root, name, class, record, kind, guid)
    if type(name) ~= "string" then return end
    kind = kind == "g" and "g" or "p"
    local entry = self:Entry(kind, name)
    local mine = self:MyVote(kind, name)
    local note = self:VoteNote()
    local broad = kind == "p" and SA_HitMatch.Broad(name)
    root:CreateTitle(note and ("Hit List: " .. note) or "Hit List")
    root:CreateButton(Personal(kind, name) and "Remove from my Hit List" or "Add to my Hit List", function()
        HitList:TogglePersonal(kind, name, record, guid)
    end)
    if broad then
        root:CreateButton("Keep only " .. name .. " on my Hit List", function() SoundAlerter:NarrowWatchName(name) end)
    elseif kind == "p" and Personal(kind, name) then
        for _, seen in ipairs(SoundAlerter:Namesakes(name, HitList.NAMESAKES)) do
            local full = seen.name
            root:CreateButton("Keep only " .. full .. " on my Hit List", function() SoundAlerter:NarrowWatchName(full) end)
        end
    end
    local upLabel = mine > 0 and "Remove my upvote" or (entry and ("Upvote on the global list" .. (entry.rank and (" (#" .. entry.rank .. ")") or ""))) or "Add / Upvote on the global list"
    local up = root:CreateButton(upLabel, function()
        HitList:Toggle(kind, name, class, 1)
    end)
    if note then up:SetEnabled(false) end
    if entry or mine < 0 then
        local down = root:CreateButton(mine < 0 and "Remove my downvote" or "Downvote on the global list", function()
            HitList:Toggle(kind, name, class, -1)
        end)
        if note then down:SetEnabled(false) end
    end
    if kind == "p" and self.Hunt then
        root:CreateButton(self:IsHunting(name) and "Stop hunting" or "Hunt", function()
            HitList:Hunt(name, class)
        end)
    end
end

function HitList.Raise(menu)
    if type(menu) == "table" and menu.SetFrameStrata then menu:SetFrameStrata("TOOLTIP") end
    return menu
end

function HitList:OpenMenu(owner, title, name, class, record, kind, guid)
    if type(name) ~= "string" or not owner then return nil end
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        Say("Menus are not available on this client: use /sa hit " .. name .. " or /sa hit up " .. name .. ".")
        return nil
    end
    GameTooltip:Hide()
    return HitList.Raise(MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(title or name)
        HitList:AddMenu(root, name, class, record, kind, guid)
        if kind ~= "g" then SoundAlerter:AddSightingActions(root, name, guid) end
    end))
end

function HitList:Open()
    if SA_Actions and SA_Actions.OpenPage then SA_Actions.OpenPage("HitList") end
end

function HitList:ToggleUnit()
    for _, unit in ipairs(POINTED) do
        if SA_EnemyUnit.IsEnemyPlayer(unit) then
            local name = SA_EnemyUnit.Read(unit).full
            if name then
                local guid = Plain(UnitGUID(unit))
                return SoundAlerter:ToggleWatchName(name, unit, guid)
            end
        end
    end
    Say("Target or point at an enemy player to add them to your Hit List.")
    return nil
end

function HitList:Command(rest)
    rest = rest or ""
    local verb, target = rest:match("^(%S*)%s*(.-)%s*$")
    verb = (verb or ""):lower()
    if rest == "" then
        self:Open()
        return
    end
    if verb == "up" or verb == "down" or verb == "clear" then
        if target == "" then
            Say("Usage: /sa hit up|down|clear <name>")
            return
        end
        local kind, value = "p", target
        local guild = target:match("^[Gg][Uu][Ii][Ll][Dd]%s+(.+)$")
        if guild then kind, value = "g", guild elseif store then value = Model.Resolve(store, target) end
        self:Vote(kind, value, nil, verb == "up" and 1 or verb == "down" and -1 or 0)
        return
    end
    if verb == "status" then
        local c = Messaging.Counters(Model.PREFIX)
        Say(string.format("Hit List global: %s (%s); %d entries; received %d, merged %d, kills %d, takedowns %d, rejected %d; sent %d", active and "on" or "off", self:Mode(), store and store.count or 0, c.received, counters.merged, counters.kills, counters.claims, c.rejected, c.sent))
        return
    end
    SoundAlerter:HandleWatchCommand("watch", rest)
end

function HitList:GetSettings()
    return self.db
end

SA_Modules.Register({ key = "HitList", module = HitList, flat = SETTINGS, title = "Hit List", nav = { section = "Alerts", order = 14 }, options = "BuildHitListOptions", enabled = { "watchlistEnabled" } })
