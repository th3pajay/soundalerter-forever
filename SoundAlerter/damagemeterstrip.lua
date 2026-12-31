local SoundAlerter = SoundAlerter
local Model, Gold = SA_MeterModel, SA_MeterGold
local BarUtils = SoundAlerter.BarUtils
local GetTime, IsShiftKeyDown = GetTime, IsShiftKeyDown

local Kit = SoundAlerter.DamageMeterKit
local Paint, Short, FillBar = Kit.Paint, Kit.Short, Kit.FillBar
local Strip = {}

Strip.HOLD = 10
Strip.OPTIONS_PAGE = "DamageMeter"
Strip.HEIGHT = 24
Strip.TAG = 84
Strip.IDLE_ALPHA = 0.75
Strip.FADE = 0.3
Strip.LINE_ALPHA = 0.5
Strip.DOT = 6
Strip.PULSE = 0.6
Strip.ROLL = 9
Strip.SHRINK = 0.25
Strip.SAMPLE = { 3502, 412, 583 }
Strip.SAMPLE_RATIOS = { 0.88, 0.3, 0.5 }
Strip.SAMPLE_NET, Strip.SAMPLE_PULLS = 18510, 18

Strip.CELLS = {
    { key = "damage", label = "damage", width = 104, icon = "Interface\\Icons\\Ability_Warrior_Cleave", color = { 0.851, 0.467, 0.086 }, title = "Damage", tip = "Opens your abilities." },
    { key = "healing", label = "healing", width = 98, icon = "Interface\\Icons\\Spell_Holy_Heal", color = { 0.098, 0.722, 0.498 }, title = "Healing", tip = "Opens your healing." },
    { key = "taken", label = "taken", width = 88, icon = "Interface\\Icons\\Ability_Defend", color = { 0.835, 0.318, 0.506 }, title = "Damage taken", tip = "Opens what hit you and what you avoided." },
    { key = "net", label = "net", width = 94, icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "Gold", tip = "What you earned minus what you spent this session. Opens your gold, dungeon entries and XP." },
    { key = "pulls", label = "pulls", width = 76, icon = "Interface\\Icons\\INV_Misc_Map_01", title = "Pulls", tip = "Fights saved this session. Opens the whole session." },
}
Strip.CELLS_W = 0
for _, spec in ipairs(Strip.CELLS) do
    spec.x = Strip.CELLS_W
    Strip.CELLS_W = Strip.CELLS_W + spec.width
end
Strip.MONEY, Strip.PULLS, Strip.METERS = 4, 5, { "DamageDone", "HealingDone", "DamageTaken" }
Strip.TIP_TIME = "This fight in combat, the last fight for 10 seconds after it, then the whole session."
Strip.TIP_LINE = "The line under it: against the top of your group in combat, against your highest after it."
Strip.TIP_USE = "Right-click for settings. Shift-drag to move."
local COLOR = {
    plateTop = { 0.106, 0.129, 0.169, 0.96 },
    plateBottom = { 0.043, 0.055, 0.075, 0.96 },
    rim = { 0, 0, 0, 1 },
    highlight = { 1, 1, 1, 0.09 },
    live = { 0.91, 0.28, 0.35 },
    held = { 1, 0.82, 0 },
    line = { 1, 1, 1, 0.07 },
    accent = { 1, 0.49, 0.039 },
    track = { 0.227, 0.263, 0.322, 1 },
    text = { 1, 1, 1 },
    muted = { 0.588, 0.627, 0.698 },
}

local METER = Enum and Enum.DamageMeterType or {}
local ZERO = { 0, 0, 0 }

local function Whole(value)
    return Short(math.floor(value + 0.5))
end

