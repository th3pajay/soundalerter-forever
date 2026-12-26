local SoundAlerter = SoundAlerter

local ZONES = {
    { "proximityWorld", "World PvP" }, { "proximityBattleground", "Battlegrounds" },
    { "proximityArena", "Arena" }, { "proximitySanctuary", "Sanctuary" },
}
local BANDS = {
    { "Close", "Close (about 10 yd)" }, { "Nearby", "Nearby (about 28 yd)" },
    { "Medium", "Medium (about 35 yd)" }, { "Detected", "Detected (any nameplate)" },
}
local GLOBAL_QUALITIES = {
    { "low", "Low" }, { "normal", "Normal" }, { "high", "High" },
}
local GLOBAL_LIFETIMES = {}
for _, minutes in ipairs(SA_GlobalSight.LIFETIMES) do GLOBAL_LIFETIMES[#GLOBAL_LIFETIMES + 1] = { minutes, minutes .. " min" } end
local COOLDOWNS = { 5, 10, 15, 30, 45, 60, 90, 120, 180, 300, 600, 900, 1200, 1800, 2700, 3600 }
local TARGETING_COOLDOWNS = { 2, 3, 5, 8, 10, 15, 30, 45, 60, 90, 120, 180, 300, 600, 900, 1200, 1800, 2700, 3600 }

local function cooldownOption(seconds)
    if seconds % 60 == 0 then return { seconds, seconds / 60 .. " min" } end
    return { seconds, seconds .. " s" }
end

local function cooldownOptions(key, steps)
    local plain = {}
    for index, seconds in ipairs(steps) do plain[index] = cooldownOption(seconds) end
    return function(settings)
        local saved = settings.p and settings.p[key]
        if type(saved) ~= "number" then return plain end
        local options, placed = {}, false
        for _, option in ipairs(plain) do
            if option[1] == saved then return plain end
            if not placed and option[1] > saved then
                options[#options + 1] = cooldownOption(saved)
                placed = true
            end
            options[#options + 1] = option
        end
        if not placed then options[#options + 1] = cooldownOption(saved) end
        return options
    end
end

local PANEL_MODES = {
    { "strip", "Strip (hover to open)" }, { "full", "Always open" }, { "off", "Off" },
}
local TOAST_STYLES = {
    { "intel", "Intel card" }, { "threat", "Threat card" }, { "stripe", "Narrow stripe" }, { "slide", "Stripe, slides in" },
}
local SAMPLES = {
    { "Shadowstep", "Rogue", "Group of 3 - 12 yd", { 1, 0.96, 0.41 }, "Interface\\Icons\\Ability_Stealth", "ROGUE", "Close", 3, "Nightwhisper" },
    { "Moonfang", "Druid", "Nearby - 28 yd", { 1, 0.49, 0.04 }, "Interface\\Icons\\Ability_Druid_CatForm", "DRUID", "Nearby", 1, "Ironwood" },
}

local function profile()
    return SoundAlerter.db1 and SoundAlerter.db1.profile
end

local function toasts()
    return SoundAlerter.ProximityToasts
end

local SAMPLE_CLASS, DETECTED_DELAY = "ROGUE", 0.8

local function playDetected()
    local current = profile()
    if current then SA_COMPAT.PlayFile(current.sapath .. "detected.mp3") end
end

local function speakSample()
    local current = profile()
    if not current then return false end
    local classFile = SoundAlerter.CLASS_AUDIO_MAP and SoundAlerter.CLASS_AUDIO_MAP[SAMPLE_CLASS] or "rogue"
    local played = SA_COMPAT.PlayFile(current.sapath .. classFile .. ".mp3")
    C_Timer.After(DETECTED_DELAY, playDetected)
    return played
end

local function testToast()
    local active = toasts()
    if not active then return end
    local sighting = active:Sighting()
    sighting.name, sighting.second, sighting.class, sighting.level = "TestEnemy", "Ashwhisper", SAMPLE_CLASS, 60
    sighting.band, sighting.nearby = "Close", 3
    active:ShowToast(sighting)
    if active:GetSettings().voice ~= false then speakSample() end
end

local function voicePlayer(file)
    return function() return SA_COMPAT.PlayFile(profile().sapath .. file) end
end

local function view()
    local current = profile()
    if not current then return nil end
    local active = toasts()
    return { enabled = current.proximityEnabled, p = current, t = active and active:GetSettings() }
end

local function write(key, value)
    if not profile() then return end
    local proximity = SoundAlerter.Proximity
    if key == "enabled" then
        proximity:SetSetting("proximityEnabled", value)
        return
    end
    local scope, name = key:match("^(%a+)%.(.+)$")
    if scope == "p" then
        local owner = SA_Modules.Owns(proximity, name) and proximity or SoundAlerter.Core
        owner:SetSetting(name, value)
    elseif scope == "t" then
        local active = toasts()
        if not active then return end
        active:SetSetting(name, value)
        if name == "enabled" and not value then active:OnDisable() end
        if name == "positionX" or name == "positionY" then active:UpdateLayout() end
    end
end

local ProximityPreview = { height = 100 }

function ProximityPreview.build(stage)
    local Page = SoundAlerter.Page
    local state = { toasts = { Page.Toast.Build(stage, 1), Page.Toast.Build(stage, 2) }, started = 0 }
    state.note = stage:CreateFontString(nil, "OVERLAY")
    state.note:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    state.note:SetTextColor(0.588, 0.627, 0.698)
    state.note:SetPoint("CENTER", stage, "CENTER", 0, 0)
    stage:SetScript("OnUpdate", function(_, elapsed)
        state.started = state.started + elapsed
        for _, toast in ipairs(state.toasts) do Page.Toast.Tick(toast, state.started) end
    end)
    return state
end

function ProximityPreview.update(state, settings)
    if not state then return end
    local Page = SoundAlerter.Page
    local t = settings.t or {}
    local classColors = t.useClassColors
    state.note:SetText(t.enabled and "" or "Toasts are off. Alerts come through audio only.")
    for index, toast in ipairs(state.toasts) do
        local sample = SAMPLES[index]
        local color = sample[4]
        local sub = sample[2] .. " - " .. sample[3]
        if t.toastStyle == "threat" then
            local level, _, why = SA_ToastStyle.Threat(sample[6], sample[7], sample[8])
            sub = level .. " THREAT - " .. why
        end
        Page.Toast.Update(toast, {
            shown = t.enabled and index <= math.max(1, t.maxConcurrent or 1),
            name = t.showPlayerName and sample[1] or (sample[2] .. " nearby"),
            second = t.showPlayerName and sample[9] or nil,
            sub = sub,
            nameColor = classColors and color or nil,
            background = classColors and { color[1] * 0.28, color[2] * 0.28, color[3] * 0.28, 0.95 } or nil,
            showIcon = t.showAuraIcons,
            icon = sample[5],
            rainbow = t.rainbowBorder,
        })
    end
end

local function summary(settings)
    local Page = SoundAlerter.Page
    local zones = {}
    for _, zone in ipairs(ZONES) do
        if settings.p[zone[1]] then zones[#zones + 1] = zone[2] end
    end
    local t = settings.t or {}
    return Page.Summary(settings,
        #zones > 0 and table.concat(zones, ", ") or "no zones",
        "toasts " .. (t.enabled and "on" or "off"),
        "chat " .. (settings.p.proximityChat and "on" or "off"))
end

function SoundAlerter:BuildProximityOptions()
    local Page = SoundAlerter.Page
    local spec = Page.Spec({
        title = "Proximity Alerts",
        icon = "Interface\\Icons\\Ability_Tracking",
        blurb = "Detects hostile players nearby, useful for spotting ganks and stealthed Rogues and Druids as soon as they act. Voice alerts are set on the Voice Alerts page.",
        get = view,
        set = write,
        defaults = function()
            return { p = dbDefaults.profile, t = dbDefaults.profile.proximityToasts }
        end,
        summary = summary,
        preview = ProximityPreview,
        tabs = {
            { key = "detection", label = "Detection", groups = { "Where it works", "Detection", "Identification", "Stealth" } },
            { key = "alerts", label = "Alerts", groups = { "How it alerts", "Enemy awareness", "Quiet rules" } },
            { key = "toasts", label = "Toasts", groups = { "Toast look", "Toast position", "Clicks" } },
            { key = "sharing", label = "Sharing", groups = { "Party sharing", "Global sightings" } },
        },
        rows = {
            Page.Toggle("p.proximityWorld", "World PvP", "Enable proximity alerts in open world PvP zones.", false, "Where it works"),
            Page.Toggle("p.proximityBattleground", "Battlegrounds", "Enable proximity alerts in battlegrounds (useful for detecting flag carriers and node defenders).", false, "Where it works"),
            Page.Toggle("p.proximityArena", "Arena", "Enable proximity alerts in arenas (less useful due to small arena size).", false, "Where it works"),
            Page.Toggle("p.proximityChat", "Send chat messages", "Announce proximity detections in chat (useful for alerting teammates).", false, "How it alerts"),
            Page.Playable(Page.Toggle("t.enabled", "Show toast notifications", "Show visual pop-up toasts when enemies are detected nearby. The toast options below apply when this is on. Play shows a test toast with the current settings.", false, "How it alerts"), testToast),
            Page.Toggle("p.proximitySanctuary", "Sanctuary", "Enable proximity alerts in sanctuary zones (e.g. Moonglade) where PvP-flagged enemies can still attack you despite guards.", true, "Where it works"),
            Page.Stepper(Page.Select("p.proximityCooldown", "Same enemy alerts again after", "How long the same player stays quiet after a proximity alert, up to 60 minutes. Other enemies still alert at once, and Hit List alerts keep their own timing. Starts over after a reload or login.", cooldownOptions("proximityCooldown", COOLDOWNS), true, "Detection")),
            Page.Select("p.proximityMaxBand", "Alert only within", "Only alert for enemies inside this band. Enemies are rechecked every second so they alert when they come in.", BANDS, true, "Detection"),
            Page.Toggle("p.proximityAlertRiders", "Alert for enemies on flight paths", "Off: enemies flying over on a gryphon or wyvern stay silent until they land, then alert as usual. On: they alert like anyone else. They are never counted in global sightings while they fly.", false, "Detection"),
            Page.Toggle("p.overrideNameplateRange", "Increase nameplate distance", "Overrides your client's nameplate render distance to extend proximity detection range. Affects all nameplates (allies, NPCs, everything), not just enemies.", true, "Detection"),
            Page.When("p.overrideNameplateRange", Page.Range("p.nameplateRange", "Nameplate distance", "Distance to render nameplates. About 100 yards is the practical ceiling: the client has no data on units beyond the server's own tracking range.", 20, 100, 5, true, "Detection", " yd")),
            Page.Toggle("p.proximityAllyVision", "Alert on enemies your group targets", "Also alert for enemies your group targets, even beyond your nameplate range. Shown as Spotted, no distance. Still being tested: use Debug Mode and /sa probe.", true, "Detection"),
            Page.Toggle("p.stealthAnyEnemy", "Stealth from any enemy in range", "Stealth, Prowl, Vanish, Shadowmeld and Invisibility alert for every enemy nameplate near you, even when Who triggers alerts is set to Target & focus. Other spell alerts still follow that setting. In battlegrounds and arenas this also decides whether enemy nameplates carry the stealth voices.", false, "Stealth"),
            Page.Playable(Page.Toggle("p.stealthOnSight", "Alert for stealthed enemies already in view", "By default you hear one alert when an enemy goes stealth. Turn this on to also hear one when an enemy comes into view already stealthed.", false, "Stealth"), voicePlayer("stealth.mp3")),
            Page.Playable(Page.Toggle("p.stealthKeepWatch", "Keep watch on a stealthed enemy closing in", "While you can see a stealthed enemy, alert again each time it gets closer. Includes the alert for stealthed enemies already in view. Nameplates need Stealth from any enemy in range, or All enemies in range under Who triggers alerts.", false, "Stealth"), voicePlayer("stealth.mp3")),
            Page.When("p.stealthKeepWatch", Page.Select("p.stealthWatchBand", "Keep watch within", "Only keep watch while the stealthed enemy is inside this band.", BANDS, false, "Stealth")),
            Page.When("p.stealthKeepWatch", Page.Range("p.stealthWatchGap", "Time between alerts", "Shortest time between repeat alerts for the same enemy.", 2, 30, 1, false, "Stealth", " s")),
            Page.Visible(SA_Messaging.Supported, Page.Toggle("p.shareAlertsSend", "Share alerts with your group", "Tell group members who run SoundAlerter when you spot a stealthed or watched enemy, or a new enemy nearby. Off by default.", false, "Party sharing")),
            Page.Visible(SA_Messaging.Supported, Page.Playable(Page.Toggle("p.shareAlertsReceive", "Hear alerts from your group", "Alert you for enemies your group members report, with a soft two-note tone instead of the class voice so you can tell them from your own sightings. Watched players only alert when they are on your own Hit List. Your own alert switches, zones and quiet rules still apply, and the distance limit treats them like enemies your group targets. Off by default.", false, "Party sharing"), voicePlayer("sharedintel.mp3"))),
            Page.Visible(SA_Messaging.Supported, Page.Toggle("p.globalSightings", "Global sightings", "Share the enemy players you see in the open world with every SoundAlerter user of your faction on your realm, and collect theirs. Shares your spot, rounded to a tenth of a map square (within a few yards). Also shares which alert spells you saw and in which zone type, without counts, for the Global tab under Statistics. No sounds or toasts. On by default. Turn it off to stop sharing and collecting.", false, "Global sightings")),
            Page.When("p.globalSightings", Page.Select("p.globalQuality", "World map detail", "How much the world map overlay draws. Low redraws every 3 s, shows at most 50 enemies, fades in steps and hides markers while you zoom or pan. Normal redraws every second with up to 150 enemies. High shows every enemy, pulses fresh sightings and adds detail to tooltips and zone badges.", GLOBAL_QUALITIES, true, "Global sightings")),
            Page.When("p.globalSightings", Page.Select("p.globalLifetime", "Icon lifetime", "How long an enemy stays on your world map, minimap and in the Enemy Finder after the last report. Every new report starts the time again. Markers are full strength for the first 2 minutes, then fade until the time runs out. Only changes what you see, not what you share.", GLOBAL_LIFETIMES, false, "Global sightings")),
            Page.When("p.globalSightings", Page.Select("p.globalPanelZone", "Zone panel", "The stats card on the world map when you are zoomed into a zone: enemies in the last 5 minutes, nearest, watchers, class mix and the groups seen. Strip is a slim bar that opens while you hover it (click its title to keep it open), Always open keeps the card out, Off hides it.", PANEL_MODES, false, "Global sightings")),
            Page.When("p.globalSightings", Page.Select("p.globalPanelWorld", "World panel", "The same card when the map is zoomed out to a continent or the world: total enemies and trend, zones reporting, watchers, class mix and the busiest zones. Hover a zone row to highlight its ring on the map.", PANEL_MODES, false, "Global sightings")),
            Page.When("p.globalSightings", Page.Toggle("p.globalMapMarkers", "Show enemies on the world map", "Class-coloured markers on the world map for every shared sighting in the zone you view, and class rings per zone when zoomed out to a continent. The zone and world panels work without them. Off by default.", false, "Global sightings")),
            Page.When("p.globalSightings", Page.Toggle("p.globalMinimap", "Show on the minimap", "Class-coloured dots on the minimap for shared sightings around you. Enemies just outside the minimap show as smaller, fainter dots on its edge, pointing the way. Hover a dot for details. Off by default.", false, "Global sightings")),
            Page.When("p.proximityChat", Page.Block("Chat channels and text", function() return SA_VoiceModel.AreaSummary(SoundAlerter.db1.profile, "proximity") end, false, "How it alerts")),
            Page.When("p.proximityChat", Page.Action("Open chat settings", "Pick channels for proximity lines and edit their text.", function() SA_Actions.OpenChatSettings("proximity") end, false, "How it alerts")),
            Page.When("t.enabled", Page.Playable(Page.Toggle("t.voice", "Speak with toasts", "Plays the class name and \"detected\" with each toast. Turn it off to keep the toasts silent; the toasts still show. Play speaks the sample even during quiet times such as a flight path.", false, "How it alerts"), speakSample)),
            Page.When("t.enabled", Page.Range("t.displayDuration", "Display duration", "How long the toast remains visible on screen.", 2, 8, 0.5, true, "How it alerts", " s")),
            Page.When("t.enabled", Page.Range("t.maxConcurrent", "Max concurrent toasts", "Maximum number of toasts to show at once (older toasts fade out early if the limit is exceeded).", 1, 5, 1, true, "How it alerts")),
            Page.When("t.enabled", Page.Select("t.toastStyle", "Toast style", "Intel card shows level, distance with a meter and group size. Threat card shows how worried to be and why: stealth classes, how close, and group size. Narrow stripe is a thin band with the name and a short line; Stripe, slides in glides in from the left and out to the right. A style change made in combat applies when combat ends.", TOAST_STYLES, false, "Toast look")),
            Page.When("t.enabled", Page.Toggle("t.showPlayerName", "Show player name", "Display the enemy player's name in the toast.", true, "Toast look")),
            Page.When("t.enabled", Page.Toggle("t.showAuraIcons", "Show buff and debuff icons", "Display up to 3 active buff or debuff icons on the toast (defensive cooldowns, mount, existing debuffs).", true, "Toast look")),
            Page.When("t.enabled", Page.Visible(SA_Secret.Supported, Page.Toggle("t.showLatestSpell", "Enemy's latest spell", "Shows the icon and name of the last spell that enemy cast while the toast is up.", false, "Toast look"))),
            Page.When("t.enabled", Page.Toggle("t.useClassColors", "Use class colors", "Color the toast background by enemy class (red for Warrior, purple for Warlock).", true, "Toast look")),
            Page.When("t.enabled", Page.Toggle("t.rainbowBorder", "Rainbow border animation", "Smooth, slow rainbow color transitions on the toast border.", true, "Toast look")),
            Page.When("t.enabled", Page.Range("t.positionX", "Horizontal position", "0 is the center of the screen, negative is left, positive is right.", -500, 500, 10, true, "Toast position")),
            Page.When("t.enabled", Page.Range("t.positionY", "Vertical position", "0 is the center, negative is down from the top, positive is up from the bottom.", -500, 500, 10, true, "Toast position")),
            Page.Action("Open the Hit List", "Watched players and guilds, and the global wanted list your faction votes on, have their own page under Alerts.", function() SA_Actions.OpenPage("HitList") end, false, "Enemy awareness"),
            Page.Playable(Page.Toggle("p.enemyTargetsYou", "Enemy targets you", "Alert when a nearby enemy starts targeting you.", true, "Enemy awareness"), voicePlayer("targetingyou.mp3")),
            Page.When("p.enemyTargetsYou", Page.Stepper(Page.Select("p.enemyTargetsYouCooldown", "Targeting alerts again after", "How long the same enemy stays quiet after a targeting alert, up to 60 minutes. Other enemies still alert at once.", cooldownOptions("enemyTargetsYouCooldown", TARGETING_COOLDOWNS), true, "Enemy awareness"))),
            Page.Playable(Page.Toggle("p.enemyCastingAtYou", "Enemy casts while targeting you", "Alert when an enemy targeting you starts a cast or uses an instant.", true, "Enemy awareness"), voicePlayer("castingonyou.mp3")),
            Page.Toggle("p.quietOnTaxi", "Silent on flight paths", "Stay silent while on a flight path.", true, "Quiet rules"),
            Page.Toggle("p.quietWhenDead", "Silent while dead", "Stay silent while dead.", true, "Quiet rules"),
            Page.Toggle("p.quietOutsidePvPFlag", "Silent when not PvP flagged", "Stay silent while not PvP flagged.", true, "Quiet rules"),
            Page.Range("p.snoozeMinutes", "Snooze length", "Default length of /sa snooze.", 1, 60, 1, true, "Quiet rules", " min"),
            Page.Action("Snooze now", "Silence these alerts for a while.", function() SoundAlerter:Snooze() end, true, "Quiet rules"),
            Page.Action("Cancel snooze", "End the snooze early.", function() SoundAlerter:Unsnooze() end, true, "Quiet rules"),
            Page.Toggle("p.scoreboardClassFallback", "Use battleground scoreboard for class", "In battlegrounds, read a hidden class from the scoreboard.", true, "Identification"),
            Page.Toggle("p.showTotemPlates", "Show totem nameplates", "Show totems as nameplates. Your game settings are restored when off.", true, "Identification"),
            Page.When("t.enabled", Page.Toggle("t.clickEnabled", "Enable click interaction", "Allow clicking toast notifications to interact with enemies (world PvP only). Enable this to unlock the click options.", true, "Clicks")),
            Page.When("t.clickEnabled", Page.Toggle("t.enableClickToTarget", "Left-click: target enemy", "Left-click on a toast to target the detected enemy player.", true, "Clicks")),
            Page.When("t.clickEnabled", Page.Toggle("t.enableFocusTarget", "Shift+click: set focus target", "Hold Shift and click a toast to target the enemy and set it as your focus (useful for tracking stealthers).", true, "Clicks")),
        },
    })
    local options = Page.Options(spec, "Proximity Alerts", "Interface\\Icons\\Ability_Tracking", "Detect enemy stealthed players nearby and get voice alerts. Perfect for spotting Rogues and Druids in stealth.", 2.5)
    return Page.Guard(options, "Proximity Alerts", "ProximityToasts", toasts)
end
