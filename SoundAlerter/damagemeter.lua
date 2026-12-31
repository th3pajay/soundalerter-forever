local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Plain = SA_COMPAT.Plain

local DamageMeter = {}
DamageMeter.iconIds = {}

local FOLD_DELAY = 1
local RETRY_DELAY = 2
local SETTLE = 6
local CAST_WINDOW = 3
local NAME_CACHE = 300
local PARTY_UNITS = { "party1", "party2", "party3", "party4" }
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_RESET",
    "PLAYER_DEAD", "ENCOUNTER_START", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
    "PLAYER_MONEY", "QUEST_TURNED_IN", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "LOOT_OPENED", "LOOT_CLOSED", "PLAYER_LOGOUT",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "PLAYER_XP_UPDATE",
}
local DEATH_ROW_MAX = 20

local names, nameCount = {}, 0
local dirty, listeners = {}, {}
local queue = {}
local KEYS = { own = {}, row = {} }
local liveCache = {}
local counts = { hits = Model.NewCounts(), avoid = Model.NewCounts(), casts = {}, kicks = {}, pvp = false, deaths = 0 }
local early = { casts = {}, kicks = {}, at = -CAST_WINDOW }
local quietAt = 0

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

local function JoinEarly(key, joins)
    local from, into = early[key], counts[key]
    for name, n in pairs(from) do
        if joins then into[name] = (into[name] or 0) + n end
        from[name] = nil
    end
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

local HostilePlayer = SA_EnemyUnit.IsFoePlayer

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
    if not Model.Live(self:Store(), session) then return nil end
    local live = self:SourceSpells(member.lastId, field, member.guid)
    if live and next(live) then return live, "fight" end
    return nil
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
    local now, busy = GetTime(), PartyBusy()
    if busy then quietAt = now end
    local wait = SETTLE - (now - quietAt)
    local newest, held = Model.Pending(self:Store(), list, busy or wait > 0 and not self.loaded, queue)
    self.folding = { next = 1, newest = newest, place = self.place or self:Place(), again = held and (busy and RETRY_DELAY or wait) or nil }
    self:Step()
end

function DamageMeter:EndFold()
    self.folding = nil
    for i = #queue, 1, -1 do queue[i] = nil end
end

function DamageMeter:StopFold()
    self.foldToken = (self.foldToken or 0) + 1
    self.saving, self.unsaved = nil, nil
    self:EndFold()
end

function DamageMeter:Step()
    local job = self.folding
    if not job or not self.attached then return end
    local pending = job.pending
    if pending then
        local name = not self.inCombat and table.remove(pending.left) or nil
        if name then
            local start = Clock()
            self:ReadMember(pending.entry.sessionID, pending.fight, name)
            Note(self.perf, "member", Clock() - start)
        else
            job.pending = nil
            self:Commit(job, pending.entry, pending.fight)
        end
        C_Timer.After(0, self.stepFn)
        return
    end
    local entry = queue[job.next]
    if not entry then
        self:EndFold()
        self.unsaved = job.again ~= nil
        if job.again then self:ScheduleFold(job.again) end
        self:FlushFold()
        return
    end
    job.next = job.next + 1
    local start = Clock()
    local fight = self:ReadFight(entry.sessionID, entry, job.place)
    Note(self.perf, "fight", Clock() - start)
    if fight == false then
        self:EndFold()
        self:FlushFold()
        self:ScheduleFold(RETRY_DELAY)
        return
    end
    if fight and fight.party then
        local left = self:MemberQueue(fight)
        if #left > 0 then
            job.pending = { entry = entry, fight = fight, left = left }
            C_Timer.After(0, self.stepFn)
            return
        end
    end
    self:Commit(job, entry, fight)
    C_Timer.After(0, self.stepFn)
end

function DamageMeter:Commit(job, entry, fight)
    local id = entry.sessionID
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
    end
    if not (fight and fight.kind) then
        Model.Pass(store, id, (Model.FightName(Plain(entry.name))))
        return
    end
    local session, fresh = Model.Fold(store, fight, time())
    if session then
        self.lastFold = { fight = fight, session = session, kind = fight.kind, fresh = fresh }
        self.foldPending = true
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
    local name, instance = SA_ZoneKind.Instance()
    return { zone = SA_ZoneKind.Kind(), name = name, instance = instance }
end

