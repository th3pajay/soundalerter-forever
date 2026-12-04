local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Plain = SA_COMPAT.Plain

local DamageMeter = {}
DamageMeter.iconIds = {}

local FOLD_DELAY = 1
local RETRY_DELAY = 2
local CAST_WINDOW = 3
local NAME_CACHE = 300
local PARTY_UNITS = { "party1", "party2", "party3", "party4" }
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_RESET",
    "PLAYER_DEAD", "ENCOUNTER_START", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
    "PLAYER_MONEY", "QUEST_TURNED_IN", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "LOOT_OPENED", "LOOT_CLOSED", "PLAYER_LOGOUT",
}
local DEATH_ROW_MAX = 20

local names, nameCount = {}, 0
local dirty, listeners = {}, {}
local ids, queue, byID = {}, {}, {}
local KEYS = { own = {}, row = {} }
local liveCache = {}
local counts = { hits = Model.NewCounts(), avoid = Model.NewCounts(), casts = {}, kicks = {}, pvp = false, castAt = 0, deaths = 0 }

local function MeterType(name)
    return Enum and Enum.DamageMeterType and Enum.DamageMeterType[name]
end

local function CacheKey(kind, name)
    local list = KEYS[kind]
    local key = list[name]
    if not key then
        key = kind .. ":" .. name
        list[name] = key
    end
    return key
end

local function OwnSource(session)
    local sources = session and session.combatSources
    if type(sources) ~= "table" then return nil end
    for _, source in ipairs(sources) do
        if Plain(source.isLocalPlayer) == true then return source end
    end
    return nil
end

local function Available()
    if not (C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions and C_DamageMeter.GetCombatSessionFromID and MeterType("DamageDone")) then return false end
    if not C_DamageMeter.IsDamageMeterAvailable then return true end
    local ok, available = pcall(C_DamageMeter.IsDamageMeterAvailable)
    return ok and Plain(available) == true
end
DamageMeter.Available = Available

local function SpellName(id)
    local name = names[id]
    if name ~= nil then return name or nil end
    if nameCount >= NAME_CACHE then
        names, nameCount = {}, 0
    end
    local ok, value = pcall(C_Spell.GetSpellName, id)
    value = ok and Plain(value) or nil
    if type(value) ~= "string" or value == "" then value = nil end
    names[id] = value or false
    nameCount = nameCount + 1
    return value
end
DamageMeter.SpellName = SpellName

local function Number(value)
    value = Plain(value)
    if type(value) == "number" then return value end
    return nil
end

local function Text(value)
    value = Plain(value)
    if type(value) == "string" and value ~= "" then return value end
    return nil
end

local function ResetCounts()
    local hits, avoid = counts.hits, counts.avoid
    for i = 1, Model.SLOTS do hits[i], avoid[i] = 0, 0 end
    for name in pairs(counts.casts) do counts.casts[name] = nil end
    for name in pairs(counts.kicks) do counts.kicks[name] = nil end
    counts.pvp = false
    counts.deaths = 0
end

local function TakeCounts(fight)
    local hits, avoid, casts = Model.NewCounts(), Model.NewCounts(), {}
    for i = 1, Model.SLOTS do hits[i], avoid[i] = counts.hits[i], counts.avoid[i] end
    for name, n in pairs(counts.casts) do casts[name] = n end
    fight.hits, fight.avoid, fight.casts = hits, avoid, casts
    if next(counts.kicks) then
        local kicks = {}
        for name, n in pairs(counts.kicks) do kicks[name] = n end
        fight.kicks = kicks
    end
    if counts.pvp then fight.pvp = true end
    if counts.deaths > (fight.deaths or 0) then
        fight.deaths = counts.deaths
        for _, m in pairs(fight.members or {}) do
            if m.me and (m.deaths or 0) < counts.deaths then m.deaths = counts.deaths end
        end
    end
    ResetCounts()
end

local function HostilePlayer(unit)
    return Plain(UnitIsPlayer(unit)) == true and Plain(UnitCanAttack("player", unit)) == true
end

local function PartyBusy()
    for i = 1, #PARTY_UNITS do
        local ok, busy = pcall(UnitAffectingCombat, PARTY_UNITS[i])
        if ok and Plain(busy) == true then return true end
    end
    return false
end

local function ReadSession(id, name)
    local meterType = MeterType(name)
    if not meterType then return nil end
    local ok, session = pcall(C_DamageMeter.GetCombatSessionFromID, id, meterType)
    if not ok or type(session) ~= "table" or type(Plain(session.combatSources)) ~= "table" then return nil end
    return session
end

local function OwnAmount(session)
    if not session then return 0 end
    for _, source in ipairs(session.combatSources) do
        if Plain(source.isLocalPlayer) == true then return Number(source.totalAmount) end
    end
    return 0
end

local function InGroup()
    return Plain(IsInGroup()) == true
