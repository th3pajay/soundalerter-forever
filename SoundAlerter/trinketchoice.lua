local Model = SA_TrinketModel

local Choice = {}
Choice.__index = Choice

function Choice.New(game)
    return setmetatable({ game = game, states = {} }, Choice)
end

function Choice:State(key)
    local state = self.states[key]
    if not state then
        state = { ids = Model.Consumables().byKey[key].ids, list = {}, flyout = {}, signature = false, shown = false, pending = false, fresh = false }
        self.states[key] = state
    end
    return state
end

function Choice:Best(key)
    return Model.ResolveActive(self.game.saved(key) or 0, self:State(key).ids, self.game.counts())
end

function Choice:Shown(key)
    return self:State(key).shown or self:Best(key)
end

function Choice:Waiting(key)
    return self:State(key).pending or nil
end

function Choice:Target(key)
    return self:Waiting(key) or self:Shown(key)
end

function Choice:Plan(key)
    local state, chosen = self:State(key), self:Best(key)
    local list, count, start = Model.CycleList(state.ids, self.game.counts(), chosen, state.list)
    local signature = table.concat(list, ",") .. ":" .. start .. ":" .. chosen
    if signature == state.signature then return nil end
    state.signature = signature
    state.shown = count > 0 and list[start] or chosen
    return list, count, start, state.shown
end

function Choice:Pick(key, id)
    local state = self:State(key)
    if self.game.fighting() then
        state.pending = id
        return false
    end
    state.pending = false
    self.game.save(key, id)
    return true
end

function Choice:Settle()
    for key, state in pairs(self.states) do
        local id = state.pending
        if id then
            state.pending = false
            self.game.save(key, id)
        end
    end
end

function Choice:Turn(key, index)
    local state = self:State(key)
    state.pending = false
    local id = state.list[index]
    if not id or id == state.shown then return nil end
    state.shown = id
    self.game.turned(key, id)
    return id
end

function Choice:List(key)
    local state = self:State(key)
    if not state.fresh then
        Model.ConsumableFlyout(state.ids, self.game.counts(), state.flyout)
        state.fresh = true
    end
    return state.flyout
end

function Choice:Stale()
    for _, state in pairs(self.states) do state.fresh = false end
end

function Choice:Reset()
    for _, state in pairs(self.states) do state.pending, state.signature, state.shown = false, false, false end
end

SA_TrinketChoice = Choice
