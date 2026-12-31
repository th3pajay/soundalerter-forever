local QuickStart = {}

local AMBER = "|cffFFAA00"
local WHITE = "|cffFFFFFF"
local RESET = "|r"

QuickStart.ZONES = {
    { key = "arena", label = "Arena", hint = "Including Solo Shuffle" },
    { key = "battleground", label = "Battleground", hint = "Large-scale PvP" },
    { key = "field", label = "World PvP", hint = "Open world" },
}

QuickStart.PRESETS = {
    { key = "arena", label = "Arena player", hint = "Arena on, target and focus only", zones = { arena = true }, scope = "myself" },
    { key = "battleground", label = "Battleground player", hint = "Battlegrounds on, all enemies in range", zones = { battleground = true }, scope = "enemyinrange" },
    { key = "everything", label = "Everything", hint = "Arena, battlegrounds and world PvP, target and focus", zones = { arena = true, battleground = true, field = true }, scope = "myself" },
}

QuickStart.CATEGORIES = {
    { key = "aruaApplied", label = "Enemy defensives and buffs", hint = "Divine Shield, Ice Block, Barkskin" },
    { key = "castStart", label = "Enemy spell casts", hint = "Polymorph, Fear and other casts as they start" },
    { key = "castSuccess", label = "Enemy cooldowns", hint = "Trinket, Blind, Cyclone and similar" },
    { key = "dSelfDebuff", label = "Crowd control on you", hint = "Sap, Poly, Fear on you: know when to trinket" },
    { key = "dEnemyDebuff", label = "Crowd control on enemies", hint = "When your CC lands" },
    { key = "interrupt", label = "Interrupts", hint = "Friendly spells that were interrupted" },
    { key = "chatalerts", label = "Chat messages", hint = "Alerts also appear in chat" },
}

QuickStart.SIGHTINGS_NOTICE = "Global sightings is now on. It shares the enemies you see and your spot, to within a few yards, with other SoundAlerter users of your faction on your realm, and shows a summary of theirs in the world map panels. It also shares which alert spells you saw, without names or counts, for the Global tab under Statistics. To opt out: /sa, Proximity Alerts, Global sightings."
QuickStart.STATS_NOTICE = "Global sightings now also shares which alert spells you saw, without names or counts, so the new Global tab under Statistics can show what your realm and faction face. To opt out: /sa, Proximity Alerts, Global sightings."

QuickStart.STEPS = {
    { key = "style", label = "Style", title = "Pick your style", hint = "Sets the zones and who triggers alerts in one step. Anything you change afterwards shows as Custom." },
    { key = "hear", label = "Hear", title = "What do you want to hear?", hint = "Fine-tune single spells later on the Voice Alerts page." },
    { key = "hud", label = "HUD", title = "On-screen helpers", hint = "Optional displays. Each has its own page for size, position and style." },
    { key = "aware", label = "Aware", title = "Awareness", hint = "Extra warnings beyond spell alerts." },
    { key = "party", label = "Party", title = "Share with your party", hint = "Experimental, off by default. Sends the enemies you see to your group over the addon channel, and nothing else." },
    { key = "done", label = "Done", title = "You're set", hint = "Type /sa anytime to reopen the menu. Run this setup again from the Quick Start page." },
}

local CAST_UNITS = { "player", "target", "focus" }
local RESOURCE_BARS = { "energyEnabled", "rageEnabled", "healthEnabled", "manaEnabled", "comboEnabled" }

local CLASS_BARS = {
    WARRIOR = { healthEnabled = true, rageEnabled = true },
    ROGUE = { healthEnabled = true, energyEnabled = true, comboEnabled = true },
    DRUID = { healthEnabled = true, manaEnabled = true, energyEnabled = true, rageEnabled = true, comboEnabled = true },
}
local MANA_BARS = { healthEnabled = true, manaEnabled = true }
local SHARED_X, SHARED_Y, RAGE_Y = 0, -120, -160
local WEAK = { __mode = "k" }

local choices = setmetatable({}, WEAK)

