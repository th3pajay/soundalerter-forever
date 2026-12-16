local SoundAlerter = SoundAlerter
local Model = SA_HitListModel
local Messaging = SA_Messaging
local Plain = SA_COMPAT.Plain
local HitList = SoundAlerter.HitList

HitList.CLAIM_WINDOW = 3
HitList.DEAD_KEEP = 8
HitList.TAKEN_SPACING = 120
HitList.RECENT = 14
HitList.DEATHS = 200
HitList.RECHECK = 1
HitList.CROWN_WAIT = 600

local UNITS = { "target", "focus", "mouseover" }
local LOOKS = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus", UPDATE_MOUSEOVER_UNIT = "mouseover" }
local HUNTER_BLUE = { 0.4, 0.8, 1 }
local GOLD = { 1, 0.82, 0.2 }
local WANTED = { 1, 0.69, 0.23 }

local WEEK_SECONDS = Model.WEEK * 86400

local frame, lastKills, killAt
local killLeft = 0
local dead = {}
local deaths, deathCount = {}, 0
local deadUnit = {}
local recheck = false
local claimLimits = {}
local claim = {}
local takenSaid = {}
local seasonCache, seasonEnd, monthCache, monthEnd
local made, mine = {}, {}
local tooltipHooked = false

local function Say(text)
    SoundAlerter:Print(text)
end

local function Zone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

local function SessionKills()
    if not GetPVPSessionStats then return nil end
    local ok, kills = pcall(GetPVPSessionStats)
    kills = ok and Plain(kills) or nil
    return type(kills) == "number" and kills or nil
end

function HitList:Season()
    local now = GetServerTime()
    if seasonCache and now < seasonEnd then return seasonCache, seasonEnd - now end
    local reset, unsure
    local api = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
    if api then
        local ok, left = pcall(api)
        left = ok and Plain(left) or nil
        if type(left) == "number" and left > 0 and left <= Model.WEEK * 86400 then reset = now + math.floor(left) end
        local data = self:Local()
        if data and reset then
            data.resetAt = reset
        elseif data and type(data.resetAt) == "number" then
            reset = data.resetAt + math.max(0, math.floor((now - data.resetAt) / WEEK_SECONDS) + 1) * WEEK_SECONDS
        end
        unsure = reset == nil
    end
    seasonCache = Model.Season(SA_GlobalSight.Day(now), reset and math.floor(reset / 86400) or nil)
    seasonEnd = reset or (seasonCache + Model.WEEK) * 86400
    if unsure then
        local season, left = seasonCache, seasonEnd - now
        seasonCache = nil
        return season, left, true
    end
    return seasonCache, seasonEnd - now
end

function HitList:Month()
    local now = GetServerTime()
    if monthCache and now < monthEnd then return monthCache, monthEnd - now end
    local clock = date("!*t", now)
    monthCache = Model.Month(clock.year, clock.month)
    monthEnd = now + Model.MonthLeft(clock)
    return monthCache, monthEnd - now
end

local function Me()
    local _, class = UnitClass("player")
    mine.class = Plain(class)
    mine.race = Plain((select(3, UnitRace("player"))))
    mine.level = Plain(UnitLevel("player"))
    mine.guild = Plain((GetGuildInfo("player")))
    return mine
end

local function Minute()
    return math.floor(GetServerTime() / 60)
end

local function WeekOf(minute)
    local season, left, unsure = HitList:Season()
    if unsure then
        local data = HitList:Local()
        local known = data and Model.Board(data).week.key or -1
        if known >= 0 and math.abs(season - known) < Model.WEEK then return known end
        return season
    end
    local start = GetServerTime() + left - WEEK_SECONDS
    if minute * 60 < start then return season - Model.WEEK end
    return season
end

local function MonthOf(minute)
    local clock = date("!*t", minute * 60)
    return math.min(Model.Month(clock.year, clock.month), (HitList:Month()))
end

local function Made(hunter, target, class, guild, minute, mapID, x, y, own, unranked)
    made.hunter, made.target, made.class, made.guild, made.minute = hunter, target, class, guild, minute
    made.map, made.x, made.y, made.own, made.unranked = mapID, x, y, own, unranked
    made.week, made.month = WeekOf(minute), MonthOf(minute)
    return made
