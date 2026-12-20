do
SA_Watchlist = {}

function SA_Watchlist.Normalize(text, isGuild)
    if type(text) ~= "string" then return nil end
    local main, second = SA_Watchlist.Split(text, isGuild)
    if not main then return nil end
    if second ~= "" then main = main .. " " .. second end
    return main:lower()
end

function SA_Watchlist.Split(entry, isGuild)
    if type(entry) ~= "string" then return nil end
    local value = entry:match("^%s*(.-)%s*$")
    if isGuild then
        if value == "" then return nil end
        return value, ""
    end
    value = value:match("^([^-]*)")
    local main, rest = value:match("^%s*(%S+)%s*(.-)%s*$")
    if not main then return nil end
    return main, (rest:gsub("%s+", " "))
end

function SA_Watchlist.Entries(text)
    local entries = {}
    if type(text) ~= "string" then return entries end
    for entry in text:gmatch("[^,;\n]+") do
        local trimmed = entry:match("^%s*(.-)%s*$")
        if trimmed ~= "" then
            entries[#entries + 1] = trimmed
        end
    end
    return entries
end

function SA_Watchlist.Single(text, isGuild)
    local entries = SA_Watchlist.Entries(text)
    if #entries < 2 then return entries[1], false end
    local main, second = entries[1], entries[2]
    if isGuild or #entries > 2 or main:find("[%s%-]") or second:find("[%s%-]") then return nil, true end
    return main .. " " .. second, false
end

function SA_Watchlist.Parse(text, isGuild)
    local set = {}
    for _, entry in ipairs(SA_Watchlist.Entries(text)) do
        local key = SA_Watchlist.Normalize(entry, isGuild)
        if key then set[key] = true end
    end
    return set
end

local KEY_LIMIT = 512
local nameKeys, nameKeyCount = {}, 0

function SA_Watchlist.NameKey(name)
    local key = nameKeys[name]
    if key ~= nil then return key end
    if nameKeyCount >= KEY_LIMIT then nameKeys, nameKeyCount = {}, 0 end
    key = SA_Watchlist.Normalize(name, false) or false
    nameKeys[name] = key
    nameKeyCount = nameKeyCount + 1
    return key
end

local mains, mainCount = {}, 0

function SA_Watchlist.Main(key)
    local main = mains[key]
    if main ~= nil then return main end
    if mainCount >= KEY_LIMIT then mains, mainCount = {}, 0 end
    main = key:match("^(%S+) ") or false
    mains[key] = main
    mainCount = mainCount + 1
    return main
end

function SA_Watchlist.Covers(entryKey, key)
    return entryKey == key or (key and SA_Watchlist.Main(key) == entryKey) or false
end

function SA_Watchlist.Find(set, key)
    if not key then return nil end
    local hit = set[key]
    if hit then return hit end
    local main = SA_Watchlist.Main(key)
    return main and set[main] or nil
end

function SA_Watchlist.Add(text, entry, isGuild)
    local key = SA_Watchlist.Normalize(entry, isGuild)
    if not key then return text, false end
    local main = not isGuild and SA_Watchlist.Main(key)
    local kept = {}
    for _, existing in ipairs(SA_Watchlist.Entries(text)) do
        local known = SA_Watchlist.Normalize(existing, isGuild)
        if known == key then return text, false end
        if not main or known ~= main then kept[#kept + 1] = existing end
    end
    kept[#kept + 1] = entry:match("^%s*(.-)%s*$")
    return table.concat(kept, ", "), true
end

function SA_Watchlist.Resolve(text, entry)
    local key, found = SA_Watchlist.Normalize(entry, false), nil
    if not key or SA_Watchlist.Main(key) then return entry end
    for _, existing in ipairs(SA_Watchlist.Entries(text)) do
        local known = SA_Watchlist.Normalize(existing, false)
        if known == key then return entry end
        if known and SA_Watchlist.Main(known) == key then
            if found then return entry end
            found = existing
        end
    end
    return found or entry
end

function SA_Watchlist.Remove(text, entry, isGuild, wide)
    local key = SA_Watchlist.Normalize(entry, isGuild)
    if not key then return text, false end
    wide = wide and not isGuild
    local kept, removed = {}, false
    for _, existing in ipairs(SA_Watchlist.Entries(text)) do
        local known = SA_Watchlist.Normalize(existing, isGuild)
        if known == key or (wide and known and SA_Watchlist.Covers(known, key)) then
            removed = true
        else
            kept[#kept + 1] = existing
        end
    end
    return table.concat(kept, ", "), removed
end

function SA_Watchlist.Toggle(text, entry, isGuild)
    if not SA_Watchlist.Normalize(entry, isGuild) then return text, nil end
    local updated, removed = SA_Watchlist.Remove(text, entry, isGuild, true)
    if removed then return updated, "removed" end
    local added
    updated, added = SA_Watchlist.Add(text, entry, isGuild)
    return updated, added and "added" or nil
end
end

do
SA_Hush = { SECONDS = 900, LIMIT = 64 }

function SA_Hush.New()
    return { ends = {}, count = 0, version = 0 }
end

local function Drop(state, guid)
    state.ends[guid] = nil
    state.count = state.count - 1
    state.version = state.version + 1
end

function SA_Hush.Add(state, guid, now)
    if type(guid) ~= "string" then return false end
    local ends = state.ends
    if ends[guid] == nil then
        if state.count >= SA_Hush.LIMIT then
            local oldest, at
            for key, value in pairs(ends) do
                if not at or value < at then oldest, at = key, value end
            end
            Drop(state, oldest)
        end
        state.count = state.count + 1
    end
    ends[guid] = now + SA_Hush.SECONDS
    state.version = state.version + 1
    return true
end

function SA_Hush.Active(state, guid, now)
    if state.count == 0 or guid == nil then return false end
    local ends = state.ends[guid]
    if not ends then return false end
    if now < ends then return true end
    Drop(state, guid)
    return false
end

function SA_Hush.Prune(state, now)
    if state.count == 0 then return end
    for guid, ends in pairs(state.ends) do
        if now >= ends then Drop(state, guid) end
    end
end

function SA_Hush.Clear(state)
    if state.count == 0 then return end
    for guid in pairs(state.ends) do state.ends[guid] = nil end
    state.count = 0
    state.version = state.version + 1
end

SA_Hush.shared = SA_Hush.New()
end

do
SA_HitMatch = { MISSES = 400, MATCHES = 200 }

local SoundAlerter = SoundAlerter
local Plain = SA_COMPAT.Plain
local Normalize, NameKey, Parse = SA_Watchlist.Normalize, SA_Watchlist.NameKey, SA_Watchlist.Parse
local Main, Covers, Find = SA_Watchlist.Main, SA_Watchlist.Covers, SA_Watchlist.Find
local next, wipe = next, wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

local NONE = {}
local namesText, guildsText, names, guilds = "", "", NONE, NONE
local globalNames, globalGuilds, globalVersion, rankVersion, top = NONE, NONE, 0, 0, nil
local huntKey, active, stamp = nil, false, 0
local kindOf, guildOf, ring, slot = {}, {}, {}, 0
local misses, missCount = {}, 0

local function Forget()
    wipe(kindOf)
    wipe(guildOf)
    wipe(ring)
    wipe(misses)
    slot, missCount = 0, 0
end

local function Sync()
    local profile, hitList = SoundAlerter.db1.profile, SoundAlerter.HitList
    local on, changed, restamp = profile.watchlistEnabled, false, false
    local text = on and profile.watchNamesText or ""
    if text ~= namesText then
        namesText, names, changed = text, Parse(text, false), true
    end
    text = on and profile.watchGuildsText or ""
    if text ~= guildsText then
        guildsText, guilds, changed = text, Parse(text, true), true
    end
    local newNames, newGuilds, sets, ranks, first = NONE, NONE, 0, 0, nil
    if on and hitList then newNames, newGuilds, sets, ranks, first = hitList:GlobalSets() end
    if sets ~= globalVersion or newNames ~= globalNames then
        globalNames, globalGuilds, globalVersion, changed = newNames, newGuilds, sets, true
    end
    if ranks ~= rankVersion or first ~= top then
        rankVersion, top, restamp = ranks, first, true
    end
    local hunt = hitList and hitList.Hunting and hitList:Hunting()
    local key = hunt and hunt.key or nil
    if key ~= huntKey then huntKey, restamp = key, true end
    local some = next(names) ~= nil or next(guilds) ~= nil or next(globalNames) ~= nil or next(globalGuilds) ~= nil
    if some ~= active then active, changed = some, true end
    if changed then Forget() end
    if changed or restamp then stamp = stamp + 1 end
end

local function Resolve(nameKey, guildKey)
    local entry = Find(globalNames, nameKey)
    local guildWanted = guildKey and globalGuilds[guildKey]
    local list, frame = false, false
    if Find(names, nameKey) or guildKey and guilds[guildKey] then
        list = "personal"
    elseif entry or guildWanted then
        list = "global"
    end
    if nameKey and huntKey and Covers(huntKey, nameKey) then
        frame = "hunted"
    elseif entry then
        frame = entry == top and "first" or "wanted"
    elseif guildWanted then
        frame = "wanted"
    end
    return list, frame, entry and entry.rank or nil
end

local function Remember(guid, kind, guildKey)
    if kindOf[guid] == nil and guildOf[guid] == nil then
        slot = slot % SA_HitMatch.MATCHES + 1
        local oldest = ring[slot]
        if oldest then kindOf[oldest], guildOf[oldest] = nil, nil end
        ring[slot] = guid
    end
    local fresh = guildKey ~= nil and guildOf[guid] ~= guildKey
    if kind then kindOf[guid] = kind end
    if guildKey then guildOf[guid] = guildKey end
    return fresh
end

local function Partial(nameKey)
    if not nameKey or Main(nameKey) then return false end
    for key in next, names do
        if Main(key) == nameKey then return true end
    end
    for key in next, globalNames do
        if Main(key) == nameKey then return true end
    end
    return false
end

function SA_HitMatch.Active()
    Sync()
    return active
end

function SA_HitMatch.Of(guid, name, guild)
    Sync()
    if not active and not huntKey then return false, false, nil end
    return Resolve(type(name) == "string" and NameKey(name), Normalize(guild, true) or guid and guildOf[guid])
end

function SA_HitMatch.Stamp(record)
    Sync()
    local name, guildKey = record.name, record.guid and guildOf[record.guid]
    if record.matchStamp ~= stamp or record.matchName ~= name or record.matchGuild ~= guildKey then
        record.matchStamp, record.matchName, record.matchGuild = stamp, name, guildKey
        if active or huntKey then
            record.watched, record.mark, record.rank = Resolve(type(name) == "string" and NameKey(name), guildKey)
        else
            record.watched, record.mark, record.rank = false, false, nil
        end
    end
    return record.watched, record.mark, record.rank
end

function SA_HitMatch.Learn(guid, unit)
    Sync()
    if not active or misses[guid] then return nil end
    local kind = kindOf[guid]
    if kind then return kind end
    local name, guild = SA_EnemyUnit.Name(unit), Plain((GetGuildInfo(unit)))
    local nameKey, guildKey = type(name) == "string" and NameKey(name), Normalize(guild, true)
    local listed = guildKey and (guilds[guildKey] or globalGuilds[guildKey]) and guildKey or nil
    if Find(names, nameKey) then
        kind = "name"
    elseif guildKey and guilds[guildKey] then
        kind = "guild"
    elseif Find(globalNames, nameKey) then
        kind = "global"
    elseif listed then
        kind = "globalguild"
    end
    local settled = kind == "name" or kind == "guild" or (name ~= nil and (guild ~= nil or (next(guilds) == nil and next(globalGuilds) == nil)))
    local fresh = false
    if kind then
        if settled or listed then fresh = Remember(guid, settled and kind or nil, listed) end
    elseif settled and not Partial(nameKey) then
        if missCount >= SA_HitMatch.MISSES then
            wipe(misses)
            missCount = 0
        end
        misses[guid] = true
        missCount = missCount + 1
    end
    return kind, name, guild, fresh
end

function SA_HitMatch.Mine(entry, isGuild)
    Sync()
    if isGuild then
        local key = Normalize(entry, true)
        return key and guilds[key] or false
    end
    return type(entry) == "string" and Find(names, NameKey(entry)) or false
end

function SA_HitMatch.Broad(name)
    Sync()
    local key = type(name) == "string" and NameKey(name)
    local main = key and Main(key)
    return main and not names[key] and names[main] or false
end
end

do
local SoundAlerter = SoundAlerter

local Plain = SA_COMPAT.Plain
local Normalize, NameKey, Main, HitMatch = SA_Watchlist.Normalize, SA_Watchlist.NameKey, SA_Watchlist.Main, SA_HitMatch
local type = type

local WATCH_SPACING = 60
local NOTICE_SPACING = 300
local watchAlertAt = {}
local noticeAt, noticeZone = {}, {}
local SEEN_LIMIT = 200
local SEEN_NAMES = 2
local sessionPlayers, seenGuilds = {}, {}
local latest, indexed = {}, nil
local seenVersion = 0
local facts = {}
local hush, HushActive = SA_Hush.shared, SA_Hush.Active

local function PlayerKey(name)
    if type(name) ~= "string" then return nil end
    return NameKey(name) or nil
end

local function Label(global, name)
    if not global then return "|cffFF7D0AHit List:|r" end
    local _, _, rank = HitMatch.Of(nil, name)
    return "|cffFFB03BWanted" .. (rank and (" #" .. rank) or "") .. ":|r"
end

local function Spot(record)
    if not (record.cx and record.cy) then return nil end
    local SpotText = SA_GlobalMap.SpotText
    return SpotText(record.cx, record.sx) .. ", " .. SpotText(record.cy, record.sy)
end

local function GlobalAlerts(self)
    return self.db1.profile.hitListGlobalAlerts ~= false
end

local function ZoneOnly(self)
    return self.db1.profile.hitListWantedRange ~= "all"
end

local function FireWatchAlert(self, guid, name, guild, now, spotter, global, spot)
    watchAlertAt[guid] = now
    local context = self.Emitter:Context("watch")
    context.sound, context.category = "watchlist.mp3", "watchlistAlerts"
    self.Emitter:Emit(context)
    self:Print(string.format("%s %s%s is nearby%s%s", Label(global, name), tostring(name or "A watched player"), guild and (" <" .. guild .. ">") or "", spot and (" at " .. spot) or "", spotter and (" (spotted by " .. spotter .. ")") or ""))
end

local function FullKeys(store)
    local moved = {}
    for key, record in pairs(store) do
        if type(record) == "table" and type(record.second) == "string" and type(record.name) == "string" then
            moved[#moved + 1] = key
        end
    end
    for _, key in ipairs(moved) do
        local record = store[key]
        record.name, record.second = record.name .. " " .. record.second, nil
        local full = PlayerKey(record.name)
        if full and full ~= key then
            store[key] = nil
            store[full] = store[full] or record
        end
    end
end

local function PlayerStore()
    local db = SoundAlerter.db1
    local global = db and db.global
    if not global then return sessionPlayers end
    local store = global.watchSeen
    if type(store) ~= "table" then
        store = {}
        global.watchSeen = store
    end
    if global.watchSeenNames ~= SEEN_NAMES then
        FullKeys(store)
        global.watchSeenNames = SEEN_NAMES
    end
    return store
end

local function SeenAt(store, key)
    local record = store[key]
    return type(record) == "table" and record.at or -1
end

local function Index(store)
    if indexed == store then return end
    indexed, latest = store, {}
    for key in pairs(store) do
        local main = Main(key)
        if main and (not latest[main] or SeenAt(store, key) > SeenAt(store, latest[main])) then latest[main] = key end
    end
end

local function SeenKey(store, key)
    if Main(key) then return key end
    Index(store)
    local newest = latest[key]
    if newest and SeenAt(store, newest) >= SeenAt(store, key) then return newest end
    return key
end

local function MakeRoom(store)
    local count, oldestKey, oldestAt = 0, nil, nil
    for key, record in pairs(store) do
        count = count + 1
        local at = type(record) == "table" and record.at or 0
        if not oldestAt or at < oldestAt then oldestKey, oldestAt = key, at end
    end
    if count >= SEEN_LIMIT and oldestKey then store[oldestKey], indexed = nil, nil end
end

local function Clear()
    facts.level, facts.race, facts.mapID, facts.x, facts.y, facts.at, facts.guild = nil, nil, nil, nil, nil, nil, nil
    return facts
end

local function Note(store, key, name, class, zone, spotter, known)
    if not key then return end
    local record = store[key]
    if not record then
        if store ~= seenGuilds then MakeRoom(store) end
        record = {}
        store[key] = record
    end
    local now = time()
    local at = known and known.at or now
    if record.at and record.at > at and record.at <= now then
        record.class = record.class or class
        if known then
            record.level = record.level or known.level
            record.race = record.race or known.race
            record.guild = record.guild or known.guild
        end
    else
        record.at, record.name, record.class = at, name, class or record.class
        record.zone, record.spotter = zone or record.zone, spotter
        if known then
            record.level = known.level or record.level
            record.race = known.race or record.race
            record.guild = known.guild or record.guild
            if zone or known.mapID then
                record.mapID, record.x, record.y = known.mapID, known.x, known.y
            end
        end
    end
    local main = store ~= seenGuilds and Main(key)
    if main then
        Index(store)
        if not latest[main] or SeenAt(store, key) >= SeenAt(store, latest[main]) then latest[main] = key end
    end
    seenVersion = seenVersion + 1
    local hitList = known and known.mapID and known.x and SoundAlerter.HitList
    if hitList then hitList:Trail(key, known.mapID, known.x, known.y, at) end
end

local function Level(value)
    value = Plain(value)
    if type(value) ~= "number" or value == 0 then return nil end
    return value < 0 and -1 or value
end

local function Name(value)
    value = Plain(value)
    if type(value) ~= "string" or value == "" then return nil end
    return value
end

local function Here(known)
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return known end
    local mapID = C_Map.GetBestMapForUnit("player")
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if position then
        known.mapID = mapID
        known.x, known.y = position:GetXY()
    end
    return known
end

local function HereFacts()
    return Here(Clear())
end

local function NoteClass(key, name, class)
    if not key or not class then return end
    local store = PlayerStore()
    local record = store[key]
    if not record then
        MakeRoom(store)
        record = { name = name }
        store[key] = record
    end
    record.class = class
    seenVersion = seenVersion + 1
end

local function UnitFacts(unit)
    local known = Clear()
    known.level = Level(UnitLevel and UnitLevel(unit))
    known.guild = GetGuildInfo and Name((GetGuildInfo(unit))) or nil
    if UnitRace then
        local race = Plain((select(3, UnitRace(unit))))
        if type(race) == "number" then known.race = race end
    end
    return Here(known)
end

local function RecordFacts(record)
    local known = Clear()
    known.level = Level(record.level)
    known.race = record.race
    known.mapID, known.x, known.y = record.mapID, record.fx, record.fy
    if type(record.lastSeen) == "number" then
        known.at = time() - math.max(0, math.floor(GetTime() - record.lastSeen + 0.5))
    end
    return known
end

local function MapZone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

local function HereZone()
    local zone = GetRealZoneText and Plain(GetRealZoneText())
    if zone == "" then return nil end
    return zone
end

local function OptionsOpen()
    local dialog = LibStub and LibStub("AceConfigDialog-3.0", true)
    return dialog and dialog.OpenFrames and dialog.OpenFrames["SoundAlerter"] ~= nil
end

local function RefreshViews(self, quiet)
    if not quiet and OptionsOpen() then LibStub("AceConfigRegistry-3.0"):NotifyChange("SoundAlerter") end
    local toasts = self.ProximityToasts
    if toasts and toasts.RefreshWatched then toasts:RefreshWatched() end
    if self.RefreshEnemyFinder then self:RefreshEnemyFinder() end
end

local function ReportChange(self, profile, entry, result)
    if result == "added" then
        self:Print(entry .. " is on your Hit List.")
        if not profile.watchlistEnabled then
            self:Print("The Hit List is switched off: turn it on under /sa -> Hit List.")
        end
    else
        self:Print(entry .. " is off your Hit List.")
    end
    RefreshViews(self)
end

local function Write(self, field, text)
    local owner = self.HitList and self.HitList.SetSetting and self.HitList or self.Core
    owner:SetSetting(field, text)
end

function SoundAlerter:RefreshWatched(quiet)
    RefreshViews(self, quiet)
end

function SoundAlerter:NoteSpot(name, class, mapID, x, y, at, spotter)
    local key = PlayerKey(name)
    if not key or not mapID then return end
    local known = Clear()
    known.mapID, known.x, known.y, known.at = mapID, x, y, at
    Note(PlayerStore(), key, name, class, MapZone(mapID), spotter, known)
end

function SoundAlerter:WatchSeenVersion()
    return seenVersion
end

function SoundAlerter:WatchSeen(key, isGuild)
    if not key then return nil end
    if isGuild then return seenGuilds[key] end
    local store = PlayerStore()
    return store[SeenKey(store, key)]
end

function SoundAlerter:WatchSeenKey(key)
    return SeenKey(PlayerStore(), key)
end

function SoundAlerter:IsWatchedName(name)
    return SA_HitMatch.Mine(name, false)
end

function SoundAlerter:IsWatchedGuild(name)
    return SA_HitMatch.Mine(name, true)
end

function SoundAlerter:WatchFiredNow(guid)
    return guid ~= nil and watchAlertAt[guid] == GetTime()
end

function SoundAlerter:ToggleWatchName(name, record, guid)
    if type(name) ~= "string" then return nil end
    local profile = self.db1.profile
    local text, result = SA_Watchlist.Toggle(profile.watchNamesText, name, false)
    if not result then return nil end
    if result == "added" then
        if type(record) == "table" and record.near then
            Note(PlayerStore(), PlayerKey(name), name, Name(record.class), HereZone(), nil, HereFacts())
        elseif type(record) == "table" and not (record.lastSeen or record.mapID) then
            NoteClass(PlayerKey(name), name, Name(record.class))
        elseif type(record) == "table" then
            Note(PlayerStore(), PlayerKey(name), name, Name(record.class), MapZone(record.mapID), nil, RecordFacts(record))
        elseif type(record) == "string" and guid and UnitGUID and Plain(UnitGUID(record)) == guid then
            Note(PlayerStore(), PlayerKey(name), name, SA_EnemyUnit.Read(record).class, HereZone(), nil, UnitFacts(record))
        end
    end
    Write(self, "watchNamesText", text)
    ReportChange(self, profile, name:match("^%s*(.-)%s*$"), result)
    return result
end

local function BySeenAt(a, b)
    return (a.at or 0) > (b.at or 0)
end

function SoundAlerter:Namesakes(name, limit)
    local key, found = PlayerKey(name), {}
    if not key or Main(key) then return found end
    for full, record in pairs(PlayerStore()) do
        if Main(full) == key and type(record) == "table" and HitMatch.Broad(record.name) then found[#found + 1] = record end
    end
    table.sort(found, BySeenAt)
    for index = #found, limit + 1, -1 do found[index] = nil end
    return found
end

function SoundAlerter:NarrowWatchName(name)
    local profile = self.db1.profile
    local text, added = SA_Watchlist.Add(profile.watchNamesText, name, false)
    if not added then return false end
    Write(self, "watchNamesText", text)
    ReportChange(self, profile, name, "added")
    return true
end

function SoundAlerter:IsHushed(guid)
    if hush.count == 0 then return false end
    return HushActive(hush, guid, GetTime())
end

function SoundAlerter:HushGuid(guid, name)
    if not SA_Hush.Add(hush, guid, GetTime()) then return false end
    self:Print(string.format("%s hidden for %d minutes: no icon, toast or voice.", tostring(name or "Enemy"), SA_Hush.SECONDS / 60))
    if self.RefreshGlobalMarks then self:RefreshGlobalMarks() end
    return true
end

function SoundAlerter:HushCount()
    SA_Hush.Prune(hush, GetTime())
    return hush.count
end

function SoundAlerter:ClearHushed()
    SA_Hush.Clear(hush)
    self:Print("Hidden enemies are shown again.")
    if self.RefreshGlobalMarks then self:RefreshGlobalMarks() end
end

function SoundAlerter:AlertSharedWatch(guid, name, sender)
    if not HitMatch.Mine(name, false) then return false end
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return false end
    local last = watchAlertAt[guid]
    if last and now - last < WATCH_SPACING then return false end
    if not self.Emitter:Open("watch") then return false end
    FireWatchAlert(self, guid, name, nil, now, sender)
    return true
end

function SoundAlerter:AlertGlobalWatch(record, sender)
    local guid = record.guid
    if not guid then return false end
    local global = record.watched == "global"
    local spotter = type(sender) == "string" and sender:match("^[^-]*") or nil
    if spotter == "" then spotter = nil end
    Note(PlayerStore(), PlayerKey(record.name), record.name, record.class, MapZone(record.mapID) or HereZone(), spotter, RecordFacts(record))
    if global and not GlobalAlerts(self) then return false end
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return false end
    local last = watchAlertAt[guid]
    if last and now - last < WATCH_SPACING then return false end
    if not self.Emitter:Open("watch") then return false end
    FireWatchAlert(self, guid, record.name, nil, now, spotter, global, Spot(record))
    local toasts = self.ProximityToasts
    if toasts and toasts:GetSettings().enabled then
        local sighting = toasts:Sighting()
        sighting.name, sighting.class, sighting.guid, sighting.level = record.name, record.class, guid, record.level
        local tag = global and "WANTED" or "HIT LIST"
        sighting.title = spotter and (tag .. "  spotted by " .. spotter) or tag
        sighting.watched, sighting.mark = record.watched, record.mark
        toasts:ShowToast(sighting)
    end
    return true
end

function SoundAlerter:NoticeGlobalWatch(record, sender)
    local guid = record.guid
    if not guid then return false end
    local global = record.watched == "global"
    local now = GetTime()
    local spotter = type(sender) == "string" and sender:match("^[^-]*") or nil
    if spotter == "" then spotter = nil end
    local key = PlayerKey(record.name)
    local last, seen = noticeAt[guid], key and PlayerStore()[key]
    local repeated = last and noticeZone[guid] == record.mapID and now - last < NOTICE_SPACING
    if repeated and seen and seen.mapID == record.mapID then
        Note(PlayerStore(), key, record.name, record.class, nil, spotter, RecordFacts(record))
        return false
    end
    local info = record.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(record.mapID)
    local zone = info and info.name ~= "" and info.name or "another zone"
    Note(PlayerStore(), key, record.name, record.class, info and zone or nil, spotter, RecordFacts(record))
    if repeated or (hush.count > 0 and HushActive(hush, guid, now)) then return false end
    noticeAt[guid], noticeZone[guid] = now, record.mapID
    if global and (ZoneOnly(self) or not GlobalAlerts(self)) then return false end
    local spot = Spot(record)
    self:Print(string.format("%s %s reported in %s%s%s", Label(global, record.name), tostring(record.name or "A watched player"), zone, spot and (" " .. spot) or "", spotter and (" (spotted by " .. spotter .. ")") or ""))
    return true
end

function SoundAlerter:CheckWatchlist(unit)
    if not HitMatch.Active() then return nil end
    if not SA_EnemyUnit.IsEnemyPlayer(unit) then return nil end
    local guid, byName = SA_Plates.UnitKey(unit)
    if not guid then return nil end
    local kind, name, guild, fresh = HitMatch.Learn(guid, unit)
    if not kind then return nil end
    if fresh then
        self:RefreshWatched(true)
        if self.RefreshGlobalMarks then self:RefreshGlobalMarks() end
    end
    local global = kind == "global" or kind == "globalguild"
    if global and not GlobalAlerts(self) then
        if kind == "global" and name ~= nil then Note(PlayerStore(), PlayerKey(name), name, SA_EnemyUnit.Read(unit).class, HereZone(), nil, UnitFacts(unit)) end
        return kind
    end
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return kind end
    local last = watchAlertAt[guid]
    if last and now - last < WATCH_SPACING then return kind end
    if not self.Emitter:Open("watch") then return kind end

    local who = SA_EnemyUnit.Read(unit)
    local class = who.class
    if name == nil then
        name = who.full
        guild = Plain((GetGuildInfo(unit)))
    end
    self:Debug("Watchlist", "%s matched by %s (guild %s)", tostring(name), kind, tostring(guild))
    FireWatchAlert(self, guid, name, guild, now, nil, global)
    if kind == "guild" or kind == "globalguild" then
        Note(seenGuilds, Normalize(guild, true), name, class, HereZone(), nil)
    else
        Note(PlayerStore(), PlayerKey(name), name, class, HereZone(), nil, UnitFacts(unit))
    end
    if self.db1.profile.shareAlertsSend and not byName and not global then self:ShareAlert("W", guid, 0, class, nil, name) end
    return kind
end

function SoundAlerter:PruneWatchlist(now)
    for guid, timestamp in pairs(watchAlertAt) do
        if now - timestamp > WATCH_SPACING * 2 then
            watchAlertAt[guid] = nil
        end
    end
    for guid, timestamp in pairs(noticeAt) do
        if now - timestamp > NOTICE_SPACING then
            noticeAt[guid], noticeZone[guid] = nil, nil
        end
    end
    SA_Hush.Prune(hush, now)
end

function SoundAlerter:HandleWatchCommand(command, rest)
    local profile = self.db1.profile
    local isGuild = false
    local entry = rest
    local guildEntry = rest:match("^[Gg][Uu][Ii][Ll][Dd]%s+(.+)$")
    if guildEntry then
        isGuild = true
        entry = guildEntry
    end
    local field = isGuild and "watchGuildsText" or "watchNamesText"

    if command == "watchlist" or entry == "" then
        self:Print("|cffFFD700=== Hit List (" .. (profile.watchlistEnabled and "on" or "off") .. ") ===|r")
        self:Print("  Names: " .. ((profile.watchNamesText or "") ~= "" and profile.watchNamesText or "none"))
        self:Print("  Guilds: " .. ((profile.watchGuildsText or "") ~= "" and profile.watchGuildsText or "none"))
        self:Print("  /sa hit [guild] <name>, /sa unwatch [guild] <name>, /sa hit up|down|clear <name>, or right-click a toast, map icon or Enemy Finder row")
        return
    end

    local single, several = SA_Watchlist.Single(entry, isGuild)
    if several then
        self:Print("One " .. (isGuild and "guild" or "player") .. " at a time, please. Nothing was changed.")
        return
    end
    entry = single or ""

    if command == "watch" then
        local text, added = SA_Watchlist.Add(profile[field], entry, isGuild)
        Write(self, field, text)
        if added then
            ReportChange(self, profile, entry, "added")
        else
            self:Print(entry .. " is already on the list or empty.")
        end
    else
        if not isGuild then entry = SA_Watchlist.Resolve(profile[field], entry) end
        local text, removed = SA_Watchlist.Remove(profile[field], entry, isGuild, true)
        Write(self, field, text)
        if removed then
            ReportChange(self, profile, entry, "removed")
        else
            self:Print(entry .. " was not on the list.")
        end
    end
end
end
