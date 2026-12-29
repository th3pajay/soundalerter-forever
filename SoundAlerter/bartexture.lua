local BarTexture = {}

local MEDIA = "Interface\\AddOns\\SoundAlerter\\Textures\\"
local TICK = 1 / 30
local TILE_ASPECT = 8
local WAVE_INTERVAL = 0.05
local WAVE_COLUMN_PIXELS = { 6, 5, 4 }
local WAVE_LAYER_ALPHA = { 0.35, 0.6, 1 }
local LOW_INTERVAL = 0.06
local PIXEL = "Interface\\Buttons\\WHITE8X8"
local QUALITIES = { low = true, normal = true, high = true }
local BEVEL_LIGHT = { 0.62, 0.86, 1, 0.85 }
local BEVEL_DARK = { 0.17, 0.44, 0.69, 0.85 }
local TIDE_TEXTURE = MEDIA .. "bar_tide_1"
local TIDE_SLICES = { low = 8, normal = 16, high = 32 }
local TIDE_REST_PIXELS, TIDE_REST_MIN, TIDE_REST_MAX = 0.25, 0.0005, 0.02
local TIDE_WALL_PIXELS, TIDE_WALL_LIFT, TIDE_WALL_RIM, TIDE_RIM_PIXELS = 2, 0.45, 0.05, 2
local TIDE_RIPPLE_REST, TIDE_WAVE_SCALE, TIDE_LEAN_SCALE, TIDE_SLOSH_MAX = 0.5, 0.25, 0.9, 0.3
local TIDE_SPLASH, TIDE_SPLASH_WIDTH, TIDE_SPLASH_GAP = 5, 0.15, 0.2
local TIDE_PARAMS = { entry = "all", kickColumns = 0, spring = 18, coupling = 5000, damping = 1.4 }
local TIDE_PUSH_SLOTS, TIDE_MAX_DT = 64, 8 / 60
local TIDE_RUN_SPEED, TIDE_TURN_RATE, TIDE_DIAGONAL = 7, 3.1, 0.7071
local TIDE_JUMP, TIDE_LAND, TIDE_LAND_PER_SECOND, TIDE_LAND_MAX, TIDE_LAND_WIDTH, TIDE_AIR_GRACE = -2, 3, 2, 5, 0.3, 0.15
local TIDE_UPPER_LEFT, TIDE_LOWER_LEFT = UPPER_LEFT_VERTEX or 1, LOWER_LEFT_VERTEX or 2
local TIDE_UPPER_RIGHT, TIDE_LOWER_RIGHT = UPPER_RIGHT_VERTEX or 3, LOWER_RIGHT_VERTEX or 4
local TIDE_MOVE_HOOKS = {
	MoveForwardStart = { "forward", true }, MoveForwardStop = { "forward", false },
	MoveBackwardStart = { "backward", true }, MoveBackwardStop = { "backward", false },
	StrafeLeftStart = { "left", true }, StrafeLeftStop = { "left", false },
	StrafeRightStart = { "right", true }, StrafeRightStop = { "right", false },
	TurnLeftStart = { "turnLeft", true }, TurnLeftStop = { "turnLeft", false },
	TurnRightStart = { "turnRight", true }, TurnRightStop = { "turnRight", false },
}
local tideKeys = { forward = false, backward = false, left = false, right = false, turnLeft = false, turnRight = false }
local tideMotion, tideMotionBusy, tideAirborne, tideAirTime = nil, false, false, 0
local tideCarry, tideSteps, tideStepClock = 0, 0, 0
local tidePushRing, tideScratch = {}, {}
local TIDE_EASE = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local Tide = SA_Tide

local math_ceil, math_floor, math_max, math_min = math.ceil, math.floor, math.max, math.min
local math_sin, math_cos = math.sin, math.cos
local TWO_PI = 2 * math.pi
local CLOCK_WRAP = 6000
local FLICKER_MAX = 0.35
local FLASH_RATIO = 2.37
local FLASH_PHASE = 1.3
local FLASH_FLOOR = 0.82
local FLASH_RISE = 0.12

local Wave = {}
Wave.__index = Wave

local MOMENTUM = 0.88
local RANDOMNESS = 0.4
local POINTS_ACROSS = 28
local BASE_STEP = 3

local WAVE_LAYERS = {
	{ ratio = 2.2, speed = 0.41, amplitude = 0.45 },
	{ ratio = 1.4, speed = 1.0, amplitude = 0.36 },
	{ ratio = 1.0, speed = 1.89, amplitude = 0.30 },
}

Wave.LAYER_COUNT = #WAVE_LAYERS

local function nextHeight(layer)
	local step = layer.step
	local carry = MOMENTUM ^ step
	layer.v = layer.v * carry + (layer.random() - 0.5) * RANDOMNESS * 0.5 * step
	layer.v = layer.v + (0.5 - layer.h) * 0.05 * step
	layer.h = layer.h + layer.v * step
	if layer.h > 1 then
		layer.h = 1
		layer.v = -math.abs(layer.v) * 0.5
	elseif layer.h < 0 then
		layer.h = 0
		layer.v = math.abs(layer.v) * 0.5
	end
	return layer.h
end

local function newWaveLayer(width, spec, random)
	local layer = {
		spacing = width / POINTS_ACROSS * spec.ratio,
		speed = spec.speed,
		amplitude = spec.amplitude,
		step = BASE_STEP * spec.ratio,
		random = random,
		points = {},
		scroll = 0,
		h = random(),
		v = 0,
	}
	local needed = math.ceil(width / layer.spacing) + 5
	for i = 1, needed do
		layer.points[i] = nextHeight(layer)
	end
	return layer
end

