local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local BarUtils = SoundAlerter.BarUtils

local Kit = SoundAlerter.DamageMeterKit
local COLOR, Paint, Edges, Glow = Kit.COLOR, Kit.Paint, Kit.Edges, Kit.Glow
local Text, Num, Live, Percent, Fill = Kit.Text, Kit.Num, Kit.Live, Kit.Percent, Kit.Fill

local Window = {}

Window.W, Window.H, Window.HEAD_H, Window.PAD = 720, 264, 24, 8
Window.LENS_W, Window.HEAD_W, Window.SIDE_W, Window.GAP = 86, 148, 188, 12
Window.ROWS, Window.SIDE_ROWS, Window.LINES, Window.VIEWS = 6, 5, 6, 6
Window.VIEW_H, Window.LINE_H, Window.PORTRAIT = 15, 17, 30
Window.GROW, Window.GROW_FROM = 0.25, 0.2
Window.TEXT_FADE = Window.GROW / 3
Window.PANE_FADE, Window.GLINT, Window.PULSE = 0.16, 0.8, 0.6
Window.SHINE = "Interface\\AddOns\\SoundAlerter\\Textures\\sp_shine"
Window.GLOW_ALPHA, Window.FAR_GLOW_ALPHA, Window.EDGE_ALPHA = 0.17, 0.06, 0.22
Window.PICK_W, Window.PICK_ROW, Window.PICK_PAD, Window.PICK_LEVEL = 260, 18, 4, 60
Window.SAVED = "|cffffd100Saved|r  "
Window.LENSES, Window.PAGES = {}, {}
Window.CELLS = {
    damage = { "dealt", "spells" }, healing = { "taken", "healing" }, taken = { "taken", "taken" },
    net = { "earned" }, pulls = { "dealt", "spells", true },
}
Window.HELP = {
    { "The tape", "One block per fight. Taller means more of what the open page shows, the thin line is its length, a gold diamond is a boss, an x is a death. Click a block and the window is about it." },
    { "Where it comes from", "The game's own damage meter. SoundAlerter reads it and saves each fight, so the numbers match what the game counts." },
    { "In combat", "Addons can show the game's numbers but not compare them. Bars measure against the top of the list, and details wait until the fight ends." },
    { "After a fight", "Each fight is saved once, after 6 quiet seconds. Fights under %d s count in totals, not in averages or records." },
    { "Per fight", "A fight keeps its top %d abilities, top %d hits taken and top %d heals. Targets, hits, kicks and gold are kept for the whole session." },
    { "Sessions", "World: new at login or after %d min without a fight. Dungeon: one run per visit with %d min grace. A fight with an enemy player is World PvP." },
    { "Hits and avoided", "Counted from combat text on you and your target, so in a group the hits are only exact when you fight alone. Kicks come from SoundAlerter's own detection." },
    { "Kept", "%d dungeon runs, %d PvP sessions and %d days of world play. The last 5 runs and 3 sessions of each other kind keep full detail: see Sessions." },
}
Window.WAIT = "Shares, comparisons and per-cast numbers show a few seconds after the fight. The game hides them while it runs."

local function Pair(left, right)
    GameTooltip:AddDoubleLine(left, right, COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 1, 1, 1)
end

local function Lit(button, on)
    local back, ink = on and COLOR.accent or COLOR.row, on and Kit.INK or COLOR.muted
    button.on = on
    button.back:SetVertexColor(back[1], back[2], back[3], on and 1 or back[4])
    button.label:SetTextColor(ink[1], ink[2], ink[3])
end

local function Button(parent, width, height, size, label, click)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.back = Paint(button, COLOR.row)
    button.back:SetAllPoints()
    button.label = Text(button, size, COLOR.muted, "CENTER")
    button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.label:SetText(label or "")
    button:SetScript("OnEnter", function() if not button.on then button.label:SetTextColor(1, 1, 1) end end)
    button:SetScript("OnLeave", function() Lit(button, button.on) end)
    button:SetScript("OnClick", click)
    return button
end

local function Fade(frame)
    local group = frame:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0.2)
    alpha:SetToAlpha(1)
    alpha:SetDuration(Window.PANE_FADE)
    group:SetToFinalAlpha(true)
    return group
end

