local SoundAlerter = SoundAlerter
local Meter = SA_MeterModel
local Run = SA_RunDebrief
local FX = SA_MenuFX
local Kit = SoundAlerter.Page.Kit
local COLOR = Kit.COLOR
local Debrief = SoundAlerter.DebriefFrame
local DK = Debrief.Kit
local crisp, flat, shade, grow, sectionLabel, recessed, place = DK.crisp, DK.flat, DK.shade, DK.grow, DK.sectionLabel, DK.recessed, DK.place
local Clock, Short = Meter.Clock, Meter.ShortNumber

local View = {}

local PAD, HEAD, LABEL, INNER = Debrief.PAD, Debrief.HEAD, Debrief.LABEL, Debrief.INNER
local DIM, GREY = Debrief.DIM, Debrief.GREY
local TITLE_FONT = Debrief.TITLE_FONT
local HERO_H, TABS_H, BODY_H = 84, 26, 420
local TAB_W, TAB_GAP = 64, 12
View.HEIGHT = HEAD + HERO_H + TABS_H + BODY_H + PAD
View.BODY_TOP = HEAD + HERO_H + TABS_H

local COLS_H, COL_GAP, LEN_H, DOT, AXIS_H = 70, 2, 3, 4, 14
local LINE_H = LABEL + COLS_H + LEN_H + 3 + AXIS_H
local BOSS_ROW, MAX_BOSSES = 18, 8
local HIST_ROW, HIST_BAR = 26, 6
local DPS_W, TIME_W, CHIP_W = 64, 40, 48

local GOLD = { 1, 0.82, 0 }
local GOOD = { 0.24, 0.86, 0.52 }
local LOSS = { 1, 0.36, 0.36 }
local WHITE = { 1, 1, 1 }
local GOOD_FILL, LOSS_FILL, PLAIN_FILL = { 0.09, 0.22, 0.15 }, { 0.25, 0.09, 0.09 }, { 0.14, 0.16, 0.2 }
local COL_TOP, COL_BOTTOM = { 1, 0.70, 0.36 }, { 0.66, 0.29, 0 }
local BOSS_TOP, BOSS_BOTTOM = { 1, 0.886, 0.478 }, { 0.659, 0.463, 0 }
local BAR_TOP, BAR_BOTTOM = { 1, 0.69, 0.4 }, { 0.78, 0.35, 0 }
local OLD_TOP, OLD_BOTTOM = { 0.56, 0.85, 1 }, { 0.16, 0.5, 0.72 }
local LEN_FILL = { 0.6, 0.63, 0.7 }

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

local function chip(owner, parent, units, color)
    local text = crisp(owner, parent, units, color)
    local fill = flat(parent, "ARTWORK")
    fill:SetPoint("TOPLEFT", text, "TOPLEFT", -4, 2)
    fill:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 4, -2)
    text.fill = fill
    return text
end

local function paintChip(text, color, fill)
    text:SetTextColor(color[1], color[2], color[3])
    text.fill:SetVertexColor(fill[1], fill[2], fill[3], 0.9)
end

local function buildHero(content)
    local top = HEAD + 8
    content.place = crisp(content, content, 9.5, DIM)
    content.place:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -top)
    content.time = crisp(content, content, 30, WHITE, "LEFT", TITLE_FONT)
    content.time:SetPoint("TOPLEFT", content.place, "BOTTOMLEFT", 0, -4)
    content.change = chip(content, content, 12, GOOD)
    content.change:SetPoint("LEFT", content.time, "RIGHT", 12, 0)
    content.new = crisp(content, content, 9.5, GOLD)
    content.new:SetPoint("LEFT", content.change, "RIGHT", 10, 0)
    content.new:SetText("NEW")
    local chips = {}
    local anchor
    for index = 1, 4 do
        local item = chip(content, content, 10.5, COLOR.text)
        if anchor then
            item:SetPoint("LEFT", anchor, "RIGHT", 13, 0)
        else
            item:SetPoint("TOPLEFT", content.time, "BOTTOMLEFT", 4, -9)
        end
        paintChip(item, COLOR.text, PLAIN_FILL)
        chips[index] = item
        anchor = item
    end
    content.chips = chips
