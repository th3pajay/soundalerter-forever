
local CastingBars = {}
local UnitCastingInfo, UnitChannelInfo = SA_COMPAT.UnitCastingInfo, SA_COMPAT.UnitChannelInfo
local GetTime = GetTime
local ipairs = ipairs
local math_floor, math_ceil, math_max, math_min, math_sin, math_pi = math.floor, math.ceil, math.max, math.min, math.sin, math.pi
local string_format = string.format

local BAR_WIDTH = 280
local BAR_HEIGHT = 24
local BOUNCE_DURATION = 0.3
local ICON_GAP = 4
local TEXT_INSET = 5
local TOTAL_GAP = 2
local NAME_GAP = 6
local LINE_GAP = 2
local LABEL_WIDTH = 140
local TOTAL_COLOR = { 0.78, 0.8, 0.85 }
local TOTAL_FORMATS = { milliseconds = "/ %06.3f", centiseconds = "/ %05.2f" }
local FRAME_PAD_X = 20
local FRAME_PAD_Y = 30

local FINISH_NEAR_END = 0.2
local SECRET_CHECK = 0.2
local WARN_TIME = 0.7
local WARN_MIN_DURATION = 1
local CHANNEL_PULSES = 3
local REST_BORDER = { 0.5, 0.5, 0.5 }
local LOCK_ICON = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK"
local LOCK_MAX = 16
local LOCK_MIN = 8
local NO_TIER = { throttle = 0, subpixel = false }
local stats = { updates = 0, writes = 0, throttled = 0, since = 0 }
local TIP_UNITS = { target = true, focus = true }

local function ShowTip(frame)
	local b = frame.saBar
	local spell = b and b.tipSpell
	if not GameTooltip or (not issecretvalue(spell) and spell == nil) then return end
	GameTooltip:SetOwner(frame, "ANCHOR_TOP")
	if pcall(GameTooltip.SetSpellByID, GameTooltip, spell) then
		GameTooltip:Show()
	else
		GameTooltip:Hide()
	end
end

local function HideTip(frame)
	if GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

local FINISH_STYLES = {
	success = { duration = 0.52, hold = 0.58, r = 0.2, g = 0.9, b = 0.2 },
	interrupt = { duration = 0.74, hold = 0.7, r = 1, g = 0.2, b = 0.2 },
}

local UNIT_ORDER = { "player", "target", "focus" }

local CAST_BAR_UNITS = {
	player = { frameName = "SoundAlerterCastingBar_Player", titleText = "Player Cast", defaultY = -200 },
	target = { frameName = "SoundAlerterCastingBar_Target", titleText = "Target Cast", defaultY = -230 },
	focus = { frameName = "SoundAlerterCastingBar_Focus", titleText = "Focus Cast", defaultY = -260 },
}

function CastingBars:GetSettings()
	return self.db
end

function CastingBars:Fx(action, ...)
	local effects = SoundAlerter.CastingBarFX
	if effects then return effects[action](effects, ...) end
end

function CastingBars:FxTier()
	local effects = SoundAlerter.CastingBarFX
	return effects and effects.tier or NO_TIER
end

local function plainFlag(value)
	if issecretvalue(value) then return nil end
	return value
end

function CastingBars:ApplyPyramidLayout()
	self.db.player.PositionX = 0
	self.db.player.PositionY = -200
	self.db.target.PositionX = -160
	self.db.target.PositionY = -260
	self.db.focus.PositionX = 160
	self.db.focus.PositionY = -260
end

function CastingBars:Initialize()
	if self.initialized then return end

	self.initialized = false
	self.updating = false
	stats.since = GetTime()
	self.textureApplied = false

	self.bars = {}
	self.barList = {}
	self.screen = self.addon.BarUtils:Anchors()

	for _, unit in ipairs(UNIT_ORDER) do
		self:CreateCastBar(unit, CAST_BAR_UNITS[unit])
	end

	self:RegisterEvents()

	self.initialized = true
end

