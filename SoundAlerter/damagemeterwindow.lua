local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Plain = SA_COMPAT.Plain
local BarUtils = SoundAlerter.BarUtils

local Kit = SoundAlerter.DamageMeterKit
local COLOR, Paint, Edges, Shade, Glow = Kit.COLOR, Kit.Paint, Kit.Edges, Kit.Shade, Kit.Glow
local Text, Rows, Label, Segments, KeyValue = Kit.Text, Kit.Rows, Kit.Label, Kit.Segments, Kit.KeyValue
local Num, Live, Percent, Fill, SetCounts = Kit.Num, Kit.Live, Kit.Percent, Kit.Fill, Kit.SetCounts
local ClassColor, FirstName, BarColor = Kit.ClassColor, Kit.FirstName, Kit.BarColor

local Window = {}

Window.W, Window.H = 560, 330
Window.SIDE, Window.TAB_H, Window.PORTRAIT = 104, 27, 82
Window.ROWS, Window.TARGET_ROWS, Window.TAKEN_ROWS, Window.HEAL_ROWS = 8, 3, 5, 3
Window.GROW, Window.GROW_FROM = 0.25, 0.2
Window.TEXT_FADE = Window.GROW / 3
Window.PANE_FADE = 0.16
Window.CONFIRM = 3
Window.TABS = { "DAM", "DEF", "PARTY", "GRAPH", "GOLD", "RUNS", "?" }
Window.HELP = {
    { "Where it comes from", "The game's own damage meter. SoundAlerter reads it and saves each fight, so the numbers match what the game counts." },
    { "In combat", "Addons can show the game's numbers but not compare them. Lines measure you against the top of your group, and details wait until the fight ends." },
    { "After a fight", "Each fight is saved once, after 6 quiet seconds. Fights under %d s count in totals, not in averages, records or the trend." },
    { "Sessions", "World: new at login or after %d min without a fight. Dungeon: one run per visit with %d min grace. A fight with an enemy player is World PvP." },
    { "Hits and avoidance", "Counted from combat text on you and your target, so in a group the hit table is only exact when you fight alone. Kicks come from SoundAlerter's own interrupt detection, so they count solo and in PvP too." },
    { "Kept", "%d dungeon runs, %d PvP sessions and %d days of world play. The last 5 runs and 3 sessions of each other kind keep full detail: click the session name at the top to view them." },
}
Window.MEMBER_ROWS, Window.MEMBER_COLUMNS, Window.DETAIL_ROWS = 5, 5, 4
Window.KICK_NAMES = 3
Window.STATS = { { "damage", "Damage", "DamageDone" }, { "healing", "Healing", "HealingDone" }, { "taken", "Taken", "DamageTaken" } }
Window.UTILITY = { { "interrupts", "Interrupts" }, { "dispels", "Dispels" }, { "deaths", "Deaths" } }
Window.SHINE = "Interface\\AddOns\\SoundAlerter\\Textures\\sp_shine"
Window.TABS_W, Window.GLIDE, Window.GLINT = 287, 0.18, 0.8
Window.STORED = { GOLD = true, RUNS = true }
Window.GLOW_ALPHA, Window.FAR_GLOW_ALPHA, Window.EDGE_ALPHA = 0.17, 0.06, 0.22
Window.PICK_W, Window.PICK_ROW, Window.PICK_PAD, Window.PICK_LEVEL = 260, 18, 4, 60
Window.SAVED = "|cffffd100Saved|r  ·  "

local function Pair(left, right)
    GameTooltip:AddDoubleLine(left, right, COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 1, 1, 1)
end

local function TipHead(name, icon)
    if icon then name = "|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t " .. name end
    GameTooltip:AddLine(name, 1, 1, 1)
end

local function TipShare(row, amount)
    if row.total and row.total > 0 then Pair("Share", Percent(amount / row.total)) end
end

local RECORD_MARK = { exact = " |cff1eff00exact|r", approx = " |cff9aa3b2≈|r" }

local function TipRecords(owner, field, name, total)
    local r = Model.Records(owner, field, name, total)
    if not r then return false end
    GameTooltip:AddLine("Records", 0.42, 0.45, 0.51)
    Pair(r.avgLabel, Num(r.avg))
    Pair(r.bestLabel, Num(r.best) .. (RECORD_MARK[r.mark] or ""))
    if r.where then GameTooltip:AddLine(r.where, 0.6, 0.64, 0.7) end
    return true
end

local function TipCasts(session, name)
    local casts = session and session.casts[name]
    if casts and casts > 0 then
        Pair("Casts", tostring(casts))
        return casts
    end
    return nil
end

local function TipSpell(name)
    local id = Window.meter:SpellFor(name)
    if type(id) == "number" and SoundAlerter.AddSpellTooltip then SoundAlerter:AddSpellTooltip(GameTooltip, id) end
end

local TIPS = {
    spell = function(row, item)
        local session = Window.session
        TipHead(item[1], Window.meter:IconFor(item[1]))
        Pair("Damage", Num(item[2]))
        TipShare(row, item[2])
        local casts = TipCasts(session, item[1])
        if session and session.seconds > 0 then Pair("DPS", string.format("%.1f", item[2] / session.seconds)) end
        if not TipRecords(session, "damage", item[1], session and session.spells[item[1]]) and casts then
            Pair("Per cast", Num(item[2] / casts))
        end
        TipSpell(item[1])
    end,
    target = function(row, item)
        TipHead(item[1])
        Pair("Damage", Num(item[2]))
        TipShare(row, item[2])
        if Plain(IsInGroup and IsInGroup()) then GameTooltip:AddLine("Damage from the whole group", 0.6, 0.65, 0.72) end
    end,
    taken = function(row, item)
        TipHead(item[1], Window.meter:IconFor(item[1]))
        Pair("Taken", Num(item[2]))
        TipShare(row, item[2])
        local session = Window.session
        TipRecords(session, "taken", item[1], session and session.takenSpells[item[1]])
        TipSpell(item[1])
    end,
    heal = function(row, item)
        local session = Window.session
        TipHead(item[1], Window.meter:IconFor(item[1]))
        Pair("Healing", Num(item[2]))
        TipShare(row, item[2])
        TipCasts(session, item[1])
        if session and session.seconds > 0 then Pair("HPS", string.format("%.1f", item[2] / session.seconds)) end
        TipRecords(session, "healing", item[1], session and session.healSpells[item[1]])
        TipSpell(item[1])
    end,
    detail = function(row, item)
        TipHead(item[1], Window.meter:IconFor(item[1]))
        Pair((Window:StatInfo()), Num(item[2]))
        TipShare(row, item[2])
        local session = Window.session
        local member = session and Window.memberPick and session.members[Window.memberPick]
        local field = Window.stat
        local map = member and Model.MemberBreakdown(member, field, session)
        if map then TipRecords(member.me and session or member, field, item[1], map[item[1]]) end
        TipSpell(item[1])
    end,
    member = function(_, m)
        local r, g, b = ClassColor(m.class)
        GameTooltip:AddLine(m.name, r, g, b)
        Pair("Damage", Num(m.damage or 0))
        Pair("Healing", Num(m.healing or 0))
        Pair("Taken", Num(m.taken or 0))
        for _, util in ipairs(Window.UTILITY) do
            local value = m[util[1]]
            if value and value > 0 then Pair(util[2], tostring(value)) end
        end
        if Window.memberPick ~= m.name then GameTooltip:AddLine("Click for their spells", 0.6, 0.65, 0.72) end
    end,
}
for kind, tip in pairs(TIPS) do Kit.TIPS[kind] = tip end

local rankedKicks, kickParts = {}, {}