local function catmull(p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function pointAt(points, last, n)
	if n < 0 then
		n = 0
	elseif n > last - 1 then
		n = last - 1
	end
	return points[n + 1]
end

function Wave.New(width, random)
	random = random or math.random
	local wave = setmetatable({ width = width, layers = {} }, Wave)
	for i, spec in ipairs(WAVE_LAYERS) do
		wave.layers[i] = newWaveLayer(width, spec, random)
	end
	return wave
end

function Wave:Advance(dt)
	for _, layer in ipairs(self.layers) do
		layer.scroll = layer.scroll + layer.speed * layer.spacing * dt
		while layer.scroll >= layer.spacing do
			layer.scroll = layer.scroll - layer.spacing
			table.insert(layer.points, 1, nextHeight(layer))
			table.remove(layer.points)
		end
	end
end

function Wave:Height(index, x, barHeight)
	local layer = self.layers[index]
	local points = layer.points
	local last = #points
	local position = (x - layer.scroll) / layer.spacing + 1
	local base = math.floor(position)
	local t = position - base

	local normalized = catmull(
		pointAt(points, last, base - 1),
		pointAt(points, last, base),
		pointAt(points, last, base + 1),
		pointAt(points, last, base + 2),
		t
	)
	if normalized < 0 then normalized = 0 elseif normalized > 1 then normalized = 1 end

	local amplitude = layer.amplitude * barHeight
	return barHeight - 2 * amplitude * (1 - normalized)
end

BarTexture.Wave = Wave
BarTexture.STATUSBAR_PATH = "Interface\\TargetingFrame\\UI-StatusBar"

local BACKDROP_ALPHA = 0.8

local FLAT = {
	default = { label = "Default", path = BarTexture.STATUSBAR_PATH, alpha = 1 },
	solid = { label = "Solid", path = "Interface\\Buttons\\WHITE8X8", alpha = 1 },
	transparent = { label = "Transparent", path = MEDIA .. "bar_clear", alpha = 1, clear = true, fillAlpha = 0.28 },
}
local CLEAR_PATH = FLAT.transparent.path

local ANIMATED = {
	waves = {
		label = "Waves",
		wave = true,
	},
	streaks = {
		label = "Streaks",
		layers = {
			{ file = "bar_streaks_1", rate = 0.069, alpha = 0.16 },
			{ file = "bar_streaks_2", rate = 0.194, alpha = 0.28 },
			{ file = "bar_streaks_3", rate = 0.469, alpha = 0.42 },
		},
	},
	motes = {
		label = "Motes",
		layers = {
			{ file = "bar_motes_1", rate = 0.028, alpha = 0.45 },
			{ file = "bar_motes_2", rate = 0.1, alpha = 0.7 },
			{ file = "bar_motes_3", rate = 0.27, alpha = 0.95 },
		},
	},
	liquid = {
		label = "Liquid",
		border = "liquid",
		layers = {
			{ file = "bar_liquid_1", rate = 0.03, alpha = 0.24 },
			{ file = "bar_liquid_2", rate = 0.1, alpha = 0.55 },
			{ file = "bar_liquid_3", rate = 0.02, rise = 0.45, alpha = 0.9 },
		},
	},
	fog = {
		label = "Fog",
		layers = {
			{ file = "bar_fog_1", rate = 0.025, alpha = 0.32 },
			{ file = "bar_fog_2", rate = 0.075, alpha = 0.46 },
			{ file = "bar_fog_3", rate = 0.1875, alpha = 0.6 },
		},
	},
	fire = {
		label = "Fire",
		horizontal = true,
		layers = {
			{ file = "bar_fire_1", rate = 0.045, alpha = 0.55, flicker = { base = 0.1, amp = 0.1, hz = 0.9 } },
			{ file = "bar_fire_2", rate = 0.11, alpha = 0.8, flicker = { base = 0.1, amp = 0.13, hz = 1.7 } },
			{ file = "bar_fire_3", rate = 0.26, alpha = 1, flicker = { base = 0.1, amp = 0.16, hz = 2.9 } },
		},
		high = {
			{ file = "bar_fire_4", rate = 0, alpha = 0.5, pulse = true },
		},
	},
	leaves = {
		label = "Leaves",
		horizontal = true,
		gust = true,
		layers = {
			{ file = "bar_leaves_1", rate = 0.035, alpha = 0.5, blend = "BLEND" },
			{ file = "bar_leaves_2", rate = 0.1, alpha = 0.8, blend = "BLEND" },
			{ file = "bar_leaves_3", rate = 0.24, alpha = 1, blend = "BLEND" },
		},
		high = {
			{ file = "bar_leaves_4", rate = 0.42, alpha = 1, blend = "BLEND" },
		},
	},
	blood = {
		label = "Blood",
		horizontal = true,
		layers = {
			{ file = "bar_blood_1", rate = 0.05, alpha = 1, blend = "BLEND", keep = true, pulse = { hz = 1.15, beat = true } },
			{ file = "bar_blood_2", rate = 0.04, rise = 0.8, alpha = 0.85, blend = "BLEND" },
			{ file = "bar_blood_3", rate = 0.03, rise = 1.25, alpha = 1, blend = "BLEND" },
		},
		high = {
			{ file = "bar_blood_4", rate = 0.06, alpha = 0.85, blend = "BLEND", pulse = { hz = 3.4 } },
		},
	},
	snow = {
		label = "Snow",
		horizontal = true,
		gust = true,
		layers = {
			{ file = "bar_snow_1", rate = 0.02, rise = -0.18, alpha = 1, blend = "BLEND" },
			{ file = "bar_snow_2", rate = 0.04, rise = -0.32, alpha = 1, blend = "BLEND" },
			{ file = "bar_snow_3", rate = 0.07, rise = -0.5, alpha = 1, blend = "BLEND" },
		},
		high = {
			{ file = "bar_snow_4", rate = 0.03, rise = -0.2, alpha = 0.8, blend = "BLEND", pulse = { hz = 2.6 } },
		},
	},
	grass = {
		label = "Long grass",
		horizontal = true,
		gust = true,
		castOnly = true,
		layers = {
			{ file = "bar_grass_1", rate = 0.03, alpha = 0.85, blend = "BLEND" },
			{ file = "bar_grass_2", rate = 0.08, alpha = 0.95, blend = "BLEND" },
			{ file = "bar_grass_3", rate = 0.18, alpha = 1, blend = "BLEND" },
		},
		high = {
			{ file = "bar_grass_4", rate = 0.32, alpha = 1, blend = "BLEND" },
		},
	},
	magma = {
		label = "Magma",
		clear = true,
		layers = {
			{ file = "bar_magma_1", rate = 0.03, alpha = 1, blend = "BLEND" },
		},
	},
	storm = {
		label = "Storm",
		horizontal = true,
		layers = {
			{ file = "bar_storm_1", rate = 0.05, alpha = 1, blend = "BLEND", keep = true },
			{ file = "bar_storm_2", rate = 0.12, rise = -1.6, alpha = 0.8 },
			{ file = "bar_storm_3", rate = 0.015, alpha = 1, pulse = { hz = 0.7, flash = true } },
		},
		high = {
			{ file = "bar_storm_4", rate = 0.03, alpha = 1, pulse = { hz = 1.1, flash = true } },
		},
	},
	tide = {
		label = "Tide",
		tide = true,
		horizontal = true,
		resourceOnly = true,
	},
	gnomes = {
		label = "Dead gnomes",
		horizontal = true,
		castOnly = true,
		layers = {
			{ file = "bar_gnomes_1", rate = 0.025, alpha = 1, blend = "BLEND" },
			{ file = "bar_gnomes_2", rate = 0.07, alpha = 1, blend = "BLEND" },
			{ file = "bar_gnomes_3", rate = 0.16, alpha = 1, blend = "BLEND" },
		},
		high = {
			{ file = "bar_gnomes_4", rate = 0.28, alpha = 1, blend = "BLEND" },
		},
	},
}

local CORNER_RADII = { small = 4, medium = 7, large = 11 }
local CORNER_SIZES = { 11, 7, 4, 2 }
BarTexture.CORNER_RADII = CORNER_RADII

local animatedBars = {}
local driver

local function offered(style, includeCast)
	if includeCast then return not style.resourceOnly end
	return not style.castOnly
end

function BarTexture:Normalize(setting, includeCast)
	if FLAT[setting] then return setting end
	local style = ANIMATED[setting]
	if style and offered(style, includeCast) then return setting end
	return "default"
end

function BarTexture:NormalizeQuality(setting)
	if QUALITIES[setting] then
		return setting
	end
	return "normal"
end

function BarTexture:Values(includeCast)
	local values = {}
	for key, style in pairs(FLAT) do
		values[key] = style.label
	end
	for key, style in pairs(ANIMATED) do
		if offered(style, includeCast) then values[key] = style.label end
	end
	return values
end

local function FitRadius(radius, bar)
	local width, height = bar:GetWidth() or 0, bar:GetHeight() or 0
	local room = math.floor(math.min(width, height) / 2)
	for index = 1, #CORNER_SIZES do
		local size = CORNER_SIZES[index]
		if size <= radius and size + 1 <= room then return size end
	end
	return nil
end

local function SetCornerTexture(mask, radius)
	mask:SetTexture(MEDIA .. "cb_corner_" .. radius, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetTextureSliceMargins(radius + 1, radius + 1, radius + 1, radius + 1)
end

local function MaskOne(corners, mask, texture)
	if corners.masked[texture] then return end
	texture:AddMaskTexture(mask)
	corners.masked[texture] = mask
end

function BarTexture:MaskTexture(bar, texture)
	local corners = bar.corners
	if corners and corners.radius then MaskOne(corners, corners.mask, texture) end
end

function BarTexture:MaskRegions(bar)
	local corners = bar.corners
	if not (corners and corners.radius) then return end
	local regions = { bar:GetRegions() }
	for index = 1, #regions do
		local region = regions[index]
		if region:GetObjectType() == "Texture" then MaskOne(corners, corners.mask, region) end
	end
	local state = bar.textureState
	if state then
		if not corners.clipMask then
			corners.clipMask = state.clip:CreateMaskTexture()
			corners.clipMask:SetAllPoints(bar)
			corners.clipRadius = nil
		end
		if corners.clipRadius ~= corners.radius then
			SetCornerTexture(corners.clipMask, corners.radius)
			corners.clipRadius = corners.radius
		end
		for index = 1, #state.textures do MaskOne(corners, corners.clipMask, state.textures[index]) end
	end
end

function BarTexture:Corners(bar, setting)
	if not bar or not bar.CreateMaskTexture then return nil end
	local wanted = CORNER_RADII[setting]
	local radius = wanted and FitRadius(wanted, bar) or nil
	local corners = bar.corners
	if not radius then
		if corners and corners.radius then
			for texture, mask in pairs(corners.masked) do
				texture:RemoveMaskTexture(mask)
				corners.masked[texture] = nil
			end
			corners.radius = nil
		end
		return nil
	end
	if not corners then
		corners = { masked = {} }
		corners.mask = bar:CreateMaskTexture()
		corners.mask:SetAllPoints(bar)
		bar.corners = corners
	end
	if corners.radius ~= radius then
		SetCornerTexture(corners.mask, radius)
		corners.radius = radius
	end
	self:MaskRegions(bar)
	return radius
end

local function createFrames(bar, state)
	state.clip = CreateFrame("Frame", nil, bar)
	state.clip:SetClipsChildren(true)
	state.clip:SetFrameLevel(bar:GetFrameLevel() + 1)

	state.overlay = CreateFrame("Frame", nil, bar)
	state.overlay:SetAllPoints(bar)
	state.overlay:SetFrameLevel(bar:GetFrameLevel() + 2)
end

local function liftText(bar, state)
	if state.lifted then return end

	state.lifted = {}
	for _, region in ipairs({ bar:GetRegions() }) do
		if region:GetObjectType() == "FontString" then
			region:SetParent(state.overlay)
			state.lifted[#state.lifted + 1] = region
		end
	end
end

local function dropText(bar, state)
	if not state.lifted then return end

	for index = #state.lifted, 1, -1 do
		state.lifted[index]:SetParent(bar)
	end
	state.lifted = nil
end

local function anchorClip(state, fill)
	if state.clipFill == fill then return end

	state.clip:ClearAllPoints()
	state.clip:SetPoint("TOPLEFT", fill, "TOPLEFT")
	state.clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	state.clipFill = fill
end

local function hideLayers(state)
	for _, texture in ipairs(state.textures) do
		texture:Hide()
	end
end

local function hideTide(state)
	if state.tideShown then
		state.tideFrame:Hide()
		state.tideShown = false
	end
end

local function hideColumns(state, fill)
	for layer = 1, #state.columns do
		for _, column in ipairs(state.columns[layer]) do
			column:Hide()
			column.visible = false
		end
	end
	hideTide(state)

	if fill then
		fill:SetAlpha(1)
	end
end

local function effectiveLayers(style, quality)
	local layers = style.layers
	if quality == "high" and style.high then
		local extended = {}
		for index = 1, #layers do
			extended[index] = layers[index]
		end
		for index = 1, #style.high do
			extended[#extended + 1] = style.high[index]
		end
		return extended
	end
	if quality ~= "low" or #layers < 3 then
		return layers
	end

	local reduced, dropped = {}, false
	for index = 1, #layers do
		local layer = layers[index]
		if dropped or layer.keep then
			reduced[#reduced + 1] = layer
		else
			dropped = true
		end
	end
	return reduced
end

local function applyStyle(state, style, fill, quality)
	state.style, state.quality = style, quality
	state.width, state.height, state.reverse, state.vertical = nil, nil, nil, nil

	if style.wave then
		state.layers = nil
		hideLayers(state)
		hideTide(state)
		return
	end

	if style.tide then
		state.layers = nil
		hideLayers(state)
		hideColumns(state, fill)
		state.tide = nil
		return
	end

	hideColumns(state, fill)

	state.layers = effectiveLayers(style, quality)
	for index, layer in ipairs(state.layers) do
		local texture = state.textures[index]
		if not texture then
			texture = state.clip:CreateTexture(nil, "ARTWORK", nil, index)
			texture:SetBlendMode("ADD")
			state.textures[index] = texture
		end
		texture:SetTexture(MEDIA .. layer.file, "REPEAT", layer.rise and "REPEAT" or "CLAMP")
		texture:SetBlendMode(layer.blend or "ADD")
		texture:SetVertexColor(1, 1, 1, layer.alpha)
		texture.flashDark = nil
		texture:Show()
		state.offsets[index] = 0
		state.rises[index] = 0
	end

	for index = #state.layers + 1, #state.textures do
		state.textures[index]:Hide()
	end
end

local function anchorLayers(state, bar, width, height, reverse, vertical)
	local point
	if vertical then
		point = reverse and "TOPLEFT" or "BOTTOMLEFT"
	else
		point = reverse and "TOPRIGHT" or "TOPLEFT"
	end

	for _, texture in ipairs(state.textures) do
		texture:ClearAllPoints()
		texture:SetPoint(point, bar, point)
		texture:SetSize(width, height)
	end
	state.width, state.height, state.reverse, state.vertical = width, height, reverse, vertical
end

local function flickerTop(flicker, clock, index)
	local top = flicker.base
		+ flicker.amp * (0.5 + 0.5 * math_sin(clock * flicker.hz * 3 + index))
		+ flicker.amp * 0.4 * math_sin(clock * flicker.hz * 7.3)
	if top < 0 then return 0 end
	if top > FLICKER_MAX then return FLICKER_MAX end
	return top
end

local function pulseLayer(texture, layer, clock)
	local pulse = layer.pulse
	if pulse == true then
		texture:SetVertexColor(1, 1, 1, layer.alpha + 0.15 * math_sin(5 * clock))
		return
	end
	local phase = clock * pulse.hz * TWO_PI
	local wave = math_sin(phase)
	if pulse.flash then
		wave = wave * math_sin(phase * FLASH_RATIO + FLASH_PHASE)
		if wave <= FLASH_FLOOR then
			if texture.flashDark then return end
			texture.flashDark = true
			texture:SetVertexColor(1, 1, 1, 0)
			return
		end
		texture.flashDark = nil
		local lit = (wave - FLASH_FLOOR) / FLASH_RISE
		if lit > 1 then lit = 1 end
		texture:SetVertexColor(1, 1, 1, layer.alpha * lit)
		return
	end
	if pulse.beat then
		local echo = math_sin(phase - 0.9)
		if echo > wave then wave = echo end
		local shade = 0.89 + 0.11 * wave
		texture:SetVertexColor(shade, shade, shade, layer.alpha)
		return
	end
	local alpha = layer.alpha + 0.3 * wave
	if alpha < 0 then alpha = 0 elseif alpha > 1 then alpha = 1 end
	texture:SetVertexColor(1, 1, 1, alpha)
end

local function updateLayers(bar, state, dt, width, height, vertical, reverse)
	if state.width ~= width or state.height ~= height or state.reverse ~= reverse or state.vertical ~= vertical then
		anchorLayers(state, bar, width, height, reverse, vertical)
	end

	local length, thickness = width, height
	if vertical then
		length, thickness = height, width
	end
	local span = length / (thickness * TILE_ASPECT)

	local clock = (state.clock + dt) % CLOCK_WRAP
	state.clock = clock
	local wind = 1
	if state.style.gust then
		wind = 1 + 0.5 * math_cos(0.4 * clock) + 0.35 * math_cos(1.1 * clock)
	end

	local layers, offsets = state.layers, state.offsets
	for index = 1, #layers do
		local layer = layers[index]
		local offset = (offsets[index] + layer.rate * wind * dt) % 1
		offsets[index] = offset
		local left = reverse and offset or 1 - offset

		local top = 0
		if layer.rise then
			top = (state.rises[index] + layer.rise * dt) % 1
			state.rises[index] = top
		end

		local texture = state.textures[index]
		local bottom = top + 1
		if layer.flicker then
			top = flickerTop(layer.flicker, clock, index)
			bottom = 1
		end
		if layer.pulse then
			pulseLayer(texture, layer, clock)
		end
		if vertical then
			if reverse then
				texture:SetTexCoord(left, top, left + span, top, left, top + 1, left + span, top + 1)
			else
				texture:SetTexCoord(left + span, top, left, top, left + span, top + 1, left, top + 1)
			end
		else
			texture:SetTexCoord(left, left + span, top, bottom)
		end
	end
end

local function ensureBevel(bar, state)
	if state.bevel then return state.bevel end

	local bevel = {}
	for index = 1, 4 do
		local texture = state.overlay:CreateTexture(nil, "OVERLAY", nil, 1)
		texture:SetTexture(PIXEL)
		local color = index <= 2 and BEVEL_LIGHT or BEVEL_DARK
		texture:SetVertexColor(color[1], color[2], color[3], color[4])
		bevel[index] = texture
	end

	bevel[1]:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -1)
	bevel[1]:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -1, -1)
	bevel[1]:SetHeight(1)
	bevel[2]:SetPoint("TOPLEFT", bar, "TOPLEFT", 1, -2)
	bevel[2]:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 1, 2)
	bevel[2]:SetWidth(1)
	bevel[3]:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 1, 1)
	bevel[3]:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -1, 1)
	bevel[3]:SetHeight(1)
	bevel[4]:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -1, -2)
	bevel[4]:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -1, 2)
	bevel[4]:SetWidth(1)

	state.bevel = bevel
	return bevel
