local SoundAlerter = SoundAlerter
local Dispels = SA_Dispels

local GROUP, SOUND_GROUP = "Debuff removal", "Sounds"
local ONLY_TAB = { [Dispels.tab.key] = true }
local CHIP_STEP = 28
local CAP, FLOOR = 22, 16
local PREVIEW_GAP = 4

local spec

local function buildSpells(frame)
    return { frame = frame, chips = {}, shown = {}, height = 0 }
end

local function newChip(state, page)
    local chip
    chip = SoundAlerter.Page.Kit.MakeChip(state.frame, "", function()
        Dispels:Mute(chip.group, chip.group.on)
        page:Refresh()
    end)
    return chip
end

local function updateSpells(state, _, width)
    local groups, shown = Dispels:Groups(), state.shown
    wipe(shown)
    for index, group in ipairs(groups) do
        local chip = state.chips[index]
        if not chip then
            chip = newChip(state, state.page)
            state.chips[index] = chip
        end
        if chip.text ~= group.name then
            chip.text = group.name
            chip:SetLabel(group.name)
        end
        chip.group = group
        chip:Set(group.on)
        chip.frame:Show()
        shown[index] = chip
    end
    for index = #groups + 1, #state.chips do state.chips[index].frame:Hide() end
    if #groups == 0 then return 1 end
    return SoundAlerter.Page.Kit.Flow(state.frame, shown, width, 6, 0, 0, CHIP_STEP)
end

function Dispels.Rows(rows)
    local Page = SoundAlerter.Page
    local function add(row) rows[#rows + 1] = Page.When("cleanse", row) end
    local function heard(settings) return settings.cleanseSound ~= false end
    rows[#rows + 1] = Page.Toggle("cleanse", "Debuffs you can remove", "Show a card when you or a party member has a curse, poison, disease or magic debuff your class can remove, in combat too. It only shows: you pick the target and cast.", false, GROUP)
    rows[#rows + 1] = Page.Block("Your class", function() return Dispels:Status() end, false, GROUP)
    add(Page.Select("cleanseWatch", "Watch", "Whose debuffs show.", Dispels.WATCHES, false, GROUP))
    add(Page.Select("cleanseType", "Type", "How a card tells curse, poison, disease and magic apart. Without the word, the debuff's name shows there.", Dispels.TYPES, false, GROUP))
    add(Page.Select("cleanseTime", "Time left", "How the time left on the debuff is shown.", Dispels.TIMES, false, GROUP))
    add(Page.Toggle("cleansePop", "Pop when one lands", "A new card jumps for a moment, then stands still.", false, GROUP))
    add(Page.Action("Try it", "Show two sample cards for a few seconds.", function() return Dispels:Try() end, false, GROUP))
    add(Page.Select("cleanseTheme", "Theme", "Colours of the plate, its top line and the name. The icon edge keeps the debuff's colour.", SA_BarTheme.OPTIONS, false, GROUP))
    add(Page.Select("cleanseOrientation", "Direction", "One person per line with the name beside the icon, or side by side with the name below.", SA_TrinketModel.ORIENTATIONS, false, GROUP))
    add(Page.Range("cleanseSize", "Icon size", "How big the icons and words are. Unlock the page to drag the cards where you want.", 24, 52, 1, true, GROUP, " px"))
    add(Page.Block("Good to know", function() return "The game draws the cards itself, because it hides debuffs from addons in combat. So everyone keeps a fixed place, and an empty place stays empty. Clicking a card does nothing." end, false, GROUP))

    add(Page.Toggle("cleanseSound", "Soft sound", "Play a quiet sound when one of the debuffs below lands. The game plays it, so it works in combat, but only for debuffs SoundAlerter knows. It follows your zone switches.", false, SOUND_GROUP))
    add(Page.Block("Debuffs with a sound", function() return "Click one to switch its sound off or on. New ones join the list when SoundAlerter sees them out of combat." end, false, SOUND_GROUP))
    local spells = Page.Custom(CHIP_STEP * 6, function(frame, page)
        local state = buildSpells(frame)
        state.page = page
        return state
    end, updateSpells, false, SOUND_GROUP)
    add(Page.Visible(heard, spells))
    add(Page.Visible(heard, Page.Action("All sounds on", "Switch the sound back on for every debuff in the list.", function()
        Dispels:Unmute()
        SoundAlerter.Page.RefreshShown(spec, ONLY_TAB)
    end, false, SOUND_GROUP)))
end

function Dispels.UsePage(pageSpec)
    spec = pageSpec
    Dispels.onLearn = function() SoundAlerter.Page.RefreshShown(spec, ONLY_TAB) end
end

function Dispels.BuildPreview(stage)
    local preview = { cards = {}, parts = {}, look = {} }
    for index in ipairs(Dispels.SAMPLES) do
        local card = Dispels.Card(CreateFrame("Frame", nil, stage))
        preview.cards[index], preview.parts[index] = card, card.frame
    end
    return preview
end

function Dispels.StylePreview(preview, stage, settings)
    local look = Dispels.Read(preview.look, settings)
    look.side = math.max(FLOOR, math.min(CAP, math.floor(look.side * 0.61 + 0.5)))
    local width, height = Dispels.CardSize(look.side, look.wide)
    for index, card in ipairs(preview.cards) do
        card:Layout(look)
        card:Fill(Dispels.SAMPLES[index], look)
        card.frame:SetSize(width, height)
        card.frame:ClearAllPoints()
        local away = index == 1 and -1 or 1
        if look.wide then
            card.frame:SetPoint("CENTER", stage, "CENTER", away * (width + PREVIEW_GAP) / 2, 0)
        else
            card.frame:SetPoint("CENTER", stage, "CENTER", 0, -away * (height + PREVIEW_GAP) / 2)
        end
    end
end

Dispels.preview = { build = Dispels.BuildPreview, style = Dispels.StylePreview }