function DamageMeter:OnCombatStart()
    self.inCombat = true
    self:WatchCombat(true)
    for key in pairs(liveCache) do liveCache[key] = nil end
    self.loaded = nil
    if not self.unsaved then ResetCounts() end
    local joins = GetTime() - early.at <= CAST_WINDOW
    JoinEarly("casts", joins)
    JoinEarly("kicks", joins)
    if HostilePlayer("target") then counts.pvp = true end
    if next(listeners) and not self.ticker then
        self.ticker = C_Timer.NewTicker(self.db.refresh, function() self:Tick() end)
    end
    self:Notify("start")
end

function DamageMeter:OnCombatEnd()
    self.inCombat, self.unsaved, self.loaded = false, true, nil
    quietAt = GetTime()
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

function DamageMeter:Tally(key, name)
    local into = self.inCombat and counts or early
    into[key][name] = (into[key][name] or 0) + 1
    if into == early then early.at = GetTime() end
end

function DamageMeter:OnCast(spellID)
    spellID = Number(spellID)
    if not spellID then return end
    local name = SpellName(spellID)
    if not name then return end
    self:Tally("casts", name)
end

function DamageMeter:OnKick(spellID)
    spellID = Number(spellID)
    local name = spellID and SpellName(spellID) or Model.KICK_HIDDEN
    self:Tally("kicks", name)
    self:Notify("kick")
end

local ON = {}

function ON.DAMAGE_METER_COMBAT_SESSION_UPDATED(_, meterType)
    quietAt = GetTime()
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
    self:StopFold()
    self:ScheduleFold(FOLD_DELAY)
end

function ON.DAMAGE_METER_CURRENT_SESSION_UPDATED()
    dirty.current = true
end

function ON.PLAYER_ENTERING_WORLD(self, isInitialLogin)
    if isInitialLogin == true then Model.OnLogin(self:Store(), time()) end
    self.leaveCheck, self.loaded = true, true
    self:GoldReset()
    self:CheckEntry()
    self:ScheduleFold(FOLD_DELAY)
end

do
local Gold = SA_MeterGold
local LOOT_GRACE, QUEST_GRACE, ITEM_RETRY, GOLD_NOTIFY, AWAY = 1, 1, 0.5, 0.25, 1800
local FLIGHT_CHECK, AUCTION_CACHE, AUCTION_CALLER = 1, 200, "SoundAlerter"
local BIND_ON_PICKUP, BIND_QUEST = 1, 4
local gold = { lootOpen = false, lootAt = -10, coinAt = -10, questCredit = 0, lastOther = 0, lastOtherAt = -10, lastZone = nil, pending = false, keysDay = nil, keys = {}, merchant = false, version = 0, zone = nil, flying = false, flightPending = false, early = {}, waiting = false }
local auction = { price = nil, age = nil, cache = {}, size = 0 }
local xp = { cur = nil, max = nil, gain = nil }
DamageMeter.GOLD_AWAY = AWAY

local function Both(write, book, day, a, b, c, d, e, f)
    if book then write(book, a, b, c, d, e, f) end
    write(day, a, b, c, d, e, f)
end

local function Money()
    local ok, value = pcall(GetMoney)
    if not ok then return nil end
    return Number(value)
end

local function Zone()
    return GetZoneText and Text(GetZoneText()) or nil
end

local function OnTaxi()
    return UnitOnTaxi ~= nil and Plain(UnitOnTaxi("player")) == true
end

local function DayKey(offset)
    return date("%Y-%m-%d", time() - (offset or 0) * 86400)
end

local function Read(reader, unit)
    if not reader then return nil end
    local ok, value = pcall(reader, unit)
    return ok and Number(value) or nil
end

local function ReadXP()
    local cur, max = Read(UnitXP, "player"), Read(UnitXPMax, "player")
    if not cur or not max or max <= 0 then return nil end
    return cur, max
end

function DamageMeter:GoldReset()
    xp.cur, xp.max = ReadXP()
    gold.flying = OnTaxi()
    self:GoldTick(gold.book, gold.day)
    gold.merchant = false
    gold.money = Money()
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
    local kind = Model.KindOf(place.zone, false)
    local book
    if kind then
        local session = Model.SessionFor(store, kind, now, { place = place.name, instance = place.instance })
        session.lastAt = now
        session.gold = Gold.Complete(session.gold or Gold.New())
        book = session.gold
    end
    local days = self:GoldDays()
    local _, today = self:GoldKeys()
    local day = days[today]
    if not day then
        day = Gold.New()
        days[today] = day
        Gold.PruneDays(days, Gold.DAYS)
    end
    Gold.Complete(day)
    self:GoldTick(book, day)
    return book, day
end

