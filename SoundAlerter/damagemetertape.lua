local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Kit = SoundAlerter.DamageMeterKit
local COLOR, Paint, Text = Kit.COLOR, Kit.Paint, Kit.Text

local Tape = {}

Tape.H, Tape.PAD, Tape.WHOLE_W, Tape.WHOLE_H = 82, 8, 66, 62
Tape.GAP, Tape.MAX_STEP, Tape.BAR_H, Tape.BASE, Tape.STRIP_H = 2, 44, 44, 20, 3
Tape.NUMBER_W, Tape.BOSS, Tape.RISE, Tape.TALL = 16, 7, 0.4, 14
Tape.METRIC = {
    damage = { "Damage", "DPS", COLOR.dmg, "damage" },
    healing = { "Healing", "HPS", COLOR.heal, "healing" },
    taken = { "Taken", "taken per second", COLOR.taken, "damage taken" },
}

local pulls = {}

function Tape.Unit(session)
    return session and session.kind == "run" and "Pull" or "Fight"
end

function Tape.DeathMark(mark, height)
    return height >= Tape.TALL and mark - 12 or mark + 11
end

function Tape.Every(step)
    if step >= Tape.NUMBER_W then return 1 end
    return step * 5 >= Tape.NUMBER_W + 4 and 5 or 10
end

local function Column(plot, i)
    local column = plot.columns[i]
    if column then return column end
    local style = plot.style
    column = CreateFrame(style.kind or "Frame", nil, plot.parent)
    column.bar = Paint(column, style.color, "ARTWORK")
    column.bar:SetPoint("BOTTOMLEFT", column, "BOTTOMLEFT", 0, style.base)
    column.track = Paint(column, style.track, "BORDER")
    column.track:SetHeight(Tape.STRIP_H)
    column.track:SetPoint("BOTTOMLEFT", column, "BOTTOMLEFT", 0, style.base - Tape.STRIP_H - 1)
    column.length = Paint(column, COLOR.muted, "ARTWORK")
    column.length:SetHeight(Tape.STRIP_H)
    column.length:SetPoint("BOTTOMLEFT", column, "BOTTOMLEFT", 0, style.base - Tape.STRIP_H - 1)
    column.number = style.Text(column, style.numberSize, COLOR.muted, "CENTER")
    column.number:SetPoint("BOTTOM", column, "BOTTOM", 0, style.numberY)
    column.boss = Kit.Diamond(column, style.boss)
    column.death = style.Text(column, style.deathSize, COLOR.white, "CENTER")
    column.death:SetText("x")
    if style.Made then style.Made(plot, column) end
    plot.columns[i] = column
    return column
end

local function Place(plot, column, index, x, width, every)
    column.index = index
    column:ClearAllPoints()
    column:SetPoint("BOTTOMLEFT", plot.parent, "BOTTOMLEFT", x, plot.style.y or 0)
    column:SetSize(width, plot.style.height)
    column.track:SetWidth(width)
    column.number:SetText(index % every == 0 and tostring(index) or "")
    column:Show()
end

local function Mark(column, region, shown, y)
    region:SetShown(shown)
    if not shown then return end
    region:ClearAllPoints()
    region:SetPoint("CENTER", column, "BOTTOM", 0, y)
end

function Tape.Plot(parent, style)
    return { parent = parent, style = style, columns = {} }
end

function Tape.Fill(plot, list, room, before, running)
    local style, n = plot.style, #list
    local total = n + (running and 1 or 0)
    local step = total > 0 and math.min(Tape.MAX_STEP, room / total) or 0
    local _, top, _, longest = Model.PullLayout(list, step * n, Tape.GAP)
    local every = Tape.Every(step)
    for i = 1, n do
        local pull, column = list[i], Column(plot, i)
        local height = top > 0 and math.max(1, (pull.v or pull.d) / top * style.barHeight) or 1
        column.pull = pull
        Place(plot, column, before + i, pull.x, pull.w, every)
        column.bar:SetSize(pull.w, height)
        column.bar:Show()
        column.length:SetWidth(pull.lw)
        column.length:Show()
        local mark, boss = style.base + height + 6, pull.boss and true or false
        Mark(column, column.boss, boss, mark)
        Mark(column, column.death, (pull.deaths or 0) > 0, boss and Tape.DeathMark(mark, height) or mark)
        if style.Dress then style.Dress(plot, column, pull) end
    end
    local last
    if running then
        last = Column(plot, total)
        last.pull = nil
        Place(plot, last, before + total, n * step, math.max(2, step - Tape.GAP), 1)
        last.bar:Hide() last.length:Hide() last.boss:Hide() last.death:Hide()
    end
    for i = total + 1, #plot.columns do plot.columns[i]:Hide() end
    return longest, last
