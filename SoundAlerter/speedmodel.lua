local Model = {}

local math_floor = math.floor
local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt
local setmetatable = setmetatable

local BASE_RUN = 7
local BASE_SWIM = 4.722222
local WINDOW = 0.5
local WINDOW_SLOTS = 8
local JUMP_YARDS = 20
local MOVE_SPEED = 0.5
local SNAP_POINTS = 3
local SNAP_LEAVE = 5
local HOLD_BAND = 2
local HOLD_TICKS = 2
local CAP_FACTOR = 3
local CAP_FLOOR = 250
local NO_POSITION_TIME = 1
local BUMP_POINTS = 5

local function usable(value)
    return type(value) == "number" and value > 0
end
Model.Usable = usable

local function Base(mode)
    return mode == "swim" and BASE_SWIM or BASE_RUN
end
Model.Base = Base

function Model.Pick(mode, current, run, flight, swim)
    if usable(current) then return current end
    if mode == "swim" then return swim end
    if mode == "flight" and usable(flight) then return flight end
    return run
end

function Model.Tint(percent, mode, tintMounted)
    if not (mode == "run" or mode == "swim" or (tintMounted and (mode == "mounted" or mode == "flight"))) then return "plain" end
    if percent > 100 then return "boost" end
    if percent < 100 then return "slow" end
    return "base"
end
local Tint = Model.Tint

function Model.Classify(speed, mode, tintMounted)
    if not usable(speed) then return nil end
    local percent = math_floor(speed / Base(mode) * 100 + 0.5)
    return percent, Tint(percent, mode, tintMounted)
end

function Model.ShouldBump(shown, percent, route)
    if route == "last" or route == "carry" or type(shown) ~= "number" or type(percent) ~= "number" then return false end
    return math_abs(percent - shown) >= BUMP_POINTS
end

function Model.Snap(percent, anchor, snapped)
    local margin = snapped and SNAP_LEAVE or SNAP_POINTS
    if percent and anchor and math_abs(percent - anchor) <= margin then return anchor end
    return percent
end

function Model.Hold(held, out, percent)
    if held == nil then return percent, 0 end
    if math_abs(percent - held) <= HOLD_BAND then return held, 0 end
    out = out + 1
    if out >= HOLD_TICKS then return percent, 0 end
    return held, out
end

function Model.Cap(mode, anchor)
    if not anchor then return nil end
    return math_max(anchor * CAP_FACTOR, CAP_FLOOR) / 100 * Base(mode)
end

function Model.NewTrack()
    return { x = {}, y = {}, t = {}, head = 0, count = 0, world = nil }
end

function Model.ResetTrack(track)
    track.head, track.count, track.world = 0, 0, nil
end

function Model.Measure(track, x, y, world, now, cap)
    local xs, ys, ts = track.x, track.y, track.t
    if track.count > 0 then
        local last = track.head
        local dx, dy = x - xs[last], y - ys[last]
        local limit = JUMP_YARDS
        local gap = now - ts[last]
        if cap and gap > 0 then limit = math_min(limit, cap * gap) end
        if world ~= track.world or dx * dx + dy * dy > limit * limit then
            track.head, track.count = 0, 0
        end
    end
    local head = track.head % WINDOW_SLOTS + 1
    track.head, track.world = head, world
    xs[head], ys[head], ts[head] = x, y, now
    if track.count < WINDOW_SLOTS then track.count = track.count + 1 end
    local oldest = head
    for step = 1, track.count - 1 do
        oldest = (head - step - 1) % WINDOW_SLOTS + 1
        if now - ts[oldest] >= WINDOW then break end
    end
    local elapsed = now - ts[oldest]
    if elapsed < WINDOW * 0.6 then return nil end
    local distance, index = 0, oldest
    while index ~= head do
        local nextIndex = index % WINDOW_SLOTS + 1
        local dx, dy = xs[nextIndex] - xs[index], ys[nextIndex] - ys[index]
        distance = distance + math_sqrt(dx * dx + dy * dy)
        index = nextIndex
    end
    return distance / elapsed
end

Model.SHOWS = {
    { "always", "Always" }, { "normal", "Not at normal speed" }, { "change", "On change, then fade" },
    { "combat", "In combat" }, { "pvp", "In PvP" },
}
Model.NUMBERS = { { "percent", "Percent (130%)" }, { "change", "Change from base (+30%)" }, { "plain", "Number only (130)" } }
Model.FADE_DELAY = 4
Model.FADE_TIME = 0.5

local PVP_KINDS = { arena = true, battleground = true }

function Model.Shows(rule, tint, combat, kind)
    if rule == "normal" then return tint ~= "base" end
    if rule == "combat" then return combat == true end
    if rule == "pvp" then return PVP_KINDS[kind] == true end
    return true
end

function Model.Label(number, percent, dim)
    if number == "change" then
        local delta = percent - 100
        if delta > 0 then return dim and "~+%d" or "+%d", delta, true end
        return dim and "~%d" or "%d", delta, true
    end
    return dim and "~%d" or "%d", percent, number ~= "plain"
end

function Model.Arrow(tint, route)
    if route == "last" or route == "controlled" then return nil end
    if tint == "boost" then return "up" end
    if tint == "slow" then return "down" end
    return nil
end

local MODE_ICONS = {
    run = "Interface\\Icons\\Ability_Rogue_Sprint",
    swim = "Interface\\Icons\\Ability_Druid_AquaticForm",
    mounted = "Interface\\Icons\\Ability_Mount_RidingHorse",
    flight = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    taxi = "Interface\\Icons\\INV_Misc_Map_01",
}

