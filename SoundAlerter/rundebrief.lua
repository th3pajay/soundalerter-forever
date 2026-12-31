local SoundAlerter = SoundAlerter
local Meter = SA_MeterModel
local Run = SA_RunDebrief
local Tape = SoundAlerter.DamageMeterTape
local COLOR = SoundAlerter.DamageMeterKit.COLOR
local Debrief = SoundAlerter.DebriefFrame
local DK = Debrief.Kit
local crisp, flat, tint, ink, grow, sectionLabel, place, refont = DK.crisp, DK.flat, DK.tint, DK.ink, DK.grow, DK.sectionLabel, DK.place, DK.refont
local track, diamond, meterRow, setBar = DK.track, DK.diamond, DK.meterRow, DK.setBar
local Clock, Short = Meter.Clock, Meter.ShortNumber

local View = {}

local PAD, HEAD, LABEL, INNER = Debrief.PAD, Debrief.HEAD, Debrief.LABEL, Debrief.INNER
local ACCENT = Debrief.ACCENT
local HERO_H, TABS_H, BODY_H = 88, 32, 420
View.HEIGHT = HEAD + HERO_H + TABS_H + BODY_H + PAD
View.BODY_TOP = HEAD + HERO_H + TABS_H

local COLS_H, MARKS_H, COLS_Y = 64, 12, 19
local LINE_H = LABEL + MARKS_H + COLS_H + COLS_Y
local BOSS_ROW, MAX_BOSSES = 18, 8
local DPS_W, TIME_W, CHANGE_W = 64, 40, 48
local STATS, STAT_W = 5, 52
local GOLD, GOOD, LOSS, WHITE, MUTED, DIM = COLOR.gold, COLOR.good, COLOR.bad, COLOR.white, COLOR.muted, COLOR.dim

View.TABS = {
    { key = "run", label = "Run", sections = { "Timeline", "Bosses", "History" } },
    { key = "party", label = "Party", sections = { "Party", "Awards" } },
    { key = "you", label = "You", sections = { "Spells", "Mobs", "Loot" } },
}

local function meterDb()
    local meter = SoundAlerter.DamageMeter
    return meter and meter.db
end

local SECTION_KEYS = setmetatable({}, { __index = function(keys, key)
    local full = "db" .. key
    keys[key] = full
    return full
end })

function View.SectionOn(key)
    local db = meterDb()
    return not db or db[SECTION_KEYS[key]] ~= false
end

local function store()
    return SoundAlerter.DamageMeter:Store()
end

local function signed(seconds)
    return (seconds < 0 and "-" or "+") .. Clock(math.abs(seconds))
end

local function changeText(head)
    local change = head.change
    if not change then return "First run here", MUTED end
    if change == 0 then return "Same as your best", MUTED end
    if change < 0 then return "New best: " .. Clock(-change) .. " faster", GOOD end
    return Clock(change) .. " slower than your best", LOSS
end

local function buildHero(content)
    content.place = crisp(content, content, 13, GOLD)
    content.place:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(HEAD + 9))
    content.place:SetWidth(INNER)
    content.time = crisp(content, content, 25, WHITE)
    content.time:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(HEAD + 27))
    content.change = crisp(content, content, 10.5, GOOD)
    content.change:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(HEAD + 63))
    content.stats = {}
    for index = 1, STATS do
        local x = INNER - (STATS - index + 1) * STAT_W
        local stat = { value = crisp(content, content, 14, WHITE, "RIGHT"), label = crisp(content, content, 10, MUTED, "RIGHT") }
        stat.value:SetWidth(STAT_W)
        stat.value:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + x, -(HEAD + 38))
        stat.label:SetWidth(STAT_W)
        stat.label:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + x, -(HEAD + 63))
        content.stats[index] = stat
    end
end

local function setStat(stat, value, label, color)
    stat.value:SetText(value)
    stat.label:SetText(label)
    ink(stat.value, color or WHITE)
end

local function plural(n, word)
    return n == 1 and word or word .. (word == "boss" and "es" or "s")
end

local function fillHero(content, head)
    content.place:SetText(head.name or "Dungeon")
    content.time:SetText(Clock(head.time))
    local text, color = changeText(head)
    content.change:SetText(text)
    ink(content.change, color)
    local stats, xp = content.stats, head.xp > 0
    setStat(stats[1], xp and Short(head.xp) or "", xp and "XP" or "")
    setStat(stats[2], tostring(head.pulls), plural(head.pulls, "pull"))
    setStat(stats[3], tostring(head.bosses), plural(head.bosses, "boss"))
    setStat(stats[4], tostring(head.deaths), plural(head.deaths, "death"), head.deaths > 0 and LOSS or WHITE)
    setStat(stats[5], Short(head.dps), "DPS")