end

local function setBevel(bar, state, shown)
	if shown then
		for _, texture in ipairs(ensureBevel(bar, state)) do
			texture:Show()
		end
	elseif state.bevel then
		for _, texture in ipairs(state.bevel) do
			texture:Hide()
		end
	end
end

local function waveColumn(state, layer, index)
	local columns = state.columns[layer]
	local column = columns[index]
	if column then return column end

	column = state.clip:CreateTexture(nil, "ARTWORK", nil, layer)
	column:SetTexture(BarTexture.STATUSBAR_PATH)
	column.x = (index - 1) * WAVE_COLUMN_PIXELS[layer]
	column.anchoredReverse = nil
	column.visible = false
	column:Hide()
	columns[index] = column
	return column
end

local function readFillFraction(bar)
	local value = bar:GetValue()
	local minValue, maxValue = bar:GetMinMaxValues()
	if issecretvalue(value) or issecretvalue(minValue) or issecretvalue(maxValue) then
		return nil
	end
	if maxValue <= minValue then
		return nil
	end

	local fraction = (value - minValue) / (maxValue - minValue)
	if fraction < 0 then return 0 end
	if fraction > 1 then return 1 end
	return fraction
end

local function anchorWaveColumn(bar, column, reverse)
	if column.anchoredReverse == reverse then return end

	column:ClearAllPoints()
	if reverse then
		column:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -column.x, 0)
	else
		column:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", column.x, 0)
	end
	column.anchoredReverse = reverse