end

local function fillHero(content, head)
    local when = head.finish and date and date("%b %d, %H:%M", head.finish) or nil
    content.place:SetText(string.upper(head.name or "Dungeon") .. (when and ("  ·  " .. when) or ""))
    content.time:SetText(Clock(head.time))
    if head.change then
        content.change:SetText(signed(head.change) .. " vs best")
        if head.change <= 0 then paintChip(content.change, GOOD, GOOD_FILL) else paintChip(content.change, LOSS, LOSS_FILL) end
    else
        content.change:SetText("first run")
        paintChip(content.change, GREY, PLAIN_FILL)
    end
    content.new:SetShown(head.isNew == true)
    local chips = content.chips
    chips[1]:SetText(head.pulls .. (head.pulls == 1 and " pull" or " pulls"))
    chips[2]:SetText(head.bosses .. (head.bosses == 1 and " boss" or " bosses"))
    paintChip(chips[2], GOLD, PLAIN_FILL)
    chips[3]:SetText(head.deaths .. (head.deaths == 1 and " death" or " deaths"))
    if head.deaths > 0 then paintChip(chips[3], LOSS, PLAIN_FILL) else paintChip(chips[3], COLOR.text, PLAIN_FILL) end
    chips[4]:SetText(Short(head.dps) .. " DPS")
end

local function selectTab(button)
    View.Show(button.content, button.key)
end

local function buildTabs(content)
    local bar = CreateFrame("Frame", nil, content)
    bar:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -(HEAD + HERO_H))
    bar:SetPoint("TOPRIGHT", content, "TOPRIGHT", -1, -(HEAD + HERO_H))
    bar:SetHeight(TABS_H)
    local rule = flat(bar, "BORDER")
    rule:SetVertexColor(1, 1, 1, 0.08)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    local underline = flat(bar, "OVERLAY")
    underline:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    underline:SetHeight(2)
    bar.underline = underline
    bar.buttons = {}
    for index, tab in ipairs(View.TABS) do
        local button = CreateFrame("Button", nil, bar)
        button:SetSize(TAB_W, TABS_H)
        button.key, button.content = tab.key, content
        button.label = crisp(content, button, 12.5, GREY, "CENTER")
        button.label:SetAllPoints(button)
        button.label:SetText(tab.label)
        button:SetScript("OnClick", selectTab)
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
    local x, first, current = PAD - 1, nil, nil
    for index, tab in ipairs(View.TABS) do
        local button = content.tabs.buttons[index]
        if visibleTab(tab) then
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", content.tabs, "BOTTOMLEFT", x, 0)
            button:Show()
            x = x + TAB_W + TAB_GAP
            first = first or tab.key
            if tab.key == content.tab then current = tab.key end
        else
            button:Hide()
        end
    end
    return current or first
end

local function buildTimeline(owner, pane)
    local line = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, line)
    line.label:SetText("PULLS")
    line.cols, line.dots, line.lens, line.tracks = {}, {}, {}, {}
    line.first = crisp(owner, line, 9.5, DIM)
    line.first:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
    line.legend = crisp(owner, line, 9.5, GOLD, "CENTER")
    line.legend:SetPoint("BOTTOM", line, "BOTTOM", 0, 0)
    line.legend:SetText("gold = boss  ·  red dot = death")
    line.last = crisp(owner, line, 9.5, DIM, "RIGHT")
    line.last:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, 0)
    return line
end

local function column(owner, line, index)
    local col = line.cols[index]
    if col then return col end
    col = flat(line, "ARTWORK")
    grow(owner, col, "BOTTOM")
    line.cols[index] = col
    local dot = flat(line, "OVERLAY")
    dot:SetVertexColor(LOSS[1], LOSS[2], LOSS[3], 1)
    dot:SetSize(DOT, DOT)
    line.dots[index] = dot
    local track = flat(line, "ARTWORK")
    track:SetVertexColor(1, 1, 1, 0.1)
    track:SetHeight(LEN_H)
    line.tracks[index] = track
    local len = flat(line, "OVERLAY")
    len:SetVertexColor(LEN_FILL[1], LEN_FILL[2], LEN_FILL[3], 1)
    len:SetHeight(LEN_H)
    line.lens[index] = len
    return col
