local SoundAlerter = SoundAlerter
local Model = SA_TrackerModel
local GetSpellInfo = SA_COMPAT.GetSpellInfo

local MAX_ICONS = 20
local MAX_SPELL_ID = 2147483647
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local PREVIEW_MAX_SIZE = 40
local PREVIEW_LINES = 5

local CLASS_COLORS = {
    Druid = "FF7D0A", Hunter = "ABD473", Mage = "69CCF0", Paladin = "F58CBA", Priest = "FFFFFF",
    Rogue = "FFF569", Shaman = "0070DE", Warlock = "9482C9", Warrior = "C79C6E", Other = "7C8596",
}
local UNIT_OPTIONS = { { "player", "Player (self)" }, { "target", "Target" } }
local AURA_OPTIONS = { { "HELPFUL", "Buff" }, { "HARMFUL", "Debuff" } }
local PLATE_FALLBACKS = { { "screen", "Use the screen spot" }, { "hide", "Hide" } }
local ANIM_QUALITIES = { { "off", "Off" }, { "low", "Low" }, { "normal", "Normal" }, { "high", "High" } }
local SKULL_ARTS = { { "skull", "Raid skull" }, { "tomb", "Gravestone" }, { "drop", "Blood drop" } }
local SKULL_PREVIEW_SIZE = 22
local PREVIEW_WIDTH = 260
local PREVIEW_LINE_ROWS = 2

local addForm = { spellID = "", unit = "player", auraType = "HELPFUL" }
local selectedIndex = nil
local undoSnapshot = nil
local lastPreset = nil
local classLookup = nil
local flat = {}

local function tracker()
    return SoundAlerter.SpellTracker
end

local function profileSettings()
    return SoundAlerter.db1.profile.spellTracker or {}
end

local function icons()
    return profileSettings().icons or {}
end

local function lookup()
    if not classLookup then
        classLookup = Model.BuildLookup(SoundAlerter.spellList or SoundAlerterSpells, SoundAlerterSpellMeta)
    end
    return classLookup
end

local function classOfSpell(spellID)
    local _, token = UnitClass("player")
    return Model.ClassOf(spellID, lookup(), token)
end

local function spellIcon(spellID)
    return select(3, GetSpellInfo(spellID)) or UNKNOWN_ICON
end

local function spellName(spellID)
    return GetSpellInfo(spellID) or "Unknown"
end

local function setIcon(index, key, value)
    if tracker() then tracker():SetIconSetting(index, key, value) end
end

local function clearUndo()
    undoSnapshot = nil
    lastPreset = nil
end

