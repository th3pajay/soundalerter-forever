SA_SupplyMoments = {}

do
    local Model = SA_SuppliesModel
    local Moments = {}
    Moments.__index = Moments

    local SHOWN, QUIET, WAIT = 30, 600, 120
    local READY, DEMO, LOGIN, LANDING = 60, 6, 5, 1
    local NO_MOMENTS = { battleground = true, arena = true }
    local NOT_IN_TOWN = { flight = true, zone = true }

    SA_SupplyMoments.DEMO = DEMO

    function SA_SupplyMoments.New(game)
        return setmetatable({ game = game, quietUntil = 0, calmUntil = 0, readyUntil = 0, demoUntil = 0 }, Moments)
    end

    function Moments:Use(settings, on)
        self.settings = settings
        if on == self.on then return end
        self.on = on
        self:Drop()
        if on then self:Look() end
    end

    function Moments:Look()
        local game = self.game
        self.flying, self.resting, self.died = game.Taxi(), game.Resting(), game.Dead()
    end

    function Moments:Drop()
        self.nudge, self.waiting = nil, nil
    end

    function Moments:Login(now)
        self.calmUntil = now + LOGIN
    end

    function Moments:Ready(now)
        self.dismissed, self.readyUntil = false, now + READY
        self:Drop()
    end

    function Moments:Demo(now)
        self.demoUntil = now + DEMO
    end

    function Moments:Fight()
        self.readyUntil, self.demoUntil, self.nudge = 0, 0, nil
    end

    function Moments:Dismiss()
        self.dismissed, self.readyUntil = true, 0
        self:Drop()
    end

    function Moments:Here(kind)
        local where = self.settings.supplyWhere
        if where == "always" or kind == "instance" then return true end
        return where == "group" and self.game.Grouped()
    end

    function Moments:Happened(key, now)
        if self.dismissed or self.settings.supplyMoments[key] == false then return false end
        if now < self.quietUntil or now < self.calmUntil or now < self.readyUntil then return false end
        local kind = self.game.Kind()
        if NO_MOMENTS[kind] or self:Here(kind) then return false end
        self.waiting, self.waitUntil = key, now + WAIT
        return true
    end

    function Moments:TookOff()
        if self.game.Taxi() then self.flying = true end
    end

    function Moments:Landed(now)
        if not self.flying then return false end
        self.flying = false
        return self:Happened("flight", now)
    end

    function Moments:Rested(now)
        local before = self.resting
        self.resting = self.game.Resting()
        if not before or self.resting or self.game.Taxi() then return false end
        return self:Happened("leave", now)
    end

    function Moments:Zone(zone, now)
        local before = self.zone
        if zone == before then return end
        self.zone = zone
        if before and not self.game.Taxi() then self:Happened("zone", now) end
    end

    function Moments:Died()
        self.died = true
    end

    function Moments:Nudging(kind, now)
        if NO_MOMENTS[kind] then
            self:Drop()
            return false
        end
        if self.game.Mounted() then
            self.nudge = nil
            return false
        end
        local waiting = self.waiting
        self.waiting = nil
        if waiting and now <= self.waitUntil and not (NOT_IN_TOWN[waiting] and self.game.Resting()) then
            self.nudge, self.nudgeUntil = Model.MOMENT[waiting], now + SHOWN
            return true, true
        end
        if self.nudge and now < self.nudgeUntil then return true, false end
        self.nudge = nil
        return false
    end

    function Moments:Now(now)
        if now < self.demoUntil then return "demo", nil, self.demoUntil end
        if not self.on or self.dismissed then return nil end
        local game = self.game
        if game.Dead() then
            self.died = true
            return nil
        end
        if self.died then
            self.died = false
            self:Happened("resurrect", now)
        end
        if game.Taxi() then
            return nil, nil, self.waiting == "flight" and now < self.waitUntil and now + LANDING or nil
        end
        if now < self.readyUntil then return "ready", nil, self.readyUntil end
        local kind = game.Kind()
        if self:Here(kind) then
            self:Drop()
            return not game.Mounted() and "offer" or nil
        end
        if not (self.nudge or self.waiting) then return nil end
        local on, fresh = self:Nudging(kind, now)
        if on then return "nudge", self.nudge, nil, fresh end
        return nil
    end

    function Moments:Shown(any, readable)
        if any then
            self.quietUntil = self.nudgeUntil + QUIET
            return self.nudgeUntil
        end
        if readable then self.nudge = nil end
        return nil
    end
end