end

local function fillTimeline(owner, line, pulls)
    local n = #pulls
    local _, top = Meter.PullLayout(pulls, INNER, COL_GAP)
    local base = AXIS_H + 3 + LEN_H
    local longest = 0
    for i = 1, n do
        local pull = pulls[i]
        if pull.s > longest then longest = pull.s end
        local col = column(owner, line, i)
        local value = pull.v or pull.d
        local height = math.max(1, top > 0 and value / top * COLS_H or 1)
        col:ClearAllPoints()
        col:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", pull.x, base)
        col:SetSize(pull.w, height)
        if pull.boss then shade(col, "VERTICAL", BOSS_BOTTOM, BOSS_TOP) else shade(col, "VERTICAL", COL_BOTTOM, COL_TOP) end
        col:Show()
        local dot = line.dots[i]
        if (pull.deaths or 0) > 0 then
            dot:ClearAllPoints()
            dot:SetPoint("BOTTOM", col, "TOP", 0, 2)
            dot:Show()
        else
            dot:Hide()
        end
        local track, len = line.tracks[i], line.lens[i]
        track:ClearAllPoints()
        track:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", pull.x, AXIS_H + 3)
        track:SetWidth(pull.w)
        track:Show()
        len:ClearAllPoints()
        len:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
        len:SetWidth(pull.lw)
        len:Show()
    end
    for i = n + 1, #line.cols do
        line.cols[i]:Hide()
        line.dots[i]:Hide()
        line.tracks[i]:Hide()
        line.lens[i]:Hide()
    end
    line.first:SetText(n > 0 and "Pull 1" or "")
    line.last:SetText(n > 0 and ("Pull " .. n .. " / " .. Clock(longest)) or "")
    return LINE_H
end

local function buildBosses(owner, pane)
    local bosses = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, bosses)
    bosses.label:SetText("BOSSES")
    bosses.rows = {}
    for index = 1, MAX_BOSSES do
        local row = CreateFrame("Frame", nil, bosses)
        row:SetSize(INNER, BOSS_ROW)
        row:SetPoint("TOPLEFT", bosses, "TOPLEFT", 0, -(LABEL + (index - 1) * BOSS_ROW))
        local rule = flat(row, "BACKGROUND")
        rule:SetVertexColor(1, 1, 1, 0.05)
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        rule:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.change = chip(owner, row, 10.5, GOOD)
        row.change:SetJustifyH("CENTER")
        row.change:SetWidth(CHIP_W - 8)
        row.change:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.time = crisp(owner, row, 11, COLOR.text, "RIGHT")
        row.time:SetWidth(TIME_W)
        row.time:SetPoint("RIGHT", row, "RIGHT", -(CHIP_W + 6), 0)
        row.dps = crisp(owner, row, 10.5, GREY, "RIGHT")
        row.dps:SetWidth(DPS_W)
        row.dps:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
        row.name = crisp(owner, row, 11.5, GOLD)
        row.name:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.note = crisp(owner, row, 9.5, LOSS)
        row.note:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
        row.note:SetPoint("RIGHT", row.dps, "LEFT", -4, 0)
        bosses.rows[index] = row
    end
    return bosses
end

local function bossNote(row)
    local parts = ""
    if row.wipes > 0 then parts = row.wipes .. (row.wipes == 1 and " wipe" or " wipes") end
    if row.deaths > 0 then parts = parts .. (parts ~= "" and " · " or "") .. row.deaths .. (row.deaths == 1 and " death" or " deaths") end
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
                if data.change <= 0 then paintChip(row.change, GOOD, GOOD_FILL) else paintChip(row.change, LOSS, LOSS_FILL) end
            else
                row.change:SetText("first")
                paintChip(row.change, GREY, PLAIN_FILL)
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
    hist.rows = {}
    for index = 1, #Run.HISTORY do
        local row = CreateFrame("Frame", nil, hist)
        row:SetSize(INNER, HIST_ROW)
        row:SetPoint("TOPLEFT", hist, "TOPLEFT", 0, -(LABEL + (index - 1) * HIST_ROW))
        row.label = crisp(owner, row, 10.5, GREY)
        row.label:SetWidth(76)
        row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
        row.value = crisp(owner, row, 12, COLOR.text)
        row.value:SetPoint("LEFT", row.label, "RIGHT", 4, 0)
        row.new = crisp(owner, row, 9, GOLD)
        row.new:SetPoint("LEFT", row.value, "RIGHT", 8, 0)
        row.new:SetText("NEW")
        row.best = crisp(owner, row, 9.5, DIM, "RIGHT")
        row.best:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -2)
        local track = recessed(row, INNER, HIST_BAR)
        track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 4)
        row.bar = flat(row, "OVERLAY")
        row.bar:SetHeight(HIST_BAR)
        row.bar:SetPoint("LEFT", track, "LEFT", 0, 0)
        grow(owner, row.bar, "LEFT")
        hist.rows[index] = row
    end
    return hist
