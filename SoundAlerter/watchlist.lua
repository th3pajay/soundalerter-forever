do
SA_Watchlist = {}

function SA_Watchlist.Normalize(text, isGuild)
    if type(text) ~= "string" then return nil end
    local value = text:match("^%s*(.-)%s*$")
    if not isGuild then
        value = value:match("^([^-]*)"):match("^%s*(%S*)")
    end
    value = value:lower()
    if value == "" then return nil end
    return value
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

function SA_Watchlist.Parse(text, isGuild)
    local set = {}
    for _, entry in ipairs(SA_Watchlist.Entries(text)) do
        local key = SA_Watchlist.Normalize(entry, isGuild)
        if key then set[key] = true end
    end
    return set
end

function SA_Watchlist.Match(names, guilds, name, guild)
    local nameKey = SA_Watchlist.Normalize(name, false)
    if nameKey and names[nameKey] then return "name" end
    local guildKey = SA_Watchlist.Normalize(guild, true)
    if guildKey and guilds[guildKey] then return "guild" end
    return nil
end

function SA_Watchlist.Add(text, entry, isGuild)
    local key = SA_Watchlist.Normalize(entry, isGuild)
    if not key then return text, false end
    local entries = SA_Watchlist.Entries(text)
    for _, existing in ipairs(entries) do
        if SA_Watchlist.Normalize(existing, isGuild) == key then
            return text, false
        end
    end
    entries[#entries + 1] = entry:match("^%s*(.-)%s*$")
    return table.concat(entries, ", "), true
end

function SA_Watchlist.Remove(text, entry, isGuild)
    local key = SA_Watchlist.Normalize(entry, isGuild)
    if not key then return text, false end
    local kept, removed = {}, false
    for _, existing in ipairs(SA_Watchlist.Entries(text)) do
        if SA_Watchlist.Normalize(existing, isGuild) == key then
            removed = true
        else
            kept[#kept + 1] = existing
        end
    end
    return table.concat(kept, ", "), removed
end

function SA_Watchlist.Toggle(text, entry, isGuild)
    if not SA_Watchlist.Normalize(entry, isGuild) then return text, nil end
    local updated, removed = SA_Watchlist.Remove(text, entry, isGuild)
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
local SoundAlerter = SoundAlerter

local Plain, SafeUnitName, SafeUnitClass = SA_COMPAT.Plain, SA_COMPAT.SafeUnitName, SA_COMPAT.SafeUnitClass
local Normalize, Match = SA_Watchlist.Normalize, SA_Watchlist.Match
local type, next, wipe = type, next, wipe or function(t) for k in pairs(t) do t[k] = nil end return t end

local WATCH_SPACING = 60
local NOTICE_SPACING = 300
local MATCH_LIMIT = 400
local KEY_LIMIT = 512
local watchAlertAt = {}
local noticeAt, noticeZone = {}, {}
local SEEN_LIMIT = 200
local sessionPlayers, seenGuilds = {}, {}
local seenVersion = 0
local facts = {}
local hush, HushActive = SA_Hush.shared, SA_Hush.Active
local NONE = {}
local cache = { namesText = nil, guildsText = nil, names = {}, guilds = {}, globalNames = NONE, globalGuilds = NONE, globalVersion = 0 }
local state = { version = 0, active = false }
local matchKind, matchCount = {}, 0
local nameKeys, nameKeyCount = {}, 0

local function Sets(profile)
    local namesText = profile.watchNamesText or ""
    local guildsText = profile.watchGuildsText or ""
    local changed = false
    if cache.namesText ~= namesText then
        cache.namesText = namesText
        cache.names = SA_Watchlist.Parse(namesText, false)
        changed = true
    end
    if cache.guildsText ~= guildsText then
        cache.guildsText = guildsText
        cache.guilds = SA_Watchlist.Parse(guildsText, true)
        changed = true
    end
    local hitList = SoundAlerter.HitList
    local globalNames, globalGuilds, globalVersion = NONE, NONE, 0
    if hitList and profile.watchlistEnabled then globalNames, globalGuilds, globalVersion = hitList:GlobalSets() end
    if globalVersion ~= cache.globalVersion or globalNames ~= cache.globalNames then
        cache.globalVersion, cache.globalNames, cache.globalGuilds = globalVersion, globalNames, globalGuilds
        changed = true
    end
    local personal = (profile.watchlistEnabled and (next(cache.names) ~= nil or next(cache.guilds) ~= nil)) and true or false
    local active = personal or next(globalNames) ~= nil or next(globalGuilds) ~= nil
    if changed or active ~= state.active then
        state.active, state.personal = active, personal
        state.version = state.version + 1
        wipe(matchKind)
        matchCount = 0
    end
    return cache.names, cache.guilds
end

local function NameKey(name)
    local key = nameKeys[name]
    if key ~= nil then return key end
    if nameKeyCount >= KEY_LIMIT then
        wipe(nameKeys)
        nameKeyCount = 0
    end
    key = Normalize(name, false) or false
    nameKeys[name] = key
    nameKeyCount = nameKeyCount + 1
    return key
end

local function PlayerKey(name)
    if type(name) ~= "string" then return nil end
    return NameKey(name) or nil
end

local function NameWatched(names, name)
    if type(name) ~= "string" then return false end
    local key = NameKey(name)
    return key and names[key] and true or false
end

local function NameKind(names, name)
    if type(name) ~= "string" then return false end
    local key = NameKey(name)
    if not key then return false end
    if names[key] then return "personal" end
    if cache.globalNames[key] then return "global" end
    return false
end

local function GlobalRank(name)
    local key = type(name) == "string" and NameKey(name)
    local entry = key and cache.globalNames[key]
    return entry and entry.rank or nil
end

local function MatchUnit(names, guilds, guid, unit)
    local cached = matchKind[guid]
    if cached ~= nil then return cached or nil end
    local name = SafeUnitName(unit)
    local guild = Plain((GetGuildInfo(unit)))
    local kind = Match(names, guilds, name, guild)
    if not kind then
        local global = Match(cache.globalNames, cache.globalGuilds, name, guild)
        if global then kind = global == "name" and "global" or "globalguild" end
    end
    if kind or (name ~= nil and (guild ~= nil or (next(guilds) == nil and next(cache.globalGuilds) == nil))) then
        matchKind[guid] = kind or false
        matchCount = matchCount + 1
    end
    return kind, name, guild
end

local function Label(global, name)
    if not global then return "|cffFF7D0AHit List:|r" end
    local rank = GlobalRank(name)
    return "|cffFFB03BWanted" .. (rank and (" #" .. rank) or "") .. ":|r"
end

local function GlobalAlerts(self)
    return self.db1.profile.hitListGlobalAlerts ~= false
end

local function ZoneOnly(self)
    return self.db1.profile.hitListWantedRange ~= "all"
end

local function FireWatchAlert(self, guid, name, guild, now, spotter, global)
    watchAlertAt[guid] = now
    local context = self.Emitter:Context("watch")
    context.sound, context.category = "watchlist.mp3", "watchlistAlerts"
    self.Emitter:Emit(context)
    self:Print(string.format("%s %s%s is nearby%s", Label(global, name), tostring(name or "A watched player"), guild and (" <" .. guild .. ">") or "", spotter and (" (spotted by " .. spotter .. ")") or ""))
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
    return store
end

local function MakeRoom(store)
    local count, oldestKey, oldestAt = 0, nil, nil
    for key, record in pairs(store) do
        count = count + 1
        local at = type(record) == "table" and record.at or 0
        if not oldestAt or at < oldestAt then oldestKey, oldestAt = key, at end
    end
    if count >= SEEN_LIMIT and oldestKey then store[oldestKey] = nil end
end

local function Clear()
    facts.second, facts.level, facts.race, facts.mapID, facts.x, facts.y, facts.at, facts.guild = nil, nil, nil, nil, nil, nil, nil, nil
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
    record.at, record.name, record.class = known and known.at or time(), name, class or record.class
    record.zone, record.spotter = zone or record.zone, spotter
    if known then
        record.second = known.second or record.second
        record.level = known.level or record.level
        record.race = known.race or record.race
        record.guild = known.guild or record.guild
        if zone or known.mapID then
            record.mapID, record.x, record.y = known.mapID, known.x, known.y
        end
    end
    seenVersion = seenVersion + 1
    local hitList = store ~= seenGuilds and record.mapID and record.x and SoundAlerter.HitList
    if hitList then hitList:Trail(key, record.mapID, record.x, record.y, record.at) end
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
    known.second = Name(select(2, UnitName(unit)))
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

local function RefreshViews(self, profile, quiet)
    Sets(profile)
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
    RefreshViews(self, profile)
end

local function Write(self, field, text)
    local owner = self.HitList and self.HitList.SetSetting and self.HitList or self.Core
    owner:SetSetting(field, text)
end

function SoundAlerter:RefreshWatched(quiet)
    RefreshViews(self, self.db1.profile, quiet)
end

function SoundAlerter:NoteSpot(name, class, mapID, x, y, at, spotter)
    local key = PlayerKey(name)
    if not key or not mapID then return end
    local store = PlayerStore()
    local record = store[key]
    at = at or time()
    if record and record.at and record.at > at then return end
    local known = Clear()
    known.mapID, known.x, known.y, known.at = mapID, x, y, at
    Note(store, key, name, class, MapZone(mapID), spotter, known)
end

function SoundAlerter:WatchSeenVersion()
    return seenVersion
end

function SoundAlerter:WatchSeen(key, isGuild)
    if not key then return nil end
    return (isGuild and seenGuilds or PlayerStore())[key]
end

function SoundAlerter:WatchState()
    Sets(self.db1.profile)
    return state
end

function SoundAlerter:IsWatchedGuid(guid)
    if not guid then return false end
    Sets(self.db1.profile)
    if not state.active then return false end
    return matchKind[guid] and true or false
end

function SoundAlerter:WatchGuidKind(guid)
    if not guid then return false end
    Sets(self.db1.profile)
    if not state.active then return false end
    local kind = matchKind[guid]
    if not kind then return false end
    return (kind == "global" or kind == "globalguild") and "global" or "personal"
end

function SoundAlerter:IsWatchedName(name)
    local names = Sets(self.db1.profile)
    if not state.personal then return false end
    return NameWatched(names, name)
end

function SoundAlerter:IsWatchedGuild(name)
    local _, guilds = Sets(self.db1.profile)
    if not state.personal then return false end
    local key = Normalize(name, true)
    return key and guilds[key] and true or false
end

function SoundAlerter:WatchKind(name)
    local names = Sets(self.db1.profile)
    if not state.active then return false end
    if not state.personal then names = NONE end
    return NameKind(names, name)
end

function SoundAlerter:WatchFiredNow(guid)
    return guid ~= nil and watchAlertAt[guid] == GetTime()
end

function SoundAlerter:StampWatched(record)
    local names = Sets(self.db1.profile)
    if record.watchVer ~= state.version or record.watchName ~= record.name then
        record.watchVer, record.watchName = state.version, record.name
        local kind = false
        if state.active then
            kind = NameKind(state.personal and names or NONE, record.name)
            if not kind then
                local matched = matchKind[record.guid]
                if matched then kind = (matched == "global" or matched == "globalguild") and "global" or "personal" end
            end
        end
        record.watched = kind
    end
    return record.watched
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
            Note(PlayerStore(), PlayerKey(name), name, SafeUnitClass(record), HereZone(), nil, UnitFacts(record))
        end
    end
    Write(self, "watchNamesText", text)
    ReportChange(self, profile, name:match("^%s*(.-)%s*$"), result)
    return result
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
    local profile = self.db1.profile
    local names = Sets(profile)
    if not state.personal or not NameWatched(names, name) then return false end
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
    FireWatchAlert(self, guid, record.name, nil, now, spotter, global)
    local toasts = self.ProximityToasts
    if toasts and toasts:GetSettings().enabled then
        local sighting = toasts:Sighting()
        sighting.name, sighting.class, sighting.guid, sighting.level = record.name, record.class, guid, record.level
        local tag = global and "WANTED" or "HIT LIST"
        sighting.title, sighting.watched = spotter and (tag .. "  spotted by " .. spotter) or tag, record.watched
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
    self:Print(string.format("%s %s reported in %s%s", Label(global, record.name), tostring(record.name or "A watched player"), zone, spotter and (" (spotted by " .. spotter .. ")") or ""))
    return true
end

function SoundAlerter:CheckWatchlist(unit)
    local profile = self.db1.profile
    local names, guilds = Sets(profile)
    if not state.active then return nil end
    if not UnitExists(unit) or not UnitIsPlayer(unit) or not UnitIsEnemy("player", unit) then return nil end
    local guid, byName = SA_Plates.UnitKey(unit)
    if not guid then return nil end
    local kind, name, guild = MatchUnit(names, guilds, guid, unit)
    if not kind then return nil end
    local global = kind == "global" or kind == "globalguild"
    if global and not GlobalAlerts(self) then
        if kind == "global" and name ~= nil then Note(PlayerStore(), PlayerKey(name), name, SafeUnitClass(unit), HereZone(), nil, UnitFacts(unit)) end
        return kind
    end
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return kind end
    local last = watchAlertAt[guid]
    if last and now - last < WATCH_SPACING then return kind end
    if not self.Emitter:Open("watch") then return kind end

    if name == nil then
        name = SafeUnitName(unit)
        guild = Plain((GetGuildInfo(unit)))
    end
    self:Debug("Watchlist", "%s matched by %s (guild %s)", tostring(name), kind, tostring(guild))
    FireWatchAlert(self, guid, name, guild, now, nil, global)
    local class = SafeUnitClass(unit)
    if kind == "guild" or kind == "globalguild" then
        Note(seenGuilds, Normalize(guild, true), name, class, HereZone(), nil)
    else
        Note(PlayerStore(), PlayerKey(name), name, class, HereZone(), nil, UnitFacts(unit))
    end
    if profile.shareAlertsSend and not byName and not global then self:ShareAlert("W", guid, 0, SafeUnitClass(unit), nil, name) end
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
    if matchCount > MATCH_LIMIT then
        wipe(matchKind)
        matchCount = 0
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

    if command == "watch" then
        local text, added = SA_Watchlist.Add(profile[field], entry, isGuild)
        Write(self, field, text)
        if added then
            ReportChange(self, profile, entry, "added")
        else
            self:Print(entry .. " is already on the list or empty.")
        end
    else
        local text, removed = SA_Watchlist.Remove(profile[field], entry, isGuild)
        Write(self, field, text)
        if removed then
            ReportChange(self, profile, entry, "removed")
        else
            self:Print(entry .. " was not on the list.")
        end
    end
end
end