local function Plate(texture)
    local top, bottom = COLOR.plateTop, COLOR.plateBottom
    if texture.SetGradient and CreateColor then
        texture:SetVertexColor(1, 1, 1, 1)
        texture:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]), CreateColor(top[1], top[2], top[3], top[4]))
    else
        texture:SetVertexColor((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2, (top[3] + bottom[3]) / 2, top[4])
    end
end

function Strip.Roll(text)
    local group = text:CreateAnimationGroup()
    local drop = group:CreateAnimation("Translation")
    drop:SetOffset(0, -Strip.ROLL)
    drop:SetDuration(0.01)
    drop:SetOrder(1)
    local hide = group:CreateAnimation("Alpha")
    hide:SetFromAlpha(0)
    hide:SetToAlpha(0)
    hide:SetDuration(0.01)
    hide:SetOrder(1)
    local rise = group:CreateAnimation("Translation")
    rise:SetOffset(0, Strip.ROLL)
    rise:SetDuration(Kit.COUNT)
    rise:SetSmoothing("OUT")
    rise:SetOrder(2)
    local show = group:CreateAnimation("Alpha")
    show:SetFromAlpha(0)
    show:SetToAlpha(1)
    show:SetDuration(Kit.COUNT * 0.6)
    show:SetOrder(2)
    return group
end

function Strip.Build(parent)
    local frame = CreateFrame("Frame", nil, parent)
    local full = Strip.CELLS_W + Strip.TAG
    frame:SetSize(full, Strip.HEIGHT)
    local view = { frame = frame, cells = {}, fullWidth = full, width = full }
    view.back = Paint(frame, COLOR.rim)
    view.back:SetAllPoints()
    Plate(view.back)
    frame:SetClipsChildren(true)
    local rim = { Paint(frame, COLOR.rim, "BORDER"), Paint(frame, COLOR.rim, "BORDER"), Paint(frame, COLOR.rim, "BORDER") }
    view.rim = rim
    rim[1]:SetPoint("TOPLEFT") rim[1]:SetPoint("TOPRIGHT") rim[1]:SetHeight(1)
    rim[2]:SetPoint("TOPLEFT") rim[2]:SetPoint("BOTTOMLEFT") rim[2]:SetWidth(1)
    rim[3]:SetPoint("TOPRIGHT") rim[3]:SetPoint("BOTTOMRIGHT") rim[3]:SetWidth(1)
    view.highlight = Paint(frame, COLOR.highlight, "BORDER")
    view.highlight:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    view.highlight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    view.highlight:SetHeight(1)
    view.classLine = Paint(frame, COLOR.accent, "BORDER")
    view.classLine:SetPoint("BOTTOMLEFT")
    view.classLine:SetPoint("BOTTOMRIGHT")
    view.classLine:SetHeight(1)
    for i, spec in ipairs(Strip.CELLS) do
        local x = spec.x
        local cell = {}
        if i > 1 then
            local divider = Paint(frame, COLOR.line, "BORDER")
            divider:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
            divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, 0)
            divider:SetWidth(1)
        end
        cell.icon = frame:CreateTexture(nil, "ARTWORK")
        cell.icon:SetTexture(spec.icon)
        cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        cell.icon:SetSize(14, 14)
        cell.icon:SetPoint("LEFT", frame, "LEFT", x + 6, 1)
        cell.value = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.value:SetPoint("LEFT", cell.icon, "RIGHT", 5, 0)
        cell.value:SetJustifyH("LEFT")
        cell.value:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])
        cell.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.label:SetPoint("RIGHT", frame, "LEFT", x + spec.width - 6, 1)
        cell.label:SetJustifyH("RIGHT")
        cell.label:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3])
        cell.label:SetText(spec.label)
        if spec.color then
            cell.line = CreateFrame("StatusBar", nil, frame)
            cell.line:SetStatusBarTexture(Kit.FLAT)
            cell.line:SetStatusBarColor(spec.color[1], spec.color[2], spec.color[3], 1)
            cell.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x + 1, 1)
            cell.line:SetSize(spec.width - 1, 2)
            cell.line:SetMinMaxValues(0, 1)
            cell.line:SetValue(0)
            cell.roll = Strip.Roll(cell.value)
        end
        cell.lit = Paint(frame, COLOR.accent, "ARTWORK")
        cell.lit:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 1, 0)
        cell.lit:SetSize(spec.width - 1, 2)
        cell.lit:Hide()
        view.cells[i] = cell
    end
    view.dot = frame:CreateTexture(nil, "OVERLAY")
    view.dot:SetTexture(Kit.CIRCLE)
    view.dot:SetSize(Strip.DOT, Strip.DOT)
    view.dot:SetPoint("LEFT", frame, "LEFT", 5, 1)
    view.dot:Hide()
    view.pulse = view.dot:CreateAnimationGroup()
    view.pulse:SetLooping("BOUNCE")
    local beat = view.pulse:CreateAnimation("Alpha")
    beat:SetFromAlpha(1)
    beat:SetToAlpha(0.25)
    beat:SetDuration(Strip.PULSE)
    view.tween = function(_, elapsed) Strip.TweenTick(view, elapsed) end
    local x = Strip.CELLS_W
    local divider = Paint(frame, COLOR.line, "BORDER")
    divider:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
    divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, 0)
    divider:SetWidth(1)
    view.swatch = Paint(frame, Kit.KIND_COLOR.world, "ARTWORK")
    view.swatch:SetSize(7, 7)
    view.swatch:SetPoint("LEFT", frame, "LEFT", x + 8, 0)
    view.tag = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    view.tag:SetPoint("LEFT", view.swatch, "RIGHT", 5, 0)
    view.tag:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
    view.tag:SetJustifyH("LEFT")
    view.tag:SetWordWrap(false)
    view.tag:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])
    Strip.SetAccent(view, Kit.PlayerColor())
    return view
