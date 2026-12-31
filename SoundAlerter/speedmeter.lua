local SoundAlerter = SoundAlerter
local SpeedMeter = {}

local BarUtils = SoundAlerter.BarUtils
local Plain = SA_COMPAT.Plain
local Model = SA_SpeedModel

local math_floor = math.floor
local math_max = math.max
local string_format = string.format

local DEFAULT_Y = -150
local UPDATE_INTERVAL = 0.1
local TAXI_INTERVAL = 1
local IDLE_TICKS = 3
local GRAB_PADDING = 4
local DIM_ALPHA = 0.55
local BUMP_FROM = 1.18
local BUMP_TIME = 0.12
local TEXT_STEPS = 32
local SIGN_RATIO = 0.62
local ARROW_RATIO = 0.42
local ICON_RATIO = 0.72
local LOCK_RATIO = 0.6
local GLYPH_GAP = 2
local ICON_EDGE = { 0.79, 0.64, 0.29 }
local UPPER_LEFT, LOWER_LEFT = UPPER_LEFT_VERTEX or 1, LOWER_LEFT_VERTEX or 2
local UPPER_RIGHT, LOWER_RIGHT = UPPER_RIGHT_VERTEX or 3, LOWER_RIGHT_VERTEX or 4

local WAKE_EVENTS = {
    "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_ENTERING_WORLD",
    "PLAYER_EQUIPMENT_CHANGED", "ZONE_CHANGED_NEW_AREA", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
}
local UNIT_EVENTS = { "UNIT_AURA", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }
local COLOR_KEYS = { boostColor = true, slowColor = true, baseColor = true }
local EVENT_KEYS = { controlled = true, flagCarrier = true }
local CONTROL_EVENTS = { "LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE" }
local ROUTE_NAMES = { live = "read from the game", carry = "read from the game", measured = "measured from your movement", last = "last known", controlled = "you lost control" }
local MODE_NAMES = { run = "On foot", swim = "Swimming", mounted = "Mounted", flight = "Flying", taxi = "On a flight path" }

local function flag(value)
    return Plain(value) == true
end

local function Never()
    return false
end

local UnitSpeed, OnTaxi, Flying, Swimming, Mounted, Falling, Clock

local function CurrentMode()
    if flag(OnTaxi("player")) then return "taxi" end
    if flag(Flying()) then return "flight" end
    if flag(Swimming()) then return "swim" end
    if flag(Mounted()) then return "mounted" end
    return "run"
end
SpeedMeter.CurrentMode = CurrentMode

local SpeedGame = {}

function SpeedGame.Bind()
    UnitSpeed, Flying, Swimming, Mounted, Clock = _G.GetUnitSpeed, _G.IsFlying, _G.IsSwimming, _G.IsMounted, _G.GetTime
    OnTaxi, Falling = _G.UnitOnTaxi or Never, _G.IsFalling or Never
end
SpeedGame.Bind()

function SpeedGame.Fill(sample)
    local rawCurrent, rawRun, rawFlight, rawSwim = UnitSpeed("player")
    local mode = CurrentMode()
    local current, run = Plain(rawCurrent), Plain(rawRun)
    local hidden = run == nil
    sample.hidden, sample.mode = hidden, mode
    sample.current, sample.run, sample.flight, sample.swim = current, run, Plain(rawFlight), Plain(rawSwim)
    sample.falling = not hidden and not Model.Usable(current) and mode ~= "taxi" and flag(Falling())
    if hidden then
        local secret = sample.secret
        if not secret then
            secret = {}
            sample.secret = secret
        end
        secret.current, secret.run, secret.flight, secret.swim = rawCurrent, rawRun, rawFlight, rawSwim
    end
    return sample
end

function SpeedGame.Controlled()
    if not (C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount) then return false end
    local ok, count = pcall(C_LossOfControl.GetActiveLossOfControlDataCount)
    count = ok and Plain(count) or nil
    return type(count) == "number" and count > 0
end

function SpeedGame.Me()
    local name, second = UnitName("player")
    return Plain(name), Plain(second)
end

function SpeedGame.Faction()
    return Plain(UnitFactionGroup("player"))
end

function SpeedGame.Position()
    local reader = SoundAlerter.PlayerWorldPosition
    if reader then return reader() end
end

function SpeedGame.Moving()
    if IsPlayerMoving == nil then return nil end
    return flag(IsPlayerMoving())
end

function SpeedGame.Combat()
    return InCombatLockdown ~= nil and flag(InCombatLockdown())
end

function SpeedGame.Kind()
    return SA_ZoneKind and SA_ZoneKind.Kind()
end

function SpeedGame.Now()
    return Clock()
end
SpeedMeter.SpeedGame = SpeedGame

