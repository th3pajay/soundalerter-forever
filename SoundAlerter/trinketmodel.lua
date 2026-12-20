SA_TrinketModel = {}

local Model = SA_TrinketModel

Model.TOP, Model.BOTTOM = 13, 14
Model.SLOTS = { 13, 14 }
Model.SET_COUNT = 3
Model.FLYOUT_MAX = 12
Model.FADE_TIME = 0.4
Model.READY_MIN = 30
Model.ORIENTATIONS = { { "vertical", "Vertical" }, { "horizontal", "Horizontal" } }

local ipairs, table_sort = ipairs, table.sort

function Model.Other(slot)
    return slot == 13 and 14 or 13
end

Model.DIVIDER_GAP = 5

Model.GROUPS = { "gear", "consumables", "kit" }
Model.WHERE = { { "main", "Main bar" }, { "own", "Own bar" } }
Model.RULES = { { "shown", "Shown" }, { "main", "With the main bar" }, { "hidden", "Hidden" } }

local function Listed(list, value)
    for _, option in ipairs(list) do
        if option[1] == value then return true end
    end
    return false
end

local GROUP_FIELDS = { where = Model.WHERE, ooc = Model.RULES, ic = Model.RULES, orientation = Model.ORIENTATIONS }

function Model.ValidSetting(path, value)
    local field = path:match("^groups%.%a+%.(%a+)$")
    local list = field and GROUP_FIELDS[field]
    if list then return Listed(list, value) end
    if path == "orientation" then return Listed(Model.ORIENTATIONS, value) end
    return true
end

function Model.Own(groups, name)
    local group = groups and groups[name]
    return group ~= nil and group.where == "own"
end