function Window:BuildHeader(content)
    local bar = CreateFrame("Frame", nil, content)
    bar:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    bar:SetSize(Window.W, Window.HEAD_H)
    Paint(bar, { 1, 1, 1, 0.025 }):SetAllPoints()
    local under = Paint(bar, COLOR.line, "BORDER")
    under:SetPoint("BOTTOMLEFT") under:SetPoint("BOTTOMRIGHT") under:SetHeight(1)
    self.bar = bar
    self.topLine = Paint(bar, COLOR.accent, "OVERLAY")
    self.topLine:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    self.topLine:SetSize(Window.LENS_W + Window.PAD, 2)
    self.titleMark = Paint(bar, COLOR.good, "ARTWORK")
    self.titleMark:SetSize(5, 5)
    self.titleMark:SetRotation(math.pi / 4)
    self.titleMark:SetPoint("LEFT", bar, "LEFT", 10, 0)
    self.title = Text(bar, 12, COLOR.white, "LEFT")
    self.title:SetPoint("LEFT", bar, "LEFT", 21, 0)
    self.meta = Text(bar, 10, COLOR.muted, "LEFT")
    self.meta:SetPoint("LEFT", self.title, "RIGHT", 8, 0)
    self.dot = bar:CreateTexture(nil, "OVERLAY")
    self.dot:SetTexture(Kit.CIRCLE)
    self.dot:SetSize(6, 6)
    self.dot:SetVertexColor(COLOR.bad[1], COLOR.bad[2], COLOR.bad[3], 1)
    self.dot:SetPoint("LEFT", self.meta, "RIGHT", 7, 0)
    self.dot:Hide()
    local pulse = self.dot:CreateAnimationGroup()
    local beat = pulse:CreateAnimation("Alpha")
    beat:SetFromAlpha(1)
    beat:SetToAlpha(0.3)
    beat:SetDuration(Window.PULSE)
    pulse:SetLooping("BOUNCE")
    self.pulse = pulse
    local close = Button(bar, 20, 18, 13, "x", function() Window:Close() end)
    close:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    self.closeButton = close
    self.helpButton = Button(bar, 20, 18, 11, "?", function() Window:ToggleHelp() end)
    self.helpButton:SetPoint("RIGHT", close, "LEFT", -3, 0)
    self.newButton = Button(bar, 92, 18, 10, "New session", function() Window:NewSessionClick() end)
    self.newButton:SetPoint("RIGHT", self.helpButton, "LEFT", -3, 0)
    self.confirm = SA_ConfirmClick.New(function(armed)
        self.newButton.label:SetText(armed and "Click again to reset" or "New session")
    end)
    self.browseButton = Button(bar, 62, 18, 10, "Sessions", function() Window:TogglePicker() end)
    SoundAlerter.DamageMeterPost.Build(self, content, bar, self.newButton)
    self.browseButton:SetPoint("RIGHT", SoundAlerter.DamageMeterPost.button, "LEFT", -3, 0)
    self.meta:SetPoint("RIGHT", self.browseButton, "LEFT", -20, 0)
end

function Window:BuildLens(content)
    local body = CreateFrame("Frame", nil, content)
    local top = Window.HEAD_H + SoundAlerter.DamageMeterTape.H + 8
    body:SetPoint("TOPLEFT", content, "TOPLEFT", Window.PAD, -top)
    body:SetSize(Window.W - Window.PAD * 2, Window.H - top - 6)
    self.body = body
    self.lensButtons = {}
    for i, lens in ipairs(Window.LENSES) do
        local button = Button(body, Window.LENS_W, 27, 12, lens.label, function() Window:Select(lens.key) end)
        button:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(i - 1) * 31)
        button.key = lens.key
        self.lensButtons[i] = button
    end
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    self.pane, self.paneFade = pane, Fade(pane)
    self:BuildHead(pane, Window.LENS_W + Window.GAP)
    local x = Window.LENS_W + Window.HEAD_W + Window.GAP * 2
    self.listW = Window.W - Window.PAD * 2 - x - Window.GAP - Window.SIDE_W
    self:BuildList(pane, x, self.listW)
    self:BuildSide(pane, x + self.listW + Window.GAP, Window.SIDE_W)
end

function Window:BuildHead(pane, x)
    local head = CreateFrame("Frame", nil, pane)
    head:SetPoint("TOPLEFT", pane, "TOPLEFT", x, 0)
    head:SetSize(Window.HEAD_W, Window.H - 122)
    head:SetClipsChildren(true)
    head.scope = Text(head, 10, COLOR.muted, "LEFT")
    head.scope:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
    head.name = Text(head, 13, COLOR.gold, "LEFT")
    head.name:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -14)
    head.name:SetWidth(Window.HEAD_W - Window.PORTRAIT - 4)
    head.value = Text(head, 24, COLOR.white, "LEFT")
    head.value:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -36)
    head.value:SetWidth(Window.HEAD_W)
    head.unit = Text(head, 10, COLOR.muted, "LEFT")
    head.unit:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -63)
    head.unit:SetWidth(Window.HEAD_W)
    head.second = Text(head, 12, COLOR.text, "LEFT")
    head.second:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -82)
    head.second:SetWidth(Window.HEAD_W)
    head.third = Text(head, 12, COLOR.text, "LEFT")
    head.third:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -99)
    head.third:SetWidth(Window.HEAD_W)
    local shine = head:CreateTexture(nil, "OVERLAY")
    shine:SetTexture(Window.SHINE)
    shine:SetSize(24, 60)
    shine:SetPoint("RIGHT", head, "TOPLEFT", 0, -46)
    shine:SetBlendMode("ADD")
    shine:SetVertexColor(COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 0.7)
    shine:Hide()
    local glint = shine:CreateAnimationGroup()
    local move = glint:CreateAnimation("Translation")
    move:SetOffset(Window.HEAD_W + 24, 0)
    move:SetDuration(Window.GLINT)
    if move.SetSmoothing then move:SetSmoothing("OUT") end
    glint:SetScript("OnFinished", function() shine:Hide() end)
    self.head, self.glint, self.glintShine = head, glint, shine
    self.counter = Kit.Counter(head)