end

local function selectTab(button)
    View.Show(button.content, button.key)
end

local function buildTabs(content)
    local bar = CreateFrame("Frame", nil, content)
    bar:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -(HEAD + HERO_H))
    bar:SetPoint("TOPRIGHT", content, "TOPRIGHT", -1, -(HEAD + HERO_H))
    bar:SetHeight(TABS_H)
    bar.buttons = {}
    for index, tab in ipairs(View.TABS) do
        local button = DK.button(content, bar, INNER, Debrief.TAB_H, 11, tab.label, selectTab)
        button.key, button.content = tab.key, content
        bar.buttons[index] = button
    end
    content.tabs = bar
end

local function visibleTab(tab)
    for i = 1, #tab.sections do
        if View.SectionOn(tab.sections[i]) then return true end
    end
    return false
end

local function layoutTabs(content)
    local shown, first, current = 0, nil, nil
    for index = 1, #View.TABS do
        local tab, button = View.TABS[index], content.tabs.buttons[index]
        local on = visibleTab(tab)
        button:SetShown(on)
        if on then
            shown = shown + 1
            first = first or tab.key
            if tab.key == content.tab then current = tab.key end
        end
    end
    local width, x = (INNER - (shown - 1) * Debrief.TAB_GAP) / math.max(1, shown), PAD - 1
    for index = 1, #View.TABS do
        local button = content.tabs.buttons[index]
        if button:IsShown() then
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", content.tabs, "TOPLEFT", x, 0)
            button:SetWidth(width)
            x = x + width + Debrief.TAB_GAP
        end
    end
    return current or first
end

local function buildTimeline(owner, pane)
    local line = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, line)
    line.label:SetText("Pulls")
    line.blocks = Tape.Plot(line, {
        color = { ACCENT[1], ACCENT[2], ACCENT[3], 0.78 }, track = COLOR.line, base = COLS_Y, barHeight = COLS_H, height = COLS_Y + COLS_H + MARKS_H,
        numberSize = 9.5, numberY = 0, deathSize = 10, boss = Debrief.DIAMOND,
        Text = function(...) return crisp(owner, ...) end,
        Made = function(_, column) grow(owner, column.bar, "BOTTOM") end,
    })
    line.cols = line.blocks.columns
    line.legend = crisp(owner, line, 9.5, DIM, "RIGHT")
    line.legend:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, 0)
    return line
end

local function fillTimeline(line, pulls)
    local longest = Tape.Fill(line.blocks, pulls, INNER, 0)
    line.legend:SetText(#pulls > 0 and "gold diamond: boss,  x: death,  thin line: length, longest " .. Clock(longest) or "")
    return LINE_H
end

local function buildBosses(owner, pane)
    local bosses = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, bosses)
    bosses.label:SetText("Bosses")
    bosses.rows = {}
    for index = 1, MAX_BOSSES do
        local row = CreateFrame("Frame", nil, bosses)
        row:SetSize(INNER, BOSS_ROW)
        row:SetPoint("TOPLEFT", bosses, "TOPLEFT", 0, -(LABEL + (index - 1) * BOSS_ROW))
        local rule = flat(row, "BACKGROUND")
        tint(rule, COLOR.line)
        rule:SetHeight(1)
        rule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        row.change = crisp(owner, row, 10.5, GOOD, "RIGHT")
        row.change:SetWidth(CHANGE_W)
        row.change:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.time = crisp(owner, row, 10.5, WHITE, "RIGHT")
        row.time:SetWidth(TIME_W)
        row.time:SetPoint("RIGHT", row.change, "LEFT", -2, 0)
        row.dps = crisp(owner, row, 10.5, MUTED, "RIGHT")
        row.dps:SetWidth(DPS_W)
        row.dps:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
        row.mark = diamond(row)
        row.mark:SetPoint("CENTER", row, "LEFT", 5, 0)
        row.name = crisp(owner, row, 11, WHITE)
        row.name:SetPoint("LEFT", row, "LEFT", 14, 0)
        row.note = crisp(owner, row, 10, LOSS)
        row.note:SetPoint("LEFT", row.name, "RIGHT", 7, 0)
        row.note:SetPoint("RIGHT", row.dps, "LEFT", -4, 0)
        bosses.rows[index] = row
    end
    return bosses
end