local function Whole(units, ppu)
    return math_max(1, math_floor(units * ppu + 0.5)) / ppu
end

local function Shape(arrow, dir, size)
    local half = size / 2
    arrow:SetVertexOffset(UPPER_LEFT, dir == "up" and half or 0, 0)
    arrow:SetVertexOffset(UPPER_RIGHT, dir == "up" and -half or 0, 0)
    arrow:SetVertexOffset(LOWER_LEFT, dir == "down" and half or 0, 0)
    arrow:SetVertexOffset(LOWER_RIGHT, dir == "down" and -half or 0, 0)
end

local function Glyphs(parent)
    local arrow = parent:CreateTexture(nil, "OVERLAY")
    arrow:SetColorTexture(1, 1, 1, 1)
    arrow:Hide()
    local edge = parent:CreateTexture(nil, "ARTWORK")
    edge:SetColorTexture(ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1)
    edge:Hide()
    local icon = parent:CreateTexture(nil, "OVERLAY")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:Hide()
    local lock = parent:CreateTexture(nil, "OVERLAY")
    lock:SetTexture(Model.LOCK_ICON)
    lock:Hide()
    return arrow, edge, icon, lock
end

local function Trail(texture, text, sign, size, ppu, signed)
    texture:SetSize(size, size)
    texture:ClearAllPoints()
    texture:SetPoint("LEFT", text, "RIGHT", Whole(GLYPH_GAP, ppu) + (signed and sign:GetStringWidth() + 1 / ppu or 0), 0)
end

local function PlaceGlyphs(text, sign, arrow, edge, icon, lock, units, ppu, signed)
    local pixel = 1 / ppu
    local size = Whole(units * ARROW_RATIO, ppu)
    Trail(arrow, text, sign, size, ppu, signed)
    Trail(lock, text, sign, Whole(units * LOCK_RATIO, ppu), ppu, signed)
    local box = Whole(units * ICON_RATIO, ppu)
    edge:SetSize(box, box)
    edge:ClearAllPoints()
    edge:SetPoint("RIGHT", text, "LEFT", -Whole(GLYPH_GAP + 1, ppu), 0)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", edge, "TOPLEFT", pixel, -pixel)
    icon:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -pixel, pixel)
    return size
end

function SpeedMeter:Read()
    local game, sample = self.game, self.sample
    game.Fill(sample)
    sample.tintMounted = self.db.tintMounted
    self.hidden = sample.hidden
    local now = game.Now()
    sample.now = now
    return self.reader:Step(sample, now)
end

function SpeedMeter:SeedMoving()
    local moving = self.game.Moving()
    if moving ~= nil then self.reader:Seed(moving, self.game.Now()) end
end

function SpeedMeter:GetSettings()
    return self.db
end

local function OnUpdate(_, elapsed)
    local meter = SpeedMeter
    local interval = meter.slow and TAXI_INTERVAL or UPDATE_INTERVAL
    meter.elapsed = meter.elapsed + elapsed
    if meter.elapsed < interval then return end
    meter.elapsed = meter.elapsed - interval
    if meter.elapsed > interval then meter.elapsed = 0 end
    if meter:Render() then
        meter.idleTicks = 0
        return
    end
    meter.idleTicks = meter.idleTicks + 1
    if meter.idleTicks >= IDLE_TICKS then meter:Sleep() end
end

function SpeedMeter:Wake()
    if not self.attached or self.ticking then return end
    self.ticking = true
    self.idleTicks = 0
    self.elapsed = UPDATE_INTERVAL
    self.frame:SetScript("OnUpdate", OnUpdate)
end

function SpeedMeter:Sleep()
    if not self.ticking then return end
    self.ticking = false
    self.frame:SetScript("OnUpdate", nil)
    self.reader:Sleep()
end

function SpeedMeter:OnEvent(event, unit)
    if event == "UNIT_AURA" then
        if unit ~= "player" or (self.hidden and not self.db.exact) then return end
    elseif event == "LOSS_OF_CONTROL_ADDED" or event == "LOSS_OF_CONTROL_UPDATE" then
        if not self:CheckControl() then return end
    elseif event == "PLAYER_DEAD" then
        if not self.carrying then return end
        self.carrying = false
    elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
        if unit ~= "player" then return end
    elseif event == "PLAYER_STARTED_MOVING" then
        self.reader:Started(self.game.Now())
        self:Wake()
        return
    elseif event == "PLAYER_STOPPED_MOVING" then
        self.reader:Stopped()
    elseif event == "PLAYER_CONTROL_LOST" then
        self:Wake()
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        self.combat = true
        self:SeedMoving()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self.combat = false
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        self.reader:NewZone()
        self.carrying = false
        self:CheckControl()
        if event == "PLAYER_ENTERING_WORLD" then self:SeedMoving() end
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if not self:RefreshCrisp() then return end
    end
    self.exactAsk, self.slow = true, false
    if self.ticking or not self.attached then
        if self.combat then self:UpdateMouse() end
        return
    end
    if self:Render() then self:Wake() end
