SA_ConfirmClick = { SECONDS = 5 }

do
    local Click = {}
    Click.__index = Click

    function SA_ConfirmClick.New(changed)
        return setmetatable({ seconds = SA_ConfirmClick.SECONDS, changed = changed, turn = 0 }, Click)
    end

    function Click:Is(key)
        return self.key == (key or true)
    end

    function Click:Forget()
        self.key = nil
        self.turn = self.turn + 1
    end

    function Click:Disarm()
        if self.key == nil then return end
        self:Forget()
        self.changed(nil)
    end

    function Click:Press(key)
        key = key or true
        if self.key == key then
            self:Disarm()
            return true
        end
        self:Forget()
        self.key = key
        local turn = self.turn
        C_Timer.After(self.seconds, function()
            if self.turn == turn then self:Disarm() end
        end)
        self.changed(key)
        return false
    end
end