end

function Window:BuildList(pane, x, width)
    self.viewButtons = {}
    for i = 1, Window.VIEWS do
        self.viewButtons[i] = Button(pane, 10, Window.VIEW_H, 10, "", function(button) Window:SelectView(button.key) end)
        self.viewButtons[i]:Hide()
    end
    self.listX = x
    self.rows = Kit.Rows(pane, Window.ROWS, width, COLOR.dmg, x, -(Window.VIEW_H + 5), "spell")
    for i, row in ipairs(self.rows) do row:SetScript("OnMouseUp", function() Window:PickRow(i) end) end
    self.note = Text(pane, 11, COLOR.dim, "LEFT")
    self.note:SetPoint("TOPLEFT", pane, "TOPLEFT", x, -(Window.VIEW_H + 9))
    self.note:SetWidth(width)
    self.note:SetWordWrap(true)
end

local function LineEnter(line)
    local item = line.item
    if not item or not GameTooltip then return end
    GameTooltip:SetOwner(line, "ANCHOR_LEFT")
    GameTooltip:AddLine(item.label, 1, 1, 1)
    Pair("Now", Window.CompareText(item, item.now))
    if item.average then Pair("Average", Window.CompareText(item, item.average)) end
    if item.best then Pair("Best", Window.CompareText(item, item.best)) end
    if not item.average then GameTooltip:AddLine("Nothing to compare with yet.", 0.6, 0.65, 0.72) end
    GameTooltip:Show()
end

local function LineLeave()
    if GameTooltip then GameTooltip:Hide() end
end

function Window:BuildSide(pane, x, width)
    local side = CreateFrame("Frame", nil, pane)
    side:SetPoint("TOPLEFT", pane, "TOPLEFT", x, 0)
    side:SetSize(width, Window.H - 122)
    self.side = side
    side.title, side.sub = Kit.Label(side, 0, 0, width, "", "")
    side.title:SetPoint("RIGHT", side.sub, "LEFT", -6, 0)
    side.lines = {}
    for i = 1, Window.LINES do
        local line = CreateFrame("Frame", nil, side)
        line:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -17 - (i - 1) * Window.LINE_H)
        line:SetSize(width, Window.LINE_H)
        line.value = Text(line, 11, COLOR.white, "RIGHT")
        line.value:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, 0)
        line.key = Text(line, 11, COLOR.muted, "LEFT")
        line.key:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
        line.key:SetPoint("RIGHT", line.value, "LEFT", -6, 0)
        local rule = Paint(line, COLOR.line, "BORDER")
        rule:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 1)
        rule:SetSize(width, 1)
        line:EnableMouse(true)
        line:SetScript("OnEnter", LineEnter)
        line:SetScript("OnLeave", LineLeave)
        side.lines[i] = line
    end
    side.rows = Kit.Rows(side, Window.SIDE_ROWS, width, COLOR.dmg, 0, -17, "detail")
    side.text = Text(side, 10, COLOR.dim, "LEFT")
    side.text:SetWidth(width)
    side.text:SetWordWrap(true)
    side.buttons = {}
    for r = 1, 2 do
        side.buttons[r] = {}
        for i = 1, 3 do
            side.buttons[r][i] = Button(side, 10, 16, 10, "", function(button) button.act(Window, button.key) end)
        end
    end
end

function Window:BuildPicker()
    local picker = CreateFrame("Frame", nil, self.content)
    picker:SetFrameLevel(Window.PICK_LEVEL)
    picker:SetPoint("TOPRIGHT", self.browseButton, "BOTTOMRIGHT", 0, -3)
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
    row.info = Text(row, 10, COLOR.muted, "RIGHT")
    row.info:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.name = Text(row, 11, COLOR.text, "LEFT")
    row.name:SetPoint("LEFT", row, "LEFT", 15, 0)
    row.name:SetPoint("RIGHT", row.info, "LEFT", -6, 0)
    row:SetScript("OnEnter", function() row.hl:Show() end)
    row:SetScript("OnLeave", function() row.hl:Hide() end)
    row:SetScript("OnClick", function() Window:Browse(row.session) end)
    picker.rows[i] = row
    return row