end

function SpeedMeter:Attach()
    if self.attached then return end
    self.attached = true
    self.combat = self.game.Combat()
    local events = self.events
    for index = 1, #WAKE_EVENTS do pcall(events.RegisterEvent, events, WAKE_EVENTS[index]) end
    for index = 1, #UNIT_EVENTS do
        if events.RegisterUnitEvent then
            pcall(events.RegisterUnitEvent, events, UNIT_EVENTS[index], "player")
        else
            pcall(events.RegisterEvent, events, UNIT_EVENTS[index])
        end
    end
    local db = self.db
    if db.controlled ~= false then
        for index = 1, #CONTROL_EVENTS do pcall(events.RegisterEvent, events, CONTROL_EVENTS[index]) end
    end
    if db.flagCarrier ~= false then
        pcall(events.RegisterEvent, events, "PLAYER_DEAD")
    else
        self.carrying = false
    end
    self:CheckControl()
    self:SeedMoving()
end

function SpeedMeter:CheckControl(now)
    local controlled = self.db.controlled ~= false and self.game.Controlled() or false
    self.controlAt = now or self.game.Now()
    if controlled == self.controlled then return false end
    self.controlled = controlled
    return true
end

function SpeedMeter:OnFlag(event, sender)
    local db = self.db
    if not db or db.flagCarrier == false or not self.attached then return end
    local name, second = self.game.Me()
    local carrying = Model.Carrying(self.carrying, event, Model.SameName(sender, name, second)) or false
    if carrying == (self.carrying or false) then return end
    self.carrying = carrying
    if carrying then self.flagIcon = Model.FlagIcon(self.game.Faction()) end
    if not self.ticking and self:Render() then self:Wake() end
end

function SpeedMeter:EnsureGlyphs()
    if self.arrow then return end
    self.arrow, self.iconEdge, self.icon, self.lock = Glyphs(self.face)
    local last = self.last
    last.arrowDir, last.icon, last.lock = false, false, false
    if self.ppu then
        self.arrowSize = PlaceGlyphs(self.text, self.sign, self.arrow, self.iconEdge, self.icon, self.lock, self.db.fontSize, self.ppu, last.signed ~= false)
    end
end

function SpeedMeter:Detach()
    if not self.attached then return end
    self:Sleep()
    self.attached = false
    self.events:UnregisterAllEvents()
end

local function Faded()
    local meter = SpeedMeter
    meter.fader:SetAlpha(0)
    meter.faded, meter.fading = true, false
    meter:UpdateMouse()
end

function SpeedMeter:Flash()
    local fade = self.fade
    if not fade then
        fade = self.fader:CreateAnimationGroup()
        local out = fade:CreateAnimation("Alpha")
        out:SetFromAlpha(1)
        out:SetToAlpha(0)
        out:SetStartDelay(Model.FADE_DELAY)
        out:SetDuration(Model.FADE_TIME)
        fade:SetScript("OnFinished", Faded)
        self.fade = fade
    end
    fade:Stop()
    self.fader:SetAlpha(1)
    self.faded, self.fading = false, true
    fade:Play()
end

function SpeedMeter:Unfade()
    if self.fade then self.fade:Stop() end
    self.fader:SetAlpha(1)
    self.faded, self.fading = false, false
end

function SpeedMeter:UpdateMouse()
    local on = (self.db.locked and self.attached and not self.combat and not self.faded and self.last.visible == true) and true or false
    if self.mouse == on then return end
    self.mouse = on
    self.face:EnableMouse(on)
    if not on and GameTooltip and GameTooltip:GetOwner() == self.face then GameTooltip:Hide() end
end

local function Both(a, b, method, ...)
    a[method](a, ...)
    if b then b[method](b, ...) end
end