end

local function Listed(name, guild)
    if HitList:Has(name) then return true end
    if not guild then return false end
    return SoundAlerter:IsWatchedGuild(guild) or HitList:Wanted(name, guild) ~= nil
end

local function EnemyName(unit)
    if not UnitExists(unit) or Plain(UnitIsPlayer(unit)) ~= true or Plain(UnitIsEnemy("player", unit)) ~= true then return nil end
    return SA_COMPAT.SafeUnitName(unit)
end

local function Forget()
    deaths, deathCount = {}, 0
end

local function Mark(name, at)
    if deaths[name] == nil then
        if deathCount >= HitList.DEATHS then Forget() end
        deathCount = deathCount + 1
    end
    deaths[name] = at
end

local function Look(unit)
    local state = Plain(UnitIsDeadOrGhost(unit))
    deadUnit[unit] = state == true
    if state == nil or (state ~= true and deathCount == 0) then return end
    local name = EnemyName(unit)
    if not name then return end
    if state ~= true then
        if deaths[name] ~= nil then
            deaths[name] = nil
            deathCount = deathCount - 1
        end
    elseif deaths[name] == nil then
        Mark(name, -1)
    end
end

local function Fresh(name)
    local at = deaths[name]
    return at == nil or (at >= 0 and GetTime() - at <= HitList.CLAIM_WINDOW)
end

local function DeadListed(unit)
    if Plain(UnitIsDeadOrGhost(unit)) ~= true then return nil end
    local name = EnemyName(unit)
    if not name then return nil end
    local guild = Plain((GetGuildInfo(unit)))
    if type(guild) ~= "string" or guild == "" then guild = nil end
    if not Listed(name, guild) then return nil end
    local _, class = UnitClass(unit)
    return name, Plain(class), guild
end

function HitList:SendClaim(row)
    local db = self.db
    if self:Mode() ~= "vote" or not db or db.hitListShareTakedowns == false then return false end
    if row.u or not self:Wanted(row.t, row.g) then return false end
    return self:ShareClaim(Model.EncodeClaim(row.t, row.c, row.m, row.map, row.x, row.y, row.g, Me()))
end

local TOLD = { sent = "Claimed for your faction.", queued = "Your faction hears of it as soon as the channel is free." }

local function WantedAs(entry, guild)
    if not entry then return "" end
    if entry.kind == "g" then return string.format(" of %s (Wanted #%d)", guild, entry.rank or 0) end
    return string.format(" (Wanted #%d)", entry.rank or 0)
end

function HitList:Claim(name, class, guild)
    local data = self:Local()
    local own = Plain((UnitName("player")))
    if not data or type(own) ~= "string" then return nil end
    local mapID, x, y = HitList.PlayerSpot()
    local entry, minute = self:Wanted(name, guild), Minute()
    local full = entry ~= nil and Model.DayCount(data, own, minute) >= Model.CLAIM_DAILY
    local row = Model.AddTakedown(data, Made(own, name, class, guild, minute, mapID, x, y, true, full or not entry))
    if not row then return nil end
    Model.Person(data, own, Me(), time())
    self:Touch()
    if row.map then self:Spotted(row.k, row.t, row.c, row.map, row.x, row.y, time()) end
    local told = full and string.format("Not ranked: %d takedowns a day count.", Model.CLAIM_DAILY) or TOLD[self:SendClaim(row)] or "Kept on your Hunters tab."
    Say(string.format("|cffFFB03BTakedown:|r %s%s. %s", row.t, WantedAs(entry, row.g), told))
    if self:IsHunting(row.t) then
        self:StopHunt(true)
        Say("Hunt over: you took down " .. row.t .. ".")
    end
    return row
end