end

local function SourceAmount(source)
    return Number(source.totalAmount)
end

local function RowDeaths(source)
    local amount = Number(source.totalAmount)
    if amount and amount >= 1 and amount <= DEATH_ROW_MAX and amount == math.floor(amount) then return amount end
    local recap, at = Number(source.deathRecapID), Number(source.deathTimeSeconds)
    if (recap and recap > 0) or (at and at > 0) then return 1 end
    return 0
end

local function OwnDeaths(session)
    if not session then return 0 end
    local deaths = 0
    for _, source in ipairs(session.combatSources) do
        if Plain(source.isLocalPlayer) == true then deaths = deaths + RowDeaths(source) end
    end
    return deaths
end

local function AddMembers(members, session, field, measure)
    if not session then return end
    measure = measure or SourceAmount
    for _, source in ipairs(session.combatSources) do
        local name, amount = Text(source.name), measure(source)
        if name and amount then
            local m = members[name]
            if not m then
                m = { class = Text(source.classFilename), guid = Text(source.sourceGUID), me = Plain(source.isLocalPlayer) == true or nil }
                members[name] = m
            end
            m[field] = (m[field] or 0) + amount
        end
    end
end

local ROLE_UNITS = { "player", "party1", "party2", "party3", "party4" }

local function NoteRoles(members)
    if not UnitGroupRolesAssigned then return end
    for i = 1, #ROLE_UNITS do
        local unit = ROLE_UNITS[i]
        local guid = Text(UnitGUID(unit))
        local role = guid and Text(UnitGroupRolesAssigned(unit))
        if role and role ~= "NONE" then
            for _, m in pairs(members) do
                if m.guid == guid then
                    m.role = role
                    break
                end
            end
        end
    end
end

function DamageMeter:PlayerGUID()
    if not self.guid then self.guid = Plain(UnitGUID("player")) end
    return self.guid
end

local function TakenName(id, entry)
    local spell = SpellName(id)
    local from = Text(entry.creatureName)
    if from and spell then return from .. ": " .. spell end
    return spell or from
end

function DamageMeter:OwnSpells(id, name, nameOf)
    local guid = self:PlayerGUID()
    if not guid then return nil end
    local ok, source = pcall(C_DamageMeter.GetCombatSessionSourceFromID, id, MeterType(name), guid)
    local spells = ok and type(source) == "table" and Plain(source.combatSpells)
    if type(spells) ~= "table" then return nil end
    local ids = self.iconIds
    for key in pairs(ids) do ids[key] = nil end
    local out = Model.GroupSpells(spells, nameOf, {}, ids)
    Model.NoteIcons(self:Store(), ids)
    return out
end

function DamageMeter:SpellFor(name)
    local icons = name and self:Store().icons
    return icons and icons[name] or nil
end

function DamageMeter:IconFor(name)
    local id = self:SpellFor(name)
    if not id or not (C_Spell and C_Spell.GetSpellTexture) then return nil end
    return Plain(C_Spell.GetSpellTexture(id))
end

function DamageMeter:ReadFight(id, entry, place)
    local damageSession = ReadSession(id, "DamageDone")
    if not damageSession or Number(damageSession.totalAmount) == nil then return false end
    local healingSession, takenSession, deathSession = ReadSession(id, "HealingDone"), ReadSession(id, "DamageTaken"), ReadSession(id, "Deaths")
    local damage = OwnAmount(damageSession)
    local healing = OwnAmount(healingSession)
    local taken = OwnAmount(takenSession)
    local deaths = OwnDeaths(deathSession)
    if damage == nil or healing == nil or taken == nil then return false end
    if damage == 0 and healing == 0 and taken == 0 then return nil end
    local seconds = Number(damageSession.durationSeconds) or Number(entry.durationSeconds) or 0
    local fight = { id = id, seconds = seconds, damage = damage, healing = healing, taken = taken, deaths = deaths or 0 }
    fight.name, fight.boss = Model.FightName(Plain(entry.name))
    fight.place, fight.instance = place.name, place.instance
    fight.spells = self:OwnSpells(id, "DamageDone", SpellName)
    if taken > 0 then fight.takenSpells = self:OwnSpells(id, "DamageTaken", TakenName) end
    if healing > 0 then fight.healSpells = self:OwnSpells(id, "HealingDone", SpellName) end
    local enemies = ReadSession(id, "EnemyDamageTaken")
    if enemies then
        local targets = {}
        for _, source in ipairs(enemies.combatSources) do
            local name, amount = Text(source.name), Number(source.totalAmount)
            if name and amount then targets[name] = (targets[name] or 0) + amount end
            if Text(source.classFilename) then fight.pvp = true end
        end
        fight.targets = targets
    end
    local members = {}
    AddMembers(members, damageSession, "damage")
    AddMembers(members, healingSession, "healing")
    AddMembers(members, takenSession, "taken")
    AddMembers(members, deathSession, "deaths", RowDeaths)
    local grouped = InGroup()
    if grouped then
        AddMembers(members, ReadSession(id, "Interrupts"), "interrupts")
        AddMembers(members, ReadSession(id, "Dispels"), "dispels")
        NoteRoles(members)
    end
    fight.members = members
    if grouped or place.zone == "instance" then
        fight.party = Model.TopParty(members, Model.PARTY, {})
        self:OwnPartySpells(fight)
    end
    return fight