local function bossNote(row)
    local parts = ""
    if row.wipes > 0 then parts = row.wipes .. (row.wipes == 1 and " wipe" or " wipes") end
    if row.deaths > 0 then parts = parts .. (parts ~= "" and ", " or "") .. row.deaths .. (row.deaths == 1 and " death" or " deaths") end
    return parts
end

local function fillBosses(bosses, list)
    local count = math.min(#list, MAX_BOSSES)
    for index = 1, MAX_BOSSES do
        local row, data = bosses.rows[index], list[index]
        if data and index <= count then
            row.name:SetText(data.name)
            row.note:SetText(bossNote(data))
            row.dps:SetText(Short(data.dps) .. " DPS")
            row.time:SetText(Clock(data.seconds))
            if data.change then
                row.change:SetText(signed(data.change))
                ink(row.change, data.change < 0 and GOOD or data.change > 0 and LOSS or MUTED)
            else
                row.change:SetText("first")
                ink(row.change, MUTED)
            end
            row:Show()
        else
            row:Hide()
        end
    end
    return LABEL + math.max(1, count) * BOSS_ROW
end

local HIST_FORMAT = {
    ["Run time"] = Clock,
    DPS = Short,
    Damage = Short,
    Deaths = function(value) return tostring(math.floor((value or 0) + 0.5)) end,
}

local function buildHistory(owner, pane)
    local hist = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, hist)
    hist.label:SetText("Against your best run here")
    hist.rows = {}
    for index = 1, #Run.HISTORY do
        local row = meterRow(owner, hist, INNER)
        row:SetPoint("TOPLEFT", hist, "TOPLEFT", 0, -(LABEL + (index - 1) * Debrief.ROW))
        ink(row.name, MUTED)
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
        row.name:SetWidth(70)
        row.now = crisp(owner, row, 11, WHITE)
        row.now:SetPoint("LEFT", row.name, "RIGHT", 4, 0)
        row.new = crisp(owner, row, 10, GOLD)
        row.new:SetPoint("LEFT", row.now, "RIGHT", 8, 0)
        row.new:SetText("new best")
        ink(row.value, MUTED)
        hist.rows[index] = row
    end
    return hist
end

local function fillHistory(hist, list)
    for index = 1, #hist.rows do
        local row, data = hist.rows[index], list[index]
        if data then
            local format = HIST_FORMAT[data.label] or Short
            row.name:SetText(data.label)
            row.now:SetText(format(data.now))
            row.new:SetShown(data.isNew == true)
            if data.best then
                row.value:SetText((data.isNew and "was " or "best ") .. format(data.best))
            else
                row.value:SetText("first run")
            end
            setBar(row, data.ratio)
            row:Show()
        else
            row:Hide()
        end
    end
    return LABEL + #list * Debrief.ROW
end

local function buildRun(content, pane)
    pane.line = buildTimeline(content, pane)
    pane.bosses = buildBosses(content, pane)
    pane.hist = buildHistory(content, pane)
end

local function fillRun(content, pane, data)
    local y = 0
    if View.SectionOn("Timeline") then y = place(pane, pane.line, y, fillTimeline(pane.line, data.pulls)) else pane.line:Hide() end
    if View.SectionOn("Bosses") then y = place(pane, pane.bosses, y, fillBosses(pane.bosses, data.bosses)) else pane.bosses:Hide() end
    if View.SectionOn("History") then place(pane, pane.hist, y, fillHistory(pane.hist, data.history)) else pane.hist:Hide() end
end

local ROLE_TEXTURE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
    tank = { 0, 19 / 64, 22 / 64, 41 / 64 },
    heal = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
    dps = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
local PARTY_ROW, PARTY_HEAD, MAX_PARTY, NAME_W, ROLE_ICON = 20, 16, 8, 132, 14
local PARTY_COLUMNS = {
    { field = "damage", label = "Damage", width = 60 },
    { field = "healing", label = "Healing", width = 60 },
    { field = "taken", label = "Taken", width = 60 },
    { field = "interrupts", label = "Kicks", width = 46, count = true },
    { field = "dispels", label = "Dispels", width = 50, count = true },
    { field = "deaths", label = "Deaths", width = 48, count = true },
}
local AWARD_H, AWARD_ICON = 72, 24
local AWARD_UNITS = { interrupts = " kicks", dispels = " dispels", taken = " taken" }
local DONUT, RING_SEGMENTS = 92, 120
local WEDGE = "Interface\\AddOns\\SoundAlerter\\Textures\\debrief_wedge"
local SLICE_COLORS = { ACCENT, { 0.224, 0.529, 0.898 }, GOOD, GOLD, COLOR.taken }
local OTHER_RING = { 0.2, 0.22, 0.27 }
local LEGEND_ROW, SWATCH = 17, 8
local MOB_ROW, MOB_GAP = Debrief.ROW, 14
local MOB_W = (INNER - MOB_GAP) / 2
local LOOT_BAR, LOOT_ROW = 6, 16
local LOOT_PARTS = { { "coins", "Coins", GOLD }, { "quest", "Quests", GOOD }, { "itemValue", "Items", { 0.224, 0.529, 0.898 } }, { "other", "Other", MUTED } }