end

local function trackColor(bar, state, dt)
	local r, g, b = bar:GetStatusBarColor()
	if issecretvalue(state.r) or issecretvalue(state.g) or issecretvalue(state.b) then
		state.r, state.g, state.b = nil, nil, nil
	end
	if issecretvalue(r) or issecretvalue(g) or issecretvalue(b) then
		local age = (state.secretAge or 1) + dt
		if age >= 1 then
			age = 0
			state.colorVersion = (state.colorVersion or 0) + 1
		end
		state.secretAge = age
		state.r, state.g, state.b = nil, nil, nil
	elseif state.r ~= r or state.g ~= g or state.b ~= b then
		state.r, state.g, state.b = r, g, b
		state.secretAge = nil
		state.colorVersion = (state.colorVersion or 0) + 1
	end
	return r, g, b
end

local function tideStatusBar(parent)
	local statusBar = CreateFrame("StatusBar", nil, parent)
	statusBar:SetStatusBarTexture(TIDE_TEXTURE)
	return statusBar
end

local function showDriver()
	if driver then driver:Show() end
end

local function tideMotionInputs()
	local turn = ((tideKeys.turnRight and 1 or 0) - (tideKeys.turnLeft and 1 or 0)) * TIDE_TURN_RATE
	if not (IsPlayerMoving and IsPlayerMoving()) then return 0, 0, turn end
	local speed = TIDE_RUN_SPEED
	if GetUnitSpeed then
		local current = GetUnitSpeed("player")
		if current and not issecretvalue(current) and current > 0 then speed = current end
	end
	local forward = (tideKeys.forward and 1 or 0) - (tideKeys.backward and 1 or 0)
	local side = (tideKeys.right and 1 or 0) - (tideKeys.left and 1 or 0)
	if forward == 0 and side == 0 then forward = 1 end
	if forward ~= 0 and side ~= 0 then speed = speed * TIDE_DIAGONAL end
	return forward * speed, side * speed, turn