end

local SPELL_METERS = { damage = "DamageDone", healing = "HealingDone", taken = "DamageTaken" }

function DamageMeter:SourceSpells(id, field, guid)
    local name = SPELL_METERS[field]
    local meterType = name and MeterType(name)
    if not meterType or not guid then return nil end
    local ok, source = pcall(C_DamageMeter.GetCombatSessionSourceFromID, id, meterType, guid)
    local spells = ok and type(source) == "table" and Plain(source.combatSpells)
    if type(spells) ~= "table" then return nil end
    local ids = self.iconIds
    for key in pairs(ids) do ids[key] = nil end
    local out = Model.GroupSpells(spells, field == "taken" and TakenName or SpellName, {}, ids)
    Model.NoteIcons(self:Store(), ids)
    return out
end

function DamageMeter:OwnPartySpells(fight)
    local members = fight.members
    for _, entry in ipairs(fight.party or {}) do
        local m = members[entry.name]
        if m and m.me then
            m.spells = { damage = fight.spells, healing = fight.healSpells, taken = fight.takenSpells }
        end
    end
end

function DamageMeter:MemberQueue(fight)
    local members, left = fight.members, {}
    local party = fight.party or {}
    for i = #party, 1, -1 do
        local m = members[party[i].name]
        if m and not m.me and m.guid then left[#left + 1] = party[i].name end
    end
    return left
end

function DamageMeter:ReadMember(id, fight, name)
    local m = fight.members[name]
    if not m then return end
    local spells = {}
    for _, field in ipairs(Model.MEMBER_SPELL_FIELDS) do
        if (m[field] or 0) > 0 then
            local read = self:SourceSpells(id, field, m.guid)
            self.perf.memberReads = self.perf.memberReads + 1
            if read and next(read) then spells[field] = read end
        end
    end
    if next(spells) then m.spells = spells end
end

local function Clock()
    return debugprofilestop and debugprofilestop() or 0
end

local function Note(perf, prefix, ms)
    perf[prefix .. "Count"] = perf[prefix .. "Count"] + 1
    perf[prefix .. "Ms"] = perf[prefix .. "Ms"] + ms
    if ms > perf[prefix .. "Max"] then perf[prefix .. "Max"] = ms end
end

local PORTRAIT_UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5" }
local PORTRAIT_CAP = 30
local ENCOUNTER_PORTRAIT_AGE = 900

local function BossUnit()
    for i = 1, #PORTRAIT_UNITS do
        local unit = PORTRAIT_UNITS[i]
        if Plain(UnitExists(unit)) == true then return unit end
    end
    return nil
end

local function PortraitUnit()
    local boss = BossUnit()
    if boss then return boss end
    if Plain(UnitExists("target")) == true and Plain(UnitIsPlayer("target")) ~= true and Plain(UnitIsDead("target")) == true then return "target" end
    return nil
end

function DamageMeter:SparePortrait(texture)
    texture:Hide()
    texture:SetParent(self.portraitHolder)
    self.portraitSpare[#self.portraitSpare + 1] = texture
end

function DamageMeter:DrawPortrait(unit)
    if not SetPortraitTexture or not unit then return nil end
    local holder = self.portraitHolder
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:Hide()
        self.portraitHolder = holder
    end
    local texture = table.remove(self.portraitSpare) or holder:CreateTexture(nil, "OVERLAY")
    if pcall(SetPortraitTexture, texture, unit) then
        self.perf.portraitDrawn = self.perf.portraitDrawn + 1
        return texture
    end
    self:SparePortrait(texture)
    return nil
end

function DamageMeter:CapturePortrait()
    if self.pendingPortrait then self:SparePortrait(self.pendingPortrait) end
    self.pendingPortrait = nil
    if not SetPortraitTexture then return end
    self.pendingPortrait = self:DrawPortrait(PortraitUnit())
end

function DamageMeter:CaptureEncounter(fresh)
    if fresh and self.encounterPortrait then
        self:SparePortrait(self.encounterPortrait)
        self.encounterPortrait = nil
    end
    if self.encounterPortrait or not SetPortraitTexture then return end
    local texture = self:DrawPortrait(BossUnit())
    if texture then
        self.encounterPortrait, self.encounterAt = texture, GetTime()
    end
end

function DamageMeter:TakeBossPortrait(id, newest)
    local texture = self.encounterPortrait
    if texture and GetTime() - (self.encounterAt or 0) <= ENCOUNTER_PORTRAIT_AGE then
        self.encounterPortrait = nil
        return texture
    end
    if texture then
        self:SparePortrait(texture)
        self.encounterPortrait = nil
    end
    if id == newest and self.pendingPortrait then
        texture = self.pendingPortrait
        self.pendingPortrait = nil
        return texture
    end
    return nil
end

function DamageMeter:KeepPortrait(id, texture)
    local order = self.portraitOrder
    self.portraits[id] = texture
    order[#order + 1] = id
    while #order > PORTRAIT_CAP do
        local old = table.remove(order, 1)
        local gone = self.portraits[old]
        self.portraits[old] = nil
        if gone then self:SparePortrait(gone) end
    end
end

function DamageMeter:Portrait(id)
    return id and self.portraits[id] or nil
end

DamageMeter.portraits, DamageMeter.portraitOrder, DamageMeter.portraitSpare = {}, {}, {}

DamageMeter.perf = { fightCount = 0, fightMs = 0, fightMax = 0, memberCount = 0, memberMs = 0, memberMax = 0, memberReads = 0, portraitDrawn = 0, portraitKept = 0, portraitMissed = 0 }

function DamageMeter:PerfStats()
    return self.perf
end

function DamageMeter:MemberSpells(member, field, session)
    local stored = Model.MemberBreakdown(member, field, session)
    if stored then return stored, "session" end
    if self.inCombat or not member or not member.lastId or not member.guid then return nil end
    if session and session.epoch ~= (self:Store().epoch or 1) then return nil end
    local live = self:SourceSpells(member.lastId, field, member.guid)
    if live and next(live) then return live, "fight" end
    return nil
end

function DamageMeter:PostTop(field, label, viewed)
    if InCombatLockdown() or self.inCombat then return "combat" end
    local session = viewed or self:CurrentSession()
    if not session then return "empty" end
    Model.Complete(session)
    local list, total = Model.RankMembers(session.members, field, 5, {})
    local line = Model.ChatLine(label, session.name, list, field, total)
    if not line then return "empty" end
    local addon = self.addon
    if InGroup() then
        local sent = addon:SendChat(line, { "BATTLEGROUND", "RAID", "PARTY" })
        if sent then return "sent" end
        if sent == nil then return "busy" end
    end
    addon:Print(line)
    return "solo"
end

function DamageMeter:Store()
    local char = self.addon.db1.char
    local store = char.damageMeter
    if type(store) ~= "table" or type(store.current) ~= "table" then
        store = Model.New()
        char.damageMeter = store
        self.fresh = true
    end
    return store
end

function DamageMeter:SessionList()
    local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
    list = ok and Plain(list)
    if type(list) ~= "table" then return nil end
    return list
end

local function Newest(list)
    local newest = 0
    for i = 1, #list do
        local id = Number(list[i].sessionID)
        if id and id > newest then newest = id end
    end
    return newest
end

function DamageMeter:Notify(reason, data)
    for _, fn in pairs(listeners) do fn(reason, data) end
end

function DamageMeter:CurrentSession(place)
    return Model.CurrentSession(self:Store(), (place or self:Place()).zone)
end

function DamageMeter:InCombat()
    return self.inCombat == true
end

function DamageMeter:Status()
    if not Available() then return "unavailable" end
    if self.inCombat then return "combat" end
    if self.saving or self.folding then return "saving" end
    return "ready"
end

function DamageMeter:ScheduleFold(delay)
    self.saving = true
    self.foldToken = (self.foldToken or 0) + 1
    local token = self.foldToken
    C_Timer.After(delay, function()
        if token == self.foldToken and self.attached then self:Fold() end
    end)
end

function DamageMeter:Fold()
    local waiting = self.saving
    self.saving = nil
    local list = not (self.inCombat or InCombatLockdown()) and Available() and self:SessionList()
    if not list then
        if waiting then self:Notify("saved") end
        self:CheckLeave()
        return
    end
    local store = self:Store()
    local busy = PartyBusy()
    local newest = Newest(list)
    if newest > 0 and newest < store.last then store.last = 0 end
    Model.Foldable(list, store.last, busy, ids)
    for key in pairs(byID) do byID[key] = nil end
    for i = 1, #list do
        local id = Number(list[i].sessionID)
        if id then byID[id] = list[i] end
    end
    for i = #queue, 1, -1 do queue[i] = nil end
    for i = 1, #ids do queue[i] = ids[#ids - i + 1] end
    self.folding = { byID = byID, newest = newest, place = self.place or self:Place(), busy = busy }
    self:Step()
end

function DamageMeter:Step()
    local job = self.folding
    if not job or not self.attached then return end
    local pending = job.pending
    if pending then
        local name = not self.inCombat and table.remove(pending.left) or nil
        if name then
            local start = Clock()
            self:ReadMember(pending.id, pending.fight, name)
            Note(self.perf, "member", Clock() - start)
        else
            job.pending = nil
            self:Commit(job, pending.id, pending.fight)
        end
        C_Timer.After(0, self.stepFn)
        return
    end
    local id = table.remove(queue)
    if not id then
        self.folding = nil
        self:FlushFold()
        if job.busy then self:ScheduleFold(RETRY_DELAY) end
        return
    end
    local start = Clock()
    local fight = self:ReadFight(id, job.byID[id], job.place)
    Note(self.perf, "fight", Clock() - start)
    if fight == false then
        self.folding = nil
        self:FlushFold()
        self:ScheduleFold(RETRY_DELAY)
        return
    end
    if fight and fight.party then
        local left = self:MemberQueue(fight)
        if #left > 0 then
            job.pending = { id = id, fight = fight, left = left }
            C_Timer.After(0, self.stepFn)
            return
        end
    end
    self:Commit(job, id, fight)
    C_Timer.After(0, self.stepFn)
end

function DamageMeter:Commit(job, id, fight)
    if fight and fight.boss then
        local texture = self:TakeBossPortrait(id, job.newest)
        if texture then
            self:KeepPortrait(id, texture)
            self.perf.portraitKept = self.perf.portraitKept + 1
        else
            self.perf.portraitMissed = self.perf.portraitMissed + 1
        end
    elseif id == job.newest and self.pendingPortrait then
        self:SparePortrait(self.pendingPortrait)
        self.pendingPortrait = nil
    end
    local store = self:Store()
    if fight then
        if id == job.newest then TakeCounts(fight) end
        fight.kind = Model.KindOf(job.place.zone, fight.pvp)
        if fight.kind then
            local session, fresh = Model.Fold(store, fight, time())
            if session then
                self.lastFold = { fight = fight, session = session, kind = fight.kind, fresh = fresh }
                self.foldPending = true
            end
        else
            store.last = id
        end
    else
        store.last = id
    end
end

function DamageMeter:FlushFold()
    if not self.foldPending then
        self:Notify("saved")
        self:CheckLeave()
        return
    end
    self.foldPending = nil
    self:Notify("fold", self.lastFold)
    self:CheckLeave()
end

function DamageMeter:CheckLeave()
    if not self.leaveCheck then return end
    self.leaveCheck = nil
    local run = Model.Left(self:Store(), self:Place(), UnitIsDeadOrGhost("player") == true, time())
    if run then self:Notify("runleft", run) end
end

function DamageMeter:Place()
    local name, _, _, _, _, _, _, instance = GetInstanceInfo()
    return { zone = SA_ZoneKind.Kind(), name = Text(name), instance = Number(instance) }
end

function DamageMeter:OnCombatStart()
    self.inCombat = true
    self:WatchCombat(true)
    for key in pairs(liveCache) do liveCache[key] = nil end
    if GetTime() - counts.castAt > CAST_WINDOW then
        for name in pairs(counts.casts) do counts.casts[name] = nil end
        for name in pairs(counts.kicks) do counts.kicks[name] = nil end
    end
    if HostilePlayer("target") then counts.pvp = true end
    if next(listeners) and not self.ticker then
        self.ticker = C_Timer.NewTicker(self.db.refresh, function() self:Tick() end)
    end
    self:Notify("start")
end

function DamageMeter:OnCombatEnd()
    self.inCombat = false
    self:WatchCombat(false)
    for key in pairs(liveCache) do liveCache[key] = nil end
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    self.place = self:Place()
    self:Notify("end")
    self:ScheduleFold(FOLD_DELAY)
end

function DamageMeter:Tick()
    if not next(dirty) then return end
    for key in pairs(liveCache) do liveCache[key] = nil end
    self:Notify("live", dirty)
    for key in pairs(dirty) do dirty[key] = nil end
end

function DamageMeter:OnUnitCombat(unit, action, flag)
    if not self.inCombat then return end
    local slot = Model.HitSlot(Plain(action), Plain(flag))
    if not slot then return end
    local list = unit == "player" and counts.avoid or counts.hits
    list[slot] = list[slot] + 1
end

function DamageMeter:OnCast(spellID)
    spellID = Number(spellID)
    if not spellID then return end
    local name = SpellName(spellID)
    if not name then return end
    counts.casts[name] = (counts.casts[name] or 0) + 1
    counts.castAt = GetTime()
end

function DamageMeter:OnKick(spellID)
    spellID = Number(spellID)
    local name = spellID and SpellName(spellID) or Model.KICK_HIDDEN
    counts.kicks[name] = (counts.kicks[name] or 0) + 1
    counts.castAt = GetTime()
    self:Notify("kick")
end

local ON = {}

function ON.DAMAGE_METER_COMBAT_SESSION_UPDATED(_, meterType)
    meterType = Number(meterType)
    if meterType then dirty[meterType] = true end
end

function ON.UNIT_COMBAT(self, unit, action, flag)
    self:OnUnitCombat(unit, action, flag)
end

function ON.UNIT_SPELLCAST_SUCCEEDED(self, _, _, spellID)
    self:OnCast(spellID)
end

function ON.PLAYER_TARGET_CHANGED(self)
    if self.inCombat and HostilePlayer("target") then counts.pvp = true end
end

function ON.PLAYER_REGEN_DISABLED(self)
    self:OnCombatStart()
end

function ON.PLAYER_REGEN_ENABLED(self)
    self:CapturePortrait()
    self:OnCombatEnd()
end

function ON.ENCOUNTER_START(self)
    self:CaptureEncounter(true)
end

function ON.INSTANCE_ENCOUNTER_ENGAGE_UNIT(self)
    self:CaptureEncounter(false)
end

function ON.PLAYER_DEAD()
    counts.deaths = counts.deaths + 1
end

function ON.DAMAGE_METER_RESET(self)
    local store = self:Store()
    store.last = 0
    store.epoch = (store.epoch or 1) + 1
end

function ON.DAMAGE_METER_CURRENT_SESSION_UPDATED()
    dirty.current = true
end

function ON.PLAYER_ENTERING_WORLD(self, isInitialLogin)
    if isInitialLogin == true then Model.OnLogin(self:Store(), time()) end
    self.leaveCheck = true
    self:GoldReset()
    self:ScheduleFold(FOLD_DELAY)
end

do
local Gold = SA_MeterGold
local LOOT_GRACE, QUEST_GRACE, ITEM_RETRY, GOLD_NOTIFY = 1, 1, 0.5, 0.25
local gold = { lootOpen = false, lootAt = -10, coinAt = -10, questCredit = 0, lastOther = 0, lastOtherAt = -10, lastZone = nil, pending = false, keysDay = nil, keys = {} }

local function Money()
    local ok, value = pcall(GetMoney)
    if not ok then return nil end
    return Number(value)
end

local function Zone()
    return GetZoneText and Text(GetZoneText()) or nil
end

local function DayKey(offset)
    return date("%Y-%m-%d", time() - (offset or 0) * 86400)
end

function DamageMeter:GoldReset()
    gold.money = Money()
    gold.mark = GetTime()
    gold.single = Gold.LootPattern(Text(LOOT_ITEM_SELF))
    gold.multi = Gold.LootPattern(Text(LOOT_ITEM_SELF_MULTIPLE))
end

function DamageMeter:GoldDays()
    local store = self:Store()
    local box = store.gold
    if type(box) ~= "table" or type(box.days) ~= "table" then
        box = { days = {} }
        store.gold = box
    end
    return box.days
end

function DamageMeter:GoldKeys()
    local today = DayKey(0)
    if gold.keysDay ~= today then
        gold.keysDay = today
        for i = 1, Gold.WEEK do gold.keys[i] = DayKey(i - 1) end
    end
    return gold.keys, today
end

function DamageMeter:GoldBooks()
    local store = self:Store()
    local place = self:Place()
    local now = time()
    local session, kind = Model.CurrentSession(store, place.zone)
    if not session then session = Model.SessionFor(store, kind or "world", now, { place = place.name, instance = place.instance }) end
    session.lastAt = now
    session.gold = Gold.Complete(session.gold or Gold.New())
    local days = self:GoldDays()
    local _, today = self:GoldKeys()
    local day = days[today]
    if not day then
        day = Gold.New()
        days[today] = day
        Gold.PruneDays(days, Gold.DAYS)
    end
    return session.gold, Gold.Complete(day)
end

function DamageMeter:GoldTick(book, day)
    local now = GetTime()
    local elapsed = now - (gold.mark or now)
    gold.mark = now
    Gold.Time(book, elapsed)
    Gold.Time(day, elapsed)
end

function DamageMeter:GoldNotify()
    if gold.pending then return end
    gold.pending = true
    self.goldNotifyFn = self.goldNotifyFn or function()
        gold.pending = false
        self:Notify("gold")
    end
    C_Timer.After(GOLD_NOTIFY, self.goldNotifyFn)
end

function DamageMeter:OnMoney()
    local now = Money()
    if not now then return end
    local before = gold.money
    gold.money = now
    if not before or now == before then return end
    local delta = now - before
    local book, day = self:GoldBooks()
    self:GoldTick(book, day)
    if delta < 0 then
        Gold.Spend(book, -delta)
        Gold.Spend(day, -delta)
        self:GoldNotify()
        return
    end
    local credit = math.min(delta, gold.questCredit)
    gold.questCredit = gold.questCredit - credit
    delta = delta - credit
    if delta > 0 then
        local clock = GetTime()
        local looting = gold.lootOpen or clock - gold.lootAt < LOOT_GRACE or clock - gold.coinAt < LOOT_GRACE
        local source = looting and "coins" or "other"
        local zone = Zone()
        Gold.Add(book, source, delta, zone)
        Gold.Add(day, source, delta, zone)
        if source == "other" then gold.lastOther, gold.lastOtherAt, gold.lastZone = delta, GetTime(), zone end
    end
    self:GoldNotify()
end

local function QuestName(questID)
    local reader = C_QuestLog and C_QuestLog.GetTitleForQuestID
    if reader and questID then
        local ok, title = pcall(reader, questID)
        title = ok and Text(title)
        if title then return title end
    end
    return questID and ("Quest " .. tostring(questID)) or nil
end

function DamageMeter:OnQuestReward(questID, reward)
    reward = Number(reward)
    if not reward or reward <= 0 then return end
    local moved = GetTime() - gold.lastOtherAt < QUEST_GRACE and gold.lastOther >= reward
    if moved then
        gold.lastOther = gold.lastOther - reward
    else
        gold.questCredit = gold.questCredit + reward
    end
    local book, day = self:GoldBooks()
    local name, zone = QuestName(Number(questID)), Zone()
    Gold.Quest(book, name, reward, zone, moved)
    Gold.Quest(day, name, reward, zone, moved)
    self:GoldNotify()
end

local function ItemPrice(link)
    local reader = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not reader then return nil end
    local id = tonumber(link:match("|Hitem:(%d+)"))
    local ok, name, _, quality, _, _, _, _, _, _, _, price = pcall(reader, id or link)
    if not ok then return nil end
    name, quality, price = Text(name), Number(quality), Number(price)
    if not name or not price then return nil end
    return name, quality or 1, price
end

function DamageMeter:OnLootItem(link, count, retried)
    local name, quality, price = ItemPrice(link)
    if not name then
        if not retried then
            C_Timer.After(ITEM_RETRY, function() self:OnLootItem(link, count, true) end)
        end
        return
    end
    if price <= 0 then return end
    local book, day = self:GoldBooks()
    local zone = Zone()
    Gold.Item(book, name, quality, count, price * count, zone)
    Gold.Item(day, name, quality, count, price * count, zone)
    self:GoldNotify()
end

function DamageMeter:OnLootText(text)
    if not gold.single and not gold.multi then return end
    local link, count = Gold.ParseLoot(Text(text), gold.single, gold.multi)
    if link then self:OnLootItem(link, count) end
end

function DamageMeter:OnCoinText()
    local clock = GetTime()
    gold.coinAt = clock
    if clock - gold.lastOtherAt >= LOOT_GRACE or gold.lastOther <= 0 then return end
    local amount, zone = gold.lastOther, gold.lastZone
    gold.lastOther = 0
    local book, day = self:GoldBooks()
    Gold.Move(book, "other", "coins", amount, zone)
    Gold.Move(day, "other", "coins", amount, zone)
    self:GoldNotify()
end

function DamageMeter:GoldSave()
    if not gold.mark then return end
    local book, day = self:GoldBooks()
    self:GoldTick(book, day)
end

function DamageMeter:GoldBook(frame, session, out)
    if frame == "session" then return session and session.gold end
    local days = self:GoldDays()
    local keys, today = self:GoldKeys()
    if frame == "today" then return days[today] end
    return Gold.Week(days, keys, out)
end

function ON.PLAYER_MONEY(self) self:OnMoney() end
function ON.QUEST_TURNED_IN(self, questID, _, reward) self:OnQuestReward(questID, reward) end
function ON.CHAT_MSG_LOOT(self, text) self:OnLootText(text) end
function ON.CHAT_MSG_MONEY(self) self:OnCoinText() end
function ON.LOOT_OPENED() gold.lootOpen = true end
function ON.LOOT_CLOSED()
    gold.lootOpen = false
    gold.lootAt = GetTime()
end
function ON.PLAYER_LOGOUT(self) self:GoldSave() end
end

function DamageMeter:OnEvent(event, ...)
    local handler = ON[event]
    if handler then handler(self, ...) end
end

function DamageMeter:WatchCombat(on)
    local events = self.events
    if on then
        events:RegisterUnitEvent("UNIT_COMBAT", "player", "target")
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
    else
        events:UnregisterEvent("UNIT_COMBAT")
        events:UnregisterEvent("PLAYER_TARGET_CHANGED")
    end
end

function DamageMeter:Subscribe(key, fn)
    listeners[key] = fn
    if self.inCombat and not self.ticker and self.attached then
        self.ticker = C_Timer.NewTicker(self.db.refresh, function() self:Tick() end)
    end
end

function DamageMeter:Unsubscribe(key)
    listeners[key] = nil
    if not next(listeners) and self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

function DamageMeter:Live(name)
    local cached = liveCache[name]
    if cached ~= nil then return cached or nil end
    local meterType = MeterType(name)
    if not meterType then return nil end
    local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType, Enum.DamageMeterSessionType.Current, meterType)
    if not ok or type(session) ~= "table" then session = nil end
    if self.inCombat then liveCache[name] = session or false end
    return session
end

function DamageMeter:LiveOwn(name)
    local key = CacheKey("own", name)
    local cached = liveCache[key]
    if cached ~= nil then return cached or nil end
    local meterType, guid = MeterType(name), self:PlayerGUID()
    if not (meterType and guid) then return nil end
    local ok, source = pcall(C_DamageMeter.GetCombatSessionSourceFromType, Enum.DamageMeterSessionType.Current, meterType, guid)
    if not ok or type(source) ~= "table" then source = nil end
    if self.inCombat then liveCache[key] = source or false end
    return source
end

function DamageMeter:LiveOwnRow(name)
    local key = CacheKey("row", name)
    local cached = liveCache[key]
    if cached ~= nil then return cached or nil end
    local row = OwnSource(self:Live(name))
    if self.inCombat then liveCache[key] = row or false end
    return row
end

function DamageMeter:ToggleWindow()
    SoundAlerter.DamageMeterWindow:Toggle(self)
end

function DamageMeter:NewSession(shown)
    local store = self:Store()
    local kind
    if shown and shown.kind and store.current[shown.kind] == shown then
        kind = shown.kind
    else
        local _, here = self:CurrentSession()
        kind = here
    end
    Model.Close(store, kind, time())
    self:Notify("reset", kind)
end

function DamageMeter:Counts()
    return counts
end

function DamageMeter:Attach(skipOld)
    if self.attached then return end
    if not self.events then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event, ...) DamageMeter:OnEvent(event, ...) end)
    end
    local events = self.events
    for i = 1, #EVENTS do pcall(events.RegisterEvent, events, EVENTS[i]) end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    self.kickFn = self.kickFn or function(spellID) DamageMeter:OnKick(spellID) end
    self.addon:WatchKicks("DamageMeter", self.kickFn)
    self.stepFn = self.stepFn or function() DamageMeter:Step() end
    self.attached = true
    local store = self:Store()
    if (skipOld or self.fresh) and Available() then
        local list = self:SessionList()
        if list then store.last = math.max(store.last, Newest(list)) end
    end
    self.fresh = nil
    self.inCombat = InCombatLockdown() and true or false
    if self.inCombat then self:WatchCombat(true) end
    ResetCounts()
    self:GoldReset()