function Window.KicksText(kicks, game)
    local list, tracked = Model.Ranked(kicks, Model.SPELL_CAP, rankedKicks)
    local total = math.max(tracked, game or 0)
    if total == 0 then return "" end
    local rest = total
    for i = 1, #list do
        local name, n = list[i][1], list[i][2]
        if name ~= Model.KICK_HIDDEN and #kickParts < Window.KICK_NAMES then
            kickParts[#kickParts + 1] = name .. " " .. n
            rest = rest - n
        end
    end
    if #kickParts == 0 then return "Kicks " .. total end
    if rest > 0 then kickParts[#kickParts + 1] = "other " .. rest end
    local text = "Kicks " .. total .. ": " .. table.concat(kickParts, ", ")
    for i = #kickParts, 1, -1 do kickParts[i] = nil end
    return text
end

function Window:BuildSide(frame)
    local side = CreateFrame("Frame", nil, frame)
    side:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    side:SetSize(Window.SIDE, Window.H)
    local edge = Paint(side, COLOR.line, "BORDER")
    edge:SetPoint("TOPRIGHT") edge:SetPoint("BOTTOMRIGHT") edge:SetWidth(1)
    local portrait = CreateFrame("Frame", nil, side)
    portrait:SetPoint("TOPLEFT", side, "TOPLEFT", 0, 0)
    portrait:SetSize(Window.SIDE - 1, Window.PORTRAIT)
    portrait:SetClipsChildren(true)
    local under = Paint(portrait, COLOR.line, "BORDER")
    under:SetPoint("BOTTOMLEFT") under:SetPoint("BOTTOMRIGHT") under:SetHeight(1)
    self.halo = Glow(portrait, 104, 104, "CENTER")
    self.ring = portrait:CreateTexture(nil, "BORDER")
    self.ring:SetTexture(Kit.CIRCLE)
    self.ring:SetSize(60, 60)
    self.ring:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    local hole = portrait:CreateTexture(nil, "ARTWORK")
    hole:SetTexture(Kit.CIRCLE)
    hole:SetVertexColor(0, 0, 0, 1)
    hole:SetSize(58, 58)
    hole:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    self.emblem = portrait:CreateTexture(nil, "OVERLAY")
    self.emblem:SetSize(54, 54)
    self.emblem:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    local mask = portrait:CreateMaskTexture()
    mask:SetTexture(Kit.CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(self.emblem)
    self.emblem:AddMaskTexture(mask)
    self.ribbon = Paint(portrait, COLOR.accent, "OVERLAY")
    self.ribbon:SetSize(70, 8)
    self.ribbon:SetPoint("CENTER", portrait, "TOPRIGHT", -12, -12)
    self.ribbon:SetRotation(-math.pi / 4)
    self.heroes = {}
    local top = Window.PORTRAIT + 2
    local height = math.floor((Window.H - top - 4) / 4)
    for i = 1, 4 do
        local card = CreateFrame("Frame", nil, side)
        card:SetPoint("TOPLEFT", side, "TOPLEFT", 9, -(top + (i - 1) * height))
        card:SetSize(Window.SIDE - 18, height)
        if i > 1 then
            local rule = Paint(card, COLOR.line, "BORDER")
            rule:SetPoint("TOPLEFT") rule:SetPoint("TOPRIGHT") rule:SetHeight(1)
        end
        card.label = Text(card, 10, COLOR.muted, "LEFT")
        card.label:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -8)
        card.value = Text(card, 19, COLOR.white, "LEFT")
        card.value:SetPoint("TOPLEFT", card.label, "BOTTOMLEFT", 0, -2)
        card.value:SetPoint("RIGHT", card, "RIGHT", 0, 0)
        card.note = Text(card, 10, COLOR.dim, "LEFT")
        card.note:SetPoint("TOPLEFT", card.value, "BOTTOMLEFT", 0, -3)
        card.note:SetPoint("RIGHT", card, "RIGHT", 0, 0)
        card.change = Text(card, 10, COLOR.good, "LEFT")
        card.change:SetPoint("TOPLEFT", card.note, "TOPLEFT", 0, 0)
        card.chip = Paint(card, COLOR.good)
        card.chip:SetHeight(12)
        card.chip:SetPoint("LEFT", card.change, "LEFT", -3, 0)
        card.chip:SetPoint("RIGHT", card.change, "RIGHT", 3, 0)
        card.chip:Hide()
        self.heroes[i] = card
    end
    self.counter = Kit.Counter(side)
    self:BuildGlint(self.heroes[1], height)
end

function Window:BuildGlint(card, height)
    local clip = CreateFrame("Frame", nil, card)
    clip:SetAllPoints(card)
    clip:SetClipsChildren(true)
    local shine = clip:CreateTexture(nil, "OVERLAY")
    shine:SetTexture(Window.SHINE)
    shine:SetSize(24, height)
    shine:SetPoint("RIGHT", clip, "LEFT", 0, 0)
    shine:SetBlendMode("ADD")
    shine:SetVertexColor(COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 0.7)
    shine:Hide()
    local group = shine:CreateAnimationGroup()
    local move = group:CreateAnimation("Translation")
    move:SetOffset(Window.SIDE, 0)
    move:SetDuration(Window.GLINT)
    if move.SetSmoothing then move:SetSmoothing("OUT") end
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(Window.GLINT * 0.6)
    fade:SetDuration(Window.GLINT * 0.4)
    group:SetScript("OnFinished", function() shine:Hide() end)
    self.glint, self.glintShine = group, shine
end

function Window:PlayGlint()
    self.glint:Stop()
    self.glintShine:Show()
    self.glint:Play()
end

function Window:BuildTabs(frame)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", Window.SIDE, 0)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    bar:SetHeight(Window.TAB_H)
    Paint(bar, { 1, 1, 1, 0.025 }):SetAllPoints()
    local under = Paint(bar, COLOR.line, "BORDER")
    under:SetPoint("BOTTOMLEFT") under:SetPoint("BOTTOMRIGHT") under:SetHeight(1)
    self.tabBar = bar
    self.tabButtons = {}
    for i, name in ipairs(Window.TABS) do
        local button = CreateFrame("Button", nil, bar)
        button:SetHeight(Window.TAB_H)
        button.label = Text(button, 12, COLOR.muted, "CENTER")
        button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
        button.label:SetText(name)
        button:SetScript("OnClick", function() Window:Select(name) end)
        button.tab = name
        self.tabButtons[i] = button
    end
    local indicator = CreateFrame("Frame", nil, bar)
    indicator:SetHeight(2)
    indicator.glow = Glow(indicator, 33, 12, "CENTER", "ARTWORK")
    indicator.line = Paint(indicator, COLOR.accent, "OVERLAY")
    indicator.line:SetAllPoints()
    local glide = indicator:CreateAnimationGroup()
    local move = glide:CreateAnimation("Translation")
    move:SetDuration(Window.GLIDE)
    if move.SetSmoothing then move:SetSmoothing("OUT") end
    glide:SetScript("OnFinished", function() Window:PlaceIndicator(Window.indicatorX) end)
    self.indicator, self.glide, self.glideMove = indicator, glide, move
    local close = CreateFrame("Button", nil, bar)
    close:SetSize(Window.TAB_H, Window.TAB_H)
    close:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    local divider = Paint(close, COLOR.line, "BORDER")
    divider:SetPoint("TOPLEFT") divider:SetPoint("BOTTOMLEFT") divider:SetWidth(1)
    close.label = Text(close, 14, COLOR.muted, "CENTER")
    close.label:SetPoint("CENTER", close, "CENTER", 0, 0)
    close.label:SetText("x")
    close.hl = Paint(close, { COLOR.bad[1], COLOR.bad[2], COLOR.bad[3], 0.25 })
    close.hl:SetAllPoints()
    close.hl:Hide()
    close:SetScript("OnEnter", function() close.hl:Show() close.label:SetTextColor(1, 1, 1) end)
    close:SetScript("OnLeave", function() close.hl:Hide() close.label:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3]) end)
    close:SetScript("OnClick", function() Window:Close() end)
    self.closeButton = close
    self.title = Text(bar, 10, COLOR.muted, "RIGHT")
    self.title:SetPoint("RIGHT", close, "LEFT", -8, 0)
    self.title:SetPoint("LEFT", bar, "LEFT", Window.TABS_W + 14, 0)
    local browse = CreateFrame("Button", nil, bar)
    browse:SetPoint("TOPLEFT", bar, "TOPLEFT", Window.TABS_W + 4, 0)
    browse:SetPoint("BOTTOMRIGHT", close, "BOTTOMLEFT", -2, 1)
    browse.hl = Paint(browse, COLOR.hover)
    browse.hl:SetAllPoints()
    browse.hl:Hide()
    browse:SetScript("OnEnter", function()
        browse.hl:Show()
        GameTooltip:SetOwner(browse, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Sessions", 1, 1, 1)
        GameTooltip:AddLine("Click to view another session: the one where you are, an open dungeon run, or a saved one.", COLOR.muted[1], COLOR.muted[2], COLOR.muted[3], true)
        GameTooltip:Show()
    end)
    browse:SetScript("OnLeave", function()
        browse.hl:Hide()
        GameTooltip:Hide()
    end)
    browse:SetScript("OnClick", function() Window:TogglePicker() end)
    self.browseButton = browse
    self.titleMark = Paint(bar, COLOR.good, "ARTWORK")
    self.titleMark:SetSize(5, 5)
    self.titleMark:SetRotation(math.pi / 4)
    self.titleMark:SetPoint("RIGHT", self.title, "LEFT", -5, 0)
    self.titleMark:Hide()
end

function Window:PlaceIndicator(x)
    self.indicator:ClearAllPoints()
    self.indicator:SetPoint("BOTTOMLEFT", self.tabBar, "BOTTOMLEFT", x, 0)
end

function Window:MoveIndicator(index, glide)
    local button = self.tabButtons[index]
    local x = button.x + button.pad
    self.indicator:SetWidth(button.textWidth)
    self.indicator.glow:SetWidth(button.textWidth + 12)
    local from = self.indicatorX
    self.glide:Stop()
    self.indicatorX = x
    if glide and from and from ~= x then
        self:PlaceIndicator(from)
        self.glideMove:SetOffset(x - from, 0)
        self.glide:Play()
        return true
    end
    self:PlaceIndicator(x)
    return false
end

function Window.TitleText(session)
    local name = Kit.KindText(session.kind, session.name)
    local run = session.kind == "run"
    local span = Model.Clock(run and math.max(0, session.lastAt - session.start) or session.seconds)
    local unit
    if run then unit = session.count == 1 and " pull" or " pulls" else unit = session.count == 1 and " fight" or " fights" end
    return "|cffeef0f4" .. name .. "|r   " .. span .. "  ·  " .. session.count .. unit
end

function Window:SetTitle(session)
    if not session then
        self.title:SetText("")
        self.titleMark:Hide()
        return
    end
    local text = Window.TitleText(session)
    if session.closed then text = Window.SAVED .. text end
    self.title:SetText(text)
    local color = Kit.KIND_COLOR[session.kind] or COLOR.good
    self.titleMark:SetVertexColor(color[1], color[2], color[3], 1)
    self.titleMark:Show()
end

function Window:BuildPicker()
    local picker = CreateFrame("Frame", nil, self.content)
    picker:SetFrameLevel(Window.PICK_LEVEL)
    picker:SetPoint("TOPRIGHT", self.tabBar, "BOTTOMRIGHT", -4, -2)
    picker:SetWidth(Window.PICK_W)
    picker:EnableMouse(true)
    Paint(picker, { 0.02, 0.024, 0.032, 0.98 }):SetAllPoints()
    Edges(picker)
    picker.rows = {}
    picker:Hide()
    self.picker = picker
    return picker
end

function Window:PickerRow(i)
    local picker = self.picker
    local row = picker.rows[i]
    if row then return row end
    local y = -Window.PICK_PAD - (i - 1) * Window.PICK_ROW
    row = CreateFrame("Button", nil, picker)
    row:SetHeight(Window.PICK_ROW)
    row:SetPoint("TOPLEFT", picker, "TOPLEFT", Window.PICK_PAD, y)
    row:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -Window.PICK_PAD, y)
    row.hl = Paint(row, COLOR.hover)
    row.hl:SetAllPoints()
    row.hl:Hide()
    row.mark = Paint(row, COLOR.good, "ARTWORK")
    row.mark:SetSize(5, 5)
    row.mark:SetRotation(math.pi / 4)
    row.mark:SetPoint("LEFT", row, "LEFT", 5, 0)
    row.name = Text(row, 11, COLOR.text, "LEFT")
    row.name:SetPoint("LEFT", row, "LEFT", 15, 0)
    row.info = Text(row, 10, COLOR.muted, "RIGHT")
    row.info:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row:SetScript("OnEnter", function() row.hl:Show() end)
    row:SetScript("OnLeave", function() row.hl:Hide() end)
    row:SetScript("OnClick", function() Window:Browse(row.session) end)
    picker.rows[i] = row
    return row