local function Place(main, own, groups, name, keys)
    if #keys == 0 then return end
    if Model.Own(groups, name) then own[name] = keys else main[#main + 1] = keys end
end

function Model.Segments(settings, gearShown, weaponShown)
    local trinkets = settings.swapOrder and { 14, 13 } or { 13, 14 }
    if weaponShown then trinkets[#trinkets + 1] = "weapon" end
    local gear = {}
    if settings.showSet then gear[#gear + 1] = "set" end
    if gearShown then gear[#gear + 1] = "gear" end
    local kinds = {}
    if settings.consumables then
        local switches = settings.consumableKinds
        for _, key in ipairs(Model.Consumables().keys) do
            if not switches or switches[key] ~= false then kinds[#kinds + 1] = key end
        end
    end
    local main, own = { trinkets }, {}
    Place(main, own, settings.groups, "gear", gear)
    Place(main, own, settings.groups, "consumables", kinds)
    return main, own
end

function Model.Layout(orientation, size, spacing, segments)
    local offsets, dividers = {}, {}
    local step, gap, cursor = size + spacing, Model.DIVIDER_GAP, 0
    local horizontal = orientation == "horizontal"
    for index, keys in ipairs(segments) do
        if index > 1 then
            dividers[#dividers + 1] = cursor - spacing / 2 + gap / 2
            cursor = cursor + gap
        end
        for _, key in ipairs(keys) do
            offsets[key] = horizontal and { cursor, 0 } or { 0, -cursor }
            cursor = cursor + step
        end
    end
    local length = math.max(size, cursor - spacing)
    if horizontal then return offsets, length, size, dividers end
    return offsets, size, length, dividers
end

function Model.Flyout(bagItems)
    local seen, list = {}, {}
    for _, item in ipairs(bagItems) do
        if not seen[item.id] then
            seen[item.id] = true
            list[#list + 1] = item
        end
    end
    table_sort(list, function(a, b)
        local an, bn = a.name or "", b.name or ""
        if an ~= bn then return an < bn end
        return a.id < b.id
    end)
    for index = #list, Model.FLYOUT_MAX + 1, -1 do list[index] = nil end
    return list
end

function Model.Effective(pending, equipped, slot)
    return pending and pending[slot] or equipped[slot]
end

function Model.Request(pending, slot, id)
    local result = { [13] = pending and pending[13], [14] = pending and pending[14] }
    result[slot] = id
    return result
end

function Model.Swap(pending, equipped)
    local top, bottom = Model.Effective(pending, equipped, 13), Model.Effective(pending, equipped, 14)
    if top == nil and bottom == nil then return pending end
    return { [13] = bottom, [14] = top }
end

function Model.FromSet(set)
    if not Model.SetFilled(set) then return nil end
    return { [13] = set[13], [14] = set[14] }
end

function Model.Prune(pending, equipped, owned)
    if not pending then return nil end
    local kept = false
    for _, slot in ipairs(Model.SLOTS) do
        local id = pending[slot]
        if id and not (owned[id] or equipped[13] == id or equipped[14] == id) then
            pending[slot] = nil
        elseif id then
            kept = true
        end
    end
    return kept and pending or nil
end

local function PutStep(steps, count, slot, id)
    local step = steps[count]
    if step then
        step.slot, step.id = slot, id
    else
        steps[count] = { slot = slot, id = id }
    end
    return count
end

function Model.Plan(pending, equipped, steps)
    steps = steps or {}
    local count = 0
    if pending then
        local top, bottom = pending[13], pending[14]
        if top and bottom and top ~= bottom and top == equipped[14] and bottom == equipped[13] then
            count = PutStep(steps, 1, 13, top)
        else
            for _, slot in ipairs(Model.SLOTS) do
                local id = pending[slot]
                if id and id ~= equipped[slot] then count = PutStep(steps, count + 1, slot, id) end
            end
        end
    end
    for index = #steps, count + 1, -1 do steps[index] = nil end
    return steps
end

function Model.Waiting(pending, equipped)
    if not pending then return false end
    local top, bottom = pending[13], pending[14]
    return (top ~= nil and top ~= equipped[13]) or (bottom ~= nil and bottom ~= equipped[14])
end

function Model.SetFilled(set)
    return type(set) == "table" and (set[13] ~= nil or set[14] ~= nil)
end

function Model.SetLabel(index)
    return "S" .. index
end

function Model.Named(name)
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

function Model.GearTarget(main, alt, wearing, pending)
    main, alt = Model.Named(main), Model.Named(alt)
    if not main then return nil end
    local current = Model.Named(pending) or Model.Named(wearing)
    if current == main and alt and alt ~= main then return alt end
    return main
end

function Model.GearWorn(sets, main, alt)
    local best, bestRank
    for _, set in ipairs(sets) do
        if set.equipped or set.worn * 2 > set.total then
            local rank = (set.equipped and 1000 or 0) + set.worn * 4
            if set.name == main then rank = rank + 2 elseif set.name == alt then rank = rank + 1 end
            if not best or rank > bestRank then best, bestRank = set, rank end
        end
    end
    return best
end

function Model.GearLabel(name)
    name = Model.Named(name)
    if not name then return "" end
    local label, count = "", 0
    for char in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if count == 3 then break end
        label, count = label .. char, count + 1
    end
    return label
end

Model.MAIN_HAND, Model.OFF_HAND = 16, 17
Model.WEAPON_SLOTS = {
    INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16,
    INVTYPE_WEAPONOFFHAND = 17, INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17,
}
Model.WEAPON_NAMES = { "DPS", "Healing" }
local WEAPON_LABELS = { "DPS", "HEAL" }
local WEAPON_LETTERS = { "N", "H" }
local WEAPON_WORD_MIN = 30

function Model.PairFilled(pair)
    return type(pair) == "table" and pair[16] ~= nil
end

function Model.PairFrom(main, off)
    if not main then return nil end
    return { [16] = main, [17] = off }
end

function Model.PairWorn(weaponPairs, main, off)
    if not main then return nil end
    for index = 1, 2 do
        local pair = weaponPairs[index]
        if Model.PairFilled(pair) and pair[16] == main and (pair[17] == nil or pair[17] == off) then return index end
    end
    return nil
end

function Model.ArmWorn(weaponPairs, worn)
    if worn then return worn end
    return Model.PairFilled(weaponPairs[1]) and 2 or 1
end

function Model.WeaponMacro(pair)
    if not Model.PairFilled(pair) then return nil end
    local macro = "/equipslot 16 item:" .. pair[16]
    if pair[17] then macro = macro .. "\n/equipslot 17 item:" .. pair[17] end
    return macro
end

function Model.SaveTarget(weaponPairs, main, off, last)
    local worn = Model.PairWorn(weaponPairs, main, off)
    if worn then return worn end
    for index = 1, 2 do
        if not Model.PairFilled(weaponPairs[index]) then return index end
    end
    return last or 1
end

function Model.WeaponLabel(index, size)
    if size < WEAPON_WORD_MIN then return WEAPON_LETTERS[index] end
    return WEAPON_LABELS[index]
end

local function Available(id, owned, main, off)
    return id == nil or owned[id] or id == main or id == off
end

function Model.WeaponState(weaponPairs, main, off, owned)
    if not Model.PairFilled(weaponPairs[1]) and not Model.PairFilled(weaponPairs[2]) then
        return "unsaved", nil, nil
    end
    local worn = Model.PairWorn(weaponPairs, main, off)
    if not worn then return "other", nil, nil end
    local nextIndex = 3 - worn
    local pair = weaponPairs[nextIndex]
    if not Model.PairFilled(pair) then return "ready", worn, nil end
    if not (Available(pair[16], owned, main, off) and Available(pair[17], owned, main, off)) then
        return "missing", worn, nextIndex
    end
    return "ready", worn, nextIndex
end

function Model.WeaponFlyout(bagWeapons, weaponPairs)
    local mains, offs = {}, {}
    for _, item in ipairs(bagWeapons) do
        local list = item.equipSlot == 16 and mains or offs
        list[#list + 1] = item
    end
    mains, offs = Model.Flyout(mains), Model.Flyout(offs)
    local entries, lanes, saved = {}, 0, {}
    for index = 1, weaponPairs and 2 or 0 do
        local pair = weaponPairs[index]
        if Model.PairFilled(pair) then saved[#saved + 1] = { pair = index, id = pair[16] } end
    end
    for _, list in ipairs({ saved, mains, offs }) do
        if #list > 0 then
            lanes = lanes + 1
            for along, item in ipairs(list) do
                item.lane, item.along = lanes, along
                entries[#entries + 1] = item
            end
        end
    end
    return entries, lanes, math.max(#saved, #mains, #offs)
end

function Model.IdleAlpha(enabled, idleFor, delay, target)
    if not enabled or idleFor < delay then return 1 end
    local progress = (idleFor - delay) / Model.FADE_TIME
    if progress >= 1 then return target end
    local eased = 1 - (1 - progress) * (1 - progress)
    return 1 - (1 - target) * eased
end

function Model.ReadyTarget(enabled, duration, faded, shown, collapsed, waiting)
    if enabled ~= true or waiting or type(duration) ~= "number" or duration <= Model.READY_MIN then return nil end
    if shown then return not faded and "bar" or nil end
    return collapsed and "diamond" or nil
end

Model.CHARGED = {
    [4381] = "vanish", [18637] = "vanish", [260802] = "vanish",
    [10577] = "stay", [260806] = "stay", [260819] = "stay", [260820] = "stay", [260821] = "stay",
}

function Model.ChargeLook(id, charges)
    local kind = Model.CHARGED[id]
    if not kind or type(charges) ~= "number" then return nil end
    if charges <= 0 then return "0", "spent" end
    if charges == 1 then return kind == "vanish" and "1!" or "1", "last" end
    if charges == 2 then return "2", "low" end
    return tostring(charges), "plenty"
end

function Model.ChargeLine(text, format, none)
    if type(text) ~= "string" then return nil end
    if text == none then return 0 end
    local count = tonumber(text:match("^(%d+)"))
    if count and type(format) == "string" and text == format:format(count) then return count end
    return nil
end

local consumables

local function splitIDs(text, out)
    for id in text:gmatch("%d+") do out[#out + 1] = tonumber(id) end
    return out
end

function Model.Consumables()
    if consumables then return consumables end
    local data = SA_ConsumableData
    local list, byKey, categoryOf, keys = {}, {}, {}, {}
    for index, spec in ipairs(data.CATEGORIES) do
        local category = { key = spec.key, name = spec.name, icon = spec.icon, ids = splitIDs(data.ITEMS[spec.key], {}) }
        for _, id in ipairs(category.ids) do categoryOf[id] = spec.key end
        list[index], byKey[spec.key], keys[index] = category, category, spec.key
    end
    consumables = { list = list, byKey = byKey, categoryOf = categoryOf, keys = keys }
    return consumables
end

function Model.ResolveActive(saved, ids, counts)
    if saved ~= 0 and (counts[saved] or 0) > 0 then return saved end
    for _, id in ipairs(ids) do
        if (counts[id] or 0) > 0 then return id end
    end
    if saved ~= 0 then return saved end
    return ids[1]
end

function Model.CycleList(ids, counts, active, out)
    local count, start = 0, 1
    for _, id in ipairs(ids) do
        if (counts[id] or 0) > 0 then
            count = count + 1
            out[count] = id
            if id == active then start = count end
        end
    end
    for index = #out, count + 1, -1 do out[index] = nil end
    return out, count, start
end

function Model.ConsumableFlyout(ids, counts, out)
    local count = 0
    for pass = 1, 2 do
        for _, id in ipairs(ids) do
            if count >= Model.FLYOUT_MAX then break end
            local carried = (counts[id] or 0) > 0
            if carried == (pass == 1) then
                count = count + 1
                local entry = out[count] or {}
                entry.id, entry.count, entry.missing = id, counts[id] or 0, not carried
                out[count] = entry
            end
        end
    end
    for index = #out, count + 1, -1 do out[index] = nil end
    return out
end

local macros = {}

function Model.ConsumableMacro(id, key)
    local macro = macros[id]
    if not macro then
        macro = "/use item:" .. id
        if key == "weapon" then macro = macro .. "\n/use 16" end
        macros[id] = macro
    end
    return macro
end

function Model.Cooldown(start, duration, enable)
    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    if enable == false or enable == 0 or start <= 0 or duration <= 1.5 then return nil end
    return start, duration
end