local function count(value)
    return tostring(math.floor((value or 0) + 0.5))
end

local function buildParty(owner, pane)
    local party = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, party)
    party.label:SetText("Party by role, gold is the highest")
    party.heads = {}
    local x = NAME_W
    for index, col in ipairs(PARTY_COLUMNS) do
        local head = crisp(owner, party, 9.5, DIM, "RIGHT")
        head:SetWidth(col.width)
        head:SetPoint("TOPLEFT", party, "TOPLEFT", x, -LABEL)
        head:SetText(col.label)
        party.heads[index] = head
        x = x + col.width
    end
    party.rows = {}
    for index = 1, MAX_PARTY do
        local row = CreateFrame("Frame", nil, party)
        row:SetSize(INNER, PARTY_ROW)
        row:SetPoint("TOPLEFT", party, "TOPLEFT", 0, -(LABEL + PARTY_HEAD + (index - 1) * PARTY_ROW))
        row.wash = flat(row, "BACKGROUND")
        row.wash:SetAllPoints(row)
        tint(row.wash, ACCENT, 0.12)
        local rule = flat(row, "BORDER")
        tint(rule, COLOR.line)
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        rule:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.role = row:CreateTexture(nil, "ARTWORK")
        row.role:SetTexture(ROLE_TEXTURE)
        row.role:SetSize(ROLE_ICON, ROLE_ICON)
        row.role:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.name = crisp(owner, row, 11, COLOR.text)
        row.name:SetPoint("LEFT", row.role, "RIGHT", 5, 0)
        row.name:SetWidth(NAME_W - ROLE_ICON - 10)
        row.cells = {}
        local cx = NAME_W
        for c, col in ipairs(PARTY_COLUMNS) do
            local cell = crisp(owner, row, 11, COLOR.text, "RIGHT")
            cell:SetWidth(col.width)
            cell:SetPoint("LEFT", row, "LEFT", cx, 0)
            row.cells[c] = cell
            cx = cx + col.width
        end
        party.rows[index] = row
    end
    return party
end

local function fillParty(party, list)
    local shown = math.min(#list, MAX_PARTY)
    local top = party.top or {}
    party.top = top
    for c, col in ipairs(PARTY_COLUMNS) do
        local best = 0
        for index = 1, shown do best = math.max(best, list[index][col.field] or 0) end
        top[c] = best
    end
    for index = 1, MAX_PARTY do
        local row, member = party.rows[index], list[index]
        if member and index <= shown then
            local coords = ROLE_COORDS[member.role]
            row.role:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            row.name:SetText(member.name)
            row.name:SetTextColor(DK.classColor(member.class))
            for c, col in ipairs(PARTY_COLUMNS) do
                local cell, value = row.cells[c], member[col.field] or 0
                cell:SetText(col.count and count(value) or Short(value))
                local color
                if col.field == "deaths" then
                    color = value > 0 and LOSS or COLOR.text
                else
                    color = (value > 0 and value == top[c]) and GOLD or COLOR.text
                end
                cell:SetTextColor(color[1], color[2], color[3])
            end
            row.wash:SetShown(member.me == true)
            row:Show()
        else
            row:Hide()
        end
    end
    return LABEL + PARTY_HEAD + math.max(1, shown) * PARTY_ROW
end

local function buildAwards(owner, pane)
    local awards = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, awards)
    awards.label:SetText("Awards")
    awards.badges = {}
    local width = INNER / #Run.AWARDS
    for index = 1, #Run.AWARDS do
        local badge = CreateFrame("Frame", nil, awards)
        badge:SetSize(width, AWARD_H)
        badge:SetPoint("TOPLEFT", awards, "TOPLEFT", (index - 1) * width, -LABEL)
        badge.edge = flat(badge, "ARTWORK")
        tint(badge.edge, COLOR.black)
        badge.edge:SetSize(AWARD_ICON + 2, AWARD_ICON + 2)
        badge.edge:SetPoint("TOP", badge, "TOP", 0, 0)
        badge.icon = badge:CreateTexture(nil, "OVERLAY")
        badge.icon:SetSize(AWARD_ICON, AWARD_ICON)
        badge.icon:SetPoint("CENTER", badge.edge, "CENTER", 0, 0)
        badge.icon.class = false
        badge.title = crisp(owner, badge, 9.5, MUTED, "CENTER")
        badge.title:SetPoint("TOP", badge.edge, "BOTTOM", 0, -4)
        badge.title:SetWidth(width - 4)
        badge.who = crisp(owner, badge, 11, COLOR.text, "CENTER")
        badge.who:SetPoint("TOP", badge.title, "BOTTOM", 0, -2)
        badge.who:SetWidth(width - 4)
        badge.value = crisp(owner, badge, 10, WHITE, "CENTER")
        badge.value:SetPoint("TOP", badge.who, "BOTTOM", 0, -2)
        badge.value:SetWidth(width - 4)
        awards.badges[index] = badge
    end
    return awards