end

function Strip.SetAccent(view, r, g, b)
    view.classLine:SetVertexColor(r, g, b, Strip.LINE_ALPHA)
    for _, cell in ipairs(view.cells) do cell.lit:SetVertexColor(r, g, b, 1) end
end

function Strip.SetDot(view, mode)
    if view.dotMode == mode then return end
    view.dotMode = mode
    local icon = view.cells[1].icon
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", view.frame, "LEFT", mode and 14 or 6, 1)
    if not mode then
        view.pulse:Stop()
        view.dot:Hide()
        return
    end
    local color = COLOR[mode]
    view.dot:SetVertexColor(color[1], color[2], color[3], 1)
    view.dot:Show()
    if mode == "live" then view.pulse:Play() else view.pulse:Stop() end
end

function Strip.SetShrunk(view, shrunk, animate)
    view.shrunk = shrunk
    local target = shrunk and Strip.CELLS[1].width or view.fullWidth
    if view.target == target then return end
    view.target = target
    if not animate or view.width == target then
        view.frame:SetScript("OnUpdate", nil)
        view.width = target
        view.frame:SetWidth(target)
        return
    end
    view.from, view.elapsed = view.width, 0
    view.frame:SetScript("OnUpdate", view.tween)
end

function Strip.TweenTick(view, elapsed)
    local t = view.elapsed + elapsed
    view.elapsed = t
    local p = t >= Strip.SHRINK and 1 or t / Strip.SHRINK
    local width = view.from + (view.target - view.from) * (1 - (1 - p) ^ 3)
    view.width = width
    view.frame:SetWidth(width)
    if p >= 1 then view.frame:SetScript("OnUpdate", nil) end
end

function Strip.Settle(view, counter)
    Kit.CountStop(counter)
    for i = 1, #Strip.METERS do view.cells[i].roll:Stop() end
end

function Strip.Fonts(view)
    local ppu = BarUtils:PixelsPerUnit(view.frame)
    for _, cell in ipairs(view.cells) do
        BarUtils:CrispFont(cell.label, 9, ppu)
        BarUtils:CrispFont(cell.value, 13, ppu)
    end
    BarUtils:CrispFont(view.tag, 10, ppu)
end

function Strip.ShowTag(view, shown)
    view.fullWidth = Strip.CELLS_W + (shown and Strip.TAG or 0)
    view.target = nil
    Strip.SetShrunk(view, view.shrunk, false)
    view.swatch:SetShown(shown)
    view.tag:SetShown(shown)
end

function Strip.SetKind(view, kind, name)
    local color = Kit.KIND_COLOR[kind] or Kit.KIND_COLOR.world
    view.swatch:SetVertexColor(color[1], color[2], color[3], 1)
    view.tag:SetText(Kit.KindText(kind, name))
    view.cells[Strip.PULLS].label:SetText(kind == "run" and "pulls" or "fights")
end

function Strip.SetPlain(view, damage, healing, taken, ratios, counter)
    local cells = view.cells
    if counter then
        Kit.CountStop(counter)
        Kit.CountAdd(counter, cells[1].value, damage, Whole)
        Kit.CountAdd(counter, cells[2].value, healing, Whole)
        Kit.CountAdd(counter, cells[3].value, taken, Whole)
        Kit.CountPlay(counter)
        for i = 1, #Strip.METERS do
            local roll = cells[i].roll
            roll:Stop()
            roll:Play()
        end
    else
        cells[1].value:SetText(Whole(damage))
        cells[2].value:SetText(Whole(healing))
        cells[3].value:SetText(Whole(taken))
    end
    for i = 1, #Strip.METERS do
        FillBar(cells[i].line, 1, ratios[i], counter ~= nil)
    end
end

function Strip.SetTotals(view, net, count)
    view.cells[Strip.MONEY].value:SetText(net and Gold.CoinText(net, true) or "-")
    view.cells[Strip.PULLS].value:SetText(tostring(count))
end

function Strip.SetLive(view, index, session, row)
    local cell = view.cells[index]
    if not row then
        cell.value:SetText("0")
        return
    end
    cell.value:SetText(Short(row.totalAmount))
    FillBar(cell.line, session.maxAmount, row.totalAmount)