local function orderedIndices()
    local list = icons()
    local groups = Model.Groups(list, classOfSpell)
    local ordered = {}
    for _, class in ipairs(Model.CLASS_ORDER) do
        for _, index in ipairs(groups[class]) do
            ordered[#ordered + 1] = { index = index, class = class }
        end
    end
    return ordered
end

local function view()
    local active = tracker()
    if not active then return nil end
    local list = icons()
    local ordered = orderedIndices()
    flat = {}

    local slots = {}
    local enabledCount = 0
    for slot = 1, MAX_ICONS do
        local entry = ordered[slot]
        local config = entry and list[entry.index]
        flat[slot] = entry and entry.index or nil
        local data = { present = config ~= nil, enabled = false, label = "", selected = false }
        if config then
            data.enabled = config.enabled and true or false
            data.selected = entry.index == selectedIndex
            data.label = "|cff" .. CLASS_COLORS[entry.class] .. entry.class .. "|r  |T" .. spellIcon(config.spellID) .. ":16|t " .. spellName(config.spellID) .. "  |cff8a93a3ID " .. config.spellID .. "|r"
            if data.enabled then enabledCount = enabledCount + 1 end
        end
        slots["slot" .. slot] = data
    end

    if not (selectedIndex and list[selectedIndex]) then
        selectedIndex = ordered[1] and ordered[1].index or nil
        for slot = 1, MAX_ICONS do
            if flat[slot] == selectedIndex and selectedIndex then slots["slot" .. slot].selected = true end
        end
    end
    local config = selectedIndex and list[selectedIndex]
    local selected = { valid = config ~= nil }
    if config then
        for _, key in ipairs({ "unit", "auraType", "size", "cooldownTextSize", "auraDuration", "trackCooldown", "showWhenInactive", "onPlate", "lethalSkull" }) do
            selected[key] = config[key]
        end
        selected.spellID = config.spellID
        selected.config = config
    end

    return {
        g = active:GetSettings(),
        slots = slots,
        sel = selected,
        add = addForm,
        undo = { available = undoSnapshot ~= nil },
        cdm = { use = SA_CooldownView.Use() == true, available = SA_CooldownView.Available() },
        count = #list,
        enabledCount = enabledCount,
    }
end

local function findSpell(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    local id = tonumber(text:match("^#?(%d+)$") or text:match("%((%d+)%)$"))
    if id then
        if id < 1 or id > MAX_SPELL_ID then return nil end
        local name = GetSpellInfo(id)
        return name and id, name
    end
    if text == "" then return nil end
    local name, _, _, _, _, _, known = GetSpellInfo(text)
    if name and known then return known, name end
    local found, building = SoundAlerter:FindSpellByName(text)
    if not found then return nil, nil, building end
    return found, GetSpellInfo(found) or text
end

local function spellText(id, name)
    return name .. " (" .. id .. ")"
end

local function linkSpell(_, kind, id)
    local name = kind == "spell" and GetSpellInfo(id)
    return name and spellText(id, name) or nil
end

local function linkIgnore(text, kind, id, label)
    if kind ~= "spell" and kind ~= "item" then return nil end
    local name = kind == "spell" and GetSpellInfo(id) or label
    if not name or name:find(",", 1, true) then name = tostring(id) end
    text = text:gsub("[%s,]+$", "")
    return text == "" and name or text .. ", " .. name
end

local function trackedIndex(id, name)
    for index, config in ipairs(icons()) do
        if config.unit == addForm.unit and config.auraType == addForm.auraType and (config.spellID == id or GetSpellInfo(config.spellID) == name) then return index end
    end
end

local function write(key, value)
    local active = tracker()
    if not active then return end
    local scope, name = key:match("^(%a+)%.(.+)$")
    if scope == "g" then
        active:SetSetting(name, value)
    elseif scope == "slots" then
        local slot, field = name:match("^slot(%d+)%.(.+)$")
        local index = slot and flat[tonumber(slot)]
        if index then setIcon(index, field, value) end
    elseif scope == "sel" then
        if selectedIndex then setIcon(selectedIndex, name, value) end
    elseif scope == "add" then
        if name == "spellID" then
            local id, found = findSpell(value)
            if id then value = spellText(id, found) end
        end
        addForm[name] = value
    elseif scope == "cdm" and name == "use" then
        SoundAlerter:SetCooldownViewUse(value and true or false)
    end
end

local function deleteSpell()
    local config = selectedIndex and icons()[selectedIndex]
    if not config or not tracker() then return end
    local name = spellName(config.spellID)
    tracker():RemoveTrackedSpell(selectedIndex)
    selectedIndex = nil
    clearUndo()
    SoundAlerter:Print("|cffff0000Removed " .. name .. " from tracker.|r")
end

local function tryAddSpell()
    local spellID, name, building = findSpell(addForm.spellID)
    if not spellID then
        if building then
            SoundAlerter:Print("The spell list is still being built. Try again in a moment, or enter the spell ID.")
        else
            SoundAlerter:Print("|cffff0000No spell found. Check the name, or enter the spell ID.|r")
        end
        return false
    end
    if not tracker() then return false end
    local existing = trackedIndex(spellID, name)
    if existing then
        SoundAlerter:Print(name .. " is already tracked. It is selected in the list.")
        selectedIndex = existing
        return false
    end
    if tracker():AddTrackedSpell(spellID, addForm.unit, addForm.auraType) then
        SoundAlerter:Print("|cff00ff00Added " .. spellText(spellID, name) .. " to tracker.|r")
        addForm.spellID = ""
        selectedIndex = #icons()
        clearUndo()
    end
end

local function addSuggested(suggestion)
    if not tracker() or Model.IsTracked(icons(), suggestion.spellID, suggestion.unit, suggestion.auraType) then return end
    if tracker():AddTrackedSpell(suggestion.spellID, suggestion.unit, suggestion.auraType) then
        SoundAlerter:Print("|cff00ff00Added " .. spellName(suggestion.spellID) .. " to tracker.|r")
        selectedIndex = #icons()
        clearUndo()
    end
end

local function applyPreset(preset)
    undoSnapshot = Model.Snapshot(icons())
    lastPreset = preset.name
    Model.ApplyPreset(icons(), preset.id, setIcon)
    SoundAlerter:Print("Preset applied: " .. preset.name)
end

local function undoPreset()
    if not undoSnapshot then return end
    Model.Restore(icons(), undoSnapshot, setIcon)
    clearUndo()
    SoundAlerter:Print("Preset undone")
end

local TRACKER_TABS = {
    { key = "spells", label = "Spells", groups = { "Tracked spells", "Selected spell", "Add a spell", "Presets" } },
    { key = "display", label = "Look", groups = { "Look" } },
    { key = "nameplate", label = "Nameplate", groups = { "Target nameplate" } },
    { key = "combat", label = "Combat data", groups = { "Combat data" } },
    { key = "limits", label = "What works", groups = { "What works" } },
}

local TrackerPreview = { height = 290 }

function TrackerPreview.build(stage)
    local state = { stage = stage, lines = {} }
    state.icon = stage:CreateTexture(nil, "ARTWORK")
    state.icon:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    state.note = stage:CreateFontString(nil, "OVERLAY")
    state.note:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    state.note:SetTextColor(0.588, 0.627, 0.698)
    state.note:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    state.note:SetWidth(PREVIEW_WIDTH)
    for index = 1, PREVIEW_LINES do
        local line = stage:CreateFontString(nil, "OVERLAY")
        line:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
        if index == 1 then
            line:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -(PREVIEW_MAX_SIZE + 8))
        else
            line:SetPoint("TOPLEFT", state.lines[index - 1], "BOTTOMLEFT", 0, -5)
        end
        line:SetWidth(PREVIEW_WIDTH)
        line:SetJustifyH("LEFT")
        line:SetMaxLines(PREVIEW_LINE_ROWS)
        state.lines[index] = line
    end
    state.skull = stage:CreateTexture(nil, "OVERLAY")
    state.skull:SetPoint("TOPRIGHT", state.icon, "TOPRIGHT", -1, -1)
    state.skullTitle = stage:CreateFontString(nil, "OVERLAY")
    state.skullTitle:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    state.skullTitle:SetTextColor(0.588, 0.627, 0.698)
    state.skullTitle:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", 0, SKULL_PREVIEW_SIZE + 26)
    state.skullTitle:SetText("Lethal skull")
    state.arts = {}
    local column = PREVIEW_WIDTH / #SKULL_ARTS
    for index, art in ipairs(SKULL_ARTS) do
        local mark = stage:CreateTexture(nil, "ARTWORK")
        mark:SetSize(SKULL_PREVIEW_SIZE, SKULL_PREVIEW_SIZE)
        mark:SetTexture(SA_TrackerLethal.ART[art[1]])
        mark:SetPoint("BOTTOM", stage, "BOTTOMLEFT", column * (index - 0.5), 16)
        local label = stage:CreateFontString(nil, "OVERLAY")
        label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "")
        label:SetPoint("TOP", mark, "BOTTOM", 0, -3)
        label:SetWidth(column - 4)
        label:SetMaxLines(1)
        label:SetText(art[2])
        state.arts[index] = { key = art[1], mark = mark, label = label }
    end
    return state