end

local function fillAwards(awards, list)
    for index, badge in ipairs(awards.badges) do
        local award = list[index]
        if award then
            DK.setClassIcon(badge.icon, award.class)
            badge.title:SetText(award.label)
            badge.who:SetText(award.name)
            badge.who:SetTextColor(DK.classColor(award.class))
            local unit = AWARD_UNITS[award.field]
            badge.value:SetText((unit == " taken" or not unit) and (Short(award.value) .. (unit or "")) or (count(award.value) .. unit))
            badge:Show()
        else
            badge:Hide()
        end
    end
    return LABEL + AWARD_H
end

local function newSegments(donut)
    local probe = donut:CreateTexture(nil, "ARTWORK")
    if not probe.SetRotation then
        probe:Hide()
        return nil
    end
    local segments = { probe }
    for index = 2, RING_SEGMENTS do segments[index] = donut:CreateTexture(nil, "ARTWORK") end
    for index, segment in ipairs(segments) do
        segment:SetTexture(WEDGE)
        segment:SetAllPoints(donut)
        segment:SetRotation(-(index - 0.5) / RING_SEGMENTS * 2 * math.pi)
        segment:SetVertexColor(OTHER_RING[1], OTHER_RING[2], OTHER_RING[3], 1)
    end
    return segments
end

local function buildSpells(owner, pane)
    local spells = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, spells)
    spells.label:SetText("Your top spells, damage")
    local donut = CreateFrame("Frame", nil, spells)
    donut:SetSize(DONUT, DONUT)
    donut:SetPoint("TOPLEFT", spells, "TOPLEFT", 0, -LABEL)
    donut.segments = newSegments(donut)
    donut.total = crisp(owner, donut, 11, COLOR.text, "CENTER")
    donut.total:SetPoint("CENTER", donut, "CENTER", 0, 0)
    spells.donut = donut
    donut:SetShown(donut.segments ~= nil)
    local left = donut.segments and DONUT + 16 or 0
    spells.rows = {}
    for index = 1, Run.SPELLS do
        local row = CreateFrame("Frame", nil, spells)
        row:SetSize(INNER - left, LEGEND_ROW)
        row:SetPoint("TOPLEFT", spells, "TOPLEFT", left, -(LABEL + 4 + (index - 1) * LEGEND_ROW))
        row.swatch = flat(row, "ARTWORK")
        row.swatch:SetSize(SWATCH, SWATCH)
        row.swatch:SetPoint("LEFT", row, "LEFT", 0, 0)
        local color = SLICE_COLORS[index]
        row.swatch:SetVertexColor(color[1], color[2], color[3], 1)
        row.share = crisp(owner, row, 10.5, MUTED, "RIGHT")
        row.share:SetWidth(36)
        row.share:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.value = crisp(owner, row, 11, WHITE, "RIGHT")
        row.value:SetWidth(64)
        row.value:SetPoint("RIGHT", row.share, "LEFT", -2, 0)
        row.name = crisp(owner, row, 11, COLOR.text)
        row.name:SetPoint("LEFT", row.swatch, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
        spells.rows[index] = row
    end
    return spells
end

local function fillSpells(spells, list, total)
    local ends = spells.ends or {}
    spells.ends = ends
    local running, shown = 0, 0
    for index, row in ipairs(spells.rows) do
        local spell = list[index]
        if spell and total > 0 then
            local share = spell[2] / total
            running = running + share
            shown = index
            ends[index] = math.min(1, running)
            row.name:SetText(spell[1])
            row.share:SetText(math.floor(share * 100 + 0.5) .. "%")
            row.value:SetText(Short(spell[2]))
            row:Show()
        else
            row:Hide()
        end
    end
    local segments = spells.donut.segments
    if segments then
        local slice = 1
        for index, segment in ipairs(segments) do
            local middle = (index - 0.5) / #segments
            while slice <= shown and middle > ends[slice] do slice = slice + 1 end
            local color = slice <= shown and SLICE_COLORS[slice] or OTHER_RING
            segment:SetVertexColor(color[1], color[2], color[3], 1)
        end
    end
    spells.donut.total:SetText(Short(total))
    return LABEL + DONUT
end

local function buildMobColumn(owner, parent, x, title, color)
    local column = { rows = {} }
    column.label = crisp(owner, parent, 10, MUTED)
    column.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
    column.label:SetText(title)
    for index = 1, Run.MOBS do
        local row = meterRow(owner, parent, MOB_W)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -(LABEL + (index - 1) * MOB_ROW))
        tint(row.bar, color, 1)
        column.rows[index] = row
    end
    return column
