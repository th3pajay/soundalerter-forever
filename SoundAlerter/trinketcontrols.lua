SA_TrinketControls = {}

local Controls = SA_TrinketControls
local math_floor, math_max, math_min = math.floor, math.max, math.min

Controls.PAUSE = 0.7
Controls.LINGER = 0.2
Controls.RATIO = 0.8
Controls.GAP = 6
Controls.PAD = 4
Controls.ACTION_HEIGHT = 18
Controls.MAX = SA_TrinketModel.FLYOUT_MAX

local TIMER_SLACK = 0.01
local NONE = {}

local Job = {}
Job.__index = Job

local function Count(entries, lanes)
    if (lanes or 1) > 1 then return #entries end
    return math_min(#entries, Controls.MAX)
end

function Controls.Step(kind, button, from, delta)
    local entries, lanes = kind.choices(button)
    local count = Count(entries, lanes)
    local home = kind.home and kind.home(button)
    local first = home and 0 or 1
    local span = count - first + 1
    if span < 2 then return nil end
    local turn = delta > 0 and -1 or 1
    local at = home and 0 or turn > 0 and 0 or 1
    for index = 1, count do
        if kind.key(entries[index]) == from then
            at = index
            break
        end
    end
    at = (at - first + turn) % span + first
    if at == 0 then return home end
    return kind.key(entries[at])
end

function Controls.Hint(kind, picked, rolls)
    local index = (picked and 2 or 1) + (rolls and 2 or 0)
    local hints = kind.hints
    if not hints then
        hints = {}
        kind.hints = hints
    end
    local hint = hints[index]
    if not hint then
        hint = "Click: " .. (picked and kind.pickVerb or kind.verb)
            .. (rolls and " · Wheel: next" or "")
            .. " · Right-click: all choices"
            .. (kind.middleVerb and " · Middle-click: " .. kind.middleVerb or "")
            .. (kind.save and " · Shift-click: save what you wear" or "")
        hints[index] = hint
    end
    return hint
end

function Controls.New(host)
    local job = setmetatable({
        host = host, tiles = {}, buttons = {}, count = 0, shown = false, pinned = false, stale = true,
        owner = false, laid = false, size = 0, vertical = false, locked = false,
        picker = false, pickKey = false, due = false, timing = false, fighting = false,
    }, Job)
    job.onClick = function(button, mouse, down) job:Clicked(button, mouse, down) end
    job.onWheel = function(button, delta) job:Roll(button, delta) end
    job.onEnter = function(button) job:Enter(button) end
    job.onLeave = function(button) job:Leave(button) end
    job.onHide = function(button) job:Gone(button) end
    job.onTick = function() job:Tick() end
    job.onIdle = function(_, elapsed) job:Idle(elapsed) end
    job.onMouse = function() job:Outside() end
    job.onTile = function(tile) job:Choose(tile) end
    job.onAction = function(button) job:Act(button) end
    return job
end

function Job:Attach(button, kind)
    button.kind, button.wheelOn = kind, true
    button:EnableMouseWheel(true)
    button:SetScript("OnMouseWheel", self.onWheel)
    if kind.secure then
        button:SetScript("PostClick", self.onClick)
        button:HookScript("OnEnter", self.onEnter)
        button:HookScript("OnLeave", self.onLeave)
    else
        button:SetScript("OnClick", self.onClick)
        button:SetScript("OnEnter", self.onEnter)
        button:SetScript("OnLeave", self.onLeave)
    end
    button:HookScript("OnHide", self.onHide)
end

function Job:Locked(kind)
    return kind.combatLock == true and (self.fighting or self.host.fighting())
end

function Job:Picked(button)
    if self.picker == button then return self.pickKey end
    return nil
end

function Job:Hint(button)
    return Controls.Hint(button.kind, self.picker == button and not button.kind.pause, button.wheelOn)
end

function Job:Wheel(button)
    if self.host.fighting() then return end
    local kind = button.kind
    local on
    if kind.rolls then
        on = kind.rolls(button)
    else
        local entries, lanes = kind.choices(button)
        on = Count(entries, lanes) + (kind.home and kind.home(button) and 1 or 0) > 1
    end
    if button.wheelOn == on then return end
    button.wheelOn = on
    button:EnableMouseWheel(on)
end

function Job:Repaint(button)
    button.kind.paint(button)
    if self.owner == button then self:Mark() end
    self.host.retip(button)
end

function Job:Drop()
    local button = self.picker
    if not button then return end
    self.picker, self.pickKey, self.due = false, false, false
    if button.kind.pause then self.host.pause(button, false) end
end

function Job:Settle()
    local button, key = self.picker, self.pickKey
    if not button then return end
    self:Drop()
    button.kind.choose(button, key)
    self:Repaint(button)
end

function Job:Wait()
    self.due = self.host.now() + Controls.PAUSE
    self.host.pause(self.picker, true)
    if self.timing then return end
    self.timing = true
    self.host.after(Controls.PAUSE, self.onTick)
end

function Job:Tick()
    self.timing = false
    if not self.due then return end
    local left = self.due - self.host.now()
    if left > TIMER_SLACK then
        self.timing = true
        self.host.after(left, self.onTick)
        return
    end
    self:Settle()
end

function Job:Roll(button, delta)
    local kind = button.kind
    if kind.turned then
        kind.turned(button)
        self:Repaint(button)
        return
    end
    if self.picker and self.picker ~= button then self:Settle() end
    local current = kind.current(button)
    local key = Controls.Step(kind, button, self:Picked(button) or current, delta)
    if key == nil then return end
    if kind.keep then
        kind.keep(button, key)
    elseif key == current then
        self:Drop()
    else
        self.picker, self.pickKey = button, key
        if kind.pause then self:Wait() end
    end
    self:Repaint(button)
end

function Job:Clicked(button, mouse, down)
    local kind = button.kind
    if down and kind.secure then return end
    if mouse == "RightButton" then
        if self.pinned and self.owner == button then
            self:Close()
        else
            self:Open(button, true)
        end
        return
    end
    if mouse == "MiddleButton" then
        if kind.middle then kind.middle(button) end
        return
    end
    if kind.save and mouse == "LeftButton" and IsShiftKeyDown() then
        kind.save(button)
    elseif kind.click then
        local key = self:Picked(button)
        if key and not kind.pause then self:Drop() end
        kind.click(button, key)
    end
    self.host.retip(button)
end

function Job:Enter(button)
    local kind, host = button.kind, self.host
    host.enter(button)
    self:Wheel(button)
    kind.tip(button)
    if self.pinned then return end
    if host.hovers() and not self:Locked(kind) then
        self:Open(button, false)
    else
        self:Close()
    end
end

function Job:Leave(button)
    self.host.leave(button)
    if self.picker == button and not button.kind.pause then
        self:Drop()
        button.kind.paint(button)
    end
end

function Job:Gone(button)
    if self.owner == button and not self.list:IsMouseOver() then self:Close() end
end

function Job:Idle(elapsed)
    local list, owner = self.list, self.owner
    if list:IsMouseOver() or (owner:IsVisible() and owner:IsMouseOver()) then
        self.idle = 0
        return
    end
    self.idle = self.idle + elapsed
    if self.idle > Controls.LINGER then self:Close() end
end

function Job:Outside()
    if self.list:IsMouseOver() or self.owner:IsMouseOver() then return end
    self:Close()
end

function Job:Close()
    if not self.shown then return end
    local list = self.list
    if self.pinned then list:UnregisterEvent("GLOBAL_MOUSE_DOWN") else list:SetScript("OnUpdate", nil) end
    self.shown, self.pinned, self.owner = false, false, false
    list:Hide()
    self.host.rest()
end

function Job:CloseHover()
    if not self.pinned then self:Close() end
end

function Job:Reset()
    local button = self.picker
    self:Drop()
    self:Close()
    self.stale = true
    if button then button.kind.paint(button) end
end

function Job:Choose(tile)
    local button = self.owner
    local kind = button.kind
    if self:Locked(kind) then
        kind.refuse()
        return
    end
    local entry = tile.entry
    if self.picker == button then self:Drop() end
    self:Close()
    kind.choose(button, kind.key(entry), entry)
    kind.paint(button)
end

function Job:Act(action)
    local button = self.owner
    self:Close()
    action.run(button)
end

function Job:Mark()
    local button = self.owner
    local kind, host = button.kind, self.host
    local current = self:Picked(button) or kind.current(button)
    for index = 1, self.count do
        local tile = self.tiles[index]
        host.mark(tile, kind.key(tile.entry) == current)
    end
    if self.locked or not kind.actions then return end
    for index, spec in ipairs(kind.actions) do
        if type(spec.text) == "function" then host.actionText(self.buttons[index], spec.text(button)) end
    end
end

function Job:Cool()
    if not self.shown then return end
    local cool = self.owner.kind.cool
    if not cool then return end
    for index = 1, self.count do cool(self.tiles[index]) end
end

function Job:Tile(index)
    local tile = self.tiles[index]
    if not tile then
        tile = self.host.tile(self.list)
        tile:SetScript("OnClick", self.onTile)
        self.tiles[index] = tile
    end
    return tile
end

function Job:Action(index)
    local action = self.buttons[index]
    if not action then
        action = self.host.action(self.list)
        action:SetScript("OnClick", self.onAction)
        self.buttons[index] = action
    end
    return action
end

function Job:Title(kind, button)
    local title = self.title
    local text = kind.title and kind.title(button)
    if not text then
        if title then title:Hide() end
        return 0, 0
    end
    if not title then
        title = self.host.title(self.list)
        self.title = title
    end
    local wide = self.host.actionText(title, text)
    title:ClearAllPoints()
    if self.vertical then
        title:SetPoint("TOPLEFT", self.list, "TOPLEFT", Controls.PAD, -Controls.PAD / 2)
    else
        title:SetPoint("TOP", self.list, "TOP", 0, -Controls.PAD / 2)
    end
    title:Show()
    return Controls.ACTION_HEIGHT, wide
end

function Job:Lay(button, entries, lanes, longest)
    local kind, host, list = button.kind, self.host, self.list
    local size, vertical, locked, pad = self.size, self.vertical, self.locked, Controls.PAD
    local count, step = self.count, size + pad
    local actions = not locked and kind.actions or NONE
    local head, widest = self:Title(kind, button)
    local foot = #actions * Controls.ACTION_HEIGHT
    local shift = vertical and (foot - head) / 2 or 0
    for index, spec in ipairs(actions) do
        local action = self:Action(index)
        action.run = spec.run
        widest = math_max(widest, host.actionText(action, type(spec.text) == "function" and spec.text(button) or spec.text))
        action:ClearAllPoints()
        if vertical then
            action:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", pad, pad / 2 + (#actions - index) * Controls.ACTION_HEIGHT)
        else
            action:SetPoint("TOP", list, "TOP", 0, -pad / 2 - head - (index - 1) * Controls.ACTION_HEIGHT)
        end
        action:Show()
    end
    for index = #actions + 1, #self.buttons do self.buttons[index]:Hide() end

    for index = 1, count do
        local entry, tile = entries[index], self:Tile(index)
        local offset = pad + ((entry.along or index) - 1) * step
        local across = ((lanes - 1) / 2 - ((entry.lane or 1) - 1)) * step
        tile.entry = entry
        host.resize(tile, size, kind.split == true)
        tile:ClearAllPoints()
        if vertical then
            tile:SetPoint("LEFT", list, "LEFT", offset, across + shift)
        else
            tile:SetPoint("BOTTOM", list, "BOTTOM", -across, offset)
        end
        tile:Show()
        kind.fill(tile, entry, locked)
    end
    for index = count + 1, #self.tiles do self.tiles[index]:Hide() end

    local along = count > 0 and pad + (longest or count) * step or pad
    local thick = count > 0 and lanes * step + pad or pad
    if vertical then
        list:SetSize(math_max(along, widest + pad * 2), thick + foot + head)
    else
        list:SetSize(math_max(thick, widest + pad * 2), along + foot + head)
    end
    list.notch:ClearAllPoints()
    list.notch:SetPoint("CENTER", list, vertical and "LEFT" or "BOTTOM", 0, shift)
    self.foot = shift
end

function Job:Place(button)
    local list, gap = self.list, Controls.GAP
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, bottom, width, height = button:GetRect()
    list:ClearAllPoints()
    if self.vertical then
        list:SetPoint("LEFT", UIParent, "BOTTOMLEFT", (left + width) * scale + gap, (bottom + height / 2) * scale - self.foot)
    else
        list:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (left + width / 2) * scale, (bottom + height) * scale + gap)
    end