end

local function wakeTideMotion()
	tideMotionBusy = true
	showDriver()
end

local function splashTideBars(position, strength, width)
	for bar in pairs(animatedBars) do
		local state = bar.textureState
		if state.tide and state.style and state.style.tide then
			Tide.Splash(state.tide, position, strength, width)
			state.tideAsleep = nil
		end
	end
	showDriver()
end

local function tideJumped()
	if tideAirborne then return end
	tideAirborne, tideAirTime = true, 0
	splashTideBars(0.5, TIDE_JUMP, 2)
	wakeTideMotion()
end

local function tideTick(dt)
	if not tideMotion then return end
	if dt > TIDE_MAX_DT then dt = TIDE_MAX_DT end
	local fixed = Tide.FIXED_STEP
	local carry = tideCarry + dt
	local steps = math_floor(carry / fixed + 1e-9)
	tideCarry = carry - steps * fixed
	tideSteps = steps
	local ring, clock = tidePushRing, tideStepClock
	if tideMotionBusy or tideAirborne then
		local forward, side, turn = tideMotionInputs()
		local busy = Tide.AdvanceMotion(tideMotion, steps, forward, side, turn)
		local pushes = tideMotion.pushes
		for index = 1, steps do
			ring[(clock + index) % TIDE_PUSH_SLOTS + 1] = pushes[index]
		end
		if tideAirborne then
			tideAirTime = tideAirTime + dt
			if tideAirTime > TIDE_AIR_GRACE and not (IsFalling and IsFalling()) then
				local strength = math_min(TIDE_LAND_MAX, TIDE_LAND + tideAirTime * TIDE_LAND_PER_SECOND)
				tideAirborne = false
				splashTideBars(0, strength, TIDE_LAND_WIDTH)
				splashTideBars(1, strength, TIDE_LAND_WIDTH)
			end
		end
		tideMotionBusy = busy or tideAirborne
	else
		for index = 1, steps do
			ring[(clock + index) % TIDE_PUSH_SLOTS + 1] = 0
		end
	end
	tideStepClock = clock + steps
end

local function installTideMotion()
	if tideMotion then return end
	tideMotion = Tide.NewMotion()
	local sensor = CreateFrame("Frame")
	sensor:RegisterEvent("PLAYER_STARTED_MOVING")
	sensor:RegisterEvent("PLAYER_STOPPED_MOVING")
	sensor:SetScript("OnEvent", wakeTideMotion)
	if not hooksecurefunc then return end
	for name, rule in pairs(TIDE_MOVE_HOOKS) do
		if _G[name] then
			local key, down = rule[1], rule[2]
			hooksecurefunc(name, function()
				tideKeys[key] = down
				wakeTideMotion()
			end)
		end
	end
	if _G.JumpOrAscendStart then hooksecurefunc("JumpOrAscendStart", tideJumped) end
end

local function buildTide(bar, state)
	local frame = CreateFrame("Frame", nil, state.clip)
	frame:SetAllPoints(bar)
	local wide = tideStatusBar(frame)
	wide:SetAllPoints(bar)
	wide:GetStatusBarTexture():SetAlpha(0)
	local follower = CreateFrame("Frame", nil, frame)
	local tall = tideStatusBar(frame)
	tall:SetOrientation("VERTICAL")
	tall:SetAllPoints(follower)
	tall:GetStatusBarTexture():SetAlpha(0)
	local overlay = CreateFrame("Frame", nil, frame)
	overlay:SetAllPoints(bar)
	overlay:SetFrameLevel(tall:GetFrameLevel() + 1)
	local wall = overlay:CreateTexture(nil, "ARTWORK", nil, 3)
	wall:SetTexture(TIDE_TEXTURE)
	wall:SetTexCoord(0, 1, 0, TIDE_WALL_RIM)
	state.tideFrame, state.tideWide, state.tideFollower, state.tideTall = frame, wide, follower, tall
	state.tideOverlay, state.tideWall = overlay, wall
	state.tideSlices, state.tideRims, state.tideEdges = {}, {}, {}
	state.tideShown = true
end