end

local function fillHistory(hist, list, dungeon)
    hist.label:SetText("VS YOUR " .. string.upper(dungeon or "DUNGEON") .. " RUNS")
    for index = 1, #hist.rows do
        local row, data = hist.rows[index], list[index]
        if data then
            local format = HIST_FORMAT[data.label] or Short
            row.label:SetText(data.label)
            row.value:SetText(format(data.now))
            row.new:SetShown(data.isNew == true)
            if data.best then
                row.best:SetText("best " .. format(data.best) .. " · " .. math.floor(data.ratio * 100 + 0.5) .. "%")
            else
                row.best:SetText("first run")
            end
            row.bar:SetWidth(math.max(1, data.ratio * INNER))
            if data.isNew or not data.best then shade(row.bar, "VERTICAL", BAR_BOTTOM, BAR_TOP) else shade(row.bar, "VERTICAL", OLD_BOTTOM, OLD_TOP) end
            row:Show()
        else
            row:Hide()
        end
    end
    return LABEL + #list * HIST_ROW
end

local function buildRun(content, pane)
    pane.line = buildTimeline(content, pane)
    pane.bosses = buildBosses(content, pane)
    pane.hist = buildHistory(content, pane)
end

local function fillRun(content, pane, data)
    local y = 0
    if View.SectionOn("Timeline") then y = place(pane, pane.line, y, fillTimeline(content, pane.line, data.pulls)) else pane.line:Hide() end
    if View.SectionOn("Bosses") then y = place(pane, pane.bosses, y, fillBosses(pane.bosses, data.bosses)) else pane.bosses:Hide() end
    if View.SectionOn("History") then place(pane, pane.hist, y, fillHistory(pane.hist, data.history, data.head.name)) else pane.hist:Hide() end
end

local ROLE_TEXTURE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
    tank = { 0, 19 / 64, 22 / 64, 41 / 64 },
    heal = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
    dps = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
local PARTY_ROW, PARTY_HEAD, MAX_PARTY, NAME_W, ROLE_ICON = 20, 16, 8, 132, 14
local PARTY_COLUMNS = {
    { field = "damage", label = "DMG", width = 62 },
    { field = "healing", label = "HEAL", width = 62 },
    { field = "taken", label = "TAKEN", width = 62 },
    { field = "interrupts", label = "KICKS", width = 44, count = true },
    { field = "dispels", label = "DISP", width = 44, count = true },
    { field = "deaths", label = "DTH", width = 40, count = true },
}
local ME_WASH = { 1, 0.82, 0 }
local AWARD_H, AWARD_ICON = 72, 24
local AWARD_COLORS = {
    damage = { 1, 0.49, 0.04 }, interrupts = { 0.31, 0.76, 0.97 }, healing = { 0.24, 0.86, 0.52 },
    taken = { 0.78, 0.61, 0.43 }, dispels = { 0.71, 0.55, 1 },
}
local AWARD_UNITS = { interrupts = " kicks", dispels = " dispels", taken = " taken" }
local DONUT, RING_SEGMENTS = 92, 120
local WEDGE = "Interface\\AddOns\\SoundAlerter\\Textures\\debrief_wedge"
local SLICE_COLORS = { { 1, 0.49, 0.04 }, { 0.31, 0.76, 0.97 }, { 0.24, 0.86, 0.52 }, { 1, 0.82, 0 }, { 0.71, 0.55, 1 } }
local OTHER_RING = { 0.2, 0.22, 0.27 }
local LEGEND_ROW, SWATCH = 17, 8
local MOB_ROW, MOB_BAR, MOB_GAP = 24, 5, 14
local MOB_W = (INNER - MOB_GAP) / 2
local DEALT_TOP, DEALT_BOTTOM = { 1, 0.69, 0.4 }, { 0.78, 0.35, 0 }
local TAKEN_TOP, TAKEN_BOTTOM = { 1, 0.6, 0.6 }, { 0.7, 0.19, 0.19 }
local LOOT_BAR, LOOT_ROW = 10, 16
local LOOT_PARTS = { { "coins", "Coins", { 1, 0.82, 0 } }, { "quest", "Quest", { 0.24, 0.86, 0.52 } }, { "itemValue", "Items", { 0.31, 0.76, 0.97 } }, { "other", "Other", { 0.6, 0.63, 0.7 } } }

