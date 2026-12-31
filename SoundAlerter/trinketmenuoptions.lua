local SoundAlerter = SoundAlerter

local ICON = "Interface\\Icons\\INV_Jewelry_TrinketPVP_01"
local PREVIEW_ICONS = {
    "Interface\\Icons\\INV_Jewelry_TrinketPVP_01",
    "Interface\\Icons\\INV_Misc_Gem_Pearl_04",
    "Interface\\Icons\\INV_Misc_QuestionMark",
    "Interface\\Icons\\INV_Chest_Plate06",
    "Interface\\Icons\\INV_Mace_01",
}
local TRINKET_COLOR = { 0.66, 0.77, 0.9 }
local SET_COLOR = { 0.24, 0.84, 0.78 }
local GEAR_COLOR = { 0.74, 0.58, 0.96 }
local WEAPON_COLOR = { 0.88, 0.66, 0.31 }
local BUTTON_COLORS = { TRINKET_COLOR, TRINKET_COLOR, SET_COLOR, GEAR_COLOR, WEAPON_COLOR }
local PLAIN = { bare = true, plate = { 0.04, 0.05, 0.07, 0.72 }, line = TRINKET_COLOR, key = TRINKET_COLOR, edge = TRINKET_COLOR, second = { 0.86, 0.69, 0.38 } }
local PREVIEW_PAD = 4

local function menu()
    return SoundAlerter.TrinketMenu
end

local function setName(set, slot)
    local id = set and set[slot]
    if not id then return "empty" end
    return SA_COMPAT.ItemName(id) or ("item " .. id)
end

local function setsText(settings)
    local lines = {}
    for index = 1, SA_TrinketModel.SET_COUNT do
        local set = settings.sets[index]
        local marker = index == settings.activeSet and "|cff3dd6c6>|r " or "   "
        if SA_TrinketModel.SetFilled(set) then
            lines[index] = marker .. "Set " .. index .. ": " .. setName(set, 13) .. " + " .. setName(set, 14)
        else
            lines[index] = marker .. "Set " .. index .. ": empty"
        end
    end
    return table.concat(lines, "\n")
end