function SpeedMeter:Render()
    local db, text = self.db, self.text
    if not db or not text then return false end

    local locked = db.locked
    local percent, tint, route, alive
    if not locked then
        percent, tint, route, alive = 100, "base", "live", false
    else
        percent, tint, route, alive = self:Read()
        local now = self.sample.now
        if self.controlled and now - (self.controlAt or 0) >= Model.CONTROL_CHECK then self:CheckControl(now) end
        if self.controlled then
            percent, tint, route, alive = 0, "slow", "controlled", true
        elseif percent == nil and self.hidden and db.exact then
            route = "exact"
        end
        self.top = Model.Top(self.top, percent, route, self.sample.mode)
    end
    self.route = route
    self.slow = locked and route == "live" and self.sample.mode == "taxi"
    local exact = route == "exact"
    local carrying = locked and self.carrying
    if (carrying or route == "controlled") and not self.arrow then self:EnsureGlyphs() end

    local last, face, sign = self.last, self.face, self.sign
    local text2, sign2 = self.text2, self.sign2
    local dim = route == "last"
    local number = db.number
    local changed = false
    if last.percent ~= percent or last.dim ~= dim or last.number ~= number or last.exact ~= exact then
        if db.bump ~= false and not exact and Model.ShouldBump(last.percent, percent, route) then
            self.bump:Stop()
            self.bump:Play()
        end
        last.percent, last.dim, last.number, last.exact = percent, dim, number, exact
        changed = true
        local signed = exact
        if exact then
            self.exactAt = nil
        elseif percent then
            local pattern, value
            pattern, value, signed = Model.Label(number, percent, dim)
            Both(text, text2, "SetFormattedText", pattern, value)
        else
            Both(text, text2, "SetText", "--")
        end
        local unit = exact and Model.EXACT_UNIT or "%"
        local moved = false
        if last.unit ~= unit then
            last.unit = unit
            Both(sign, sign2, "SetText", unit)
            moved = true
        end
        if last.signed ~= signed then
            last.signed = signed
            Both(sign, sign2, "SetShown", signed)
            moved = true
        end
        if moved and self.arrow then PlaceGlyphs(text, sign, self.arrow, self.iconEdge, self.icon, self.lock, db.fontSize, self.ppu, signed) end
    end
    if exact then
        local now, moving = self.sample.now, self.reader.moving
        if self.exactAt == nil or ((moving or self.exactAsk) and now - self.exactAt >= Model.EXACT_INTERVAL) then
            self.exactAt, self.exactAsk = now, false
            local secret = self.sample.secret
            if not (secret and pcall(Both, text, text2, "SetFormattedText", Model.EXACT_PATTERN, secret[Model.ExactKey(moving, self.sample.mode)])) then Both(text, text2, "SetText", "--") end
        end
        alive = moving or self.exactAsk
    end
    local alpha = dim and DIM_ALPHA or 1
    if last.alpha ~= alpha then
        last.alpha = alpha
        face:SetAlpha(alpha)
    end

    local rule = (locked and not carrying) and db.show or "always"
    local visible = Model.Shows(rule, tint, self.combat, rule == "pvp" and self.game.Kind() or nil)
    if last.visible ~= visible then
        last.visible = visible
        face:SetShown(visible)
    end
    local shade = (tint == "boost" or tint == "slow") and tint or "base"
    local arrow = self.arrow
    if last.shade ~= shade then
        last.shade = shade
        changed = true
        local color = db[shade .. "Color"]
        Both(text, text2, "SetTextColor", color.r, color.g, color.b)
        Both(sign, sign2, "SetTextColor", color.r, color.g, color.b)
        if arrow then arrow:SetVertexColor(color.r, color.g, color.b, 1) end
    end
    if arrow then
        local dir = db.arrow and percent and Model.Arrow(tint, route) or nil
        if last.arrowDir ~= dir then
            last.arrowDir = dir
            if dir then Shape(arrow, dir, self.arrowSize) end
            arrow:SetShown(dir ~= nil)
        end
        local held = route == "controlled"
        if last.lock ~= held then
            last.lock = held
            self.lock:SetShown(held)
        end
        local icon = self.icon
        local path
        if carrying then
            path = self.flagIcon
        elseif db.modeIcon and (percent or exact) then
            path = Model.ModeIcon(locked and self.sample.mode or "run")
        end
        if last.icon ~= path then
            last.icon = path
            if path then icon:SetTexture(path) end
            icon:SetShown(path ~= nil)
            self.iconEdge:SetShown(path ~= nil)
        end
    end

    if rule == "change" then
        if changed then self:Flash() end
    elseif self.fading or self.faded then
        self:Unfade()
    end
    self:UpdateMouse()
    return alive and true or false
end