local function count(value)
    return tostring(math.floor((value or 0) + 0.5))
end

local function buildParty(owner, pane)
    local party = CreateFrame("Frame", nil, pane)
    sectionLabel(owner, party)
    party.label:SetText("PARTY  ·  RANKED BY ROLE")
    party.heads = {}
    local x = NAME_W
    for index, col in ipairs(PARTY_COLUMNS) do
        local head = crisp(owner, party, 9, DIM, "RIGHT")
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
        row.wash:SetVertexColor(ME_WASH[1], ME_WASH[2], ME_WASH[3], 0.08)
        local rule = flat(row, "BORDER")
        rule:SetVertexColor(1, 1, 1, 0.05)
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        rule:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.role = row:CreateTexture(nil, "ARTWORK")
        row.role:SetTexture(ROLE_TEXTURE)
        row.role:SetSize(ROLE_ICON, ROLE_ICON)
        row.role:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.name = crisp(owner, row, 11.5, COLOR.text)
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
    awards.label:SetText("AWARDS")
    awards.badges = {}
    local width = INNER / #Run.AWARDS
    for index = 1, #Run.AWARDS do
        local badge = CreateFrame("Frame", nil, awards)
        badge:SetSize(width, AWARD_H)
        badge:SetPoint("TOPLEFT", awards, "TOPLEFT", (index - 1) * width, -LABEL)
        badge.edge = flat(badge, "ARTWORK")
        badge.edge:SetSize(AWARD_ICON + 4, AWARD_ICON + 4)
        badge.edge:SetPoint("TOP", badge, "TOP", 0, 0)
        badge.icon = badge:CreateTexture(nil, "OVERLAY")
        badge.icon:SetSize(AWARD_ICON, AWARD_ICON)
        badge.icon:SetPoint("CENTER", badge.edge, "CENTER", 0, 0)
        badge.icon.class = false
        badge.title = crisp(owner, badge, 9, DIM, "CENTER")
        badge.title:SetPoint("TOP", badge.edge, "BOTTOM", 0, -4)
        badge.title:SetWidth(width - 4)
        badge.who = crisp(owner, badge, 11, COLOR.text, "CENTER")
        badge.who:SetPoint("TOP", badge.title, "BOTTOM", 0, -2)
        badge.who:SetWidth(width - 4)
        badge.value = crisp(owner, badge, 9.5, GREY, "CENTER")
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
            local color = AWARD_COLORS[award.field] or GOLD
            badge.edge:SetVertexColor(color[1], color[2], color[3], 1)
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
    spells.label:SetText("YOUR TOP SPELLS  ·  DAMAGE")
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
        row.value = crisp(owner, row, 10.5, GREY, "RIGHT")
        row.value:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.share = crisp(owner, row, 11, COLOR.text, "RIGHT")
        row.share:SetWidth(40)
        row.share:SetPoint("RIGHT", row, "RIGHT", -64, 0)
        row.name = crisp(owner, row, 11, COLOR.text)
        row.name:SetPoint("LEFT", row.swatch, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", row.share, "LEFT", -6, 0)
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

local function buildMobColumn(owner, parent, x, title, low, high)
    local column = { rows = {} }
    column.label = crisp(owner, parent, 9.5, DIM)
    column.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
    column.label:SetText(title)
    for index = 1, Run.MOBS do
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(MOB_W, MOB_ROW)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -(LABEL + (index - 1) * MOB_ROW))
        row.value = crisp(owner, row, 10.5, COLOR.text, "RIGHT")
        row.value:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.name = crisp(owner, row, 10.5, COLOR.text)
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
        local track = recessed(row, MOB_W, MOB_BAR)
        track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 4)
        row.bar = flat(row, "OVERLAY")
        row.bar:SetHeight(MOB_BAR)
        row.bar:SetPoint("LEFT", track, "LEFT", 0, 0)
        shade(row.bar, "VERTICAL", low, high)
        grow(owner, row.bar, "LEFT")
        column.rows[index] = row
    end
    return column
