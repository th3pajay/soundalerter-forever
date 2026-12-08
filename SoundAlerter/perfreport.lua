local SoundAlerter = SoundAlerter
local Plain = SA_COMPAT.Plain

SA_PerfReport = {}
local Report = SA_PerfReport

Report.ADDON = "SoundAlerter"
Report.OVER = { 1, 5, 10, 50, 100 }

function Report.Lines(reading, memoryKb)
    local lines = {
        string.format("Time per frame: recent %.3f ms, session %.3f ms, peak %.1f ms", reading.recent, reading.session, reading.peak),
    }
    local shares = {}
    if reading.appRecent > 0 then
        shares[#shares + 1] = string.format("%.1f%% of the game", reading.recent / reading.appRecent * 100)
    end
    if reading.allRecent > 0 then
        shares[#shares + 1] = string.format("%.1f%% of all addons", reading.recent / reading.allRecent * 100)
    end
    if #shares > 0 then lines[#lines + 1] = "Share of recent frame time: " .. table.concat(shares, ", ") end
    local slow = {}
    for index, limit in ipairs(Report.OVER) do
        slow[index] = string.format("over %d ms %d", limit, reading.over[index] or 0)
    end
    lines[#lines + 1] = "Slow frames this session: " .. table.concat(slow, ", ")
    if memoryKb then lines[#lines + 1] = string.format("Memory: %.1f MB", memoryKb / 1024) end
    return lines
end

local function number(read, ...)
    local ok, value = pcall(read, ...)
    value = ok and Plain(value) or nil
    return type(value) == "number" and value or 0
end

local function memory()
    if InCombatLockdown() or not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return nil end
    pcall(UpdateAddOnMemoryUsage)
    local ok, value = pcall(GetAddOnMemoryUsage, Report.ADDON)
    value = ok and Plain(value) or nil
    return type(value) == "number" and value or nil
end

local function read()
    local profiler, metric = C_AddOnProfiler, Enum.AddOnProfilerMetric
    local function own(key) return number(profiler.GetAddOnMetric, Report.ADDON, metric[key]) end
    local over = {}
    for index, limit in ipairs(Report.OVER) do over[index] = own("CountTimeOver" .. limit .. "Ms") end
    return {
        recent = own("RecentAverageTime"),
        session = own("SessionAverageTime"),
        peak = own("PeakTime"),
        appRecent = number(profiler.GetApplicationMetric, metric.RecentAverageTime),
        allRecent = number(profiler.GetOverallMetric, metric.RecentAverageTime),
        over = over,
    }
end

function Report.PulseLine()
    if not (SA_CooldownWatch and SA_Pulse) then return nil end
    local counts, live, made = SA_CooldownWatch.Stats()
    local stats = SA_Pulse.stats
    if counts.events == 0 and stats.pulses == 0 then return nil end
    return string.format("PulseDown: %d events, %.1f µs each, %d cooldown reads, %d skipped without a read, %d armed, %d ready, %d pulses, %d callbacks; %d timers running of %d made",
        counts.events, counts.events > 0 and (counts.ms or 0) * 1000 / counts.events or 0, counts.reads, counts.rejects, counts.arms, counts.ready, stats.pulses, stats.callbacks, live, made)
end

function Report.MeterLine(meter, store)
    local perf = meter and meter.PerfStats and meter:PerfStats()
    local parts = {}
    if perf and perf.fightCount > 0 then
        parts[#parts + 1] = string.format("%d fights recorded, %.2f ms each, slowest %.2f ms", perf.fightCount, perf.fightMs / perf.fightCount, perf.fightMax)
    end
    if perf and perf.memberCount > 0 then
        parts[#parts + 1] = string.format("%d party breakdowns one per frame (%d reads), %.2f ms each, slowest %.2f ms", perf.memberCount, perf.memberReads, perf.memberMs / perf.memberCount, perf.memberMax)
    end
    if perf and ((perf.portraitDrawn or 0) > 0 or (perf.portraitKept or 0) + (perf.portraitMissed or 0) > 0) then
        parts[#parts + 1] = string.format("boss portraits %d drawn, %d shown, %d bosses without one", perf.portraitDrawn or 0, perf.portraitKept or 0, perf.portraitMissed or 0)
    end
    if type(store) == "table" and SA_MeterModel and SA_MeterModel.Footprint then
        local footprint = SA_MeterModel.Footprint(store)
        parts[#parts + 1] = string.format("saved data about %d KB (%d full sessions, %d summaries, %d fights)", math.floor(footprint.bytes / 1024 + 0.5), footprint.full, footprint.summaries, footprint.fights)
    end
    if #parts == 0 then return nil end
    return "Damage Meter: " .. table.concat(parts, "; ")
end

function Report.KitLine(kit)
    local stats = kit and kit.stats
    if not stats or (stats.bagReads == 0 and stats.cooldownEvents == 0 and stats.tooltips == 0) then return nil end
    return string.format("PvP Kit: %d bag reads, %.2f ms each, slowest %.2f ms; %d cooldown refreshes, %d reads, %d redrawn; %d item tooltips checked, %d lines added",
        stats.bagReads, stats.bagReads > 0 and stats.bagMs / stats.bagReads or 0, stats.bagMax, stats.cooldownEvents, stats.cooldownReads, stats.cooldownSets, stats.tooltips, stats.tooltipLines)
end

function SoundAlerter:PerfReport()
    local kb = memory()
    local lines = {}
    if not (C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum and Enum.AddOnProfilerMetric) then
        lines[1] = "The game's addon profiler is not available on this client."
    else
        local ok, enabled = pcall(C_AddOnProfiler.IsEnabled)
        if ok and enabled == true then
            lines = Report.Lines(read(), nil)
        else
            lines[1] = "The game's addon profiler is off, so there are no timings."
        end
    end
    if kb then lines[#lines + 1] = string.format("Memory: %.1f MB", kb / 1024) end
    local pulse = Report.PulseLine()
    if pulse then lines[#lines + 1] = pulse end
    local char = not InCombatLockdown() and self.db1 and self.db1.char
    local meter = Report.MeterLine(self.DamageMeter, char and char.damageMeter)
    if meter then lines[#lines + 1] = meter end
    local kit = Report.KitLine(self.PvPKit)
    if kit then lines[#lines + 1] = kit end
    self:Print("|cffFFD700=== SoundAlerter performance ===|r")
    for _, text in ipairs(lines) do self:Print("  " .. text) end
    local global = self.db1 and self.db1.global
    if global then global.perfReport = { at = time(), lines = lines } end
end
