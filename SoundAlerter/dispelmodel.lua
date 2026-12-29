SA_DispelModel = {}

local Model = SA_DispelModel
local math_floor = math.floor

local CLASSES = {
    DRUID = { "Curse", "Poison" },
    MAGE = { "Curse" },
    PALADIN = { "Poison", "Disease", "Magic" },
    PRIEST = { "Magic", "Disease" },
    SHAMAN = { "Poison", "Disease" },
    WARLOCK = { "Magic" },
}

Model.TYPES = { "Curse", "Disease", "Magic", "Poison" }
Model.COLORS = {
    Curse = { 0.62, 0.56, 1 },
    Disease = { 0.85, 0.6, 0.28 },
    Magic = { 0.31, 0.68, 1 },
    Poison = { 0.2, 0.86, 0.32 },
}
Model.UNITS = { "player", "party1", "party2", "party3", "party4" }
Model.SPELL_CAP = 150
Model.LEARN_CAP = 300

local WATCHES = { both = { player = true, party = true }, you = { player = true }, party = { party = true } }

function Model.Removes(class) return CLASSES[class] end

function Model.Watches(watch, unit)
    local side = WATCHES[watch] or WATCHES.both
    return side[unit == "player" and "player" or "party"] == true
end

function Model.Learn(known, spell, kind)
    if type(spell) ~= "number" or not Model.COLORS[kind] or known[spell] then return false end
    local count = 0
    for _ in pairs(known) do count = count + 1 end
    if count >= Model.LEARN_CAP then return false end
    known[spell] = kind
    return true
end

local function learnedOf(known, kind)
    local list = {}
    for spell, its in pairs(known) do
        if its == kind then list[#list + 1] = spell end
    end
    table.sort(list)
    return list
end

local function take(out, kindOf, list, kind, room)
    for index = 1, #list do
        if room <= 0 then return end
        local spell = list[index]
        if not kindOf[spell] then
            kindOf[spell] = kind
            out[#out + 1] = spell
            room = room - 1
        end
    end
end

function Model.Plan(kinds, starter, known, cap)
    local out, kindOf = {}, {}
    cap = cap or Model.SPELL_CAP
    for _, kind in ipairs(kinds) do take(out, kindOf, learnedOf(known, kind), kind, cap - #out) end
    local share = math_floor((cap - #out) / #kinds)
    for _, kind in ipairs(kinds) do take(out, kindOf, starter[kind], kind, share) end
    for _, kind in ipairs(kinds) do take(out, kindOf, starter[kind], kind, cap - #out) end
    return out, kindOf
end

function Model.Heard(spells, muted)
    local heard = {}
    for index = 1, #spells do
        local spell = spells[index]
        if not muted[spell] then heard[spell] = true end
    end
    return heard
end

function Model.Groups(spells, kindOf, muted, nameOf)
    local groups, byName = {}, {}
    for index = 1, #spells do
        local spell = spells[index]
        local kind, name = kindOf[spell], nameOf(spell)
        if name then
            local key = kind .. name
            local group = byName[key]
            if not group then
                group = { name = name, kind = kind, spells = {}, on = false }
                byName[key] = group
                groups[#groups + 1] = group
            end
            group.spells[#group.spells + 1] = spell
            if not muted[spell] then group.on = true end
        end
    end
    table.sort(groups, function(a, b)
        if a.kind ~= b.kind then return a.kind < b.kind end
        return a.name < b.name
    end)
    return groups
end