local function syncTide(bar, state)
	local low, high = bar:GetMinMaxValues()
	local value = bar:GetValue()
	local wide, tall = state.tideWide, state.tideTall
	wide:SetMinMaxValues(low, high)
	tall:SetMinMaxValues(low, high)
	wide:SetValue(value)
	tall:SetValue(value)
end

local function tideValue(bar, value)
	local state = bar.textureState
	if not (state and state.tideFrame and state.style and state.style.tide) then return end
	state.tideWide:SetValue(value, TIDE_EASE)
	state.tideTall:SetValue(value, TIDE_EASE)
	state.tidePending = true
	state.tideAsleep = nil
	showDriver()
end

local function tideRange(bar, low, high)
	local state = bar.textureState
	if not (state and state.tideFrame and state.style and state.style.tide) then return end
	state.tideWide:SetMinMaxValues(low, high)
	state.tideTall:SetMinMaxValues(low, high)
end

local function anchorSlice(state, slice, rim, index)
	local fill, follower, width, rimHeight = state.tideTall:GetStatusBarTexture(), state.tideFollower, state.tideSliceWidth, state.tideRimHeight
	slice:ClearAllPoints()
	rim:ClearAllPoints()
	if state.tideReverse then
		slice:SetPoint("TOPLEFT", fill, "TOPLEFT", (index - 1) * width, 0)
		slice:SetPoint("BOTTOMRIGHT", follower, "BOTTOMLEFT", index * width, 0)
		rim:SetPoint("TOPLEFT", fill, "TOPLEFT", (index - 1) * width, 0)
		rim:SetPoint("BOTTOMRIGHT", fill, "TOPLEFT", index * width, -rimHeight)
	else
		slice:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -(index - 1) * width, 0)
		slice:SetPoint("BOTTOMLEFT", follower, "BOTTOMRIGHT", -index * width, 0)
		rim:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -(index - 1) * width, 0)
		rim:SetPoint("BOTTOMLEFT", fill, "TOPRIGHT", -index * width, -rimHeight)
	end
end

local function tideSlice(state, index)
	local slice = state.tideSlices[index]
	if slice then return slice, state.tideRims[index] end
	slice = state.tideOverlay:CreateTexture(nil, "ARTWORK", nil, 1)
	slice:SetTexture(TIDE_TEXTURE)
	local rim = state.tideOverlay:CreateTexture(nil, "ARTWORK", nil, 2)
	rim:SetTexture(TIDE_TEXTURE)
	rim:SetTexCoord(0, 1, 0, TIDE_WALL_RIM)
	state.tideSlices[index], state.tideRims[index] = slice, rim
	anchorSlice(state, slice, rim, index)
	return slice, rim
end

local function layoutTide(bar, state, width, height, reverse, count, ppu)
	local layout = state.tideLayout
	if layout and layout.width == width and layout.height == height and layout.reverse == reverse and layout.count == count and layout.ppu == ppu then return end
	if layout then
		layout.width, layout.height, layout.reverse, layout.count, layout.ppu = width, height, reverse, count, ppu
	else
		state.tideLayout = { width = width, height = height, reverse = reverse, count = count, ppu = ppu }
	end
	state.tideReverse = reverse
	state.tideSliceWidth = width / count
	state.tideRimHeight = TIDE_RIM_PIXELS / ppu
	state.tideReach = height * TIDE_WAVE_SCALE * 2
	state.tideLimit = height * TIDE_SLOSH_MAX
	state.tideLeanUnit = height * TIDE_LEAN_SCALE / count
	state.tidePpu = ppu
	state.tideNearTop, state.tideFarTop = TIDE_UPPER_RIGHT, TIDE_UPPER_LEFT
	state.tideNearBottom, state.tideFarBottom = TIDE_LOWER_RIGHT, TIDE_LOWER_LEFT
	if reverse then
		state.tideNearTop, state.tideFarTop = TIDE_UPPER_LEFT, TIDE_UPPER_RIGHT
		state.tideNearBottom, state.tideFarBottom = TIDE_LOWER_LEFT, TIDE_LOWER_RIGHT
	end

	local wideFill = state.tideWide:GetStatusBarTexture()
	local edge = reverse and "LEFT" or "RIGHT"
	state.tideWide:SetReverseFill(reverse)
	local follower = state.tideFollower
	follower:ClearAllPoints()
	follower:SetPoint("TOP" .. edge, wideFill, "TOP" .. edge, 0, 0)
	follower:SetPoint("BOTTOM" .. edge, wideFill, "BOTTOM" .. edge, 0, 0)
	follower:SetWidth(width)

	local wall = state.tideWall
	wall:ClearAllPoints()
	wall:SetPoint("TOP" .. edge, wideFill, "TOP" .. edge, 0, 0)
	wall:SetPoint("BOTTOM" .. edge, wideFill, "BOTTOM" .. edge, 0, 0)
	wall:SetWidth(TIDE_WALL_PIXELS / ppu)

	local slices, rims = state.tideSlices, state.tideRims
	for index = 1, #slices do
		local slice, rim = slices[index], rims[index]
		if index <= count then
			anchorSlice(state, slice, rim, index)
			slice:Show()
			rim:Show()
		else
			slice:Hide()
			rim:Hide()
		end
	end
	for index = #slices + 1, count do
		tideSlice(state, index)
	end
	local edges = state.tideEdges
	for index = 0, #edges do
		edges[index] = nil
	end
	state.tideColorVersion = nil
end

local function tideColors(state, r, g, b, count)
	if issecretvalue(r) or issecretvalue(g) or issecretvalue(b) then
		state.tideWall:SetVertexColor(r, g, b, 1)
	else
		state.tideWall:SetVertexColor(r + (1 - r) * TIDE_WALL_LIFT, g + (1 - g) * TIDE_WALL_LIFT, b + (1 - b) * TIDE_WALL_LIFT, 1)
	end
	local slices, rims = state.tideSlices, state.tideRims
	for index = 1, count do
		slices[index]:SetVertexColor(r, g, b, 1)
		rims[index]:SetVertexColor(r, g, b, 1)
	end
end

