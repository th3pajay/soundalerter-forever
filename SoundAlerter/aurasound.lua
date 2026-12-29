local SoundAlerter = SoundAlerter

local Plain = SA_COMPAT.Plain

local registered = {}
local enemyUnits = { target = false, focus = false }
local ENEMY_TOKENS = { "target", "focus" }
local TEST_UNITS = { "player", "target", "focus", "nameplate1", "arena1", "party1", "mouseover" }
local TEST_SPELL = 2825
local PLAY_SECONDS = 30
local BATTLE_THROTTLE = 2
local RESTRICTION_INACTIVE, RESTRICTION_ACTIVATING = 0, 1
local MATCH_STATES = { [0] = "inactive", "waiting", "start-up", "engaged", "post-round", "complete" }
local STATE_WORDS = { [0] = "inactive", "activating", "active" }
local playIDs = {}

local BATTLE_UNITS = SA_AuraSound.BATTLE_UNITS
local battleRegistered, battleFileOf, battleKeys = {}, {}, {}
for _, unit in ipairs(BATTLE_UNITS) do battleRegistered[unit], battleFileOf[unit], battleKeys[unit] = {}, {}, {} end
local battleFiles, battleWide = {}, {}
local nextFiles, nextWide = {}, {}
local battleList, plateList = {}, {}
local battleGen, unitGen, unitFoe = 0, {}, {}
local battleArmed, battleAccepted = false, false
local PLATE_UNIT = SA_AuraSound.PLATE_UNIT
local BATTLE_CHANNEL = "Master"
local battleParams = { throttleSeconds = BATTLE_THROTTLE, outputChannel = BATTLE_CHANNEL }
local battleState = { count = 0, failed = 0, lastError = nil, spells = 0, waiting = nil, at = nil, match = nil, restriction = nil }
local restrictionNames
local CLEANSE_BATCH, CLEANSE_THROTTLE = 50, 2
local cleanseParams = { throttleSeconds = CLEANSE_THROTTLE, outputChannel = BATTLE_CHANNEL }
local cleanse = { units = {}, ids = {}, queue = {}, count = 0, failed = 0, pumping = false }

local function RestrictionName(kind)
    if not restrictionNames then
        restrictionNames = {}
        if Enum and Enum.AddOnRestrictionType then
            for name, value in pairs(Enum.AddOnRestrictionType) do restrictionNames[value] = name end
        end
    end
    return restrictionNames[kind] or tostring(kind)
end

local function MatchState()
    local get = C_PvP and C_PvP.GetActiveMatchState
    if not get then return nil end
    local ok, state = pcall(get)
    state = ok and Plain(state)
    return type(state) == "number" and state or nil
end

function SoundAlerter:MatchStateName()
    local state = MatchState()
    return state and (MATCH_STATES[state] or tostring(state)) or "unknown"
end