end

local Controller = {}
Strip.Controller = Controller

function Controller:Create(meter)
    local frame = BarUtils:CreateContainerFrame("SoundAlerterDamageMeterStrip", Strip.CELLS_W + Strip.TAG, Strip.HEIGHT, -230)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    meter.screen = BarUtils:Anchors()
    self.anchor = meter.screen:Add(frame, { name = "Damage Meter", store = BarUtils.Keys(function() return meter:GetSettings() end, ""), x = 0, y = -230 })
    local view = Strip.Build(frame)
    view.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    view.holder = frame
    self.view, self.meter = view, meter
    self.counter = Kit.Counter(view.frame)
    local fade = frame:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetDuration(Strip.FADE)
    fade:SetToFinalAlpha(true)
    fade:SetScript("OnFinished", function() if Controller.shownAlpha == 0 then frame:Hide() end end)
    self.fade, self.alpha = fade, alpha
    frame:SetScript("OnEnter", function() Controller.hover = true Controller:Dim() end)
    frame:SetScript("OnLeave", function() Controller.hover = false Controller:Dim() end)
    frame:SetScript("OnDragStart", function(holder) Controller:DragStart(holder) end)
    frame:SetScript("OnDragStop", function(holder) Controller:DragStop(holder) end)
    frame:SetScript("OnMouseUp", function(_, button) Controller:Click(button) end)
    self.buttons = {}
    for i, spec in ipairs(Strip.CELLS) do self.buttons[i] = self:CellButton(frame, view, spec) end
end

function Controller:CellButton(holder, view, spec)
    local button = CreateFrame("Frame", nil, view.frame)
    button:SetPoint("TOPLEFT", view.frame, "TOPLEFT", spec.x, 0)
    button:SetSize(spec.width, Strip.HEIGHT)
    button:EnableMouse(true)
    button:RegisterForDrag("LeftButton")
    local glow = Paint(button, COLOR.highlight, "ARTWORK")
    glow:SetAllPoints()
    glow:Hide()
    button.glow = glow
    button:SetScript("OnEnter", function()
        Controller.hover = true
        Controller:Dim()
        glow:Show()
        Controller:Tip(button, spec)
    end)
    button:SetScript("OnLeave", function()
        Controller.hover = false
        Controller:Dim()
        glow:Hide()
        if GameTooltip then GameTooltip:Hide() end
    end)
    button:SetScript("OnDragStart", function() Controller:DragStart(holder) end)
    button:SetScript("OnDragStop", function() Controller:DragStop(holder) end)
    button:SetScript("OnMouseUp", function(_, mouse) Controller:Click(mouse, spec.key) end)
    return button
end

function Controller:Tip(button, spec)
    if not GameTooltip then return end
    local grey = COLOR.muted
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:AddLine(spec.title, 1, 1, 1)
    if spec.color then
        GameTooltip:AddLine(Strip.TIP_TIME, grey[1], grey[2], grey[3], true)
        GameTooltip:AddLine(Strip.TIP_LINE, grey[1], grey[2], grey[3], true)
    end
    GameTooltip:AddLine(spec.tip, grey[1], grey[2], grey[3], true)
    GameTooltip:AddLine(Strip.TIP_USE, grey[1], grey[2], grey[3], true)
    GameTooltip:Show()
end

function Controller:Mark(key, open)
    self.marked, self.windowOpen = key, open or false
    if not self.buttons then return end
    for i, spec in ipairs(Strip.CELLS) do self.view.cells[i].lit:SetShown(spec.key == key) end
    if self.state then self:Dim() end
end

function Controller:DragStart(holder)
    if InCombatLockdown() or not IsShiftKeyDown() then return end
    self.moving = true
    holder:StartMoving()
end

function Controller:DragStop(holder)
    holder:StopMovingOrSizing()
    if not self.moving then return end
    self.moving, self.droppedAt = false, GetTime()
    self.anchor:Save()
end

function Controller:Click(button, key)
    if button == "RightButton" then
        SA_Actions.OpenPage(Strip.OPTIONS_PAGE)
        return
    end
    if button ~= "LeftButton" or self.moving or self.droppedAt == GetTime() or IsShiftKeyDown() then return end
    local meter = self.meter
    if meter:GetSettings().locked and meter.ToggleWindow then meter:ToggleWindow(key) end
end

function Controller:Target()
    local db = self.meter:GetSettings()
    if not db.locked or self.hover or self.windowOpen or self.state == "live" or self.state == "held" then return 1, false end
    if db.combatOnly then return 0, false end
    return Strip.IDLE_ALPHA, true
