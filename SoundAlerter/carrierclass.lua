local SoundAlerter = LibStub("AceAddon-3.0"):GetAddon("SoundAlerter")
local COMPAT = SA_COMPAT
local Plain = COMPAT.Plain
local math_huge, math_min = math.huge, math.min

local Carrier = {}
Carrier.__index = Carrier

local TTL = 60
local EPOCH_FLOOR = 1000000000
local ROOM_ALONE, ROOM_RAID, ROOM_BIG_RAID = 30, 50, 120
local SAVED_ROOM, SAVED_AGE = 500, 2592000
local FIXED_TOKENS = { "target", "focus", "mouseover" }
local PARTY_TOKENS = {}
for index = 1, 4 do
    PARTY_TOKENS[#PARTY_TOKENS + 1] = "party" .. index
    PARTY_TOKENS[#PARTY_TOKENS + 1] = "party" .. index .. "target"
end
local RAID_TOKENS = {}
for index = 1, 40 do
    RAID_TOKENS[#RAID_TOKENS + 1] = "raid" .. index
    RAID_TOKENS[#RAID_TOKENS + 1] = "raid" .. index .. "target"
end

local function SameName(name, second, wanted, wantedMain)
    if type(name) ~= "string" then return false end
    local lowered = name:lower()
    if lowered == wanted or lowered == wantedMain then return true end
    return type(second) == "string" and second ~= "" and lowered .. " " .. second:lower() == wanted
end

local function Scan(tokens, last, wanted, wantedMain)
    for index = 1, last do
        local unit = tokens[index]
        if UnitExists(unit) then
            local name, second = UnitName(unit)
            if SameName(Plain(name), Plain(second), wanted, wantedMain) then
                local _, class = UnitClass(unit)
                return Plain(class), true
            end
        end
    end
    return nil, false
end

local function FromUnits(playerName)
    local wanted = playerName:lower()
    local wantedMain = wanted:match("^[^%s%-]+") or wanted
    local class, found = Scan(FIXED_TOKENS, #FIXED_TOKENS, wanted, wantedMain)
    if not found then class, found = Scan(PARTY_TOKENS, math_min(COMPAT.GetNumPartyMembers(), 4) * 2, wanted, wantedMain) end
    if not found then class = Scan(RAID_TOKENS, math_min(COMPAT.GetNumRaidMembers(), 40) * 2, wanted, wantedMain) end
    return class
end

local function Room()
    local raid = COMPAT.GetNumRaidMembers()
    return raid > 20 and ROOM_BIG_RAID or raid > 0 and ROOM_RAID or ROOM_ALONE
end

local function Count(names)
    local count = 0
    for _ in pairs(names) do count = count + 1 end
    return count
end

local function DropOldest(names, field)
    local oldest, oldestAt = nil, math_huge
    for name, entry in pairs(names) do
        local at = entry[field] or 0
        if at < oldestAt then oldest, oldestAt = name, at end
    end
    if oldest then names[oldest] = nil end
    return oldest ~= nil
end

function Carrier.New(settings)
    local self = setmetatable({ settings = settings, recent = {}, recentCount = 0, saved = nil, savedCount = 0 }, Carrier)
    self:ResetStats()
    return self
end

function Carrier:ResetStats()
    self.stats = { hits = 0, misses = 0, evictions = 0, savedHits = 0 }
end

function Carrier:Saved()
    local settings = self.settings()
    local saved = settings.persistentClassCache
    if type(saved) ~= "table" then
        saved = {}
        settings.persistentClassCache = saved
    end
    if saved ~= self.saved then self.saved, self.savedCount = saved, Count(saved) end
    return saved, settings
end

function Carrier:Recent(playerName, now)
    local entry = self.recent[playerName]
    if not entry then return nil end
    if now - entry.at <= TTL then return entry end
    self.recent[playerName] = nil
    self.recentCount = self.recentCount - 1
    return nil
end

function Carrier:Keep(playerName, class, now)
    if self.recentCount >= Room() and DropOldest(self.recent, "at") then
        self.recentCount = self.recentCount - 1
        self.stats.evictions = self.stats.evictions + 1
    end
    self.recent[playerName] = { class = class or false, at = now }
    self.recentCount = self.recentCount + 1
    local saved, settings = self:Saved()
    if not class or not settings.persistentCacheEnabled then return end
    if self.savedCount >= (settings.persistentCacheMaxSize or SAVED_ROOM) and DropOldest(saved, "lastSeen") then
        self.savedCount = self.savedCount - 1
    end
    if not saved[playerName] then self.savedCount = self.savedCount + 1 end
    saved[playerName] = { class = class, lastSeen = time() }
end

function Carrier:Of(playerName)
    local saved, settings = self:Saved()
    local known = settings.persistentCacheEnabled and saved[playerName]
    if known then
        known.lastSeen = time()
        self.stats.savedHits = self.stats.savedHits + 1
        return known.class
    end
    local scored = SA_Scoreboard.ClassFor(SoundAlerter.scoreboardClasses, playerName)
    if scored then return scored end
    local now = GetTime()
    local recent = self:Recent(playerName, now)
    if recent then
        self.stats.hits = self.stats.hits + 1
        if not recent.class then return nil end
        recent.at = now
        return recent.class
    end
    self.stats.misses = self.stats.misses + 1
    local class = FromUnits(playerName)
    self:Keep(playerName, class, now)
    return class
end

function Carrier:Sweep()
    local saved, settings = self:Saved()
    if not settings.persistentCacheEnabled then return end
    local now, age = time(), settings.persistentCacheMaxAge or SAVED_AGE
    for name, entry in pairs(saved) do
        if not entry.lastSeen or entry.lastSeen < EPOCH_FLOOR then entry.lastSeen = now end
        if now - entry.lastSeen > age then
            saved[name] = nil
            self.savedCount = self.savedCount - 1
        end
    end
end

function Carrier:Clear()
    self.settings().persistentClassCache = {}
    self.recent, self.recentCount = {}, 0
end

function Carrier:Sizes()
    local _, settings = self:Saved()
    return self.recentCount, Room(), self.savedCount, settings.persistentCacheMaxSize or SAVED_ROOM
end

SA_CarrierClass = Carrier
