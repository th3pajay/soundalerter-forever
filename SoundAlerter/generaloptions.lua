local SoundAlerter = SoundAlerter

local VOLUME_CVARS = { "Sound_MasterVolume", "Sound_AmbienceVolume", "Sound_SFXVolume", "Sound_MusicVolume" }

local function profile()
    return SoundAlerter.db1 and SoundAlerter.db1.profile
end

local function tracking()
    return SoundAlerter.MinimapTracking
end

local function view()
    local current = profile()
    if not current then return nil end
    local active = tracking()
    local volume = GetCVar and tonumber(GetCVar("Sound_MasterVolume")) or nil
    return { p = current, m = active and active:GetSettings(), sound = { master = volume } }
end

local function write(key, value)
    local current = profile()
    if not current then return end
    local core = SoundAlerter.Core
    local scope, name = key:match("^(%a+)%.(.+)$")
    if scope == "p" and name == "exportbox" then
        current.exportbox = value
    elseif scope == "p" then
        core:SetSetting(name, value)
    elseif scope == "m" then
        local active = tracking()
        if active then active:SetSetting(name, value) end
    elseif scope == "sound" and name == "master" then
        SetCVar("Sound_MasterVolume", tostring(value))
    end
end

local function addonSoundsOnly()
    SetCVar("Sound_AmbienceVolume", "0")
    SetCVar("Sound_SFXVolume", "0")
    SetCVar("Sound_MusicVolume", "0")
    SoundAlerter:Print("Addons will only be heard by your client. To undo this, use Reset volume options.")
end

local function resetVolume()
    for _, name in ipairs(VOLUME_CVARS) do SetCVar(name, "1") end
    SoundAlerter:Print("Sound options reset.")
end

local function exportAlerts()
    local current = profile()
    if current then current.exportbox = SA_CustomExport.Encode(current.custom) end
end

local function importAlerts()
    local current = profile()
    if not current then return end
    local parsed, message = SA_CustomExport.Decode(current.exportbox)
    if not parsed then
        SoundAlerter:Print(message)
        return false
    end
    current.custom = parsed
    if SoundAlerter.InvalidateTrackedAuraIDs then SoundAlerter:InvalidateTrackedAuraIDs() end
    local display = SoundAlerter.CustomAlerts
    if display and display.Rebuild then display:Rebuild() end
    local registry = LibStub("AceConfigRegistry-3.0", true)
    if registry then registry:NotifyChange("SoundAlerter") end
end

local function summary(settings)
    local Page = SoundAlerter.Page
    local volume = settings.sound.master
    local text = Page.Summary(settings,
        settings.p.all and "alerts in every zone" or "alerts in the zones you picked",
        volume and ("volume " .. math.floor(volume * 100 + 0.5) .. "%") or nil,
        settings.m and ("minimap tracking " .. (settings.m.enabled and "on" or "off")) or nil)
    if SoundAlerter.BlizzardAudioAlertsEnabled and SoundAlerter:BlizzardAudioAlertsEnabled() then
        text = text .. "\n|cffFF6600The game's own combat audio alerts are on, so spoken alerts may play twice.|r"
    end
    if SA_Secret.Supported() then
        text = text .. "\n" .. SA_Secret.StatusText()
    end
    return text
end

function SoundAlerter:BuildGeneralOptions()
    local Page = SoundAlerter.Page
    local import = Page.Action("Import custom sound alerts", "Replace your custom sound alerts with the export text below. This removes your current ones.", importAlerts, true, "Import and export")
    import.confirm = "Click again to confirm"
    local spec = Page.Spec({
        title = "General",
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        blurb = "Where alerts play, the volume and the minimap tracking.",
        master = false,
        get = view,
        set = write,
        defaults = function()
            return { p = dbDefaults.profile, m = dbDefaults.profile.minimapTracking }
        end,
        summary = summary,
        rows = {
            Page.Toggle("p.all", "Alert in every zone", "Overrides the zones picked on the Quick Start page. Off: alerts play only in those zones.", false, "Zones"),
            Page.Range("sound.master", "Master volume", "Sets the game's master volume so sound alerts can be louder or softer.", 0, 1, 0.1, false, "Volume"),
            Page.Action("Addon sounds only", "Sets the other game sounds to minimum so you only hear the addon.", addonSoundsOnly, false, "Volume"),
            Page.Action("Reset volume options", "Resets the game's sound volumes to full.", resetVolume, false, "Volume"),
            Page.Toggle("m.enabled", "Track target and focus on the minimap", "Keeps target and focus on the minimap after every loading screen.", false, "Minimap tracking"),
            Page.When("m.enabled", Page.Toggle("m.target", "Track target", "", true, "Minimap tracking")),
            Page.When("m.enabled", Page.Toggle("m.focus", "Track focus", "", true, "Minimap tracking")),
            Page.Visible(SA_Secret.Supported, Page.Toggle("p.hiddenSpells", "Show hidden enemy spells", "Draws the real name and icon of casts the client hides, in the cast feed, toasts and aura display. /sa secrets shows the state.", false, "Hidden spells")),
            Page.Toggle("p.welcomeLine", "Show the login line", "One chat line at login with the version and /sa. After an update you still get a short summary once, even with this off.", false, "Updates"),
            Page.Toggle("p.updateNotice", "Tell me when a newer version is out", "Prints one chat line when another SoundAlerter user's copy proves a newer release exists. Your copy also shares that it knows of a release with your guild, group and, if Global sightings is on, its channel. Turning this off stops both.", false, "Updates"),
            Page.Toggle("p.flatWindow", "Dark flat options window", "Restyle the options window in the same dark flat look as the pages. A change shows the next time you open the window.", true, "Window"),
            Page.Toggle("p.menuAnimations", "Animate the options window", "Page slide-in, hover tint, switch glide, change flash, press feedback and the Hall of Fame grove. Off shows everything instantly.", true, "Window"),
            Page.When("p.debugmode", Page.Toggle("p.spelldebug", "Spell ID output debugging", "Print the spell ID of every spell the addon sees. Needs Debug Mode, set in Developer tools.", true, "Debug")),
            Page.When("p.debugmode", import),
            Page.When("p.debugmode", Page.Action("Export custom sound alerts", "Write your custom sound alerts into the export text below.", exportAlerts, true, "Import and export")),
            Page.When("p.debugmode", Page.Text("p.exportbox", "Export text", "Copy this to share your custom sound alerts, or paste an export here before importing.", true, "Import and export", 4)),
        },
    })
    return Page.Options(spec, "General", "Interface\\Icons\\INV_Misc_Gear_01", "General Options", 1)
end