local function chosen(profile)
    local saved = choices[profile]
    if not saved then
        saved = {}
        choices[profile] = saved
    end
    return saved
end

local function classBar(path, class)
    if not class then return true end
    return (CLASS_BARS[class] or MANA_BARS)[path] == true
end

local function partBars(bars, changes)
    if bars.energyPositionX ~= SHARED_X or bars.ragePositionX ~= SHARED_X then return end
    if bars.energyPositionY ~= SHARED_Y or bars.ragePositionY ~= SHARED_Y then return end
    changes[#changes + 1] = { "ragePositionY", RAGE_Y }
    changes.moved = true
end

local function readPath(source, path)
    for key in path:gmatch("[^.]+") do
        if type(source) ~= "table" then return nil end
        source = source[key]
    end
    return source
end

function QuickStart.Changes(item, profile, value, class)
    local source, saved, changes = profile[item.root], chosen(profile), {}
    local before = saved[item.key]
    if not value then
        before = {}
        saved[item.key] = before
    end
    local wanted = {}
    for _, path in ipairs(item.paths) do
        local on = readPath(source, path) and true or false
        local want = value
        if not value then
            before[path] = on
        elseif before then
            want = before[path]
        elseif item.fits then
            want = item.fits(path, class)
        end
        wanted[path] = want
        if want ~= on then changes[#changes + 1] = { path, want } end
    end
    if value and wanted.energyEnabled and wanted.rageEnabled then partBars(source, changes) end
    return changes
end

local function anyTrue(source, keys)
    for _, key in ipairs(keys) do
        if source[key] then return true end
    end
    return false
end

local function hasIcons(profile)
    local tracker = profile.spellTracker
    return tracker and tracker.icons and #tracker.icons > 0 or false
end

local function supported(_, env)
    return env and env.supported and true or false
end

QuickStart.ITEMS = {
    hud = {
        {
            key = "castbars", label = "Casting Bars", hint = "Your, target and focus cast bars",
            get = function(profile)
                for _, unit in ipairs(CAST_UNITS) do
                    if profile.castingBars[unit].enabled then return true end
                end
                return false
            end,
            owner = "CastingBars", root = "castingBars", paths = { "player.enabled", "target.enabled", "focus.enabled" },
        },
        {
            key = "tracker", label = "Spell Tracker", hint = "Icons for buffs, debuffs and cooldowns", available = hasIcons,
            get = function(profile)
                for _, icon in ipairs(profile.spellTracker.icons) do
                    if icon.enabled then return true end
                end
                return false
            end,
            owner = "SpellTracker",
            set = function(profile, value)
                local icons, saved = profile.spellTracker.icons, chosen(profile)
                if not value then
                    local before = setmetatable({}, WEAK)
                    for _, icon in ipairs(icons) do
                        if icon.enabled then before[icon] = true end
                        icon.enabled = false
                    end
                    saved.tracker = before
                    return
                end
                local before, known = saved.tracker, false
                for _, icon in ipairs(icons) do
                    if before and before[icon] then known = true end
                end
                for _, icon in ipairs(icons) do icon.enabled = not known or before[icon] == true end
            end,
        },
        {
            key = "castfeed", label = "Cast Feed", hint = "A scrolling log of casts",
            get = function(profile) return profile.castFeed.enabled and true or false end,
            owner = "CastFeed", paths = { "enabled" },
        },
        {
            key = "resource", label = "Resource Bars", hint = "Health and the power your class uses",
            get = function(profile) return anyTrue(profile.resourceBar, RESOURCE_BARS) end,
            owner = "ResourceBar", root = "resourceBar", paths = RESOURCE_BARS, fits = classBar,
        },
    },
    aware = {
        {
            key = "proximity", label = "Proximity toasts", hint = "A toast when enemies come near",
            get = function(profile) return profile.proximityEnabled and true or false end,
            owner = "Proximity", paths = { "proximityEnabled" },
        },
        {
            key = "flags", label = "Battleground flag alerts", hint = "Flag and objective voice alerts",
            get = function(profile) return profile.battlegroundAlertsEnabled and true or false end,
            owner = "FlagAlerts", paths = { "battlegroundAlertsEnabled" },
        },
        {
            key = "stealth", label = "Stealth alert", hint = "Voice when a rogue or druid goes into stealth",
            get = function(profile) return profile.stealthenemy and true or false end,
            owner = "Core", paths = { "stealthenemy" },
        },
        {
            key = "sightings", label = "Global sightings", hint = "On by default: shares enemies and spells you see and your rough map area. Switch off to opt out.", available = supported,
            get = function(profile) return profile.globalSightings and true or false end,
            owner = "Core", paths = { "globalSightings" }, consent = true,
        },
    },
    party = {
        {
            key = "party", label = "Party sharing", hint = "Share what you see with your party and hear what they see", available = supported,
            get = function(profile) return profile.shareAlertsSend and profile.shareAlertsReceive and true or false end,
            owner = "Core", paths = { "shareAlertsSend", "shareAlertsReceive" },
        },
    },
}

function QuickStart.Items(stepKey, profile, env)
    local items = {}
    for _, item in ipairs(QuickStart.ITEMS[stepKey] or {}) do
        if not item.available or item.available(profile, env) then items[#items + 1] = item end
    end
    return items
end

function QuickStart.ActiveSteps(profile, env)
    local steps = {}
    for _, step in ipairs(QuickStart.STEPS) do
        if not QuickStart.ITEMS[step.key] or #QuickStart.Items(step.key, profile, env) > 0 then
            steps[#steps + 1] = step
        end
    end
    return steps
end

function QuickStart.Seed(global, existing)
    if global.quickStartDone == nil then global.quickStartDone = existing and true or false end
end

function QuickStart.NeedsSetup(global)
    return global.quickStartDone == false
end

function QuickStart.SeedSightingsNotice(global, existing)
    if global.sightingsNoticeDone == nil then global.sightingsNoticeDone = not existing end
end

function QuickStart.SightingsNoticeDue(global, profile, isSupported)
    if global.sightingsNoticeDone ~= false or not isSupported then return nil end
    return profile.globalSightings and "tell" or "skip"
end

QuickStart.CONSENT_TITLE = "Global sightings on"
QuickStart.CONSENT_TEXT = "Shares the enemies you see and your spot, to within a few yards, with SoundAlerter users of your faction on this realm. Nothing is sent until you choose."
QuickStart.SPOT_TITLE = "Sightings: finer spot"
QuickStart.SPOT_TEXT = "Sightings now share your spot to within a few yards, not a rough map square, with your faction's SoundAlerter users here. Until you choose, only the square is sent."
QuickStart.CONSENT_OFF = "Global sightings off. Turn it back on: /sa, Proximity Alerts, Global sightings."
QuickStart.VIEW_TITLE = "See debuffs land in combat"
QuickStart.VIEW_TEXT = "Spell Tracker and Say my procs can use the game's Cooldown Manager to see, in combat, your debuffs land on the target and your procs such as Clearcasting. It is switched on at your next reload and its icons are hidden."
QuickStart.VIEW_ON = "Spell Tracker will use the Cooldown Manager after your next /reload. Turn it off: /sa, Spell Tracker, Combat data."
QuickStart.VIEW_OFF = "Cooldown Manager left as it is. Turn it on later: /sa, Spell Tracker, Combat data."

function QuickStart.SeedSightingsConsent(global, existing)
    if global.sightingsConsent == nil then
        global.sightingsConsent = existing and "done" or "new"
        if not existing then global.sightingsSpot = "done" end
    end
end

function QuickStart.SightingsSpotDue(global, profile, isSupported)
    if global.sightingsSpot == "done" or QuickStart.SightingsHeld(global) then return nil end
    if global.sightingsSpot == "pending" then
        global.sightingsSpot = "done"
        return "keep"
    end
    if global.sightingsConsent ~= "done" or not isSupported then return nil end
    if profile.globalSightings then
        global.sightingsSpot = "pending"
        return "ask"
    end
    global.sightingsSpot = "done"
    return nil
end

function QuickStart.AnswerSpot(global)
    if global.sightingsSpot ~= "pending" then return false end
    global.sightingsSpot = "done"
    return true
end

function QuickStart.PreciseSpot(global)
    return global ~= nil and global.sightingsSpot == "done" and not QuickStart.SightingsHeld(global)
end

function QuickStart.SightingsHeld(global)
    local consent = global and global.sightingsConsent
    return consent == "new" or consent == "pending"
end

function QuickStart.SightingsConsentDue(global, profile, isSupported)
    local consent = global.sightingsConsent
    if consent == "new" and isSupported and profile.globalSightings then
        global.sightingsConsent = "pending"
        return "ask"
    end
    if consent == "new" or consent == "pending" then
        global.sightingsConsent = "done"
        return "keep"
    end
    return nil
end

function QuickStart.AnswerSightings(global)
    if not QuickStart.SightingsHeld(global) then return false end
    global.sightingsConsent = "done"
    return true
end

function QuickStart.SeedStatsNotice(global, existing)
    if global.statsNoticeDone == nil then global.statsNoticeDone = not existing end
end

function QuickStart.StatsNoticeDue(global, profile, isSupported)
    if global.statsNoticeDone ~= false or not isSupported then return nil end
    return profile.globalSightings and "tell" or "skip"
end

function QuickStart.Scope(profile)
    return profile.enemyinrange and "enemyinrange" or "myself"
end

function QuickStart.SetScope(value, changes)
    changes = changes or {}
    changes.myself = value == "myself"
    changes.enemyinrange = value == "enemyinrange"
    return changes
end

function QuickStart.Heard(profile, key)
    return not profile[key]
end

function QuickStart.SetHeard(key, heard, changes)
    changes = changes or {}
    changes[key] = not heard
    return changes
end

function QuickStart.ActivePreset(profile)
    for _, preset in ipairs(QuickStart.PRESETS) do
        local matches = QuickStart.Scope(profile) == preset.scope
        for _, zone in ipairs(QuickStart.ZONES) do
            if (profile[zone.key] == true) ~= (preset.zones[zone.key] == true) then
                matches = false
            end
        end
        if matches then
            return preset
        end
    end
    return nil
end

function QuickStart.ApplyPreset(key, changes)
    for _, preset in ipairs(QuickStart.PRESETS) do
        if preset.key == key then
            changes = changes or {}
            for _, zone in ipairs(QuickStart.ZONES) do
                changes[zone.key] = preset.zones[zone.key] == true
            end
            return QuickStart.SetScope(preset.scope, changes)
        end
    end
    return nil
end

local function enabledLabels(profile, stepKey, env)
    local labels = {}
    for _, item in ipairs(QuickStart.Items(stepKey, profile, env)) do
        if item.get(profile) then labels[#labels + 1] = item.label end
    end
    return #labels > 0 and table.concat(labels, ", ") or "none"
end

function QuickStart.SummaryRows(profile, volumePercent, env)
    local zones = {}
    for _, zone in ipairs(QuickStart.ZONES) do
        if profile[zone.key] then zones[#zones + 1] = zone.label end
    end
    local heard = 0
    for _, category in ipairs(QuickStart.CATEGORIES) do
        if QuickStart.Heard(profile, category.key) then heard = heard + 1 end
    end
    local rows = {
        { "Active in", #zones > 0 and (WHITE .. table.concat(zones, ", ") .. RESET) or (AMBER .. "nowhere yet" .. RESET) },
        { "Who triggers alerts", QuickStart.Scope(profile) == "myself" and "Target and focus" or "All enemies in range" },
        { "Volume", volumePercent .. "%" },
        { "Alert types", heard .. " of " .. #QuickStart.CATEGORIES .. " on" },
        { "On-screen", enabledLabels(profile, "hud", env) },
        { "Awareness", enabledLabels(profile, "aware", env) },
    }
    if #QuickStart.Items("party", profile, env) > 0 then
        rows[#rows + 1] = { "Party sharing", QuickStart.ITEMS.party[1].get(profile) and "on" or "off" }
    end
    return rows
end

local NAME = "|cffff7d0aSoundAlerter|r"
local CREDIT = "|cff00ff00th|r|cff00d4ff3|r|cff00ff00pajay|r"
local VERSION_COLOR = "|cffffd100"
local DIM = "|cffa0a0a0"

QuickStart.WHATS_NEW = {
    version = "0.4.17",
    headline = "Back in Its Place",
    summary = {
        "Damage Meter: a new window with every fight on a tape, pick one to see it",
        "Displays keep their place when the UI scale changes",
        "Statistics: a reload no longer ends your session, Threat is right for new enemies",
        "Custom alerts: a buff you have is no longer called missing in combat",
    },
    items = {
        "Procs: Clearcasting, Nature's Grace voices",
        "Control voice in dungeons and BGs",
        "Darkspear: base alerts by name",
        "Damage Meter: every fight on a tape",
        "Damage Meter: five numbers, all buttons",
        "Debriefs: same look as the meter",
        "For WoW Forever only",
        "Options: full page introductions",
        "Options: one name per page",
        "Options: matching buttons and units",
        "Diminishing Returns: live preview",
        "Options: same tabs on every page",
        "Toasts: drag them into place",
        "Options: delete buttons are red",
        "Cast Feed: lowest quality is Off",
        "General: one switch for all effects",
        "Spell Tracker: add spells by name",
        "Spell Tracker: long timers in minutes",
        "Diminishing Returns: level as text",
        "Groups: fewer overlapping voices",
        "Damage Meter: strip and window agree",
        "Damage Meter: no old numbers in combat",
        "Damage Meter: opens without the strip",
        "Damage Meter: your whole group",
        "Damage Meter: stays on the screen",
        "Damage Meter: hits have names",
        "Your history no longer vanishes",
        "Displays keep their place",
        "Bar warnings no longer freeze",
        "Missing-buff alerts right in combat",
        "Custom alerts: no hidden-name errors",
        "Instants heard right after an interrupt",
        "Your session survives a reload",
        "First meetings count once",
        "Match cards: time controlled",
        "Global statistics survive a realm rename",
        "Sharing returns to the main channel",
        "Flag carriers: no broken class icon",
        "Setup: only your class's bars",
        "Setup: your choices come back",
        "Options: long descriptions fit their box",
        "Options: clearing asks first",
        "Options: pages slide in once",
        "Battleground test toasts: right colours",
    },
}

local function versionText(version)
    return VERSION_COLOR .. (version or "?") .. "|r"
end

function QuickStart.Welcome(input)
    local version = input.version
    if input.seen == nil and not input.existing then
        return "install", NAME .. " " .. versionText(version) .. " installed. Hear enemy spells, see who is near. Setup opens in a moment, or type " .. WHITE .. "/sa setup|r."
    end
    if input.seen ~= version then
        local news = QuickStart.WHATS_NEW
        local title = NAME .. " updated to " .. versionText(version)
        local more = "Type " .. WHITE .. "/sa whatsnew|r for "
        if news.version ~= version then return "update", title .. ". " .. more .. "more." end
        local lines = { title .. ": " .. news.headline }
        for _, item in ipairs(news.summary) do lines[#lines + 1] = DIM .. "- |r" .. item end
        lines[#lines + 1] = DIM .. "- |rPlus many fixes. " .. more .. "the full list."
        return "update", table.concat(lines, "\n")
    end
    if not input.showLine then return nil end
    return "normal", NAME .. " " .. versionText(version) .. " by " .. CREDIT .. " " .. DIM .. "· type|r " .. WHITE .. "/sa|r " .. DIM .. "for options|r"
end

function QuickStart.WhatsNewLines(version)
    local news = QuickStart.WHATS_NEW
    if news.version ~= version then
        return { NAME .. " " .. versionText(version) .. ": see the changelog on CurseForge for what changed." }
    end
    local lines = { NAME .. " " .. versionText(version) .. " what's new:" }
    for index, item in ipairs(news.items) do lines[index + 1] = DIM .. "- |r" .. item end
    return lines
end

SA_QuickStart = QuickStart