function DamageMeter:GoldTick(book, day)
    local now = GetTime()
    local elapsed = now - (gold.mark or now)
    gold.mark = now
    local zone = gold.zone
    if elapsed > 0 and elapsed <= AWAY then
        local intoBook, intoDay = book, day
        if gold.day then intoBook, intoDay = gold.book, gold.day end
        if intoDay then
            Both(Gold.Time, intoBook, intoDay, elapsed, zone)
            gold.version = gold.version + 1
        else
            local key = zone or ""
            gold.early[key] = (gold.early[key] or 0) + elapsed
            gold.waiting = true
        end
    end
    if gold.waiting and day then
        for key, seconds in pairs(gold.early) do
            Both(Gold.Time, book, day, seconds, key)
            gold.early[key] = nil
        end
        gold.waiting = false
        gold.version = gold.version + 1
    end
    gold.book, gold.day = book, day
    if gold.flying then gold.flying = OnTaxi() end
    if gold.flying then gold.zone = nil else gold.zone = Zone() end
end

function DamageMeter:GoldSince(book)
    if not gold.mark or (book ~= gold.book and book ~= gold.day) then return 0 end
    local since = GetTime() - gold.mark
    return since <= AWAY and since or 0
end

function DamageMeter:XPNow(out)
    local cur, max = ReadXP()
    local level, top = Read(UnitLevel, "player"), Read(GetMaxLevelForPlayerExpansion)
    out.capped = level ~= nil and top ~= nil and level >= top
    if out.capped then return true end
    if not cur then return false end
    out.cur, out.max, out.gain = cur, max, xp.gain
    out.rested = Read(GetXPExhaustion) or 0
    return true
end

function DamageMeter:OnXP()
    local cur, max = ReadXP()
    if not cur then return end
    local last, lastMax = xp.cur, xp.max
    xp.cur, xp.max = cur, max
    if not last then return end
    local gain = cur - last
    if gain < 0 then gain = lastMax - last + cur end
    if gain <= 0 then return end
    xp.gain = gain
    local book, day = self:GoldBooks()
    Both(Gold.XP, book, day, gain)
    self:GoldNotify()
end

function DamageMeter:OnQuestXP(amount)
    amount = Number(amount)
    if not amount or amount <= 0 or not xp.cur then return end
    local book, day = self:GoldBooks()
    Both(Gold.QuestXP, book, day, amount)
end

function DamageMeter:Entries()
    local store = self:Store()
    if type(store.entries) ~= "table" then store.entries = {} end
    return store.entries
end

function DamageMeter:InsideDungeon()
    return self.dungeon
end

function DamageMeter:WatchResets()
    local wanted = SA_DungeonRuns.HasOpen(self:Entries())
    if wanted == self.watchingResets then return end
    self.watchingResets = wanted
    if wanted then
        self.resetPattern = self.resetPattern or Gold.LootPattern(Text(INSTANCE_RESET_SUCCESS))
        self.events:RegisterEvent("CHAT_MSG_SYSTEM")
    else
        self.events:UnregisterEvent("CHAT_MSG_SYSTEM")
    end
end

function DamageMeter:CheckEntry()
    local list, now = self:Entries(), time()
    local name, map = SA_ZoneKind.Instance()
    if SA_ZoneKind.Reported() ~= "party" or not name or not map then name, map = nil, nil end
    if map == self.dungeon then
        self:WatchResets()
        return
    end
    if self.dungeon then SA_DungeonRuns.Leave(list, self.dungeon, now) end
    self.dungeon = map
    if map and SA_DungeonRuns.Enter(list, map, name, now) then
        local db = self.db
        if db.runChat then
            local used, left, free = SA_DungeonRuns.State(list, map, db.runLimit, db.runShared, now)
            if db.runShared then used = SA_DungeonRuns.Used(list, nil, now) end
            self.addon:Print(SA_DungeonRuns.Line(name, used, left, db.runLimit, free, SoundAlerter.DamageMeterEarned.At))
        end
    end
    self:WatchResets()
    self:GoldNotify()
end

function DamageMeter:CorrectEntries(act)
    local done
    if act == "add" then done = SA_DungeonRuns.AddAgain(self:Entries(), time()) else done = SA_DungeonRuns.RemoveLast(self:Entries(), time()) end
    if not done then return end
    self:WatchResets()
    self:Notify("gold")
end

function DamageMeter:OnSystemText(text)
    text = Text(text)
    local name = text and self.resetPattern and text:match(self.resetPattern)
    if not name then return end
    SA_DungeonRuns.Reset(self:Entries(), name)
    self:WatchResets()
    self:GoldNotify()