end

function DamageMeter:Detach()
    if not self.attached then return end
    self.attached = false
    self.events:UnregisterAllEvents()
    self.addon:WatchKicks("DamageMeter", nil)
    self.foldToken = (self.foldToken or 0) + 1
    self.folding = nil
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

function DamageMeter:Initialize()
end

function DamageMeter:GetSettings()
    return self.db
end

local function OnStrip(reason, changed)
    local strip = SoundAlerter.DamageMeterStrip.Controller
    if reason == "live" or reason == "start" then
        strip:OnLive(reason == "live" and changed or nil)
    elseif reason == "end" then
        strip:OnCombatEnd()
    elseif reason == "fold" then
        strip:OnFold(changed)
    elseif reason == "reset" then
        strip:OnReset()
    end
end

function DamageMeter:Apply(changedKey)
    local db = self.db
    if not db then return end
    local strip = SoundAlerter.DamageMeterStrip.Controller
    if db.enabled then
        self:Attach(changedKey == "enabled")
        if not strip.view then strip:Create(self) end
        self:Subscribe("strip", OnStrip)
        if SoundAlerter.RunDebrief then self:Subscribe("debrief", SoundAlerter.RunDebrief.OnMeter) end
        strip:Apply()
        local window = SoundAlerter.DamageMeterWindow
        if window:IsOpen() and changedKey == "windowScale" then window.frame:SetScale(db.windowScale) window:Fonts() end
    else
        self:Unsubscribe("strip")
        self:Unsubscribe("debrief")
        strip:Hide()
        SoundAlerter.DamageMeterWindow:Close()
        self:Detach()
    end
    if SoundAlerter.RunDebrief and changedKey then SoundAlerter.RunDebrief.Settings(changedKey) end
    if self.ticker and changedKey == "refresh" then
        self.ticker:Cancel()
        self.ticker = C_Timer.NewTicker(db.refresh, function() self:Tick() end)
    end
end

SoundAlerter.DamageMeter = DamageMeter
SA_Modules.Register({ key = "DamageMeter", module = DamageMeter, db = "damageMeter", title = "Damage meter", nav = { section = "Displays", order = 32 }, options = "BuildDamageMeterOptions", enabled = { "enabled" } })