end

local function Tip(button)
    local tape, pull = button.tape, button.pull
    button.hl:Show()
    if not GameTooltip then return end
    local gold = COLOR.gold
    local function Pair(left, right) GameTooltip:AddDoubleLine(left, right, gold[1], gold[2], gold[3], 1, 1, 1) end
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    if not pull then
        GameTooltip:AddLine(tape.unit .. " " .. button.index, 1, 1, 1)
        GameTooltip:AddLine("Running now. Its height is fixed, because the game hides the numbers until the fight ends.", 0.6, 0.65, 0.72, true)
        GameTooltip:Show()
        return
    end
    GameTooltip:AddLine(tape.unit .. " " .. button.index .. ": " .. (pull.name or "Unknown"), 1, 1, 1)
    if pull.boss then GameTooltip:AddLine("Boss", gold[1], gold[2], gold[3]) end
    local metric = Tape.METRIC[tape.metric]
    local column = Model.METRIC_COLUMN[tape.metric]
    local seconds = math.max(1, pull.s)
    Pair("Length", Model.Clock(pull.s))
    if tape.group and pull.party and #pull.party > 0 then
        for _, member in ipairs(pull.party) do
            local value = member[column] or 0
            if value > 0 then
                local r, g, b = Kit.ClassColor(member[2])
                local share = pull.v > 0 and value / pull.v or 0
                GameTooltip:AddDoubleLine(member[1], Kit.Num(value) .. "  " .. Kit.Num(value / seconds) .. " " .. metric[2] .. "  " .. Kit.Percent(share), r, g, b, 1, 1, 1)
            end
        end
    else
        Pair(metric[1], Kit.Num(pull.v))
        Pair(metric[2], Kit.Num(pull.v / seconds))
    end
    if pull.deaths and pull.deaths > 0 then Pair("Deaths", tostring(pull.deaths)) end
    if pull.s < Model.MIN_SECONDS then GameTooltip:AddLine("Under " .. Model.MIN_SECONDS .. " s: counts in totals only", 0.6, 0.65, 0.72) end
    GameTooltip:Show()
end

local function Leave(button)
    button.hl:Hide()
    if GameTooltip then GameTooltip:Hide() end
end

local function Made(plot, button)
    local tape = plot.tape
    button.tape = tape
    button.band = Paint(button, { 1, 1, 1, 0.1 })
    button.band:SetAllPoints()
    button.hl = Paint(button, COLOR.hover)
    button.hl:SetAllPoints()
    button.hl:Hide()
    button:SetScript("OnEnter", Tip)
    button:SetScript("OnLeave", Leave)
    button:SetScript("OnClick", function(self) if self.pull then tape.window:PickPull(self.pull.fight) end end)
end

local function Dress(plot, button, pull)
    local tape = plot.tape
    local on = pull.fight == tape.selected
    button.band:SetShown(on)
    Kit.Tint(button.bar, on and COLOR.accent or Tape.METRIC[tape.metric][3], on and 1 or 0.78)
    Kit.Ink(button.number, on and COLOR.white or COLOR.muted)
end

local STYLE = {
    kind = "Button", color = COLOR.dmg, track = COLOR.row, base = Tape.BASE, barHeight = Tape.BAR_H, height = Tape.H - 2, y = 1,
    numberSize = 10, numberY = 3, deathSize = 11, boss = Tape.BOSS, Text = Text, Made = Made, Dress = Dress,
}

local function Rise(button)
    local group = button.rise
    if not group then
        group = button.bar:CreateAnimationGroup()
        local grow = group:CreateAnimation("Scale")
        grow:SetScaleFrom(1, 0.01)
        grow:SetScaleTo(1, 1)
        grow:SetOrigin("BOTTOM", 0, 0)
        grow:SetDuration(Tape.RISE)
        if grow.SetSmoothing then grow:SetSmoothing("OUT") end
        button.rise = group
    end
    group:Stop()
    group:Play()
end