end

function DamageMeter:FlightCheck()
    gold.flightPending = false
    if not self.attached or gold.flying or not OnTaxi() then return end
    gold.flying = true
    self:GoldTick(gold.book, gold.day)
end

function DamageMeter:GoldNotify()
    gold.version = gold.version + 1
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
    if delta < 0 then
        Both(Gold.Spend, book, day, -delta)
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
        Both(Gold.Add, book, day, source, delta, zone)
        if source == "other" and gold.merchant then
            Both(Gold.Sell, book, day, delta)
        elseif source == "other" then
            gold.lastOther, gold.lastOtherAt, gold.lastZone = delta, clock, zone
        end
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
    Both(Gold.Quest, book, day, name, reward, zone, moved)
    self:GoldNotify()
end

local function ClearAuctions()
    if auction.size == 0 then return end
    for link in pairs(auction.cache) do auction.cache[link] = nil end
    auction.size = 0
end

local function AuctionReady()
    local addon = _G.Auctionator
    if type(addon) ~= "table" or addon.Database == nil then return false end
    if auction.price then return true end
    local api = type(addon.API) == "table" and addon.API.v1
    if type(api) ~= "table" or type(api.GetAuctionPriceByItemLink) ~= "function" or type(api.GetAuctionAgeByItemLink) ~= "function" then return false end
    auction.price, auction.age = api.GetAuctionPriceByItemLink, api.GetAuctionAgeByItemLink
    if type(api.RegisterForDBUpdate) == "function" then pcall(api.RegisterForDBUpdate, AUCTION_CALLER, ClearAuctions) end
    return true
end

function DamageMeter.HasAuctions()
    return type(_G.Auctionator) == "table"
end

local function AuctionPrice(link)
    local known = auction.cache[link]
    if known ~= nil then return known or nil end
    if not AuctionReady() then return nil end
    local ok, price = pcall(auction.price, AUCTION_CALLER, link)
    price = ok and Number(price) or nil
    if price and price > 0 then
        local read, age = pcall(auction.age, AUCTION_CALLER, link)
        if not read or not Number(age) then price = nil end
    else
        price = nil
    end
    if auction.size >= AUCTION_CACHE then ClearAuctions() end
    auction.cache[link], auction.size = price or false, auction.size + 1
    return price
end

local function ItemPrice(link)
    local reader = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not reader then return nil end
    local id = tonumber(link:match("|Hitem:(%d+)"))
    local ok, name, _, quality, _, _, _, _, _, _, _, price, _, _, bind = pcall(reader, id or link)
    if not ok then return nil end
    name, quality, price = Text(name), Number(quality), Number(price)
    if not name or not price then return nil end
    return name, quality or 1, price, Number(bind)
end

function DamageMeter:OnLootItem(link, count, retried)
    local name, quality, price, bind = ItemPrice(link)
    if not name then
        if not retried then
            C_Timer.After(ITEM_RETRY, function() self:OnLootItem(link, count, true) end)
        end
        return
    end
    local best = price
    if self.db.auctionPrices and quality > 0 and bind ~= BIND_ON_PICKUP and bind ~= BIND_QUEST then
        best = math.max(price, AuctionPrice(link) or 0)
    end
    if best <= 0 then return end
    local book, day = self:GoldBooks()
    local zone = Zone()
    Both(Gold.Item, book, day, name, quality, count, price * count, zone, best * count)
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
    Both(Gold.Move, book, day, "other", "coins", amount, zone)
    self:GoldNotify()
end

function DamageMeter:GoldSave()
    if not gold.mark then return end
    self:GoldTick(gold.book, gold.day)
end

function DamageMeter:GoldBook(frame, session, out)
    if frame == "session" then return session and session.gold end
    local days = self:GoldDays()
    local keys, today = self:GoldKeys()
    if frame == "today" then return days[today] end
    if out.version == gold.version and out.today == today and out.days == days then return out end
    Gold.Week(days, keys, out)
    out.version, out.today, out.days = gold.version, today, days
    return out
end

function ON.PLAYER_MONEY(self) self:OnMoney() end
function ON.QUEST_TURNED_IN(self, questID, reward, copper)
    self:OnQuestXP(reward)
    self:OnQuestReward(questID, copper)
end
function ON.PLAYER_XP_UPDATE(self, unit)
    if unit == nil or Plain(unit) == "player" then self:OnXP() end