end

function Job:Open(button, pinned)
    local kind, host = button.kind, self.host
    local entries, lanes, longest = kind.choices(button)
    lanes = lanes or 1
    local count, locked = Count(entries, lanes), self:Locked(kind)
    if count == 0 then
        if pinned and kind.none then kind.none() end
        if not pinned or locked or not kind.actions then
            self:Close()
            return
        end
    end
    if not self.list then
        self.list = host.list()
        self.list:SetScript("OnEvent", self.onMouse)
    end
    local list = self.list
    local size, vertical = host.size(button)
    size = math_floor(size * Controls.RATIO + 0.5)
    if self.stale or self.laid ~= button or self.size ~= size or self.vertical ~= vertical or self.locked ~= locked then
        self.count, self.size, self.vertical, self.locked = count, size, vertical, locked
        self:Lay(button, entries, lanes, longest)
        self.laid, self.stale = button, false
    elseif kind.cool then
        for index = 1, count do kind.cool(self.tiles[index]) end
    end
    self:Place(button)
    self.owner, self.idle = button, 0
    self:Mark()
    if not self.shown or self.pinned ~= pinned then
        host.pinned(list, pinned)
        if pinned then
            list:SetScript("OnUpdate", nil)
            list:RegisterEvent("GLOBAL_MOUSE_DOWN")
        else
            if self.pinned then list:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
            list:SetScript("OnUpdate", self.onIdle)
        end
    end
    self.shown, self.pinned = true, pinned
    list:Show()
end

function Job:Stale()
    self.stale = true
end

function Job:Refresh()
    local button = self.picker
    if button then
        local kind, key = button.kind, self.pickKey
        local entries, lanes = kind.choices(button)
        local found = kind.home and kind.home(button) == key
        for index = 1, Count(entries, lanes) do
            if kind.key(entries[index]) == key then found = true end
        end
        if not found then
            self:Drop()
            kind.paint(button)
        end
    end
    if self.shown then
        self.stale = true
        self:Open(self.owner, self.pinned)
    end
end

function Job:Combat(fighting)
    self.fighting = fighting
    local owner = self.owner
    if not owner or not owner.kind.combatLock then return end
    if fighting and not self.pinned then
        self:Close()
    else
        self:Open(owner, self.pinned)
    end
end