end

local function buildMobs(owner, pane)
    local mobs = CreateFrame("Frame", nil, pane)
    mobs.dealt = buildMobColumn(owner, mobs, 0, "YOU HIT HARDEST", DEALT_BOTTOM, DEALT_TOP)
    mobs.taken = buildMobColumn(owner, mobs, MOB_W + MOB_GAP, "HIT YOU HARDEST", TAKEN_BOTTOM, TAKEN_TOP)
    return mobs
end

local function fillMobColumn(column, list)
    local top = list[1] and list[1][2] or 0
    for index, row in ipairs(column.rows) do
        local entry = list[index]
        if entry then
            row.name:SetText(entry[1])
            row.value:SetText(Short(entry[2]))
            row.bar:SetWidth(math.max(1, top > 0 and entry[2] / top * MOB_W or 1))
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
    loot.label:SetText("LOOT & GOLD")
    loot.track = recessed(loot, INNER, LOOT_BAR)
    loot.track:SetPoint("TOPLEFT", loot, "TOPLEFT", 0, -LABEL)
    loot.parts, loot.keys = {}, {}
    local anchor
    for index, part in ipairs(LOOT_PARTS) do
        local piece = flat(loot, "OVERLAY")
        piece:SetHeight(LOOT_BAR)
        piece:SetVertexColor(part[3][1], part[3][2], part[3][3], 1)
        loot.parts[index] = piece
        local key = crisp(owner, loot, 9.5, part[3])
        if anchor then key:SetPoint("LEFT", anchor, "RIGHT", 12, 0) else key:SetPoint("TOPLEFT", loot.track, "BOTTOMLEFT", 0, -5) end
        key:SetText(part[2])
        loot.keys[index] = key
        anchor = key
    end
    loot.total = crisp(owner, loot, 11, COLOR.text, "RIGHT")
    loot.total:SetPoint("TOPRIGHT", loot.track, "BOTTOMRIGHT", 0, -4)
    loot.empty = crisp(owner, loot, 11, GREY)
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
            line:SetText("[" .. item[1] .. "]" .. ((item[4] or 1) > 1 and ("  x" .. item[4]) or ""))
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
    local underline, buttons = content.tabs.underline, content.tabs.buttons
    for index, tab in ipairs(View.TABS) do
        local button = buttons[index]
        local on = tab.key == key
        local color = on and GOLD or GREY
        button.label:SetTextColor(color[1], color[2], color[3])
        if on then
            underline:ClearAllPoints()
            underline:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
            underline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
        end
    end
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
    return View.HEIGHT, data.head.name or ""
end

local settingsGen = 0

function View.Stamp(session)
    return settingsGen * 65536 + Run.Build(session, store()).version
end

Debrief.Register("run", { title = "DUNGEON DEBRIEF", Build = View.Build, Fill = View.Fill, Stamp = View.Stamp })

local PILL_H, PILL_CREST, PILL_PIP, PILL_PIP_GAP, PILL_CLOSE, PILL_LINE = 24, 20, 6, 3, 20, 2
local PILL_SECONDS, PILL_OFFSET_Y, PILL_DRAIN_END = 120, -22, 0.002
local PILL_FILL, PILL_EDGE = { 0.082, 0.094, 0.118 }, { 0.54, 0.39, 0.13 }
local CIRCLE = "Interface\\AddOns\\SoundAlerter\\Textures\\circle"
local CREST_INK = { 0.16, 0.11, 0 }