end

local browseList = {}

function Window.PickInfo(session, live, now, gold)
    local when = live and "open" or SA_EnemyRow.Ago(now - (session.lastAt or now))
    if gold then
        local book = session.gold
        if not (book and book.touched) then return when .. "  ·  no gold" end
        local Gold = SA_MeterGold
        local _, _, net = Gold.Totals(Gold.Complete(book))
        return when .. "  ·  " .. (net > 0 and "+" or "") .. Gold.CoinText(net, true) .. " net"
    end
    local run = session.kind == "run"
    local unit
    if run then unit = session.count == 1 and " pull" or " pulls" else unit = session.count == 1 and " fight" or " fights" end
    return when .. "  ·  " .. session.count .. unit
end

function Window:SetPickRow(row, session, label, info, color, on)
    row.session = session
    row.name:SetText(label)
    row.info:SetText(info)
    row.mark:SetVertexColor(color[1], color[2], color[3], 1)
    local text = on and COLOR.white or COLOR.text
    row.name:SetTextColor(text[1], text[2], text[3])
    row:SetAlpha(on and 1 or 0.9)
    row:Show()
end

function Window:ClosePicker()
    if self.picker then self.picker:Hide() end
end

function Window:TogglePicker()
    local picker = self.picker or self:BuildPicker()
    if picker:IsShown() then
        self:ClosePicker()
        return false
    end
    SoundAlerter.DamageMeterPost.Close()
    local list = Model.Browse(self.meter:Store(), browseList)
    local now = time()
    local gold = self.tab == "GOLD"
    self:SetPickRow(self:PickerRow(1), nil, "Where I am", self.meter:InCombat() and "live" or "follows you", COLOR.good, self.pinned == nil)
    for i, entry in ipairs(list) do
        local session = entry.session
        local label = Kit.KindText(session.kind, session.name)
        if not entry.live then label = label .. "  |cff7a8496saved|r" end
        self:SetPickRow(self:PickerRow(i + 1), session, label, Window.PickInfo(session, entry.live, now, gold), Kit.KIND_COLOR[session.kind] or COLOR.good, self.pinned == session)
    end
    for i = #list + 2, #picker.rows do picker.rows[i]:Hide() end
    picker:SetHeight(Window.PICK_PAD * 2 + (#list + 1) * Window.PICK_ROW)
    Kit.CrispNew()
    picker:Show()
    return true
end

function Window:Browse(session)
    self.pinned = session
    self.pick, self.memberPick = nil, nil
    SoundAlerter.DamageMeterPost.Close()
    self:ClosePicker()
    self:Refresh()
end

function Window:SetAccent(r, g, b)
    local accent = COLOR.accent
    accent[1], accent[2], accent[3] = r, g, b
    self.glows[1]:SetVertexColor(r, g, b, Window.GLOW_ALPHA)
    self.glows[2]:SetVertexColor(r, g, b, Window.FAR_GLOW_ALPHA)
    for _, edge in ipairs(self.edges) do edge:SetVertexColor(r, g, b, Window.EDGE_ALPHA) end
    Shade(self.topLine, r, g, b, 1, 0)
    self.halo:SetVertexColor(r, g, b, 0.3)
    self.ring:SetVertexColor(r, g, b, 1)
    self.ribbon:SetVertexColor(r, g, b, 1)
    self.indicator.line:SetVertexColor(r, g, b, 1)
    self.indicator.glow:SetVertexColor(r, g, b, 0.45)
end

function Window:BuildDam(body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    local left = math.floor(width * 0.58)
    local right = width - left - 12
    local rx = left + 12
    pane.title, pane.sub = Label(pane, 0, 0, left, "Abilities", "damage, share")
    pane.rows = Rows(pane, Window.ROWS, left, COLOR.dmg, 0, -16, "spell")
    for i, row in ipairs(pane.rows) do
        row:SetScript("OnMouseUp", function() Window:Pick(i) end)
    end
    local hy = -16 - Window.ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 6
    pane.hitTitle, pane.hitSub = Label(pane, 0, hy, left, "Hit table", "")
    pane.hits = Segments(pane, 0, hy - 15, left, Kit.OUT_COLORS)
    pane.hitNote = Text(pane, 10, COLOR.dim, "LEFT")
    pane.hitNote:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, hy - 33)
    pane.hitNote:SetWidth(left)
    pane.hitNote:SetWordWrap(true)
    pane.kickNote = Text(pane, 10, COLOR.muted, "LEFT")
    pane.kickNote:SetPoint("TOPLEFT", pane.hitNote, "BOTTOMLEFT", 0, -4)
    pane.kickNote:SetPoint("TOPRIGHT", pane.hitNote, "BOTTOMRIGHT", 0, -4)
    pane.kickNote:SetWordWrap(true)
    pane.detailTitle = Text(pane, 11, COLOR.text, "LEFT")
    pane.detailTitle:SetPoint("TOPLEFT", pane, "TOPLEFT", rx, 0)
    pane.detailTitle:SetWidth(right)
    pane.kv = {}
    for i = 1, 5 do pane.kv[i] = KeyValue(pane, rx, -18 - (i - 1) * 17, right) end
    pane.wait = Text(pane, 10, COLOR.dim, "LEFT")
    pane.wait:SetPoint("TOPLEFT", pane, "TOPLEFT", rx, -18)
    pane.wait:SetWidth(right)
    pane.wait:SetWordWrap(true)
    pane.wait:SetText("Shares, casts and per-cast numbers fill in a few seconds after the fight. The game hides them while it runs.")
    local ty = -18 - 5 * 17 - 6
    pane.targetTitle, pane.targetSub = Label(pane, rx, ty, right, "Targets", "")
    pane.targets = Rows(pane, Window.TARGET_ROWS, right, COLOR.dmg, rx, ty - 16, "target")
    local ry = ty - 16 - Window.TARGET_ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 6
    pane.recordTitle = Label(pane, rx, ry, right, "Records", "")
    pane.record = KeyValue(pane, rx, ry - 16, right)
    return pane
end

function Window:BuildDef(body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    local left = math.floor(width * 0.58)
    local right = width - left - 12
    local rx = left + 12
    pane.avoidTitle, pane.avoidSub = Label(pane, 0, 0, width, "Incoming attacks", "")
    pane.avoid = Segments(pane, 0, -15, width, Kit.IN_COLORS)
    pane.avoidNote = Text(pane, 10, COLOR.dim, "LEFT")
    pane.avoidNote:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -33)
    pane.avoidNote:SetWidth(width)
    local y = -52
    pane.takenTitle, pane.takenSub = Label(pane, 0, y, left, "Damage taken", "")
    pane.taken = Rows(pane, Window.TAKEN_ROWS, left, COLOR.taken, 0, y - 16, "taken")
    pane.healTitle, pane.healSub = Label(pane, rx, y, right, "Healing done", "")
    pane.heals = Rows(pane, Window.HEAL_ROWS, right, COLOR.heal, rx, y - 16, "heal")
    local dy = y - 16 - Window.HEAL_ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 6
    pane.deathTitle = Label(pane, rx, dy, right, "Deaths", "")
    pane.deaths = Text(pane, 11, COLOR.text, "LEFT")
    pane.deaths:SetPoint("TOPLEFT", pane, "TOPLEFT", rx, dy - 16)
    pane.deaths:SetWidth(right)
    return pane
end

function Window.HelpText(index)
    local item = Window.HELP[index]
    if index == 3 then return item[1], string.format(item[2], Model.MIN_SECONDS) end
    if index == 4 then return item[1], string.format(item[2], Model.IDLE_SECONDS / 60, Model.RUN_GRACE / 60) end
    if index == 6 then return item[1], string.format(item[2], Model.RUNS, Model.PVP, Model.WORLD_DAYS) end
    return item[1], item[2]
end

function Window:BuildHelp(body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    pane.mark = Paint(pane, COLOR.good, "ARTWORK")
    pane.mark:SetSize(6, 6)
    pane.mark:SetRotation(math.pi / 4)
    pane.mark:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, -4)
    pane.status = Text(pane, 11, COLOR.white, "LEFT")
    pane.status:SetPoint("TOPLEFT", pane, "TOPLEFT", 14, 0)
    pane.status:SetWidth(width - 14)
    local rule = Paint(pane, COLOR.line, "BORDER")
    rule:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -19)
    rule:SetSize(width, 1)
    local column = math.floor((width - 16) / 2)
    pane.blocks = {}
    for i = 1, #Window.HELP do
        local x = (i - 1) % 2 * (column + 16)
        local y = -28 - math.floor((i - 1) / 2) * 76
        local head = Text(pane, 10, COLOR.gold, "LEFT")
        head:SetPoint("TOPLEFT", pane, "TOPLEFT", x, y)
        local text = Text(pane, 10, COLOR.text, "LEFT")
        text:SetPoint("TOPLEFT", pane, "TOPLEFT", x, y - 14)
        text:SetWidth(column)
        text:SetWordWrap(true)
        local title, words = Window.HelpText(i)
        head:SetText(string.upper(title))
        text:SetText(words)
        pane.blocks[i] = { head = head, text = text }
    end
    return pane
end

function Window.StatusText(status, refresh, session)
    if status == "unavailable" then return "The game's damage meter is not available here.", COLOR.bad end
    if status == "combat" then return "In combat: reading the game's meter every " .. refresh .. " s.", COLOR.gold end
    if status == "saving" then return "Fight over: saved after 6 quiet seconds.", COLOR.gold end
    if session and session.count > 0 then return "Ready. Last fight saved at " .. date("%H:%M", session.lastAt) .. ".", COLOR.good end
    return "Ready. No fights saved yet.", COLOR.good
end

function Window:RenderHelp(session)
    local pane = self.panes["?"]
    if not pane then return end
    local meter = self.meter
    local text, color = Window.StatusText(meter:Status(), meter:GetSettings().refresh, session)
    pane.status:SetText(text)
    pane.mark:SetVertexColor(color[1], color[2], color[3], 1)
end

function Window:Build(meter)
    self.meter = meter
    Kit.Busy = function() return meter:InCombat() end
    local frame = CreateFrame("Frame", "SoundAlerterDamageMeterWindow", UIParent)
    frame:SetSize(Window.W, Window.H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)
    frame:EnableMouse(true)
    frame:Hide()
    self.frame = frame
    Paint(frame, COLOR.window):SetAllPoints()
    local ambient = CreateFrame("Frame", nil, frame)
    ambient:SetAllPoints(frame)
    ambient:SetClipsChildren(true)
    self.glows = { Glow(ambient, 640, 420, "TOPLEFT"), Glow(ambient, 420, 280, "BOTTOMRIGHT") }
    self.edges = Edges(frame)
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints(frame)
    self.content = content
    self:BuildSide(content)
    self:BuildTabs(content)
    self.topLine = Paint(content, COLOR.accent, "OVERLAY")
    self.topLine:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    self.topLine:SetSize(Window.SIDE, 2)
    local body = CreateFrame("Frame", nil, content)
    body:SetPoint("TOPLEFT", content, "TOPLEFT", Window.SIDE + 10, -(Window.TAB_H + 8))
    body:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -10, 8)
    local width = Window.W - Window.SIDE - 20
    self.body = body
    self.paneWidth = width
    self.panes, self.paneFades = {}, {}
    self.stat = "damage"
    self.empty = Text(body, 11, COLOR.dim, "LEFT")
    self.empty:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -20)
    self.empty:SetText("No fights yet this session. Fight something and the details show here.")
    self.newButton = CreateFrame("Button", nil, body)
    self.newButton:SetSize(118, 18)
    self.newButton:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
    Paint(self.newButton, COLOR.row):SetAllPoints()
    self.newButton.label = Text(self.newButton, 10, COLOR.muted, "CENTER")
    self.confirm = SA_ConfirmClick.New(Window.CONFIRM, function(armed)
        self.newButton.label:SetText(armed and "Click again to reset" or "New session")
    end)
    self.newButton.label:SetPoint("CENTER", self.newButton, "CENTER", 0, 0)
    self.newButton.label:SetText("New session")
    self.newButton:SetScript("OnClick", function() Window:NewSessionClick() end)
    SoundAlerter.DamageMeterPost.Build(self, content, body, self.newButton)
    local grow = frame:CreateAnimationGroup()
    local scale = grow:CreateAnimation("Scale")
    scale:SetDuration(Window.GROW)
    scale:SetScaleFrom(Window.GROW_FROM, Window.GROW_FROM)
    scale:SetScaleTo(1, 1)
    if scale.SetSmoothing then scale:SetSmoothing("OUT") end
    self.grow, self.growScale = grow, scale
    local reveal = content:CreateAnimationGroup()
    local fadeIn = reveal:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetStartDelay(Window.GROW - Window.TEXT_FADE)
    fadeIn:SetDuration(Window.TEXT_FADE)
    reveal:SetToFinalAlpha(true)
    self.reveal = reveal
    frame:SetScript("OnEvent", function(_, event)
        if event == "UPDATE_SHAPESHIFT_FORM" then Window:UpdateEmblem() end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "SoundAlerterDamageMeterWindow") end
    frame:SetScript("OnHide", function() Window:OnHidden() end)
    self.tab = "DAM"
    self.pick = nil
