SA_FightTotals = {}

do
    local Totals = SA_FightTotals
    local Plain = SA_COMPAT.Plain
    local SETTLE, SLACK = 1, 0.05
    local waiting, found = {}, {}
    local due, timing = 0, false

    function Totals.Available()
        if not (C_DamageMeter and C_DamageMeter.IsDamageMeterAvailable and C_DamageMeter.GetCombatSessionSourceFromType
            and Enum and Enum.DamageMeterSessionType and Enum.DamageMeterType) then
            return false, "this client has no damage meter"
        end
        local ok, available, reason = pcall(C_DamageMeter.IsDamageMeterAvailable)
        if not ok then return false, "the check failed" end
        return Plain(available) == true, Plain(reason)
    end

    local function Mine(read, session, meterType)
        local guid = Plain(UnitGUID("player"))
        if not guid then return nil end
        local ok, source = pcall(read, session, Enum.DamageMeterType[meterType], guid)
        source = ok and Plain(source)
        return type(source) == "table" and source or nil
    end

    function Totals.Overall(meterType)
        return Mine(C_DamageMeter.GetCombatSessionSourceFromType, Enum.DamageMeterSessionType.Overall, meterType)
    end

    local function NewestBelow(list, limit)
        local newest
        for index = 1, #list do
            local entry = Plain(list[index])
            local id = type(entry) == "table" and Plain(entry.sessionID)
            if type(id) == "number" and id < limit and (not newest or id > newest) then newest = id end
        end
        return newest
    end

    function Totals.EachFight(meterType, fights, fn)
        if InCombatLockdown() or not Totals.Available() then return end
        if fights == 1 then
            local source = Mine(C_DamageMeter.GetCombatSessionSourceFromType, Enum.DamageMeterSessionType.Current, meterType)
            if source then fn(source) end
            return
        end
        if not (C_DamageMeter.GetAvailableCombatSessions and C_DamageMeter.GetCombatSessionSourceFromID) then return end
        local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
        list = ok and Plain(list)
        if type(list) ~= "table" then return end
        local id = math.huge
        for index = 1, fights do
            id = NewestBelow(list, id)
            local source = id and Mine(C_DamageMeter.GetCombatSessionSourceFromID, id, meterType)
            if not source then
                wipe(found)
                return
            end
            found[index] = source
        end
        for index = 1, fights do fn(found[index]) end
        wipe(found)
    end

    local function Settled()
        timing = false
        if InCombatLockdown() then return end
        local left = due - GetTime()
        if left > SLACK then
            timing = true
            C_Timer.After(left, Settled)
            return
        end
        for owner, job in pairs(waiting) do
            local fights = job.fights
            if fights > 0 then
                job.fights = 0
                job.fn(owner, fights)
            end
        end
    end

    function Totals.AfterFight(owner, fn)
        local job = waiting[owner]
        if not job then
            job = { fights = 0 }
            waiting[owner] = job
        end
        job.fn, job.fights = fn, job.fights + 1
        due = GetTime() + SETTLE
        if timing then return end
        timing = true
        C_Timer.After(SETTLE, Settled)
    end
end