function SpeedMeter:Crisp()
    local db, text, sign = self.db, self.text, self.sign
    local ppu = BarUtils:PixelsPerUnit(self.fader)
    self.ppu = ppu
    BarUtils:CrispFont(text, db.fontSize, ppu)
    BarUtils:CrispFont(sign, math_floor(db.fontSize * SIGN_RATIO + 0.5), ppu)
    sign:ClearAllPoints()
    sign:SetPoint("BOTTOMLEFT", text, "BOTTOMRIGHT", 1 / ppu, 0)
    local text2, sign2 = self.text2, self.sign2
    if text2 then
        BarUtils:CrispFont(text2, db.fontSize, ppu)
        BarUtils:CrispFont(sign2, math_floor(db.fontSize * SIGN_RATIO + 0.5), ppu)
        text2:ClearAllPoints()
        text2:SetPoint("CENTER", text, "CENTER", 1 / ppu, 0)
        sign2:ClearAllPoints()
        sign2:SetPoint("CENTER", sign, "CENTER", 1 / ppu, 0)
    end
    if self.arrow then
        self.arrowSize = PlaceGlyphs(text, sign, self.arrow, self.iconEdge, self.icon, self.lock, db.fontSize, ppu, self.last.signed ~= false)
        self.last.arrowDir, self.last.icon, self.last.lock = false, false, false
    end
end

function SpeedMeter:Bolden()
    local on = self.db.bold and true or false
    if on and not self.boldText then
        local size = self.db.fontSize
        self.boldText = BarUtils:CreateFontString(self.face, size, "")
        self.boldSign = BarUtils:CreateFontString(self.face, math_floor(size * SIGN_RATIO + 0.5), "")
        self.boldText:SetDrawLayer("OVERLAY", -1)
        self.boldSign:SetDrawLayer("OVERLAY", -1)
    end
    if self.boldText then
        self.boldText:SetShown(on)
        self.boldSign:SetShown(on)
        self.boldText:SetTextScale(on and self.textScale or 1)
        self.boldSign:SetTextScale(on and self.textScale or 1)
    end
    self.text2, self.sign2 = on and self.boldText or nil, on and self.boldSign or nil
end

function SpeedMeter:RefreshCrisp()
    if not self.frame or BarUtils:PixelsPerUnit(self.fader) == self.ppu then return false end
    self:Crisp()
    return true
end

local function Migrate(db)
    if rawget(db, "unscaledPosition") == nil then
        local scale, x, y = db.scale or 1, rawget(db, "PositionX"), rawget(db, "PositionY")
        if scale ~= 1 and x and y then
            local width, height = UIParent:GetSize()
            db.PositionX = (x + width / 2) * scale - width / 2
            db.PositionY = (y + height / 2) * scale - height / 2
        end
        db.unscaledPosition = true
    end
    if rawget(db, "show") == nil and rawget(db, "hideAtBaseline") == true then db.show = "normal" end
    if rawget(db, "hideAtBaseline") ~= nil then db.hideAtBaseline = nil end
end
SpeedMeter.Migrate = Migrate

function SpeedMeter:Apply(path)
    local db = self.db
    if not db or not self.initialized then return end
    Migrate(db)
    if not db.enabled and not self.frame then return end
    if path and self.frame and COLOR_KEYS[path:match("^[^%.]+")] then
        self.last.shade = nil
        if db.enabled then self:Render() end
        return
    end
    self:Build()
    local frame = self.frame
    if (db.arrow or db.modeIcon) and not self.arrow then
        self.arrow, self.iconEdge, self.icon, self.lock = Glyphs(self.face)
    end

    self:Bolden()
    wipe(self.last)
    self.last.arrowDir, self.last.icon, self.last.lock = false, false, false
    self.fader:SetScale(db.scale)
    frame:SetSize(db.fontSize * 4 * db.scale, (db.fontSize + GRAB_PADDING * 2) * db.scale)
    self:Crisp()
    frame:SetShown(db.enabled and true or false)
    self.screen:SetLocked(db.locked, db.enabled)
    self.screen:Place()

    if db.enabled and db.locked then
        if EVENT_KEYS[path] then self:Detach() end
        self:Attach()
        if self:Render() then self:Wake() end
    else
        self:Detach()
        if db.enabled then self:Render() end
    end
end

local function textScale(value)
    value = math_floor(value * TEXT_STEPS + 0.5) / TEXT_STEPS
    if SpeedMeter.textScale == value then return end
    SpeedMeter.textScale = value
    Both(SpeedMeter.text, SpeedMeter.text2, "SetTextScale", value)
    Both(SpeedMeter.sign, SpeedMeter.sign2, "SetTextScale", value)
end

local function bumpStart() textScale(BUMP_FROM) end
local function bumpUpdate(animation) textScale(BUMP_FROM + (1 - BUMP_FROM) * animation:GetSmoothProgress()) end
local function bumpRest() textScale(1) end