local function updateTide(bar, state, dt, width, height, fill)
	fill:SetAlpha(0)
	if not state.tideShown then
		state.tideFrame:Show()
		state.tideShown = true
	end
	local ppu = SoundAlerter.BarUtils:PixelsPerUnit(bar)
	local count = TIDE_SLICES[state.quality] or TIDE_SLICES.normal
	layoutTide(bar, state, width, height, bar:GetReverseFill() and true or false, count, ppu)

	local body = state.tide
	if not body then
		body = Tide.New(count + 1, TIDE_RIPPLE_REST, TIDE_PARAMS)
		state.tide = body
	elseif body.n ~= count + 1 then
		Tide.Resize(body, count + 1, TIDE_RIPPLE_REST)
	end
	local reach = state.tideReach
	local pixels = math_max(1, reach * 0.5 * ppu)
	if state.tideRestPixels ~= pixels or state.tideRestBody ~= body then
		state.tideRestPixels, state.tideRestBody = pixels, body
		Tide.Configure(body, { rest = math_min(TIDE_REST_MAX, math_max(TIDE_REST_MIN, TIDE_REST_PIXELS / pixels)) })
	end

	local clock = (state.tideClock or 0) + dt
	state.tideClock = clock
	if state.tidePending and clock - (state.tideSplashAt or -TIDE_SPLASH_GAP) >= TIDE_SPLASH_GAP then
		state.tidePending = nil
		state.tideSplashAt = clock
		Tide.Splash(body, 0, TIDE_SPLASH, TIDE_SPLASH_WIDTH)
	end

	local now = tideStepClock
	local from = state.tideStepAt or (now - tideSteps)
	if dt <= 0 then from = now end
	local steps = now - from
	if steps > TIDE_PUSH_SLOTS then
		steps = TIDE_PUSH_SLOTS
		from = now - steps
	end
	local pushes = tideScratch
	local ring = tidePushRing
	for index = 1, steps do
		pushes[index] = ring[(from + index) % TIDE_PUSH_SLOTS + 1] or 0
	end
	local moving = Tide.Advance(body, steps, pushes)
	local lean = tideMotion and tideMotion.lean or 0
	local asleep = not moving and not state.tidePending and not tideMotionBusy and lean == 0
	state.tideAsleep = asleep
	if asleep then state.tideStepAt = nil else state.tideStepAt = now end

	local r, g, b = trackColor(bar, state, dt)
	local colorVersion = state.colorVersion
	if state.tideColorVersion ~= colorVersion then
		tideColors(state, r, g, b, count)
		state.tideColorVersion = colorVersion
	end

	local edges, heights = state.tideEdges, body.h
	local limit, tilt = state.tideLimit, -lean * state.tideLeanUnit
	local slices, rims = state.tideSlices, state.tideRims
	local nearTop, farTop, nearBottom, farBottom = state.tideNearTop, state.tideFarTop, state.tideNearBottom, state.tideFarBottom
	local previous, previousChanged
	for index = 0, count do
		local shift = tilt * index + (heights[index + 1] - TIDE_RIPPLE_REST) * reach
		if shift > limit then shift = limit elseif shift < -limit then shift = -limit end
		shift = math_floor(shift * ppu + 0.5) / ppu
		local changed = edges[index] ~= shift
		if changed then edges[index] = shift end
		if index > 0 and (changed or previousChanged) then
			local slice, rim = slices[index], rims[index]
			slice:SetVertexOffset(nearTop, 0, previous)
			slice:SetVertexOffset(farTop, 0, shift)
			rim:SetVertexOffset(nearTop, 0, previous)
			rim:SetVertexOffset(farTop, 0, shift)
			rim:SetVertexOffset(nearBottom, 0, previous)
			rim:SetVertexOffset(farBottom, 0, shift)
		end
		previous, previousChanged = shift, changed
	end
end

local function updateWaves(bar, state, dt, width, height, fill)
	fill:SetAlpha(0)

	if not state.wave or state.wave.width ~= width then
		state.wave = Wave.New(width)
	end
	local wave = state.wave
	wave:Advance(dt)

	local fraction = readFillFraction(bar)
	local fillWidth = fraction and fraction * width or nil

	local reverse = bar:GetReverseFill() and true or false
	local ppu = SoundAlerter.BarUtils:PixelsPerUnit(bar)
	local minTop = 1 / ppu
	local r, g, b = trackColor(bar, state, dt)

	for layer = 1, Wave.LAYER_COUNT do
		local spacing = WAVE_COLUMN_PIXELS[layer]
		local count = math_ceil(width / spacing)
		local columns = state.columns[layer]
		local layerAlpha = WAVE_LAYER_ALPHA[layer]
		local limit = fillWidth or width

		for index = 1, count do
			local column = columns[index] or waveColumn(state, layer, index)
			local x = column.x
			local columnWidth = math_min(spacing, limit - x)
			local top = columnWidth > 0 and wave:Height(layer, x + columnWidth / 2, height) or 0
			top = math_floor(top * ppu + 0.5) / ppu

			if columnWidth <= 0 or top < minTop then
				if column.visible then
					column:Hide()
					column.visible = false
				end
			else
				anchorWaveColumn(bar, column, reverse)
				if column.colorVersion ~= state.colorVersion then
					column:SetVertexColor(r, g, b, layerAlpha)
					column.colorVersion = state.colorVersion
				end
				if column.shownWidth ~= columnWidth then
					column:SetWidth(columnWidth)
					column.shownWidth = columnWidth
				end
				if column.shownHeight ~= top then
					column:SetHeight(top)
					column:SetTexCoord(0, 1, 1 - top / height, 1)
					column.shownHeight = top
				end
				if not column.visible then
					column:Show()
					column.visible = true
				end
			end
		end

		for index = count + 1, #columns do
			if columns[index].visible then
				columns[index]:Hide()
				columns[index].visible = false
			end
		end
	end
end

function BarTexture:Update(bar, dt)
	local state = bar.textureState
	if state.tideAsleep and not tideMotionBusy and state.style and state.style.tide then return end
	if state.style and state.style.wave then
		local accumulated = (state.accumulated or 0) + dt
		if accumulated < WAVE_INTERVAL then
			state.accumulated = accumulated
			return
		end
		dt = accumulated
		state.accumulated = 0
	end

	local geometry = state.geometry
	if not geometry.fresh then
		geometry.width, geometry.height = bar:GetSize()
		geometry.fill = bar:GetStatusBarTexture()
		geometry.orientation = bar:GetOrientation()
		geometry.reverse = bar:GetReverseFill() and true or false
		geometry.fresh = state.geometryHooked
	end
	local width, height, fill, orientation = geometry.width, geometry.height, geometry.fill, geometry.orientation
	local vertical = orientation == "VERTICAL"
	if (orientation ~= "HORIZONTAL" and not vertical) or width <= 0 or height <= 0 or (vertical and (state.style.wave or state.style.horizontal)) then
		state.clip:Hide()
		state.clipShown = nil
		hideColumns(state, fill)
		return
	end

	if not state.clipShown then
		state.clip:Show()
		state.clipShown = true
	end

	if state.style.tide then
		anchorClip(state, bar)
		updateTide(bar, state, dt, width, height, fill)
		return
	end

	anchorClip(state, fill)

	if state.style.wave then
		updateWaves(bar, state, dt, width, height, fill)
	else
		updateLayers(bar, state, dt, width, height, vertical, geometry.reverse)
	end