function SoundAlerter:ActiveRestrictions()
    if not (Enum and Enum.AddOnRestrictionType and C_RestrictedActions) then return "unknown" end
    local isActive, getState = C_RestrictedActions.IsAddOnRestrictionActive, C_RestrictedActions.GetAddOnRestrictionState
    local names = {}
    for name, value in pairs(Enum.AddOnRestrictionType) do
        local ok, active
        if isActive then
            ok, active = pcall(isActive, value)
        elseif getState then
            ok, active = pcall(getState, value)
            active = ok and type(active) == "number" and active ~= RESTRICTION_INACTIVE
        end
        if ok and Plain(active) == true then names[#names + 1] = name end
    end
    table.sort(names)
    return #names > 0 and table.concat(names, ", ") or "none"
end

function SoundAlerter:EngineAuraSoundSupported()
    return C_UnitAuras and C_UnitAuras.AddAuraSound and C_UnitAuras.RemoveAuraSound
        and Enum and Enum.UnitAuraSoundTrigger and true or false
end

function SoundAlerter:HasEngineAuraSound(unit, trigger, spellID)
    if registered[SA_AuraSound.Key(unit, trigger, spellID)] then return true end
    if unit == "player" or unit == "target" or unit == "focus" then return false end
    local guid = Plain(UnitGUID(unit))
    if not guid then return false end
    for _, token in ipairs(ENEMY_TOKENS) do
        if registered[SA_AuraSound.Key(token, trigger, spellID)] and Plain(UnitGUID(token)) == guid then
            return true
        end
    end
    return false
end

local function SavedIDs(self)
    local global = self.db1.global
    global.auraSoundIDs = global.auraSoundIDs or {}
    return global.auraSoundIDs
end

function SoundAlerter:ClearStaleAuraSounds()
    local ids = SavedIDs(self)
    if C_UnitAuras and C_UnitAuras.RemoveAuraSound then
        for _, id in pairs(ids) do
            pcall(C_UnitAuras.RemoveAuraSound, id)
        end
    end
    wipe(ids)
end

local function BattleKey(unit, spellID)
    local keys = battleKeys[unit]
    local key = keys[spellID]
    if not key then
        key = "B:" .. SA_AuraSound.Key(unit, "Added", spellID)
        keys[spellID] = key
    end
    return key
end

local function DropBattleVoice(ids, unit, spellID, id)
    pcall(C_UnitAuras.RemoveAuraSound, id)
    battleRegistered[unit][spellID] = nil
    battleFileOf[unit][spellID] = nil
    ids[BattleKey(unit, spellID)] = nil
    battleState.count = battleState.count - 1
end

local function DropCleanse(saved, unit, spellID, id)
    pcall(C_UnitAuras.RemoveAuraSound, id)
    cleanse.ids[unit][spellID] = nil
    saved[id] = nil
    cleanse.count = cleanse.count - 1
end

local function PumpCleanse()
    cleanse.pumping = false
    local queue, saved = cleanse.queue, SavedIDs(SoundAlerter)
    if #queue == 0 or SoundAlerter:AuraSoundRegistrationBlocked() then return end
    for _ = 1, math.min(CLEANSE_BATCH, #queue / 2) do
        local spellID = table.remove(queue)
        local unit = table.remove(queue)
        cleanseParams.unitToken, cleanseParams.spellID, cleanseParams.soundFileName = unit, spellID, cleanse.file
        local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, cleanseParams)
        if ok and type(id) == "number" then
            cleanse.ids[unit][spellID] = id
            saved[id] = id
            cleanse.count = cleanse.count + 1
        else
            cleanse.failed = cleanse.failed + 1
            cleanse.lastError = ok and "no id returned" or tostring(id)
        end
    end
    if #queue > 0 then
        cleanse.pumping = true
        C_Timer.After(0, PumpCleanse)
    end
end

function SoundAlerter:SyncCleanseSounds()
    if not cleanse.ready or not self:EngineAuraSoundSupported() then return end
    local spells = cleanse.spells and self:IsAlertZoneAllowed() and cleanse.spells or nil
    if not spells and cleanse.count == 0 and #cleanse.queue == 0 then return end
    local saved, queue = SavedIDs(self), cleanse.queue
    wipe(queue)
    cleanse.failed = 0
    local fresh = cleanse.file ~= cleanse.used
    cleanse.used = cleanse.file
    for unit, ids in pairs(cleanse.ids) do
        for spellID, id in pairs(ids) do
            if fresh or not (spells and cleanse.units[unit] and spells[spellID]) then DropCleanse(saved, unit, spellID, id) end
        end
    end
    if not spells then return end
    for unit in pairs(cleanse.units) do
        local ids = cleanse.ids[unit] or {}
        cleanse.ids[unit] = ids
        for spellID in pairs(spells) do
            if not ids[spellID] and not (unit == "player" and registered[SA_AuraSound.Key(unit, "Added", spellID)]) then
                queue[#queue + 1] = unit
                queue[#queue + 1] = spellID
            end
        end
    end
    if not cleanse.pumping then PumpCleanse() end
end

function SoundAlerter:WantCleanseSounds(units, spells, file)
    cleanse.units, cleanse.spells, cleanse.file = units, spells, file
    self:SyncCleanseSounds()
end

function SoundAlerter:CleanseSoundSummary()
    return cleanse.count, #cleanse.queue / 2, cleanse.failed, cleanse.lastError
end

function SoundAlerter:RemoveAllAuraSounds()
    if not self:EngineAuraSoundSupported() then return end
    self:StopAuraSoundPlay()
    local ids = SavedIDs(self)
    for key, entry in pairs(registered) do
        pcall(C_UnitAuras.RemoveAuraSound, entry.id)
        registered[key] = nil
        ids[key] = nil
    end
    for unit, map in pairs(battleRegistered) do
        for spellID, id in pairs(map) do DropBattleVoice(ids, unit, spellID, id) end
        unitGen[unit], unitFoe[unit] = nil, nil
    end
    battleArmed, battleAccepted = false, false
    battleParams.outputChannel = BATTLE_CHANNEL
    self.battleVoiceList = nil
    wipe(cleanse.queue)
    for unit, map in pairs(cleanse.ids) do
        for spellID, id in pairs(map) do DropCleanse(ids, unit, spellID, id) end
    end
end

function SoundAlerter:AuraSoundRegistrationBlocked()
    return InCombatLockdown() and SA_AfterCombat.Hold("auraSounds", self.RunAuraSoundSync, self)
end

function SoundAlerter:SyncAuraSounds()
    local profile = self.db1.profile
    if not self:EngineAuraSoundSupported() then return end
    if self:AuraSoundRegistrationBlocked() then return end
    local ids = SavedIDs(self)
    local desired = SA_AuraSound.Desired(self.spellList, profile, enemyUnits, self:IsAlertZoneAllowed() and true or false)
    local add, remove = SA_AuraSound.Diff(registered, desired)
    for _, key in ipairs(remove) do
        pcall(C_UnitAuras.RemoveAuraSound, registered[key].id)
        registered[key] = nil
        ids[key] = nil
    end
    for _, key in ipairs(add) do
        local entry = desired[key]
        local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger[entry.trigger], {
            unitToken = entry.unit,
            spellID = entry.spellID,
            soundFileName = entry.file,
            throttleSeconds = 1,
        })
        if ok and type(id) == "number" then
            registered[key] = { id = id, file = entry.file, unit = entry.unit, trigger = entry.trigger }
            ids[key] = id
        else
            self:Debug("AuraSound", "%s not registered: %s", key, tostring(id))
        end
    end
    if #add > 0 or #remove > 0 then
        self:Debug("AuraSound", "synced: %d added, %d removed", #add, #remove)
    end
end

function SoundAlerter:BattleVoiceZone()
    local kind = SA_ZoneKind.Kind()
    return (kind == "battleground" or kind == "arena") and self:IsAlertZoneAllowed() and true or false
end

local function ReadFoe(unit)
    return Plain(UnitExists(unit)) == true and Plain(UnitCanAttack("player", unit)) == true
end

local function AddBattleVoice(spellID, file)
    battleParams.spellID, battleParams.soundFileName = spellID, file
    local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, battleParams)
    if ok and type(id) == "number" then
        battleAccepted = true
        return id
    end
    if battleParams.outputChannel and not battleAccepted then
        battleParams.outputChannel = nil
        ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, battleParams)
        if ok and type(id) == "number" then
            battleAccepted = true
            return id
        end
        battleParams.outputChannel = BATTLE_CHANNEL
    end
    return nil, ok and "no id returned" or tostring(id)
end

local function SyncBattleUnit(unit, ids)
    local foe = battleArmed and ReadFoe(unit)
    if foe == unitFoe[unit] and unitGen[unit] == battleGen then return 0, 0, 0 end
    unitFoe[unit] = foe
    local map, fileOf, plate = battleRegistered[unit], battleFileOf[unit], PLATE_UNIT[unit]
    local removed = 0
    for spellID, id in pairs(map) do
        if not foe or battleFiles[spellID] ~= fileOf[spellID] or (plate and not battleWide[spellID]) then
            DropBattleVoice(ids, unit, spellID, id)
            removed = removed + 1
        end
    end
    local added, failed = 0, 0
    if foe then
        local list = plate and plateList or battleList
        battleParams.unitToken = unit
        for index = 1, #list do
            local spellID = list[index]
            if not map[spellID] then
                local file = battleFiles[spellID]
                local id, err = AddBattleVoice(spellID, file)
                if id then
                    map[spellID], fileOf[spellID] = id, file
                    ids[BattleKey(unit, spellID)] = id
                    added = added + 1
                else
                    failed = failed + 1
                    battleState.lastError = err
                    if not battleAccepted then
                        battleState.waiting = "refused"
                        break
                    end
                end
            end
        end
    end
    battleState.count = battleState.count + added
    unitGen[unit] = failed == 0 and battleGen or nil
    if failed > 0 and battleAccepted and InCombatLockdown() then
        battleState.waiting = "combat"
        SoundAlerter:AuraSoundRegistrationBlocked()
    end
    return added, removed, failed
end

local function Rebuild()
    battleGen = battleGen + 1
    wipe(battleList)
    wipe(plateList)
    for spellID in pairs(battleFiles) do
        battleList[#battleList + 1] = spellID
        if battleWide[spellID] then plateList[#plateList + 1] = spellID end
    end
    table.sort(battleList)
    table.sort(plateList)
end

function SoundAlerter:SyncBattleVoices()
    if not self:EngineAuraSoundSupported() then return end
    local profile = self.db1.profile
    local active = profile.battleVoices and self:BattleVoiceZone() or false
    if not active and not battleArmed and battleState.count == 0 then
        battleState.waiting = nil
        return
    end
    SA_AuraSound.BattleFiles(self.spellList.auraApplied, profile, active, nextFiles, nextWide)
    if not (SA_AuraSound.SameMap(nextFiles, battleFiles) and SA_AuraSound.SameMap(nextWide, battleWide)) then
        battleFiles, nextFiles = nextFiles, battleFiles
        battleWide, nextWide = nextWide, battleWide
        Rebuild()
    end
    if not active then
        battleAccepted = false
        battleParams.outputChannel = BATTLE_CHANNEL
    end
    battleArmed = active and battleList[1] ~= nil
    battleState.waiting = nil
    local ids = SavedIDs(self)
    local added, removed, failed = 0, 0, 0
    for index = 1, #BATTLE_UNITS do
        local a, r, f = SyncBattleUnit(BATTLE_UNITS[index], ids)
        added, removed, failed = added + a, removed + r, failed + f
        if battleState.waiting == "refused" then break end
    end
    battleState.failed = failed
    battleState.spells = #battleList
    if added > 0 or failed > 0 then
        battleState.at, battleState.match = time(), MatchState()
    end
    self.battleVoiceList = battleArmed and battleState.waiting ~= "refused" and self.spellList.auraApplied or nil
    if added > 0 or removed > 0 or failed > 0 then
        self:Debug("AuraSound", "battle voices: %d added, %d removed, %d failed, %d active", added, removed, failed, battleState.count)
    end
end

function SoundAlerter:BattleUnitChanged(unit)
    if not battleArmed or battleState.waiting == "refused" or not battleRegistered[unit] then return end
    local added, removed, failed = SyncBattleUnit(unit, SavedIDs(self))
    if added > 0 or removed > 0 or failed > 0 then
        self:Debug("AuraSound", "battle %s: %d added, %d removed, %d failed", unit, added, removed, failed)
    end
end

function SoundAlerter:BattleVoiceUnits()
    return battleArmed, unitFoe.target and true or false, unitFoe.focus and true or false, battleParams.outputChannel or "default"
end

function SoundAlerter:BattleVoiceSummary()
    return battleState.count, battleState.spells, #BATTLE_UNITS, battleState.failed, battleState.lastError
end

function SoundAlerter:BattleVoiceStatus()
    local at = battleState.at and date("%H:%M:%S", battleState.at) or "never"
    local match = battleState.match and (MATCH_STATES[battleState.match] or tostring(battleState.match)) or "unknown"
    return battleState.waiting or "ready", at, match, battleState.restriction or "none seen"
end

function SoundAlerter:ADDON_RESTRICTION_STATE_CHANGED(_, kind, state)
    kind, state = Plain(kind), Plain(state)
    battleState.restriction = RestrictionName(kind) .. " " .. (STATE_WORDS[state] or tostring(state))
    if state ~= RESTRICTION_ACTIVATING and state ~= RESTRICTION_INACTIVE then return end
    if battleState.waiting == nil and (battleAccepted or not self.db1.profile.battleVoices or not self:BattleVoiceZone()) then return end
    self:SyncBattleVoices()
end

function SoundAlerter:AuraSoundSummary()
    local counts = {}
    for _, entry in pairs(registered) do
        local label = entry.unit .. " " .. entry.trigger
        counts[label] = (counts[label] or 0) + 1
    end
    local labels = {}
    for label in pairs(counts) do labels[#labels + 1] = label end
    table.sort(labels)
    local parts = {}
    for index, label in ipairs(labels) do
        parts[index] = label .. " " .. counts[label]
    end
    return #parts > 0 and table.concat(parts, ", ") or "none",
        enemyUnits.target and true or false, enemyUnits.focus and true or false
end

function SoundAlerter:RefreshEnemyAuraUnits()
    local changed = false
    for _, unit in ipairs(ENEMY_TOKENS) do
        local profile = self.db1.profile
        local isEnemy = UnitExists(unit) and Plain(UnitIsEnemy("player", unit)) == true
            and (profile.debugmode or Plain(UnitIsPlayer(unit)) == true)
        if isEnemy ~= enemyUnits[unit] then
            enemyUnits[unit] = isEnemy
            changed = true
        end
    end
    if changed and self.db1.profile.engineAuraSounds then
        self:SyncAuraSounds()
    end
end

function SoundAlerter:RunAuraSoundSync()
    self.auraSoundSyncTimer = nil
    self:RefreshEnemyAuraUnits()
    self:SyncAuraSounds()
    self:SyncBattleVoices()
    self:SyncCleanseSounds()
end

function SoundAlerter:OnConfigTableChange(event, appName)
    if appName ~= "SoundAlerter" then return end
    self:InvalidateTrackedAuraIDs()
    if SA_ProcVoice then SA_ProcVoice.Refresh() end
    if self.auraSoundSyncTimer then return end
    local profile = self.db1.profile
    if not profile.engineAuraSounds and next(registered) == nil
        and not (profile.battleVoices and self:BattleVoiceZone()) and not battleArmed and battleState.count == 0 then
        return
    end
    self.auraSoundSyncTimer = self:ScheduleTimer("RunAuraSoundSync", 0.5)
end

function SoundAlerter:StartAuraSounds()
    self:ClearStaleAuraSounds()
    cleanse.ready = true
    if self.RegisterEvent then pcall(self.RegisterEvent, self, "ADDON_RESTRICTION_STATE_CHANGED") end
    LibStub("AceConfigRegistry-3.0").RegisterCallback(self, "ConfigTableChange", "OnConfigTableChange")
    self:RefreshEnemyAuraUnits()
    self:SyncAuraSounds()
    self:SyncBattleVoices()
    self:SyncCleanseSounds()
end

function SoundAlerter:StopAuraSoundPlay()
    if self.auraSoundPlayTimer then
        self:CancelTimer(self.auraSoundPlayTimer)
        self.auraSoundPlayTimer = nil
    end
    for index, id in ipairs(playIDs) do
        pcall(C_UnitAuras.RemoveAuraSound, id)
        playIDs[index] = nil
    end
end

function SoundAlerter:AuraSoundPlay(spellID, unit)
    if not self:EngineAuraSoundSupported() then
        self:Print("C_UnitAuras.AddAuraSound is not available on this client.")
        return
    end
    if not spellID then
        self:Print("Usage: /sa aurasound play <spellID> [unit]. Example: /sa aurasound play 1459 player, then gain that buff.")
        return
    end
    unit = unit or "player"
    self:StopAuraSoundPlay()
    local base = self.db1.profile.sapath
    local triggers = Enum.UnitAuraSoundTrigger
    local sounds = { { triggers.Added, "detected.mp3", "gained" }, { triggers.Removed, "lockout.mp3", "lost" } }
    for _, entry in ipairs(sounds) do
        local ok, id = pcall(C_UnitAuras.AddAuraSound, entry[1], {
            unitToken = unit,
            spellID = spellID,
            soundFileName = base .. entry[2],
            throttleSeconds = 0,
        })
        if ok and type(id) == "number" then
            playIDs[#playIDs + 1] = id
            self:Print(string.format("  %s %s: %s plays when the aura is %s", unit, spellID, entry[2], entry[3]))
        else
            self:Print(string.format("  %s %s: %s not registered (%s)", unit, spellID, entry[2], tostring(ok and "no id returned" or id)))
        end
    end
    if #playIDs > 0 then
        self.auraSoundPlayTimer = self:ScheduleTimer("StopAuraSoundPlay", PLAY_SECONDS)
        self:Print(string.format("Listening for %d seconds. Gain and lose the aura now.", PLAY_SECONDS))
    end
end

function SoundAlerter:AuraSoundCommand(rest)
    local action, spellText, unit = (rest or ""):match("^(%S*)%s*(%S*)%s*(%S*)$")
    if action == "play" then
        self:AuraSoundPlay(tonumber(spellText), unit ~= "" and unit or nil)
    else
        self:AuraSoundSelfTest()
    end
end

function SoundAlerter:AuraSoundSelfTest()
    if not self:EngineAuraSoundSupported() then
        self:Print("C_UnitAuras.AddAuraSound is not available on this client.")
        return
    end
    local file = self.db1.profile.sapath .. "detected.mp3"
    self:Print("|cffFFD700=== Engine aura sound test (registers and removes at once) ===|r")
    self:Print("  combat " .. tostring(InCombatLockdown() and true or false) .. ", restrictions: " .. self:ActiveRestrictions() .. ", match: " .. self:MatchStateName())
    for _, unit in ipairs(TEST_UNITS) do
        local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, {
            unitToken = unit,
            spellID = TEST_SPELL,
            soundFileName = file,
            throttleSeconds = 1,
        })
        if ok and type(id) == "number" then
            self:Print("  " .. unit .. ": accepted, id " .. id)
            pcall(C_UnitAuras.RemoveAuraSound, id)
        else
            self:Print("  " .. unit .. ": " .. (ok and "no id returned" or ("error: " .. tostring(id))))
        end
    end
end
