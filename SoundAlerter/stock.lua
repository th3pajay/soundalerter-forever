SA_Stock = {}

do
    local FIRST_BAG, LAST_BAG = 0, 4
    local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" }
    local COMPAT = SA_COMPAT
    local issecretvalue = issecretvalue
    local order, listeners = {}, {}
    local carried, counts = {}, {}
    local ids, bagOf, slotOf = {}, {}, {}
    local total = 0
    local listening, dirty, hidden, queued = 0, true, false, false
    local frame, lookedAt

    local function Walk()
        wipe(carried)
        wipe(counts)
        hidden, total = false, 0
        local read = C_Container.GetContainerItemID
        for bag = FIRST_BAG, LAST_BAG do
            local slots = COMPAT.ContainerSlots(bag)
            if bag == FIRST_BAG and slots == 0 then
                hidden = true
                return
            end
            for slot = 1, slots do
                local id = read(bag, slot)
                if issecretvalue(id) then
                    hidden = true
                elseif id then
                    carried[id] = true
                    total = total + 1
                    ids[total], bagOf[total], slotOf[total] = id, bag, slot
                end
            end
        end
        dirty = false
    end

    local function Look()
        if listening == 0 then
            local now = GetTime()
            if lookedAt ~= now then lookedAt, dirty = now, true end
        end
        if dirty then Walk() end
    end

    local function Tell()
        queued = false
        for index = 1, #order do
            local fn = listeners[order[index]]
            if fn then fn() end
        end
    end

    local function OnEvent()
        dirty = true
        if queued then return end
        queued = true
        C_Timer.After(0, Tell)
    end

    local function Listen(on)
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", OnEvent)
        end
        for index = 1, #EVENTS do
            if on then frame:RegisterEvent(EVENTS[index]) else frame:UnregisterEvent(EVENTS[index]) end
        end
        dirty = true
    end

    function SA_Stock.Watch(owner, fn)
        local before = listeners[owner]
        listeners[owner] = fn
        if (before == nil) == (fn == nil) then return end
        if fn then
            local known = false
            for index = 1, #order do known = known or order[index] == owner end
            if not known then order[#order + 1] = owner end
            listening = listening + 1
            if listening == 1 then Listen(true) end
        else
            listening = listening - 1
            if listening == 0 then Listen(false) end
        end
    end

    function SA_Stock.Recheck()
        dirty = true
    end

    function SA_Stock.Slots()
        Look()
        return total, ids, bagOf, slotOf
    end

    function SA_Stock.Count(id)
        Look()
        if not carried[id] then
            if hidden then return nil end
            return 0
        end
        local count = counts[id]
        if count == nil then
            count = COMPAT.ItemCount(id)
            if type(count) ~= "number" then count = false end
            counts[id] = count
        end
        return count or nil
    end

    local BANK_EVENTS = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED" }
    local BANK_SETTLE = 0.5
    local bank, bankItems, bankTell, bankFrame
    local atBank, reading = false, false

    local function ReadBank()
        reading = false
        if not (atBank and bank) then return end
        for index = 1, #bankItems do
            local id = bankItems[index]
            local both, bags = COMPAT.ItemCount(id, true), COMPAT.ItemCount(id)
            if type(both) == "number" and type(bags) == "number" then
                bank[id] = both > bags and both - bags or nil
                bank.seen = true
            end
        end
        bankTell()
    end

    local function OnBank(_, event)
        if event == "BANKFRAME_CLOSED" then
            if not atBank then return end
            atBank = false
            bankTell()
            return
        end
        if event == "BANKFRAME_OPENED" then atBank = true end
        if not atBank or reading then return end
        reading = true
        C_Timer.After(BANK_SETTLE, ReadBank)
    end

    function SA_Stock.KeepBank(store, items, fn)
        if bank == store then return end
        bank, bankItems, bankTell = store, items, fn
        if not store then atBank = false end
        if not bankFrame then
            bankFrame = CreateFrame("Frame")
            bankFrame:SetScript("OnEvent", OnBank)
        end
        for index = 1, #BANK_EVENTS do
            if store then bankFrame:RegisterEvent(BANK_EVENTS[index]) else bankFrame:UnregisterEvent(BANK_EVENTS[index]) end
        end
    end

    function SA_Stock.Banked(id)
        if not (bank and bank.seen) then return nil end
        return bank[id] or 0
    end

    function SA_Stock.AtBank()
        return atBank
    end
end
