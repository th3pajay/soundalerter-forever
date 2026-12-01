local Tide = {}

local REFERENCE_COLUMNS = 70
local WET = 0.01
local FIXED_STEP = 1 / 120
local PUSH_SCALE = FIXED_STEP * 60
local CHECK_EVERY = 4
local MAX_DT = 8 / 60
local STABLE = 1.5
local SPLASH_WIDTH = 0.06
local SPEED_REST = 10
local PILE_COLUMNS = 8
local WALL_REST, WALL_SPEED_REST = 0.01, 0.05
local EDGE_1, EDGE_2, EDGE_3 = 1, 0.55, 0.25

local math_abs, math_ceil, math_cos, math_exp, math_floor = math.abs, math.ceil, math.cos, math.exp, math.floor
local math_max, math_min, math_pi, math_sqrt = math.max, math.min, math.pi, math.sqrt

local PRESETS = {
	calm = { spring = 70, coupling = 120, damping = 11 },
	lively = { spring = 70, coupling = 260, damping = 6 },
	stormy = { spring = 60, coupling = 380, damping = 3 },
}

local DEFAULTS = {
	spring = 60,
	coupling = 380,
	damping = 3,
	sweep = 0.31,
	entry = "right",
	kickGain = 4.5,
	kickMax = 1.05,
	kickColumns = 4,
	ceilingBounce = 0.3,
	floorBounce = 0,
	rest = 0.002,
	wall = "none",
	wallSpring = 300,
	wallDamping = 13,
	wallGlide = 11,
	push = 28,
	pile = 0.5,
	fillIn = 0.35,
	sag = 0.5,
	level = "value",
	fullLevel = 0.78,
}

local ENTRIES = { right = true, left = true, centre = true, all = true }
local WALLS = { none = true, glide = true, spring = true, snap = true }
local LEVELS = { value = true, full = true }

Tide.PRESETS = PRESETS
Tide.FIXED_STEP = FIXED_STEP
Tide.DEFAULTS = DEFAULTS

local function wetCount(position, count)
	local wet = math_ceil(position - 1e-6)
	if wet < 0 then return 0 end
	if wet > count then return count end
	return wet
end

local function apply(body, params)
	local preset = params and params.preset and PRESETS[params.preset]
	for key, default in pairs(DEFAULTS) do
		local value = params and params[key]
		if value == nil and preset then value = preset[key] end
		if value == nil then value = body[key] end
		if value == nil then value = default end
		body[key] = value
	end
	if not ENTRIES[body.entry] then body.entry = DEFAULTS.entry end
	if not WALLS[body.wall] then body.wall = DEFAULTS.wall end
	if not LEVELS[body.level] then body.level = DEFAULTS.level end

	local count = body.n
	body.wave = body.coupling * (count / REFERENCE_COLUMNS) ^ 2
	body.inner = math_ceil(FIXED_STEP / math_min(FIXED_STEP, STABLE / math_sqrt(body.spring + 4 * body.wave)) - 1e-9)

	local wait, sweep, entry = body.wait, body.sweep, body.entry
	local longest = 0
	for index = 1, count do
		local share = 0
		if entry == "right" then
			share = (count - index) / count
		elseif entry == "left" then
			share = (index - 1) / count
		elseif entry == "centre" then
			share = math_abs(2 * index - count - 1) / count
		end
		local delay = share * sweep
		wait[index] = delay
		if delay > longest then longest = delay end
	end
	body.sweepEnd = longest
end

local function surface(body)
	local fraction = body.fraction
	if body.level == "full" then
		if fraction > 0 then return body.fullLevel end
		return 0
	end
	return fraction
end

local function shape(body)
	local count, goal = body.n, body.goal
	local level = surface(body)
	local lean = body.tilt * math_min(level, 1 - level)
	for index = 1, count do
		goal[index] = level + lean * (2 * index - count - 1) / count
	end
end

local function placeWall(body)
	local count = body.n
	if body.wall == "none" then
		body.xt = count
	else
		body.xt = body.fraction * count
	end
	body.xw, body.vw, body.snap = body.xt, 0, 0
	body.m = wetCount(body.xw, count)
	body.wallMoving = false
end

local function release(body)
	local t, goal, wait, clock, sweeping = body.t, body.goal, body.wait, body.clock, body.sweeping
	for index = 1, body.n do
		if not sweeping or clock >= wait[index] then t[index] = goal[index] end
	end
	if sweeping and clock >= body.sweepEnd then body.sweeping = false end