function SpeedMeter:ShowTooltip()
    if not self.mouse or not GameTooltip then return end
    local tip = GameTooltip
    tip:SetOwner(self.face, "ANCHOR_TOP")
    tip:AddLine("Speed Meter")
    local percent = self.last.percent
    local now
    if self.route == "exact" then
        now = "exact speed in yd/s"
    else
        now = percent and string_format("%d%% (%s)", percent, ROUTE_NAMES[self.route] or "last known") or "no reading"
    end
    tip:AddDoubleLine("Now", now, 1, 0.82, 0, 1, 1, 1)
    if self.carrying then tip:AddLine("You carry the flag.", 0.3, 1, 0.4) end
    local sample = self.game.Fill(self.sample)
    tip:AddDoubleLine("Mode", MODE_NAMES[sample.mode] or MODE_NAMES.run, 1, 0.82, 0, 1, 1, 1)
    if sample.hidden then
        tip:AddLine("The game hides your speed here.", 0.6, 0.64, 0.7)
    else
        local run, swim, flight = Model.Classify(sample.run, "run"), Model.Classify(sample.swim, "swim"), Model.Classify(sample.flight, "flight")
        tip:AddDoubleLine("Run, swim, flight", string_format("%s, %s, %s", run and run .. "%" or "-", swim and swim .. "%" or "-", flight and flight .. "%" or "-"), 1, 0.82, 0, 1, 1, 1)
    end
    tip:AddDoubleLine("Top this session", self.top and string_format("%d%%", self.top) or "none yet", 1, 0.82, 0, 1, 1, 1)
    tip:AddLine("Right-click for options", 0.6, 0.64, 0.7)
    tip:Show()
end

function SpeedMeter:ShowMenu()
    if not self.mouse or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    if GameTooltip then GameTooltip:Hide() end
    MenuUtil.CreateContextMenu(self.face, function(_, root)
        root:CreateTitle("Speed Meter")
        root:CreateButton("Unlock", function() SpeedMeter:SetSetting("locked", false) end)
        root:CreateButton("Open options", function() SoundAlerter:ShowConfigPage("SpeedMeter") end)
        root:CreateButton("Reset top speed", function() SpeedMeter.top = nil end)
    end)
end

local function onEnter() SpeedMeter:ShowTooltip() end
local function onLeave() if GameTooltip and GameTooltip:GetOwner() == SpeedMeter.face then GameTooltip:Hide() end end
local function onMouseUp(_, button) if button == "RightButton" then SpeedMeter:ShowMenu() end end

function SpeedMeter:Initialize()
    if self.initialized then return end
    self.last = {}
    self.game = self.game or SpeedGame
    if self.game.Bind then self.game.Bind() end
    self.sample = {}
    self.reader = Model.New(self.game.Position)
    self.initialized = true
end

function SpeedMeter:Build()
    if self.frame then return end
    self.frame = BarUtils:CreateContainerFrame("SoundAlerterSpeedMeter", self.db.fontSize * 4, self.db.fontSize + GRAB_PADDING * 2, DEFAULT_Y)
    self.screen = BarUtils:Anchors()
    self.screen:Add(self.frame, { name = "Speed Meter", store = BarUtils.Keys(function() return SpeedMeter.db end, ""), x = 0, y = DEFAULT_Y })

    self.fader = CreateFrame("Frame", nil, self.frame)
    self.fader:SetAllPoints()
    self.face = CreateFrame("Frame", nil, self.fader)
    self.face:SetAllPoints()
    self.face:SetScript("OnEnter", onEnter)
    self.face:SetScript("OnLeave", onLeave)
    self.face:SetScript("OnMouseUp", onMouseUp)
    self.text = BarUtils:CreateFontString(self.face, self.db.fontSize, "")
    self.text:ClearAllPoints()
    self.text:SetPoint("CENTER", self.face, "CENTER", 0, 0)
    self.sign = BarUtils:CreateFontString(self.face, math_floor(self.db.fontSize * SIGN_RATIO + 0.5), "")
    self.sign:SetText("%")

    self.bump = self.face:CreateAnimationGroup()
    local grow = self.bump:CreateAnimation("Animation")
    grow:SetDuration(BUMP_TIME)
    grow:SetSmoothing("OUT")
    grow:SetScript("OnPlay", bumpStart)
    grow:SetScript("OnUpdate", bumpUpdate)
    grow:SetScript("OnFinished", bumpRest)
    grow:SetScript("OnStop", bumpRest)

    self.events = CreateFrame("Frame")
    self.events:SetScript("OnEvent", function(_, event, unit) SpeedMeter:OnEvent(event, unit) end)
end

local function meter()
    return SoundAlerter.SpeedMeter
end

local PREVIEW_STATES = {
    { "Normal", 100, "base", "live" },
    { "Slowed", 60, "slow", "measured" },
    { "Boosted", 130, "boost", "live" },
    { "Hidden in combat", 130, "boost", "last" },
    { "Controlled", 0, "slow", "controlled" },
    { "No reading", nil, nil, "last" },
}
local PREVIEW_EXACT = "7.0"
local PREVIEW_MAX = 30
local SpeedPreview = { height = 104 }

