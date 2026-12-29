local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Kit = SoundAlerter.DamageMeterKit

local Graph = {}

Graph.LEFT = 26
Graph.TOP = 22
Graph.PLOT_H = 150
Graph.COLUMN_MIN = 6
Graph.COLUMNS = 60
Graph.PULL_GAP = 2
Graph.STRIP_Y, Graph.STRIP_H = 2, 2
Graph.AXIS_Y = 3
Graph.SEGMENT_CAP = 300
Graph.GRID = 4
Graph.RISE = 0.45
Graph.LINE_DELAY = 0.3
Graph.HOVER = 0.05
Graph.VIEWS = { { "time", "Session" }, { "pull", "Pulls" }, { "cmp", "Compare" } }
Graph.FLAT = "Interface\\Buttons\\WHITE8X8"
Graph.CIRCLE = "Interface\\AddOns\\SoundAlerter\\Textures\\circle"
Graph.HEAD, Graph.BEST, Graph.TREND_W = 5, 9, 1.2
Graph.PARTY_LINES, Graph.ME_W, Graph.PARTY_HEAD = 5, 2, 4
Graph.LEGEND_H, Graph.COMPARE_ROWS, Graph.COMPARE_GAP = 14, 6, 26
Graph.SUBS = {
    time = { { "me", "Me" }, { "party", "Party" } },
    pull = { { "damage", "Damage" }, { "healing", "Healing" }, { "taken", "Taken" } },
}
Graph.METRIC = {
    damage = { "damage", "DPS" },
    healing = { "healing", "HPS" },
    taken = { "damage taken", "DTPS" },
}

local COLOR = {
    grid = { 1, 1, 1, 0.06 },
    band = { 1, 1, 1, 0.06 },
    pve = { 0.851, 0.467, 0.086, 1 },
    pvp = { 0.224, 0.529, 0.898, 1 },
    short = { 0.357, 0.396, 0.463, 1 },
    line = { 0.906, 0.918, 0.941, 1 },
    boss = { 1, 0.82, 0, 1 },
    death = { 0.835, 0.318, 0.506, 1 },
    track = { 1, 1, 1, 0.045 },
    strip = { 1, 1, 1, 0.08 },
    average = { 0.906, 0.918, 0.941, 1 },
}
Graph.COLOR = COLOR

local function Paint(parent, color, layer)
    return Kit.Paint(parent, color, layer or "ARTWORK")
end

Graph.STEPS = { 1, 2, 2.5, 5, 10 }
Graph.FLAG_BOSS, Graph.FLAG_DEATH, Graph.FLAG_ROOM = 7, 5, 6
Graph.PORTRAIT = 10

function Graph.NiceTop(value)
    local parts = Graph.GRID - 1
    if value <= 0 then return parts * 10 end
    local raw = value / parts
    local scale = 10 ^ math.floor(math.log10(raw))
    for _, factor in ipairs(Graph.STEPS) do
        if factor * scale >= raw then return factor * scale * parts end
    end
    return 10 * scale * parts
end

local function Trim(text)
    return (text:gsub("%.0([km])$", "%1"))
end

function Graph.Short(value)
    if value >= 1000000 then return Trim(string.format("%.1fm", value / 1000000)) end
    if value >= 10000 then return math.floor(value / 1000 + 0.5) .. "k" end
    if value >= 1000 then return Trim(string.format("%.1fk", value / 1000)) end
    return tostring(math.floor(value + 0.5))
end

function Graph.NiceMax(value)
    if value <= 0 then return 40 end
    local step = 10 ^ math.floor(math.log10(value))
    for _, factor in ipairs({ 1, 2, 2.5, 4, 5, 8, 10 }) do
        if factor * step >= value then return factor * step end
    end
    return 10 * step
end

local function Take(pool, make)
    pool.used = pool.used + 1
    local item = pool[pool.used]
    if not item then
        item = make()
        pool[pool.used] = item
    end
    item:Show()
    return item
end

local function Release(pool)
    for i = 1, #pool do pool[i]:Hide() end
    pool.used = 0
end