function HitList:OnClaim(text, sender)
    if not Model.DecodeClaim(text, claim) then return "rejected" end
    local hunter = Model.Display("p", Messaging.MainName(sender) or sender)
    if not hunter or not Model.Valid("p", hunter) then return "rejected" end
    local entry = self:Wanted(claim.name, claim.guild)
    if not entry then return "ignored" end
    if math.abs(claim.minute - Minute()) > Model.CLAIM_SKEW then return "ignored" end
    if not Model.ClaimAdmit(claimLimits, hunter:lower(), self:Day()) then return "ignored" end
    local data = self:Local()
    local row = data and Model.AddTakedown(data, Made(hunter, claim.name, claim.class, claim.guild, claim.minute, claim.mapID, claim.x, claim.y, false))
    if not row then return "ignored" end
    Model.Person(data, hunter, claim.shared and claim.me or nil, time())
    self:Touch()
    if row.map then self:Spotted(row.k, row.t, row.c, row.map, row.x, row.y, math.min(time(), row.m * 60), hunter) end
    local now = GetTime()
    local said = takenSaid[row.k]
    local db = self.db
    if db and db.hitListNews ~= false and (not said or now - said >= HitList.TAKEN_SPACING) then
        takenSaid[row.k] = now
        local zone = Zone(row.map)
        local who = entry.kind == "g" and (row.t .. WantedAs(entry, row.g)) or string.format("Wanted #%d %s", entry.rank or 0, row.t)
        Say(string.format("|cffFFB03BTakedown:|r %s took down %s%s.", hunter, who, zone and (" in " .. zone) or ""))
    end
    return "added"
end

local function Claimable(name, class, guild)
    return HitList:Claim(name, class, guild) ~= nil
end

local function TakeLeft(name, class, guild)
    if not killAt or killLeft <= 0 or GetTime() - killAt > HitList.CLAIM_WINDOW then return false end
    if Claimable(name, class, guild) then killLeft = killLeft - 1 end
    return true
end

