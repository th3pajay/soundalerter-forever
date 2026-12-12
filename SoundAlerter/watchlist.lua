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
local seenPlayers, seenGuilds = {}, {}
local seenVersion = 0
local hush, HushActive = SA_Hush.shared, SA_Hush.Active
local cache = { namesText = nil, guildsText = nil, names = {}, guilds = {} }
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
    local active = (profile.watchlistEnabled and (next(cache.names) ~= nil or next(cache.guilds) ~= nil)) and true or false
    if changed or active ~= state.active then
        state.active = active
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

local function MatchUnit(names, guilds, guid, unit)
    local cached = matchKind[guid]
    if cached ~= nil then return cached or nil end
    local name = SafeUnitName(unit)
    local guild = Plain((GetGuildInfo(unit)))
    local kind = Match(names, guilds, name, guild)
    if kind or (name ~= nil and (guild ~= nil or next(guilds) == nil)) then
        matchKind[guid] = kind or false
        matchCount = matchCount + 1
    end
    return kind, name, guild
end

local function FireWatchAlert(self, guid, name, guild, now, spotter)
    watchAlertAt[guid] = now
    local context = self.Emitter:Context("watch")
    context.sound, context.category = "watchlist.mp3", "watchlistAlerts"
    self.Emitter:Emit(context)
    self:Print(string.format("|cffFF7D0AWatchlist:|r %s%s is nearby%s", tostring(name or "A watched player"), guild and (" <" .. guild .. ">") or "", spotter and (" (spotted by " .. spotter .. ")") or ""))
end

local function Note(store, key, name, class, zone, spotter)
    if not key then return end
    local record = store[key]
    if not record then
        record = {}
        store[key] = record
    end
    record.at, record.name, record.class = time(), name, class or record.class
    record.zone, record.spotter = zone or record.zone, spotter
    seenVersion = seenVersion + 1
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

local function RefreshViews(self, profile)
    Sets(profile)
    if OptionsOpen() then LibStub("AceConfigRegistry-3.0"):NotifyChange("SoundAlerter") end
    local toasts = self.ProximityToasts
    if toasts and toasts.RefreshWatched then toasts:RefreshWatched() end
    if self.RefreshEnemyFinder then self:RefreshEnemyFinder() end
end

local function ReportChange(self, profile, entry, result)
    if result == "added" then
        self:Print("Now watching " .. entry .. ".")
        if not profile.watchlistEnabled then
            self:Print("The watchlist is switched off: turn it on under /sa -> Proximity Alerts -> Watchlist.")
        end
    else
        self:Print("No longer watching " .. entry .. ".")
    end
    RefreshViews(self, profile)
end

function SoundAlerter:RefreshWatched()
    RefreshViews(self, self.db1.profile)
end

function SoundAlerter:WatchSeenVersion()
    return seenVersion
end

function SoundAlerter:WatchSeen(key, isGuild)
    if not key then return nil end
    return (isGuild and seenGuilds or seenPlayers)[key]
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

function SoundAlerter:IsWatchedName(name)
    local names = Sets(self.db1.profile)
    if not state.active then return false end
    return NameWatched(names, name)
end

function SoundAlerter:WatchFiredNow(guid)
    return guid ~= nil and watchAlertAt[guid] == GetTime()
end

function SoundAlerter:StampWatched(record)
    local names = Sets(self.db1.profile)
    if record.watchVer ~= state.version or record.watchName ~= record.name then
        record.watchVer, record.watchName = state.version, record.name
        record.watched = state.active and (NameWatched(names, record.name) or (matchKind[record.guid] and true or false)) or false
    end
    return record.watched
end

function SoundAlerter:ToggleWatchName(name)
    if type(name) ~= "string" then return nil end
    local profile = self.db1.profile
    local text, result = SA_Watchlist.Toggle(profile.watchNamesText, name, false)
    if not result then return nil end
    self.Core:SetSetting("watchNamesText", text)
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
    if not state.active or not NameWatched(names, name) then return false end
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
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return false end
    local last = watchAlertAt[guid]
    if last and now - last < WATCH_SPACING then return false end
    if not self.Emitter:Open("watch") then return false end
    local spotter = type(sender) == "string" and sender:match("^[^-]*") or nil
    if spotter == "" then spotter = nil end
    FireWatchAlert(self, guid, record.name, nil, now, spotter)
    Note(seenPlayers, PlayerKey(record.name), record.name, record.class, HereZone(), spotter)
    local toasts = self.ProximityToasts
    if toasts and toasts:GetSettings().enabled then
        local sighting = toasts:Sighting()
        sighting.name, sighting.class, sighting.guid, sighting.level = record.name, record.class, guid, record.level
        sighting.title, sighting.watched = spotter and ("WATCHED  spotted by " .. spotter) or "WATCHED", true
        toasts:ShowToast(sighting)
    end
    return true
end

function SoundAlerter:NoticeGlobalWatch(record, sender)
    local guid = record.guid
    if not guid then return false end
    local now = GetTime()
    if hush.count > 0 and HushActive(hush, guid, now) then return false end
    local last = noticeAt[guid]
    if last and noticeZone[guid] == record.mapID and now - last < NOTICE_SPACING then return false end
    noticeAt[guid], noticeZone[guid] = now, record.mapID
    local info = record.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(record.mapID)
    local zone = info and info.name ~= "" and info.name or "another zone"
    local spotter = type(sender) == "string" and sender:match("^[^-]*") or nil
    if spotter == "" then spotter = nil end
    self:Print(string.format("|cffFF7D0AWatchlist:|r %s reported in %s%s", tostring(record.name or "A watched player"), zone, spotter and (" (spotted by " .. spotter .. ")") or ""))
    Note(seenPlayers, PlayerKey(record.name), record.name, record.class, info and zone or nil, spotter)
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
    FireWatchAlert(self, guid, name, guild, now)
    local class = SafeUnitClass(unit)
    if kind == "guild" then
        Note(seenGuilds, Normalize(guild, true), name, class, HereZone(), nil)
    else
        Note(seenPlayers, PlayerKey(name), name, class, HereZone(), nil)
    end
    if profile.shareAlertsSend and not byName then self:ShareAlert("W", guid, 0, SafeUnitClass(unit), nil, name) end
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
        self:Print("|cffFFD700=== Watchlist (" .. (profile.watchlistEnabled and "on" or "off") .. ") ===|r")
        self:Print("  Names: " .. ((profile.watchNamesText or "") ~= "" and profile.watchNamesText or "none"))
        self:Print("  Guilds: " .. ((profile.watchGuildsText or "") ~= "" and profile.watchGuildsText or "none"))
        self:Print("  /sa watch [guild] <name>, /sa unwatch [guild] <name>, or Ctrl-click a toast or Enemy Finder row")
        return
    end

    if command == "watch" then
        local text, added = SA_Watchlist.Add(profile[field], entry, isGuild)
        self.Core:SetSetting(field, text)
        if added then
            ReportChange(self, profile, entry, "added")
        else
            self:Print(entry .. " is already on the list or empty.")
        end
    else
        local text, removed = SA_Watchlist.Remove(profile[field], entry, isGuild)
        self.Core:SetSetting(field, text)
        if removed then
            ReportChange(self, profile, entry, "removed")
        else
            self:Print(entry .. " was not on the list.")
        end
    end
end
end