end

local browseList = {}

function Window.CountText(session)
    local unit = session.kind == "run" and " pull" or " fight"
    return session.count .. unit .. (session.count == 1 and "" or "s")
end

function Window.PickInfo(session, live, now, gold)
    local when = live and "open" or SA_EnemyRow.Ago(now - (session.lastAt or now))
    if gold then
        local book = session.gold
        if not (book and book.touched) then return when .. "  ·  no gold" end
        local Gold = SA_MeterGold
        local _, _, net = Gold.Totals(Gold.Complete(book))
        return when .. "  ·  " .. (net > 0 and "+" or "") .. Gold.CoinText(net, true) .. " net"
    end
    return when .. "  ·  " .. Window.CountText(session)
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
    local now, gold = time(), self:Page().money
    self:SetPickRow(self:PickerRow(1), nil, "Where I am", self.meter:InCombat() and "live" or "follows you", COLOR.good, self.pinned == nil)
    for i, entry in ipairs(list) do
        local session = entry.session
        local label = Kit.KindText(session.kind, session.name)
        if not entry.live then label = label .. "  |cff7a8496saved|r" end
        self:SetPickRow(self:PickerRow(i + 1), session, label, Window.PickInfo(session, entry.live, now, gold), Kit.KIND_COLOR[session.kind] or COLOR.good, self.pinned == session)
    end
    for i = #list + 2, #picker.rows do picker.rows[i]:Hide() end
    picker:SetHeight(Window.PICK_PAD * 2 + (#list + 1) * Window.PICK_ROW)
    picker:Show()
    return true
end

function Window:Browse(session)
    self.pinned = session
    self:Forget()
    SoundAlerter.DamageMeterPost.Close()
    self:ClosePicker()
    self:Refresh()
end

function Window:Forget()
    self.pull, self.follow, self.pick, self.memberPick, self.page = nil, false, nil, nil, 0
end

function Window.HelpText(index)
    local item = Window.HELP[index]
    local title, text = item[1], item[2]
    if title == "After a fight" then return title, string.format(text, Model.MIN_SECONDS) end
    if title == "Per fight" then return title, string.format(text, Model.PULL_SPELLS, Model.PULL_OTHERS, Model.PULL_OTHERS) end
    if title == "Sessions" then return title, string.format(text, Model.IDLE_SECONDS / 60, Model.RUN_GRACE / 60) end
    if title == "Kept" then return title, string.format(text, Model.RUNS, Model.PVP, Model.WORLD_DAYS) end
    return title, text
end

function Window:BuildHelp()
    local pane = CreateFrame("Frame", nil, self.content)
    pane:SetPoint("TOPLEFT", self.content, "TOPLEFT", 10, -(Window.HEAD_H + 8))
    pane:SetPoint("BOTTOMRIGHT", self.content, "BOTTOMRIGHT", -10, 6)
    pane.mark = Paint(pane, COLOR.good, "ARTWORK")
    pane.mark:SetSize(6, 6)
    pane.mark:SetRotation(math.pi / 4)
    pane.mark:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, -4)
    pane.status = Text(pane, 11, COLOR.white, "LEFT")
    pane.status:SetPoint("TOPLEFT", pane, "TOPLEFT", 14, 0)
    local width = Window.W - 20
    local column = math.floor((width - 36) / 4)
    pane.blocks = {}
    for i = 1, #Window.HELP do
        local x = (i - 1) % 4 * (column + 12)
        local y = -22 - math.floor((i - 1) / 4) * 104
        local head = Text(pane, 11, COLOR.gold, "LEFT")
        head:SetPoint("TOPLEFT", pane, "TOPLEFT", x, y)
        local text = Text(pane, 10, COLOR.text, "LEFT")
        text:SetPoint("TOPLEFT", pane, "TOPLEFT", x, y - 14)
        text:SetWidth(column)
        text:SetWordWrap(true)
        local title, words = Window.HelpText(i)
        head:SetText(title)
        text:SetText(words)
        pane.blocks[i] = { head = head, text = text }
    end
    pane:Hide()
    self.helpPane = pane
    return pane
end

function Window.StatusText(status, refresh, session)
    if status == "unavailable" then return "The game's damage meter is not available here.", COLOR.bad end
    if status == "combat" then return "In combat: reading the game's meter every " .. refresh .. " s.", COLOR.gold end
    if status == "saving" then return "Fight over: saved after 6 quiet seconds.", COLOR.gold end
    if session and session.count > 0 then return "Ready. Last fight saved at " .. date("%H:%M", session.lastAt) .. ".", COLOR.good end
    return "Ready. No fights saved yet.", COLOR.good
end

function Window:RenderHelp()
    local pane = self.helpPane
    if not (pane and self.help) then return end
    local meter = self.meter
    local text, color = Window.StatusText(meter:Status(), meter:GetSettings().refresh, (self:Session()))
    pane.status:SetText(text)
    pane.mark:SetVertexColor(color[1], color[2], color[3], 1)
end

function Window:ToggleHelp()
    self.help = not self.help
    if self.help and not self.helpPane then self:BuildHelp() end
    if self.helpPane then self.helpPane:SetShown(self.help) end
    self.tape:SetShown(not self.help)
    self.body:SetShown(not self.help)
    Lit(self.helpButton, self.help)
    SoundAlerter.DamageMeterPost.Close()
    self:ClosePicker()
    self:Refresh()
end

function Window:Build(meter)
    self.meter = meter
    local frame = CreateFrame("Frame", "SoundAlerterDamageMeterWindow", UIParent)
    frame:SetSize(Window.W, Window.H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    self.frame = frame
    Paint(frame, COLOR.window):SetAllPoints()
    local ambient = CreateFrame("Frame", nil, frame)
    ambient:SetAllPoints(frame)
    ambient:SetClipsChildren(true)
    self.glows = { Glow(ambient, 760, 380, "TOPLEFT"), Glow(ambient, 420, 280, "BOTTOMRIGHT") }
    self.edges = Edges(frame)
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints(frame)
    self.content = content
    self.lens, self.views, self.help = "dealt", {}, false
    for _, lens in ipairs(Window.LENSES) do self.views[lens.key] = lens.views[1][1] end
    self:Forget()
    self:BuildHeader(content)
    self.tape = SoundAlerter.DamageMeterTape.Build(self, content, Window.W)
    self.tape:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -Window.HEAD_H)
    self:BuildLens(content)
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
    if UISpecialFrames then table.insert(UISpecialFrames, "SoundAlerterDamageMeterWindow") end
    frame:SetScript("OnHide", function() Window:OnHidden() end)
end

function Window:Fonts()
    return Kit.Crisp(BarUtils:PixelsPerUnit(self.frame))
end

function Window:SetAccent(r, g, b)
    local accent = COLOR.accent
    accent[1], accent[2], accent[3] = r, g, b
    self.glows[1]:SetVertexColor(r, g, b, Window.GLOW_ALPHA)
    self.glows[2]:SetVertexColor(r, g, b, Window.FAR_GLOW_ALPHA)
    for _, edge in ipairs(self.edges) do edge:SetVertexColor(r, g, b, Window.EDGE_ALPHA) end
    Kit.Shade(self.topLine, r, g, b, 1, 0)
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
    self:SetAccent(Kit.PlayerColor())
    self.onMeter = self.onMeter or function(reason, dirty) Window:OnMeter(reason, dirty) end
    meter:Subscribe("window", self.onMeter)
    SoundAlerter.DamageMeterPost.Start()
    self:Refresh()
    self.content:SetAlpha(0)
    self.grow:Play()
    self.reveal:Play()
end

function Window:Close()
    if self.frame then self.frame:Hide() end
end

function Window:OnHidden()
    self.meter:Unsubscribe("window")
    SoundAlerter.DamageMeterPost.Stop()
    self.pinned = nil
    self:Forget()
    self:ClosePicker()
    self.confirm:Disarm()
    self.pulse:Stop()
    Kit.CountStop(self.counter)
    SoundAlerter.DamageMeterStrip.Controller:Mark(nil, false)
end

function Window:IsOpen()
    return self.frame ~= nil and self.frame:IsShown()
end

function Window:Toggle(meter, cell)
    if not self.frame then self:Build(meter) end
    local open = self:IsOpen()
    if open and (not cell or cell == self.cell) then return self:Close() end
    local target = Window.CELLS[cell or "damage"]
    if self.help then self:ToggleHelp() end
    self.lens = target[1]
    if target[2] then self.views[self.lens] = target[2] end
    self.cell = cell or "damage"
    if target[3] then
        self.pull, self.follow = nil, false
    elseif not open then
        self.follow = SoundAlerter.DamageMeterStrip.Controller.state ~= "session" and cell ~= nil
    end
    if open then
        self.paneFade:Play()
        self:Refresh()
    else
        self:Open()
    end
end

function Window.AddPage(page)
    Window.LENSES[#Window.LENSES + 1] = page
    Window.PAGES[page.key] = page
end

function Window:Page()
    return Window.PAGES[self.lens], self.views[self.lens]
end

function Window:Stat()
    local page, view = self:Page()
    return page.Stat(view)
end

function Window:Moved()
    self.cell = self:Page().cell or self:Stat()
    self.pick, self.memberPick, self.page = nil, nil, 0
    SoundAlerter.DamageMeterPost.Close()
    self:ClosePicker()
    self.paneFade:Play()
    self:Refresh()
end

function Window:Select(lens)
    self.lens = lens
    self:Moved()
end

function Window:SelectView(view)
    self.views[self.lens] = view
    self:Moved()
end

function Window:PickPull(fight)
    if self:IsLive() then return end
    local fights = self.session and self.session.fights
    self.pull = fight
    self.follow = fight ~= nil and not self.pinned and fights ~= nil and fights[#fights] == fight
    self.pick, self.page = nil, 0
    self.paneFade:Play()
    self:Refresh()
end

function Window:PickRow(index)
    if self:IsLive() then return end
    local item = self.rows[index].item
    if not item then return end
    local page, view = self:Page()
    if page.Pick and page.Pick(self, view, item) then self:Render() end
end

function Window:IsLive()
    return self.meter:InCombat() and not self.pinned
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
    if not self:IsOpen() then return end
    if self:IsLive() then self:OnLive(nil) else self:Render() end
end

function Window:OnMeter(reason, data)
    if not self:IsOpen() then return end
    if reason == "start" then
        SoundAlerter.DamageMeterPost.Close()
        Kit.iconRefused = nil
    end
    if self.pinned and (reason == "live" or reason == "start" or reason == "kick") then return end
    if reason == "live" then
        self:OnLive(data)
    elseif reason == "start" then
        self.page = 0
        self:OnLive(nil)
    elseif reason == "kick" then
        local page, view = self:Page()
        if self.live and page.Kick then page.Kick(self, view) end
    elseif reason == "gold" then
        if self:Page().money then self:Refresh() end
    elseif reason == "end" then
        self.pulse:Stop()
        self.dot:SetVertexColor(COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 1)
        if self.live and self:Page().Live then self.head.scope:SetText("Saving the fight") end
        self:RenderHelp()
    elseif reason == "saved" or reason == "reset" then
        self:Refresh()
    elseif reason == "fold" then
        self.counting = not self.meter:InCombat()
        self:Refresh()
        self.counting = false
        Kit.CountPlay(self.counter)
        if data and data.fresh then
            self.glint:Stop()
            self.glintShine:Show()
            self.glint:Play()
        end
    end
end

function Window:SetTitle(session, live)
    local shown = Model.HasContent(session)
    self.titleMark:SetShown(shown)
    if shown then
        local color = Kit.KIND_COLOR[session.kind] or COLOR.good
        self.titleMark:SetVertexColor(color[1], color[2], color[3], 1)
        self.title:SetText((session.closed and Window.SAVED or "") .. Kit.KindText(session.kind, session.name))
        local inside = session.kind == "run" and Model.Clock(math.max(0, session.lastAt - session.start)) .. " inside, " or ""
        self.meta:SetText(inside .. Model.Clock(session.seconds) .. " fighting, " .. Window.CountText(session))
    else
        self.title:SetText("Damage Meter")
        self.meta:SetText("")
    end
    self.dot:SetShown(live)
    if live then
        self.dot:SetVertexColor(COLOR.bad[1], COLOR.bad[2], COLOR.bad[3], 1)
        self.pulse:Stop()
        self.pulse:Play()
    else
        self.pulse:Stop()
    end
end

function Window:Buttons()
    for _, button in ipairs(self.lensButtons) do Lit(button, button.key == self.lens) end
    local views = self:Page().views
    local width = (self.listW - (#views - 1) * 3) / #views
    for i, button in ipairs(self.viewButtons) do
        local view = views[i]
        button:SetShown(view ~= nil)
        if view then
            button.key = view[1]
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self.pane, "TOPLEFT", self.listX + (i - 1) * (width + 3), 0)
            button.label:SetText(view[2])
            Lit(button, view[1] == self.views[self.lens])
        end
    end
end

function Window:Head(scope, name, value, unit, second, third)
    local head = self.head
    head.scope:SetText(scope)
    head.name:SetText(name or "")
    head.value:SetText(value)
    head.unit:SetText(unit or "")
    head.second:SetText(second or "")
    head.third:SetText(third or "")
end

function Window:Count(value, format)
    if self.counting then Kit.CountAdd(self.counter, self.head.value, value, format or Num) end
end

function Window:Row(i, kind, item, name, value, share, top, amount, color)
    local row = self.rows[i]
    row.kind, row.item, row.live = kind, item, false
    row.name:SetText(name)
    row.value:SetText(value)
    row.share:SetText(share or "")
    row.name:SetTextColor(1, 1, 1)
    row.value:SetTextColor(1, 1, 1)
    Kit.BarColor(row, color[1], color[2], color[3])
    Fill(row, top, amount, self.counting)
    Kit.SetIcon(row, nil)
    row:SetAlpha(1)
    row:Show()
    return row
end

function Window:LiveRow(i, kind, name, value, top, amount, color)
    local row = self.rows[i]
    row.name:SetText(name)
    row.value:SetText(value)
    Kit.BarColor(row, color[1], color[2], color[3])
    Fill(row, top, amount, false)
    if row.live then return row end
    row.kind, row.item, row.live = kind, nil, true
    row.share:SetText("")
    row.name:SetTextColor(1, 1, 1)
    row.value:SetTextColor(1, 1, 1)
    row:SetAlpha(1)
    row:Show()
    return row
end

function Window:EndRows(first, note)
    for i = first, #self.rows do
        self.rows[i].item, self.rows[i].live = nil, false
        self.rows[i]:Hide()
    end
    self.note:SetText(note or "")
    self.note:SetShown(note ~= nil)
end

function Window:List(kind, list, total, color, note)
    local top = list[1] and list[1][2] or 0
    for i = 1, math.min(#list, #self.rows) do
        local item = list[i]
        local row = self:Row(i, kind, item, item[1], Num(item[2]), total > 0 and Percent(item[2] / total) or "", top > 0 and top or 1, item[2], color)
        row.total = total
        if kind ~= "target" and kind ~= "count" then Kit.SetIcon(row, self.meter:IconFor(item[1])) end
    end
    self:EndRows(#list + 1, #list == 0 and note or nil)
end

function Window:Side(title, sub)
    local side = self.side
    side.title:SetText(title)
    side.sub:SetText(sub or "")
    side.text:SetText("")
    for _, line in ipairs(side.lines) do line:Hide() end
    for _, row in ipairs(side.rows) do row:Hide() end
    for _, group in ipairs(side.buttons) do for _, button in ipairs(group) do button:Hide() end end
end

function Window:Line(i, key, value, item)
    local line = self.side.lines[i]
    line.item = item
    line.key:SetText(key)
    line.value:SetText(value)
    line:Show()
    return i + 1
end

function Window:SideText(text, after)
    local label = self.side.text
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, -17 - (after or 0) * Window.LINE_H - (after and 3 or 1))
    label:SetText(text)
end

function Window:SideButtons(level, list, chosen, act)
    local width = (Window.SIDE_W - (#list - 1) * 3) / #list
    for i, item in ipairs(list) do
        local button = self.side.buttons[level][i]
        button.key, button.act = item[1], act
        button:SetWidth(width)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", self.side, "TOPLEFT", (i - 1) * (width + 3), -124 + (level - 1) * 19)
        button.label:SetText(item[2])
        Lit(button, item[1] == chosen)
        button:Show()
    end
end

function Window.CompareText(item, value)
    if item.percent then return Percent(value) end
    if item.clock then return Model.Clock(value) end
    if value < 10 and value ~= math.floor(value) then return string.format("%.1f", value) end
    return Num(value)
end

local GREEN, RED, GREY = "|cff3ddc97", "|cffe8667d", "|cff96a0b2"

function Window.CompareDelta(item)
    if not item.average then return "" end
    local change, unit
    if item.percent then
        change, unit = math.floor((item.now - item.average) * 100 + 0.5), " pt"
    else
        change, unit = Model.Change(item.now, item.average), "%"
    end
    if not change then return "" end
    local color = GREY
    if not item.neutral and change ~= 0 then color = (change > 0) ~= (item.lower == true) and GREEN or RED end
    return "  " .. color .. string.format("%+d", change) .. unit .. "|r"
end

local compareRows = {}

function Window:Compare(scope, session, store)
    local one = scope ~= session
    local list, count
    if one then list, count = Model.PullCompare(session, scope, compareRows) else list, count = Model.CompareRows(store, session, compareRows) end
    local unit = string.lower(SoundAlerter.DamageMeterTape.Unit(session))
    self:Side(one and "Against your average " .. unit or session.kind == "run" and "Against your last runs" or "Against your last sessions")
    local n = 1
    for i = 1, math.min(#list, Window.LINES) do
        local item = list[i]
        n = self:Line(n, item.label, Window.CompareText(item, item.now) .. Window.CompareDelta(item), item)
    end
    if one then
        if #list == 0 then return self:SideText("Shows from the second " .. unit .. " on.") end
        if scope.deaths > 0 then self:SideText("Deaths here: " .. scope.deaths .. ".", n - 1) end
        return
    end
    local index, best = Model.BestPull(session)
    local text = index and "Best " .. unit .. ": no. " .. index .. ", " .. Num(best) .. " DPS." or ""
    if count == 0 then text = text .. (text ~= "" and " " or "") .. "Nothing to compare with yet." end
    self:SideText(text, n - 1)
end

function Window:Scope(session)
    if not (session and session.count > 0) then return nil end
    local fights = session.fights
    local fight = self.follow and fights[#fights] or self.pull
    if fight and not Model.PullIndex(session, fight) then fight = nil end
    self.pull = fight
    if not fight then return session end
    self.pullScope = self.pullScope or {}
    return Model.PullScope(session, fight, self.pullScope)
end

function Window:ScopeText(scope)
    if scope.pull then return SoundAlerter.DamageMeterTape.Unit(self.session) .. " " .. scope.pull, scope.title or "" end
    return scope.kind == "run" and "Whole run" or "All fights", scope.kind == "run" and (scope.name or "Dungeon") or Kit.KindText(scope.kind, scope.name)
end

function Window:Portrait(scope)
    local old = self.portrait
    if old then old:Hide() end
    self.portrait = nil
    local meter = self.meter
    local texture = scope and scope.boss and meter.Portrait and meter:Portrait(scope.fight.id)
    if not texture then return end
    texture:SetParent(self.head)
    texture:SetDrawLayer("OVERLAY")
    texture:SetSize(Window.PORTRAIT, Window.PORTRAIT)
    texture:ClearAllPoints()
    texture:SetPoint("TOPRIGHT", self.head, "TOPRIGHT", 0, 0)
    texture:Show()
    self.portrait = texture
end

function Window:DrawTape(session, live)
    SoundAlerter.DamageMeterTape.Draw(self.tape, session, self:Stat(), self:Page().party == true, self.pull, live, self.counting)
end

function Window:Render()
    if not self:IsOpen() then return end
    if not self.counting then Kit.CountStop(self.counter) end
    self.live = false
    local session, store = self:Session()
    local scope = self:Scope(session)
    self.session, self.scope = session, scope
    local page, view = self:Page()
    self:SetTitle(session, false)
    self:Settle(session, false)
    if self.help then
        self:RenderHelp()
    elseif scope or not page.Live then
        self:Portrait(page.Live and scope.pull and scope)
        page.Saved(self, view, session, scope, store)
    else
        self:Portrait(nil)
        self:Head("No fights yet", "", "-")
        self:EndRows(1, "Fight something and the details show here.")
        self:Side("")
    end
    SoundAlerter.DamageMeterPost.Sync(self.help and "?" or self.lens)
end

function Window:Settle(session, live)
    self:DrawTape(session, live)
    self:Buttons()
    SoundAlerter.DamageMeterStrip.Controller:Mark(self.cell, true)
end

function Window:LiveHead(row, dirty, unit, word, third)
    local head = self.head
    if row then
        head.value:SetText(Kit.Rate(row.amountPerSecond))
        head.second:SetText(Live(row.totalAmount))
    else
        head.value:SetText("0")
        head.second:SetText("0")
    end
    if not dirty then head.unit:SetText(unit .. " per second, " .. word .. " below") end
    head.third:SetText(third or "")
end

function Window:OnLive(dirty)
    if not self:IsOpen() then return end
    local page, view = self:Page()
    if not dirty then
        self.live = true
        Kit.CountStop(self.counter)
        local session = self:Session()
        self.session = session
        self:SetTitle(session, true)
        self:Settle(session, true)
        if self.help then
            self:RenderHelp()
        else
            self:Portrait(nil)
            if not page.Live then
                page.Saved(self, view, session)
            else
                self:Head("Fighting now", "", "-")
                self:Side("After the fight")
                self:SideText(Window.WAIT)
            end
        end
    end
    if self.help or not page.Live then return end
    page.Live(self, view, dirty, self.meter:Counts())
end

function Window:NewSessionClick()
    if not self.confirm:Press() then return end
    local shown = self.session
    self.pinned = nil
    self:Forget()
    self.meter:NewSession(shown)
    self:Refresh()
end

function Window:Shown(out)
    for key in pairs(out) do out[key] = nil end
    local session, scope = self.session, self.scope
    local page, view = self:Page()
    out.tab, out.page, out.view = self.lens, self.lens .. view, view
    out.session, out.whole, out.store, out.stat = scope, session, self.meter:Store(), self:Stat()
    out.kindText, out.memberRows = Kit.KindText, Model.MEMBER_CAP
    if page.Shown then page.Shown(self, out, session, scope) end
    return out
end

SoundAlerter.DamageMeterWindow = Window
