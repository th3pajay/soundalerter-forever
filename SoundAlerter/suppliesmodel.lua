SA_SuppliesModel = {}

do
    local Model = SA_SuppliesModel

    Model.SLOTS = {
        { key = "flask", kind = "flask" },
        { key = "elixir_attack", kind = "elixir_attack" },
        { key = "elixir_spell", kind = "elixir_spell" },
        { key = "elixir_defence", kind = "elixir_defence" },
        { key = "elixir_regen", kind = "elixir_regen" },
        { key = "fed", kind = "fed" },
        { key = "stone_main", kind = "stone", hand = "main", name = "Main hand oil or stone" },
        { key = "stone_off", kind = "stone", hand = "off", name = "Off hand oil or stone" },
        { key = "scroll", kind = "scroll" },
        { key = "special", kind = "special" },
    }

    Model.MOMENTS = {
        { key = "flight", name = "Flight path ends", why = "Landed", world = true },
        { key = "zone", name = "Enter a new zone", why = "New zone", world = true },
        { key = "resurrect", name = "Resurrect", why = "Back alive", world = true },
        { key = "leave", name = "Leave an inn or city", why = "Heading out", world = true },
        { key = "queue", name = "Dungeon queue pops", why = "Queue ready" },
        { key = "summon", name = "You get a summon", why = "Summon" },
        { key = "group", name = "Join a group", why = "Joined a group" },
        { key = "auction", name = "Auction house", list = "Buy here" },
        { key = "bank", name = "Bank", list = "Take from the bank" },
        { key = "vendor", name = "Vendor", list = "Sold here" },
        { key = "mail", name = "Mailbox", list = "Missing from your bags" },
    }
    Model.MOMENT = {}
    for _, moment in ipairs(Model.MOMENTS) do Model.MOMENT[moment.key] = moment end
    local WORLD = { fed = true, stone_main = true }

    local TAIL = { "hp", "armor", "sta", "hp5", "avoid" }
    local WANTS = {
        WARRIOR = { "str", "agi", "ap", "crit", "weapon", "proc" },
        ROGUE = { "agi", "ap", "str", "crit", "weapon", "proc" },
        HUNTER = { "agi", "ap", "crit", "weapon", "int", "mp5", "mana" },
        MAGE = { "sp", "fire", "frost", "arcane", "int", "mana", "mp5", "crit", "spi", "heal" },
        WARLOCK = { "sp", "shadow", "fire", "int", "mana", "crit", "spi", "mp5", "heal" },
        PRIEST = { "heal", "sp", "shadow", "holy", "int", "mana", "mp5", "spi", "crit" },
        DRUID = { "agi", "str", "ap", "heal", "sp", "nature", "arcane", "int", "mana", "mp5", "spi", "crit", "weapon" },
        PALADIN = { "str", "ap", "heal", "sp", "holy", "int", "mana", "mp5", "agi", "crit", "weapon", "spi" },
        SHAMAN = { "str", "agi", "ap", "sp", "nature", "heal", "int", "mana", "mp5", "crit", "weapon", "spi" },
    }
    local ATTACK = { WARRIOR = true, ROGUE = true, HUNTER = true, DRUID = true, PALADIN = true, SHAMAN = true }
    local SPELL = { MAGE = true, WARLOCK = true, PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }
    local OWN_IMBUE = { ROGUE = true, SHAMAN = true }
    for _, stats in pairs(WANTS) do
        for index = 1, #TAIL do stats[#stats + 1] = TAIL[index] end
    end

    local catalog

    local function ParseKind(spec, position, buffs)
        local kind = { key = spec.key, name = spec.name, icon = spec.icon, stats = {}, order = {}, items = {} }
        for stat, rows in spec.rows:gmatch("(%w+)=([^;]+)") do
            local list = {}
            for id, level, value, last in rows:gmatch("(%d+):(%d+):(%d+):(%d+)") do
                local item = { id = tonumber(id), level = tonumber(level), value = tonumber(value), stat = stat }
                if spec.key == "stone" then
                    item.mask = tonumber(last)
                else
                    buffs[tonumber(last)] = position
                end
                list[#list + 1] = item
                kind.items[item.id] = item
            end
            kind.stats[stat] = list
            kind.order[#kind.order + 1] = stat
        end
        return kind
    end

    function Model.Catalog()
        if catalog then return catalog end
        local kinds, byKey, buffs, eating = {}, {}, {}, {}
        for position, spec in ipairs(SA_ConsumableData.BUFFS) do
            local kind = ParseKind(spec, position, buffs)
            kinds[position], byKey[spec.key] = kind, kind
            kind.position = position
        end
        for id in SA_ConsumableData.EATING:gmatch("%d+") do eating[tonumber(id)] = true end
        catalog = { kinds = kinds, byKey = byKey, buffs = buffs, eating = eating }
        return catalog
    end

    function Model.SlotName(slot)
        return slot.name or Model.Catalog().byKey[slot.kind].name
    end

    function Model.WantedByDefault(slotKey, class)
        if slotKey == "flask" or slotKey == "fed" then return true end
        if slotKey == "elixir_attack" then return ATTACK[class] == true end
        if slotKey == "elixir_spell" then return SPELL[class] == true end
        if slotKey == "stone_main" then return not OWN_IMBUE[class] end
        return false
    end

    function Model.Wanted(slotKey, class, chosen, world)
        local choice = chosen[slotKey]
        if type(choice) == "boolean" then return choice end
        return (not world or WORLD[slotKey] == true) and Model.WantedByDefault(slotKey, class)
    end

    function Model.AnyWorld(moments)
        for index = 1, #Model.MOMENTS do
            local moment = Model.MOMENTS[index]
            if moment.world and moments[moment.key] ~= false then return true end
        end
        return false
    end

    local function Fits(mask, weapon)
        return mask == 0 or math.floor(mask / 2 ^ weapon) % 2 == 1
    end

    local function Usable(item, context, weapon)
        if item.level > context.level then return false end
        return item.mask == nil or (weapon ~= nil and Fits(item.mask, weapon))
    end

    function Model.Best(slot, context)
        local kind = Model.Catalog().byKey[slot.kind]
        local weapon = slot.hand and context.weapons[slot.hand] or nil
        local pick = kind.items[context.picks[slot.key] or 0]
        if pick and Usable(pick, context, weapon) then
            local count = context.count(pick.id)
            if count and count > 0 then return pick.id, count end
        end
        local unknown = false
        local wants = WANTS[context.class] or TAIL
        for index = 1, #wants do
            local list = kind.stats[wants[index]]
            for row = 1, list and #list or 0 do
                local item = list[row]
                if Usable(item, context, weapon) then
                    local count = context.count(item.id)
                    if count == nil then
                        unknown = true
                    elseif count > 0 then
                        return item.id, count
                    end
                end
            end
        end
        if unknown then return nil, nil end
        return nil, 0
    end

    local function Covered(slot, context)
        if slot.hand then
            if context.weapons[slot.hand] == nil then return true end
            return context.enchants[slot.hand]
        end
        if slot.kind == "fed" and context.eating then return true end
        if not context.readable then return nil end
        return context.have[Model.Catalog().byKey[slot.kind].position] == true
    end

    function Model.State(slot, context)
        local covered = Covered(slot, context)
        if covered == nil then return "unknown" end
        if covered then return "ok" end
        local id, count = Model.Best(slot, context)
        if id then return "use", id, count end
        if count == nil then return "unknown" end
        return "none"
    end

    local Carried

    function Model.Evaluate(context, out)
        local n = 0
        for index = 1, #Model.SLOTS do
            local slot = Model.SLOTS[index]
            if Model.Wanted(slot.key, context.class, context.chosen, context.world) then
                n = n + 1
                local entry = out[n] or {}
                out[n] = entry
                entry.slot = slot
                entry.state, entry.id, entry.count = Model.State(slot, context)
                entry.bank = entry.state == "none" and context.banked and Carried(slot, Model.Catalog().byKey[slot.kind], context, context.banked) or nil
            end
        end
        for index = #out, n + 1, -1 do out[index] = nil end
        return out, n
    end

    function Carried(slot, kind, context, read)
        local wants, total = WANTS[context.class] or TAIL, 0
        local pick = kind.items[context.picks[slot.key] or 0]
        if pick and pick.level <= context.level then
            local listed = false
            for index = 1, #wants do listed = listed or wants[index] == pick.stat end
            if not listed then
                total = read(pick.id)
                if total == nil then return nil end
            end
        end
        for index = 1, #wants do
            local list = kind.stats[wants[index]]
            for row = 1, list and #list or 0 do
                local item = list[row]
                if item.level <= context.level then
                    local count = read(item.id)
                    if count == nil then return nil end
                    total = total + count
                end
            end
        end
        return total
    end

    function Model.Choices(slot, context, out)
        local kind = Model.Catalog().byKey[slot.kind]
        local weapon = slot.hand and context.weapons[slot.hand] or nil
        local wants = WANTS[context.class] or TAIL
        local n = 0
        local function Add(list)
            for row = 1, list and #list or 0 do
                local item = list[row]
                local count = Usable(item, context, weapon) and context.count(item.id) or 0
                if count > 0 then
                    n = n + 1
                    local entry = out[n] or {}
                    out[n] = entry
                    entry.id, entry.count = item.id, count
                end
            end
        end
        for index = 1, #wants do Add(kind.stats[wants[index]]) end
        for position = 1, #kind.order do
            local stat, wanted = kind.order[position], false
            for index = 1, #wants do wanted = wanted or wants[index] == stat end
            if not wanted then Add(kind.stats[stat]) end
        end
        for index = #out, n + 1, -1 do out[index] = nil end
        return out
    end

    function Model.Items()
        local list = {}
        for _, kind in ipairs(Model.Catalog().kinds) do
            for id in pairs(kind.items) do list[#list + 1] = id end
        end
        return list
    end

    function Model.Short(context, targets, out)
        local n, unknown, last = 0, false, nil
        for index = 1, #Model.SLOTS do
            local slot = Model.SLOTS[index]
            if slot.kind ~= last and (Model.Wanted(slot.key, context.class, context.chosen) or context.also and Model.Wanted(slot.key, context.class, context.also, true)) then
                last = slot.kind
                local kind = Model.Catalog().byKey[slot.kind]
                local total, target = Carried(slot, kind, context, context.count), targets[slot.kind] or 1
                if total == nil then
                    unknown = true
                elseif total < target then
                    n = n + 1
                    local entry = out[n] or {}
                    out[n] = entry
                    entry.kind, entry.count, entry.target = kind, total, target
                    entry.bank = context.banked and Carried(slot, kind, context, context.banked) or nil
                end
            end
        end
        for index = #out, n + 1, -1 do out[index] = nil end
        return out, n, unknown
    end

    local function Useful(item, context)
        if item.level > context.level then return false end
        local wants = WANTS[context.class] or TAIL
        for index = 1, #wants do
            if wants[index] == item.stat then return true end
        end
        for _, id in pairs(context.picks) do
            if id == item.id then return true end
        end
        return false
    end

    local function SoldKind(kind, context, sold)
        for id in pairs(sold) do
            local item = kind.items[id]
            if item and Useful(item, context) then return true end
        end
        return false
    end

    function Model.Sold(list, count, context, sold)
        local n = 0
        for index = 1, count do
            if SoldKind(list[index].kind, context, sold) then
                n = n + 1
                list[n], list[index] = list[index], list[n]
            end
        end
        return n
    end
end
