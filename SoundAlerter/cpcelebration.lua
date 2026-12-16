local Celebration = {}

local math_sin = math.sin
local math_cos = math.cos
local math_pi = math.pi
local math_random = math.random
local math_max = math.max
local math_min = math.min
local math_abs = math.abs
local math_exp = math.exp
local math_sqrt = math.sqrt
local FILL_RATE = 14
local math_floor = math.floor
local table_remove = table.remove
local wipe = wipe

local TWO_PI = math_pi * 2
local MAX = 5

local TEXTURE_DIR = "Interface\\AddOns\\SoundAlerter\\Textures\\"
local DOT = TEXTURE_DIR .. "circle"
local RING = TEXTURE_DIR .. "cp_ring"
local STAR = TEXTURE_DIR .. "cp_star"
local GLOW = TEXTURE_DIR .. "cp_glow"
local FLAT = "Interface\\Buttons\\WHITE8X8"

local GOLD = { r = 1, g = 0.8, b = 0.2 }
local GREEN = { r = 0.2, g = 1, b = 0.2 }
local GREY = { r = 0.227, g = 0.263, b = 0.322 }
local PALE = { r = 1, g = 0.97, b = 0.75 }
local WHITE = { r = 1, g = 1, b = 1 }
local CYAN = { r = 0.42, g = 0.8, b = 1 }
local SMOKE = { r = 0.56, g = 0.59, b = 0.62 }
local ECHO_COLOR = { r = 1, g = 0.89, b = 0.54 }
local WAVE_COLOR = { r = 1, g = 0.78, b = 0.2 }
local EMBER_COLORS = { { r = 1, g = 0.54, b = 0.16 }, { r = 1, g = 0.82, b = 0.25 } }

local GAIN_POP = 0.4
local ECHO_DELAY = 0.14
local ECHO_GROUPS = { { 3 }, { 2, 4 }, { 1, 5 } }
local ARC_STEP = 0.09
local OUTLINE_THICKNESS = 3
local OUTLINE_PAD_X = 14
local OUTLINE_PAD_Y = 9
local OUTLINE_BREATH = 2.1
local REEL_WIDTH = 40
local REEL_HEIGHT = 46
local REEL_FONT_SIZE = 34
local REEL_GAP = 12

local TIERS = {
	low = { particles = 0.35, extras = false, sparks = 0, rings = false, patterns = 2, segments = 3, breathe = false, spin = false, flick = 1, hold = 0, bolt = 5, halo = false, ripples = 1, bubbles = 0, beat = 0, rainBeat = 0, rest = 0 },
	normal = { particles = 1, extras = true, sparks = 5, rings = true, patterns = 4, segments = 5, breathe = true, spin = true, flick = 2, hold = 1, bolt = 7, halo = true, ripples = 2, bubbles = 2, beat = 0.9, rainBeat = 1.1, rest = 1.2 },
	high = { particles = 1.8, extras = true, sparks = 12, rings = true, patterns = 6, segments = 6, breathe = true, spin = true, flick = 3, hold = 2, bolt = 9, halo = true, ripples = 3, bubbles = 3, beat = 0.5, rainBeat = 0.7, rest = 0.7 },
}

local QUALITIES = {
	{ "low", "Low" },
	{ "normal", "Normal" },
	{ "high", "High" },
}

local ORDER = {
	{ "classic", "Classic wave" },
	{ "ripple", "Centre-out echo" },
	{ "shockwave", "Shockwave burst" },
	{ "filament", "Charge filament" },
	{ "ember", "Ember aura" },
	{ "lightning", "Lightning arcs" },
	{ "strike", "Sky bolt" },
	{ "weld", "Weld chain" },
	{ "rain", "Rain ripple" },
	{ "star", "Merge into star" },
	{ "counter", "Slot reel" },
	{ "none", "None" },
}

local STYLES = {}

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function smooth(t)
	return t * t * (3 - 2 * t)
end

local function rotate(texture, angle)
	if texture.SetRotation then texture:SetRotation(angle) end
end

local function maxColor(fx)
	return fx.colors.comboMax or GOLD
end

local function activeColor(fx)
	return fx.colors.comboActive or GREEN
end

local function inactiveColor(fx)
	return fx.colors.comboInactive or GREY
end

local function scaled(fx, count)
	return math_max(1, math_floor(count * fx.tier.particles + 0.5))
end

local function metrics(fx)
	fx.size = fx.pips[1]:GetWidth()
	fx.step = fx.size + fx.spacing
end

