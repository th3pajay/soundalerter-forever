SA_CastLifecycle = {}

local L = SA_CastLifecycle

L.FINISH_NEAR_END = 0.2
L.SECRET_CHECK = 0.2
L.WARN_TIME = 0.7
L.WARN_MIN_DURATION = 1
L.CHANNEL_PULSES = 3
L.FINISH = {
	success = { duration = 0.52, hold = 0.58 },
	interrupt = { duration = 0.74, hold = 0.7 },
}

local type, error = type, error
local FINISH = L.FINISH

local function plain(value, name)
	if value ~= nil and type(value) ~= "number" then error("SA_CastLifecycle needs a plain number for " .. name, 3) end
end

local function setTimes(s, now, startMs, endMs)
	local startSec = (startMs or 0) / 1000
	local endSec = (endMs or 0) / 1000
	if startSec <= 0 then startSec = now end
	if endSec <= startSec then endSec = now + 1 end
	s.startTime = startSec
	s.endTime = endSec
	s.duration = endSec - startSec
end

local function clear(s)
	s.casting = false
	s.channeling = false
	s.secretTimer = nil
	s.finishing = nil
	s.finishStart = nil
	s.startTime = 0
	s.endTime = 0
	s.duration = 1
	s.startedAt = nil
	s.warned = false
	s.pulses = 0
	s.missed = nil
	s.nextCheck = nil
end

function L.Reset(s)
	clear(s)
end

function L.Start(s, channeling, now, startMs, endMs)
	plain(now, "now")
	plain(startMs, "start")
	plain(endMs, "end")
	local fresh = not (s.casting or s.channeling)
	clear(s)
	s.casting = not channeling
	s.channeling = channeling and true or false
	s.startedAt = now
	if startMs == nil then
		s.secretTimer = true
		s.nextCheck = now + L.SECRET_CHECK
	else
		setTimes(s, now, startMs, endMs)
	end
	return fresh
end

local function matches(s, channeling)
	if channeling then return s.channeling end
	return s.casting
end

function L.Retime(s, channeling, now, startMs, endMs)
	plain(startMs, "start")
	plain(endMs, "end")
	if not matches(s, channeling) then return nil end
	if startMs == nil then
		if s.secretTimer then return "hidden" end
		return nil
	end
	if s.secretTimer then return nil end
	setTimes(s, now, startMs, endMs)
	return "readable"
end

function L.Finish(s, kind, now)
	local wasHidden = s.secretTimer == true
	clear(s)
	s.finishing = kind
	s.finishStart = now
	return wasHidden
end

function L.Stop(s, now, interrupted)
	if not (s.casting or s.channeling) then return nil end
	if interrupted then
		return "interrupt", L.Finish(s, "interrupt", now)
	end
	if s.secretTimer then
		clear(s)
		return "ended"
	end
	if now >= s.endTime - L.FINISH_NEAR_END then
		return "success", L.Finish(s, "success", now)
	end
	clear(s)
	return "cancel"
end

function L.Seen(s, seen)
	if seen then
		s.missed = nil
		return nil
	end
	if not s.missed then
		s.missed = true
		return nil
	end
	return "stop"
end

local function report(s)
	local r = s.castReport
	if not r then
		r = {}
		s.castReport = r
	end
	r.fade, r.check, r.progress, r.remaining, r.warn, r.pulses = 1, false, 0, 0, nil, 0
	return r
end

function L.Tick(s, now, pulsesOn)
	local r = report(s)
	local kind = s.finishing
	if kind then
		local style = FINISH[kind]
		local t = (now - s.finishStart) / style.duration
		if t >= 1 then
			clear(s)
			r.phase = "ended"
			return r
		end
		if t > style.hold then r.fade = 1 - (t - style.hold) / (1 - style.hold) end
		r.phase = "finishing"
		return r
	end
	if s.secretTimer then
		r.phase = "hidden"
		if now >= s.nextCheck then
			s.nextCheck = now + L.SECRET_CHECK
			r.check = true
		end
		return r
	end
	local channeling = s.channeling
	if not (s.casting or channeling) then
		r.phase = "idle"
		return r
	end

	local remaining = s.endTime - now
	if remaining <= 0 then
		L.Finish(s, "success", now)
		r.phase = "finished"
		return r
	end

	local duration = s.duration
	local progress
	if channeling then
		progress = remaining / duration
	else
		progress = (now - s.startTime) / duration
	end
	if progress < 0 then progress = 0 elseif progress > 1 then progress = 1 end
	r.phase, r.progress, r.remaining = "running", progress, remaining

	if duration >= L.WARN_MIN_DURATION then
		if remaining <= L.WARN_TIME then
			if not s.warned then
				s.warned = true
				r.warn = "warn"
			end
		elseif s.warned then
			s.warned = false
			r.warn = "clear"
		end
	end

	if channeling and pulsesOn then
		local pulses, limit = s.pulses, L.CHANNEL_PULSES
		local before = pulses
		while pulses < limit and 1 - progress >= (pulses + 1) / (limit + 1) do
			pulses = pulses + 1
		end
		s.pulses = pulses
		r.pulses = pulses - before
	end
	return r
end
