local SoundAlerter = SoundAlerter

local ICON = "Interface\\Icons\\Ability_Rogue_KidneyShot"
local ROWS = {
    { unit = "player", title = "You", show = "Show your row", group = "Your row", of = "you" },
    { unit = "target", title = "Target", show = "Show target row", group = "Target row", of = "your target" },
    { unit = "focus", title = "Focus", show = "Show focus row", group = "Focus row", of = "your focus" },
}
local CHIPS = { TOP = 28, PAD = 4, GAP = 4, STEP = 26, HEIGHT = 86 }

local function tracker()
    return SoundAlerter.DRTracker
end

local function summary(settings)
    local units = {}
    for _, row in ipairs(ROWS) do
        if settings[row.unit] then units[#units + 1] = row.title:lower() end
    end
    return SoundAlerter.Page.Summary(settings, #units > 0 and table.concat(units, " + ") or "no rows", #SA_DRModel.ORDER .. " categories per row")
end

local function buildCategories(frame, page, unit)
    local Kit = SoundAlerter.Page.Kit
    local state = { frame = frame, chips = {}, height = CHIPS.HEIGHT }
    state.title = Kit.Text(frame, 12, Kit.COLOR.text)
    state.title:SetPoint("TOPLEFT", frame, "TOPLEFT", CHIPS.PAD, -8)
    state.title:SetText("Categories")
    for index, category in ipairs(SA_DRModel.ORDER) do
        local chip = Kit.MakeChip(frame, SA_DRModel.CATEGORIES[category].name, function()
            page.spec.set("cats." .. unit .. "." .. category, not state.cats[category])
            page:Refresh()
        end)
        chip.category = category
        state.chips[index] = chip
    end
    return state
end

local function updateCategories(state, settings, width, unit)
    state.cats = settings.cats and settings.cats[unit] or {}
    for _, chip in ipairs(state.chips) do
        local on = state.cats[chip.category] == true
        if chip.on ~= on then
            chip.on = on
            chip:Set(on)
        end
    end
    if state.width ~= width then
        state.width = width
        state.layouts = (state.layouts or 0) + 1
        state.height = SoundAlerter.Page.Kit.Flow(state.frame, state.chips, width - CHIPS.PAD * 2, CHIPS.GAP, CHIPS.PAD, CHIPS.TOP, CHIPS.STEP) + CHIPS.PAD
    end
    return state.height
end

local SAMPLES = {
    { category = "stun", count = 1, up = true },
    { category = "incap", count = 2, up = true },
    { category = "fear", count = 3, up = true },
    { category = "root", count = 1 },
}
local SAMPLE_TIME, SAMPLE_RESET = 8, 12
local DRPreview = { height = 98 }

local function legend()
    local function tinted(level, text)
        local color = SA_DRModel.LEVELS[level]
        return string.format("|cff%02x%02x%02x%s|r", color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5, text)
    end
    return "Next one: " .. tinted(1, "1/2 half") .. " · " .. tinted(2, "1/4 quarter") .. " · " .. tinted(3, "0 immune") .. "\nDim: resetting"
end

local function playSamples(state)
    local active, now = tracker(), GetTime()
    for index, sample in ipairs(SAMPLES) do
        local record = state.records[index]
        record.count, record.version = sample.count, record.version + 1
        record.appliedAt = now
        record.fadeAt = sample.up and now + SAMPLE_TIME or now
        record.resetAt = record.fadeAt + SAMPLE_RESET
        active:Paint(state.icons[index], sample.category, record, now)
    end
end

function DRPreview.build(stage)
    local Kit = SoundAlerter.Page.Kit
    local state = { stage = stage, icons = {}, records = {} }
    state.caption = Kit.Text(stage, 10, Kit.COLOR.muted, "CENTER")
    state.caption:SetPoint("BOTTOM", stage, "BOTTOM", 0, 2)
    state.caption:SetText(legend())
    local active = tracker()
    if not (active and active.initialized) then return state end
    for index, sample in ipairs(SAMPLES) do
        local record = SA_DRModel.New()
        local _, _, texture = SA_COMPAT.GetSpellInfo(SA_DRModel.CATEGORIES[sample.category].icon)
        record.icon = texture
        state.records[index] = record
        local icon = active:CreateIcon(stage)
        icon:Show()
        state.icons[index] = icon
    end
    local function replay() playSamples(state) end
    state.icons[1].cooldown:SetScript("OnCooldownDone", replay)
    stage:SetScript("OnShow", replay)
    replay()
    return state
end

function DRPreview.update(state, settings)
    local active = tracker()
    local step = settings.size + settings.spacing
    for index, icon in ipairs(state.icons) do
        active:Dress(icon, settings)
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", state.stage, "CENTER", (index - (#state.icons + 1) / 2) * step, 13)
    end
end

function SoundAlerter:BuildDRTrackerOptions()
    local Page = SoundAlerter.Page
    local rows = {}
    for _, row in ipairs(ROWS) do
        rows[#rows + 1] = Page.Toggle(row.unit, row.show, "Icons for crowd control on " .. row.of .. ".", false, "Rows")
    end
    rows[#rows + 1] = Page.Action("Try it", "Shows sample icons for a few seconds.", function()
        local active = tracker()
        if active then active:RunTest() end
    end, false, "Rows")
    for _, row in ipairs(ROWS) do
        local unit = row.unit
        rows[#rows + 1] = Page.When(unit, Page.Toggle("say." .. unit, "Say \"immune\"", "A voice when the next crowd control of a category won't work on " .. row.of .. ".", false, row.group))
        rows[#rows + 1] = Page.When(unit, Page.Custom(CHIPS.HEIGHT, function(frame, page)
            return buildCategories(frame, page, unit)
        end, function(state, settings, width)
            return updateCategories(state, settings, width, unit)
        end, false, row.group))
        rows[#rows + 1] = Page.When(unit, Page.Action("Copy to all rows", "Gives the other two rows these categories.", function()
            local active = tracker()
            if active then active:CopyRow(unit) end
        end, false, row.group))
    end
    for _, row in ipairs({
        Page.Range("size", "Icon size", "Size of each icon.", 24, 56, 1, false, "Layout", " px"),
        Page.Range("spacing", "Spacing", "Gap between icons.", 0, 10, 1, false, "Layout", " px"),
        Page.Toggle("numbers", "Countdown numbers", "Seconds left on the crowd control, then on the reset.", false, "Look"),
        Page.Toggle("tags", "Category tag", "The category letters in the corner of each icon.", false, "Look"),
        Page.Toggle("levels", "Level as text", "How long the next one lasts, in the top left corner: 1/2, 1/4 or 0 (immune). The same as the border colour. Hidden on icons smaller than 30 px.", false, "Look"),
    }) do
        rows[#rows + 1] = row
    end

    return Page.Module({
        key = "DRTracker",
        title = "Diminishing Returns",
        icon = ICON,
        desc = "Crowd control diminishing returns on you, your target and focus.",
        blurb = "Experimental. How long the next crowd control lasts.",
        about = "Experimental. Each crowd control category on you, your target and focus: the border shows how long the next one lasts (green half, yellow a quarter, red immune) and the countdown shows when it resets. Each row has its own categories and its own \"immune\" voice. In combat the game hides other players' crowd control on enemies, so only yours is counted there.",
        order = 2.94,
        module = tracker,
        defaults = function() return dbDefaults.profile.drTracker end,
        summary = summary,
        preview = DRPreview,
        lock = {
            key = "locked",
            hint = "Unlocked: drag any row anywhere on screen.",
            screen = function()
                local active = tracker()
                return active and active.screen
            end,
        },
        tabs = {
            { key = "rows", label = "Rows", groups = { "Rows", "Your row", "Target row", "Focus row" } },
            { key = "look", label = "Look", groups = { "Look", "Layout" } },
        },
        rows = rows,
    })
end