end

function Controller:Dim()
    local view = self.view
    local holder = view.holder
    local target, shrunk = self:Target()
    Strip.SetShrunk(view, shrunk, (self.shownAlpha or 0) > 0)
    if target > 0 then holder:Show() end
    if self.shownAlpha == target then return end
    self.fade:Stop()
    self.alpha:SetFromAlpha(holder:GetAlpha())
    self.alpha:SetToAlpha(target)
    self.fade:Play()
    self.shownAlpha = target
end

function Controller:Apply()
    local meter = self.meter
    local db, view = meter:GetSettings(), self.view
    local holder = view.holder
    holder:SetScale(db.scale)
    Strip.Fonts(view)
    Strip.ShowTag(view, db.showTag)
    holder:SetSize(view.fullWidth, Strip.HEIGHT)
    meter.screen:SetLocked(db.locked, true)
    self.anchor:Place()
    for _, button in ipairs(self.buttons) do button:SetShown(db.locked) end
    if not db.locked then
        Strip.SetKind(view, "run", "Deadmines")
        Strip.SetPlain(view, Strip.SAMPLE[1], Strip.SAMPLE[2], Strip.SAMPLE[3], Strip.SAMPLE_RATIOS)
        Strip.SetTotals(view, Strip.SAMPLE_NET, Strip.SAMPLE_PULLS)
    elseif not self.state then
        self:ShowSession()
    end
    self:Dim()
end

function Controller:OnLive(dirty)
    local view = self.view
    if self.state ~= "live" then
        Strip.Settle(view, self.counter)
        Strip.SetDot(view, "live")
        self.state = "live"
        self:Dim()
        local place = self.meter:Place()
        Strip.SetKind(view, Model.KindOf(place.zone, false) or "world", place.name)
        dirty = nil
    end
    local meter = self.meter
    for i, name in ipairs(Strip.METERS) do
        if not dirty or dirty[METER[name]] or dirty.current then Strip.SetLive(view, i, meter:Live(name), meter:LiveOwnRow(name)) end
    end
end

function Controller:Totals(session)
    local net
    if session and session.gold and session.gold.touched then
        local _, _, left = Gold.Totals(Gold.Complete(session.gold))
        net = left
    end
    Strip.SetTotals(self.view, net, session and session.count or 0)
end

function Controller:OnGold()
    if self.meter:GetSettings().locked then self:Totals((self.meter:CurrentSession())) end
end

function Controller:OnCombatEnd()
    self.endedAt = GetTime()
    self.state = "held"
    Strip.SetDot(self.view, "held")
    self:Dim()
    self:Hold()
end

function Controller:Hold()
    self.holdToken = (self.holdToken or 0) + 1
    local token = self.holdToken
    C_Timer.After(Strip.HOLD, function()
        if token == self.holdToken and self.state == "held" then self:ShowSession() end
    end)
end

function Controller:OnFold(fold)
    if not fold then return end
    if self.state == "session" then self:ShowSession() end
    if self.state ~= "held" then return end
    self:Hold()
    local fight = fold.fight
    Strip.SetKind(self.view, fold.kind, fold.session.name)
    Strip.SetPlain(self.view, fight.damage, fight.healing, fight.taken or 0, Model.FightRatios(self.meter:Store(), fight, fold.kind, fold.session), self.counter)
    self:Totals(fold.session)
end

function Controller:OnReset()
    if self.state == "live" or not self.view then return end
    self:ShowSession()
end

function Controller:ShowSession()
    self.state = "session"
    Strip.Settle(self.view, self.counter)
    Strip.SetDot(self.view, nil)
    local meter = self.meter
    local place = meter:Place()
    local session, kind = meter:CurrentSession(place)
    local view = self.view
    if session then
        Strip.SetKind(view, session.kind, session.name)
        Strip.SetPlain(view, session.damage, session.healing, session.taken or 0, Model.SessionRatios(meter:Store(), session))
    else
        Strip.SetKind(view, kind, place.name)
        Strip.SetPlain(view, 0, 0, 0, ZERO)
    end
    self:Totals(session)
    self:Dim()
end

function Controller:Hide()
    if not self.view then return end
    self.holdToken = (self.holdToken or 0) + 1
    self.state = nil
    self.shownAlpha = nil
    Strip.Settle(self.view, self.counter)
    Strip.SetDot(self.view, nil)
    self.view.holder:Hide()
end

function Strip.Holder()
    local view = Controller.view
    return view and view.holder
end

SoundAlerter.DamageMeterStrip = Strip