end

local function buildMobs(owner, pane)
    local mobs = CreateFrame("Frame", nil, pane)
    mobs.dealt = buildMobColumn(owner, mobs, 0, "You hit hardest", ACCENT)
    mobs.taken = buildMobColumn(owner, mobs, MOB_W + MOB_GAP, "Hit you hardest", COLOR.taken)
    return mobs
end

local function fillMobColumn(column, list)
    local top = list[1] and list[1][2] or 0
    for index, row in ipairs(column.rows) do
        local entry = list[index]
        if entry then
            row.name:SetText(entry[1])
            row.value:SetText(Short(entry[2]))
            setBar(row, top > 0 and entry[2] / top or 0)
            row:Show()
        else
            row:Hide()
        end
    end
    return #list
end

local function fillMobs(mobs, dealt, taken)
    local rows = math.max(fillMobColumn(mobs.dealt, dealt), fillMobColumn(mobs.taken, taken), 1)
    return LABEL + rows * MOB_ROW
end

local function qualityColor(quality)
    local colors = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if colors then return colors.r, colors.g, colors.b end
    return 1, 1, 1
end

local function buildLoot(owner, pane)
    local loot = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, loot)
    loot.label:SetText("Loot and gold")
    loot.track = track(loot, INNER, LOOT_BAR)
    loot.track:SetPoint("TOPLEFT", loot, "TOPLEFT", 0, -LABEL)
    loot.parts, loot.keys = {}, {}
    local anchor
    for index, part in ipairs(LOOT_PARTS) do
        local piece = flat(loot, "OVERLAY")
        piece:SetHeight(LOOT_BAR)
        piece:SetVertexColor(part[3][1], part[3][2], part[3][3], 1)
        loot.parts[index] = piece
        local key = crisp(owner, loot, 10, part[3])
        if anchor then key:SetPoint("LEFT", anchor, "RIGHT", 12, 0) else key:SetPoint("TOPLEFT", loot.track, "BOTTOMLEFT", 0, -5) end
        key:SetText(part[2])
        loot.keys[index] = key
        anchor = key
    end
    loot.total = crisp(owner, loot, 11, COLOR.text, "RIGHT")
    loot.total:SetPoint("TOPRIGHT", loot.track, "BOTTOMRIGHT", 0, -4)
    loot.empty = crisp(owner, loot, 11, MUTED)
    loot.empty:SetPoint("TOPLEFT", loot, "TOPLEFT", 0, -LABEL)
    loot.empty:SetText("No gold or loot this run.")
    loot.items = {}
    for index = 1, Run.ITEMS do
        local item = crisp(owner, loot, 11, COLOR.text)
        item:SetPoint("TOPLEFT", loot, "TOPLEFT", 0, -(LABEL + LOOT_BAR + 22 + (index - 1) * LOOT_ROW))
        item:SetWidth(INNER)
        loot.items[index] = item
    end
    return loot
end