function SpeedPreview.build(stage)
    local Kit = SoundAlerter.Page.Kit
    local state = { stage = stage, pick = 1, buttons = {} }
    state.label = stage:CreateFontString(nil, "OVERLAY")
    state.label:SetPoint("CENTER", stage, "TOP", 0, -28)
    state.label:SetShadowColor(0, 0, 0, 1)
    state.sign = stage:CreateFontString(nil, "OVERLAY")
    state.sign:SetShadowColor(0, 0, 0, 1)
    state.label2 = stage:CreateFontString(nil, "OVERLAY")
    state.label2:SetDrawLayer("OVERLAY", -1)
    state.label2:SetShadowColor(0, 0, 0, 1)
    state.sign2 = stage:CreateFontString(nil, "OVERLAY")
    state.sign2:SetDrawLayer("OVERLAY", -1)
    state.sign2:SetShadowColor(0, 0, 0, 1)
    state.arrow, state.edge, state.icon, state.lock = Glyphs(stage)
    local x = { 0, 0 }
    for index, entry in ipairs(PREVIEW_STATES) do
        local button = Kit.MakeButton(stage, entry[1], function()
            state.pick = index
            if state.settings then SpeedPreview.update(state, state.settings) end
        end)
        local row = index <= 3 and 1 or 2
        button.frame:SetHeight(20)
        button.frame:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", x[row], row == 1 and 24 or 0)
        x[row] = x[row] + button.frame:GetWidth() + 4
        state.buttons[index] = button
    end
    return state
end

function SpeedPreview.update(state, settings)
    state.settings = settings
    local Kit = SoundAlerter.Page.Kit
    local entry = PREVIEW_STATES[state.pick]
    local percent, tint, route = entry[2], entry[3], entry[4]
    local label, sign = state.label, state.sign
    local ppu = BarUtils:PixelsPerUnit(state.stage)
    local units = math.min(PREVIEW_MAX, settings.fontSize * settings.scale)
    BarUtils:CrispFont(label, units, ppu)
    BarUtils:CrispFont(sign, math_floor(units * SIGN_RATIO + 0.5), ppu)
    local exact = percent == nil and settings.exact == true
    sign:SetText(exact and Model.EXACT_UNIT or "%")
    sign:ClearAllPoints()
    sign:SetPoint("BOTTOMLEFT", label, "BOTTOMRIGHT", 1 / ppu, 0)
    local dim = route == "last" and not exact
    local signed = exact
    local shown
    if percent then
        local pattern, value
        pattern, value, signed = Model.Label(settings.number, percent, dim)
        shown = string.format(pattern, value)
    else
        shown = exact and PREVIEW_EXACT or "--"
    end
    label:SetText(shown)
    sign:SetShown(signed)
    local color = settings[((tint == "boost" or tint == "slow") and tint or "base") .. "Color"]
    local alpha = dim and DIM_ALPHA or 1
    label:SetTextColor(color.r, color.g, color.b, alpha)
    sign:SetTextColor(color.r, color.g, color.b, alpha)
    local bold = settings.bold and true or false
    local label2, sign2 = state.label2, state.sign2
    if bold then
        BarUtils:CrispFont(label2, units, ppu)
        BarUtils:CrispFont(sign2, math_floor(units * SIGN_RATIO + 0.5), ppu)
        label2:ClearAllPoints()
        label2:SetPoint("CENTER", label, "CENTER", 1 / ppu, 0)
        sign2:ClearAllPoints()
        sign2:SetPoint("CENTER", sign, "CENTER", 1 / ppu, 0)
        label2:SetText(shown)
        sign2:SetText(exact and Model.EXACT_UNIT or "%")
        label2:SetTextColor(color.r, color.g, color.b, alpha)
        sign2:SetTextColor(color.r, color.g, color.b, alpha)
    end
    label2:SetShown(bold)
    sign2:SetShown(bold and signed)
    local size = PlaceGlyphs(label, sign, state.arrow, state.edge, state.icon, state.lock, units, ppu, signed)
    state.lock:SetShown(route == "controlled")
    local dir = settings.arrow and percent and Model.Arrow(tint, route) or nil
    if dir then
        Shape(state.arrow, dir, size)
        state.arrow:SetVertexColor(color.r, color.g, color.b, alpha)
    end
    state.arrow:SetShown(dir ~= nil)
    local iconShown = settings.modeIcon and (percent ~= nil or exact)
    if iconShown then state.icon:SetTexture(Model.ModeIcon("run")) end
    state.icon:SetShown(iconShown)
    state.edge:SetShown(iconShown)
    for index, button in ipairs(state.buttons) do
        Kit.Tint(button.label, index == state.pick and Kit.COLOR.accent or Kit.COLOR.text)
    end