local Pill = { frame = nil, session = nil, timer = nil }
View.Pill = Pill

local function settingOn(key)
    local db = meterDb()
    return not db or db[key] ~= false
end
View.SettingOn = settingOn

local function dismissPill()
    if Pill.timer then
        Pill.timer:Cancel()
        Pill.timer = nil
    end
    local frame = Pill.frame
    if frame then
        frame.drain:Stop()
        frame:Hide()
        frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
end
View.DismissPill = dismissPill

local function openFromPill()
    if Pill.session then SoundAlerter:ShowRunDebrief(Pill.session, true) end
end

local function initial(name)
    return name and name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
end

local function buildPill()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:SetHeight(PILL_H)
    frame:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, PILL_OFFSET_Y)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame.texts, frame.ppu = {}, SoundAlerter.BarUtils:PixelsPerUnit(UIParent)
    local fill = flat(frame, "BACKGROUND")
    fill:SetAllPoints(frame)
    fill:SetVertexColor(PILL_FILL[1], PILL_FILL[2], PILL_FILL[3], 0.95)
    Kit.Outline(frame, PILL_EDGE)
    local crest = frame:CreateTexture(nil, "ARTWORK")
    crest:SetTexture(CIRCLE)
    crest:SetSize(PILL_CREST, PILL_CREST)
    crest:SetPoint("LEFT", frame, "LEFT", 3, 0)
    shade(crest, "VERTICAL", BOSS_BOTTOM, BOSS_TOP)
    frame.crest = crest
    frame.letter = crisp(frame, frame, 10, CREST_INK, "CENTER", TITLE_FONT)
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
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(PILL_CLOSE, PILL_H)
    close:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    local cross = crisp(frame, close, 12, COLOR.muted, "CENTER")
    cross:SetAllPoints(close)
    cross:SetText("x")
    close:SetScript("OnClick", dismissPill)
    frame.close = close
    local line = flat(frame, "OVERLAY")
    line:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
    line:SetHeight(PILL_LINE)
    line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    local drain = line:CreateAnimationGroup()
    local shrink = drain:CreateAnimation("Scale")
    shrink:SetDuration(PILL_SECONDS)
    shrink:SetScaleFrom(1, 1)
    shrink:SetScaleTo(PILL_DRAIN_END, 1)
    shrink:SetOrigin("LEFT", 0, 0)
    frame.line, frame.drain = line, drain
    frame:SetScript("OnClick", openFromPill)
    frame:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        View.RevealPill()
    end)
    frame:Hide()
    return frame
end

local function refontPill(frame)
    local ppu = SoundAlerter.BarUtils:PixelsPerUnit(UIParent)
    if frame.ppu == ppu then return end
    frame.ppu = ppu
    for _, label in ipairs(frame.texts) do SoundAlerter.BarUtils:CrispFont(label, label.crispUnits, ppu, label.crispFont) end
end

function View.RevealPill()
    local frame, session = Pill.frame, Pill.session
    if not (frame and session) then return end
    refontPill(frame)
    local head = Run.Build(session, store()).head
    frame.letter:SetText(initial(head.name))
    frame.time:SetText(Clock(head.time))
    local pips = math.min(head.bosses, MAX_BOSSES)
    for index, pip in ipairs(frame.pips) do pip:SetShown(index <= pips) end
    local width = 3 + PILL_CREST + 7 + frame.time:GetStringWidth() + 8 + pips * (PILL_PIP + PILL_PIP_GAP) + 4 + PILL_CLOSE
    frame:SetWidth(math.floor(width + 0.5))
    frame.drain:Stop()
    frame.drain:Play()
    frame:Show()
    if FX and FX.Appear then FX.Appear(frame) end
    if Pill.timer then Pill.timer:Cancel() end
    Pill.timer = C_Timer.NewTimer(PILL_SECONDS, dismissPill)
end

function View.ShowPill(session)
    Pill.session = session
    Pill.frame = Pill.frame or buildPill()
    Debrief.Refill("run", session)
    if InCombatLockdown() then
        Pill.frame:Hide()
        Pill.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    View.RevealPill()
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