local function fillLoot(loot, data)
    local total = data.total or 0
    local has = total > 0
    loot.empty:SetShown(not has)
    loot.track:SetShown(has)
    loot.total:SetShown(has)
    local anchor
    for index, part in ipairs(LOOT_PARTS) do
        local piece, value = loot.parts[index], has and (data[part[1]] or 0) or 0
        loot.keys[index]:SetShown(has)
        if value > 0 then
            piece:ClearAllPoints()
            if anchor then piece:SetPoint("LEFT", anchor, "RIGHT", 0, 0) else piece:SetPoint("LEFT", loot.track, "LEFT", 0, 0) end
            piece:SetWidth(math.max(1, value / total * INNER))
            piece:Show()
            anchor = piece
        else
            piece:Hide()
        end
    end
    if has then loot.total:SetText(SA_MeterGold.CoinText(total)) end
    local items = data.items or {}
    for index, line in ipairs(loot.items) do
        local item = has and items[index]
        if item then
            line:SetText(item[1] .. ((item[4] or 1) > 1 and ("  x" .. item[4]) or ""))
            line:SetTextColor(qualityColor(item[3]))
            line:Show()
        else
            line:Hide()
        end
    end
    if not has then return LABEL + 14 end
    return LABEL + LOOT_BAR + 22 + #items * LOOT_ROW
end

local function buildPartyPane(content, pane)
    pane.party = buildParty(content, pane)
    pane.awards = buildAwards(content, pane)
end

local function fillPartyPane(_, pane, data)
    local y = 0
    if View.SectionOn("Party") then y = place(pane, pane.party, y, fillParty(pane.party, data.party)) else pane.party:Hide() end
    if View.SectionOn("Awards") and #data.awards > 0 then place(pane, pane.awards, y, fillAwards(pane.awards, data.awards)) else pane.awards:Hide() end
end

local function buildYouPane(content, pane)
    pane.spells = buildSpells(content, pane)
    pane.mobs = buildMobs(content, pane)
    pane.loot = buildLoot(content, pane)
end

local function fillYouPane(_, pane, data)
    local y = 0
    if View.SectionOn("Spells") and #data.spells > 0 then y = place(pane, pane.spells, y, fillSpells(pane.spells, data.spells, data.spellTotal or 0)) else pane.spells:Hide() end
    if View.SectionOn("Mobs") and (#data.dealt > 0 or #data.taken > 0) then y = place(pane, pane.mobs, y, fillMobs(pane.mobs, data.dealt, data.taken)) else pane.mobs:Hide() end
    if View.SectionOn("Loot") then place(pane, pane.loot, y, fillLoot(pane.loot, data.loot)) else pane.loot:Hide() end
end

local PANES = {
    run = { build = buildRun, fill = fillRun },
    party = { build = buildPartyPane, fill = fillPartyPane },
    you = { build = buildYouPane, fill = fillYouPane },
}
View.PANES = PANES

local function paneFor(content, key)
    local pane = content.panes[key]
    if pane then return pane end
    pane = CreateFrame("Frame", nil, content)
    pane:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -View.BODY_TOP)
    pane:SetSize(Debrief.WIDTH, BODY_H)
    pane.fillId = 0
    PANES[key].build(content, pane)
    content.panes[key] = pane
    return pane
end

function View.Show(content, key)
    if not (key and PANES[key]) then return nil end
    content.tab = key
    for other, pane in pairs(content.panes) do
        if other ~= key then pane:Hide() end
    end
    local pane = paneFor(content, key)
    if pane.fillId ~= content.fillId then
        pane.fillId = content.fillId
        PANES[key].fill(content, pane, content.data)
    end
    pane:Show()
    local buttons = content.tabs.buttons
    for index = 1, #View.TABS do DK.lit(buttons[index], View.TABS[index].key == key) end
    return pane
end

function View.Build(content)
    content.panes, content.fillId, content.tab = {}, 0, "run"
    buildHero(content)
    buildTabs(content)
end

function View.Fill(content, session)
    local data = Run.Build(session, store())
    content.data = data
    content.fillId = content.fillId + 1
    fillHero(content, data.head)
    View.Show(content, layoutTabs(content))
    return View.HEIGHT, DK.when(data.head.finish)
end

local settingsGen = 0

function View.Stamp(session)
    return settingsGen * 65536 + Run.Build(session, store()).version
end

Debrief.Register("run", { title = "Dungeon debrief", Build = View.Build, Fill = View.Fill, Stamp = View.Stamp })

local PILL_H, PILL_CREST, PILL_PIP, PILL_PIP_GAP, PILL_SECONDS = 24, 20, 6, 3, 120
local CIRCLE = "Interface\\AddOns\\SoundAlerter\\Textures\\circle"

local MinimapPill = SoundAlerter.MinimapPill
local Pill = { frame = nil, session = nil }
View.Pill = Pill

local function settingOn(key)
    local db = meterDb()
    return not db or db[key] ~= false
end
View.SettingOn = settingOn