function Model.ModeIcon(mode)
    return MODE_ICONS[mode] or MODE_ICONS.run
end

function Model.Top(top, percent, route, mode)
    if mode == "taxi" or type(percent) ~= "number" or not (route == "live" or route == "measured") then return top end
    if top == nil or percent > top then return percent end
    return top
end

Model.EXACT_INTERVAL = 0.15
Model.EXACT_PATTERN = "%.1f"
Model.EXACT_UNIT = " yd/s"
Model.CONTROL_CHECK = 0.5
Model.LOCK_ICON = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK"

function Model.ExactKey(moving, mode)
    if moving then return "current" end
    if mode == "swim" or mode == "flight" then return mode end
    return "run"
end

local FLAG_ICONS = { Horde = "Interface\\Icons\\INV_BannerPVP_02", Alliance = "Interface\\Icons\\INV_BannerPVP_01" }

function Model.FlagIcon(faction)
    return FLAG_ICONS[faction] or "Interface\\Icons\\INV_BannerPVP_03"
end

function Model.SameName(sender, name, second)
    if type(sender) ~= "string" or type(name) ~= "string" then return false end
    local wanted = sender:match("^[^%-]*"):lower()
    if wanted == name:lower() then return true end
    return type(second) == "string" and second ~= "" and wanted == (name .. " " .. second):lower()
end

function Model.Carrying(carrying, event, mine)
    if not mine then return carrying end
    if event == "PICKUP" then return true end
    if event == "DROP" or event == "CAPTURE" then return false end
    return carrying
end

local Pick, Classify, Snap, Hold, Cap, Measure, ResetTrack =Model.Pick, Model.Classify, Model.Snap, Model.Hold, Model.Cap, Model.Measure, Model.ResetTrack

local Reader = {}
Reader.__index = Reader

function Model.New(position)
    return setmetatable({ position = position, anchors = {}, track = Model.NewTrack(), heldOut = 0, moving = false }, Reader)
end

function Reader:Started(now)
    self.moving = true
    self.movedAt = now
    ResetTrack(self.track)
end

function Reader:Stopped()
    self.moving = false
end

function Reader:Seed(moving, now)
    if moving == self.moving then return end
    if moving then
        self:Started(now)
    else
        self:Stopped()
    end
end

function Reader:NewZone()
    self.noPosition, self.nilSince = nil, nil
    ResetTrack(self.track)
end

function Reader:Sleep()
    ResetTrack(self.track)
end

function Reader:Locate(now)
    if self.noPosition then return nil end
    local position = self.position
    local x, y, world
    if position then x, y, world = position() end
    if x then
        self.nilSince = nil
        return x, y, world
    end
    self.nilSince = self.nilSince or now
    if now - self.nilSince >= NO_POSITION_TIME then self.noPosition = true end
    return nil
end

function Reader:Warm(mode, now)
    local x, y, world = self:Locate(now)
    if x then
        Measure(self.track, x, y, world, now, Cap(mode, self.anchors[mode]))
    else
        ResetTrack(self.track)
    end
end

function Reader:Live(sample, now)
    local mode, current, tintMounted = sample.mode, sample.current, sample.tintMounted
    local percent, tint = Classify(Pick(mode, current, sample.run, sample.flight, sample.swim), mode, tintMounted)
    local anchor = Classify(Pick(mode, nil, sample.run, sample.flight, sample.swim), mode, tintMounted)
    if anchor then self.anchors[mode] = anchor end
    if percent then
        self.known, self.knownTint, self.freshAt = percent, tint, now
    end
    if self.moving and usable(current) then self:Warm(mode, now) end
    local alive = usable(current) or mode == "taxi" or sample.falling == true
    return percent, tint, "live", alive
end

function Reader:Unread()
    if self.noPosition then return nil, nil, "last", false end
    return self.known, self.knownTint, "last", self.moving
end

function Reader:Measured(sample, now)
    if not self.moving then return self:Unread() end
    local x, y, world = self:Locate(now)
    if not x then
        ResetTrack(self.track)
        return self:Unread()
    end
    local mode = sample.mode
    local anchor = self.anchors[mode]
    local speed = Measure(self.track, x, y, world, now, Cap(mode, anchor))
    if speed == nil then
        if self.freshAt and now - self.freshAt <= WINDOW then return self.known, self.knownTint, "carry", true end
        return self.known, self.knownTint, "last", true
    end
    if now - (self.movedAt or now) < WINDOW or speed < MOVE_SPEED then return self.known, self.knownTint, "last", true end
    local tintMounted = sample.tintMounted
    self.held, self.heldOut = Hold(self.held, self.heldOut, (Classify(speed, mode, tintMounted)))
    local shown = Snap(self.held, anchor, self.snapped)
    self.snapped = anchor ~= nil and shown == anchor
    local tint = Tint(shown, mode, tintMounted)
    self.known, self.knownTint, self.freshAt = shown, tint, now
    return shown, tint, "measured", true
end

function Reader:Step(sample, now)
    local percent, tint, route, alive
    if sample.hidden then
        percent, tint, route, alive = self:Measured(sample, now)
    else
        percent, tint, route, alive = self:Live(sample, now)
    end
    if route ~= "measured" then self.held, self.heldOut, self.snapped = nil, 0, false end
    return percent, tint, route, alive
end

SA_SpeedModel = Model
