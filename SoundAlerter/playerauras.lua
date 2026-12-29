SA_PlayerAuras = {}

do
    local Auras = SA_PlayerAuras
    local LAST_SLOT = 40
    local RETRY = { 2, 4, 8, 15 }
    local SETTLE, SLACK = 0.25, 0.1
    local WEAPON_CLASS, FISHING_POLE = 2, 20
    local OFF_HAND = 17
    local issecretvalue = issecretvalue
    local Plain = SA_COMPAT.Plain
    local order, listeners = {}, {}
    local ids, ends, lengths, names = {}, {}, {}, {}
    local kindOf = {}
    local count, listening, dirty = 0, 0, true
    local frame

    local function ReadSlots(read)
        for slot = 1, LAST_SLOT do
            local data = read("player", slot, "HELPFUL")
            if data == nil then return true end
            if issecretvalue(data) then return false end
            local id = data.spellId
            if issecretvalue(id) then return false end
            count = count + 1
            ids[count], ends[count], lengths[count], names[count] = id or 0, Plain(data.expirationTime), Plain(data.duration), Plain(data.name)
        end
        return true
    end

    local function Load()
        count = 0
        local read = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
        if not read then return false end
        local ok, complete = pcall(ReadSlots, read)
        if not (ok and complete) then return false end
        dirty = listening == 0
        return true
    end

    local function OnEvent()
        dirty = true
        for index = 1, #order do
            local fn = listeners[order[index]]
            if fn then fn() end
        end
    end

    local function Listen(on)
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", OnEvent)
        end
        frame:UnregisterAllEvents()
        if on then
            frame:RegisterUnitEvent("UNIT_AURA", "player")
            frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        end
        dirty = true
    end

    function Auras.Watch(owner, fn)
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

    local function Outlasts(new, old)
        if new == nil or new == 0 then return true end
        return old ~= nil and old ~= 0 and new > old
    end

    function Auras.Read(index, have, expires, durations, seen)
        if dirty and not Load() then return false end
        for slot = 1, count do
            local position = index[ids[slot]]
            if position and (not have[position] or Outlasts(ends[slot], expires[position])) then
                have[position] = true
                expires[position], durations[position] = ends[slot], lengths[slot]
                if seen then seen[position] = names[slot] end
            end
        end
        return true
    end

    function Auras.Weapon(slot)
        local id = SA_COMPAT.InventoryItemID(slot)
        if not id then return nil end
        local kind = kindOf[id]
        if kind == nil then
            local read = C_Item and C_Item.GetItemInfoInstant
            if not read then return nil end
            local _, _, _, _, _, class, sub = read(id)
            class, sub = Plain(class), Plain(sub)
            if class == nil or sub == nil then return nil end
            kind = class == WEAPON_CLASS and sub ~= FISHING_POLE and sub
            kindOf[id] = kind
        end
        return kind or nil
    end

    local function Ends(left, now)
        left = Plain(left)
        return type(left) == "number" and now + left / 1000 or nil
    end

    function Auras.Enchant(slot, now)
        local read = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
        if read then
            local ok, info = pcall(read, slot)
            if not ok or issecretvalue(info) then return nil end
            if not info then return false end
            return true, Ends(info.remainingTimeMs, now)
        end
        if not GetWeaponEnchantInfo then return nil end
        local ok, on, left, _, _, off, offLeft = pcall(GetWeaponEnchantInfo)
        if not ok then return nil end
        if slot == OFF_HAND then on, left = off, offLeft end
        if issecretvalue(on) then return nil end
        if not on then return false end
        return true, Ends(left, now)
    end

    local Upkeep = {}
    Upkeep.__index = Upkeep

    function Auras.Upkeep(check)
        local upkeep = setmetatable({ pending = false, tries = 0, now = 0 }, Upkeep)
        upkeep.settled = function()
            upkeep.pending = false
            check()
        end
        upkeep.woken = function()
            upkeep.timer, upkeep.at = nil, nil
            check()
        end
        return upkeep
    end

    function Upkeep:Request()
        if self.pending then return end
        self.pending = true
        C_Timer.After(SETTLE, self.settled)
    end

    function Upkeep:Begin(now)
        self.now, self.next = now, nil
    end

    function Upkeep:Wake(at)
        if at > self.now and (not self.next or at < self.next) then self.next = at end
    end

    function Upkeep:Due(ends, early)
        local at = ends - early
        local due = at <= self.now
        self:Wake(due and ends or at)
        return due
    end

    function Upkeep:Readable(ok)
        if ok then
            self.tries = 0
            return
        end
        self.tries = self.tries + 1
        self:Wake(self.now + RETRY[math.min(self.tries, #RETRY)])
    end

    function Upkeep:Rest()
        local at = self.next
        if self.at == at then return end
        if self.timer then self.timer:Cancel() end
        self.at = at
        self.timer = at and C_Timer.NewTimer(at - self.now + SLACK, self.woken) or nil
    end

    function Upkeep:Stop()
        self.next = nil
        self:Rest()
    end
end