end

local function settleAll(body)
	local h, v, t, goal, wet = body.h, body.v, body.t, body.goal, body.m
	for index = 1, body.n do
		local level = goal[index]
		t[index], v[index] = level, 0
		if index <= wet then h[index] = level else h[index] = 0 end
	end
	body.sweeping, body.clock, body.energy = false, 0, 0
	body.first, body.last = body.n + 1, 0
end

local function wake(body, from, to)
	if from < body.first then body.first = from end
	if to > body.last then body.last = to end
end

local function kickRange(body)
	local count, columns, entry = body.n, body.kickColumns, body.entry
	if columns <= 0 then return 1, 0 end
	if entry == "right" then return math_max(1, count - columns + 1), count end
	if entry == "left" then return 1, math_min(count, columns) end
	if entry == "centre" then
		local from = math_max(1, math_floor((count + 1 - columns) / 2 + 0.5))
		return from, math_min(count, from + columns - 1)
	end
	return 1, count
end

local function pileWidth(edge, crossed)
	return math_min(edge, math_max(PILE_COLUMNS, 2 * crossed))
end

local function spread(h, edge, amount, crossed)
	local width = pileWidth(edge, crossed)
	if width <= 0 or amount == 0 then return end
	local share = amount / (width * (width + 1) / 2)
	for offset = 0, width - 1 do
		local index = edge - offset
		local height = h[index] + share * (width - offset)
		if height < 0 then height = 0 elseif height > 1 then height = 1 end
		h[index] = height
	end
end

local function transfer(body, from, to)
	local h, v, goal = body.h, body.v, body.goal
	local volume = 0
	if to < from then
		for index = to + 1, from do
			volume = volume + h[index]
			h[index], v[index] = 0, 0
		end
		spread(h, to, volume * body.pile, from - to)
	else
		local fill = body.fillIn
		for index = from + 1, to do
			local height = goal[index] * fill
			h[index], v[index] = height, 0
			volume = volume + height
		end
		spread(h, from, -volume * body.pile * body.sag, to - from)
	end
end

function Tide.New(count, fraction, params)
	local body = { n = count, h = {}, v = {}, t = {}, goal = {}, wait = {}, fraction = fraction, tilt = 0 }
	apply(body, params)
	placeWall(body)
	shape(body)
	settleAll(body)
	return body
end

function Tide.Resize(body, count, fraction)
	local h, v, t, goal, wait = body.h, body.v, body.t, body.goal, body.wait
	for index = count + 1, body.n do
		h[index], v[index], t[index], goal[index], wait[index] = nil, nil, nil, nil, nil
	end
	body.n, body.fraction = count, fraction
	apply(body)
	placeWall(body)
	shape(body)
	settleAll(body)
end

function Tide.Configure(body, params)
	local wall, level = body.wall, body.level
	apply(body, params)
	if body.wall ~= wall or body.level ~= level then
		placeWall(body)
		shape(body)
		settleAll(body)
	end
end

function Tide.Target(body, fraction)
	local old = body.fraction
	if fraction == old then return end
	body.fraction = fraction
	shape(body)
	if body.wall ~= "none" then
		body.xt = fraction * body.n
		if body.wall == "snap" then body.snap = body.snap + body.xt - body.xw end
		body.sweeping = false
		release(body)
		body.wallMoving = true
		wake(body, 1, body.n)
		return
	end
	body.clock, body.sweeping = 0, true
	release(body)
	local change = fraction - old
	local kick = math_min(body.kickMax, math_abs(change) * body.kickGain)
	if change < 0 then kick = -kick end
	local v = body.v
	local from, to = kickRange(body)
	for index = from, to do
		v[index] = v[index] + kick
	end
	wake(body, 1, body.n)
end

function Tide.Tilt(body, amount)
	amount = math_max(-1, math_min(1, amount))
	if amount == body.tilt then return end
	body.tilt = amount
	shape(body)
	release(body)
	wake(body, 1, body.n)
end