end

local function showLabel(rule)
    for _, option in ipairs(Model.SHOWS) do
        if option[1] == rule then return option[2] end
    end
    return Model.SHOWS[1][2]
end

function SoundAlerter:BuildSpeedMeterOptions()
    local Page = SoundAlerter.Page
    return Page.Module({
        key = "SpeedMeter",
        title = "Speed Meter",
        icon = "Interface\\Icons\\Ability_Rogue_Sprint",
        desc = "Your movement speed as a percent of base run speed.",
        blurb = "Your real speed while you move.",
        about = "Your real speed while you move, the speed you would move at while you stand. In combat the game hides it, so the meter measures how fast you move; a dimmed ~ number is the last one it could read. In dungeon combat and battlegrounds the game hides your position too, so it shows --, or your exact speed in yd/s if you turn that on. Out of combat, hover the meter for details and right-click it for a menu.",
        order = 2.89,
        module = meter,
        defaults = function() return dbDefaults.profile.speedMeter end,
        summary = function(settings)
            return Page.Summary(settings,
                settings.locked and "locked" or "unlocked, drag to move",
                "shows " .. showLabel(settings.show):lower())
        end,
        preview = SpeedPreview,
        lock = {
            key = "locked",
            hint = "Unlocked: drag the meter. A 100% preview shows while unlocked.",
            screen = function()
                local active = meter()
                return active and active.screen
            end,
        },
        tabs = {
            { key = "general", label = "General", groups = { "General" } },
            { key = "look", label = "Look", groups = { "Look" } },
            { key = "behaviour", label = "Behaviour", groups = { "Behaviour" } },
        },
        rows = {
            Page.Select("show", "Show", "When the meter is on screen. Not at normal speed hides exactly 100% on foot or swimming. On change shows it for 4 seconds after the number changes, then fades it out. In PvP means battlegrounds and arenas. Unlocked, it always shows.", Model.SHOWS, false, "General"),
            Page.Select("number", "Number", "The percent of base speed, the change from it (+30, -40, 0 at normal), or the number without the % sign.", Model.NUMBERS, false, "General"),
            Page.Toggle("exact", "Exact speed where hidden", "Where the meter would show --, in dungeon combat and all through a battleground, show your exact speed in yards per second instead: 7.0 yd/s is a normal run. The game lets the addon show this number but not read it, so it is never coloured, bumped or counted as top speed.", false, "General"),
            Page.Toggle("arrow", "Slow/boost arrow", "An up arrow when boosted and a down arrow when slowed, right of the number. Helps when the colours are hard to tell apart.", false, "Look"),
            Page.Toggle("modeIcon", "Mode icon", "A small icon left of the number: on foot, swimming, mounted, flying or on a flight path.", false, "Look"),
            Page.Range("fontSize", "Font size", "Size of the number.", 8, 40, 1, false, "Look", " px"),
            Page.Toggle("bold", "Bold number", "Draw the number and the % sign twice, one screen pixel apart, so they read thicker and stay sharp at every size.", false, "Look"),
            Page.Color("boostColor", "Boosted colour", "Above 100% on foot or swimming.", false, "Look"),
            Page.Color("slowColor", "Slowed colour", "Below 100% on foot or swimming, walking included.", false, "Look"),
            Page.Range("scale", "Scale", "Overall size.", 0.5, 3, 0.05, true, "Look", "x"),
            Page.Color("baseColor", "Normal colour", "Exactly 100%, mounted, flying, on a flight path, or no reading.", true, "Look"),
            Page.Toggle("bump", "Bump on change", "Give the number a short pop when your speed changes by 5 points or more: a form, a mount, a sprint or a slow. Small changes and the dimmed combat value never bump.", false, "Behaviour"),
            Page.Toggle("controlled", "Lock while you lost control", "While you are stunned, rooted, feared or otherwise lose control, show 0% with a lock instead of your last speed. The game does not say which kind of control it is or how long it lasts.", false, "Behaviour"),
            Page.Toggle("flagCarrier", "Show while you carry the flag", "In a battleground, keep the meter on screen with a flag icon while you carry a flag, whatever the Show setting says. Needs Battleground Alerts on.", false, "Behaviour"),
            Page.Toggle("tintMounted", "Tint mounted speed", "Colour the number while mounted or flying too, against base run speed. Off keeps it in the normal colour there.", true, "Behaviour"),
        },
    })
end

SoundAlerter.SpeedMeter = SpeedMeter
SA_Modules.Register({ key = "SpeedMeter", module = SpeedMeter, db = "speedMeter", title = "Speed Meter", nav = { section = "Displays", order = 25 }, options = "BuildSpeedMeterOptions", enabled = { "enabled" } })