end

local function ensureDriver()
	if driver then return driver end

	driver = CreateFrame("Frame")
	driver.elapsed = 0
	driver:SetScript("OnUpdate", function(self, elapsed)
		if next(animatedBars) == nil then
			self.elapsed = 0
			self:Hide()
			return
		end

		self.elapsed = self.elapsed + elapsed
		if self.elapsed < TICK then return end

		local dt = self.elapsed
		self.elapsed = 0
		tideTick(dt)
		local awake = tideMotionBusy or tideAirborne
		for bar in pairs(animatedBars) do
			local state = bar.textureState
			local tide = state.style and state.style.tide
			if tide and state.tideAsleep and not tideMotionBusy then
				state.pending = 0
			elseif tide and not bar:IsVisible() then
				state.tideAsleep, state.tideStepAt, state.pending = true, nil, 0
			elseif tide or bar:IsVisible() then
				awake = true
				local step = dt
				if state.quality == "low" then
					step = (state.pending or 0) + dt
					if step < LOW_INTERVAL then
						state.pending = step
						step = nil
					else
						state.pending = 0
					end
				end
				if step then
					BarTexture:Update(bar, step)
				end
			elseif not state.geometryHooked then
				awake = true
			end
		end
		if not awake then self:Hide() end
	end)
	return driver
end

function BarTexture:TideBody(bar)
	local state = bar.textureState
	if not (state and state.tide and state.style and state.style.tide) then return nil end
	state.tideAsleep = nil
	showDriver()
	return state.tide
end

local GEOMETRY_SETTERS = { "SetOrientation", "SetReverseFill", "SetStatusBarTexture" }

local function staleGeometry(bar)
	local state = bar.textureState
	if state then state.geometry.fresh = nil end
end

local function watchGeometry(bar, state)
	if not (bar.HookScript and hooksecurefunc) then return end
	bar:HookScript("OnSizeChanged", staleGeometry)
	bar:HookScript("OnShow", showDriver)
	for index = 1, #GEOMETRY_SETTERS do
		local method = GEOMETRY_SETTERS[index]
		if bar[method] then hooksecurefunc(bar, method, staleGeometry) end
	end
	state.geometryHooked = true
end

function BarTexture:SetAnimation(bar, style, quality)
	if style then
		quality = self:NormalizeQuality(quality)
		local state = bar.textureState
		if not state then
			state = { textures = {}, offsets = {}, rises = {}, columns = { {}, {}, {} }, tideColumns = {}, clock = 0, geometry = {} }
			bar.textureState = state
			createFrames(bar, state)
			watchGeometry(bar, state)
		end
		liftText(bar, state)
		if state.style ~= style or state.quality ~= quality then
			applyStyle(state, style, bar:GetStatusBarTexture(), quality)
		end
		setBevel(bar, state, style.border == "liquid")
		if style.tide then
			if not state.tideFrame then buildTide(bar, state) end
			installTideMotion()
			if not state.tideHooked and hooksecurefunc then
				hooksecurefunc(bar, "SetValue", tideValue)
				hooksecurefunc(bar, "SetMinMaxValues", tideRange)
				state.tideHooked = true
			end
			syncTide(bar, state)
		end
		state.tideAsleep = nil
		animatedBars[bar] = true
		self:Update(bar, style.wave and WAVE_INTERVAL or 0)
		ensureDriver():Show()
		return
	end

	if animatedBars[bar] then
		local state = bar.textureState
		animatedBars[bar] = nil
		state.clip:Hide()
		state.clipShown = nil
		state.style, state.quality = nil, nil
		hideColumns(state, bar:GetStatusBarTexture())
		setBevel(bar, state, false)
		dropText(bar, state)
	end
end

local function tintedFill(bar, r, g, b, a)
	bar:rawSetStatusBarColor(r, g, b, a)
	local ghost = bar.ghostFill
	if ghost then ghost:SetVertexColor(r, g, b, (a or 1) * (bar.fillAlpha or 1)) end
end

function BarTexture:Apply(bar, setting, quality)
	if not bar then return end

	if not (FLAT[setting] or ANIMATED[setting]) then setting = "default" end
	local flat = FLAT[setting]
	local style = flat or ANIMATED[setting]
	local clearStyle = style.clear and style or nil
	local path = (flat and flat.path) or (clearStyle and CLEAR_PATH) or self.STATUSBAR_PATH

	bar:SetStatusBarTexture(path)
	bar:GetStatusBarTexture():SetHorizTile(false)
	if bar.bg then
		bar.bg:SetTexture(path)
	end
	bar:SetAlpha(flat and flat.alpha or 1)

	local fill = bar:GetStatusBarTexture()
	local clear = clearStyle ~= nil
	if bar.clearApplied and not clear then
		bar.clearApplied = nil
		bar.fillAlpha = nil
		bar.SetStatusBarColor = bar.rawSetStatusBarColor
		if bar.ghostFill then bar.ghostFill:Hide() end
		fill:SetAlpha(1)
		if bar.bg then bar.bg:Show() end
		if bar.SetBackdropColor then bar:SetBackdropColor(0, 0, 0, BACKDROP_ALPHA) end
	end

	self:SetAnimation(bar, ANIMATED[setting], quality)

	if clear then
		bar.clearApplied = true
		bar.fillAlpha = clearStyle.fillAlpha
		if not bar.rawSetStatusBarColor then
			bar.rawSetStatusBarColor = bar.SetStatusBarColor
		end
		bar.SetStatusBarColor = tintedFill
		local ghost = bar.ghostFill
		if clearStyle.fillAlpha then
			if not ghost then
				ghost = bar:CreateTexture(nil, "ARTWORK")
				ghost:SetTexture("Interface\\Buttons\\WHITE8X8")
				bar.ghostFill = ghost
			end
			ghost:ClearAllPoints()
			ghost:SetAllPoints(fill)
			ghost:Show()
		elseif ghost then
			ghost:Hide()
		end
		local r, g, b = bar:GetStatusBarColor()
		bar:SetStatusBarColor(r, g, b, 1)
		if bar.bg then bar.bg:Hide() end
		if bar.SetBackdropColor then bar:SetBackdropColor(0, 0, 0, 0) end
	end
end

SoundAlerter.BarTexture = BarTexture