function Graph.Build(window, body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    pane.window = window
    pane.views = {}
    for i, view in ipairs(Graph.VIEWS) do
        local button = CreateFrame("Button", nil, pane)
        button:SetSize(64, 15)
        button:SetPoint("TOPLEFT", pane, "TOPLEFT", (i - 1) * 68, 0)
        button.back = Paint(button, COLOR.track, "BACKGROUND")
        button.back:SetAllPoints()
        button.label = Kit.Text(button, 10, Kit.COLOR.muted, "CENTER")
        button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
        button.label:SetText(view[2])
        button.view = view[1]
        button:SetScript("OnClick", function() Graph.Select(pane, view[1]) end)
        pane.views[i] = button
    end
    pane.subs = {}
    for i = 1, 3 do
        local button = CreateFrame("Button", nil, pane)
        button:SetSize(50, 15)
        button:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -(3 - i) * 53, 0)
        button.back = Paint(button, COLOR.track, "BACKGROUND")
        button.back:SetAllPoints()
        button.label = Kit.Text(button, 10, Kit.COLOR.muted, "CENTER")
        button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
        button:SetScript("OnClick", function() Graph.Sub(pane, button.value) end)
        button:Hide()
        pane.subs[i] = button
    end
    pane.mode, pane.metric = "me", "damage"
    local plotW = width - Graph.LEFT
    pane.plotW = plotW
    local plot = CreateFrame("Frame", nil, pane)
    plot:SetPoint("TOPLEFT", pane, "TOPLEFT", Graph.LEFT, -Graph.TOP)
    plot:SetSize(plotW, Graph.PLOT_H)
    pane.plot = plot
    pane.grid, pane.gridLabels = {}, {}
    for i = 1, Graph.GRID do
        local line = Paint(plot, COLOR.grid, "BACKGROUND")
        line:SetHeight(1)
        line:SetWidth(plotW)
        pane.grid[i] = line
        local label = Kit.Text(pane, 10, Kit.COLOR.muted, "RIGHT")
        pane.gridLabels[i] = label
    end
    pane.marks = CreateFrame("Frame", nil, plot)
    pane.marks:SetAllPoints(plot)
    pane.lineLayer = CreateFrame("Frame", nil, plot)
    pane.lineLayer:SetAllPoints(plot)
    pane.band = Paint(plot, COLOR.band, "BACKGROUND")
    pane.band:SetHeight(Graph.PLOT_H)
    pane.band:Hide()
    pane.columns = { used = 0 }
    pane.heads = { used = 0 }
    pane.bestMark = pane.marks:CreateTexture(nil, "ARTWORK")
    pane.bestMark:SetTexture(Graph.CIRCLE)
    pane.bestMark:SetSize(Graph.BEST, Graph.BEST)
    pane.bestMark:SetVertexColor(COLOR.boss[1], COLOR.boss[2], COLOR.boss[3], 1)
    pane.bestMark:Hide()
    pane.lines = { used = 0 }
    pane.flags = { used = 0 }
    pane.portraits = {}
    pane.tracks, pane.fills = { used = 0, layer = "BORDER" }, { used = 0, layer = "ARTWORK" }
    pane.first = Kit.Text(pane, 10, Kit.COLOR.muted, "LEFT")
    pane.first:SetPoint("TOPLEFT", plot, "BOTTOMLEFT", 0, -Graph.AXIS_Y)
    pane.last = Kit.Text(pane, 10, Kit.COLOR.muted, "RIGHT")
    pane.last:SetPoint("TOPRIGHT", plot, "BOTTOMRIGHT", 0, -Graph.AXIS_Y)
    pane.legend = Kit.Text(pane.lineLayer, 10, Kit.COLOR.muted, "LEFT")
    pane.legend:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -(Graph.TOP + Graph.PLOT_H + 20))
    pane.legend:SetWidth(width)
    pane.legend:SetWordWrap(false)
    pane.legend:Hide()
    pane.note = Kit.Text(pane, 10, Kit.COLOR.dim, "LEFT")
    pane.noteDrop = 0
    pane.note:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -(Graph.TOP + Graph.PLOT_H + 20))
    pane.note:SetWidth(width - 250)
    pane.note:SetWordWrap(true)
    pane.empty = Kit.Text(pane, 11, Kit.COLOR.dim, "LEFT")
    pane.empty:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -(Graph.TOP + 10))
    pane.rise = pane.marks:CreateAnimationGroup()
    local grow = pane.rise:CreateAnimation("Scale")
    grow:SetScaleFrom(1, 0.02)
    grow:SetScaleTo(1, 1)
    grow:SetOrigin("BOTTOM", 0, 0)
    grow:SetDuration(Graph.RISE)
    if grow.SetSmoothing then grow:SetSmoothing("OUT") end
    pane.sweep = pane.lineLayer:CreateAnimationGroup()
    local fade = pane.sweep:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetStartDelay(Graph.LINE_DELAY)
    fade:SetDuration(Graph.RISE)
    pane.sweep:SetToFinalAlpha(true)
    pane.compare = {}
    for i = 1, Graph.COMPARE_ROWS do
        local y = -(Graph.TOP + 8 + (i - 1) * Graph.COMPARE_GAP)
        local row = { y = y }
        row.label = Kit.Text(pane, 11, Kit.COLOR.text, "LEFT")
        row.label:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
        row.track = Paint(pane, COLOR.track, "BACKGROUND")
        row.track:SetPoint("TOPLEFT", pane, "TOPLEFT", 90, y + 1)
        row.track:SetSize(width - 160, 12)
        row.fill = Paint(pane, Kit.COLOR.accent)
        row.fill:SetPoint("TOPLEFT", pane, "TOPLEFT", 90, y - 2)
        row.fill:SetHeight(6)
        row.average = Paint(pane, COLOR.average, "OVERLAY")
        row.average:SetSize(2, 12)
        row.best = Paint(pane, COLOR.boss, "OVERLAY")
        row.best:SetSize(2, 16)
        row.value = Kit.Text(pane, 11, Kit.COLOR.white, "RIGHT")
        row.value:SetPoint("TOPRIGHT", pane, "TOPLEFT", width, y)
        pane.compare[i] = row
    end
    pane.trackW = width - 160
    local hover = CreateFrame("Frame", nil, pane)
    hover:SetAllPoints(plot)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function() Graph.HoverStart(pane) end)
    hover:SetScript("OnLeave", function() Graph.HoverStop(pane) end)
    pane.hover = hover
    pane.view = nil
    return pane
end

local ON_TEXT = { 0.1, 0.07, 0.02 }

local function Light(button, on)
    local back = on and Kit.COLOR.accent or COLOR.track
    button.back:SetVertexColor(back[1], back[2], back[3], back[4] or 1)
    local color = on and ON_TEXT or Kit.COLOR.muted
    button.label:SetTextColor(color[1], color[2], color[3])
end

function Graph.Buttons(pane)
    for _, button in ipairs(pane.views) do Light(button, button.view == pane.view) end
end