local function dismissPill()
    MinimapPill.Drop(Pill.frame)
end

local function openFromPill()
    if Pill.session then SoundAlerter:ShowRunDebrief(Pill.session, true) end
end

local function initial(name)
    return name and name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
end

local function revealPill(frame)
    refont(frame, SoundAlerter.BarUtils:PixelsPerUnit(UIParent))
    local head = Run.Build(Pill.session, store()).head
    frame.letter:SetText(initial(head.name))
    frame.time:SetText(Clock(head.time))
    local pips = math.min(head.bosses, MAX_BOSSES)
    for index, pip in ipairs(frame.pips) do pip:SetShown(index <= pips) end
    local width = 3 + PILL_CREST + 7 + frame.time:GetStringWidth() + 8 + pips * (PILL_PIP + PILL_PIP_GAP) + 4 + MinimapPill.CLOSE_WIDTH
    frame:SetWidth(math.floor(width + 0.5))
end

local function buildPill()
    local frame = MinimapPill.New(PILL_H, PILL_SECONDS, openFromPill)
    frame.line:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
    local crest = frame:CreateTexture(nil, "ARTWORK")
    crest:SetTexture(CIRCLE)
    crest:SetSize(PILL_CREST, PILL_CREST)
    crest:SetPoint("LEFT", frame, "LEFT", 3, 0)
    tint(crest, GOLD)
    frame.crest = crest
    frame.letter = crisp(frame, frame, 10, Debrief.INK, "CENTER", Debrief.TITLE_FONT)
    frame.letter:SetPoint("CENTER", crest, "CENTER", 0, 0)
    frame.time = crisp(frame, frame, 12, COLOR.text)
    frame.time:SetPoint("LEFT", crest, "RIGHT", 7, 0)
    frame.pips = {}
    local anchor, gap = frame.time, 8
    for index = 1, MAX_BOSSES do
        local pip = frame:CreateTexture(nil, "ARTWORK")
        pip:SetTexture(CIRCLE)
        pip:SetSize(PILL_PIP, PILL_PIP)
        pip:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        pip:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        frame.pips[index] = pip
        anchor, gap = pip, PILL_PIP_GAP
    end
    frame.Reveal = revealPill
    return frame
end

function View.ShowPill(session)
    Pill.session = session
    Pill.frame = Pill.frame or buildPill()
    Debrief.Refill("run", session)
    MinimapPill.Show(Pill.frame)
end

function View.OnMeter(reason, session)
    if reason ~= "runleft" then return end
    if not (settingOn("debrief") and settingOn("debriefPill")) then return end
    if not Run.Eligible(session) then return end
    View.ShowPill(session)
end

local function latestRun()
    local meter = SoundAlerter.DamageMeter
    if not (meter and meter.addon) then return nil end
    return Run.Latest(meter:Store())
end

local function latestBG()
    local stats = SoundAlerter.Statistics
    local saved = stats and stats.GetBG and stats:GetBG()
    return saved and saved.history and saved.history[1]
end

View.OFF_TEXT = "The dungeon debrief is off. Turn it on in Displays > Damage Meter > Debrief."

function SoundAlerter:ShowDebrief(which)
    which = type(which) == "string" and which:lower():match("^%s*(%a*)") or ""
    if which == "bg" then return self:ShowBGDebrief() end
    local off = not settingOn("debrief")
    local run = not off and latestRun() or nil
    if which == "run" then
        if run then return self:ShowRunDebrief(run) end
        self:Print(off and View.OFF_TEXT or "No dungeon run with a boss kill recorded yet.")
        return false
    end
    local kind = Run.Newest(latestBG(), run)
    if kind == "run" then return self:ShowRunDebrief(run) end
    if kind == "bg" then return self:ShowBGDebrief() end
    self:Print(off and View.OFF_TEXT or "No debrief recorded yet.")
    return false
end

function View.Settings(changedKey)
    if changedKey == "debrief" and not settingOn("debrief") then
        dismissPill()
        Debrief.Hide("run")
    elseif changedKey == "debriefPill" and not settingOn("debriefPill") then
        dismissPill()
    elseif type(changedKey) == "string" and changedKey:find("^db%u") then
        settingsGen = settingsGen + 1
        local kind, session = Debrief.Shown()
        if kind == "run" then Debrief.Refill("run", session) end
    end
end

function SoundAlerter:ShowRunDebrief(session, toggle)
    if not (settingOn("debrief") and Run.Eligible(session)) then return false end
    return Debrief.Open("run", session, toggle)
end

SoundAlerter.RunDebrief = View