end

Window.BUILDERS = {
    DAM = function(window, body, width) return window:BuildDam(body, width) end,
    DEF = function(window, body, width) return window:BuildDef(body, width) end,
    PARTY = function(window, body, width) return window:BuildParty(body, width) end,
    GRAPH = function(window, body, width) return SoundAlerter.DamageMeterGraph.Build(window, body, width) end,
    GOLD = function(window, body, width) return SoundAlerter.DamageMeterGold.Build(window, body, width) end,
    RUNS = function(window, body, width) return SoundAlerter.DamageMeterRuns.Build(window, body, width) end,
    ["?"] = function(window, body, width) return window:BuildHelp(body, width) end,
}

function Window:Pane(name)
    local pane = self.panes[name]
    if pane then return pane end
    pane = Window.BUILDERS[name](self, self.body, self.paneWidth)
    local group = pane:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0.2)
    alpha:SetToAlpha(1)
    alpha:SetDuration(Window.PANE_FADE)
    group:SetToFinalAlpha(true)
    self.panes[name], self.paneFades[name] = pane, group
    Kit.CrispNew()
    return pane
end

function Window:LayoutTabs()
    local buttons = self.tabButtons
    local total = 0
    for i = 1, #buttons do
        local button = buttons[i]
        button.textWidth = math.ceil(button.label:GetStringWidth())
        total = total + button.textWidth
    end
    local pad = math.max(0, (Window.TABS_W - total) / #buttons / 2)
    local x = 0
    for i = 1, #buttons do
        local button = buttons[i]
        local width = button.textWidth + pad * 2
        button.x, button.pad = x, pad
        button:SetWidth(width)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", self.tabBar, "TOPLEFT", x, 0)
        if button.tab == self.tab and self.indicatorX then self:MoveIndicator(i, false) end
        x = x + width
    end
end

function Window:Fonts()
    local rescaled, count = Kit.Crisp(BarUtils:PixelsPerUnit(self.frame))
    if rescaled then self:LayoutTabs() end
    return count
end

function Window.ActiveFormIcon()
    if not (GetNumShapeshiftForms and GetShapeshiftFormInfo and C_Spell and C_Spell.GetSpellTexture) then return nil end
    local count = Plain(GetNumShapeshiftForms()) or 0
    for i = 1, count do
        local _, active, _, spellID = GetShapeshiftFormInfo(i)
        if Plain(active) == true then
            spellID = Plain(spellID)
            if type(spellID) ~= "number" then return nil end
            local ok, texture = pcall(C_Spell.GetSpellTexture, spellID)
            return ok and Plain(texture) or nil
        end
    end
    return nil
end

function Window:UpdateEmblem()
    local emblem = self.emblem
    local _, class = UnitClass("player")
    class = Plain(class)
    self:SetAccent(Kit.PlayerColor())
    local icon = Window.ActiveFormIcon()
    if icon then
        emblem:SetTexture(icon)
        emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        return
    end
    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        emblem:SetTexture(Kit.CLASS_ICONS)
        emblem:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    end
end

function Window:Place()
    local frame, holder = self.frame, SoundAlerter.DamageMeterStrip.Holder()
    local _, y = holder:GetCenter()
    local above = y and y < UIParent:GetHeight() / 2
    frame:ClearAllPoints()
    if above then
        frame:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 6)
    else
        frame:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -6)
    end
    self.growScale:SetOrigin(above and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
    return above
end

function Window:Open()
    local frame, meter = self.frame, self.meter
    frame:SetScale(meter:GetSettings().windowScale)
    self:Place()
    frame:Show()
    self:Fonts()
    self:UpdateEmblem()
    frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
    self.onMeter = self.onMeter or function(reason, dirty) Window:OnMeter(reason, dirty) end
    meter:Subscribe("window", self.onMeter)
    self:Select(self.tab, true)
    SoundAlerter.DamageMeterPost.Start()
    self.content:SetAlpha(0)
    self.grow:Play()
    self.reveal:Play()
end

function Window:Close()
    if self.frame then self.frame:Hide() end
end

function Window:OnHidden()
    self.frame:UnregisterEvent("UPDATE_SHAPESHIFT_FORM")
    self.meter:Unsubscribe("window")
    SoundAlerter.DamageMeterPost.Stop()
    self.pinned = nil
    self:ClosePicker()
    self.confirm:Disarm()
    Kit.CountStop(self.counter)
end

function Window:Toggle(meter)
    if not self.frame then self:Build(meter) end
    if self.frame:IsShown() then self:Close() else self:Open() end
end

function Window:IsOpen()
    return self.frame ~= nil and self.frame:IsShown()
end

function Window:Select(tab, quiet)
    self.tab = tab
    SoundAlerter.DamageMeterPost.Close()
    for i, button in ipairs(self.tabButtons) do
        local on = button.tab == tab
        local color = on and COLOR.white or COLOR.muted
        button.label:SetTextColor(color[1], color[2], color[3])
        if on then self:MoveIndicator(i, not quiet) end
    end
    self:Pane(tab)
    for name, pane in pairs(self.panes) do pane:SetShown(name == tab) end
    SoundAlerter.DamageMeterPost.Sync(self.tab)
    if not quiet and self.paneFades[tab] then self.paneFades[tab]:Play() end
    self:Refresh()
end

function Window:Session()
    local meter = self.meter
    local store = meter:Store()
    local session = self.pinned
    if session and not Model.Holds(store, session) then
        session = nil
        self.pinned = nil
    end
    session = session or meter:CurrentSession()
    if session then Model.Complete(session) end
    return session, store
end

function Window:Refresh()
    if self.meter:InCombat() and not self.pinned and not Window.STORED[self.tab] then
        self:OnLive(nil)
    else
        self:Render()
    end
end

function Window:OnMeter(reason, data)
    if reason == "start" then SoundAlerter.DamageMeterPost.Close() end
    if self.pinned and (reason == "live" or reason == "start" or reason == "kick") then
        Kit.iconRefused = nil
        return
    end
    if reason == "live" then
        self:OnLive(data)
    elseif reason == "start" then
        Kit.iconRefused = nil
        self:OnLive(nil)
    elseif reason == "kick" then
        if self.tab == "DAM" and self.meter:InCombat() and self:IsOpen() then self.panes.DAM.kickNote:SetText(Window.KicksText(self.meter:Counts().kicks)) end
    elseif reason == "gold" then
        if Window.STORED[self.tab] then self:Render() end
    elseif reason == "end" or reason == "saved" then
        if self.tab == "?" and self:IsOpen() then self:RenderHelp(self:Session()) end
    elseif reason == "fold" then
        self.counting = true
        self:Render()
        self.counting = false
        Kit.CountPlay(self.counter)
        local fold = data
        if fold and fold.fresh and self:IsOpen() then self:PlayGlint() end
    end
end

function Window:SetHero(card, hero)
    card.label:SetText(hero.label)
    local value
    if hero.text then
        value = hero.text
    elseif hero.value == nil then
        value = "-"
    elseif hero.percent then
        value = Percent(hero.value)
    else
        value = Num(hero.value)
    end
    if self.counting and type(hero.value) == "number" and not hero.text then
        Kit.CountAdd(self.counter, card.value, hero.value, hero.percent and Percent or Num)
    else
        card.value:SetText(value)
    end
    local text, good = Kit.ChangeText(hero.change, hero.label == "Taken")
    if text then
        local color = good and COLOR.good or COLOR.bad
        card.note:SetText("")
        card.change:SetTextColor(color[1], color[2], color[3])
        card.change:SetText(text)
        card.chip:SetVertexColor(color[1], color[2], color[3], 0.14)
        card.chip:Show()
    else
        Window.HideChange(card)
        card.note:SetText(hero.note or "")
    end
end

function Window.HideChange(card)
    card.change:SetText("")
    card.chip:Hide()
end

local ranked, rankedTargets, rankedHeals = {}, {}, {}
local detailLines = { { "Damage" }, { "Casts" }, { "Per cast" }, { "DPS" }, { "Share" } }

function Window:SetRows(rows, list, total)
    local top = list[1] and list[1][2] or 0
    for i, row in ipairs(rows) do
        local item = list[i]
        if item then
            row.item, row.total = item, total
            row.name:SetText(item[1])
            row.value:SetText(Num(item[2]))
            row.share:SetText(total > 0 and Percent(item[2] / total) or "")
            Fill(row, top > 0 and top or 1, item[2], self.counting)
            if row.icon then Kit.SetIcon(row, self.meter:IconFor(item[1])) end
            row:Show()
        else
            row.item = nil
            row:Hide()
        end
    end
end

function Window:Render()
    if not self:IsOpen() then return end
    if not self.counting then Kit.CountStop(self.counter) end
    local session, store = self:Session()
    self.session = session
    local gold = self.tab == "GOLD"
    local runs = self.tab == "RUNS"
    local has = gold or runs or (session ~= nil and session.count > 0)
    local help = self.tab == "?"
    self:SetTitle(Model.HasContent(session) and session or nil)
    self.empty:SetShown(not has and not help)
    for name, pane in pairs(self.panes) do pane:SetShown((has or help) and name == self.tab) end
    if help then self:RenderHelp(session) end
    if not has then
        for _, card in ipairs(self.heroes) do
            card.label:SetText("")
            card.value:SetText("-")
            card.note:SetText("")
            Window.HideChange(card)
        end
        SoundAlerter.DamageMeterPost.Sync(self.tab)
        return
    end
    local heroes, book
    if gold then
        heroes, book = SoundAlerter.DamageMeterGold.Heroes(self.panes.GOLD, session)
    elseif runs then
        heroes, book = SoundAlerter.DamageMeterRuns.Heroes(self.panes.RUNS, session)
    else
        heroes = Model.Heroes(self.tab, session, store)
    end
    for i, card in ipairs(self.heroes) do self:SetHero(card, heroes[i]) end
    if self.tab == "DEF" then
        self:RenderDef(session)
    elseif self.tab == "PARTY" then
        self:RenderParty(session)
    elseif self.tab == "GRAPH" then
        SoundAlerter.DamageMeterGraph.Render(self.panes.GRAPH, session, store)
    elseif gold then
        SoundAlerter.DamageMeterGold.Render(self.panes.GOLD, session, self.counting, book)
    elseif runs then
        SoundAlerter.DamageMeterRuns.Render(self.panes.RUNS, session, book)
    elseif not help then
        self:RenderDam(session, store)
    end
    SoundAlerter.DamageMeterPost.Sync(self.tab)
end

function Window:Pick(index)
    if self.meter:InCombat() then return end
    local item = self.spellList and self.spellList[index]
    if not item then return end
    self.pick = item[1]
    self:Render()
end

function Window:RenderDam(session, store)
    local pane = self.panes.DAM
    local list, total = Model.Ranked(session.spells, Window.ROWS, ranked)
    self.spellList = list
    pane.sub:SetText("damage, share")
    self:SetRows(pane.rows, list, total)
    local index = 1
    for i, item in ipairs(list) do
        if item[1] == self.pick then index = i end
    end
    for i, row in ipairs(pane.rows) do row:SetAlpha((list[i] and i ~= index) and 0.82 or 1) end
    local item = list[index]
    self.pick = item and item[1]
    pane.wait:Hide()
    pane.detailTitle:SetText(item and item[1] or "")
    local casts = item and session.casts[item[1]]
    local lines = detailLines
    lines[1][2] = item and Num(item[2]) or "-"
    lines[2][2] = casts and tostring(casts) or "-"
    lines[3][2] = (item and casts and casts > 0) and Num(item[2] / casts) or "-"
    lines[4][2] = (item and session.seconds > 0) and string.format("%.1f", item[2] / session.seconds) or "-"
    lines[5][2] = (item and total > 0) and Percent(item[2] / total) or "-"
    for i, kv in ipairs(pane.kv) do
        kv.key:SetText(lines[i][1])
        kv.value:SetText(lines[i][2])
        kv.key:Show() kv.value:Show() kv.rule:Show()
    end
    local targets, targetTotal = Model.Ranked(session.targets, Window.TARGET_ROWS, rankedTargets)
    pane.targetSub:SetText(Plain(IsInGroup and IsInGroup()) and "whole group" or "")
    self:SetRows(pane.targets, targets, targetTotal)
    local best = Model.BestDps(store, session.kind)
    pane.record.key:SetText("Best fight DPS")
    pane.record.value:SetText(best and Num(best) or "-")
    pane.hitSub:SetText(Plain(IsInGroup and IsInGroup()) and "solo only" or "")
    SetCounts(pane.hits, pane.hitNote, session.hits)
    pane.kickNote:SetText(Window.KicksText(session.kicks, Model.OwnInterrupts(session)))
end

function Window:RenderDef(session)
    local pane = self.panes.DEF
    local rate = Model.AvoidRate(session.avoid)
    pane.avoidSub:SetText(rate and (Percent(rate) .. " avoided") or "")
    SetCounts(pane.avoid, pane.avoidNote, session.avoid)
    local taken, takenTotal = Model.Ranked(session.takenSpells, Window.TAKEN_ROWS, ranked)
    pane.takenSub:SetText(Num(session.taken))
    self:SetRows(pane.taken, taken, math.max(takenTotal, session.taken))
    local heals, healTotal = Model.Ranked(session.healSpells, Window.HEAL_ROWS, rankedHeals)
    pane.healSub:SetText(session.seconds > 0 and (Num(session.healing / session.seconds) .. " HPS") or "")
    self:SetRows(pane.heals, heals, math.max(healTotal, session.healing))
    if session.deaths > 0 then
        pane.deaths:SetText(session.deaths == 1 and "1 death this session" or (session.deaths .. " deaths this session"))
    else
        pane.deaths:SetText("No deaths this session.")
    end
end

local function SetLive(text, row, field)
    if not row then
        text:SetText("0")
    elseif field == "amountPerSecond" then
        text:SetText(Kit.Rate(row[field]))
    else
        text:SetText(Live(row[field]))
    end
end

local function LiveRows(rows, source)
    local list = source and source.combatSpells
    if type(list) ~= "table" then
        for _, row in ipairs(rows) do row:Hide() end
        return
    end
    for i, row in ipairs(rows) do
        local spell = list[i]
        if spell then
            row.item = nil
            row.name:SetText(C_Spell.GetSpellName(spell.spellID))
            row.value:SetText(Live(spell.totalAmount))
            row.share:SetText("")
            Fill(row, source.maxAmount, spell.totalAmount)
            Kit.LiveIcon(row, spell.spellID)
            row:SetAlpha(1)
            row:Show()
        else
            row:Hide()
        end
    end
end

function Window:OnLive(dirty)
    if not self:IsOpen() then return end
    local meter = self.meter
    local counts = meter:Counts()
    local full = not dirty
    if full then
        Kit.CountStop(self.counter)
        for _, card in ipairs(self.heroes) do Window.HideChange(card) end
        self.empty:Hide()
        for name, pane in pairs(self.panes) do pane:SetShown(name == self.tab) end
    end
    local T = Enum.DamageMeterType
    if self.tab == "GRAPH" or Window.STORED[self.tab] then return end
    if self.tab == "?" then
        if full then self:RenderHelp(self:Session()) end
        return
    end
    if self.tab == "PARTY" then
        self:LiveParty(dirty)
        return
    end
    if self.tab == "DEF" then
        local pane = self.panes.DEF
        if not dirty or dirty[T.DamageTaken] or dirty.current then LiveRows(pane.taken, meter:LiveOwn("DamageTaken")) end
        if not dirty or dirty[T.HealingDone] or dirty.current then LiveRows(pane.heals, meter:LiveOwn("HealingDone")) end
        local heroes = self.heroes
        if full then
            pane.takenSub:SetText("")
            pane.healSub:SetText("")
            heroes[1].label:SetText("Taken")
            heroes[2].label:SetText("Avoided")
            heroes[3].label:SetText("Healing")
            for i = 1, 3 do heroes[i].note:SetText("") end
        end
        local rate = Model.AvoidRate(counts.avoid)
        pane.avoidSub:SetText(rate and (Percent(rate) .. " avoided") or "")
        SetCounts(pane.avoid, pane.avoidNote, counts.avoid)
        SetLive(heroes[1].value, meter:LiveOwnRow("DamageTaken"), "totalAmount")
        heroes[2].value:SetText(rate and Percent(rate) or "-")
        SetLive(heroes[3].value, meter:LiveOwnRow("HealingDone"), "totalAmount")
        return
    end
    local pane = self.panes.DAM
    local heroes = self.heroes
    if full then
        heroes[1].label:SetText("DPS")
        heroes[2].label:SetText("Damage")
        heroes[3].label:SetText("Crit")
        for i = 1, 3 do heroes[i].note:SetText("") end
        pane.sub:SetText("damage")
        pane.detailTitle:SetText("This fight")
        for _, kv in ipairs(pane.kv) do kv.key:Hide() kv.value:Hide() kv.rule:Hide() end
        pane.wait:Show()
    end
    if full or dirty[T.DamageDone] or dirty.current then
        LiveRows(pane.rows, meter:LiveOwn("DamageDone"))
        local row = meter:LiveOwnRow("DamageDone")
        SetLive(heroes[1].value, row, "amountPerSecond")
        SetLive(heroes[2].value, row, "totalAmount")
    end
    local crit = Model.CritRate(counts.hits)
    heroes[3].value:SetText(crit and Percent(crit) or "-")
    SetCounts(pane.hits, pane.hitNote, counts.hits)
    if full then pane.kickNote:SetText(Window.KicksText(counts.kicks)) end
end

function Window:BuildParty(body, width)
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    pane.stats = {}
    for i, stat in ipairs(Window.STATS) do
        local button = CreateFrame("Button", nil, pane)
        button:SetSize(58, 15)
        button:SetPoint("TOPLEFT", pane, "TOPLEFT", (i - 1) * 62, 0)
        button.back = Paint(button, COLOR.row)
        button.back:SetAllPoints()
        button.label = Text(button, 10, COLOR.muted, "CENTER")
        button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
        button.label:SetText(string.upper(stat[2]))
        button.stat = stat[1]
        button:SetScript("OnClick", function() Window:SetStat(stat[1]) end)
        pane.stats[i] = button
    end
    pane.hint = Text(pane, 10, COLOR.muted, "RIGHT")
    pane.hint:SetPoint("TOPRIGHT", pane, "TOPLEFT", width, -2)
    pane.rows = Rows(pane, Window.MEMBER_ROWS, width, COLOR.dmg, 0, -20, "member")
    for i, row in ipairs(pane.rows) do
        row:SetScript("OnMouseUp", function() Window:PickMember(i) end)
    end
    local gy = -20 - Window.MEMBER_ROWS * (Kit.ROW_H + Kit.ROW_GAP) - 8
    pane.grid = CreateFrame("Frame", nil, pane)
    pane.grid:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, gy)
    pane.grid:SetSize(width, 16 * (#Window.UTILITY + 1))
    local first = 90
    local column = math.floor((width - first) / Window.MEMBER_COLUMNS)
    pane.heads, pane.cells = {}, {}
    for c = 1, Window.MEMBER_COLUMNS do
        local head = Text(pane.grid, 10, COLOR.muted, "RIGHT")
        head:SetPoint("TOPRIGHT", pane.grid, "TOPLEFT", first + c * column, 0)
        head:SetWidth(column - 4)
        pane.heads[c] = head
    end
    for r, util in ipairs(Window.UTILITY) do
        local y = -16 * r
        local label = Text(pane.grid, 11, COLOR.muted, "LEFT")
        label:SetPoint("TOPLEFT", pane.grid, "TOPLEFT", 0, y)
        label:SetText(util[2])
        local rule = Paint(pane.grid, COLOR.line, "BORDER")
        rule:SetHeight(1)
        rule:SetWidth(width)
        rule:SetPoint("TOPLEFT", pane.grid, "TOPLEFT", 0, y + 2)
        pane.cells[r] = {}
        for c = 1, Window.MEMBER_COLUMNS do
            local cell = Text(pane.grid, 11, COLOR.white, "RIGHT")
            cell:SetPoint("TOPRIGHT", pane.grid, "TOPLEFT", first + c * column, y)
            pane.cells[r][c] = cell
        end
    end
    pane.detail = CreateFrame("Frame", nil, pane)
    pane.detail:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, gy)
    pane.detail:SetSize(width, 16 + Window.DETAIL_ROWS * (Kit.ROW_H + Kit.ROW_GAP) + 16)
    pane.detailTitle, pane.detailSub = Label(pane.detail, 0, 0, width, "", "their last fight")
    pane.detailRows = Rows(pane.detail, Window.DETAIL_ROWS, width, COLOR.dmg, 0, -16, "detail")
    pane.detailNote = Text(pane.detail, 10, COLOR.dim, "LEFT")
    pane.detailNote:SetPoint("TOPLEFT", pane.detail, "TOPLEFT", 0, -18)
    pane.detailNote:SetText("Not saved for this session, and the game no longer keeps that fight.")
    pane.detail:Hide()
    return pane
end

local DARK = { 0.1, 0.07, 0.02 }

function Window:StatButtons()
    for _, button in ipairs(self.panes.PARTY.stats) do
        local on = button.stat == self.stat
        local back = on and COLOR.accent or COLOR.row
        button.back:SetVertexColor(back[1], back[2], back[3], back[4] or 1)
        local color = on and DARK or COLOR.muted
        button.label:SetTextColor(color[1], color[2], color[3])
    end
end

function Window:SetStat(stat)
    self.stat = stat
    self.memberPick = nil
    self:Refresh()
end

function Window:PickMember(index)
    if self.meter:InCombat() then return end
    local member = self.memberList and self.memberList[index]
    if not member then return end
    if self.memberPick == member.name then self.memberPick = nil else self.memberPick = member.name end
    self:Render()
end

function Window:StatInfo()
    for _, stat in ipairs(Window.STATS) do
        if stat[1] == self.stat then return stat[2], stat[3] end
    end
    return "Damage", "DamageDone"
end

local memberRanked, detailRanked, columnRanked = {}, {}, {}
local NONE = {}

function Window:RenderParty(session)
    local pane = self.panes.PARTY
    local stat = self.stat
    self:StatButtons()
    pane.hint:SetText("click a member for details")
    local list, total = Model.RankMembers(session.members, stat, Window.MEMBER_ROWS, memberRanked)
    self.memberList = list
    local top = list[1] and list[1][stat] or 0
    for i, row in ipairs(pane.rows) do
        local m = list[i]
        if m then
            local r, g, b = ClassColor(m.class)
            BarColor(row, r, g, b)
            row.item = m
            Kit.SetClassIcon(row, m.class)
            row.name:SetText(i .. "  " .. m.name)
            row.value:SetText(Num(m[stat]))
            row.share:SetText(total > 0 and Percent(m[stat] / total) or "")
            Fill(row, top > 0 and top or 1, m[stat], self.counting)
            row:SetAlpha((self.memberPick and self.memberPick ~= m.name) and 0.82 or 1)
            row:Show()
        else
            row:Hide()
        end
    end
    local picked = self.memberPick and session.members[self.memberPick]
    pane.grid:SetShown(not picked)
    pane.detail:SetShown(picked ~= nil and picked ~= false)
    if picked then
        local label = self:StatInfo()
        pane.detailTitle:SetText(picked.name .. ": " .. string.lower(label))
        local spells, scope = self.meter:MemberSpells(picked, stat, session)
        pane.memberSpells, pane.memberScope = spells, scope
        local rows, sum = Model.Ranked(spells or NONE, Window.DETAIL_ROWS, detailRanked)
        self:SetRows(pane.detailRows, rows, sum)
        pane.detailSub:SetText(scope == "session" and "this session" or "their last fight")
        pane.detailNote:SetShown(spells == nil)
        return
    end
    local columns = Model.RankMembers(session.members, "damage", Window.MEMBER_COLUMNS, columnRanked)
    for c, head in ipairs(pane.heads) do
        local m = columns[c]
        head:SetText(m and FirstName(m.name) or "")
        for r, util in ipairs(Window.UTILITY) do
            pane.cells[r][c]:SetText(m and tostring(m[util[1]]) or "")
        end
    end
end

function Window:LiveParty(dirty)
    local pane = self.panes.PARTY
    if not dirty then
        self:StatButtons()
        pane.hint:SetText("as the game shows it in combat")
        pane.detail:Hide()
        pane.grid:Show()
        for _, row in ipairs(pane.rows) do row.liveClass = false end
    end
    local _, name = self:StatInfo()
    if dirty and not dirty[Enum.DamageMeterType[name]] and not dirty.current then return end
    local session = self.meter:Live(name)
    local sources = session and session.combatSources
    for i, row in ipairs(pane.rows) do
        local source = type(sources) == "table" and sources[i]
        if source then
            local class = Plain(source.classFilename)
            if row.liveClass ~= class then
                row.liveClass = class
                BarColor(row, ClassColor(class))
                Kit.SetClassIcon(row, class)
            end
            row.item = nil
            row.name:SetText(source.name)
            row.value:SetText(Live(source.totalAmount))
            row.share:SetText("")
            Fill(row, session.maxAmount, source.totalAmount)
            row:SetAlpha(1)
            row:Show()
        else
            row:Hide()
        end
    end
end

function Window:NewSessionClick()
    if not self.confirm:Press() then return end
    local shown = self.session
    self.pinned = nil
    self.memberPick = nil
    self.meter:NewSession(shown)
    self:Render()
end

local SHOWN = {
    PARTY = function(window, session, out)
        local member = session and window.memberPick and session.members[window.memberPick]
        if not member then return end
        local pane = window.panes.PARTY
        out.member, out.memberSpells, out.memberScope = member.name, pane.memberSpells, pane.memberScope
    end,
    GRAPH = function(window, session, out) SoundAlerter.DamageMeterGraph.Shown(window.panes.GRAPH, session, out) end,
    GOLD = function(window, session, out) SoundAlerter.DamageMeterGold.Shown(window.panes.GOLD, session, out) end,
    RUNS = function(_, _, out) SoundAlerter.DamageMeterRuns.Shown(out) end,
}

function Window:Shown(out)
    for key in pairs(out) do out[key] = nil end
    local session = self.session
    out.tab, out.session, out.store, out.stat = self.tab, session, self.meter:Store(), self.stat
    out.kindText, out.memberRows = Kit.KindText, Window.MEMBER_ROWS
    local fill = SHOWN[self.tab]
    if fill then fill(self, session, out) end
    return out
end

SoundAlerter.DamageMeterWindow = Window