end
function ON.CHAT_MSG_SYSTEM(self, text) self:OnSystemText(text) end
function ON.CHAT_MSG_LOOT(self, text) self:OnLootText(text) end
function ON.CHAT_MSG_MONEY(self) self:OnCoinText() end
function ON.LOOT_OPENED() gold.lootOpen = true end
function ON.LOOT_CLOSED()
    gold.lootOpen = false
    gold.lootAt = GetTime()
end
function ON.PLAYER_LOGOUT(self)
    self:GoldSave()
    if self.dungeon then SA_DungeonRuns.Leave(self:Entries(), self.dungeon, time()) end
end
function ON.MERCHANT_SHOW() gold.merchant = true end
function ON.MERCHANT_CLOSED() gold.merchant = false end
function ON.ZONE_CHANGED_NEW_AREA(self)
    self:GoldTick(gold.book, gold.day)
    self:CheckEntry()
end
function ON.PLAYER_CONTROL_LOST(self)
    if gold.flightPending or gold.flying or InCombatLockdown() then return end
    gold.flightPending = true
    self.flightFn = self.flightFn or function() self:FlightCheck() end
    C_Timer.After(FLIGHT_CHECK, self.flightFn)
end
function ON.PLAYER_CONTROL_GAINED(self)
    if not gold.flying then return end
    gold.flying = false
    self:GoldTick(gold.book, gold.day)
end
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

function DamageMeter:ToggleWindow(cell)
    SoundAlerter.DamageMeterWindow:Toggle(self, cell)
end

function DamageMeter:NewSession(shown)
    local store, now = self:Store(), time()
    local here, kind = self:CurrentSession()
    local picked = shown and shown.kind and store.current[shown.kind] == shown and shown ~= here
    if picked then kind = shown.kind end
    Model.Close(store, kind, now)
    if not picked then
        local _, fallback = self:CurrentSession()
        if store.current[fallback] then Model.Close(store, fallback, now) end
    end
    self:Notify("reset", kind)
end

function DamageMeter:Counts()
    return counts
end

function DamageMeter:Attach()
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
    if self.applied or self.fresh then Model.SkipAll(store, Available() and self:SessionList() or nil) end
    self.fresh = nil
    self.inCombat = InCombatLockdown() and true or false
    if self.inCombat then self:WatchCombat(true) end
    ResetCounts()
    self:GoldReset()
end

function DamageMeter:Detach()
    if not self.attached then return end
    self.attached = false
    if self.dungeon then SA_DungeonRuns.Leave(self:Entries(), self.dungeon, time()) end
    self.dungeon, self.watchingResets = nil, nil
    self.events:UnregisterAllEvents()
    self.addon:WatchKicks("DamageMeter", nil)
    self:StopFold()
    self.foldPending = nil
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
    elseif reason == "gold" then
        strip:OnGold()
    end
end

function DamageMeter:Apply(changedKey)
    local db = self.db
    if not db then return end
    local strip = SoundAlerter.DamageMeterStrip.Controller
    if db.enabled then
        self:Attach()
        if not strip.view then strip:Create(self) end
        self:Subscribe("strip", OnStrip)
        if SoundAlerter.RunDebrief then self:Subscribe("debrief", SoundAlerter.RunDebrief.OnMeter) end
        strip:Apply()
        local window = SoundAlerter.DamageMeterWindow
        if window:IsOpen() and changedKey == "windowScale" then window.frame:SetScale(db.windowScale) window:Fonts() end
    else
        if self.screen then self.screen:SetLocked(true) end
        self:Unsubscribe("strip")
        self:Unsubscribe("debrief")
        strip:Hide()
        SoundAlerter.DamageMeterWindow:Close()
        self:Detach()
    end
    self.applied = true
    if SoundAlerter.RunDebrief and changedKey then SoundAlerter.RunDebrief.Settings(changedKey) end
    if self.ticker and changedKey == "refresh" then
        self.ticker:Cancel()
        self.ticker = C_Timer.NewTicker(db.refresh, function() self:Tick() end)
    end
end

function SoundAlerter:OpenDamageMeter()
    if not (DamageMeter.db and DamageMeter.db.enabled) then
        self:Print("The Damage Meter is switched off. Turn it on under Displays, Damage Meter.")
        return false
    end
    DamageMeter:ToggleWindow()
    return true
end

SoundAlerter.DamageMeter = DamageMeter
SA_Modules.Register({ key = "DamageMeter", module = DamageMeter, db = "damageMeter", title = "Damage Meter", nav = { section = "Displays", order = 32 }, options = "BuildDamageMeterOptions", enabled = { "enabled" } })