function Tide.Splash(body, position, strength, width)
	local count = body.n
	local half = math_max(1, (width or SPLASH_WIDTH) * count / 2)
	local centre = math_max(0, math_min(1, position)) * (count - 1) + 1
	local from, to = math_max(1, math_floor(centre - half)), math_min(body.m, math_ceil(centre + half))
	local h, v = body.h, body.v
	local touched = false
	for index = from, to do
		if h[index] > WET then
			local distance = (index - centre) / half
			if distance > -1 and distance < 1 then
				v[index] = v[index] + strength * 0.5 * (1 + math_cos(distance * math_pi))
				touched = true
			end
		end
	end
	if touched then wake(body, from, to) end
end

function Tide.Slosh(body, strength)
	local count, h, v = body.n, body.h, body.v
	local touched = false
	for index = 1, body.m do
		if h[index] > WET then
			v[index] = v[index] + strength * (2 * index - count - 1) / count
			touched = true
		end
	end
	if touched then wake(body, 1, body.m) end
end

function Tide.Calm(body)
	body.xw, body.vw, body.snap, body.wallMoving = body.xt, 0, 0, false
	body.m = wetCount(body.xw, body.n)
	settleAll(body)
end

local function settleCheck(body, wet)
	local h, v, t, goal = body.h, body.v, body.t, body.goal
	local rest = body.rest
	local still = rest * SPEED_REST
	local energy = 0
	local first, last = body.n + 1, 0
	for index = 1, wet do
		local speed = math_abs(v[index])
		if t[index] ~= goal[index] or speed > still or math_abs(t[index] - h[index]) > rest then
			if index < first then first = index end
			last = index
			if speed > energy then energy = speed end
		end
	end
	for index = 1, math_min(wet, first - 1) do
		h[index], v[index] = t[index], 0
	end
	for index = last + 1, wet do
		h[index], v[index] = t[index], 0
	end
	body.first, body.last, body.energy = first, last, energy
	return last >= first
end

local function advance(body, steps, pushes)
	local inner = body.inner
	local step = FIXED_STEP / inner

	local count = body.n
	local h, v, t, goal, wait = body.h, body.v, body.t, body.goal, body.wait
	local spring, wave, damping = body.spring, body.wave, body.damping
	local ceiling, floor = -body.ceilingBounce, -body.floorBounce
	local sweeping, clock, sweepEnd = body.sweeping, body.clock, body.sweepEnd
	local brim = 1 - body.rest

	local mode = body.wall
	local walled = mode ~= "none"
	local xw, vw, xt, snap, wet = body.xw, body.vw, body.xt, body.snap, body.m
	local wallSpring, wallDamping, glide = body.wallSpring, body.wallDamping, body.wallGlide
	local pushGain = body.push / count
	local wallMoving = body.wallMoving
	local awake = not (body.last < body.first and not wallMoving)
	local stepped = body.stepped or 0

	for outer = 1, steps do
		local push = pushes and pushes[outer] * PUSH_SCALE or 0
		if not awake and push ~= 0 then
			awake = true
			body.first, body.last = 1, count
		end
		if awake then
			if push ~= 0 and wet > 0 then
				if h[1] > WET then v[1] = v[1] + push end
				if h[wet] > WET then v[wet] = v[wet] - push end
			end
			for _ = 1, inner do
				if walled then
					local speed = 0
					if mode == "snap" then
						if snap ~= 0 then
							speed = snap / step
							snap = 0
						end
						xw, vw = xt, 0
					elseif mode == "glide" then
						local offset = xw - xt
						local carry = (vw + glide * offset) * step
						local fade = math_exp(-glide * step)
						vw = (vw - glide * carry) * fade
						xw = xt + (offset + carry) * fade
						speed = vw
					else
						vw = vw + (wallSpring * (xt - xw) - wallDamping * vw) * step
						xw = xw + vw * step
						speed = vw
					end
					if xw < 0 then
						xw, vw = 0, 0
					elseif xw > count then
						xw = count
						if vw > 0 then vw = -0.3 * vw end
					end
					local reached = wetCount(xw, count)
					if reached ~= wet then
						transfer(body, wet, reached)
						wet = reached
					end
					if speed ~= 0 and wet > 0 then
						local shove = -pushGain * speed * step
						if h[wet] > WET then v[wet] = v[wet] + shove * EDGE_1 end
						if wet > 1 and h[wet - 1] > WET then v[wet - 1] = v[wet - 1] + shove * EDGE_2 end
						if wet > 2 and h[wet - 2] > WET then v[wet - 2] = v[wet - 2] + shove * EDGE_3 end
					end
				end
				if sweeping then
					clock = clock + step
					for index = 1, count do
						if t[index] ~= goal[index] and clock >= wait[index] then t[index] = goal[index] end
					end
					if clock >= sweepEnd then sweeping = false end
				end
				local left = 0
				for index = 1, wet do
					local height = h[index]
					local speed = v[index]
					local accel = spring * (t[index] - height) - damping * speed
					if height > WET then
						local own = goal[index]
						if index > 1 and left > WET then accel = accel + wave * (left - height - goal[index - 1] + own) end
						if index < wet then
							local right = h[index + 1]
							if right > WET then accel = accel + wave * (right - height - goal[index + 1] + own) end
						end
					end
					speed = speed + accel * step
					local raised = height + speed * step
					if raised < 0 then
						raised = 0
						speed = speed * floor
					elseif raised > 1 then
						raised = 1
						if goal[index] >= brim then speed = 0 else speed = speed * ceiling end
					end
					v[index] = speed
					left = height
					h[index] = raised
				end
			end
			stepped = stepped + 1
			if stepped % CHECK_EVERY == 0 then
				wallMoving = false
				if walled then
					wallMoving = snap ~= 0 or math_abs(xw - xt) > WALL_REST or math_abs(vw) > WALL_SPEED_REST
					if not wallMoving then
						xw, vw = xt, 0
						local reached = wetCount(xw, count)
						if reached ~= wet then
							transfer(body, wet, reached)
							wet = reached
							wallMoving = true
						end
					end
				end
				local columns = settleCheck(body, wet)
				awake = wallMoving or columns or sweeping
			end
		end
	end

	body.stepped = stepped
	body.sweeping, body.clock = sweeping, clock
	body.xw, body.vw, body.snap, body.m, body.wallMoving = xw, vw, snap, wet, wallMoving
	if not awake then body.first, body.last = count + 1, 0 end
	return awake
