SA_AuraSound = {}

local ENEMY_UNITS = { "target", "focus" }

SA_AuraSound.BATTLE_PLATES = 20
SA_AuraSound.FOCUS_UNITS = 2
SA_AuraSound.BATTLE_UNITS = { "target", "focus" }
SA_AuraSound.PLATE_UNIT = {}
for index = 1, SA_AuraSound.BATTLE_PLATES do
    local unit = "nameplate" .. index
    SA_AuraSound.BATTLE_UNITS[#SA_AuraSound.BATTLE_UNITS + 1] = unit
    SA_AuraSound.PLATE_UNIT[unit] = true
end
SA_AuraSound.STEALTH_KEYS = { prowl = true, stealth = true, vanish = true, shadowmeld = true, invisibility = true }
SA_AuraSound.BATTLE_EXTRA = { [66] = "invisibility", [885] = "invisibility", [3680] = "invisibility", [32612] = "invisibility" }

local STEALTH_KEYS, BATTLE_EXTRA = SA_AuraSound.STEALTH_KEYS, SA_AuraSound.BATTLE_EXTRA

local function putFile(out, wide, path, settings, spellID, key, everyone, stealthWide)
    if not settings[key] then return end
    out[spellID] = path .. key .. ".mp3"
    if wide and (everyone or (stealthWide and STEALTH_KEYS[key])) then wide[spellID] = true end
end

function SA_AuraSound.BattleFiles(list, settings, active, out, wide)
    for spellID in pairs(out) do out[spellID] = nil end
    if wide then
        for spellID in pairs(wide) do wide[spellID] = nil end
    end
    if not active or not list or not settings.battleVoices or settings.aruaApplied then return out end
    local path = settings.sapath
    if not path then return out end
    local everyone = settings.enemyinrange and true or false
    local stealthWide = settings.stealthAnyEnemy and true or false
    for spellID, key in pairs(list) do putFile(out, wide, path, settings, spellID, key, everyone, stealthWide) end
    for spellID, key in pairs(BATTLE_EXTRA) do
        if list[spellID] == nil then putFile(out, wide, path, settings, spellID, key, everyone, stealthWide) end
    end
    return out
end

function SA_AuraSound.SameMap(a, b)
    for key, value in pairs(a) do
        if b[key] ~= value then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

function SA_AuraSound.Key(unit, trigger, spellID)
    return unit .. ":" .. trigger .. ":" .. spellID
end

local function addEntries(desired, unit, trigger, list, settings)
    if not list then return end
    for spellID, key in pairs(list) do
        if settings[key] then
            desired[SA_AuraSound.Key(unit, trigger, spellID)] = {
                unit = unit,
                trigger = trigger,
                spellID = spellID,
                file = settings.sapath .. key .. ".mp3",
            }
        end
    end
end

function SA_AuraSound.Desired(lists, settings, enemyUnits, zoneAllowed)
    local desired = {}
    if not settings.engineAuraSounds or not zoneAllowed then return desired end
    if not settings.dSelfDebuff then
        addEntries(desired, "player", "Added", lists.selfDebuff, settings)
    end
    for _, unit in ipairs(ENEMY_UNITS) do
        if enemyUnits[unit] then
            if not settings.dEnemyDebuff then
                addEntries(desired, unit, "Added", lists.enemyDebuffs, settings)
            end
            if not settings.dEnemyDebuffDown then
                addEntries(desired, unit, "Removed", lists.enemyDebuffdown, settings)
            end
        end
    end
    return desired
end

function SA_AuraSound.Diff(registered, desired)
    local add, remove = {}, {}
    for key, entry in pairs(desired) do
        local existing = registered[key]
        if not existing or existing.file ~= entry.file then
            add[#add + 1] = key
        end
    end
    for key, entry in pairs(registered) do
        local wanted = desired[key]
        if not wanted or wanted.file ~= entry.file then
            remove[#remove + 1] = key
        end
    end
    return add, remove
end