local function gearOptions()
    local options = { { "", "None" } }
    for _, set in ipairs(SA_COMPAT.GearSets()) do options[#options + 1] = { set.name, set.name } end
    return options
end

local function gearText()
    if not SA_COMPAT.GearAvailable() then return "This client has no equipment sets, so the gear button stays hidden." end
    local sets = SA_COMPAT.GearSets()
    if #sets == 0 then return "No equipment sets yet. Make them in the character panel, then pick them here." end
    local names = {}
    for index, set in ipairs(sets) do
        names[index] = set.equipped and ("|cffbd94f5" .. set.name .. "|r (worn)") or set.name
    end
    return "Your sets: " .. table.concat(names, ", ")
end

local function pairText(index, pair)
    local label = SA_TrinketModel.WEAPON_NAMES[index] .. ": "
    if not SA_TrinketModel.PairFilled(pair) then return label .. "not saved" end
    local text = label .. setName(pair, 16)
    if pair[17] then text = text .. " + " .. setName(pair, 17) end
    return text
end

local function weaponText(settings)
    if not SecureHandlerWrapScript then return "This client cannot run the secure toggle, so the weapon button stays hidden." end
    return pairText(1, settings.weapons[1]) .. "\n" .. pairText(2, settings.weapons[2])
end

local PREVIEW_ROW_SIZE = 16

local function consumablesText()
    return "Click uses the item shown. The mouse wheel switches to the next one you carry, also in combat.\n"
        .. "Hover or right-click a button for its list: what you carry first, with counts, then the rest of that kind greyed. Pick one to show it on the bar; a pick in combat waits until combat ends.\n"
        .. "Weapon oils, stones and poisons go on your main hand. A kind you carry none of shows a grey 0."
end

local TrinketPreview = { height = 96 }

function TrinketPreview.build(stage)
    local state = { stage = stage, icons = {} }
    state.area = stage:CreateTexture(nil, "BACKGROUND")
    state.skin = SA_BarTheme.Skin(stage, state.area)
    for index = 1, #PREVIEW_ICONS do
        local edge = stage:CreateTexture(nil, "BORDER")
        local icon = stage:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(PREVIEW_ICONS[index])
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetPoint("TOPLEFT", edge, "TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -2, 2)
        local color = BUTTON_COLORS[index]
        edge:SetColorTexture(color[1], color[2], color[3], 1)
        state.icons[index] = { edge = edge, icon = icon }
        if index <= 2 then
            local side = index == 1 and "TOP" or "BOTTOM"
            local mark = stage:CreateTexture(nil, "OVERLAY")
            mark:SetColorTexture(0.79, 0.88, 1, 1)
            mark:SetPoint(side .. "LEFT", edge, side .. "LEFT", 0, 0)
            mark:SetPoint(side .. "RIGHT", edge, side .. "RIGHT", 0, 0)
            mark:SetHeight(3)
            state.icons[index].mark = mark
        end
    end
    state.consumables = {}
    for index, category in ipairs(SA_ConsumableData.CATEGORIES) do
        local edge = stage:CreateTexture(nil, "BORDER")
        local icon = stage:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(category.icon)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon:SetPoint("TOPLEFT", edge, "TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -2, 2)
        state.consumables[index] = { key = category.key, edge = edge, icon = icon }
    end
    state.caption = stage:CreateFontString(nil, "OVERLAY")
    state.caption:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "")
    state.caption:SetPoint("BOTTOM", stage, "BOTTOM", 0, 0)
    state.caption:SetTextColor(0.588, 0.627, 0.698)
    return state
end

local BAR_LABELS = { gear = "Gear", consumables = "Consumables", kit = "PvP Kit" }

local function ownBars(settings)
    local names = {}
    for _, name in ipairs(SA_TrinketModel.GROUPS) do
        if SA_TrinketModel.Own(settings.groups, name) then names[#names + 1] = BAR_LABELS[name] end
    end
    return names
end

function TrinketPreview.update(state, settings)
    if not state then return end
    local main = SA_TrinketModel.Segments(settings, settings.showGear, settings.showWeapon)
    local rowShown = settings.consumables and not SA_TrinketModel.Own(settings.groups, "consumables")
    local size = math.max(14, math.min(rowShown and PREVIEW_ROW_SIZE or 26, settings.iconSize * 0.6))
    local spacing = math.max(2, settings.spacing * 0.6)
    local offsets, width, height = SA_TrinketModel.Layout(settings.orientation, size, spacing, main)
    local theme = SA_BarTheme.Get(settings.theme, PLAIN)
    state.area:SetSize(width + PREVIEW_PAD * 2, height + PREVIEW_PAD * 2)
    state.area:ClearAllPoints()
    state.area:SetPoint("CENTER", state.stage, "CENTER", 0, 6)
    if state.theme ~= theme then
        state.theme = theme
        state.skin:Paint(theme, 1)
        for index = 1, 2 do state.icons[index].edge:SetColorTexture(theme.edge[1], theme.edge[2], theme.edge[3], 1) end
        for _, parts in ipairs(state.consumables) do parts.edge:SetColorTexture(theme.second[1], theme.second[2], theme.second[3], 1) end
    end
    local keys = { 13, 14, "set", "gear", "weapon" }
    for index = 1, #keys + #state.consumables do
        local parts = state.icons[index] or state.consumables[index - #keys]
        local offset = offsets[keys[index] or parts.key]
        parts.edge:ClearAllPoints()
        if offset then
            parts.edge:SetSize(size, size)
            parts.edge:SetPoint("TOPLEFT", state.stage, "CENTER", offset[1] - width / 2, offset[2] + height / 2 + 6)
            parts.edge:Show()
            parts.icon:Show()
        else
            parts.edge:Hide()
            parts.icon:Hide()
        end
    end
    for index = 1, 2 do state.icons[index].mark:SetShown(settings.slotMarks and settings.orientation == "horizontal") end
    local own = ownBars(settings)
    state.caption:SetText((settings.orientation == "horizontal" and "Horizontal" or "Vertical") .. (settings.showSet and ", set button" or "") .. (settings.showGear and ", gear button" or "") .. (settings.showWeapon and ", weapon button" or "") .. (settings.consumables and ", consumables row" or "") .. (#own > 0 and ("; own bar: " .. table.concat(own, ", ")) or ""))
end

local KINDS_STEP = 28

local function buildKinds(frame, page)
    local state = { frame = frame, chips = {}, height = 0 }
    local Kit = SoundAlerter.Page.Kit
    for index, category in ipairs(SA_ConsumableData.CATEGORIES) do
        local key = category.key
        state.chips[index] = Kit.MakeChip(frame, category.name, function()
            local kinds = state.settings and state.settings.consumableKinds
            page:Change("consumableKinds." .. key, not (kinds and kinds[key]))
        end)
        state.chips[index].key = key
    end
    return state
end

local function updateKinds(state, settings, width)
    state.settings = settings
    local kinds = settings.consumableKinds or {}
    local bits = 0
    for index, chip in ipairs(state.chips) do
        local on = kinds[chip.key] and true or false
        chip:Set(on)
        if on then bits = bits + 2 ^ (index - 1) end
    end
    local key = width .. "|" .. bits
    if key == state.key then return state.height end
    state.key = key
    state.height = SoundAlerter.Page.Kit.Flow(state.frame, state.chips, width, 6, 0, 0, KINDS_STEP)
    return state.height
end

local function ownBar(name)
    return function(settings) return SA_TrinketModel.Own(settings.groups, name) end
end

local function barRows(rows, name, group, alwaysSized, requires)
    local Page = SoundAlerter.Page
    local prefix = "groups." .. name .. "."
    local own = ownBar(name)
    local first = #rows + 1
    local function sized(row)
        if alwaysSized then return row end
        return Page.Visible(own, row)
    end
    rows[#rows + 1] = Page.Select(prefix .. "where", "Where", "On the main bar after a divider, or on a bar of its own that you can drag anywhere.", SA_TrinketModel.WHERE, false, group)
    rows[#rows + 1] = Page.Visible(own, Page.Select(prefix .. "ooc", "Out of combat", "Shown all the time, opened and closed with the main bar (and its diamond), or hidden.", SA_TrinketModel.RULES, false, group))
    rows[#rows + 1] = Page.Visible(own, Page.Select(prefix .. "ic", "In combat", "The same choice while you are in combat.", SA_TrinketModel.RULES, false, group))
    rows[#rows + 1] = sized(Page.Select(prefix .. "orientation", "Direction", "Lay this bar's buttons left to right or top to bottom.", SA_TrinketModel.ORIENTATIONS, false, group))
    rows[#rows + 1] = sized(Page.Range(prefix .. "size", "Icon size", "Size of this bar's buttons.", 20, 64, 1, false, group, " px"))
    if requires then
        for index = first, #rows do Page.When(requires, rows[index]) end
    end
end

local function gearSummary(settings)
    if not settings.showGear then return nil end
    local main, alt = SA_TrinketModel.Named(settings.gearMain), SA_TrinketModel.Named(settings.gearAlt)
    if not main then return "gear button, no set picked" end
    return "gear " .. main .. (alt and (" / " .. alt) or "")
end

local function summary(settings)
    local Page = SoundAlerter.Page
    return Page.Summary(settings,
        settings.orientation == "horizontal" and "horizontal" or "vertical",
        settings.locked and "locked" or "unlocked, drag to move",
        "set " .. settings.activeSet,
        gearSummary(settings),
        settings.showWeapon and "weapon button" or nil,
        settings.consumables and "consumables row" or nil)
end

local function saveAction(index)
    return SoundAlerter.Page.Action("Save set " .. index, "Save the two trinkets you are wearing as set " .. index .. ".", function()
        local active = menu()
        if not active then return false end
        return active:SaveSet(index)
    end, false, "Sets")
end

local function saveWeaponAction(index)
    local name = SA_TrinketModel.WEAPON_NAMES[index]
    return SoundAlerter.Page.When("showWeapon", SoundAlerter.Page.Action("Save " .. name .. " weapons", "Save the weapons you are wearing as your " .. name .. " pair. Works out of combat only.", function()
        local active = menu()
        if not active then return false end
        return active:SaveWeapon(index)
    end, false, "Weapons"))
end

function SoundAlerter:BuildTrinketMenuOptions()
    local Page = SoundAlerter.Page
    local rows = {
        Page.Experimental(Page.Block("Experimental", function()
            return "Same on every button: click to use or equip, mouse wheel for the next choice, right-click for all choices. Swaps wait until combat ends."
        end, false, "General")),
        Page.Action("Try it", "Show a sample cooldown and the waiting glow.", function()
            local active = menu()
            if active then active:RunTest() end
        end, false, "General"),
        Page.Toggle("flyout", "Lists on hover", "Hovering any button opens its list: bag trinkets, sets, weapons or consumables. With this off, right-click still opens it.", false, "General"),
        Page.Toggle("tooltips", "Tooltips", "Show the item tooltip and the click hints on hover.", false, "General"),
        Page.Select("theme", "Theme", "Colours of the plate, its top line, the trinkets, the consumables and the lists. Set, gear, weapon and waiting keep their own colours.", SA_BarTheme.OPTIONS, false, "Look"),
        Page.Select("orientation", "Orientation", "Stack the buttons top to bottom or left to right.", SA_TrinketModel.ORIENTATIONS, false, "Look"),
        Page.Toggle("swapOrder", "Bottom trinket first", "Put the bottom trinket slot first on the bar.", false, "Look"),
        Page.Toggle("slotMarks", "Mark top and bottom", "On a side by side bar, a light blue edge marks the top trinket along its top and the bottom trinket along its bottom.", false, "Look"),
        Page.Toggle("showSet", "Set button", "A third button in its own colour that equips one of your three saved sets.", false, "Look"),
        Page.Toggle("readyGlow", "Ready glow", "A soft spark runs twice round a trinket when a cooldown longer than 30 seconds ends. Stays off while the bar is faded or collapsed.", false, "Look"),
        Page.When("showWeapon", Page.Toggle("weaponHue", "Weapon colour", "Tints the weapon swap button red while your DPS weapons are on and green while your Healing weapons are on. Only the weapon button, never the trinkets.", false, "Look")),
        Page.Toggle("cooldownNumbers", "Cooldown numbers", "Seconds left, large and red in the middle of each trinket.", false, "Look"),
        Page.Range("iconSize", "Icon size", "Size of each button.", 20, 64, 1, false, "Look", " px"),
        Page.Range("spacing", "Spacing", "Gap between the buttons.", 0, 16, 1, true, "Look", " px"),
        Page.Toggle("fade", "Fade when idle", "Fade the bar after a while without the mouse over it.", false, "Look"),
        Page.When("fade", Page.Shown(100, Page.Range("fadeAlpha", "Faded opacity", "How visible the bar stays once faded.", 0, 0.9, 0.05, true, "Look", "%"))),
        Page.When("fade", Page.Range("fadeDelay", "Fade after", "Seconds without the mouse before the bar fades.", 1, 15, 0.5, true, "Look", " s")),
        Page.Toggle("collapse", "Collapse to a diamond", "Show a small diamond instead of the bar. Hover the diamond to open the bar, also in combat.", false, "Look"),
        Page.When("collapse", Page.Toggle("combatOpen", "Open the bar in combat", "The bar unfolds when combat starts and folds back to the diamond after it, once the mouse is off it.", false, "Look")),
        Page.Toggle("consumables", "Consumables row", "One button per kind of consumable after the bar: healing and mana potions, other potions, elixirs, flasks, food and drink, bandages, weapon oils, stones and poisons, healthstones and mana gems.", false, "Consumables"),
        Page.When("consumables", Page.Block("How it works", consumablesText, false, "Consumables")),
        Page.When("consumables", Page.Custom(KINDS_STEP * 3, buildKinds, updateKinds, false, "Kinds")),
        Page.Block("Saved sets", setsText, false, "Sets"),
        saveAction(1),
        saveAction(2),
        saveAction(3),
        Page.Toggle("showGear", "Gear set button", "A fourth button that switches between two of your equipment sets, for example damage and healing gear. The icon is the set you wear, the small corner icon the one a click puts on. Swaps in combat wait until combat ends.", false, "Gear"),
        Page.When("showGear", Page.Stepper(Page.Select("gearMain", "Main set", "The set you wear most. A click goes back to it.", gearOptions, false, "Gear"))),
        Page.When("showGear", Page.Stepper(Page.Select("gearAlt", "Alternate set", "The set a click switches to from the main set.", gearOptions, false, "Gear"))),
        Page.Block("Equipment sets", gearText, false, "Gear"),
        Page.Toggle("showWeapon", "Weapon swap button", "A button after the trinkets that switches between your DPS and Healing weapons at once, also in combat. Shift-click it, or use its list, to save what you wear. Middle-click uses the main-hand effect. With Notices on, each swap flashes its icon and name on screen.", false, "Weapons"),
        saveWeaponAction(1),
        saveWeaponAction(2),
        Page.When("showWeapon", Page.Block("Weapon pairs", weaponText, false, "Weapons")),
    }
    barRows(rows, "gear", "Gear bar")
    barRows(rows, "consumables", "Consumables bar")
    rows[#rows + 1] = Page.Toggle("kitStrip", "Show kit strip", "Each crowd-control item you carry from the PvP Kit catalog, with its count and cooldown, and one lockout for all shared throwables. On the main bar it hangs under it; on a bar of its own you can drag it anywhere.", false, "PvP Kit")
    barRows(rows, "kit", "PvP Kit", true, "kitStrip")
    rows[#rows + 1] = Page.Block("Separate bars", function()
        return "Unlock to drag each bar. Bars snap to each other's edges. A bar on its own needs the diamond, so it stays on the main bar on clients without it."
    end, true, "Separate bars")

    return Page.Module({
        key = "TrinketMenu",
        title = "Trinket Menu",
        icon = ICON,
        desc = "Your two trinkets with cooldowns, a bag flyout for swapping, three saved sets, a gear set switch, a weapon switch and an optional consumables row.",
        blurb = "Experimental. Use and swap your trinkets on a small bar.",
        about = "Experimental. Your trinkets on a small bar: use them, swap them from your bags, switch between three saved sets and between two equipment sets. These swaps wait until combat ends. The optional weapon button swaps at once, also in combat.",
        order = 2.92,
        module = menu,
        defaults = function() return dbDefaults.profile.trinketMenu end,
        summary = summary,
        preview = TrinketPreview,
        tabs = {
            { key = "menu", label = "Menu", groups = { "General", "Sets" } },
            { key = "gear", label = "Gear & weapons", groups = { "Gear", "Weapons" } },
            { key = "kit", label = "PvP Kit", groups = { "PvP Kit" } },
            { key = "consumables", label = "Consumables", groups = { "Consumables", "Kinds" } },
            { key = "layout", label = "Layout", groups = { "Gear bar", "Consumables bar", "Separate bars" } },
            { key = "look", label = "Look", groups = { "Look" } },
        },
        lock = {
            key = "locked",
            hint = "Unlocked: drag the bar and any separate bars; they snap to each other's edges. Moving waits until combat ends.",
            screen = function()
                local active = menu()
                return active and active.screen
            end,
        },
        rows = rows,
    })
end