local function Remember(name, class, guild, now)
    for index = #dead, 1, -1 do
        if now - dead[index].at > HitList.CLAIM_WINDOW or dead[index].name == name then table.remove(dead, index) end
    end
    if #dead >= HitList.DEAD_KEEP then table.remove(dead, 1) end
    dead[#dead + 1] = { name = name, class = class, guild = guild, at = now }
end

local function OnHealth(unit)
    local state = Plain(UnitIsDeadOrGhost(unit))
    if state == nil or state == (deadUnit[unit] == true) then return end
    if not state then return Look(unit) end
    deadUnit[unit] = true
    local known = EnemyName(unit)
    if not known or deaths[known] ~= nil then return end
    local now = GetTime()
    Mark(known, now)
    local name, class, guild = DeadListed(unit)
    if name and not TakeLeft(name, class, guild) then Remember(name, class, guild, now) end
end

local Recheck

local function LookAgain()
    if recheck or killLeft <= 0 or not killAt or GetTime() - killAt > HitList.CLAIM_WINDOW then return end
    recheck = true
    C_Timer.After(HitList.RECHECK, Recheck)
end

function Recheck()
    recheck = false
    if HitList.InInstance() then return end
    OnHealth("target")
    OnHealth("focus")
    LookAgain()
end

local function OnKills()
    local kills = SessionKills()
    if not kills then return end
    local gained = lastKills and (kills < lastKills and kills or kills - lastKills) or 0
    lastKills = kills
    if gained <= 0 or HitList.InInstance() then return end
    local now = GetTime()
    local claimed = 0
    for _, unit in ipairs(UNITS) do
        if claimed >= gained then break end
        local name, class, guild = DeadListed(unit)
        if name and Fresh(name) and Claimable(name, class, guild) then claimed = claimed + 1 end
    end
    for index = #dead, 1, -1 do
        local item = dead[index]
        dead[index] = nil
        if claimed < gained and now - item.at <= HitList.CLAIM_WINDOW and Claimable(item.name, item.class, item.guild) then claimed = claimed + 1 end
    end
    killAt, killLeft = now, gained - claimed
    LookAgain()
end

local function OnPlateRemoved(unit)
    local name, class, guild = DeadListed(unit)
    if not name or HitList.InInstance() then return end
    local now = GetTime()
    Mark(name, now)
    if not TakeLeft(name, class, guild) then Remember(name, class, guild, now) end
end

local function StopLooking()
    frame:UnregisterEvent("NAME_PLATE_UNIT_REMOVED")
    frame:UnregisterEvent("UNIT_HEALTH")
    for event in pairs(LOOKS) do frame:UnregisterEvent(event) end
    for index = #dead, 1, -1 do dead[index] = nil end
end

local function WatchDeaths()
    Forget()
    if HitList.InInstance() then return StopLooking() end
    frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    frame:RegisterUnitEvent("UNIT_HEALTH", "target", "focus")
    for event, unit in pairs(LOOKS) do
        frame:RegisterEvent(event)
        Look(unit)
    end
end

local function OnEvent(_, event, unit)
    if event == "PLAYER_PVP_KILLS_CHANGED" then
        OnKills()
    elseif event == "UNIT_HEALTH" then
        OnHealth(unit)
    elseif LOOKS[event] then
        Look(LOOKS[event])
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        OnPlateRemoved(unit)
    elseif event == "PLAYER_ENTERING_WORLD" then
        WatchDeaths()
    end
end

function HitList:Titles()
    local data = self:Local()
    local titles = data and data.titles
    if not titles or titles.season ~= self:Season() then return nil end
    return titles
end

local function TitleOf(key)
    local titles = HitList:Titles()
    if not titles then return nil end
    if titles.hunterKey == key then return "hunter" end
    if titles.wantedKey == key then return "wanted" end
    return nil
end

local function KeyOf(name)
    local main = type(name) == "string" and Model.Display("p", name)
    return main and main:lower() or nil, main
end

function HitList:Title(name)
    local key = KeyOf(name)
    return key and TitleOf(key) or nil
end

function HitList:ChampionTitle()
    local data = self:Local()
    local champion = data and data.champion
    if not champion or champion.season ~= self:Month() then return nil end
    return champion
end

local function ChampionOf(key)
    local champion = HitList:ChampionTitle()
    return champion ~= nil and champion.hunterKey ~= nil and key == champion.hunterKey
end

function HitList:Champion(name)
    local key = KeyOf(name)
    return key ~= nil and ChampionOf(key)
end

function HitList:CheckSeason()
    local data = self:Local()
    if not data then return nil end
    local wanted
    for _, entry in ipairs(self:Ranked()) do
        if entry.kind == "p" and (entry.score or 0) > 0 then
            wanted = entry
            break
        end
    end
    local season, weekLeft, unsure = self:Season()
    local month = self:Month()
    if unsure then return data.titles, data.champion end
    local now = GetServerTime()
    if data.titles and WEEK_SECONDS - weekLeft < HitList.CROWN_WAIT then season = data.titles.season end
    if data.champion and MonthOf(math.floor((now - HitList.CROWN_WAIT) / 60)) < month then month = data.champion.season end
    local before, beforeMonth = data.titles, data.champion
    local titles, champion, weekSay, monthSay = Model.Titles(data, season, month, wanted)
    if titles ~= before or champion ~= beforeMonth then self:Touch() end
    local db = self.db
    local loud = db and db.hitListNews ~= false
    if weekSay and loud then
        local parts = {}
        if titles.hunter then parts[#parts + 1] = SA_HitListGrove.Tag("week") .. string.format("Hunter of the week: %s (%d takedowns).", titles.hunter, titles.count or 0) end
        if titles.wanted then parts[#parts + 1] = SA_HitListGrove.Tag("wanted") .. "Most wanted: " .. titles.wanted .. "." end
        Say("|cffFFB03BHit List, new week.|r " .. table.concat(parts, " "))
    end
    if monthSay and loud then
        Say(string.format("|cffFFD133Hit List, new month.|r %sChampion of the month: %s (%d takedowns).", SA_HitListGrove.Tag("month"), champion.hunter, champion.count or 0))
    end
    return titles, champion
end

local function PeriodKey(period)
    if period == "month" then return (HitList:Month()) end
    if period == "all" then return 0 end
    return (HitList:Season())
end

local FIELDS = { week = "s", month = "mo" }

local function Empty(out)
    for index = #out, 1, -1 do out[index] = nil end
    return 0
end

function HitList:Hunters(period, out)
    local data = self:Local()
    if not data then return Empty(out) end
    return Model.Hunters(data, period, PeriodKey(period), out)
end

function HitList:HunterOf(period, name)
    local data = self:Local()
    return data and Model.HunterOf(data, period, PeriodKey(period), name) or nil
end

function HitList:Recent(out, limit, period, hunter)
    local data = self:Local()
    if not data then return Empty(out) end
    local field = FIELDS[period]
    return Model.Recent(data, out, limit or HitList.RECENT, field, field and PeriodKey(period) or nil, type(hunter) == "string" and hunter:lower() or nil)
end

function HitList:Person(name)
    local data = self:Local()
    if not data or type(name) ~= "string" then return nil end
    Model.Board(data)
    return data.people[name:lower()]
end

function HitList:TitlesOf(name, months)
    local data = self:Local()
    if not data then return Empty(months) end
    return Model.TitlesOf(data, name, months)
end

function HitList:Rank(name)
    local record = self:HunterOf("all", Model.Display("p", name))
    local count = record and record.count or 0
    local index, rank, nextRank = Model.Rank(count)
    return index, rank, nextRank, count
end

function HitList:Champions(kind, out)
    local data = self:Local()
    if not data then return Empty(out) end
    return Model.Champions(data, kind, out)
end

function HitList:TopRanks(out)
    local data = self:Local()
    if not data then return Empty(out) end
    return Model.TopRanks(data, out)
end

function HitList:Hall()
    local data = self:Local()
    if not data then return nil end
    Model.Board(data)
    return data.hall
end

function HitList:Taken(kind, name)
    local data = self:Local()
    if not data then return 0, nil end
    return Model.Taken(data, self:Season(), kind == "g" and "g" or "p", name)
end

local function OnUnitTooltip(tooltip)
    local db = HitList.db
    if not db or not db.watchlistEnabled or db.hitListTooltips == false then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    unit = ok and Plain(unit) or nil
    if type(unit) ~= "string" or Plain(UnitIsPlayer(unit)) ~= true then return end
    local key, main = KeyOf(SA_COMPAT.SafeUnitName(unit))
    if not key then return end
    local title = TitleOf(key)
    local data = HitList:Local()
    local record = data and Model.Board(data).all.hunters[key]
    local count = record and record.count or 0
    local index, rank = Model.Rank(count)
    if index > 0 then
        local color = rank.color
        tooltip:AddLine(SA_HitListGrove.Tag(SA_HitListGrove.RankKey(index)) .. string.format("%s  ·  %d takedown%s", rank.name, count, count == 1 and "" or "s"), color[1], color[2], color[3])
    end
    if ChampionOf(key) then tooltip:AddLine(SA_HitListGrove.Tag("month") .. "Champion of the month", GOLD[1], GOLD[2], GOLD[3]) end
    if title == "hunter" then
        tooltip:AddLine(SA_HitListGrove.Tag("week") .. "Hunter of the week", HUNTER_BLUE[1], HUNTER_BLUE[2], HUNTER_BLUE[3])
    elseif title == "wanted" then
        tooltip:AddLine(SA_HitListGrove.Tag("wanted") .. "Most wanted", WANTED[1], WANTED[2], WANTED[3])
    end
    if title ~= "wanted" and Plain(UnitIsEnemy("player", unit)) == true then
        local entry = HitList:Global(main)
        if entry then tooltip:AddLine("Wanted #" .. (entry.rank or 0) .. " on the Hit List", WANTED[1], WANTED[2], WANTED[3]) end
    end
end

local function HookTooltip()
    if tooltipHooked then return end
    local kinds = Enum and Enum.TooltipDataType
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and kinds and kinds.Unit then
        tooltipHooked = true
        TooltipDataProcessor.AddTooltipPostCall(kinds.Unit, function(tooltip)
            if tooltip == GameTooltip then OnUnitTooltip(tooltip) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        tooltipHooked = true
        GameTooltip:HookScript("OnTooltipSetUnit", OnUnitTooltip)
    end
end

function HitList:ApplyTakedowns(changedKey)
    if changedKey ~= nil and changedKey ~= "watchlistEnabled" then return end
    local db = self.db
    local on = db and db.watchlistEnabled and true or false
    if on and not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    if not frame then return end
    if on then
        lastKills = SessionKills()
        frame:RegisterEvent("PLAYER_PVP_KILLS_CHANGED")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        WatchDeaths()
        HookTooltip()
    else
        frame:UnregisterEvent("PLAYER_PVP_KILLS_CHANGED")
        frame:UnregisterEvent("PLAYER_ENTERING_WORLD")
        StopLooking()
        Forget()
        killAt, killLeft = nil, 0
    end
end