end

function TrackerPreview.update(state, settings)
    if not state then return end
    local sel, g = settings.sel, settings.g
    local chosen = SA_TrackerLethal.ART[g.skullArt] and g.skullArt or "skull"
    for _, art in ipairs(state.arts) do
        local active = art.key == chosen
        art.mark:SetAlpha(active and 1 or 0.35)
        if active then
            art.label:SetTextColor(1, 0.82, 0)
        else
            art.label:SetTextColor(0.588, 0.627, 0.698)
        end
    end
    state.note:SetShown(not sel.valid)
    state.icon:SetShown(sel.valid)
    local size = math.min(sel.size or 48, PREVIEW_MAX_SIZE)
    local skullOn = sel.valid and sel.unit == "target" and sel.lethalSkull == true
    state.skull:SetShown(skullOn)
    if skullOn then
        local side = math.max(6, math.floor(size * (g.skullSize or 36) / 100 + 0.5))
        state.skull:SetSize(side, side)
        state.skull:SetTexture(SA_TrackerLethal.ART[chosen])
    end
    if not sel.valid then
        state.note:SetText("Click a tracked spell in the list to see how its icon looks while it is idle, active, expiring and on cooldown.")
        for index = 1, PREVIEW_LINES do state.lines[index]:SetText("") end
        return
    end
    state.icon:SetTexture(spellIcon(sel.spellID))
    state.icon:SetSize(size, size)
    local lines = Model.PreviewLines(sel.config, settings.g)
    for index = 1, PREVIEW_LINES do
        local line = lines[index]
        state.lines[index]:SetText(line and ("|cff" .. line.color .. line.label .. "|r  |cff8a93a3" .. line.detail .. "|r") or "")
    end