function Graph.SubButtons(pane, list, current)
    local subs = pane.subs
    local offset = list and (#subs - #list) or #subs
    for i, button in ipairs(subs) do
        local item = list and list[i - offset]
        if item then
            button.value = item[1]
            button.label:SetText(item[2])
            Light(button, item[1] == current)
            button:Show()
        else
            button.value = nil
            button:Hide()
        end
    end
end

function Graph.Select(pane, view)
    pane.view = view
    pane.key = nil
    pane.window:Render()
end

function Graph.Sub(pane, value)
    if not value then return end
    if pane.view == "pull" then
        if not Model.METRIC_COLUMN[value] then return end
        pane.metric = value
    else
        pane.mode = value
    end
    pane.key = nil
    pane.window:Render()
end

function Graph.Grid(pane, top)
    local step = top / (Graph.GRID - 1)
    for i = 1, Graph.GRID do
        local value = step * (i - 1)
        local y = value / top * Graph.PLOT_H
        local line, label = pane.grid[i], pane.gridLabels[i]
        line:ClearAllPoints()
        line:SetPoint("BOTTOMLEFT", pane.plot, "BOTTOMLEFT", 0, y)
        label:ClearAllPoints()
        label:SetPoint("RIGHT", pane.plot, "BOTTOMLEFT", -4, y)
        label:SetText(Graph.Short(value))
        line:Show()
        label:Show()
    end
end

local function HideGrid(pane)
    for i = 1, Graph.GRID do
        pane.grid[i]:Hide()
        pane.gridLabels[i]:Hide()
    end
end

local function Column(pane)
    return Take(pane.columns, function() return Paint(pane.marks, COLOR.pve) end)
end

local function Head(pane)
    return Take(pane.heads, function()
        local head = pane.marks:CreateTexture(nil, "OVERLAY")
        head:SetTexture(Graph.CIRCLE)
        head:SetSize(Graph.HEAD, Graph.HEAD)
        return head
    end)
end

local function Line(pane, thickness)
    local line = Take(pane.lines, function() return pane.lineLayer:CreateLine(nil, "OVERLAY") end)
    line:SetThickness(thickness or Graph.TREND_W)
    return line
end

local function Strip(pane, pool, color, x, w)
    local strip = Take(pool, function()
        local texture = pane.lineLayer:CreateTexture(nil, pool.layer)
        texture:SetTexture(Graph.FLAT)
        return texture
    end)
    strip:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", pane.plot, "BOTTOMLEFT", x, -Graph.STRIP_Y)
    strip:SetSize(w, Graph.STRIP_H)
    return strip
end

local function Axis(pane, drop)
    if pane.axisDrop == drop then return end
    pane.axisDrop = drop
    pane.first:ClearAllPoints()
    pane.first:SetPoint("TOPLEFT", pane.plot, "BOTTOMLEFT", 0, -drop)
    pane.last:ClearAllPoints()
    pane.last:SetPoint("TOPRIGHT", pane.plot, "BOTTOMRIGHT", 0, -drop)
end

function Graph.Portrait(pane, id)
    local meter = pane.window and pane.window.meter
    local texture = id and meter and meter.Portrait and meter:Portrait(id)
    if not texture then return nil end
    texture:SetParent(pane.lineLayer)
    texture:SetDrawLayer("OVERLAY")
    texture:SetSize(Graph.PORTRAIT, Graph.PORTRAIT)
    texture:Show()
    pane.portraits[#pane.portraits + 1] = texture
    return texture
end

local function NoteDrop(pane, drop)
    if pane.noteDrop == drop then return end
    pane.noteDrop = drop
    pane.note:ClearAllPoints()
    pane.note:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -(Graph.TOP + Graph.PLOT_H + 20 + drop))
end

local function Flag(pane, texture, size, color)
    local flag = Take(pane.flags, function() return pane.lineLayer:CreateTexture(nil, "OVERLAY") end)
    flag:SetTexture(texture)
    flag:SetSize(size, size)
    flag:SetVertexColor(color[1], color[2], color[3], 1)
    return flag
end

local points, trend, roster = {}, {}, {}
local legend = {}

function Graph.HasParty(list, count)
    for i = 1, count do
        local party = list[i].party
        if party and #party > 1 then return true end
    end
    return false
end

local function ColorCode(class)
    local r, g, b = Kit.ClassColor(class)
    return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function Graph.Legend(pane, members)
    for i = #legend, 1, -1 do legend[i] = nil end
    if members < 2 then return false end
    for m = 1, members do
        local member = roster[m]
        if member.total > 0 then legend[#legend + 1] = ColorCode(member.class) .. Kit.FirstName(member.name) .. "|r " .. Graph.Short(member.total) end
    end
    if #legend == 0 then return false end
    pane.legend:SetText(table.concat(legend, "   "))
    pane.legend:Show()
    NoteDrop(pane, Graph.LEGEND_H)
    return true
end

function Graph.DrawParty(pane, count, step)
    local members = Model.PartyRoster(points, count, Graph.PARTY_LINES, roster)
    local column = Model.METRIC_COLUMN.damage
    local top = 0
    for i = 1, count do
        local fight = points[i]
        if fight.seconds > 0 then
            for m = 1, members do
                local value = Model.MemberValue(fight, roster[m].name, column)
                if value and value / fight.seconds > top then top = value / fight.seconds end
            end
        end
    end
    top = Graph.NiceTop(top)
    Graph.Grid(pane, top)
    for m = members, 1, -1 do
        local member = roster[m]
        local r, g, b = Kit.ClassColor(member.class)
        local thickness = member.me and Graph.ME_W or Graph.TREND_W
        local px, py
        for i = 1, count do
            local fight = points[i]
            local value = fight.seconds > 0 and Model.MemberValue(fight, member.name, column)
            if value then
                local x, y = (i - 1) * step + step / 2, math.max(1, value / fight.seconds / top * Graph.PLOT_H)
                local head = Head(pane)
                head:SetSize(Graph.PARTY_HEAD, Graph.PARTY_HEAD)
                head:SetVertexColor(r, g, b, 1)
                head:ClearAllPoints()
                head:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", x, y)
                if px then
                    local line = Line(pane, thickness)
                    line:SetColorTexture(r, g, b, member.me and 1 or 0.75)
                    line:SetStartPoint("BOTTOMLEFT", pane.plot, px, py)
                    line:SetEndPoint("BOTTOMLEFT", pane.plot, x, y)
                end
                px, py = x, y
            else
                px = nil
            end
        end
    end
    Graph.Legend(pane, members)
    pane.step, pane.count = step, count
    pane.first:SetText("first fight")
    pane.last:SetText("last fight")
    pane.note:SetText("Group DPS per fight; the names carry their group damage. Your line is the thick one; fights outside a group leave gaps.")
    return true
end

function Graph.DrawTimeline(pane, session)
    local count, top = Model.Timeline(session, Graph.COLUMNS, points, trend)
    if count == 0 then return false end
    local step = pane.plotW / math.max(count, pane.plotW / (Graph.COLUMN_MIN * 4))
    pane.partyAvailable = Graph.HasParty(points, count)
    pane.partyShown = pane.mode == "party" and pane.partyAvailable
    if pane.partyShown then return Graph.DrawParty(pane, count, step) end
    top = Graph.NiceTop(top)
    Graph.Grid(pane, top)
    local width = math.max(2, step - 2)
    local color = session.kind == "pvp" and COLOR.pvp or Kit.COLOR.accent
    local px, py
    local best, bestDps = nil, 0
    for i = 1, count do
        local fight = points[i]
        local dps = Model.FightDps(fight)
        local short = fight.seconds < Model.MIN_SECONDS
        local c = short and COLOR.short or color
        local cx, h = (i - 1) * step + width / 2, math.max(1, dps / top * Graph.PLOT_H)
        local stem = Column(pane)
        stem:SetVertexColor(c[1], c[2], c[3], 0.6)
        stem:ClearAllPoints()
        stem:SetPoint("BOTTOMLEFT", pane.plot, "BOTTOMLEFT", cx - 0.5, 0)
        stem:SetSize(1, h)
        local head = Head(pane)
        head:SetSize(Graph.HEAD, Graph.HEAD)
        head:SetVertexColor(c[1], c[2], c[3], 1)
        head:ClearAllPoints()
        head:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", cx, h)
        if not short and dps > bestDps then best, bestDps = i, dps end
        local x, y = cx, trend[i] / top * Graph.PLOT_H
        if px and trend[i] > 0 then
            local line = Line(pane)
            line:SetColorTexture(COLOR.line[1], COLOR.line[2], COLOR.line[3], 0.6)
            line:SetStartPoint("BOTTOMLEFT", pane.plot, px, py)
            line:SetEndPoint("BOTTOMLEFT", pane.plot, x, y)
        end
        if trend[i] > 0 then px, py = x, y end
    end
    if best then
        pane.bestMark:ClearAllPoints()
        pane.bestMark:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", (best - 1) * step + width / 2, math.max(1, bestDps / top * Graph.PLOT_H))
        pane.bestMark:Show()
    end
    pane.step, pane.count = step, count
    pane.first:SetText("first fight")
    pane.last:SetText("last fight")
    pane.note:SetText(session.kind == "pvp" and "DPS per world PvP fight. The line is your running average, the gold ring your best fight; grey fights are under 5 s and do not count." or "DPS per fight. The line is your running average, the gold ring your best fight; grey fights are under 5 s and do not count.")
    return true
end

local pulls = {}

function Graph.DrawPulls(pane, store, session)
    local run = Model.LastRun(store, session)
    if not run then return false end
    Model.Pulls(run, pulls, pane.metric)
    if #pulls == 0 then return false end
    local span, top, step = Model.PullLayout(pulls, pane.plotW, Graph.PULL_GAP)
    pane.step = step
    top = Graph.NiceTop(top)
    Graph.Grid(pane, top)
    local metric = Model.METRIC_COLUMN[pane.metric] and pane.metric or "damage"
    local field = Model.METRIC_COLUMN[metric]
    local segments = 0
    local left = #pulls
    for _, pull in ipairs(pulls) do
        local y = 0
        local party = pull.party
        left = left - 1
        local need = 0
        if party then
            for p = 1, #party do
                if (party[p][field] or 0) > 0 then need = need + 1 end
            end
        end
        if need > 0 and segments + need + left <= Graph.SEGMENT_CAP then
            for _, member in ipairs(party) do
                local value = member[field] or 0
                if value > 0 then
                    segments = segments + 1
                    local h = value / top * Graph.PLOT_H
                    local column = Column(pane)
                    local r, g, b = Kit.ClassColor(member[2])
                    column:SetVertexColor(r, g, b, 1)
                    column:ClearAllPoints()
                    column:SetPoint("BOTTOMLEFT", pane.plot, "BOTTOMLEFT", pull.x, y)
                    column:SetSize(pull.w, math.max(1, h - 1))
                    y = y + h
                end
            end
        elseif pull.v > 0 then
            segments = segments + 1
            local column = Column(pane)
            local accent = Kit.COLOR.accent
            column:SetVertexColor(accent[1], accent[2], accent[3], 1)
            column:ClearAllPoints()
            column:SetPoint("BOTTOMLEFT", pane.plot, "BOTTOMLEFT", pull.x, 0)
            y = math.max(1, pull.v / top * Graph.PLOT_H)
            column:SetSize(pull.w, y)
        end
        Strip(pane, pane.tracks, COLOR.strip, pull.x, pull.w)
        Strip(pane, pane.fills, Kit.COLOR.muted, pull.x, pull.lw)
        local portrait = pull.boss and Graph.Portrait(pane, pull.id) or nil
        local bossSize = portrait and Graph.PORTRAIT or Graph.FLAG_BOSS
        local stack = (pull.boss and bossSize + 3 or 0) + (pull.deaths and Graph.FLAG_DEATH or 0)
        local mark = math.min(math.min(Graph.PLOT_H, y) + 6, Graph.PLOT_H + Graph.FLAG_ROOM - stack)
        local center = pull.x + pull.w / 2
        if portrait then
            portrait:ClearAllPoints()
            portrait:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", center, mark)
            mark = mark + bossSize + 3
        elseif pull.boss then
            local flag = Flag(pane, Graph.FLAT, Graph.FLAG_BOSS, COLOR.boss)
            flag:SetRotation(math.pi / 4)
            flag:ClearAllPoints()
            flag:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", center, mark)
            mark = mark + Graph.FLAG_BOSS + 3
        end
        if pull.deaths then
            local flag = Flag(pane, Graph.CIRCLE, Graph.FLAG_DEATH, COLOR.death)
            flag:SetRotation(0)
            flag:ClearAllPoints()
            flag:SetPoint("CENTER", pane.plot, "BOTTOMLEFT", center, mark)
        end
    end
    Graph.Legend(pane, Model.PartyRoster(pulls, #pulls, Graph.PARTY_LINES, roster, field))
    pane.count = #pulls
    pane.first:SetText("Pull 1")
    pane.last:SetText("Pull " .. #pulls .. " / " .. Model.Clock(span))
    pane.note:SetText((run.name or "Dungeon") .. ": " .. Graph.METRIC[metric][1] .. " per pull, one column per pull, stacked by member; the names carry run totals. The strip under each column is its length against the longest pull. Bosses show their portrait or a gold mark; red dots are deaths. Hover a pull for who did what.")
    return true
end

local rows = {}

function Graph.DrawCompare(pane, store, session)
    local list, count = Model.CompareRows(store, session, rows)
    for i, row in ipairs(pane.compare) do
        local item = list[i]
        local shown = item ~= nil
        row.label:SetShown(shown) row.track:SetShown(shown) row.fill:SetShown(shown) row.value:SetShown(shown)
        row.average:SetShown(shown and item.average ~= nil)
        row.best:SetShown(shown and item.best ~= nil)
        if shown then
            local top = math.max(item.now, item.average or 0, item.best or 0) * 1.08
            if top <= 0 then top = 1 end
            local function X(value) return 90 + value / top * pane.trackW end
            row.label:SetText(item.label)
            local good = item.average == nil or ((item.now <= item.average) == (item.lower == true))
            local c = good and Kit.COLOR.accent or COLOR.short
            row.fill:SetVertexColor(c[1], c[2], c[3], 1)
            row.fill:SetWidth(math.max(1, item.now / top * pane.trackW))
            local y = row.y
            if item.average then
                row.average:ClearAllPoints()
                row.average:SetPoint("TOPLEFT", pane, "TOPLEFT", X(item.average) - 1, y + 1)
            end
            if item.best then
                row.best:ClearAllPoints()
                row.best:SetPoint("TOPLEFT", pane, "TOPLEFT", X(item.best) - 1, y + 3)
            end
            local text
            if item.percent then
                text = math.floor(item.now * 100 + 0.5) .. "%"
            elseif item.label == "Run time" then
                text = Model.Clock(item.now)
            else
                text = Kit.Num(item.now)
            end
            row.value:SetText(text)
        end
    end
    pane.first:SetText("")
    pane.last:SetText("")
    local what = session.kind == "run" and ("your earlier runs of " .. (session.name or "this dungeon")) or "your earlier sessions"
    pane.note:SetText(count > 0 and ("Bar is now, white tick your average of " .. what .. ", gold tick your best.") or ("Nothing to compare with yet: this is your first " .. (session.kind == "run" and "run here." or "session of this kind.")))
    return true
end

local function HideCompare(pane)
    for _, row in ipairs(pane.compare) do
        row.label:Hide() row.track:Hide() row.fill:Hide() row.average:Hide() row.best:Hide() row.value:Hide()
    end
end

function Graph.Key(pane, store, session)
    local run = pane.view == "pull" and Model.LastRun(store, session)
    local source = run or session
    local sub = pane.view == "pull" and pane.metric or pane.mode
    return table.concat({ pane.view, sub, tostring(source), source and source.count or 0, source and source.lastAt or 0 }, ":")
end

function Graph.Render(pane, session, store)
    if not pane.view then
        pane.view = (session and session.kind == "run") and "pull" or "time"
    end
    Graph.Buttons(pane)
    local key = Graph.Key(pane, store, session)
    if key == pane.key then return "same" end
    pane.key = key
    Release(pane.columns)
    Release(pane.heads)
    pane.bestMark:Hide()
    Release(pane.lines)
    Release(pane.flags)
    for i = #pane.portraits, 1, -1 do
        pane.portraits[i]:Hide()
        pane.portraits[i] = nil
    end
    Release(pane.tracks)
    Release(pane.fills)
    HideGrid(pane)
    pane.legend:Hide()
    NoteDrop(pane, 0)
    Axis(pane, pane.view == "pull" and Graph.STRIP_Y + Graph.STRIP_H + Graph.AXIS_Y or Graph.AXIS_Y)
    pane.count = 0
    pane.partyAvailable, pane.partyShown = false, false
    local drawn
    if pane.view == "cmp" then
        pane.plot:Hide()
        drawn = session ~= nil and Graph.DrawCompare(pane, store, session)
    else
        pane.plot:Show()
        HideCompare(pane)
        if pane.view == "pull" then
            drawn = Graph.DrawPulls(pane, store, session)
        else
            drawn = session ~= nil and Graph.DrawTimeline(pane, session)
        end
    end
    if drawn and pane.view == "pull" then
        Graph.SubButtons(pane, Graph.SUBS.pull, pane.metric)
    elseif drawn and pane.view == "time" and pane.partyAvailable then
        Graph.SubButtons(pane, Graph.SUBS.time, pane.partyShown and "party" or "me")
    else
        Graph.SubButtons(pane, nil)
    end
    pane.empty:SetShown(not drawn)
    pane.note:SetShown(drawn and true or false)
    pane.first:SetShown(drawn and true or false)
    pane.last:SetShown(drawn and true or false)
    if not drawn then
        pane.empty:SetText(pane.view == "pull" and "No dungeon run yet. Pulls show here after your first one." or "No fights yet this session.")
        HideCompare(pane)
    elseif pane.view ~= "cmp" then
        pane.rise:Play()
        pane.lineLayer:SetAlpha(0)
        pane.sweep:Play()
    end
    return "drawn"
end

function Graph.HoverStart(pane)
    pane.hoverWait = 0
    pane.hoverFn = pane.hoverFn or function(_, elapsed) Graph.HoverTick(pane, elapsed) end
    pane.hover:SetScript("OnUpdate", pane.hoverFn)
end

function Graph.HoverStop(pane)
    pane.hover:SetScript("OnUpdate", nil)
    pane.hoverIndex = nil
    pane.band:Hide()
    if GameTooltip then GameTooltip:Hide() end
end

function Graph.HoverIndex(pane, cursorX)
    if not pane.count or pane.count == 0 or pane.view == "cmp" then return nil end
    local left = pane.plot:GetLeft()
    if not left then return nil end
    local x = cursorX - left
    local index = math.floor(x / pane.step) + 1
    if index < 1 or index > pane.count then return nil end
    return index
end

local function Band(pane, x, w)
    pane.band:ClearAllPoints()
    pane.band:SetPoint("BOTTOMLEFT", pane.plot, "BOTTOMLEFT", x, 0)
    pane.band:SetWidth(w)
    pane.band:Show()
end

local function PullTip(pane, index, gold)
    local pull = pulls[index]
    local metric = Model.METRIC_COLUMN[pane.metric] and pane.metric or "damage"
    local field, label = Model.METRIC_COLUMN[metric], Graph.METRIC[metric]
    GameTooltip:AddLine(pull.name or pull.boss or ("Pull " .. index), 1, 1, 1)
    if pull.boss then GameTooltip:AddLine("Boss", gold[1], gold[2], gold[3]) end
    GameTooltip:AddDoubleLine("Length", Model.Clock(pull.s), gold[1], gold[2], gold[3], 1, 1, 1)
    local seconds = pull.s > 0 and pull.s or 1
    local party = pull.party
    if party and #party > 0 then
        for _, member in ipairs(party) do
            local value = member[field] or 0
            if value > 0 then
                local r, g, b = Kit.ClassColor(member[2])
                local share = pull.v > 0 and math.floor(value / pull.v * 100 + 0.5) or 0
                GameTooltip:AddDoubleLine(member[1], string.format("%s  %s %s  %d%%", Kit.Num(value), Kit.Num(value / seconds), label[2], share), r, g, b, 1, 1, 1)
            end
        end
    else
        GameTooltip:AddDoubleLine(label[2], Kit.Num(pull.v / seconds), gold[1], gold[2], gold[3], 1, 1, 1)
    end
    if pull.deaths and pull.deaths > 0 then GameTooltip:AddDoubleLine("Deaths", tostring(pull.deaths), gold[1], gold[2], gold[3], 1, 1, 1) end
end

local function FightTip(pane, index, gold)
    local fight = points[index]
    GameTooltip:AddLine(fight.name or ("Fight " .. index), 1, 1, 1)
    if fight.boss then GameTooltip:AddLine("Boss", gold[1], gold[2], gold[3]) end
    if pane.partyShown then
        local seconds = fight.seconds > 0 and fight.seconds or 1
        for m = 1, #roster do
            local member = roster[m]
            local value = Model.MemberValue(fight, member.name, Model.METRIC_COLUMN.damage)
            if value then
                local r, g, b = Kit.ClassColor(member.class)
                GameTooltip:AddDoubleLine(member.name, Kit.Num(value / seconds) .. " DPS", r, g, b, 1, 1, 1)
            end
        end
    else
        GameTooltip:AddDoubleLine("DPS", Kit.Num(Model.FightDps(fight)), gold[1], gold[2], gold[3], 1, 1, 1)
        GameTooltip:AddDoubleLine("Damage", Kit.Num(fight.damage), gold[1], gold[2], gold[3], 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("Length", Model.Clock(fight.seconds), gold[1], gold[2], gold[3], 1, 1, 1)
    if fight.deaths and fight.deaths > 0 then GameTooltip:AddDoubleLine("Deaths", tostring(fight.deaths), gold[1], gold[2], gold[3], 1, 1, 1) end
    if fight.seconds < Model.MIN_SECONDS then GameTooltip:AddLine("Under 5 s: counts in totals only", 0.6, 0.65, 0.72) end
end

function Graph.HoverTick(pane, elapsed)
    pane.hoverWait = pane.hoverWait - elapsed
    if pane.hoverWait > 0 then return end
    pane.hoverWait = Graph.HOVER
    local x = GetCursorPosition() / pane.plot:GetEffectiveScale()
    local index = Graph.HoverIndex(pane, x)
    if index == pane.hoverIndex then return end
    pane.hoverIndex = index
    if not index then
        pane.band:Hide()
        GameTooltip:Hide()
        return
    end
    local gold = Kit.COLOR.gold
    GameTooltip:SetOwner(pane.hover, "ANCHOR_CURSOR")
    if pane.view == "pull" then
        local pull = pulls[index]
        Band(pane, pull.x, pull.w)
        PullTip(pane, index, gold)
    else
        Band(pane, (index - 1) * pane.step, pane.step)
        FightTip(pane, index, gold)
    end
    GameTooltip:Show()
end

function Graph.Shown(pane, session, out)
    out.graph, out.metric = pane.view, pane.metric
    if pane.view == "pull" then out.run = Model.LastRun(out.store, session) end
end

SoundAlerter.DamageMeterGraph = Graph

do
local Gold = SA_MeterGold
local View = {}

View.SOURCE_ROWS, View.ITEM_ROWS, View.QUEST_ROWS, View.ZONE_ROWS = 7, 3, 3, 2
View.FRAMES = { { "session", "Session" }, { "today", "Today" }, { "week", "Week" } }
View.LABELS = Gold.LABELS
View.COLORS = {
    coins = { 0.902, 0.706, 0.133 }, quest = { 1, 0.49, 0.039 }, other = { 0.4, 0.62, 0.9 },
    grey = { 0.54, 0.56, 0.6 }, white = { 0.85, 0.87, 0.89 }, green = { 0.18, 0.75, 0.23 },
    spent = { 0.91, 0.4, 0.49 }, zone = { 1, 0.82, 0 },
}
View.QUALITY = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
View.EMPTY = {
    session = "No gold yet this session. Loot, quests and sales show here.",
    today = "No gold yet today.",
    week = "No gold in the last seven days.",
}
View.ZONE_LISTS = { { "zones", "Total" }, { "rates", "Per hour" } }
View.AUCTION_NOTE = "Auctionator's last seen price when you looted it, before the auction house cut. Not part of Net or Gold per hour."

local SEGMENT_COLORS = {}
for i = 1, #Gold.SOURCES do SEGMENT_COLORS[i] = View.COLORS[Gold.SOURCES[i]] end
for i = #Gold.SOURCES + 1, SA_MeterModel.SLOTS do SEGMENT_COLORS[i] = View.COLORS.zone end

local blank = Gold.New()
local sources, items, rewards, zones = {}, {}, {}, {}
local legend = {}

local function SourceList(book, out)
    for i = #out, 1, -1 do out[i] = nil end
    for i = 1, #Gold.SOURCES do
        local key = Gold.SOURCES[i]
        local row = out.pool and out.pool[i]
        if not row then
            out.pool = out.pool or {}
            row = {}
            out.pool[i] = row
        end
        row.kind, row.key, row.value = "source", key, book[key]
        out[i] = row
    end
    local spent = out.pool[#Gold.SOURCES + 1]
    if not spent then
        spent = { kind = "spent", key = "spent" }
        out.pool[#Gold.SOURCES + 1] = spent
    end
    spent.value = book.spent
    out[#out + 1] = spent
    return out
end
View.SourceList = SourceList

local function Choices(pane, list, right, y, field)
    local buttons = {}
    for i, item in ipairs(list) do
        local button = CreateFrame("Button", nil, pane)
        button:SetSize(50, 15)
        button:SetPoint("TOPRIGHT", pane, "TOPLEFT", right - (#list - i) * 53, y)
        button.back = button:CreateTexture(nil, "BACKGROUND")
        button.back:SetTexture(Graph.FLAT)
        button.back:SetAllPoints()
        button.label = Kit.Text(button, 10, Kit.COLOR.muted, "CENTER")
        button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
        button.label:SetText(item[2])
        button.key = item[1]
        button:SetScript("OnClick", function() View.Select(pane, item[1], field) end)
        buttons[i] = button
    end
    return buttons
end

View.Choices = Choices

function View.Build(window, body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    pane.window = window
    local left = math.floor(width * 0.58)
    local right = width - left - 12
    local rx = left + 12
    pane.title = Kit.Label(pane, 0, 0, width - 160, "Income by source", "")
    pane.frames = Choices(pane, View.FRAMES, width, 2, "frame")
    pane.stack = Kit.Segments(pane, 0, -17, width, SEGMENT_COLORS)
    pane.legend = Kit.Text(pane, 10, Kit.COLOR.dim, "LEFT")
    pane.legend:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -35)
    pane.legend:SetWidth(width)
    local y = -52
    pane.sourceTitle, pane.sourceSub = Kit.Label(pane, 0, y, left, "Sources", "share")
    pane.sources = Kit.Rows(pane, View.SOURCE_ROWS, left, View.COLORS.coins, 0, y - 16, "gold")
    pane.itemTitle, pane.itemSub = Kit.Label(pane, rx, y, right, "Top items", "vendor value")
    pane.items = Kit.Rows(pane, View.ITEM_ROWS, right, View.COLORS.green, rx, y - 16, "gold")
    local qy = y - 16 - View.ITEM_ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 4
    pane.questTitle, pane.questSub = Kit.Label(pane, rx, qy, right, "Quests", "")
    pane.quests = Kit.Rows(pane, View.QUEST_ROWS, right, View.COLORS.quest, rx, qy - 16, "gold")
    local zy = y - 16 - View.SOURCE_ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 2
    pane.zoneTitle = Kit.Label(pane, 0, zy, left, "Zones", "")
    pane.zoneLists = Choices(pane, View.ZONE_LISTS, left, zy + 2, "zoneList")
    pane.zones = Kit.Rows(pane, View.ZONE_ROWS, left, View.COLORS.zone, 0, zy - 16, "gold")
    pane.empty = Kit.Text(pane, 11, Kit.COLOR.dim, "LEFT")
    pane.empty:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -24)
    pane.empty:SetWidth(width)
    pane.week = Gold.New()
    pane.frame, pane.zoneList = "session", "zones"
    pane.headings = { pane.stack, pane.legend, pane.sourceTitle, pane.sourceSub, pane.itemTitle, pane.itemSub, pane.questTitle, pane.questSub, pane.zoneTitle, pane.zoneLists[1], pane.zoneLists[2] }
    Kit.TIPS.gold = function(_, item) View.Tip(pane, item) end
    return pane
end

function View.Select(pane, key, field)
    pane[field or "frame"] = key
    pane.window:Render()
end

function View.Book(pane, session)
    local meter = pane.window.meter
    local book = meter and meter.GoldBook and meter:GoldBook(pane.frame, session, pane.week)
    return Gold.Complete(book or blank)
end

local function Buttons(pane, buttons, chosen)
    for _, button in ipairs(buttons) do
        local on = button.key == chosen
        local back = on and Kit.COLOR.accent or Graph.COLOR.track
        button.back:SetVertexColor(back[1], back[2], back[3], back[4] or 1)
        local color = on and Kit.COLOR.black or Kit.COLOR.muted
        button.label:SetTextColor(color[1], color[2], color[3])
    end
end

View.Light = Buttons

local function SetRow(sweep, row, item, name, value, share, maxValue, color, nameColor)
    row.item = item
    row.name:SetText(name)
    row.value:SetText(Gold.CoinText(value, true))
    row.share:SetText(share or "")
    if color then Kit.BarColor(row, color[1], color[2], color[3]) end
    local c = nameColor or Kit.COLOR.white
    row.name:SetTextColor(c[1], c[2], c[3])
    Kit.Fill(row, maxValue > 0 and maxValue or 1, math.max(0, value), sweep)
    row:Show()
end

local function HideFrom(rows, first)
    for i = first, #rows do
        rows[i].item = nil
        rows[i]:Hide()
    end
end

local function Percent(part, whole)
    if whole <= 0 then return "" end
    return math.floor(part / whole * 100 + 0.5) .. "%"
end

function View.Render(pane, session, sweep, book)
    Buttons(pane, pane.frames, pane.frame)
    Buttons(pane, pane.zoneLists, pane.zoneList)
    book = book or View.Book(pane, session)
    pane.book = book
    local cash, itemValue, net, all, unsold = Gold.Totals(book)
    local keep = itemValue > 0 and unsold / itemValue or 0
    local has = book.touched == true
    pane.empty:SetShown(not has)
    pane.empty:SetText(View.EMPTY[pane.frame] or "")
    for _, region in ipairs(pane.headings) do region:SetShown(has) end
    if not has then
        HideFrom(pane.sources, 1) HideFrom(pane.items, 1) HideFrom(pane.quests, 1) HideFrom(pane.zones, 1)
        pane.title:SetText("Income by source")
        return book
    end
    pane.title:SetText("Income by source  ·  " .. Gold.CoinText(all, true) .. " with item value")
    local counts = pane.counts or {}
    pane.counts = counts
    for i = 1, SA_MeterModel.SLOTS do counts[i] = 0 end
    for i = #legend, 1, -1 do legend[i] = nil end
    for i = 1, #Gold.SOURCES do
        local key = Gold.SOURCES[i]
        local part = Gold.Kept(book, key, keep)
        counts[i] = part
        if part > 0 then legend[#legend + 1] = View.LABELS[key] .. " " .. Percent(part, all) end
    end
    Kit.SetSegments(pane.stack, counts)
    pane.legend:SetText(table.concat(legend, "  ·  "))
    local list = SourceList(book, sources)
    local top = book.spent
    for i = 1, #Gold.SOURCES do if book[Gold.SOURCES[i]] > top then top = book[Gold.SOURCES[i]] end end
    for i, row in ipairs(pane.sources) do
        local item = list[i]
        if item and item.kind == "spent" then
            SetRow(sweep, row, item, "Spent", -item.value, "", top, View.COLORS.spent, View.COLORS.spent)
            Kit.Fill(row, top > 0 and top or 1, item.value, sweep)
        elseif item then
            SetRow(sweep, row, item, View.LABELS[item.key], item.value, Percent(Gold.Kept(book, item.key, keep), all), top, View.COLORS[item.key])
        else
            row:Hide()
        end
    end
    local ranked = Gold.Ranked(book.items, "best", View.ITEM_ROWS, items)
    local itemTop = ranked[1] and ranked[1][2] or 0
    for i, row in ipairs(pane.items) do
        local entry = ranked[i]
        if entry then
            local quality = View.QUALITY[entry[3]] or View.QUALITY[1]
            SetRow(sweep, row, entry, entry[1], entry[2], entry[4] > 1 and ("x" .. entry[4]) or "", itemTop, quality, quality)
        else
            row.item = nil
            row:Hide()
        end
    end
    pane.itemSub:SetText(Gold.CoinText(book.best, true))
    local quests = Gold.Ranked(book.rewards, "rewards", View.QUEST_ROWS, rewards)
    local questTop = quests[1] and quests[1][2] or 0
    for i, row in ipairs(pane.quests) do
        local entry = quests[i]
        if entry then SetRow(sweep, row, entry, entry[1], entry[2], "", questTop, View.COLORS.quest) else row.item = nil row:Hide() end
    end
    pane.questSub:SetText(book.quest > 0 and Gold.CoinText(book.quest, true) or "none yet")
    local rates = pane.zoneList == "rates"
    local places = Gold.Ranked(book.zones, pane.zoneList, View.ZONE_ROWS, zones)
    local zoneTop = places[1] and places[1][2] or 0
    for i, row in ipairs(pane.zones) do
        local entry = places[i]
        if entry then
            SetRow(sweep, row, entry, entry[1], entry[2], rates and "" or Percent(entry[2], all), zoneTop, View.COLORS.zone)
            if entry[2] < 0 then row.value:SetText("-") end
        else
            row.item = nil
            row:Hide()
        end
    end
    pane.cash, pane.net, pane.itemValue = cash, net, itemValue
    return book
end

function View.WeekRate(pane)
    local meter = pane.window.meter
    local week = meter and meter.GoldBook and meter:GoldBook("week", nil, pane.week)
    if not week then return nil end
    Gold.Complete(week)
    local _, _, net = Gold.Totals(week)
    return Gold.PerHour(week, net)
end

local heroes = { {}, {}, {}, {} }

function View.Heroes(pane, session)
    local book = View.Book(pane, session)
    local _, itemValue, net, _, unsold = Gold.Totals(book)
    local rate = Gold.PerHour(book, net)
    local has = book.touched == true
    local change = rate and pane.frame ~= "week" and SA_MeterModel.Change(rate, View.WeekRate(pane)) or nil
    local hero = heroes[1]
    hero.label, hero.text, hero.note = "Net", has and Gold.CoinText(net, true) or "-", "cash in minus spent"
    hero = heroes[2]
    hero.label, hero.text, hero.change = "Gold per hour", rate and Gold.CoinText(rate, true) or "-", change
    hero.note = rate and (SA_MeterModel.Clock(book.seconds) .. " active") or "no time yet"
    hero = heroes[3]
    hero.label, hero.text = "Item value", has and Gold.CoinText(unsold, true) or "-"
    hero.note = book.best > itemValue and "auction ~" .. Gold.CoinText(book.best, true) or "what you have not sold yet"
    hero = heroes[4]
    hero.label, hero.text, hero.note = "Spent", has and Gold.CoinText(-book.spent, true) or "-", "repairs, flights, buys"
    return heroes, book
end

local function Pair(left, right)
    local gold = Kit.COLOR.gold
    GameTooltip:AddDoubleLine(left, right, gold[1], gold[2], gold[3], 1, 1, 1)
end

function View.Tip(pane, item)
    local book = pane.book
    local _, itemValue, _, all, unsold = Gold.Totals(book)
    if item.kind == "source" then
        GameTooltip:AddLine(View.LABELS[item.key], 1, 1, 1)
        Pair("Total", Gold.CoinText(item.value))
        local rate = Gold.PerHour(book, item.value)
        if rate then Pair("Per hour", Gold.CoinText(rate)) end
        Pair("Share", Percent(Gold.Kept(book, item.key, itemValue > 0 and unsold / itemValue or 0), all))
        if item.key == "other" and book.sold > 0 then Pair("Of which vendor sales", Gold.CoinText(book.sold)) end
        return
    end
    if item.kind == "spent" then
        GameTooltip:AddLine("Spent", 1, 1, 1)
        Pair("Total", Gold.CoinText(item.value))
        GameTooltip:AddLine("Every drop in your gold: repairs, vendor buys, flights, training, mail and auction fees.", 0.6, 0.65, 0.72, true)
        return
    end
    local name, value, extra, count, vendor = item[1], item[2], item[3], item[4], item[5]
    GameTooltip:AddLine(name, 1, 1, 1)
    if type(extra) == "table" then
        Pair("Coins", Gold.CoinText(extra.coins))
        Pair("Quests", Gold.CoinText(extra.quest))
        Pair("Other income", Gold.CoinText(extra.other))
        Pair("Item value", Gold.CoinText(extra.items))
        local rate, seconds = Gold.ZoneRate(extra), extra.seconds or 0
        if seconds > 0 then Pair("Time here", SA_MeterModel.Clock(seconds)) end
        Pair("Gold per hour", rate and Gold.CoinText(rate) or "after 10 minutes here")
        GameTooltip:AddLine("Per hour counts loot coins and looted items at the better of vendor and auction price. Quests, sales, mail and flights are left out.", 0.6, 0.65, 0.72, true)
    elseif count then
        Pair("Looted", "x" .. count)
        local each = 1 / math.max(1, count)
        if vendor > 0 then
            Pair("Vendor each", Gold.CoinText(vendor * each))
            Pair("Vendor total", Gold.CoinText(vendor))
        end
        if value > vendor then
            Pair("Best price each", Gold.CoinText(value * each))
            Pair("Best price total", Gold.CoinText(value))
            GameTooltip:AddLine(View.AUCTION_NOTE, 0.6, 0.65, 0.72, true)
        end
    else
        Pair("Reward", Gold.CoinText(value))
    end
end

function View.Shown(pane, session, out)
    out.book, out.frame, out.zoneList = pane.book or View.Book(pane, session), pane.frame, pane.zoneList
end

SoundAlerter.DamageMeterGold = View
end