local function drive(layer, elapsed)
	local fx = layer.fx
	local anims = fx.anims
	local i = 1
	while i <= #anims do
		local anim = anims[i]
		anim.t = anim.t + elapsed
		if anim.t >= anim.dur then
			anim.update(1)
			if anim.done then anim.done() end
			anims[i] = anims[#anims]
			anims[#anims] = nil
		else
			if anim.t >= 0 then anim.update(anim.t / anim.dur) end
			i = i + 1
		end
	end
	for _, step in pairs(fx.loops) do
		step(elapsed)
	end
	if #anims == 0 and next(fx.loops) == nil then
		layer:SetScript("OnUpdate", nil)
	end
end

local function wake(fx)
	fx.layer:SetScript("OnUpdate", drive)
end

local function run(fx, delay, duration, update, done)
	fx.anims[#fx.anims + 1] = { t = -delay, dur = duration, update = update, done = done }
	wake(fx)
end

local function later(fx, delay, action)
	run(fx, delay, 0.0001, function() end, action)
end

local function loop(fx, name, update)
	fx.loops[name] = update
	wake(fx)
end

local function take(fx, path, blend)
	local texture = table_remove(fx.pool)
	if not texture then
		texture = fx.layer:CreateTexture(nil, "OVERLAY")
	end
	texture:SetTexture(path)
	texture:SetBlendMode(blend or "ADD")
	texture:SetVertexColor(1, 1, 1, 1)
	texture:SetAlpha(1)
	rotate(texture, 0)
	texture:ClearAllPoints()
	texture:Show()
	fx.live[texture] = true
	return texture
end

local function give(fx, texture)
	if not fx.live[texture] then return end
	fx.live[texture] = nil
	texture:Hide()
	fx.pool[#fx.pool + 1] = texture
end

local function place(fx, texture, x, y, width, height)
	texture:ClearAllPoints()
	texture:SetPoint("CENTER", fx.origin, "CENTER", x, y)
	texture:SetSize(width, height or width)
end

local function color(texture, c, alpha)
	texture:SetVertexColor(c.r, c.g, c.b, alpha or 1)
end

local function pipX(fx, index)
	return (index - 3) * fx.step
end

local function own(fx, region)
	fx.persistent[#fx.persistent + 1] = region
	return region
end

local function ownTexture(fx, path, blend)
	local texture = fx.layer:CreateTexture(nil, "OVERLAY")
	texture:SetTexture(path)
	texture:SetBlendMode(blend or "ADD")
	texture:SetAlpha(1)
	texture:Hide()
	return own(fx, texture)
end

local function newGroup(region, looping)
	local group = region:CreateAnimationGroup()
	group:SetLooping(looping)
	return group
end

local function alphaAnimation(group, order, from, to, duration, delay)
	local animation = group:CreateAnimation("Alpha")
	animation:SetOrder(order)
	animation:SetFromAlpha(from)
	animation:SetToAlpha(to)
	animation:SetDuration(duration)
	if delay then animation:SetStartDelay(delay) end
	return animation
end

local function scaleAnimation(group, order, from, to, duration)
	local animation = group:CreateAnimation("Scale")
	animation:SetOrder(order)
	animation:SetDuration(duration)
	if animation.SetScaleFrom then
		animation:SetScaleFrom(from, from)
		animation:SetScaleTo(to, to)
	else
		animation:SetScale(to / from, to / from)
	end
	return animation
end

local function translateAnimation(group, order, dx, dy, duration)
	local animation = group:CreateAnimation("Translation")
	animation:SetOrder(order)
	animation:SetOffset(dx, dy)
	animation:SetDuration(duration)
	return animation
end

local function rotateAnimation(group, order, degrees, duration)
	local animation = group:CreateAnimation("Rotation")
	animation:SetOrder(order)
	animation:SetDegrees(degrees)
	animation:SetDuration(duration)
	return animation
end

local function playGroup(fx, group)
	group:Play()
	fx.groups[#fx.groups + 1] = group
end

local function stopGroups(fx)
	for i = #fx.groups, 1, -1 do
		fx.groups[i]:Stop()
		fx.groups[i] = nil
	end
end

local function releaseLive(fx)
	for texture in pairs(fx.live) do
		texture:Hide()
		fx.pool[#fx.pool + 1] = texture
	end
	wipe(fx.live)
end

local function restPips(fx)
	for i = 1, MAX do
		local pip = fx.pips[i]
		pip:SetScale(1)
		pip:SetAlpha(1)
	end
end

local stopEngine

local function clearTransient(fx)
	stopEngine(fx)
	wipe(fx.anims)
	releaseLive(fx)
	restPips(fx)
	if fx.maxText then fx.maxText:Hide() end
end

local function litPips(fx, from, to)
	local c = maxColor(fx)
	for i = from, to do
		fx.pips[i].texture:SetVertexColor(c.r, c.g, c.b, 1)
	end
end

local function settlePip(fx, i, cp)
	local pip = fx.pips[i]
	pip:SetScale(1)
	pip:SetAlpha(1)
	local c = inactiveColor(fx)
	if i <= cp then c = cp == MAX and maxColor(fx) or activeColor(fx) end
	pip.texture:SetVertexColor(c.r, c.g, c.b, 1)
end

local function pipExit(fx, i, next, delay, duration, update)
	local pip = fx.pips[i]
	run(fx, delay, duration, function(p)
		if update then update(pip, p) end
	end, function() settlePip(fx, i, next) end)
end

local function beginExit(fx, next)
	clearTransient(fx)
	fx.exiting = true
	litPips(fx, next + 1, MAX)
end

local function finishExit(fx, delay, next)
	later(fx, delay, function()
		Celebration:Reset(fx)
		local definition = STYLES[fx.style]
		if definition and definition.settle then definition.settle(fx, next) end
	end)
end

local IGNITE_FROM, IGNITE_LIGHT, IGNITE_DIM = 0.6, 0.14, 0.3
local SPRING = { { 1.2, 0.14, "OUT" }, { 0.93, 0.1, "IN_OUT" }, { 1.03, 0.08, "IN_OUT" }, { 1, 0.06, "IN_OUT" } }
local DRAIN_DEPTH, DRAIN_DOWN, DRAIN_UP, DRAIN_FADE, DRAIN_STAGGER = 0.82, 0.12, 0.2, 0.3, 0.055
local RING_TIME, RING_REACH = 0.38, 2.1
local SPARK_TIME, SPARK_REACH, SPARK_SIZE, SPARKS_PER_PIP = 0.32, 18, 5, 6
local WAVE_STAGGER, WAVE_PEAK, WAVE_UP, WAVE_DOWN, WAVE_RING = 0.06, 1.3, 0.1, 0.16, 2.4
local SWEEP_STAGGER, SWEEP_DEPTH, SWEEP_DOWN, SWEEP_UP = 0.05, 0.7, 0.12, 0.2
local COLLAPSE_SPENT, COLLAPSE_LOST, COLLAPSE_FLASH = 0.18, 0.32, 0.3
local GATE = 0.001

local EXITS = {
	{ "style", "Style's own" },
	{ "sweep", "Sweep out" },
	{ "collapse", "Collapse to centre" },
}
local EXIT_KEYS = { style = true, sweep = true, collapse = true }

local function ease(animation, kind)
	if kind and animation.SetSmoothing then animation:SetSmoothing(kind) end
	return animation
end

local function relativeScale(group, order, factor, duration, kind)
	local animation = group:CreateAnimation("Scale")
	animation:SetOrder(order)
	animation:SetScale(factor, factor)
	animation:SetDuration(duration)
	return ease(animation, kind)
end

local function track(fx, group)
	fx.engineGroups[#fx.engineGroups + 1] = group
	return group
end

local function slotOf(fx, i)
	local slot = fx.engine[i]
	if not slot then
		slot = {}
		fx.engine[i] = slot
	end
	return slot
end

local function restart(group, delay)
	group:Stop()
	if group.gate then group.gate:SetDuration(math_max(GATE, delay or 0)) end
	if group.lead and group.lead.SetStartDelay then group.lead:SetStartDelay(delay or 0) end
	group:Play()
end

local function pipGroup(fx, i, key, build)
	local slot = slotOf(fx, i)
	local group = slot[key]
	if not group then
		group = track(fx, newGroup(fx.pips[i], "NONE"))
		build(group)
		slot[key] = group
	end
	return group
end

local function igniteGroup(fx, i)
	return pipGroup(fx, i, "ignite", function(group)
		group.gate = alphaAnimation(group, 1, IGNITE_DIM, IGNITE_DIM, GATE)
		relativeScale(group, 1, IGNITE_FROM, GATE)
		local size = IGNITE_FROM
		for step = 1, #SPRING do
			local target, duration, kind = SPRING[step][1], SPRING[step][2], SPRING[step][3]
			relativeScale(group, step + 1, target / size, duration, kind)
			size = target
		end
		ease(alphaAnimation(group, 2, IGNITE_DIM, 1, IGNITE_LIGHT), "OUT")
	end)
end

local function dipGroup(fx, i, key, depth, down, up, downKind, upKind)
	return pipGroup(fx, i, key, function(group)
		group.lead = relativeScale(group, 1, depth, down, downKind)
		relativeScale(group, 2, 1 / depth, up, upKind)
	end)
end

local function overlay(fx, i, c)
	local slot = slotOf(fx, i)
	local lit = slot.lit
	if not lit then
		local pip = fx.pips[i]
		lit = pip:CreateTexture(nil, "OVERLAY")
		lit:SetAllPoints(pip.texture)
		lit:Hide()
		local hide = function() lit:Hide() end
		local fade = track(fx, newGroup(lit, "NONE"))
		fade.gate = alphaAnimation(fade, 1, 1, 1, GATE)
		slot.fadeAlpha = alphaAnimation(fade, 2, 1, 0, DRAIN_FADE)
		fade:SetScript("OnFinished", hide)
		local slide = track(fx, newGroup(lit, "NONE"))
		slide.gate = translateAnimation(slide, 1, 0, 0, GATE)
		slot.slideMove = ease(translateAnimation(slide, 2, 0, 0, COLLAPSE_SPENT), "IN")
		slot.slideAlpha = ease(alphaAnimation(slide, 2, 1, 0, COLLAPSE_SPENT), "IN")
		slide:SetScript("OnFinished", hide)
		slot.lit, slot.fade, slot.slide, slot.hide = lit, fade, slide, hide
	end
	local path = fx.pipPaths[i]
	if not path then
		local texture = fx.pips[i].texture
		path = texture.GetTexture and texture:GetTexture() or DOT
		fx.pipPaths[i] = path
	end
	if slot.litPath ~= path then
		lit:SetTexture(path)
		slot.litPath = path
	end
	color(lit, c)
	lit:Show()
	return slot
end

local function ringOf(fx, i)
	local slot = slotOf(fx, i)
	if not slot.ring then
		local ring = fx.layer:CreateTexture(nil, "OVERLAY")
		ring:SetTexture(RING)
		ring:SetBlendMode("ADD")
		ring:SetPoint("CENTER", fx.pips[i], "CENTER", 0, 0)
		ring:Hide()
		local group = track(fx, newGroup(ring, "NONE"))
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		slot.ringScale = ease(relativeScale(group, 2, RING_REACH, RING_TIME), "OUT")
		slot.ringAlpha = ease(alphaAnimation(group, 2, 1, 0, RING_TIME), "IN")
		group:SetScript("OnFinished", function() ring:Hide() end)
		slot.ring, slot.ringGroup = ring, group
	end
	return slot
end

local function bloom(fx, i, c, size, reach, duration, delay)
	local slot = ringOf(fx, i)
	local ring = slot.ring
	ring:SetSize(size, size)
	color(ring, c)
	slot.ringScale:SetScale(reach, reach)
	slot.ringScale:SetDuration(duration)
	slot.ringAlpha:SetDuration(duration)
	ring:Show()
	restart(slot.ringGroup, delay)
end

local function sparksOf(fx, i)
	local slot = slotOf(fx, i)
	if not slot.sparks then
		slot.sparks = {}
		for k = 1, SPARKS_PER_PIP do
			local texture = fx.layer:CreateTexture(nil, "OVERLAY")
			texture:SetTexture(GLOW)
			texture:SetBlendMode("ADD")
			texture:SetSize(SPARK_SIZE, SPARK_SIZE)
			texture:SetPoint("CENTER", fx.pips[i], "CENTER", 0, 0)
			texture:Hide()
			local group = track(fx, newGroup(texture, "NONE"))
			group.gate = alphaAnimation(group, 1, 0, 0, GATE)
			local angle = (k - 1) / SPARKS_PER_PIP * TWO_PI + i
			ease(translateAnimation(group, 2, math_cos(angle) * SPARK_REACH, math_sin(angle) * SPARK_REACH, SPARK_TIME), "OUT")
			ease(alphaAnimation(group, 2, 1, 0, SPARK_TIME), "IN")
			group:SetScript("OnFinished", function() texture:Hide() end)
			slot.sparks[k] = { texture = texture, group = group }
		end
	end
	return slot.sparks
end

local function burst(fx, i, count, c, delay)
	local list = sparksOf(fx, i)
	for k = 1, math_min(count, #list) do
		local spark = list[k]
		color(spark.texture, c)
		spark.texture:Show()
		restart(spark.group, delay)
	end
end

local function isHigh(fx)
	return fx.tier == TIERS.high
end

local function ignite(fx, i, delay)
	delay = delay or 0
	restart(igniteGroup(fx, i), delay)
	local c = activeColor(fx)
	if fx.tier.rings then bloom(fx, i, c, fx.size, RING_REACH, RING_TIME, delay) end
	if isHigh(fx) then burst(fx, i, SPARKS_PER_PIP, c, delay + 0.05) end
end

local function flashPip(fx, i, delay, peak, duration)
	local slot = overlay(fx, i, WHITE)
	local group = slot.flash
	if not group then
		group = track(fx, newGroup(slot.lit, "NONE"))
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		slot.flashAlpha = ease(alphaAnimation(group, 2, 1, 0, duration), "OUT")
		group:SetScript("OnFinished", slot.hide)
		slot.flash = group
	end
	slot.lit:SetVertexColor(1, 1, 1, peak)
	slot.flashAlpha:SetDuration(duration)
	restart(group, delay)
end

local function overlayGroup(fx, i, key, c, build)
	local slot = overlay(fx, i, c)
	local group = slot[key]
	if not group then
		group = track(fx, newGroup(slot.lit, "NONE"))
		build(group, slot)
		group:SetScript("OnFinished", slot.hide)
		slot[key] = group
	end
	return group, slot
end

local function drain(fx, i, delay, c)
	restart(dipGroup(fx, i, "drain", DRAIN_DEPTH, DRAIN_DOWN, DRAIN_UP, "OUT", "IN_OUT"), delay)
	local slot = overlay(fx, i, c)
	slot.fadeAlpha:SetDuration(DRAIN_FADE)
	ease(slot.fadeAlpha, "OUT")
	restart(slot.fade, delay)
end

local function wave(fx)
	local c = maxColor(fx)
	for i = 1, MAX do
		local delay = (i - 1) * WAVE_STAGGER
		restart(dipGroup(fx, i, "wave", WAVE_PEAK, WAVE_UP, WAVE_DOWN, "OUT", "IN_OUT"), delay)
		if fx.tier.rings then bloom(fx, i, WAVE_COLOR, fx.size, WAVE_RING, RING_TIME, delay) end
		if isHigh(fx) then burst(fx, i, 3, c, delay + WAVE_UP) end
	end
end

stopEngine = function(fx)
	for k = 1, #fx.engineGroups do fx.engineGroups[k]:Stop() end
	for _, slot in pairs(fx.engine) do
		if slot.lit then slot.lit:Hide() end
		if slot.ring then slot.ring:Hide() end
		if slot.sparks then
			for k = 1, #slot.sparks do slot.sparks[k].texture:Hide() end
		end
	end
	local regions = fx.fxRegions
	for k = 1, #regions do regions[k]:Hide() end
end

local function sweepOut(fx, next)
	local c = maxColor(fx)
	for i = next + 1, MAX do
		local delay = (i - next - 1) * SWEEP_STAGGER
		restart(dipGroup(fx, i, "sweep", SWEEP_DEPTH, SWEEP_DOWN, SWEEP_UP, "IN", "OUT"), delay)
		local slot = overlay(fx, i, c)
		slot.fadeAlpha:SetDuration(SWEEP_DOWN)
		ease(slot.fadeAlpha, "IN")
		restart(slot.fade, delay)
	end
end

local function collapse(fx, next, kind)
	local c = maxColor(fx)
	local spent = kind == "spent"
	local duration = spent and COLLAPSE_SPENT or COLLAPSE_LOST
	for i = next + 1, MAX do
		local slot = overlay(fx, i, c)
		slot.slideMove:SetOffset((3 - i) * fx.step, 0)
		slot.slideMove:SetDuration(duration)
		slot.slideAlpha:SetDuration(duration)
		restart(slot.slide, 0)
	end
	if spent and fx.tier.rings then bloom(fx, 3, c, fx.size, RING_REACH * 1.3, COLLAPSE_FLASH, duration) end
	if spent and isHigh(fx) then burst(fx, 3, SPARKS_PER_PIP, c, duration) end
end

local function engineExit(fx, next, kind)
	for i = 1, MAX do settlePip(fx, i, next) end
	if fx.exitMode == "sweep" then
		sweepOut(fx, next)
	else
		collapse(fx, next, kind)
	end
	local definition = STYLES[fx.style]
	if definition and definition.settle then definition.settle(fx, next) end
end

local function pop(fx, index, delay, duration, amount)
	local pip = fx.pips[index]
	run(fx, delay, duration, function(p)
		pip:SetScale(p >= 1 and 1 or 1 + math_sin(p * math_pi) * amount)
	end)
end

local function gain(fx, prev, next)
	for i = prev + 1, next do ignite(fx, i) end
end

local function partialDrop(fx, prev, next)
	local c = prev == MAX and maxColor(fx) or activeColor(fx)
	for i = prev, next + 1, -1 do
		drain(fx, i, (prev - i) * DRAIN_STAGGER, c)
	end
end

local function expand(fx, path, x, y, from, to, duration, delay, c)
	local texture = take(fx, path, "ADD")
	color(texture, c)
	run(fx, delay, duration, function(p)
		place(fx, texture, x, y, lerp(from, to, p))
		texture:SetAlpha(1 - p)
	end, function() give(fx, texture) end)
end

local function contract(fx, path, x, y, from, to, duration, delay, c)
	local texture = take(fx, path, "ADD")
	color(texture, c)
	texture:SetAlpha(0)
	run(fx, delay, duration, function(p)
		place(fx, texture, x, y, lerp(from, to, p * p))
		texture:SetAlpha(p < 0.2 and p / 0.2 * 0.9 or 0.9 * (1 - (p - 0.2) / 0.8))
	end, function() give(fx, texture) end)
end

local function barWidth(fx)
	return (MAX - 1) * fx.step + fx.size
end

local function fxRegion(fx, region)
	fx.fxRegions[#fx.fxRegions + 1] = region
	region:Hide()
	return region
end

local function fxTexture(fx, path, blend, size, x, y, height, parent, layer)
	local texture = (parent or fx.layer):CreateTexture(nil, layer or "OVERLAY")
	texture:SetTexture(path)
	texture:SetBlendMode(blend or "ADD")
	place(fx, texture, x or 0, y or 0, size, height)
	return fxRegion(fx, texture)
end

local function oneShot(fx, region)
	local group = track(fx, newGroup(region, "NONE"))
	group:SetScript("OnFinished", function() region:Hide() end)
	return group
end

local function fire(region, group, delay)
	region:Show()
	restart(group, delay)
end

local function flash(fx, c, peak, duration, padX, padY, delay)
	local band = fx.band
	if not band then
		local texture = fxTexture(fx, FLAT, "ADD", 1)
		local group = oneShot(fx, texture)
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		band = { texture = texture, group = group, fade = alphaAnimation(group, 2, 1, 0, duration) }
		fx.band = band
	end
	local width, height = barWidth(fx) + padX, fx.size + padY
	if band.width ~= width or band.height ~= height then
		place(fx, band.texture, 0, 0, width, height)
		band.width, band.height = width, height
	end
	color(band.texture, c)
	band.fade:SetFromAlpha(peak)
	band.fade:SetDuration(duration)
	fire(band.texture, band.group, delay)
end

local function spark(fx, x, y, drift, life, size, c, rise)
	local texture = take(fx, GLOW, "ADD")
	color(texture, c)
	run(fx, 0, life, function(p)
		place(fx, texture, x + drift * p, y + rise * p, size)
		texture:SetAlpha(p < 0.15 and p / 0.15 or 1 - (p - 0.15) / 0.85)
	end, function() give(fx, texture) end)
end

local function maxText(fx)
	local text = fx.maxText
	if not text then
		text = fx.layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		fx.maxText = text
		own(fx, text)
	end
	local c = maxColor(fx)
	text:SetText("MAX")
	text:SetTextColor(c.r, c.g, c.b, 1)
	text:Show()
	local base = -fx.size * 1.1
	run(fx, 0, 0.9, function(p)
		text:ClearAllPoints()
		text:SetPoint("CENTER", fx.origin, "CENTER", 0, base + 14 * p)
		text:SetAlpha(p < 0.25 and p / 0.25 or 1 - (p - 0.25) / 0.75)
	end, function() text:Hide() end)
end

local SHAKE_PATH = { { 1, -0.5 }, { -0.7, 0.42 }, { 0.24, -0.16 }, { 0, 0 } }

local function shake(fx, duration, power, delay)
	local group = fx.shakeGroup
	if not group then
		group = track(fx, newGroup(fx.frame, "NONE"))
		group.gate = translateAnimation(group, 1, 0, 0, GATE)
		group.steps = {}
		for k = 1, #SHAKE_PATH do
			group.steps[k] = translateAnimation(group, k + 1, 0, 0, GATE)
		end
		fx.shakeGroup = group
	end
	local steps = group.steps
	local count = #SHAKE_PATH
	local px, py = 0, 0
	for k = 1, count do
		local x, y = SHAKE_PATH[k][1] * power, SHAKE_PATH[k][2] * power
		steps[k]:SetOffset(x - px, y - py)
		steps[k]:SetDuration(duration / count)
		px, py = x, y
	end
	restart(group, delay)
end

local function shatter(fx, index, c)
	local x = pipX(fx, index)
	for _ = 1, scaled(fx, 5) do
		local angle = math_random() * TWO_PI
		local distance = 30 + math_random() * 40
		local dx, dy = math_cos(angle) * distance, math_sin(angle) * distance
		local texture = take(fx, DOT, "ADD")
		color(texture, c)
		run(fx, 0, 0.45 + math_random() * 0.15, function(p)
			place(fx, texture, x + dx * p, dy * p, 8 * (1 - 0.8 * p))
			texture:SetAlpha(1 - p)
		end, function() give(fx, texture) end)
	end
end

STYLES.none = {
	change = function() end,
}

STYLES.classic = {
	change = function(fx, prev, next)
		if next > prev then
			if next < MAX then
				gain(fx, prev, next)
			else
				wave(fx)
			end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		local lit = maxColor(fx)
		for i = next + 1, MAX do
			if kind == "spent" then
				pipExit(fx, i, next, (i - next - 1) * 0.07, 0.2, function(pip, p)
					local k = math_sin(p * math_pi)
					pip.texture:SetVertexColor(lerp(lit.r, 1, k), lerp(lit.g, 1, k), lerp(lit.b, 1, k), 1)
				end)
			else
				pipExit(fx, i, next, 0, 0.45, function(pip, p)
					pip:SetAlpha(1 - 0.85 * p)
				end)
			end
		end
		finishExit(fx, 0.85, next)
	end,
}

STYLES.ripple = {
	change = function(fx, prev, next)
		if next > prev then
			gain(fx, prev, next, 0.45)
			if next == MAX then
				for step, group in ipairs(ECHO_GROUPS) do
					if step == 1 or fx.tier.extras then
						local delay = (step - 1) * ECHO_DELAY
						for _, i in ipairs(group) do
							pop(fx, i, delay, 0.3, 0.5)
						end
						expand(fx, RING, 0, 0, fx.size, fx.size * (3 + (step - 1) * 1.6), 0.52, delay, ECHO_COLOR)
					end
				end
			end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		local lit = maxColor(fx)
		for i = next + 1, MAX do
			if kind == "spent" then
				pipExit(fx, i, next, math_abs(i - 3) * 0.11, 0.2, function(pip, p)
					pip:SetScale(1 + 0.5 * p)
					pip:SetAlpha(1 - p)
				end)
			else
				local rank = (i == 1 or i == 5) and 0 or (i == 3 and 2 or 1)
				pipExit(fx, i, next, rank * 0.14, 0.3, function(pip, p)
					local k = 1 - 0.5 * p
					pip.texture:SetVertexColor(lit.r * k, lit.g * k, lit.b * k, 1)
					pip:SetAlpha(1 - 0.9 * p)
				end)
			end
		end
		if kind == "spent" then
			for step = 0, 2 do
				if step == 0 or fx.tier.extras then
					expand(fx, RING, 0, 0, fx.size, fx.size * (3 + step * 1.4), 0.42, step * 0.11, ECHO_COLOR)
				end
			end
		end
		finishExit(fx, 0.8, next)
	end,
}

STYLES.shockwave = {
	change = function(fx, prev, next)
		if next > prev then
			gain(fx, prev, next, 0.3)
			if next == MAX then
				local last = pipX(fx, MAX)
				expand(fx, GLOW, last, 0, 40, 160, 0.45, 0, PALE)
				expand(fx, RING, last, 0, 44, 140, 0.55, 0, maxColor(fx))
				if fx.tier.extras then
					expand(fx, RING, 0, 0, 60, 190, 0.7, 0.09, PALE)
					shake(fx, 0.26, 4)
					maxText(fx)
				end
			end
		else
			local c = prev == MAX and maxColor(fx) or activeColor(fx)
			for i = next + 1, prev do
				shatter(fx, i, c)
			end
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		if kind == "spent" then
			contract(fx, RING, 0, 0, fx.size * 9.4, fx.size * 1.1, 0.42, 0, GOLD)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0, 0.38, function(pip, p)
					pip:SetScale(1 - 0.6 * p)
					pip:SetAlpha(1 - 0.7 * p)
				end)
			end
			local texture = take(fx, GLOW, "ADD")
			color(texture, PALE)
			texture:SetAlpha(0)
			run(fx, 0.38, 0.3, function(p)
				place(fx, texture, 0, 0, 90 * lerp(0.4, 1.8, p))
				texture:SetAlpha(math_sin(p * math_pi))
			end, function() give(fx, texture) end)
			finishExit(fx, 0.9, next)
		else
			local c = maxColor(fx)
			for i = next + 1, MAX do
				shatter(fx, i, c)
				settlePip(fx, i, next)
			end
			finishExit(fx, 0.9, next)
		end
	end,
}

local function filamentParts(fx)
	if fx.track then return end
	local frame = fx.frame
	fx.track = own(fx, frame:CreateTexture(nil, "BACKGROUND"))
	fx.track:SetTexture(FLAT)
	fx.track:SetVertexColor(0.227, 0.263, 0.322, 1)
	fx.track:SetHeight(4)
	fx.track:SetPoint("LEFT", fx.pips[1], "CENTER", 0, 0)
	fx.track:SetPoint("RIGHT", fx.pips[MAX], "CENTER", 0, 0)
	fx.fill = own(fx, frame:CreateTexture(nil, "ARTWORK"))
	fx.fill:SetTexture(FLAT)
	fx.fill:SetHeight(4)
	fx.fill:SetPoint("LEFT", fx.pips[1], "CENTER", 0, 0)
	fx.outlineFrame = own(fx, CreateFrame("Frame", nil, fx.layer))
	fx.outlineFrame:SetAllPoints(fx.layer)
	fx.glowFrame = own(fx, CreateFrame("Frame", nil, frame))
	fx.glowFrame:SetAllPoints(frame)
	fx.glowFrame:SetFrameLevel(frame:GetFrameLevel())
	fx.outline = {}
	for _, name in ipairs({ "top", "bottom", "left", "right" }) do
		local edge = fx.outlineFrame:CreateTexture(nil, "OVERLAY")
		edge:SetTexture(FLAT)
		fx.outline[name] = edge
	end
	fx.outline.glow = fx.glowFrame:CreateTexture(nil, "BACKGROUND")
	fx.outline.glow:SetTexture(GLOW)
	fx.outline.glow:SetBlendMode("ADD")
	fx.fillNow = 0
	fx.outlineGroup = newGroup(fx.outlineFrame, "BOUNCE")
	alphaAnimation(fx.outlineGroup, 1, 1, 0.65, OUTLINE_BREATH / 2)
	fx.glowGroup = newGroup(fx.glowFrame, "BOUNCE")
	alphaAnimation(fx.glowGroup, 1, 1, 0.65, OUTLINE_BREATH / 2)
end

local function fillTarget(fx, cp)
	return cp <= 1 and 0 or (cp - 1) * fx.step
end

local function paintWidth(fx)
	fx.fill:SetWidth(math_max(fx.fillNow, 0.001))
	fx.fill:SetShown(fx.fillNow > 0.5)
end

local function paintFill(fx, cp)
	local c = cp == MAX and maxColor(fx) or activeColor(fx)
	fx.fill:SetVertexColor(c.r, c.g, c.b, 1)
	paintWidth(fx)
end

function Celebration.Chase(current, target, elapsed)
	return target + (current - target) * math_exp(-FILL_RATE * elapsed)
end

local function chaseFill(fx, cp)
	local target = fillTarget(fx, cp)
	paintFill(fx, cp)
	loop(fx, "fill", function(elapsed)
		fx.fillNow = Celebration.Chase(fx.fillNow, target, elapsed)
		if math_abs(target - fx.fillNow) < 0.5 then
			fx.fillNow = target
			fx.loops.fill = nil
		end
		paintWidth(fx)
	end)
end

local function drawOutline(fx, reveal, grow, alpha)
	grow = grow or 1
	alpha = alpha or 1
	local parts = fx.outline
	local c = maxColor(fx)
	local width = (barWidth(fx) + OUTLINE_PAD_X * 2) * grow
	local height = (fx.size + OUTLINE_PAD_Y * 2) * grow
	local half = reveal * width
	local sides = math_max(0, (reveal - 0.85) / 0.15) * alpha
	fx.outlineFrame:Show()
	fx.glowFrame:Show()
	for _, name in ipairs({ "top", "bottom", "left", "right" }) do
		parts[name]:SetVertexColor(c.r, c.g, c.b, 1)
		parts[name]:Show()
	end
	parts.glow:SetVertexColor(c.r, c.g, c.b, 1)
	parts.glow:Show()
	place(fx, parts.top, 0, height / 2, half, OUTLINE_THICKNESS)
	place(fx, parts.bottom, 0, -height / 2, half, OUTLINE_THICKNESS)
	place(fx, parts.left, -width / 2, 0, OUTLINE_THICKNESS, height)
	place(fx, parts.right, width / 2, 0, OUTLINE_THICKNESS, height)
	place(fx, parts.glow, 0, 0, width + 40, height + 40)
	parts.left:SetAlpha(sides)
	parts.right:SetAlpha(sides)
	parts.top:SetAlpha(alpha)
	parts.bottom:SetAlpha(alpha)
	parts.glow:SetAlpha(0.5 * reveal * alpha)
end

local function hideOutline(fx)
	fx.outlineFrame:Hide()
	fx.glowFrame:Hide()
end

local function breatheOutline(fx)
	if not fx.tier.breathe then return end
	playGroup(fx, fx.outlineGroup)
	playGroup(fx, fx.glowGroup)
end

STYLES.filament = {
	prepare = function(fx)
		filamentParts(fx)
	end,
	settle = function(fx, cp)
		fx.track:Show()
		fx.fillNow = fillTarget(fx, cp)
		paintFill(fx, cp)
		if cp == MAX then
			drawOutline(fx, 1)
			breatheOutline(fx)
		end
	end,
	change = function(fx, prev, next)
		fx.track:Show()
		chaseFill(fx, next)
		if next > prev then
			if next < MAX then
				gain(fx, prev, next, GAIN_POP)
			else
				run(fx, 0, 0.38, function(p)
					drawOutline(fx, smooth(p))
				end, function() breatheOutline(fx) end)
				for i = 1, MAX do
					pop(fx, i, (i - 1) * 0.04, 0.26, 0.3)
				end
			end
		else
			partialDrop(fx, prev, next)
			local texture = take(fx, FLAT, "ADD")
			place(fx, texture, 0, 0, barWidth(fx), 6)
			run(fx, 0, 0.3, function(p)
				texture:SetAlpha(1 - p)
			end, function() give(fx, texture) end)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		stopGroups(fx)
		fx.track:Show()
		chaseFill(fx, next)
		drawOutline(fx, 1)
		if kind == "spent" then
			local orb = take(fx, GLOW, "ADD")
			color(orb, WHITE)
			local from, to = pipX(fx, 1), pipX(fx, MAX) + 18
			run(fx, 0, 0.3, function(p)
				place(fx, orb, lerp(from, to, p * p), 0, 18)
				orb:SetAlpha(p > 0.9 and (1 - p) * 10 or 1)
			end, function() give(fx, orb) end)
			run(fx, 0, 0.32, function(p)
				drawOutline(fx, 1, 1 + 0.15 * p, 1 - p)
			end, function() hideOutline(fx) end)
			expand(fx, RING, pipX(fx, MAX), 0, 30, 90, 0.4, 0.28, WHITE)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0.28, 0.001)
			end
		else
			local width = barWidth(fx) + OUTLINE_PAD_X * 2
			local height = fx.size + OUTLINE_PAD_Y * 2
			local parts = fx.outline
			run(fx, 0, 0.52, function(p)
				place(fx, parts.top, 0, height / 2 + 14 * p, width, OUTLINE_THICKNESS)
				place(fx, parts.bottom, 0, -height / 2 - 14 * p, width, OUTLINE_THICKNESS)
				parts.top:SetAlpha(1 - p)
				parts.bottom:SetAlpha(1 - p)
				parts.left:SetAlpha(math_max(0, 1 - 2 * p))
				parts.right:SetAlpha(math_max(0, 1 - 2 * p))
				parts.glow:SetAlpha(0.5 * (1 - p))
			end, function() hideOutline(fx) end)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0.2, 0.001)
			end
		end
		finishExit(fx, 0.7, next)
	end,
}

local function prepareEmber(fx)
	local tier = fx.tier
	local e = fx.ember
	if not e then
		e = { halos = {}, rings = {}, sparks = {} }
		fx.ember = e
	end
	for i = 1, MAX do
		if not e.halos[i] then
			local halo = ownTexture(fx, GLOW, "ADD")
			halo:SetVertexColor(1, 0.5, 0.14, 1)
			local group = newGroup(halo, "BOUNCE")
			alphaAnimation(group, 1, 0.2, 0.9, 1.05)
			e.halos[i] = { texture = halo, group = group }
		end
		if tier.rings and not e.rings[i] then
			local ring = ownTexture(fx, RING, "ADD")
			ring:SetVertexColor(1, 0.69, 0.18, 1)
			local group = newGroup(ring, "REPEAT")
			scaleAnimation(group, 1, 1, 2.6, 1.25)
			alphaAnimation(group, 1, 0.9, 0, 1.25)
			e.rings[i] = { texture = ring, group = group }
		end
	end
	for k = #e.sparks + 1, tier.sparks do
		local texture = ownTexture(fx, GLOW, "ADD")
		local c = EMBER_COLORS[(k % 2) + 1]
		texture:SetVertexColor(c.r, c.g, c.b, 1)
		local life = 1 + (k % 4) * 0.2
		local group = newGroup(texture, "REPEAT")
		translateAnimation(group, 1, math_random(-8, 8), 70, life)
		alphaAnimation(group, 1, 0, 1, life * 0.15)
		alphaAnimation(group, 1, 1, 0, life * 0.85, life * 0.15)
		e.sparks[k] = { texture = texture, group = group, column = ((k - 1) % MAX) + 1, offset = math_random(-5, 5) }
	end
end

local function startEmber(fx)
	local e = fx.ember
	local tier = fx.tier
	for i = 1, MAX do
		local halo = e.halos[i]
		place(fx, halo.texture, pipX(fx, i), 0, fx.size * 2.65)
		halo.texture:Show()
		later(fx, (i - 1) * 0.18, function() playGroup(fx, halo.group) end)
		local ring = e.rings[i]
		if tier.rings and ring then
			place(fx, ring.texture, pipX(fx, i), 0, fx.size)
			ring.texture:Show()
			later(fx, (i - 1) * 0.25, function() playGroup(fx, ring.group) end)
		end
	end
	for k = 1, tier.sparks do
		local s = e.sparks[k]
		place(fx, s.texture, pipX(fx, s.column) + s.offset, -2, 12)
		s.texture:Show()
		later(fx, (k - 1) * 0.11, function() playGroup(fx, s.group) end)
	end
end

local function emberHalos(fx, update, duration)
	local e = fx.ember
	for i = 1, MAX do e.halos[i].texture:Show() end
	local function step(p)
		local scale, alpha = update(p)
		for i = 1, MAX do
			place(fx, e.halos[i].texture, pipX(fx, i), 0, fx.size * 2.65 * scale)
			e.halos[i].texture:SetAlpha(alpha)
		end
	end
	step(0)
	run(fx, 0, duration, step)
end

local function hideEmberSparks(fx)
	local sparks = fx.ember.sparks
	for k = 1, #sparks do
		sparks[k].texture:Hide()
	end
end

local function fadeEmberRings(fx, duration)
	local e = fx.ember
	for i = 1, MAX do
		local ring = e.rings[i]
		if ring then
			local texture = ring.texture
			texture:Show()
			texture:SetAlpha(0.5)
			run(fx, 0, duration, function(p) texture:SetAlpha(0.5 * (1 - p)) end)
		end
	end
end

STYLES.ember = {
	prepare = prepareEmber,
	settle = function(fx, cp)
		if cp == MAX then startEmber(fx) end
	end,
	change = function(fx, prev, next)
		if next > prev then
			gain(fx, prev, next, GAIN_POP)
			if next == MAX then startEmber(fx) end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		stopGroups(fx)
		hideEmberSparks(fx)
		if kind == "spent" then
			emberHalos(fx, function(p)
				if p < 0.35 then return lerp(1, 2, p / 0.35), lerp(0.7, 1, p / 0.35) end
				return lerp(2, 2.6, (p - 0.35) / 0.65), lerp(1, 0, (p - 0.35) / 0.65)
			end, 0.52)
			fadeEmberRings(fx, 0.2)
			later(fx, 0.15, function()
				for i = 1, MAX do
					for k = 1, scaled(fx, 6) do
						spark(fx, pipX(fx, i) + math_random(-5, 5), 0, math_random(-20, 20), 0.6 + math_random() * 0.3, 6, EMBER_COLORS[(k % 2) + 1], 70 + math_random() * 50)
					end
				end
			end)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0.12, 0.001)
			end
			finishExit(fx, 0.95, next)
		else
			emberHalos(fx, function(p) return lerp(1, 0.2, p), lerp(0.7, 0, p) end, 0.6)
			fadeEmberRings(fx, 0.25)
			for i = 1, MAX do
				for k = 1, scaled(fx, 2) do
					later(fx, (k - 1) * 0.2, function()
						spark(fx, pipX(fx, i) + math_random(-6, 6), 0, 0, 1.1, 9, SMOKE, 40)
					end)
				end
			end
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0.35, 0.001)
			end
			finishExit(fx, 1.5, next)
		end
	end,
}

local function patternGroup(frame, index, count)
	local cache = frame.groups
	if not cache then
		cache = {}
		frame.groups = cache
	end
	local group = cache[count]
	if group then return group end
	group = newGroup(frame, "REPEAT")
	local order = 0
	if index > 1 then
		order = order + 1
		alphaAnimation(group, order, 0, 0, (index - 1) * ARC_STEP)
	end
	order = order + 1
	alphaAnimation(group, order, 1, 1, ARC_STEP)
	if index < count then
		order = order + 1
		alphaAnimation(group, order, 0, 0, (count - index) * ARC_STEP)
	end
	cache[count] = group
	return group
end

local function boltPoints(x1, y1, x2, y2, segments, jitter, taper)
	local dx, dy = x2 - x1, y2 - y1
	local length = math_sqrt(dx * dx + dy * dy)
	if length == 0 then length = 1 end
	local nx, ny = -dy / length, dx / length
	local points = { x1, y1 }
	for s = 1, segments do
		local t = s / segments
		local offset = 0
		if s < segments then
			offset = (math_random() * 2 - 1) * jitter
			if taper then offset = offset * math_sqrt(math_sin(t * math_pi)) end
		end
		points[#points + 1] = x1 + dx * t + nx * offset
		points[#points + 1] = y1 + dy * t + ny * offset
	end
	return points
end

local function strokeBolt(fx, frame, points, thickness, c, alpha)
	for k = 1, #points - 2, 2 do
		local line = frame:CreateLine(nil, "OVERLAY")
		line:SetTexture(FLAT)
		line:SetThickness(thickness)
		line:SetVertexColor(c.r, c.g, c.b, alpha or 1)
		line:SetStartPoint("CENTER", fx.origin, points[k], points[k + 1])
		line:SetEndPoint("CENTER", fx.origin, points[k + 2], points[k + 3])
	end
end

local function buildBolt(fx, frame, x1, x2, segments, thickness, c, jitter)
	strokeBolt(fx, frame, boltPoints(x1, 0, x2, 0, segments, jitter), thickness, c)
end

local function arcFrame(fx)
	local frame = CreateFrame("Frame", nil, fx.layer)
	frame:SetAllPoints(fx.layer)
	frame:Hide()
	return own(fx, frame)
end

local function prepareArcs(fx)
	local tier = fx.tier
	local a = fx.arcs
	if not a then
		a = { sets = {} }
		fx.arcs = a
		a.burst = arcFrame(fx)
		for i = 1, MAX - 1 do
			buildBolt(fx, a.burst, pipX(fx, i), pipX(fx, i + 1), 4, 6, WHITE, 8)
		end
	end
	local set = a.sets[tier.segments]
	if not set then
		set = {}
		a.sets[tier.segments] = set
	end
	for k = #set + 1, tier.patterns do
		local frame = arcFrame(fx)
		for i = 1, MAX - 1 do
			if math_random() < 0.8 then
				buildBolt(fx, frame, pipX(fx, i), pipX(fx, i + 1), tier.segments, 2.5, math_random() < 0.3 and PALE or CYAN, 13)
			end
		end
		set[k] = frame
	end
end

local function startArcs(fx)
	local tier = fx.tier
	local set = fx.arcs.sets[tier.segments]
	for k = 1, tier.patterns do
		local frame = set[k]
		frame:SetAlpha(1)
		frame:Show()
		playGroup(fx, patternGroup(frame, k, tier.patterns))
	end
end

STYLES.lightning = {
	prepare = prepareArcs,
	settle = function(fx, cp)
		if cp == MAX then startArcs(fx) end
	end,
	change = function(fx, prev, next)
		if next > prev then
			gain(fx, prev, next, GAIN_POP)
			if next == MAX then
				if fx.tier.extras then flash(fx, CYAN, 0.5, 0.2, 20, 20) end
				startArcs(fx)
			end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		stopGroups(fx)
		local set = fx.arcs.sets[fx.tier.segments]
		for k = 1, fx.tier.patterns do
			set[k]:Hide()
		end
		if kind == "spent" then
			fx.arcs.burst:Show()
			flash(fx, CYAN, 0.8, 0.2, 20, 20)
			later(fx, 0.17, function() fx.arcs.burst:Hide() end)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0, 0.001)
			end
			finishExit(fx, 0.4, next)
		else
			local frame = set[1]
			frame:SetAlpha(1)
			frame:Show()
			run(fx, 0, 0.5, function(p) frame:SetAlpha(1 - p) end, function() frame:Hide() end)
			for i = next + 1, MAX do
				pipExit(fx, i, next, 0.25, 0.001)
			end
			finishExit(fx, 0.6, next)
		end
	end,
}

do
local SWIRL = TEXTURE_DIR .. "cp_swirl"
local AQUA = { r = 0.59, g = 0.84, b = 1 }
local SLATE = { r = 0.55, g = 0.65, b = 0.8 }
local RUST = { r = 0.47, g = 0.45, b = 0.44 }
local FLICKERS = {
	{ { 1, 1, 0.05 }, { 1, 0, 0.11 } },
	{ { 1, 1, 0.04 }, { 1, 0.15, 0.005 }, { 0.15, 0.15, 0.025 }, { 0.15, 1, 0.005 }, { 1, 1, 0.025 }, { 1, 0, 0.1 } },
	{ { 1, 1, 0.04 }, { 1, 0.15, 0.005 }, { 0.15, 0.15, 0.025 }, { 0.15, 1, 0.005 }, { 1, 1, 0.025 }, { 1, 0.2, 0.005 }, { 0.2, 0.2, 0.025 }, { 0.2, 0.9, 0.005 }, { 0.9, 0.9, 0.015 }, { 0.9, 0, 0.11 } },
}
local FIZZLE = { { 1, 0.2, 0.08 }, { 0.2, 0.9, 0.06 }, { 0.9, 0.1, 0.1 }, { 0.1, 0.6, 0.08 }, { 0.6, 0, 0.18 } }
local HOLD_PHASE = { 2, 4, 1, 5, 3 }

local function alphaSteps(group, steps, first)
	local order = first - 1
	for k = 1, #steps do
		order = first + k - 1
		alphaAnimation(group, order, steps[k][1], steps[k][2], steps[k][3])
	end
	return order
end

local function settleExit(fx)
	local next = fx.exitNext or 0
	Celebration:Reset(fx)
	local definition = STYLES[fx.style]
	if definition and definition.settle then definition.settle(fx, next) end
end

local function exitClock(fx, seconds, next)
	local clock = fx.clock
	if not clock then
		local marker = fxTexture(fx, FLAT, "BLEND", 1)
		marker:SetAlpha(0)
		clock = track(fx, newGroup(marker, "NONE"))
		clock.span = translateAnimation(clock, 1, 0, 0, seconds)
		clock.marker = marker
		clock:SetScript("OnFinished", function() settleExit(fx) end)
		fx.clock = clock
	end
	fx.exitNext = next
	clock.span:SetDuration(seconds)
	fire(clock.marker, clock, 0)
end

local function engineBegin(fx, next)
	stopGroups(fx)
	clearTransient(fx)
	fx.exiting = true
	for i = 1, MAX do settlePip(fx, i, next) end
end

local function flickerGroup(fx, frame, n)
	local cache = frame.flickers
	if not cache then
		cache = {}
		frame.flickers = cache
	end
	local group = cache[n]
	if not group then
		group = oneShot(fx, frame)
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		alphaSteps(group, FLICKERS[n], 2)
		cache[n] = group
	end
	return group
end

local function beatGroup(frame, i, beat, steps)
	local cache = frame.beats
	if not cache then
		cache = {}
		frame.beats = cache
	end
	local group = cache[beat]
	if group then return group end
	group = newGroup(frame, "REPEAT")
	local lead = HOLD_PHASE[i] * beat
	alphaAnimation(group, 1, 0, 0, lead)
	local used = 0
	for k = 1, #steps do used = used + steps[k][3] end
	local order = alphaSteps(group, steps, 2)
	alphaAnimation(group, order + 1, 0, 0, math_max(GATE, (MAX + 1) * beat - lead - used))
	cache[beat] = group
	return group
end

do
local HOP_TIME, HOP_RISE, WELD_STAGGER, WELD_COOL = 0.13, 12, 0.16, 0.5
local REEL_TIME, REEL_STAGGER = 0.22, 0.05

local Weld = {}

function Weld.prepareWeld(fx)
	local w = fx.weld
	if not w then
		w = { bars = {}, appear = {}, fade = {}, drop = {}, heat = {}, cool = {}, flare = {}, rust = {}, hops = {}, hopGroups = {} }
		fx.weld = w
		local width = fx.spacing + 4
		for k = 1, MAX - 1 do
			local x = pipX(fx, k) + fx.step / 2
			local bar = own(fx, fx.frame:CreateTexture(nil, "BORDER"))
			bar:SetTexture(FLAT)
			place(fx, bar, x, 0, width, 4)
			color(bar, GOLD)
			bar:Hide()
			local hide = function() bar:Hide() end
			local appear = track(fx, newGroup(bar, "NONE"))
			appear.gate = alphaAnimation(appear, 1, 0, 0, GATE)
			local fade = track(fx, newGroup(bar, "NONE"))
			fade.gate = translateAnimation(fade, 1, 0, 0, GATE)
			alphaAnimation(fade, 2, 1, 0, 0.15)
			fade:SetScript("OnFinished", hide)
			local drop = track(fx, newGroup(bar, "NONE"))
			translateAnimation(drop, 1, 0, 0, 0.2)
			ease(translateAnimation(drop, 2, 0, -12, 0.35), "IN")
			ease(alphaAnimation(drop, 2, 1, 0, 0.35), "IN")
			drop:SetScript("OnFinished", hide)
			local heat = fxTexture(fx, FLAT, "BLEND", width, x, 0, 4, fx.frame, "ARTWORK")
			local cool = oneShot(fx, heat)
			cool.gate = alphaAnimation(cool, 1, 0, 0, GATE)
			ease(alphaAnimation(cool, 2, 1, 0, WELD_COOL), "OUT")
			local flare = oneShot(fx, heat)
			flare.gate = alphaAnimation(flare, 1, 0, 0, GATE)
			ease(alphaAnimation(flare, 2, 0, 1, 0.08), "OUT")
			ease(alphaAnimation(flare, 3, 1, 0, 0.22), "IN")
			local rust = oneShot(fx, heat)
			alphaAnimation(rust, 1, 0, 1, 0.2)
			ease(translateAnimation(rust, 2, 0, -12, 0.35), "IN")
			ease(alphaAnimation(rust, 2, 1, 0, 0.35), "IN")
			w.bars[k], w.appear[k], w.fade[k], w.drop[k] = bar, appear, fade, drop
			w.heat[k], w.cool[k], w.flare[k], w.rust[k] = heat, cool, flare, rust
		end
	end
	if fx.tier.hold > 0 and not w.glint then
		for k = 1, MAX - 1 do
			local hop = fxTexture(fx, GLOW, "ADD", 8, pipX(fx, k), 0)
			color(hop, GOLD)
			local group = oneShot(fx, hop)
			group.gate = alphaAnimation(group, 1, 0, 0, GATE)
			ease(translateAnimation(group, 2, fx.step / 2, HOP_RISE, HOP_TIME / 2), "OUT")
			alphaAnimation(group, 2, 1, 1, HOP_TIME / 2)
			ease(translateAnimation(group, 3, fx.step / 2, -HOP_RISE, HOP_TIME / 2), "IN")
			alphaAnimation(group, 3, 1, 0.4, HOP_TIME / 2)
			w.hops[k], w.hopGroups[k] = hop, group
		end
		local glint = fxTexture(fx, GLOW, "ADD", 10, pipX(fx, 1), 0)
		color(glint, PALE)
		local group = newGroup(glint, "REPEAT")
		local span = (MAX - 1) * fx.step
		w.glintRest = alphaAnimation(group, 1, 0, 0, fx.tier.rest)
		ease(translateAnimation(group, 2, span * 0.75, 0, 0.45), "IN")
		ease(alphaAnimation(group, 2, 0, 1, 0.15), "OUT")
		ease(translateAnimation(group, 3, span * 0.25, 0, 0.15), "OUT")
		ease(alphaAnimation(group, 3, 1, 0, 0.15), "IN")
		w.glint, w.glintGroup = glint, group
	end
	if w.glintRest and fx.tier.rest > 0 then w.glintRest:SetDuration(fx.tier.rest) end
end

function Weld.showWelds(fx, cp)
	local bars = fx.weld.bars
	for k = 1, MAX - 1 do
		if k < cp then bars[k]:Show() else bars[k]:Hide() end
	end
end

function Weld.holdWeld(fx)
	local w = fx.weld
	if fx.tier.hold == 0 or not w.glint then return end
	w.glint:Show()
	playGroup(fx, w.glintGroup)
end

function Weld.weldFlare(fx, delay)
	local w = fx.weld
	if fx.tier.extras then
		for k = 1, MAX - 1 do
			w.cool[k]:Stop()
			color(w.heat[k], WHITE)
			fire(w.heat[k], w.flare[k], delay + k * 0.05)
		end
		for i = 1, MAX do flashPip(fx, i, delay + (i - 1) * 0.05, 0.6, 0.3) end
	end
	Weld.holdWeld(fx)
end

function Weld.weldGain(fx, prev, next)
	local w = fx.weld
	local hop = fx.tier.hold > 0
	local delay = 0
	for i = prev + 1, next do
		delay = (i - prev - 1) * WELD_STAGGER
		if i > 1 then
			local k = i - 1
			if hop then
				fire(w.hops[k], w.hopGroups[k], delay)
				delay = delay + HOP_TIME
			end
			w.bars[k]:Show()
			restart(w.appear[k], delay)
			color(w.heat[k], WHITE)
			fire(w.heat[k], w.cool[k], delay)
		end
		ignite(fx, i, delay)
	end
	if next == MAX then Weld.weldFlare(fx, delay + 0.1) end
end

STYLES.weld = {
	prepare = Weld.prepareWeld,
	settle = function(fx, cp)
		Weld.showWelds(fx, cp)
		if cp == MAX then Weld.holdWeld(fx) end
	end,
	change = function(fx, prev, next)
		if next > prev then
			Weld.showWelds(fx, prev)
			Weld.weldGain(fx, prev, next)
		else
			Weld.showWelds(fx, next)
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		engineBegin(fx, next)
		local w = fx.weld
		local c = maxColor(fx)
		if kind == "spent" then
			local anchor = next + 1
			local land = 0
			for i = MAX, anchor + 1, -1 do
				local delay = (MAX - i) * REEL_STAGGER
				local slot = overlay(fx, i, c)
				slot.slideMove:SetOffset((anchor - i) * fx.step, 0)
				slot.slideMove:SetDuration(REEL_TIME)
				slot.slideAlpha:SetDuration(REEL_TIME)
				restart(slot.slide, delay)
				restart(w.fade[i - 1], delay)
				land = delay + REEL_TIME
			end
			if anchor > 1 then restart(w.fade[anchor - 1], land) end
			local slot = overlay(fx, anchor, c)
			slot.fadeAlpha:SetDuration(0.2)
			ease(slot.fadeAlpha, "IN")
			restart(slot.fade, land + 0.05)
			if fx.tier.rings then bloom(fx, anchor, c, fx.size, RING_REACH * 1.2, RING_TIME, land) end
			if isHigh(fx) then burst(fx, anchor, SPARKS_PER_PIP, c, land) end
			exitClock(fx, land + 0.3, next)
		else
			for k = math_max(1, next), MAX - 1 do
				restart(w.drop[k], 0)
				color(w.heat[k], RUST)
				fire(w.heat[k], w.rust[k], 0)
			end
			for i = next + 1, MAX do drain(fx, i, (i - next - 1) * 0.05, c) end
			exitClock(fx, 0.6, next)
		end
	end,
}
end

do
local STRIKE_STAGGER, STRIKE_HIT, BOLT_RISE, BOLT_JITTER = 0.12, 0.02, 2.2, 8

local Strike = {}

function Strike.boltFrame(fx)
	local frame = CreateFrame("Frame", nil, fx.layer)
	frame:SetAllPoints(fx.layer)
	return fxRegion(fx, frame)
end

function Strike.strokeLayers(fx, frame, points, thickness, halo)
	if halo then strokeBolt(fx, frame, points, thickness * 2.6, CYAN, 0.4) end
	strokeBolt(fx, frame, points, thickness, PALE)
end

function Strike.prepareStrike(fx)
	local tier = fx.tier
	local s = fx.strike
	if not s then
		s = { sets = {}, flip = 1 }
		fx.strike = s
	end
	local set = s.sets[fx.quality]
	if not set then
		set = { bolts = {} }
		local top, bottom = fx.size * BOLT_RISE, fx.size / 2
		local high = isHigh(fx)
		local variants = high and 2 or 1
		for i = 1, MAX do
			local x = pipX(fx, i)
			local list = {}
			for v = 1, variants do
				local frame = Strike.boltFrame(fx)
				local points = boltPoints(x + (math_random() * 2 - 1) * 12, top, x, bottom, tier.bolt, BOLT_JITTER, true)
				Strike.strokeLayers(fx, frame, points, 1.6, tier.halo)
				if high then
					local mid = math_floor(tier.bolt / 2) * 2 + 1
					local mx, my = points[mid], points[mid + 1]
					local side = v == 1 and 1 or -1
					Strike.strokeLayers(fx, frame, boltPoints(mx, my, mx + side * 18, my - 16, 3, 4), 1.1, false)
				end
				list[v] = frame
			end
			set.bolts[i] = list
		end
		s.sets[fx.quality] = set
	end
	s.set = set
	if tier.extras and not s.fork then
		local fork = Strike.boltFrame(fx)
		local split = fx.size * 1.3
		Strike.strokeLayers(fx, fork, boltPoints(0, fx.size * (BOLT_RISE + 0.4), 0, split, 3, 6, true), 2, true)
		for i = 1, MAX do
			Strike.strokeLayers(fx, fork, boltPoints(0, split, pipX(fx, i), fx.size / 2, 4, 5, true), 1.4, true)
		end
		s.fork = fork
		s.statics = {}
		for i = 1, MAX do
			local frame = Strike.boltFrame(fx)
			local x = pipX(fx, i)
			strokeBolt(fx, frame, boltPoints(x - 11, fx.size * 0.45, x + 11, fx.size * 0.5, 4, 4), 1.2, PALE)
			s.statics[i] = frame
		end
	end
	if not s.grounds then
		s.grounds = {}
		for i = 1, MAX do
			local frame = Strike.boltFrame(fx)
			local x = pipX(fx, i)
			Strike.strokeLayers(fx, frame, boltPoints(x, -fx.size / 2, x + (i - 3) * 6, -fx.size / 2 - 40, 5, 6, true), 1.6, true)
			s.grounds[i] = frame
		end
	end
end

function Strike.holdStrike(fx)
	local statics = fx.strike.statics
	if fx.tier.hold == 0 or not statics then return end
	for i = 1, MAX do
		statics[i]:Show()
		playGroup(fx, beatGroup(statics[i], i, fx.tier.beat, FLICKERS[1]))
	end
end

function Strike.strikeGain(fx, prev, next)
	local s = fx.strike
	local n = fx.tier.flick
	local hit = 0
	for i = prev + 1, next do
		local delay = (i - prev - 1) * STRIKE_STAGGER
		local list = s.set.bolts[i]
		s.flip = s.flip % #list + 1
		local bolt = list[s.flip]
		fire(bolt, flickerGroup(fx, bolt, n), delay)
		hit = delay + STRIKE_HIT
		ignite(fx, i, hit)
		flashPip(fx, i, hit, 1, 0.22)
	end
	if next == MAX then
		local at = hit + 0.18
		if fx.tier.extras then
			fire(s.fork, flickerGroup(fx, s.fork, n), at)
			for i = 1, MAX do bloom(fx, i, CYAN, fx.size, RING_REACH * 0.9, 0.3, at + 0.02) end
		end
		Strike.holdStrike(fx)
	end
end

STYLES.strike = {
	prepare = Strike.prepareStrike,
	settle = function(fx, cp)
		if cp == MAX then Strike.holdStrike(fx) end
	end,
	change = function(fx, prev, next)
		if next > prev then
			Strike.strikeGain(fx, prev, next)
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		engineBegin(fx, next)
		local s = fx.strike
		if kind == "spent" then
			local n = fx.tier.flick > 1 and 2 or 1
			for i = next + 1, MAX do
				local ground = s.grounds[i]
				fire(ground, flickerGroup(fx, ground, n), 0)
				bloom(fx, i, SLATE, fx.size * 1.1, 1.15, 0.4, 0.05)
			end
			exitClock(fx, 0.5, next)
		else
			local c = maxColor(fx)
			for i = next + 1, MAX do
				local delay = (i - next - 1) * 0.03
				local group = overlayGroup(fx, i, "fizzle", c, function(g)
					g.gate = alphaAnimation(g, 1, 1, 1, GATE)
					alphaSteps(g, FIZZLE, 2)
				end)
				restart(group, delay)
				if isHigh(fx) then burst(fx, i, 2, CYAN, delay + 0.1) end
			end
			exitClock(fx, 0.6, next)
		end
	end,
}
end

do
local DROP_FALL, DROP_TIME, RIPPLE_TIME, RIPPLE_REACH, RAIN_STAGGER = 26, 0.1, 0.5, 2.2, 0.12
local WHIRL_TIME = 0.45

local Rain = {}

function Rain.rippleGroup(fx, texture, reach, duration)
	local group = oneShot(fx, texture)
	group.gate = alphaAnimation(group, 1, 0, 0, GATE)
	ease(relativeScale(group, 2, reach, duration), "OUT")
	ease(alphaAnimation(group, 2, 0.9, 0, duration), "IN")
	return group
end

function Rain.rippleTexture(fx, i)
	local width = fx.size * 0.9
	local ripple = fxTexture(fx, RING, "ADD", width, pipX(fx, i), -fx.size * 0.4, width * 0.38, fx.frame, "BORDER")
	color(ripple, AQUA)
	return ripple
end

function Rain.dropTexture(fx, i)
	local drop = fxTexture(fx, GLOW, "ADD", 3, pipX(fx, i), fx.size / 2 + DROP_FALL, 9)
	color(drop, AQUA)
	return drop
end

function Rain.prepareRain(fx)
	local r = fx.rain
	if not r then
		r = { ripples = {}, rippleGroups = {}, drops = {}, dropGroups = {} }
		fx.rain = r
		for i = 1, MAX do
			r.ripples[i], r.rippleGroups[i] = {}, {}
			local drop = Rain.dropTexture(fx, i)
			local group = oneShot(fx, drop)
			group.gate = alphaAnimation(group, 1, 0, 0, GATE)
			ease(translateAnimation(group, 2, 0, -DROP_FALL, DROP_TIME), "IN")
			alphaAnimation(group, 2, 1, 0.7, DROP_TIME)
			r.drops[i], r.dropGroups[i] = drop, group
		end
		local width = barWidth(fx) * 0.4
		local wide = fxTexture(fx, RING, "ADD", width, 0, -fx.size * 0.4, width * 0.25, fx.frame, "BORDER")
		color(wide, AQUA)
		r.wide, r.wideGroup = wide, Rain.rippleGroup(fx, wide, 3.2, 0.7)
	end
	for i = 1, MAX do
		local list, groups = r.ripples[i], r.rippleGroups[i]
		for k = #list + 1, fx.tier.ripples do
			list[k] = Rain.rippleTexture(fx, i)
			groups[k] = Rain.rippleGroup(fx, list[k], RIPPLE_REACH, RIPPLE_TIME)
		end
	end
	if fx.tier.hold > 0 and not r.holdDrops then
		r.holdDrops, r.holdRipples = {}, {}
		for i = 1, MAX do
			r.holdDrops[i], r.holdRipples[i] = Rain.dropTexture(fx, i), Rain.rippleTexture(fx, i)
		end
	end
end

function Rain.rainBeat(r, i, beat)
	local drop = r.holdDrops[i]
	local cache = drop.beats
	if not cache then
		cache = {}
		drop.beats = cache
	end
	local pair = cache[beat]
	if pair then return pair end
	local period = (MAX + 1) * beat
	local lead = HOLD_PHASE[i] * beat
	local fall = newGroup(drop, "REPEAT")
	alphaAnimation(fall, 1, 0, 0, lead)
	ease(translateAnimation(fall, 2, 0, -DROP_FALL, DROP_TIME), "IN")
	alphaAnimation(fall, 2, 1, 0.7, DROP_TIME)
	alphaAnimation(fall, 3, 0, 0, math_max(GATE, period - lead - DROP_TIME))
	local spread = newGroup(r.holdRipples[i], "REPEAT")
	alphaAnimation(spread, 1, 0, 0, lead + DROP_TIME)
	ease(relativeScale(spread, 2, RIPPLE_REACH, RIPPLE_TIME), "OUT")
	ease(alphaAnimation(spread, 2, 0.8, 0, RIPPLE_TIME), "IN")
	alphaAnimation(spread, 3, 0, 0, math_max(GATE, period - lead - DROP_TIME - RIPPLE_TIME))
	pair = { fall, spread }
	cache[beat] = pair
	return pair
end

function Rain.holdRain(fx)
	local r = fx.rain
	if fx.tier.hold == 0 or not r.holdDrops then return end
	for i = 1, MAX do
		local pair = Rain.rainBeat(r, i, fx.tier.rainBeat)
		r.holdDrops[i]:Show()
		r.holdRipples[i]:Show()
		playGroup(fx, pair[1])
		playGroup(fx, pair[2])
	end
end

function Rain.ripplesAt(fx, i, delay, count)
	local r = fx.rain
	local list, groups = r.ripples[i], r.rippleGroups[i]
	for k = 1, math_min(count, #list) do
		fire(list[k], groups[k], delay + (k - 1) * 0.1)
	end
end

function Rain.squashOf(fx, i)
	return pipGroup(fx, i, "squash", function(group)
		group.lead = ease(group:CreateAnimation("Scale"), "OUT")
		group.lead:SetOrder(1)
		group.lead:SetScale(1.12, 0.86)
		group.lead:SetDuration(0.1)
		local back = ease(group:CreateAnimation("Scale"), "IN_OUT")
		back:SetOrder(2)
		back:SetScale(1 / 1.12, 1 / 0.86)
		back:SetDuration(0.24)
	end)
end

function Rain.rainGain(fx, prev, next)
	local r = fx.rain
	local hit = 0
	for i = prev + 1, next do
		local delay = (i - prev - 1) * RAIN_STAGGER
		fire(r.drops[i], r.dropGroups[i], delay)
		hit = delay + DROP_TIME
		ignite(fx, i, hit)
		restart(Rain.squashOf(fx, i), hit)
		Rain.ripplesAt(fx, i, hit, fx.tier.ripples)
	end
	if next == MAX then
		local at = hit + 0.25
		for i = 1, MAX do
			Rain.ripplesAt(fx, i, at, math_min(2, fx.tier.ripples))
			flashPip(fx, i, at, 0.35, 0.3)
		end
		fire(r.wide, r.wideGroup, at + 0.05)
		Rain.holdRain(fx)
	end
end

function Rain.bubblesAt(fx, i, delay)
	local count = fx.tier.bubbles
	if count == 0 then return end
	local r = fx.rain
	if not r.bubbles then r.bubbles = {} end
	local list = r.bubbles[i]
	if not list then
		list = {}
		r.bubbles[i] = list
	end
	for k = #list + 1, count do
		local side = k % 2 == 0 and 1 or -1
		local bubble = fxTexture(fx, RING, "ADD", 5 + k, pipX(fx, i) + (k - 2) * 5, 0)
		color(bubble, AQUA)
		local group = oneShot(fx, bubble)
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		ease(translateAnimation(group, 2, 2 * side, 17, 0.25), "OUT")
		ease(alphaAnimation(group, 2, 0, 1, 0.1), "OUT")
		translateAnimation(group, 3, -2 * side, 18, 0.25)
		ease(alphaAnimation(group, 3, 1, 0, 0.25), "IN")
		list[k] = { texture = bubble, group = group }
	end
	for k = 1, count do
		fire(list[k].texture, list[k].group, delay + (k - 1) * 0.12)
	end
end

function Rain.whirlpool(fx, next)
	local r = fx.rain
	local c = maxColor(fx)
	for i = next + 1, MAX do
		local group, slot = overlayGroup(fx, i, "whirl", c, function(g, s)
			s.whirlA = ease(translateAnimation(g, 1, 0, 0, WHIRL_TIME / 2), "IN")
			s.whirlB = translateAnimation(g, 2, 0, 0, WHIRL_TIME / 2)
			ease(relativeScale(g, 1, 0.55, WHIRL_TIME / 2), "IN")
			relativeScale(g, 2, 0.3 / 0.55, WHIRL_TIME / 2)
			alphaAnimation(g, 1, 1, 0.7, WHIRL_TIME / 2)
			alphaAnimation(g, 2, 0.7, 0, WHIRL_TIME / 2)
		end)
		local ox = (3 - i) * fx.step
		local lift = math_abs(ox) * 0.25 * (i < 3 and 1 or -1)
		slot.whirlA:SetOffset(ox * 0.5, lift)
		slot.whirlB:SetOffset(ox * 0.5, -lift)
		restart(group, 0)
	end
	if not r.swirl then
		local swirl = fxTexture(fx, SWIRL, "ADD", fx.size * 2.2, 0, 0)
		local group = oneShot(fx, swirl)
		group.gate = alphaAnimation(group, 1, 0, 0, GATE)
		rotateAnimation(group, 2, -540, 0.55)
		ease(relativeScale(group, 2, 0.3, 0.55), "IN")
		ease(alphaAnimation(group, 2, 0.9, 0, 0.55), "IN")
		color(swirl, AQUA)
		r.swirl, r.swirlGroup = swirl, group
	end
	fire(r.swirl, r.swirlGroup, 0)
	if fx.tier.rings then bloom(fx, 3, AQUA, fx.size * 0.4, 3.6, 0.25, WHIRL_TIME) end
end

function Rain.sink(fx, next)
	local c = maxColor(fx)
	for i = next + 1, MAX do
		local delay = (i - next - 1) * 0.04
		local group = overlayGroup(fx, i, "sink", c, function(g)
			g.gate = translateAnimation(g, 1, 0, 0, GATE)
			ease(translateAnimation(g, 2, 0, -12, 0.5), "IN")
			ease(alphaAnimation(g, 2, 1, 0, 0.5), "IN")
		end)
		restart(group, delay)
		Rain.bubblesAt(fx, i, delay)
	end
end

STYLES.rain = {
	prepare = Rain.prepareRain,
	settle = function(fx, cp)
		if cp == MAX then Rain.holdRain(fx) end
	end,
	change = function(fx, prev, next)
		if next > prev then
			Rain.rainGain(fx, prev, next)
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		engineBegin(fx, next)
		if kind == "spent" then
			Rain.whirlpool(fx, next)
			exitClock(fx, 0.62, next)
		else
			Rain.sink(fx, next)
			exitClock(fx, 0.65, next)
		end
	end,
}
end
end

local function prepareStar(fx)
	if fx.starTexture then return end
	local star = ownTexture(fx, STAR, "BLEND")
	fx.starTexture = star
	fx.starGroup = newGroup(star, "REPEAT")
	rotateAnimation(fx.starGroup, 1, -360, 3)
end

local function showStar(fx, size, alpha)
	local star = fx.starTexture
	color(star, maxColor(fx))
	place(fx, star, 0, 0, size)
	star:SetAlpha(alpha)
	rotate(star, 0)
	star:Show()
	return star
end

local function spinStar(fx)
	if fx.tier.spin then playGroup(fx, fx.starGroup) end
end

local function merge(fx)
	local size = fx.size
	local c = maxColor(fx)
	for i = 1, MAX do
		local pip = fx.pips[i]
		local ghost = take(fx, pip.texture:GetTexture() or DOT, "BLEND")
		color(ghost, c)
		local x0 = pipX(fx, i)
		pip:SetAlpha(0)
		run(fx, 0, 0.34, function(p)
			local k = smooth(p)
			place(fx, ghost, lerp(x0, 0, k), 0, lerp(size, size * 0.5, k))
		end, function() give(fx, ghost) end)
	end
	later(fx, 0.34, function()
		showStar(fx, 64 * 2.4, 0)
		run(fx, 0, 0.3, function(p)
			place(fx, fx.starTexture, 0, 0, 64 * lerp(2.4, 1, smooth(p)))
			fx.starTexture:SetAlpha(p)
		end, function() spinStar(fx) end)
		expand(fx, RING, 0, 0, 50, 160, 0.5, 0, maxColor(fx))
	end)
end

STYLES.star = {
	prepare = prepareStar,
	settle = function(fx, cp)
		if cp == MAX then
			for i = 1, MAX do fx.pips[i]:SetAlpha(0) end
			showStar(fx, 64, 1)
			spinStar(fx)
		end
	end,
	change = function(fx, prev, next)
		if next > prev then
			if next < MAX then
				gain(fx, prev, next, GAIN_POP)
			else
				merge(fx)
			end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		stopGroups(fx)
		local star = showStar(fx, 64, 1)
		for i = 1, MAX do settlePip(fx, i, next) end
		if kind == "spent" then
			run(fx, 0, 0.3, function(p)
				place(fx, star, 0, 0, 64 * lerp(1, 2.4, p))
				star:SetAlpha(1 - p)
			end)
			flash(fx, WHITE, 0.7, 0.26, 20, 20)
			expand(fx, RING, 0, 0, 60, 300, 0.5, 0, WHITE)
			if fx.tier.extras then expand(fx, RING, 0, 0, 60, 420, 0.65, 0.08, maxColor(fx)) end
			for _ = 1, scaled(fx, 14) do
				local angle = math_random() * TWO_PI
				local distance = 50 + math_random() * 60
				spark(fx, 0, 0, math_cos(angle) * distance, 0.5 + math_random() * 0.3, 6, maxColor(fx), math_sin(angle) * distance)
			end
			finishExit(fx, 0.85, next)
		else
			run(fx, 0, 0.6, function(p)
				local k = p * p
				place(fx, star, 0, -60 * k, 64)
				rotate(star, 2.1 * k)
				star:SetAlpha(1 - k)
			end)
			finishExit(fx, 0.7, next)
		end
	end,
}

local function reelParts(fx)
	if fx.reel then return end
	local layer = fx.layer
	fx.reelBorder = own(fx, layer:CreateTexture(nil, "BACKGROUND"))
	fx.reelBorder:SetTexture(FLAT)
	fx.reelBorder:SetVertexColor(0.79, 0.54, 0.06, 1)
	fx.reelBorder:SetSize(REEL_WIDTH + 4, REEL_HEIGHT + 4)
	fx.reelBack = own(fx, layer:CreateTexture(nil, "ARTWORK"))
	fx.reelBack:SetTexture(FLAT)
	fx.reelBack:SetVertexColor(0.07, 0.05, 0.01, 1)
	fx.reelBack:SetSize(REEL_WIDTH, REEL_HEIGHT)
	fx.reel = own(fx, CreateFrame("Frame", nil, layer))
	fx.reel:SetSize(REEL_WIDTH, REEL_HEIGHT)
	fx.reel:SetClipsChildren(true)
	fx.digits = {}
	for value = 0, MAX do
		local digit = fx.reel:CreateFontString(nil, "OVERLAY")
		digit:SetFont(STANDARD_TEXT_FONT, REEL_FONT_SIZE, "OUTLINE")
		digit:SetText(value)
		fx.digits[value] = digit
	end
	fx.reelBorder:SetPoint("BOTTOM", fx.origin, "TOP", 0, REEL_GAP - 2)
	fx.reelBack:SetPoint("BOTTOM", fx.origin, "TOP", 0, REEL_GAP)
	fx.reel:SetPoint("BOTTOM", fx.origin, "TOP", 0, REEL_GAP)
	fx.reelS = 0
end

local function layoutReel(fx, scroll)
	fx.reelS = scroll
	for value = 0, MAX do
		fx.digits[value]:SetPoint("CENTER", fx.reel, "CENTER", 0, (scroll - value) * REEL_HEIGHT)
	end
end

local function showReel(fx)
	local lit, dim = maxColor(fx), activeColor(fx)
	for value = 0, MAX do
		local c = value == MAX and lit or dim
		fx.digits[value]:SetTextColor(c.r, c.g, c.b, 1)
	end
	fx.reelBorder:SetAlpha(1)
	fx.reelBack:SetAlpha(1)
	fx.reel:SetAlpha(1)
	fx.reelBorder:Show()
	fx.reelBack:Show()
	fx.reel:Show()
end

local function scrollTo(fx, target, duration)
	local from = fx.reelS
	if from == target then return end
	local rising = target > from
	duration = duration or (rising and (0.25 + 0.13 * (target - from)) or 0.25)
	local clock = 0
	loop(fx, "reel", function(elapsed)
		clock = clock + elapsed
		local p = math_min(1, clock / duration)
		local value
		if not rising then
			value = lerp(from, target, 1 - (1 - p) ^ 3)
		elseif p < 0.8 then
			value = lerp(from, target + 0.22, 1 - (1 - p / 0.8) ^ 3)
		elseif p < 0.9 then
			value = lerp(target + 0.22, target - 0.13, (p - 0.8) / 0.1)
		else
			value = lerp(target - 0.13, target, (p - 0.9) / 0.1)
		end
		layoutReel(fx, value)
		if p >= 1 then
			layoutReel(fx, target)
			fx.loops.reel = nil
		end
	end)
end

local function reelFrame(fx, gap, widthScale, heightScale)
	local width, height = REEL_WIDTH * widthScale, REEL_HEIGHT * heightScale
	fx.reelBorder:ClearAllPoints()
	fx.reelBorder:SetPoint("BOTTOM", fx.origin, "TOP", 0, gap - 2)
	fx.reelBorder:SetSize(width + 4, height + 4)
	fx.reelBack:ClearAllPoints()
	fx.reelBack:SetPoint("BOTTOM", fx.origin, "TOP", 0, gap)
	fx.reelBack:SetSize(width, height)
	fx.reel:ClearAllPoints()
	fx.reel:SetPoint("BOTTOM", fx.origin, "TOP", 0, gap)
	fx.reel:SetSize(width, height)
end

local function reelCentre(fx)
	return fx.size / 2 + REEL_GAP + REEL_HEIGHT / 2
end

STYLES.counter = {
	prepare = reelParts,
	settle = function(fx, cp)
		showReel(fx)
		layoutReel(fx, cp)
	end,
	change = function(fx, prev, next)
		showReel(fx)
		scrollTo(fx, next)
		if next > prev then
			if next < MAX then
				gain(fx, prev, next, GAIN_POP)
			else
				for i = 1, MAX do
					pop(fx, i, 0.5 + (i - 1) * 0.04, 0.26, 0.3)
				end
			end
		else
			partialDrop(fx, prev, next)
		end
	end,
	exit = function(fx, next, kind)
		beginExit(fx, next)
		showReel(fx)
		for i = next + 1, MAX do
			pipExit(fx, i, next, 0, 0.001)
		end
		if kind == "spent" then
			run(fx, 0, 0.3, function(p)
				local k = math_sin(p * math_pi)
				reelFrame(fx, REEL_GAP - 8 * k, 1 + 0.12 * k, 1 - 0.15 * k)
			end, function() reelFrame(fx, REEL_GAP, 1, 1) end)
			later(fx, 0.15, function() scrollTo(fx, next, 0.09) end)
			local glow = take(fx, GLOW, "ADD")
			color(glow, maxColor(fx))
			glow:SetAlpha(0)
			local y = reelCentre(fx)
			run(fx, 0, 0.36, function(p)
				place(fx, glow, 0, y, 70)
				glow:SetAlpha(p < 0.3 and p / 0.3 or 1 - (p - 0.3) / 0.7)
			end, function() give(fx, glow) end)
			later(fx, 0.12, function()
				for _ = 1, scaled(fx, 8) do
					spark(fx, 0, y, math_random(-40, 40), 0.5, 5, maxColor(fx), math_random(-10, 30))
				end
			end)
			later(fx, 0.5, function() fx.exiting = false end)
		else
			run(fx, 0, 0.5, function(p)
				fx.reelBorder:SetAlpha(1 - p)
				fx.reelBack:SetAlpha(1 - p)
				fx.reel:SetAlpha(1 - p)
			end, function()
				fx.reelBorder:Hide()
				fx.reelBack:Hide()
				fx.reel:Hide()
				fx.exiting = false
			end)
			scrollTo(fx, next, 0.25)
		end
	end,
}

function Celebration:Create(frame, pips, spacing, colors)
	local layer = CreateFrame("Frame", nil, frame)
	layer:SetAllPoints(frame)
	layer:SetFrameLevel(frame:GetFrameLevel() + 20)
	local fx = {
		frame = frame,
		layer = layer,
		pips = pips,
		origin = pips[3],
		spacing = spacing,
		colors = colors,
		size = pips[1]:GetWidth(),
		step = pips[1]:GetWidth() + spacing,
		style = "classic",
		quality = "normal",
		tier = TIERS.normal,
		anims = {},
		loops = {},
		pool = {},
		live = {},
		groups = {},
		persistent = {},
		engine = {},
		engineGroups = {},
		fxRegions = {},
		pipPaths = {},
		exitMode = "style",
		exiting = false,
	}
	layer.fx = fx
	return fx
end

function Celebration:Relayout(fx, spacing)
	if spacing then fx.spacing = spacing end
	metrics(fx)
end

function Celebration:Restyle(fx)
	wipe(fx.pipPaths)
end

function Celebration:Styles()
	return ORDER
end

function Celebration:Qualities()
	return QUALITIES
end

function Celebration:Normalize(style)
	if STYLES[style] then return style end
	return "classic"
end

function Celebration:NormalizeQuality(quality)
	if TIERS[quality] then return quality end
	return "normal"
end

function Celebration:IsCustom(style)
	return STYLES[style] ~= nil
end

function Celebration:Exits()
	return EXITS
end

function Celebration:NormalizeExit(mode)
	if EXIT_KEYS[mode] then return mode end
	return "style"
end

function Celebration:SetExit(fx, mode)
	fx.exitMode = self:NormalizeExit(mode)
end

function Celebration:Reset(fx)
	wipe(fx.anims)
	wipe(fx.loops)
	fx.layer:SetScript("OnUpdate", nil)
	stopGroups(fx)
	stopEngine(fx)
	releaseLive(fx)
	for i = 1, #fx.persistent do
		fx.persistent[i]:Hide()
	end
	restPips(fx)
	fx.exiting = false
end

function Celebration:Apply(fx, style, cp, quality)
	self:Reset(fx)
	quality = self:NormalizeQuality(quality)
	fx.quality = quality
	fx.tier = TIERS[quality]
	if (style == "lightning" or style == "strike") and not fx.layer.CreateLine then
		style = "shockwave"
	end
	fx.style = style
	metrics(fx)
	local definition = STYLES[style]
	if definition then
		if definition.prepare then definition.prepare(fx) end
		if definition.settle then definition.settle(fx, cp) end
	end
end

function Celebration:Settle(fx, cp)
	self:Reset(fx)
	local definition = STYLES[fx.style]
	if not (definition and definition.settle) then return end
	metrics(fx)
	definition.settle(fx, cp)
end

function Celebration:Change(fx, prev, next, kind)
	local definition = STYLES[fx.style]
	if not definition then return end
	if fx.exiting then self:Reset(fx) end
	if next < prev and prev == MAX and fx.style ~= "none" and fx.exitMode ~= "style" then
		self:Reset(fx)
		engineExit(fx, next, kind or "lost")
		return
	end
	if next < prev and prev == MAX and definition.exit then
		definition.exit(fx, next, kind or "lost")
		return
	end
	if next < prev then self:Reset(fx) end
	definition.change(fx, prev, next, kind)
end

SoundAlerter.CPCelebration = Celebration
