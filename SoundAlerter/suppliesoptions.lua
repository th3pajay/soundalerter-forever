local SoundAlerter = SoundAlerter
local Supplies = SA_Supplies
local Model = SA_SuppliesModel

local GROUP, LIST_GROUP = "Flask & food", "Shopping list"
local ONLY_TAB = { [Supplies.tab.key] = true }
local CHIP_STEP = 28
local PREVIEW_HEIGHT = 124
local SAMPLES = { { slot = 1, count = 2 }, { slot = 6, count = 12, ends = true } }

local spec

local function class()
    local _, name = UnitClass("player")
    return SA_COMPAT.Plain(name) or ""
end

local function chipRow(list, path, name, chosen, active)
    local Page = SoundAlerter.Page
    local function build(frame, page)
        local state = { frame = frame, chips = {}, height = 0 }
        for index, item in ipairs(list) do
            local key = item.key
            local chip = Page.Kit.MakeChip(frame, name(item), function()
                page:Change(path .. "." .. key, not chosen(key, state.settings, class()))
            end)
            chip.key = key
            state.chips[index] = chip
        end
        return state
    end
    local function update(state, settings, width)
        state.settings = settings
        local who = class()
        for _, chip in ipairs(state.chips) do chip:Set(chosen(chip.key, settings, who), not active or active(chip.key, settings)) end
        if state.width ~= width then
            state.width = width
            state.height = Page.Kit.Flow(state.frame, state.chips, width, 6, 0, 0, CHIP_STEP)
        end
        return state.height
    end
    local row = Page.Custom(CHIP_STEP * 3, build, update, false, GROUP)
    row.keys = {}
    for _, item in ipairs(list) do row.keys[#row.keys + 1] = path .. "." .. item.key end
    return row
end

local function dungeonKind(key, settings, who) return Model.Wanted(key, who, settings.supplyKinds) end
local function worldKind(key, settings, who) return Model.Wanted(key, who, settings.supplyWorldKinds, true) end
local function momentOn(key, settings) return settings.supplyMoments[key] ~= false end
local function momentName(moment) return moment.name end
local function momentCounts(key, settings) return settings.supplyWhere ~= "always" or Model.MOMENT[key].list ~= nil end
local anyWorld = Supplies.UsesWorld

local TOWN_TEXT = "The auction house, bank, vendor and mailbox show the shopping list beside their window."
local MOMENTS_TEXT = "Travel and group moments show the list for 30 seconds with the reason above it, such as \"Heading out\", then rest for 10 minutes. If you are mounted or fighting, it waits up to 2 minutes. " .. TOWN_TEXT
local GROUP_TEXT = MOMENTS_TEXT .. " In a group the list is already up, so these moments only count while you are alone."
local ALWAYS_TEXT = "Where is set to Everywhere, so the list is already up whenever a buff is missing. The dimmed travel and group moments do nothing then. To get them, set Where to Dungeons and raids. " .. TOWN_TEXT

local function momentsText(settings)
    if settings.supplyWhere == "always" then return ALWAYS_TEXT end
    return settings.supplyWhere == "group" and GROUP_TEXT or MOMENTS_TEXT
end

local function wantsKind(kind)
    return function(settings)
        local who, world = class(), anyWorld(settings)
        for _, slot in ipairs(Model.SLOTS) do
            if slot.kind == kind and (dungeonKind(slot.key, settings, who) or world and worldKind(slot.key, settings, who)) then return true end
        end
        return false
    end
end

function Supplies.Rows(rows)
    local Page = SoundAlerter.Page
    local function add(row) rows[#rows + 1] = Page.When("supplies", row) end
    rows[#rows + 1] = Page.Toggle("supplies", "Flask & food reminders", "Out of combat, list the buffs you lack and carry an item for. Click an icon to use it. The addon never uses anything by itself: one click or key press uses one item.", false, GROUP)
    local kinds = chipRow(Model.SLOTS, "supplyKinds", Model.SlotName, dungeonKind)
    for _, slot in ipairs(Model.SLOTS) do kinds.keys[#kinds.keys + 1] = "supplyPicks." .. slot.key end
    add(Page.Block("In dungeons, raids and group calls", function() return "The buffs to remind you about there, on a ready check, and wherever the list shows on its own." end, false, GROUP))
    add(kinds)
    add(Page.Select("supplyWhere", "Where", "Where the list stays up as long as a buff is missing. Anywhere else it only shows on a ready check and at the moments you choose below.", Supplies.WHERE, false, GROUP))
    add(Page.Toggle("supplyReady", "On ready check", "Show it on every ready check too, for up to a minute, with what is only in your bank and what you do not have.", false, GROUP))
    add(Page.Block("Also remind me when", momentsText, false, GROUP))
    add(chipRow(Model.MOMENTS, "supplyMoments", momentName, momentOn, momentCounts))
    add(Page.Visible(anyWorld, Page.Block("Out in the world", function() return "The buffs to remind you about when you land, enter a new zone, resurrect, or leave an inn or city. Landing in a city or walking into one does not count: you are reminded when you leave." end, false, GROUP)))
    add(Page.Visible(anyWorld, chipRow(Model.SLOTS, "supplyWorldKinds", Model.SlotName, worldKind)))
    add(Page.Range("supplyWarn", "Warn before a buff ends", "Offer the next one when this little time is left. Short buffs warn at half their length at the latest.", 1, 10, 1, false, GROUP, " min"))
    add(Page.Select("supplyTime", "Time left", "How the time left on a buff that ends soon is shown.", Supplies.TIMES, false, GROUP))
    add(Page.Toggle("supplyCount", "How many you carry", "A small number on the icon: how many of that item are in your bags.", false, GROUP))
    add(Page.Toggle("supplyChime", "Soft chime", "Play a quiet chime when a buff joins the list. Not on a ready check, and not while alerts are quiet.", false, GROUP))
    add(Page.Action("Try it", "Show a sample for a few seconds. Its icons do nothing.", function() return Supplies:Try() end, false, GROUP))
    add(Page.Select("supplyTheme", "Theme", "Colours of the plate, its top line, the icon edges, the words and the list.", SA_BarTheme.OPTIONS, false, GROUP))
    add(Page.Select("supplyOrientation", "Direction", "One buff per line with its name beside the icon, or side by side with the name below.", SA_TrinketModel.ORIENTATIONS, false, GROUP))
    add(Page.Range("supplySize", "Icon size", "How big the icons and words are. Unlock the page to drag the list where you want.", 24, 52, 1, true, GROUP, " px"))
    add(Page.Block("Controls", function() return "Click: use. Wheel: pick another item you carry. Right-click: all choices, or hide the list until the next ready check. The key \"Use next missing buff\" uses the top item on the list, one per press; set it in the game's key bindings under SoundAlerter. In battlegrounds the game can hide your buffs, and then nothing shows." end, false, GROUP))

    add(Page.Toggle("supplyList", "Shopping list", "Print what your bags lack in your own chat when you enter a dungeon or raid, and show a small list at the town windows you chose above. At a vendor it only names what they sell. You buy and take the items yourself.", false, LIST_GROUP))
    add(Page.Block("Missing from your bags", function() return Supplies:MissingText() end, false, LIST_GROUP))
    for _, kind in ipairs(Model.Catalog().kinds) do
        add(Page.Visible(wantsKind(kind.key), Page.Range("supplyTargets." .. kind.key, "Carry: " .. kind.name, "Lists it as missing when your bags hold fewer.", 1, 20, 1, false, LIST_GROUP)))
    end
end

function Supplies.UsePage(pageSpec)
    spec = pageSpec
    Supplies.onList = function() SoundAlerter.Page.RefreshShown(spec, ONLY_TAB) end
end

function Supplies.BuildPreview(stage)
    local plate = CreateFrame("Frame", nil, stage)
    plate:SetPoint("CENTER", stage, "CENTER", 0, 0)
    local preview = { plate = plate, parts = { plate }, rows = {}, skin = SA_BarTheme.Skin(plate) }
    for index, sample in ipairs(SAMPLES) do
        local slot = Model.SLOTS[sample.slot]
        local row = Supplies.Face({ sample = sample }, CreateFrame("Frame", nil, plate), slot)
        row.button.icon:SetTexture(Model.Catalog().byKey[slot.kind].icon)
        preview.rows[index] = row
    end
    return preview
end

function Supplies.StylePreview(preview, stage, settings)
    local side, wide = settings.supplySize or 36, settings.supplyOrientation == "horizontal"
    local theme = Supplies.Theme(settings.supplyTheme)
    if preview.theme ~= theme then
        preview.theme = theme
        preview.skin:Paint(theme, 1)
        for _, row in ipairs(preview.rows) do Supplies.Tint(row, theme.second, theme.name, theme.word) end
    end
    for _, row in ipairs(preview.rows) do
        row.amount:SetText(settings.supplyCount ~= false and tostring(row.sample.count) or "")
        row.text:SetText(Supplies.Sample(row.sample.ends, wide, settings.supplyTime))
    end
    if preview.side == side and preview.wide == wide then return end
    preview.side, preview.wide = side, wide
    preview.plate:SetSize(Supplies.Extent(#preview.rows, side, wide))
    for index, row in ipairs(preview.rows) do
        Supplies.LayoutFace(row, side, wide)
        row.button:ClearAllPoints()
        row.button:SetPoint("TOPLEFT", preview.plate, "TOPLEFT", Supplies.Spot(index - 1, side, wide))
    end
end

Supplies.preview = { build = Supplies.BuildPreview, style = Supplies.StylePreview, height = PREVIEW_HEIGHT }
