SA_TrinketSwap = {}

local Swap = SA_TrinketSwap
local Model = SA_TrinketModel

Swap.RETRY = 0.6
Swap.MAX_ATTEMPTS = 6
Swap.GEAR_WAIT = 2

local Job = {}
Job.__index = Job

local function hold(job, target, set, gear)
    job.target, job.set, job.gear, job.attempts, job.gearUntil = target, set, gear, 0, 0
end

function Swap.New(game)
    local job = setmetatable({ game = game, steps = {}, queued = false }, Job)
    hold(job)
    job.retryNow = function()
        job.queued = false
        job:Drive()
    end
    return job
end

function Job:Retry()
    if self.queued then return end
    self.queued = true
    self.game.after(Swap.RETRY, self.retryNow)
end

function Job:Finish(message)
    hold(self)
    if message then self.game.print(message) end
    self.game.changed()
end

function Job:Run()
    if self.game.fighting() then
        self.game.changed()
    else
        self:Drive()
    end
end

function Job:Wear(target, set)
    if not target then return end
    hold(self, target, set)
    self:Run()
end

function Job:Pick(slot, id)
    self:Wear(Model.Request(self.target, slot, id))
end

function Job:SwapSlots()
    self:Wear(Model.Swap(self.target, self.game.worn()))
end

function Job:WearSet(index, set)
    local target = Model.FromSet(set)
    if not target then return false end
    self:Wear(target, index)
    return true
end

function Job:WearGear(name)
    name = Model.Named(name)
    if not name then return false end
    local set = self.game.gearSets()[name]
    if not set then
        self.game.print("Gear set " .. name .. " was not found. Make it in the character panel first.")
        return false
    end
    hold(self, nil, nil, not set.equipped and name or nil)
    if self.gear and not self.game.fighting() then
        self:Drive()
    else
        self.game.changed()
    end
    return true
end

function Job:Cancel()
    if not self.target and not self.gear then return end
    hold(self)
    self.game.changed()
end

function Job:CombatEnded()
    self.attempts = 0
    self:Drive()
end

function Job:EquipmentChanged()
    if self.target then self:Drive() end
end

function Job:GearSwapFinished()
    self.gearUntil = 0
    if self.gear then self:Drive() end
end

function Job:DriveGear()
    local game = self.game
    if game.fighting() then return game.changed() end
    if game.now() < self.gearUntil then return self:Retry() end
    local name = self.gear
    local set = game.gearSets(true)[name]
    if not set then return self:Finish("Gear set " .. name .. " no longer exists.") end
    if set.equipped then return self:Finish() end
    if self.attempts > 0 and set.missing > 0 then
        return self:Finish("Gear set " .. name .. " is on, but " .. set.missing .. " of its items are not in your bags.")
    end
    if self.attempts >= Swap.MAX_ATTEMPTS then return self:Finish("Trinket Menu could not finish the gear swap.") end
    if game.cursor() or game.casting() or game.locked(set.id) then return self:Retry() end
    self.attempts = self.attempts + 1
    self.gearUntil = game.now() + Swap.GEAR_WAIT
    game.useGear(set.id)
    self:Retry()
end

function Job:Drive()
    local game = self.game
    if not game.ready() then return end
    if self.gear then return self:DriveGear() end
    if not self.target then return end
    if game.fighting() then return game.changed() end
    local worn = game.worn()
    self.target = Model.Prune(self.target, worn, game.owned())
    local steps = Model.Plan(self.target, worn, self.steps)
    if #steps == 0 then return self:Finish() end
    if self.attempts >= Swap.MAX_ATTEMPTS then return self:Finish("Trinket Menu could not finish the trinket swap.") end
    if game.cursor() or game.casting() then return self:Retry() end
    self.attempts = self.attempts + 1
    game.equip(steps[1].id, steps[1].slot)
    self:Retry()
end

function Job:Busy()
    return self.target ~= nil or self.gear ~= nil
end

function Job:Incoming(slot)
    local target = self.target
    if not target or not self.game.fighting() then return nil end
    return target[slot]
end

function Job:WaitingSet()
    if self.set == nil or not self.game.fighting() then return nil end
    if not Model.Waiting(self.target, self.game.worn()) then return nil end
    return self.set
end

function Job:WaitingGear()
    return self.gear
end

function Job:GearQueued()
    return self.gear ~= nil and self.game.fighting()
end