function Tape.Build(window, parent, width)
    local tape = CreateFrame("Frame", nil, parent)
    tape:SetSize(width, Tape.H)
    tape.window = window
    Paint(tape, { 0, 0, 0, 0.22 }):SetAllPoints()
    local under = Paint(tape, COLOR.line, "BORDER")
    under:SetPoint("BOTTOMLEFT") under:SetPoint("BOTTOMRIGHT") under:SetHeight(1)
    local whole = CreateFrame("Button", nil, tape)
    whole:SetSize(Tape.WHOLE_W, Tape.WHOLE_H)
    whole:SetPoint("LEFT", tape, "LEFT", Tape.PAD, 0)
    whole.back = Paint(whole, COLOR.row)
    whole.back:SetAllPoints()
    whole.edges = Kit.Edges(whole)
    whole.name = Text(whole, 11, COLOR.text, "CENTER")
    whole.name:SetPoint("BOTTOM", whole, "CENTER", 0, 1)
    whole.rate = Text(whole, 10, COLOR.muted, "CENTER")
    whole.rate:SetPoint("TOP", whole, "CENTER", 0, -2)
    whole:SetScript("OnClick", function() window:PickPull(nil) end)
    tape.whole = whole
    local plot = CreateFrame("Frame", nil, tape)
    plot:SetPoint("TOPLEFT", tape, "TOPLEFT", Tape.PAD + Tape.WHOLE_W + 7, 0)
    tape.plotW = width - Tape.PAD * 2 - Tape.WHOLE_W - 7
    plot:SetSize(tape.plotW, Tape.H)
    tape.blocks = Tape.Plot(plot, STYLE)
    tape.blocks.tape, tape.columns = tape, tape.blocks.columns
    tape.outline = Kit.Edges(plot)
    for _, edge in ipairs(tape.outline) do
        edge:ClearAllPoints()
        edge:Hide()
    end
    tape.empty = Text(plot, 11, COLOR.dim, "LEFT")
    tape.empty:SetPoint("LEFT", plot, "LEFT", 2, 0)
    tape.empty:SetText("No fights yet. Each fight you finish becomes a block here.")
    tape.unit, tape.metric = "Fight", "damage"
    return tape
end

local function Outline(tape, button)
    local accent, shown = COLOR.accent, button ~= nil
    local width = shown and button:GetWidth() or 0
    for i, edge in ipairs(tape.outline) do
        edge:SetShown(shown)
        if shown then
            edge:SetVertexColor(accent[1], accent[2], accent[3], 1)
            edge:ClearAllPoints()
            local x = i == 4 and width - 1 or 0
            local y = Tape.BASE + (i == 1 and Tape.BAR_H - 1 or 0)
            edge:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", x, y)
            if i <= 2 then edge:SetSize(width, 1) else edge:SetSize(1, Tape.BAR_H) end
        end
    end
end

function Tape.Draw(tape, session, metric, group, selected, live, fresh)
    local count = session and session.count or 0
    local key = table.concat({ tostring(session), count, session and session.lastAt or 0, metric, tostring(group), tostring(selected), tostring(live), COLOR.accent[1], COLOR.accent[2] }, ":")
    if key == tape.key then return false end
    tape.key, tape.metric, tape.group, tape.unit = key, metric, group, Tape.Unit(session)
    local list = pulls
    if session then Model.Pulls(session, list, metric, not group) else for i = #list, 1, -1 do list[i] = nil end end
    local n = #list
    tape.selected = not live and selected or nil
    local _, running = Tape.Fill(tape.blocks, list, tape.plotW, count - n, live)
    if running then
        running.band:Hide()
        running.number:SetTextColor(1, 1, 1)
    end
    Outline(tape, running)
    local whole, on = tape.whole, selected == nil and not live
    local back = on and COLOR.accent or COLOR.row
    whole.back:SetVertexColor(back[1], back[2], back[3], on and 1 or back[4])
    local ink = on and Kit.INK or COLOR.text
    whole.name:SetTextColor(ink[1], ink[2], ink[3])
    ink = on and Kit.INK or COLOR.muted
    whole.rate:SetTextColor(ink[1], ink[2], ink[3])
    whole.name:SetText(session and session.kind == "run" and "Whole run" or "All fights")
    whole.rate:SetText(count > 0 and Kit.Num(Model.Average(session)) .. " dps" or "-")
    tape.empty:SetShown(n == 0 and not live)
    if fresh and n > 0 then Rise(tape.columns[n]) end
    return true
end

SoundAlerter.DamageMeterTape = Tape