function CastingBars:CreateCastBar(unit, config)
	local BarUtils = self.addon.BarUtils

	local frame = BarUtils:CreateContainerFrame(config.frameName, BAR_WIDTH + FRAME_PAD_X, BAR_HEIGHT + FRAME_PAD_Y, config.defaultY)
	local defaults = dbDefaults.profile.castingBars[unit] or {}
	local anchor = self.screen:Add(frame, {
		name = config.titleText,
		store = BarUtils.Keys(function() return CastingBars.db and CastingBars.db[unit] end, ""),
		x = defaults.PositionX or 0, y = defaults.PositionY or config.defaultY,
	})

	local bar = BarUtils:CreateStatusBarWidget(frame, BAR_WIDTH, BAR_HEIGHT, 0, 1)
	bar:SetValue(0)

	BarUtils:CreateBackdrop(bar, 0.5, 0.5, 0.5, 1,
		"Interface\\DialogFrame\\UI-DialogBox-Background", 0, 0, 0, 0.8)

	local spellText = BarUtils:CreateFontString(bar)
	spellText:SetWordWrap(false)
	spellText:SetText("")

	local timeText = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	timeText:SetText("")

	local totalText = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	totalText:SetTextColor(TOTAL_COLOR[1], TOTAL_COLOR[2], TOTAL_COLOR[3], 1)
	totalText:SetText("")

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(BAR_HEIGHT, BAR_HEIGHT)
	icon:SetPoint("RIGHT", bar, "LEFT", -ICON_GAP, 0)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:Hide()

	local latency = bar:CreateTexture(nil, "BORDER")
	latency:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	latency:SetVertexColor(1, 0, 0, 0.6)
	latency:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	latency:SetHeight(BAR_HEIGHT)
	latency:SetWidth(1)
	latency:Hide()

	local lock = bar:CreateTexture(nil, "OVERLAY", nil, 7)
	lock:SetTexture(LOCK_ICON)
	lock:SetAlpha(0)

	local b = {
		unit = unit,
		defaultY = config.defaultY,
		frame = frame,
		anchor = anchor,
		bar = bar,
		spellText = spellText,
		timeText = timeText,
		totalText = totalText,
		icon = icon,
		latency = latency,
		lock = lock,
		textRegions = { bar = bar, spell = spellText, time = timeText, total = totalText, lock = lock },
		textSpec = {},
		casting = false,
		channeling = false,
		startTime = 0,
		endTime = 0,
		duration = 1,
		spellName = "",
		extent = BAR_WIDTH,
		lastFill = nil,
		lastTick = nil,
		bounceActive = false,
		bounceStart = 0,
	}

	self.bars[unit] = b
	self.barList[#self.barList + 1] = b

	if TIP_UNITS[unit] then
		frame.saBar = b
		frame:HookScript("OnEnter", ShowTip)
		frame:HookScript("OnLeave", HideTip)
	end

	self:ApplyOrientation(b)

	frame:Hide()
end

local function anchor(plan, index, region, point, target, relative, x, y)
	local spot = plan[index]
	if not spot then
		spot = {}
		plan[index] = spot
	end
	spot[1], spot[2], spot[3], spot[4], spot[5], spot[6] = region, point, target, relative, x, y
end

function CastingBars.TextLayout(spec, plan)
	plan = plan or {}
	local inset, lockSize, fill = spec.inset, spec.lockSize, spec.fill
	if spec.vertical then
		plan.nameWidth, plan.nameJustify = LABEL_WIDTH, "LEFT"
		if fill == "down" then
			anchor(plan, 1, "time", "BOTTOMLEFT", "bar", "BOTTOMRIGHT", NAME_GAP, 0)
			anchor(plan, 2, "spell", "BOTTOMLEFT", "time", "TOPLEFT", 0, LINE_GAP)
			anchor(plan, 4, "lock", "TOP", "bar", "TOP", 0, -inset)
		else
			anchor(plan, 1, "spell", "TOPLEFT", "bar", "TOPRIGHT", NAME_GAP, 0)
			anchor(plan, 2, "time", "TOPLEFT", "spell", "BOTTOMLEFT", 0, -LINE_GAP)
			anchor(plan, 4, "lock", "BOTTOM", "bar", "BOTTOM", 0, inset)
		end
		anchor(plan, 3, "total", "LEFT", "time", "RIGHT", TOTAL_GAP, 0)
		return plan
	end
	local reserved = inset + spec.column + NAME_GAP
	local slot = spec.lockShown and lockSize + NAME_GAP or 0
	plan.nameWidth = math_max(1, spec.length - inset - reserved - slot)
	local lockX = reserved + lockSize * 0.5
	if fill == "left" then
		plan.nameJustify = "RIGHT"
		anchor(plan, 1, "time", "LEFT", "bar", "LEFT", inset, 0)
		anchor(plan, 2, "total", "LEFT", "time", "RIGHT", TOTAL_GAP, 0)
		anchor(plan, 3, "lock", "CENTER", "bar", "LEFT", lockX, 0)
		anchor(plan, 4, "spell", "RIGHT", "bar", "RIGHT", -inset, 0)
	else
		plan.nameJustify = "LEFT"
		anchor(plan, 1, "total", "RIGHT", "bar", "RIGHT", -inset, 0)
		anchor(plan, 2, "time", "RIGHT", "total", "LEFT", -TOTAL_GAP, 0)
		anchor(plan, 3, "lock", "CENTER", "bar", "RIGHT", -lockX, 0)
		anchor(plan, 4, "spell", "LEFT", "bar", "LEFT", inset, 0)
	end
	return plan
end

local function widest(ruler)
	local best, wide = "0", -1
	for digit = 0, 9 do
		local text = tostring(digit)
		ruler:SetText(text)
		local width = ruler:GetUnboundedStringWidth()
		if width > wide then best, wide = text, width end
	end
	return best
end

function CastingBars:TimeColumn(b)
	local db = self.db
	local total = db.showTotalTime ~= false
	local format = db.timeFormat == "centiseconds" and "centiseconds" or "milliseconds"
	local key = total and format .. "+" or format
	local columns = self.columns
	if not columns then
		columns = {}
		self.columns = columns
	end
	local width = columns[key]
	if width then return width end
	local ruler = self.ruler
	if not ruler then
		ruler = b.bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		ruler:Hide()
		self.ruler = ruler
		self.digit = widest(ruler)
	end
	local digit = self.digit
	local sample = format == "centiseconds" and "00.00" or "00.000"
	ruler:SetText((sample:gsub("%d", digit)))
	width = ruler:GetUnboundedStringWidth()
	if total then
		ruler:SetText((string_format(TOTAL_FORMATS[format], 0):gsub("%d", digit)))
		width = width + TOTAL_GAP + ruler:GetUnboundedStringWidth()
	end
	ruler:SetText("")
	width = math_ceil(width)
	columns[key] = width
	return width
end

function CastingBars:LayoutText(b)
	local spec = b.textSpec
	if not (spec and spec.inset) then return end
	spec.column = self:TimeColumn(b)
	spec.lockShown = self.db.showLockIcon ~= false
	local plan = CastingBars.TextLayout(spec, b.textPlan)
	b.textPlan = plan
	local regions = b.textRegions
	local spell = regions.spell
	spell:ClearAllPoints()
	regions.time:ClearAllPoints()
	regions.total:ClearAllPoints()
	regions.lock:ClearAllPoints()
	for index = 1, 4 do
		local spot = plan[index]
		regions[spot[1]]:SetPoint(spot[2], regions[spot[3]], spot[4], spot[5], spot[6])
	end
	spell:SetWidth(plan.nameWidth)
	spell:SetJustifyH(plan.nameJustify)
end

function CastingBars:ApplyOrientation(b)
	local unitDB = self.db and self.db[b.unit]
	if not unitDB then return end

	local BarUtils = self.addon.BarUtils
	local frame, bar, icon, latency = b.frame, b.bar, b.icon, b.latency

	local orientation = unitDB.orientation or "horizontal"
	local fillDirection = unitDB.fillDirection or "right"

	if orientation == "vertical" then
		if fillDirection ~= "up" and fillDirection ~= "down" then
			fillDirection = "up"
		end
	else
		if fillDirection ~= "left" and fillDirection ~= "right" then
			fillDirection = "right"
		end
	end

	local vertical = orientation == "vertical"
	local length = BarUtils:Snap(unitDB.width or BAR_WIDTH, bar)
	local thickness = BarUtils:Snap(unitDB.height or BAR_HEIGHT, bar)
	local barWidth = vertical and thickness or length
	local barHeight = vertical and length or thickness

	bar:SetSize(barWidth, barHeight)
	frame:SetSize(BarUtils:Snap(barWidth + FRAME_PAD_X, frame), BarUtils:Snap(barHeight + FRAME_PAD_Y, frame))

	bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
	bar:SetReverseFill(fillDirection == "left" or fillDirection == "down")

	b.vertical = vertical
	b.extent = math_max(1, math_floor((vertical and barHeight or barWidth) * BarUtils:PixelsPerUnit(bar) + 0.5))
	b.lastFill = nil

	local gap = BarUtils:Snap(ICON_GAP, bar)
	local inset = BarUtils:Snap(TEXT_INSET, bar)
	local lock = b.lock
	local lockSize = math_max(LOCK_MIN, math_min(LOCK_MAX, (vertical and barWidth or barHeight) - 6))
	lock:SetSize(lockSize, lockSize)

	icon:ClearAllPoints()
	latency:ClearAllPoints()

	if vertical then
		icon:SetSize(barWidth, barWidth)

		if fillDirection == "down" then
			icon:SetPoint("BOTTOM", bar, "TOP", 0, gap)
			latency:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
		else
			icon:SetPoint("TOP", bar, "BOTTOM", 0, -gap)
			latency:SetPoint("TOP", bar, "TOP", 0, 0)
		end

		latency:SetWidth(barWidth)
	else
		icon:SetSize(barHeight, barHeight)

		if fillDirection == "left" then
			icon:SetPoint("LEFT", bar, "RIGHT", gap, 0)
			latency:SetPoint("LEFT", bar, "LEFT", 0, 0)
		else
			icon:SetPoint("RIGHT", bar, "LEFT", -gap, 0)
			latency:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
		end

		latency:SetHeight(barHeight)
	end

	local spec = b.textSpec
	spec.vertical, spec.fill, spec.length, spec.inset, spec.lockSize = vertical, fillDirection, length, inset, lockSize
	self:LayoutText(b)
end

function CastingBars:Attach()
	if self.updating then return end

	self.updating = true
	self.onUpdateHandler = self.onUpdateHandler or function()
		self:OnUpdate()
	end
	self.eventFrame:SetScript("OnUpdate", self.onUpdateHandler)
end

function CastingBars:Detach()
	if not self.updating then return end

	self.updating = false
	self.eventFrame:SetScript("OnUpdate", nil)
end

local LOCK_EVENTS = { "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }

local UNIT_CAST_EVENTS = {
	"UNIT_SPELLCAST_START",
	"UNIT_SPELLCAST_STOP",
	"UNIT_SPELLCAST_FAILED",
	"UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED",
	"UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_CHANNEL_UPDATE",
}

function CastingBars:RegisterEvents()
	self.eventFrame = CreateFrame("Frame")

	for _, event in ipairs(UNIT_CAST_EVENTS) do
		self.eventFrame:RegisterUnitEvent(event, unpack(UNIT_ORDER))
	end
	for _, event in ipairs(LOCK_EVENTS) do
		pcall(self.eventFrame.RegisterUnitEvent, self.eventFrame, event, unpack(UNIT_ORDER))
	end
	self.eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	self.eventFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
	self.eventFrame:RegisterEvent("UI_SCALE_CHANGED")
	self.eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")

	self.eventFrame:SetScript("OnEvent", function(frame, event, ...)
		self:OnEvent(event, ...)
	end)
end

local EVENT_HANDLERS = {
	UNIT_SPELLCAST_START = function(self, unit)
		self:BeginCast(unit, false)
	end,
	UNIT_SPELLCAST_STOP = function(self, unit)
		if self.bars[unit].channeling then return end
		self:OnStopEvent(unit, false)
	end,
	UNIT_SPELLCAST_FAILED = function(self, unit)
		local b = self.bars[unit]
		if b.casting and not b.channeling then
			self:OnCastStop(unit, true)
		end
	end,
	UNIT_SPELLCAST_INTERRUPTED = function(self, unit)
		self:OnStopEvent(unit, true)
	end,
	UNIT_SPELLCAST_DELAYED = function(self, unit)
		self:Retime(unit, false)
	end,
	UNIT_SPELLCAST_CHANNEL_START = function(self, unit)
		self:BeginCast(unit, true)
	end,
	UNIT_SPELLCAST_CHANNEL_STOP = function(self, unit)
		self:OnStopEvent(unit, false)
	end,
	UNIT_SPELLCAST_CHANNEL_UPDATE = function(self, unit)
		self:Retime(unit, true)
	end,
	UNIT_SPELLCAST_INTERRUPTIBLE = function(self, unit)
		local b = self.bars[unit]
		if b.casting or b.channeling then self:ShowLock(b, false) end
	end,
	UNIT_SPELLCAST_NOT_INTERRUPTIBLE = function(self, unit)
		local b = self.bars[unit]
		if b.casting or b.channeling then self:ShowLock(b, true) end
	end,
}

function CastingBars:OnEvent(event, unit)
	if event == "PLAYER_TARGET_CHANGED" then
		self:RefreshUnit("target")
		return
	elseif event == "PLAYER_FOCUS_CHANGED" then
		self:RefreshUnit("focus")
		return
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		self:Apply()
		return
	end

	if not self.bars[unit] then return end

	local byEvent = self.deferred
	if not byEvent then
		byEvent = {}
		self.deferred = byEvent
	end
	local deferred = byEvent[event]
	if not deferred then
		deferred = {}
		byEvent[event] = deferred
	end
	local run = deferred[unit]
	if not run then
		local handler = EVENT_HANDLERS[event]
		run = function()
			handler(self, unit)
		end
		deferred[unit] = run
	end
	C_Timer.After(0, run)
end

function CastingBars:SetTimes(b, startTime, endTime)
	local startSec = (startTime or 0) / 1000
	local endSec = (endTime or 0) / 1000

	local now = GetTime()
	if startSec <= 0 then startSec = now end
	if endSec <= startSec then endSec = now + 1 end

	b.startTime = startSec
	b.endTime = endSec
	b.duration = endSec - startSec

	return now
end

function CastingBars:UpdateLatency(b)
	local latency = b.latency

	if not self.db.showLatency then
		latency:Hide()
		return
	end

	local _, _, _, lagWorld = GetNetStats()
	local latencyMS = lagWorld or 50

	if b.duration <= 0 or latencyMS <= 0 then
		latency:Hide()
		return
	end

	local bar = b.bar
	local barExtent = b.vertical and bar:GetHeight() or bar:GetWidth()
	local latencyExtent = barExtent * (latencyMS / 1000 / b.duration)
	latencyExtent = self.addon.BarUtils:Snap(math_max(10, math_min(latencyExtent, barExtent * 0.5)), bar)

	if b.vertical then
		latency:SetHeight(latencyExtent)
	else
		latency:SetWidth(latencyExtent)
	end
	latency:Show()
end

function CastingBars:ApplySecretTimer(b, unit, channeling)
	local getDuration
	if channeling then
		getDuration = UnitChannelDuration
	else
		getDuration = UnitCastingDuration
	end
	if not getDuration or not b.bar.SetTimerDuration then return nil end
	local ok, duration = pcall(getDuration, unit)
	if not ok or duration == nil then return nil end
	local direction = Enum and Enum.StatusBarTimerDirection
	direction = direction and (channeling and direction.RemainingTime or direction.ElapsedTime)
	if pcall(b.bar.SetTimerDuration, b.bar, duration, nil, direction) then return duration end
	return nil
end

local timeFormatters = {}

local function TimeFormatter(format)
	local key = format == "centiseconds" and "centiseconds" or "milliseconds"
	local cached = timeFormatters[key]
	if cached ~= nil then return cached or nil end
	local formatter = false
	local create = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
	if create then
		local ok, made = pcall(create)
		if ok and made then
			local modes = Enum and Enum.NumericRuleFormatRounding
			local down = modes and modes.Down or 2
			local rule = key == "centiseconds"
				and { threshold = 0, step = 0.01, rounding = down, format = "%05.2f" }
				or { threshold = 0, step = 0.001, rounding = down, format = "%06.3f" }
			if pcall(made.SetBreakpoints, made, { rule }) then formatter = made end
		end
	end
	timeFormatters[key] = formatter
	return formatter or nil
end

function CastingBars:TimeBinding(b)
	if self.bindingBroken then return nil end
	local binding = b.timeBinding
	if binding then return binding end
	local create = C_DurationUtil and C_DurationUtil.CreateDurationTextBinding
	local ok, made = false, nil
	if create then ok, made = pcall(create) end
	if not ok or not made or not pcall(made.SetFontString, made, b.timeText) then
		self.bindingBroken = true
		return nil
	end
	if made.SetZeroDurationText then pcall(made.SetZeroDurationText, made, "") end
	if made.SetExpiredText then pcall(made.SetExpiredText, made, "") end
	b.timeBinding = made
	b.bindingFormat = nil
	return made
end

function CastingBars:StartTimeBinding(b, duration)
	local binding = duration and self:TimeBinding(b)
	if not binding then
		b.timeText:SetText("")
		return
	end
	local format = self.db.timeFormat
	if b.bindingFormat ~= format then
		local formatter = TimeFormatter(format)
		if formatter then pcall(binding.SetFormatter, binding, formatter) end
		b.bindingFormat = format
	end
	if pcall(binding.SetDuration, binding, duration) and pcall(binding.SetEnabled, binding, true) then
		b.bindingOn = true
		return
	end
	self.bindingBroken = true
	b.bindingOn = true
	self:StopTimeBinding(b)
	b.timeText:SetText("")
end

function CastingBars:ShowTotal(b, seconds)
	if self.db.showTotalTime == false or self.totalBroken then return end
	if not issecretvalue(seconds) and seconds == nil then return end
	local format = TOTAL_FORMATS[self.db.timeFormat] or TOTAL_FORMATS.milliseconds
	if not pcall(b.totalText.SetFormattedText, b.totalText, format, seconds) then
		self.totalBroken = true
		b.totalText:SetText("")
	end
end

function CastingBars:SecretTotal(duration)
	local read = duration and duration.GetTotalDuration
	if not read or self.totalBroken then return nil end
	local ok, seconds = pcall(read, duration)
	if ok then return seconds end
	self.totalBroken = true
	return nil
end

function CastingBars:ClearTime(b)
	b.timeText:SetText("")
	b.totalText:SetText("")
end

function CastingBars:SetTip(b, spellID)
	if not TIP_UNITS[b.unit] then return end
	local has = issecretvalue(spellID) or spellID ~= nil
	if has then b.tipSpell = spellID else b.tipSpell = nil end
	local want = (has and self.db.hoverTooltip ~= false) or not self.db.locked
	if b.mouseOn ~= want then
		b.mouseOn = want
		b.frame:EnableMouse(want)
	end
	if not (has and want) then
		HideTip(b.frame)
	elseif GameTooltip and GameTooltip:IsOwned(b.frame) then
		ShowTip(b.frame)
	end
end

function CastingBars:StopTimeBinding(b)
	if not b.bindingOn then return end
	b.bindingOn = false
	local binding = b.timeBinding
	if binding then pcall(binding.SetEnabled, binding, false) end
end

function CastingBars:ShowLock(b, notInterruptible)
	local lock = b.lock
	if not lock then return end
	if not self.db.showLockIcon then
		lock:SetAlpha(0)
		lock:Hide()
		return
	end
	lock:Show()
	if issecretvalue(notInterruptible) then
		local sink = lock.SetAlphaFromBoolean
		if not (sink and pcall(sink, lock, notInterruptible, 1, 0)) then lock:SetAlpha(0) end
	else
		lock:SetAlpha(notInterruptible == true and 1 or 0)
	end
end

function CastingBars:StartFx(b, fresh, notInterruptible)
	b.warned = false
	b.pulses = 0
	self:ShowLock(b, notInterruptible)
	if plainFlag(notInterruptible) == true then
		self:Fx("Lock", b)
	end
	if fresh then
		self:Fx("Enter", b)
	end
	self:Fx("Begin", b)
end

function CastingBars:BeginSecretCast(b, unit, channeling, spellName, texture, notInterruptible, fresh, spellID)
	local duration = self:ApplySecretTimer(b, unit, channeling)
	if not duration then return end

	self:Fx("Rest", b)
	b.casting = not channeling
	b.channeling = channeling
	b.secretTimer = true
	b.lastCheck = GetTime()
	b.missed = nil
	b.spellName = spellName
	b.finishing = nil
	b.bounceActive = false
	b.lastTick = nil
	b.frame:SetAlpha(1)

	if channeling then
		b.bar:SetStatusBarColor(0.7, 0.3, 1.0, 1)
	else
		b.bar:SetStatusBarColor(0.2, 0.5, 1.0, 1)
	end

	b.spellText:SetText(spellName)
	self:StartTimeBinding(b, duration)
	self:ShowTotal(b, self:SecretTotal(duration))

	if self.db.showSpellIcon and texture then
		pcall(b.icon.SetTexture, b.icon, texture)
		b.icon:Show()
	else
		b.icon:Hide()
	end

	b.frame:Show()
	self:SetTip(b, spellID)
	self:StartFx(b, fresh, notInterruptible)
	self:Attach()
end

function CastingBars:BeginCast(unit, channeling)
	local b = self.bars[unit]
	if not b or not self.db[unit].enabled then return end

	local spellName, _, _, texture, startTime, endTime, notInterruptible, spellID
	if channeling then
		spellName, _, _, texture, startTime, endTime, _, notInterruptible, spellID = UnitChannelInfo(unit)
	else
		spellName, _, _, texture, startTime, endTime, _, notInterruptible, spellID = UnitCastingInfo(unit)
	end

	if not spellName then return end
	local fresh = not (b.casting or b.channeling)
	if issecretvalue(startTime) or issecretvalue(endTime) then
		self:BeginSecretCast(b, unit, channeling, spellName, texture, notInterruptible, fresh, spellID)
		return
	end
	b.secretTimer = nil
	self:StopTimeBinding(b)
	self:Fx("Rest", b)

	local now = self:SetTimes(b, startTime, endTime)

	b.casting = not channeling
	b.channeling = channeling
	b.spellName = spellName
	b.finishing = nil
	b.frame:SetAlpha(1)

	local bar = b.bar
	local initial = channeling and 1 or 0
	b.lastFill = initial
	b.lastTick = nil
	bar:SetValue(initial)
	if channeling then
		bar:SetStatusBarColor(0.7, 0.3, 1.0, 1)
	else
		bar:SetStatusBarColor(0.2, 0.5, 1.0, 1)
	end

	b.spellText:SetText(spellName)
	b.timeText:SetText(self:FormatTime(b.endTime - now))
	self:ShowTotal(b, b.duration)

	self:StartBounce(b)

	if self.db.showSpellIcon and texture then
		b.icon:SetTexture(texture)
		b.icon:Show()
	else
		b.icon:Hide()
	end

	if unit == "player" then
		self:UpdateLatency(b)
	end

	b.frame:Show()
	self:SetTip(b, spellID)
	self:StartFx(b, fresh, notInterruptible)
	self:Attach()
end

function CastingBars:ResetState(b)
	self:StopTimeBinding(b)
	self:SetTip(b, nil)
	b.secretTimer = nil
	b.casting = false
	b.channeling = false
	b.startTime = 0
	b.endTime = 0
	b.duration = 1
	b.spellName = ""
	b.lastFill = 0
	b.lastTick = nil
	b.bounceActive = false
	b.finishing = nil
	b.warned = false
	b.pulses = 0
	self:Fx("Rest", b)
	if b.lock then b.lock:SetAlpha(0) end
	b.frame:SetAlpha(1)
	b.bar:SetValue(0)
	b.bar:SetBackdropBorderColor(REST_BORDER[1], REST_BORDER[2], REST_BORDER[3], 1)
end

function CastingBars:Finish(b, kind)
	local style = FINISH_STYLES[kind]

	if b.secretTimer then
		b.bar:SetValue(1)
		b.lastFill = 1
	end
	self:StopTimeBinding(b)
	self:SetTip(b, nil)
	b.secretTimer = nil
	b.casting = false
	b.channeling = false
	b.bounceActive = false
	b.finishing = style
	b.finishStart = GetTime()
	if b.lock then b.lock:SetAlpha(0) end

	b.bar:SetStatusBarColor(style.r, style.g, style.b, 1)
	b.bar:SetBackdropBorderColor(style.r, style.g, style.b, 1)
	self:ClearTime(b)

	if kind == "success" then
		b.bar:SetValue(1)
		b.lastFill = 1
		self:Fx("Success", b)
	else
		b.spellText:SetText(self:Fx("Interrupt", b) and "" or "Interrupted")
	end

	self:Attach()
end

function CastingBars:UpdateFinish(b, now)
	local style = b.finishing
	local t = (now - b.finishStart) / style.duration

	if t >= 1 then
		self:OnCastStop(b.unit)
		return
	end

	if t <= style.hold then
		b.frame:SetAlpha(1)
	else
		b.frame:SetAlpha(1 - (t - style.hold) / (1 - style.hold))
	end
end

function CastingBars:CheckSecretCast(b)
	local name = (b.channeling and UnitChannelInfo or UnitCastingInfo)(b.unit)
	if issecretvalue(name) or name ~= nil then
		b.missed = nil
		return
	end
	if not b.missed then
		b.missed = true
		return
	end
	self:OnCastStop(b.unit, true)
end

function CastingBars:OnStopEvent(unit, interrupted)
	local b = self.bars[unit]
	if not b or not (b.casting or b.channeling) then return end

	if interrupted then
		self:Finish(b, "interrupt")
	elseif b.secretTimer then
		self:OnCastStop(unit)
	elseif GetTime() >= b.endTime - FINISH_NEAR_END then
		self:Finish(b, "success")
	else
		self:OnCastStop(unit, true)
	end
end

function CastingBars:HideCallback(b)
	local callback = b.hideCallback
	if not callback then
		callback = function() self:HideBar(b) end
		b.hideCallback = callback
	end
	return callback
end

function CastingBars:GetFxStats(reset)
	local now = GetTime()
	local snapshot = { updates = stats.updates, writes = stats.writes, throttled = stats.throttled, seconds = now - stats.since, quality = SoundAlerter.CastingBarFX and SoundAlerter.CastingBarFX.quality or "normal", active = self:ActiveBars() }
	if reset then
		stats.updates, stats.writes, stats.throttled = 0, 0, 0
		stats.since = now
	end
	return snapshot
end

function CastingBars:ActiveBars()
	local count = 0
	for _, b in ipairs(self.barList or {}) do
		if b.casting or b.channeling then count = count + 1 end
	end
	return count
end

function CastingBars:HideBar(b)
	b.frame:Hide()
	b.frame:SetAlpha(1)
	b.spellText:SetText("")
	self:ClearTime(b)
end

function CastingBars:OnCastStop(unit, animate)
	local b = self.bars[unit]
	if not b then return end

	local wasActive = b.casting or b.channeling
	self:ResetState(b)

	if self.db.locked then
		if animate and wasActive and b.frame:IsShown() and self:Fx("Cancel", b, self:HideCallback(b)) then
			return
		end
		self:HideBar(b)
	else
		b.spellText:SetText("Ready")
		self:ClearTime(b)
	end
end

function CastingBars:Retime(unit, channeling)
	local b = self.bars[unit]
	if not b then return end

	local spellName, startTime, endTime, _
	if channeling then
		spellName, _, _, _, startTime, endTime = UnitChannelInfo(unit)
	else
		spellName, _, _, _, startTime, endTime = UnitCastingInfo(unit)
	end

	if not spellName then return end
	if issecretvalue(startTime) or issecretvalue(endTime) then
		if b.secretTimer and ((channeling and b.channeling) or (not channeling and b.casting)) then
			local duration = self:ApplySecretTimer(b, unit, channeling)
			if duration and b.bindingOn then self:StartTimeBinding(b, duration) end
			if duration then self:ShowTotal(b, self:SecretTotal(duration)) end
		end
		return
	end

	if (channeling and b.channeling) or (not channeling and b.casting) then
		self:SetTimes(b, startTime, endTime)
		self:ShowTotal(b, b.duration)
	end
end

function CastingBars:RefreshUnit(unit)
	if not self.db[unit].enabled then return end

	if not UnitExists(unit) then
		self:OnCastStop(unit)
		return
	end

	if UnitCastingInfo(unit) then
		self:BeginCast(unit, false)
		return
	end

	if UnitChannelInfo(unit) then
		self:BeginCast(unit, true)
		return
	end

	self:OnCastStop(unit)
end

function CastingBars:OnUpdate()
	local now = GetTime()
	local busy = false

	local tier = self:FxTier()
	local throttle = tier.throttle
	local list = self.barList
	for i = 1, #list do
		local b = list[i]
		if b.finishing then
			self:UpdateFinish(b, now)
			busy = busy or b.finishing ~= nil
		elseif b.secretTimer then
			busy = true
			if now - (b.lastCheck or 0) >= SECRET_CHECK then
				b.lastCheck = now
				self:CheckSecretCast(b)
			end
		elseif b.casting or b.channeling then
			if throttle <= 0 or now - (b.lastDraw or 0) >= throttle then
				b.lastDraw = now
				self:UpdateBar(b, now, tier)
			else
				stats.throttled = stats.throttled + 1
			end
			if b.casting or b.channeling or b.finishing then
				busy = true
				if b.bounceActive then
					self:UpdateBounce(b, now)
				end
			end
		end
	end

	if not busy then
		self:Detach()
	end
end

function CastingBars:UpdateBar(b, now, tier)
	tier = tier or self:FxTier()
	stats.updates = stats.updates + 1

	local remaining = b.endTime - now
	if remaining <= 0 then
		self:Finish(b, "success")
		return
	end

	local progress
	if b.channeling then
		progress = remaining / b.duration
	else
		progress = (now - b.startTime) / b.duration
	end
	progress = math_max(0, math_min(1, progress))

	local extent = b.extent
	if tier.subpixel then extent = extent * 4 end
	local fill = math_floor(progress * extent + 0.5) / extent
	if fill ~= b.lastFill then
		b.lastFill = fill
		stats.writes = stats.writes + 1
		b.bar:SetValue(fill)
	end

	if b.duration >= WARN_MIN_DURATION then
		if remaining <= WARN_TIME then
			if not b.warned then
				b.warned = true
				self:Fx("Warn", b)
			end
		elseif b.warned then
			b.warned = false
			self:Fx("ClearWarn", b)
		end
	end

	if b.channeling and self.db.channelPulse then
		local pulses = b.pulses or 0
		while pulses < CHANNEL_PULSES and 1 - progress >= (pulses + 1) / (CHANNEL_PULSES + 1) do
			pulses = pulses + 1
			self:Fx("Pulse", b)
		end
		b.pulses = pulses
	end

	local rate = self.db.timeFormat == "centiseconds" and 100 or 1000
	local tick = math_floor(remaining * rate)
	if tick ~= b.lastTick then
		b.lastTick = tick
		b.timeText:SetText(self:FormatTime(remaining))
	end
end

function CastingBars:StartBounce(b)
	b.bounceActive = true
	b.bounceStart = GetTime()
end

function CastingBars:UpdateBounce(b, now)
	local elapsed = now - b.bounceStart

	if elapsed >= BOUNCE_DURATION then
		b.bounceActive = false
		local rest = b.restBorder or REST_BORDER
		b.bar:SetBackdropBorderColor(rest[1], rest[2], rest[3], 1)
		return
	end

	local intensity = math_sin(elapsed / BOUNCE_DURATION * math_pi)

	b.bar:SetBackdropBorderColor(
		0.5 + (0.5 * intensity),
		0.5 + (0.5 * intensity),
		1.0,
		1
	)
end

function CastingBars:FormatTime(seconds)
	local format = self.db and self.db.timeFormat

	if not seconds or type(seconds) ~= "number" or seconds ~= seconds then
		return format == "centiseconds" and "00.00" or "00.000"
	end

	if seconds < 0 then seconds = 0 end

	local wholeSecs = math_floor(seconds)

	if format == "centiseconds" then
		return string_format("%02d.%02d", wholeSecs, math_floor((seconds - wholeSecs) * 100))
	end

	return string_format("%02d.%03d", wholeSecs, math_floor((seconds - wholeSecs) * 1000))
end

local FULL_APPLY = { locked = true, animQuality = true, segments = true }
local TIME_KEYS = { showTotalTime = true, timeFormat = true }
local LAYOUT_KEYS = { showLockIcon = true }
local TEXTURE_KEYS = { barTexture = true, barTextureQuality = true, roundCorners = true }
local VERTICAL_FILL = { up = true, down = true }
local HORIZONTAL_FILL = { left = true, right = true }

local function matchFill(bars, unit)
	local unitDB = bars.db[unit]
	local fill = unitDB.fillDirection
	if unitDB.orientation == "vertical" and not VERTICAL_FILL[fill] then
		bars:SetSetting(unit .. ".fillDirection", "up")
		return true
	elseif unitDB.orientation == "horizontal" and not HORIZONTAL_FILL[fill] then
		bars:SetSetting(unit .. ".fillDirection", "right")
		return true
	end
	return false
end

function CastingBars:Apply(changedKey)
	if not self.db then return end
	if changedKey ~= nil then
		if TIME_KEYS[changedKey] then
			for _, b in ipairs(self.barList) do
				if b.casting or b.channeling then
					if not b.secretTimer then self:ShowTotal(b, b.duration) end
				end
				if self.db.showTotalTime == false then b.totalText:SetText("") end
				self:LayoutText(b)
			end
			return
		end
		if LAYOUT_KEYS[changedKey] then
			for _, b in ipairs(self.barList) do self:LayoutText(b) end
			return
		end
		if TEXTURE_KEYS[changedKey] or changedKey:match("%.barTexture$") then
			self:UpdateTexture()
			return
		end
		local unit, field = changedKey:match("^(%a+)%.(.+)$")
		if field == "orientation" and matchFill(self, unit) then return end
		if not (unit or FULL_APPLY[changedKey]) then return end
	end

	local locked = self.db.locked

	self.db.barTexture = self.addon.BarTexture:Normalize(self.db.barTexture, true)
	self.db.animQuality = self:Fx("SetQuality", self.db.animQuality) or self.db.animQuality

	for _, b in ipairs(self.barList) do
		local unitDB = self.db[b.unit]

		b.texture = self:TextureFor(b)
		self:ApplyOrientation(b)
		self:Fx("Look", b, self.db)
		self.addon.BarTexture:Corners(b.bar, self.db.roundCorners)
		b.anchor:Place()

		if unitDB.enabled then
			b.mouseOn = not locked
			b.frame:EnableMouse(not locked)
			if issecretvalue(b.tipSpell) or b.tipSpell ~= nil then self:SetTip(b, b.tipSpell) end

			if not locked then
				b.frame:Show()
				b.spellText:SetText("Ready")
				self:ClearTime(b)
				b.bar:SetValue(0)
				b.lastFill = 0
			elseif b.casting or b.channeling then
				b.frame:Show()
			else
				b.frame:Hide()
			end
		else
			self:ResetState(b)
			b.frame:SetShown(not locked)
		end
	end

	self.screen:SetLocked(locked, true)

	if not self.textureApplied then
		self:ApplyBarTexture()
		self.textureApplied = true
	end
end

function CastingBars:TextureFor(b)
	local BarTexture = self.addon.BarTexture
	local own = self.db[b.unit] and self.db[b.unit].barTexture
	if own and own ~= "inherit" then return BarTexture:Normalize(own, true) end
	return BarTexture:Normalize(self.db.barTexture, true)
end

function CastingBars:ApplyBarTexture()
	if not self.db then return end

	local BarTexture = self.addon.BarTexture
	local quality = BarTexture:NormalizeQuality(self.db.barTextureQuality)

	for _, b in ipairs(self.barList) do
		local texture = self:TextureFor(b)
		if b.appliedTexture ~= texture or b.appliedQuality ~= quality then
			BarTexture:Apply(b.bar, texture, quality)
			b.appliedTexture, b.appliedQuality = texture, quality
		end
		b.texture = texture
		self:Fx("Look", b, self.db)
		BarTexture:Corners(b.bar, self.db.roundCorners)
	end
end

function CastingBars:UpdateTexture()
	self.textureApplied = false
	self:ApplyBarTexture()
	self.textureApplied = true
end

function CastingBars:SetLocked(locked)
	if not self.db then return end
	self:SetSetting("locked", locked)
end

SoundAlerter.CastingBars = CastingBars
local function SwitchProfile(module)
	module.textureApplied = false
	module:Apply(nil)
end
SA_Modules.Register({ key = "CastingBars", module = CastingBars, db = "castingBars", title = "Casting bars", nav = { section = "Displays", order = 22 }, options = "BuildCastingBarOptions", enabled = { "player.enabled", "target.enabled", "focus.enabled" }, profile = SwitchProfile })