end

local function summary(settings)
    local Page = SoundAlerter.Page
    if settings.count == 0 then
        return "No tracked spells yet. Add one under Add a spell."
    end
    return Page.Summary(settings, settings.count .. " of " .. MAX_ICONS .. " tracked spells used",
        settings.enabledCount .. " shown", settings.g.locked and "icons locked" or "icons unlocked, drag to move")
end

function SoundAlerter:BuildSpellTrackerOptions()
    local Page = SoundAlerter.Page
    local rows = {}

    for slot = 1, MAX_ICONS do
        local name = "slot" .. slot
        local row = Page.Toggle("slots." .. name .. ".enabled", function(settings) return settings.slots[name].label end,
            "Track this spell. Off keeps its settings but hides the icon. Click the name to edit its details below.", false, "Tracked spells")
        Page.Visible(function(settings) return settings.slots[name].present end, row)
        Page.Selectable(row, function()
            selectedIndex = flat[slot]
        end, function(settings) return settings.slots[name].selected end)
        rows[#rows + 1] = row
    end


    for _, setting in ipairs({
        { "g.showTimerText", "Show aura duration numbers", "Display the aura duration countdown at the bottom of spell tracker icons.", false },
        { "g.showBorderTimer", "Depleting border timer", "Draw a coloured border around the icon that shrinks as the buff or debuff runs out. On your buffs it also shifts from green through amber to red as time runs low.", false },
        { "g.showCooldownText", "Show spell cooldown numbers", "Display the spell cooldown countdown (gold) at the top centre of icons. Only affects spells with Cooldown on. This tracks YOUR spell cooldowns, not enemy cooldowns.", false },
        { "g.showReadyText", "Show Ready! when the cooldown is finished", "Display green Ready! where the cooldown numbers were while the spell is off cooldown. Only affects spells with Cooldown on.", false },
        { "g.deleteWithoutConfirm", "Delete without confirmation", "Skip the confirmation step when you delete a tracked spell. Deleting is immediate and cannot be undone.", true },
    }) do
        rows[#rows + 1] = Page.Toggle(setting[1], setting[2], setting[3], setting[4], "Look")
    end
    rows[#rows + 1] = Page.Select("g.animQuality", "Animation quality", "Off turns every icon animation off. Low keeps the icon effects minimal and updates timers 10 times a second. Normal adds the full pop-in, colour shift, red tint and shine. High adds extra rings and shines and updates every frame.", ANIM_QUALITIES, true, "Look")

    rows[#rows + 1] = Page.Range("g.skullSize", "Lethal skull size", "Size of the lethal skull as a share of the icon. Turn the skull on per spell under Selected spell.", 10, 60, 1, false, "Look", "%")
    rows[#rows + 1] = Page.Select("g.skullArt", "Lethal skull look", "The mark shown when your damage over time will finish the target.", SKULL_ARTS, false, "Look")
    rows[#rows + 1] = Page.Toggle("g.skullPop", "Pulse the lethal skull", "The skull gives a short bounce every 1.6 seconds while it shows, so it catches your eye. Follows the Spell Tracker animation quality; off on Low.", false, "Look")
    rows[#rows + 1] = Page.Visible(function(settings) return settings.cdm.available end,
        Page.Toggle("cdm.use", "See debuffs land in combat", "Shows in combat when your debuffs land, run out or are removed, their stacks, and procs such as Clearcasting. Uses the game's Cooldown Manager, hides its icons and covers only spells it lists. Changes apply at your next reload or logout.", false, "Combat data"))
    rows[#rows + 1] = Page.Toggle("g.plateEnabled", "Show icons on the target's nameplate", "Spells tracked on your target sit in a row above its nameplate, the one ending soonest drawn larger in front. Choose per spell under Selected spell. Your own spells stay on screen.", false, "Target nameplate")
    local function plate(row) return Page.When("g.plateEnabled", row) end
    rows[#rows + 1] = plate(Page.Range("g.plateSize", "Icon size", "Size of the icons on the nameplate. The first icon is drawn 1.4 times larger.", 14, 40, 1, false, "Target nameplate", " px"))
    rows[#rows + 1] = plate(Page.Range("g.plateSpacing", "Spacing", "Gap between the icons on the nameplate.", 0, 10, 1, false, "Target nameplate", " px"))
    rows[#rows + 1] = plate(Page.Range("g.plateOffset", "Distance from the plate", "How far above the nameplate the row sits.", 0, 20, 1, false, "Target nameplate", " px"))
    rows[#rows + 1] = plate(Page.Toggle("g.plateFollowScale", "Follow the plate's scale", "Icons shrink and grow with the nameplate. Off keeps the same pixel size at any distance.", false, "Target nameplate"))
    rows[#rows + 1] = plate(Page.Toggle("g.plateShowIdle", "Show idle icons", "Keep faded icons on the nameplate for spells that are not up right now.", false, "Target nameplate"))
    rows[#rows + 1] = plate(Page.Range("g.plateMax", "Most icons at once", "Icons beyond this number are left out, the ones ending last first.", 1, 8, 1, false, "Target nameplate"))
    rows[#rows + 1] = plate(Page.Select("g.plateFallback", "When there is no plate", "The target's nameplate can be missing: too far, behind the camera, or a friendly plate inside an instance.", PLATE_FALLBACKS, false, "Target nameplate"))

    rows[#rows + 1] = Page.Linked(linkSpell, Page.Text("add.spellID", "Spell name or ID", "Type a name or ID, or shift-click a spell in your spellbook. Press Enter to check which spell it found.", false, "Add a spell"))
    rows[#rows + 1] = Page.Select("add.unit", "Track on", "Which unit to read this aura from. Only you and your target: focus, party members and arena enemies cannot be tracked.", UNIT_OPTIONS, false, "Add a spell")
    rows[#rows + 1] = Page.Select("add.auraType", "Aura type", "Whether to track a buff or a debuff.", AURA_OPTIONS, false, "Add a spell")
    rows[#rows + 1] = Page.Action("Add spell", "Add this spell to the tracker. It is listed under its class.", tryAddSpell, false, "Add a spell")
    for _, suggestion in ipairs(Model.SUGGESTED) do
        local row = Page.Action(suggestion.name, suggestion.note .. ".", function() addSuggested(suggestion) end, false, "Add a spell")
        rows[#rows + 1] = Page.Visible(function() return not Model.IsTracked(icons(), suggestion.spellID, suggestion.unit, suggestion.auraType) end, row)
    end

    local function editor(row)
        return Page.Visible(function(settings) return settings.sel.valid end, row)
    end
    rows[#rows + 1] = editor(Page.Select("sel.unit", "Track on", "Which unit to read this aura from. Only you and your target: focus, party members and arena enemies cannot be tracked.", UNIT_OPTIONS, false, "Selected spell"))
    rows[#rows + 1] = editor(Page.Select("sel.auraType", "Aura type", "Whether this tracks a buff or a debuff.", AURA_OPTIONS, false, "Selected spell"))
    rows[#rows + 1] = editor(Page.Toggle("sel.trackCooldown", "Track cooldown", "Show when this spell is ready to cast again. This is your own cooldown, not an enemy's.", false, "Selected spell"))
    rows[#rows + 1] = editor(Page.Toggle("sel.showWhenInactive", "Show when inactive", "Keep the icon on screen, faded, while the aura is not active.", false, "Selected spell"))
    rows[#rows + 1] = Page.Visible(function(settings) return settings.sel.valid and settings.sel.unit == "target" end,
        Page.Toggle("sel.onPlate", "Show on the target's nameplate", "Put this icon above your target's nameplate while Target nameplate is on. Off keeps it at its screen spot.", false, "Selected spell"))
    rows[#rows + 1] = Page.Visible(function(settings) return settings.sel.valid and settings.sel.unit == "target" end,
        Page.Toggle("sel.lethalSkull", "Lethal skull", "A small skull in the icon's top right corner when your running bleeds and damage over time on the target will finish it. The game compares the damage with the target's health, so it also works when health is hidden. The damage per second is learned from the damage meter after each fight.", false, "Selected spell"))
    rows[#rows + 1] = editor(Page.Range("sel.size", "Icon size", "Size of the spell tracker icon in pixels.", 24, 80, 4, false, "Selected spell", " px"))
    rows[#rows + 1] = editor(Page.Range("sel.cooldownTextSize", "Cooldown text size", "Font size for the cooldown countdown text. Only visible when Cooldown is on.", 8, 32, 1, false, "Selected spell", " px"))
    rows[#rows + 1] = editor(Page.Range("sel.auraDuration", "Aura duration in combat", "Used for the in-combat aura spiral and number when the game hides the aura. 0 means automatic: the duration is learned the last time the aura was visible out of combat. Set a value for spells that can only be used in combat.", 0, 180, 0.5, false, "Selected spell", " s"))
    local delete = editor(Page.Danger(Page.Action("Delete spell", "Remove the selected spell from the tracker.", deleteSpell, false, "Selected spell")))
    delete.confirm = function(settings)
        if settings.g.deleteWithoutConfirm then return nil end
        return "Click again to delete"
    end
    rows[#rows + 1] = delete

    for _, preset in ipairs(Model.PRESETS) do
        local row = Page.Action(preset.name, preset.note .. ". You can undo it once.", function() applyPreset(preset) end, true, "Presets")
        row.confirm = "Click again to apply"
        rows[#rows + 1] = Page.Visible(function(settings) return settings.count > 0 end, row)
    end
    rows[#rows + 1] = Page.When("undo.available", Page.Action(function() return lastPreset and ("Undo " .. lastPreset) or "Undo" end, "Restore Enabled and Cooldown from before the last preset.", undoPreset, true, "Presets"))

    rows[#rows + 1] = Page.Block("Works", function() return "Buffs and debuffs on you and on your target, found by the spell IDs you add. Out of combat each icon shows and hides with its aura and shows the exact time left. When the game hides an aura's timing, the icon still shows and the game draws the spiral itself. In combat, once the game stops reporting your target's auras, a debuff starts when you cast it and runs its full length, openers cast just before combat such as Pounce or Rake included: the length last seen out of combat, or the one set under Aura duration in combat. A debuff already showing when combat starts keeps the time it showed. Your own spell cooldowns, in combat too. With See debuffs land in combat on, the landing, fading, early removal and stacks of your own spells and procs that the game's Cooldown Manager lists." end, false, "What works")
    rows[#rows + 1] = Page.Block("Does not work", function() return "Focus, party members, raid members, arena enemies and every nameplate but your target's. Enemy cooldowns and enemy casts: the game hides which spell an enemy uses (Notices, Enemy casts shows hard casts as they happen). In combat without the Cooldown Manager: whether your debuff landed, missed, was dispelled or was refreshed by someone else; its timer just runs out. Debuffs other players put on your target in combat do not show; one already showing when combat starts stays until its time runs out, even if it ends sooner. When the game hides your own aura changes in combat, a buff of yours that ends early, eaten or dispelled, keeps its timer unless the Cooldown Manager lists it." end, false, "What works")
    rows[#rows + 1] = Page.Block("Not yet tested in game", function() return "Enemy players' auras in battlegrounds, arenas and duels, where the game hides more than in the open world. Until that is checked, treat target icons there as unconfirmed." end, false, "What works")

    local groupOrder = { "Tracked spells", "Selected spell", "Look", "Combat data", "Target nameplate", "Add a spell", "Presets", "What works" }
    local sorted = {}
    for _, group in ipairs(groupOrder) do
        for _, row in ipairs(rows) do
            if row.group == group then sorted[#sorted + 1] = row end
        end
    end
    rows = sorted

    local spec = Page.Spec({
        title = "Spell Tracker",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_02",
        blurb = "Your buffs, debuffs and cooldowns with countdown timers.",
        about = "Track buffs and debuffs on you and your target, and your own cooldowns, with countdown timers. Click a tracked spell to edit it. What works lists exactly what the game lets it see.",
        master = false,
        get = view,
        set = write,
        defaults = function() return { g = dbDefaults.profile.spellTracker } end,
        summary = summary,
        preview = TrackerPreview,
        accent = "Add a spell",
        tabs = TRACKER_TABS,
        lock = {
            key = "g.locked",
            hint = "Unlocked: drag any icon. Icons on the target's nameplate stay put.",
            screen = function()
                local active = tracker()
                return active and active.screen
            end,
        },
        rows = rows,
    })
    local options = Page.Options(spec, "Spell Tracker", "Interface\\Icons\\INV_Misc_PocketWatch_02", "Track important buffs and debuffs with cooldown overlays and countdown timers.", 2.87)
    return Page.Guard(options, "Spell Tracker", "SpellTracker", tracker)
end

local PULSE_ICON = "Interface\\Icons\\Spell_Nature_TimeStop"
local PULSE_SAMPLE = 1850
local PULSE_PREVIEW_SIZE = 72
local PULSE_REPLAY = 0.5
local PULSE_CATEGORIES = {
    { "class", "Class abilities", "Spells from your spellbook with their own cooldown. The global cooldown never counts." },
    { "charges", "Spell charges", "A charge comes back while the spell is not full." },
    { "racial", "Racial and general", "Spells on the first spellbook tab, such as Shadowmeld or Stoneform." },
    { "pet", "Pet abilities", "Your pet bar, while a pet is out." },
    { "profession", "Profession cooldowns", "Transmutes, cloth and other profession spells with a cooldown." },
    { "trinket", "Trinkets", "Both trinket slots." },
    { "equipped", "Other equipped items", "Any other worn item with a use effect." },
    { "potion", "Potions", "Potions share one timer, so they pulse once." },
    { "healthstone", "Healthstones and bandages", "Healthstones and bandages, one pulse for the shared timer." },
    { "usable", "Other usable items", "Any other bag item with a use cooldown, such as engineering devices." },
}
local PULSE_TABS = {
    { key = "general", label = "General", groups = { "General", "Filters" } },
    { key = "categories", label = "Categories", groups = { "Categories" } },
    { key = "animation", label = "Animations", groups = { "Entrance", "Hold", "Exit" } },
    { key = "border", label = "Border", groups = { "Border" } },
}

local function pulseDown()
    return SoundAlerter.PulseDown
end

local function pulseChoices(list)
    local out = {}
    for index, entry in ipairs(list) do out[index] = { entry.id, entry.name } end
    return out
end

local PulsePreview = { height = 150, caption = "LIVE PREVIEW" }

function PulsePreview.build(stage)
    local state = { stage = stage }
    state.icon = SA_Pulse.New(stage)
    state.icon.holder:SetPoint("CENTER", stage, "CENTER", 0, 0)
    state.replay = function()
        state.waiting = false
        if state.stage:IsVisible() and state.settings then
            SA_Pulse.Play(state.icon, C_Spell.GetSpellTexture(PULSE_SAMPLE), "class")
        end
    end
    state.icon.onDone = function()
        if state.waiting or not state.stage:IsVisible() then return end
        if SA_MenuFX and not SA_MenuFX.Enabled() then return end
        state.waiting = true
        C_Timer.After(PULSE_REPLAY, state.replay)
    end
    return state
end

function PulsePreview.update(state, settings)
    if not state or not settings then return end
    local key = table.concat({ settings.inA, settings.hold, settings.outA, settings.tin, settings.thold, settings.tout,
        settings.shape, settings.style, settings.banim, settings.color }, "|")
    state.settings = settings
    if key == state.key then return end
    state.key = key
    local shown = {}
    for name, value in pairs(settings) do shown[name] = value end
    shown.size = PULSE_PREVIEW_SIZE
    SA_Pulse.Stop(state.icon)
    SA_Pulse.Apply(state.icon, shown)
    state.waiting = false
    state.replay()
end

local function pulseSummary(settings)
    if not settings then return "" end
    local on = 0
    for _, entry in ipairs(PULSE_CATEGORIES) do
        if settings.cats and settings.cats[entry[1]] ~= false then on = on + 1 end
    end
    local Find = SA_Pulse.Find
    return SoundAlerter.Page.Summary(settings, on .. " of " .. #PULSE_CATEGORIES .. " categories",
        Find(SA_Pulse.IN, settings.inA).name .. " in, " .. Find(SA_Pulse.OUT, settings.outA).name:lower() .. " out",
        settings.locked and "locked" or "unlocked, drag to move")
end

function SoundAlerter:BuildPulseDownOptions()
    local Page = SoundAlerter.Page
    local rows = {
        Page.Action("Try it", "Pulses three sample icons the way your cooldowns will.", function()
            local active = pulseDown()
            if active then active:RunTest() end
        end, false, "General"),
        Page.Select("mode", "When several come back", "One after another shows each in turn (up to four wait). Newest replaces cuts the current one short. Side by side shows up to three at once.", pulseChoices(SA_Pulse.MODES), false, "General"),
        Page.Range("size", "Icon size", "Size of the pulse icon.", 24, 128, 2, false, "General", " px"),
        Page.Shown(100, Page.Range("alpha", "Opacity", "How solid the icon is at its brightest.", 0.2, 1, 0.05, false, "General", "%")),
        Page.Toggle("showName", "Show the name", "The spell or item name under the icon.", false, "General"),
        Page.Range("minCd", "Shortest cooldown", "Cooldowns shorter than this never pulse. The global cooldown never does.", 1.5, 30, 0.5, false, "Filters", " s"),
        Page.Linked(linkIgnore, Page.Text("ignore", "Never pulse", "Names or IDs separated by commas. Shift-click a spell or item to add it.", false, "Filters", 3)),
    }
    for _, entry in ipairs(PULSE_CATEGORIES) do
        rows[#rows + 1] = Page.Toggle("cats." .. entry[1], entry[2], entry[3], false, "Categories")
    end
    rows[#rows + 1] = Page.Select("inA", "Entrance", "How the icon arrives.", pulseChoices(SA_Pulse.IN), false, "Entrance")
    rows[#rows + 1] = Page.Range("tin", "Entrance time", "How long the entrance takes.", 0.1, 1.5, 0.05, false, "Entrance", " s")
    rows[#rows + 1] = Page.Select("hold", "While shown", "What the icon does while it stays on screen.", pulseChoices(SA_Pulse.HOLDS), false, "Hold")
    rows[#rows + 1] = Page.Range("thold", "Time on screen", "How long the icon stays between entrance and exit.", 0, 5, 0.1, false, "Hold", " s")
    rows[#rows + 1] = Page.Select("outA", "Exit", "How the icon leaves.", pulseChoices(SA_Pulse.OUT), false, "Exit")
    rows[#rows + 1] = Page.Range("tout", "Exit time", "How long the exit takes.", 0.1, 2, 0.05, false, "Exit", " s")
    rows[#rows + 1] = Page.Select("shape", "Shape", "The icon's outline. The art is clipped to it.", pulseChoices(SA_Pulse.SHAPES), false, "Border")
    rows[#rows + 1] = Page.Select("style", "Border style", "Solid, segmented, dotted, corner brackets or a soft glow.", pulseChoices(SA_Pulse.STYLES), false, "Border")
    rows[#rows + 1] = Page.Select("banim", "Border animation", "Draw in traces the border as the icon arrives, Drain empties it over the display time, the rest move or light the border while the icon shows.", pulseChoices(SA_Pulse.BORDERS), false, "Border")
    rows[#rows + 1] = Page.Select("color", "Border colour", "By category gives each kind of cooldown its own colour.", pulseChoices(SA_Pulse.COLORS), false, "Border")

    return Page.Module({
        key = "PulseDown",
        title = "PulseDown",
        icon = PULSE_ICON,
        desc = "One icon that pulses when a cooldown is ready again.",
        blurb = "Pulses an icon when a cooldown is ready.",
        about = "When a spell, item, potion or pet ability comes off cooldown, its icon pulses on screen. The game itself times every cooldown, in combat too, so PulseDown costs nothing while it waits. Choose which kinds of cooldowns pulse under Categories.",
        order = 2.95,
        module = pulseDown,
        defaults = function() return dbDefaults.profile.pulseDown end,
        summary = pulseSummary,
        preview = PulsePreview,
        tabs = PULSE_TABS,
        lock = {
            key = "locked",
            hint = "Unlocked: drag the icon anywhere on screen.",
            screen = function()
                local active = pulseDown()
                return active and active.screen
            end,
        },
        rows = rows,
    })
end
