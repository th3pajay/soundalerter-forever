SA_AfterCombat = {}

do
    local AfterCombat = SA_AfterCombat
    local EVENT = "PLAYER_REGEN_ENABLED"
    local jobs, args = {}, {}
    local order, spare = {}, {}
    local count = 0
    local frame

    function AfterCombat.Flush()
        if count == 0 or InCombatLockdown() then return end
        frame:UnregisterEvent(EVENT)
        local due, last = order, count
        order, spare, count = spare, due, 0
        for index = 1, last do
            local key = due[index]
            due[index] = nil
            local fn, arg = jobs[key], args[key]
            if fn then
                jobs[key], args[key] = nil, nil
                local ok, err = pcall(fn, arg)
                if not ok then geterrorhandler()(err) end
            end
        end
    end

    function AfterCombat.Hold(key, fn, arg)
        if not InCombatLockdown() then
            AfterCombat.Cancel(key)
            return false
        end
        if not jobs[key] then
            count = count + 1
            order[count] = key
            if count == 1 then
                if not frame then
                    frame = CreateFrame("Frame")
                    frame:SetScript("OnEvent", AfterCombat.Flush)
                end
                frame:RegisterEvent(EVENT)
            end
        end
        jobs[key], args[key] = fn, arg
        return true
    end

    function AfterCombat.Cancel(key)
        if not jobs[key] then return false end
        jobs[key], args[key] = nil, nil
        for index = 1, count do
            if order[index] == key then
                table.remove(order, index)
                count = count - 1
                if count == 0 then frame:UnregisterEvent(EVENT) end
                break
            end
        end
        return true
    end
end