end

local function asleep(body)
	return body.last < body.first and not body.wallMoving
end

function Tide.Step(body, dt)
	if asleep(body) then
		body.carry = 0
		return false
	end
	if dt <= 0 then return true end
	if dt > MAX_DT then dt = MAX_DT end
	local carry = (body.carry or 0) + dt
	local steps = math_floor(carry / FIXED_STEP + 1e-9)
	body.carry = carry - steps * FIXED_STEP
	if steps == 0 then return true end
	return advance(body, steps)
end

function Tide.Advance(body, steps, pushes)
	if pushes then
		local pushed = false
		for index = 1, steps do
			if pushes[index] ~= 0 then
				pushed = true
				break
			end
		end
		if not pushed then pushes = nil end
	end
	if asleep(body) and not pushes then return false end
	if steps <= 0 then return not asleep(body) end
	return advance(body, steps, pushes)
end

local MOTION_FILTER, MOTION_TURN_FILTER = 2 * math_pi * 1.3, 2 * math_pi * 2.0
local LEAN_FREQUENCY, LEAN_DAMPING, LEAN_LIMIT = 2 * math_pi * 1.5, 0.144, 0.45
local SHOVE_FORWARD, SHOVE_SIDE, SHOVE_GAIN, LEAN_DRIVE = 0.010, 0.008, 1.1, 0.12
local WAVE_FORWARD, WAVE_SIDE, WAVE_TURN = 0.0048, 0.0036, 0.018
local MOTION_REST, MOTION_SPEED_REST = 0.02, 0.02

Tide.MOTION_LEAN_LIMIT = LEAN_LIMIT

function Tide.NewMotion()
	return { forward = 0, forwardSpeed = 0, side = 0, sideSpeed = 0, turn = 0, turnSpeed = 0, forwardPush = 0, sidePush = 0, turnPush = 0, lean = 0, leanSpeed = 0, carry = 0, count = 0, pushes = {}, stepped = 0, busy = false }
end

local function follow(value, speed, input, frequency, dt)
	local accel = frequency * frequency * (input - value) - 2 * frequency * speed
	speed = speed + accel * dt
	return value + speed * dt, speed, accel
end

local function motionStep(motion, forward, side, turn, dt)
	motion.forward, motion.forwardSpeed, motion.forwardPush = follow(motion.forward, motion.forwardSpeed, forward, MOTION_FILTER, dt)
	motion.side, motion.sideSpeed, motion.sidePush = follow(motion.side, motion.sideSpeed, side, MOTION_FILTER, dt)
	motion.turn, motion.turnSpeed, motion.turnPush = follow(motion.turn, motion.turnSpeed, turn, MOTION_TURN_FILTER, dt)
	local shove = (-motion.forwardPush * SHOVE_FORWARD + motion.sidePush * SHOVE_SIDE) * SHOVE_GAIN
	local frequency = LEAN_FREQUENCY
	motion.leanSpeed = motion.leanSpeed + (-frequency * frequency * motion.lean - 2 * LEAN_DAMPING * frequency * motion.leanSpeed + shove * frequency * frequency * LEAN_DRIVE) * dt
	local lean = motion.lean + motion.leanSpeed * dt
	if lean > LEAN_LIMIT then
		lean = LEAN_LIMIT
		if motion.leanSpeed > 0 then motion.leanSpeed = 0 end
	elseif lean < -LEAN_LIMIT then
		lean = -LEAN_LIMIT
		if motion.leanSpeed < 0 then motion.leanSpeed = 0 end
	end
	motion.lean = lean
	return (-motion.forwardPush * WAVE_FORWARD + motion.sidePush * WAVE_SIDE + motion.turnPush * WAVE_TURN) * SHOVE_GAIN
end

local function restMotion(motion, forward, side, turn)
	motion.forward, motion.forwardSpeed, motion.side, motion.sideSpeed = forward, 0, side, 0
	motion.turn, motion.turnSpeed, motion.lean, motion.leanSpeed = turn, 0, 0, 0
	motion.forwardPush, motion.sidePush, motion.turnPush = 0, 0, 0
end

function Tide.AdvanceMotion(motion, steps, forward, side, turn)
	local pushes = motion.pushes
	local busy = motion.busy or Tide.MotionBusy(motion, forward, side, turn)
	local stepped = motion.stepped
	for index = 1, steps do
		if busy then
			pushes[index] = motionStep(motion, forward, side, turn, FIXED_STEP)
			stepped = stepped + 1
			if stepped % CHECK_EVERY == 0 and not Tide.MotionBusy(motion, forward, side, turn) then
				restMotion(motion, forward, side, turn)
				busy = false
			end
		else
			pushes[index] = 0
			if Tide.MotionBusy(motion, forward, side, turn) then
				busy = true
				pushes[index] = motionStep(motion, forward, side, turn, FIXED_STEP)
				stepped = stepped + 1
			end
		end
	end
	motion.stepped, motion.count, motion.busy = stepped, steps, busy
	return busy
end

function Tide.StepMotion(motion, forward, side, turn, dt)
	if dt > MAX_DT then dt = MAX_DT end
	local carry = motion.carry + math_max(0, dt)
	local steps = math_floor(carry / FIXED_STEP + 1e-9)
	motion.carry = carry - steps * FIXED_STEP
	return Tide.AdvanceMotion(motion, steps, forward, side, turn)
end

function Tide.MotionBusy(motion, forward, side, turn)
	return math_abs(motion.forward - forward) > MOTION_REST or math_abs(motion.side - side) > MOTION_REST or math_abs(motion.turn - turn) > MOTION_REST
		or math_abs(motion.forwardSpeed) > MOTION_SPEED_REST or math_abs(motion.sideSpeed) > MOTION_SPEED_REST or math_abs(motion.turnSpeed) > MOTION_SPEED_REST
		or math_abs(motion.lean) > MOTION_REST * 0.1 or math_abs(motion.leanSpeed) > MOTION_SPEED_REST
end

function Tide.MotionWave(motion)
	return (-motion.forwardPush * WAVE_FORWARD + motion.sidePush * WAVE_SIDE + motion.turnPush * WAVE_TURN) * SHOVE_GAIN
end

function Tide.Shove(body, push, dt)
	if push == 0 or dt <= 0 then return end
	local v, h = body.v, body.h
	local count = body.n
	local kick = push * dt * 60
	if h[1] > WET then v[1] = v[1] + kick end
	if h[count] > WET then v[count] = v[count] - kick end
	wake(body, 1, count)
end

function Tide.Height(body, index)
	return body.h[index]
end

function Tide.Moving(body)
	return body.first, body.last
end

function Tide.Level(body)
	return body.fraction
end

function Tide.Wall(body)
	return body.xw / body.n, body.m
end

function Tide.Flat(body)
	return body.tilt == 0
end

function Tide.Energy(body)
	if body.last < body.first then return 0 end
	return body.energy
end

SA_Tide = Tide
