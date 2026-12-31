SA_CustomModel = {}

local Model = SA_CustomModel

Model.INVALID = "Invalid Spell ID"
Model.NAME_LIMIT = 64

Model.EVENTS = {
    { "SPELL_CAST_SUCCESS", "Cast success" },
    { "SPELL_CAST_START", "Cast start" },
    { "SPELL_AURA_APPLIED", "Aura applied" },
    { "SPELL_AURA_REMOVED", "Aura removed" },
    { "SPELL_INTERRUPT", "Interrupt" },
    { "SPELL_SUMMON", "Summon" },
    { "SPELL_DAMAGE", "Damage" },
}

Model.UNFIRED = { SPELL_SUMMON = true, SPELL_DAMAGE = true }

Model.UNIT_ORDER = { "any", "player", "target", "focus", "mouseover", "party", "arena", "custom" }

function Model.Options(labels, order)
    local options = {}
    for _, key in ipairs(order) do
        options[#options + 1] = { key, labels[key] or tostring(key) }
    end
    return options
end

local function trim(text)
    return ((text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

Model.RESOURCES = { { "health", "Health" }, { "mana", "Mana" }, { "rage", "Rage" }, { "energy", "Energy" }, { "combo", "Combo points" } }
Model.OTHER_RESOURCES = { { "health", "Health" }, { "mana", "Mana" } }
Model.POWER = { mana = 0, rage = 1, energy = 3, combo = 4 }
Model.POWER_EVENT = { MANA = "mana", RAGE = "rage", ENERGY = "energy", COMBO_POINTS = "combo" }
Model.PLAIN = { combo = true }
Model.UNITS = { { "player", "You" }, { "target", "Target" }, { "focus", "Focus" }, { "party", "Party 1-4" }, { "pet", "Pet" } }
Model.TOKENS = { player = { "player" }, target = { "target" }, focus = { "focus" }, pet = { "pet" }, party = { "party1", "party2", "party3", "party4" } }
Model.OPS = { { "below", "Below" }, { "above", "Above" }, { "between", "Between" } }
Model.COMBO_OPS = { { "below", "Below" }, { "above", "Above" }, { "between", "Between" }, { "exact", "Exactly" } }
Model.COMBAT = { { "any", "Any time" }, { "in", "In combat" }, { "out", "Out of combat" } }
Model.ZONES = { { "all", "Anywhere" }, { "world", "World" }, { "battleground", "Battlegrounds" }, { "arena", "Arenas" }, { "instance", "Dungeons" } }
Model.AURA_WANT = { { "up", "Is up" }, { "missing", "Is missing" } }
Model.ITEM_PICKS = { { "", "None" }, { "heal", "Healing potion" }, { "mana", "Mana potion" }, { "healthstone", "Healthstone" }, { "id", "Item ID" } }
Model.ITEM_WANT = { { "ready", "Is ready" }, { "cooldown", "Is not ready" } }
Model.ITEM_SOURCE = { heal = "heal", mana = "mana", healthstone = "conjured" }
Model.ITEM_ICONS = { heal = "Interface\\Icons\\INV_Potion_54", mana = "Interface\\Icons\\INV_Potion_76", healthstone = "Interface\\Icons\\INV_Stone_04" }
Model.ITEM_WORD = { heal = "a healing potion", mana = "a mana potion", healthstone = "a healthstone" }
Model.MANA_GEMS = { [5513] = true, [5514] = true, [8007] = true, [8008] = true, [22044] = true }
Model.ITEM_GCD = 1.5
Model.POTION_NAME = "Potion reminder"
Model.SHOW_FOR_MAX = 30
Model.MAX_CHECKS = 2
Model.MAX_RAMP = 50
Model.COMBO_MAX = 5
Model.DURATION = 3
Model.GLOW_STRENGTH = 85
Model.GLOW_SIDES = { { "glowTop", "Top", "top" }, { "glowBottom", "Bottom", "bottom" }, { "glowLeft", "Left", "left" }, { "glowRight", "Right", "right" } }
Model.ICONS = {
    health = "Interface\\Icons\\INV_Potion_54",
    mana = "Interface\\Icons\\INV_Potion_76",
    rage = "Interface\\Icons\\Ability_Racial_BloodRage",
    energy = "Interface\\Icons\\Ability_Rogue_Sprint",
    combo = "Interface\\Icons\\Ability_Rogue_Eviscerate",
}

local EPS = 0.000001
local UNIT_SET, OP_SET, COMBAT_SET, ZONE_SET = {}, {}, {}, {}
for _, entry in ipairs(Model.UNITS) do UNIT_SET[entry[1]] = entry[2] end
for _, entry in ipairs(Model.COMBO_OPS) do OP_SET[entry[1]] = true end
for _, entry in ipairs(Model.COMBAT) do COMBAT_SET[entry[1]] = true end
for _, entry in ipairs(Model.ZONES) do ZONE_SET[entry[1]] = true end

local function color(r, g, b) return { r = r, g = g, b = b } end

function Model.NewAlert(name, everything)
    return {
        name = name,
        kind = "spell",
        enabled = true,
        spellid = "",
        spellname = "",
        playSound = true,
        soundfilepath = name .. ".[ogg/mp3/wav]",
        chatAlert = false,
        chatalerttext = "",
        acceptSpellName = false,
        sourceuidfilter = "any",
        destuidfilter = "any",
        sourcecustomname = "",
        destcustomname = "",
        eventtype = {
            SPELL_CAST_SUCCESS = true,
            SPELL_CAST_START = false,
            SPELL_AURA_APPLIED = false,
            SPELL_AURA_REMOVED = false,
            SPELL_INTERRUPT = false,
            SPELL_SUMMON = false,
        },
        sourcetypefilter = everything,
        desttypefilter = everything,
        visual = { badge = false, glow = false, icon = false },
        text = "",
        color = color(1, 0.49, 0.04),
        duration = Model.DURATION,
        order = 0,
    }
end

function Model.NewCheck(res)
    return { res = res or "health", op = "below", a = res == "combo" and 5 or 30, b = res == "combo" and 5 or 60, ramp = 0 }
end

function Model.NewResource(name)
    return {
        name = name,
        kind = "resource",
        enabled = true,
        unit = "player",
        checks = { Model.NewCheck("health") },
        combat = "any",
        zone = "all",
        form = 0,
        aura = "",
        auraWant = "up",
        item = "",
        itemWant = "ready",
        showFor = 0,
        visual = { badge = true, glow = false, icon = false },
        text = "",
        color = color(1, 0.29, 0.24),
        duration = Model.DURATION,
        playSound = false,
        soundfilepath = name .. ".[ogg/mp3/wav]",
        chatAlert = false,
        chatalerttext = "",
        order = 0,
    }
end

function Model.NewPotionAlert(name)
    local alert = Model.NewResource(name)
    alert.checks[1].a = 20
    alert.combat = "in"
    alert.item, alert.itemWant = "heal", "ready"
    alert.visual = { badge = true, glow = false, icon = true }
    alert.text = "Use potion"
    alert.color = color(0.37, 0.83, 0.54)
    return alert
end

function Model.ItemKey(value)
    local text = trim(tostring(value or ""))
    if Model.ITEM_SOURCE[text] or text == "id" then return text end
    if text:match("^%d+$") and tonumber(text) > 0 then return text end
    return ""
end

function Model.ItemPick(item)
    if item == nil or item == "" then return "" end
    if Model.ITEM_SOURCE[item] then return item end
    return "id"
end

local groupIDs = {}

function Model.GroupIDs(key)
    local ids = groupIDs[key]
    if ids then return ids end
    local source = Model.ITEM_SOURCE[key]
    local data = SA_ConsumableData
    local text = source and data and data.ITEMS and data.ITEMS[source]
    if not text then return nil end
    ids = {}
    for id in text:gmatch("%d+") do
        id = tonumber(id)
        if not (key == "healthstone" and Model.MANA_GEMS[id]) then ids[#ids + 1] = id end
    end
    groupIDs[key] = ids
    return ids
end

function Model.ItemReady(count, start, duration, enable, now)
    if count == nil then return nil end
    if count <= 0 then return false end
    if start == nil or duration == nil then return nil end
    if enable == 0 then return false end
    if start <= 0 or duration <= Model.ITEM_GCD then return true end
    return start + duration <= now
end

function Model.ItemWake(start, duration, enable, now)
    if not start or not duration or enable == 0 or start <= 0 or duration <= Model.ITEM_GCD then return nil end
    local ends = start + duration
    if ends <= now then return nil end
    return ends
end

function Model.ItemStatus(name, count, ready, ends, enable, now)
    if count == nil then return "The game did not say how many you carry, so the alert stays hidden." end
    if count <= 0 then return "None in your bags." end
    local head = (name or "Item") .. " x" .. count .. ": "
    if ready == nil then return head .. "the game hides its cooldown, so the alert stays hidden." end
    if ready then return head .. "ready." end
    if enable == 0 then return head .. "ready again after combat." end
    return head .. "ready in " .. math.ceil((ends or now) - now) .. " s."
end

function Model.IsResource(alert)
    return alert ~= nil and alert.kind == "resource"
end

function Model.HasConditions(alert)
    return alert.combat ~= "any" or alert.zone ~= "all" or (alert.form or 0) ~= 0 or (alert.aura or "") ~= "" or (alert.item or "") ~= ""
end

function Model.TimedBy(alert)
    if not Model.IsResource(alert) then return nil end
    if Model.CanSound(alert) then return "rule" end
    if Model.HasConditions(alert) then return "condition" end
    return nil
end

function Model.ShowFor(alert)
    local seconds = alert.showFor or 0
    if seconds <= 0 or not Model.TimedBy(alert) then return nil end
    return seconds
end

function Model.Window(window, pass, now, seconds)
    if not pass then
        window.pass = false
        return false
    end
    if not window.pass then window.pass, window.ends = true, now + seconds end
    return now < window.ends
end

function Model.IsEnabled(alert)
    return alert ~= nil and alert.enabled ~= false
end

function Model.PlaysSound(alert)
    if alert.playSound == nil then return not alert.chatAlert end
    return alert.playSound and true or false
end

function Model.Hidden(alert)
    if not Model.IsResource(alert) then return false end
    for _, check in ipairs(alert.checks or {}) do
        if not Model.PLAIN[check.res] then return true end
    end
    return false
end

function Model.CanSound(alert)
    if not Model.IsResource(alert) then return true end
    return alert.unit == "player" and not Model.Hidden(alert)
end

function Model.ResourceOptions(unit)
    return unit == "player" and Model.RESOURCES or Model.OTHER_RESOURCES
end

function Model.OpOptions(res)
    return Model.PLAIN[res] and Model.COMBO_OPS or Model.OPS
end

function Model.Limit(res)
    return Model.PLAIN[res] and Model.COMBO_MAX or 100
end

local function clamp(value, low, high)
    value = tonumber(value) or low
    if value < low then return low end
    if value > high then return high end
    return value
end

function Model.FixCheck(check, unit)
    local allowed = false
    for _, entry in ipairs(Model.ResourceOptions(unit)) do
        if entry[1] == check.res then allowed = true end
    end
    if not allowed then check.res = "health" end
    if not OP_SET[check.op] or (check.op == "exact" and not Model.PLAIN[check.res]) then check.op = "below" end
    local limit = Model.Limit(check.res)
    check.a = clamp(check.a, 0, limit)
    check.b = clamp(check.b, check.a, limit)
    if Model.PLAIN[check.res] or check.op == "between" or check.op == "exact" then
        check.ramp = 0
    else
        check.ramp = clamp(check.ramp, 0, Model.MAX_RAMP)
    end
    return check
end

function Model.Normalize(alert)
    if alert.kind ~= "resource" then alert.kind = "spell" end
    if alert.playSound == nil then alert.playSound = not alert.chatAlert end
    if type(alert.visual) ~= "table" then alert.visual = {} end
    alert.text = alert.text or ""
    if type(alert.color) ~= "table" then alert.color = Model.IsResource(alert) and color(1, 0.29, 0.24) or color(1, 0.49, 0.04) end
    alert.duration = clamp(alert.duration or Model.DURATION, 1, 10)
    alert.glowStrength = clamp(alert.glowStrength or Model.GLOW_STRENGTH, 10, 100)
    for _, side in ipairs(Model.GLOW_SIDES) do
        if alert[side[1]] == nil then alert[side[1]] = true end
    end
    alert.soundfilepath = alert.soundfilepath or ""
    alert.chatalerttext = alert.chatalerttext or ""
    if not Model.IsResource(alert) then return alert end
    if not UNIT_SET[alert.unit] then alert.unit = "player" end
    if type(alert.checks) ~= "table" or #alert.checks == 0 then alert.checks = { Model.NewCheck("health") } end
    for index = #alert.checks, Model.MAX_CHECKS + 1, -1 do alert.checks[index] = nil end
    for _, check in ipairs(alert.checks) do Model.FixCheck(check, alert.unit) end
    if not COMBAT_SET[alert.combat] then alert.combat = "any" end
    if not ZONE_SET[alert.zone] then alert.zone = "all" end
    alert.form = tonumber(alert.form) or 0
    alert.aura = trim(alert.aura)
    if alert.auraWant ~= "missing" then alert.auraWant = "up" end
    alert.item = Model.ItemKey(alert.item)
    if alert.itemWant ~= "cooldown" then alert.itemWant = "ready" end
    alert.showFor = math.floor(clamp(alert.showFor or 0, 0, Model.SHOW_FOR_MAX))
    if not Model.CanSound(alert) then
        alert.playSound = false
        alert.chatAlert = false
    end
    return alert
end

function Model.SetUnit(alert, unit)
    if not UNIT_SET[unit] then return false end
    alert.unit = unit
    return Model.Normalize(alert) ~= nil
end

function Model.SetCheck(alert, index, field, value)
    local check = alert.checks and alert.checks[index]
    if not check then return false end
    check[field] = value
    if field == "res" then
        local limit = Model.Limit(value)
        if check.a > limit or check.b > limit then
            check.a, check.b = Model.NewCheck(value).a, Model.NewCheck(value).b
        end
    end
    if field == "a" and tonumber(value) and check.b < check.a then check.b = check.a end
    Model.Normalize(alert)
    return true
end

function Model.AddCheck(alert)
    if not Model.IsResource(alert) or #alert.checks >= Model.MAX_CHECKS then return false end
    local res = alert.unit == "player" and (alert.checks[1].res == "mana" and "energy" or "mana") or (alert.checks[1].res == "health" and "mana" or "health")
    alert.checks[#alert.checks + 1] = Model.NewCheck(res)
    Model.Normalize(alert)
    return true
end

function Model.RemoveCheck(alert, index)
    if not Model.IsResource(alert) or #alert.checks <= 1 or not alert.checks[index] then return false end
    table.remove(alert.checks, index)
    Model.Normalize(alert)
    return true
end

local function stepRange(low, high)
    if high <= 0 or low > 1 or high <= low then return "Step", { { 0, 0 } } end
    local points
    if low <= 0 then
        points = { { 0, 1 } }
    else
        points = { { 0, 0 }, { low, 1 } }
    end
    if high <= 1 then points[#points + 1] = { high, 0 } end
    return "Step", points
end

function Model.Points(check, comboMax)
    local op, a, b = check.op, check.a, check.b
    if Model.PLAIN[check.res] then
        local max = comboMax or Model.COMBO_MAX
        if max <= 0 then return "Step", { { 0, 0 } } end
        if op == "below" then return stepRange(-1, (a - 0.5) / max) end
        if op == "above" then return stepRange((a + 0.5) / max, 2) end
        if op == "exact" then b = a end
        return stepRange((a - 0.5) / max, (b + 0.5) / max)
    end
    local fa, fb, ramp = a / 100, b / 100, (check.ramp or 0) / 100
    if op == "between" then return stepRange(fa, fb + EPS) end
    if op == "above" then
        if ramp <= 0 then return stepRange(fa + EPS, 2) end
        if fa >= 1 then return "Step", { { 0, 0 } } end
        local points = fa > 0 and { { 0, 0 }, { fa, 0 } } or { { 0, 0 } }
        local top = fa + ramp
        points[#points + 1] = { top, 1 }
        if top < 1 then points[#points + 1] = { 1, 1 } end
        return "Linear", points
    end
    if ramp <= 0 then return stepRange(-1, fa) end
    if fa <= 0 then return "Step", { { 0, 0 } } end
    local low = fa - ramp
    local points
    if low <= 0 then
        points = { { 0, math.min(1, fa / ramp) }, { fa, 0 } }
    else
        points = { { 0, 1 }, { low, 1 }, { fa, 0 } }
    end
    if fa < 1 then points[#points + 1] = { 1, 0 } end
    return "Linear", points
end

function Model.Evaluate(kind, points, x)
    local count = #points
    if count == 0 then return 0 end
    if kind == "Step" then
        local y = points[1][2]
        for index = 1, count do
            if x >= points[index][1] then y = points[index][2] end
        end
        return y
    end
    if x <= points[1][1] then return points[1][2] end
    for index = 1, count - 1 do
        local left, right = points[index], points[index + 1]
        if x <= right[1] then
            local span = right[1] - left[1]
            if span <= 0 then return right[2] end
            return left[2] + (right[2] - left[2]) * (x - left[1]) / span
        end
    end
    return points[count][2]
end

function Model.Fraction(res, value, comboMax)
    if Model.PLAIN[res] then
        local max = comboMax or Model.COMBO_MAX
        return max > 0 and value / max or 0
    end
    return value / 100
end

function Model.Alpha(alert, values, comboMax)
    local alpha = 1
    for _, check in ipairs(alert.checks or {}) do
        local value = values[check.res]
        if value == nil then return nil end
        local kind, points = Model.Points(check, comboMax)
        alpha = alpha * Model.Evaluate(kind, points, Model.Fraction(check.res, value, comboMax))
    end
    return alpha
end

Model.HIDDEN = "hidden"

function Model.FiltersPass(alert, state)
    if alert.combat == "in" and not state.combat then return false end
    if alert.combat == "out" and state.combat then return false end
    if alert.zone ~= "all" and alert.zone ~= state.zone then return false end
    if alert.form ~= 0 and alert.form ~= state.form then return false end
    if alert.aura ~= "" then
        local up = state.auras and state.auras[alert.aura]
        if up == Model.HIDDEN then return false end
        if up ~= nil and (alert.auraWant == "missing") == up then return false end
    end
    local item = alert.item
    if item and item ~= "" then
        local ready = state.items and state.items[item]
        if ready == nil or (alert.itemWant == "cooldown") == ready then return false end
    end
    return true
end

function Model.BadgeText(alert, unitName)
    local text = alert.text ~= "" and alert.text or alert.name or ""
    if text:find("%name", 1, true) then
        text = text:gsub("%%name", (tostring(unitName or "Party"):gsub("%%", "%%%%")))
    end
    return text
end

local HIGHLIGHT = "|cffffd46b"
local function mark(text) return HIGHLIGHT .. text .. "|r" end

local WHOSE = { player = "your", target = "your target's", focus = "your focus's", pet = "your pet's", party = "a party member's" }
local RES_WORD = { health = "health", mana = "mana", rage = "rage", energy = "energy", combo = "combo points" }
local ZONE_WORD = { world = "in the world", battleground = "in battlegrounds", arena = "in arenas", instance = "in dungeons" }

function Model.CheckText(check)
    local unit = Model.PLAIN[check.res] and "" or "%"
    local text
    if check.op == "between" then
        text = "between " .. check.a .. unit .. " and " .. check.b .. unit
    elseif check.op == "exact" then
        text = "exactly " .. check.a
    else
        text = check.op .. " " .. check.a .. unit
        if (check.ramp or 0) > 0 then
            local edge = check.op == "below" and math.max(0, check.a - check.ramp) or math.min(100, check.a + check.ramp)
            text = text .. ", fading in to full at " .. edge .. "%"
        end
    end
    return text
end

function Model.GlowSideCount(alert)
    local count = 0
    for _, side in ipairs(Model.GLOW_SIDES) do
        if alert[side[1]] ~= false then count = count + 1 end
    end
    return count
end

function Model.GlowText(alert)
    local count = Model.GlowSideCount(alert)
    if count == #Model.GLOW_SIDES then return "an edge glow" end
    if count == 0 then return "an edge glow with every edge off" end
    local names = {}
    for _, side in ipairs(Model.GLOW_SIDES) do
        if alert[side[1]] ~= false then names[#names + 1] = side[3] end
    end
    local list = #names == 1 and names[1] or table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
    return "a glow on the " .. list .. (#names == 1 and " edge" or " edges")
end

local function outputsText(alert, ctx)
    local visual, parts = alert.visual or {}, {}
    if visual.badge then parts[#parts + 1] = "a badge" end
    if visual.glow then parts[#parts + 1] = Model.GlowText(alert) end
    if visual.icon then parts[#parts + 1] = "an icon" end
    local actions = {}
    if #parts > 0 then
        local shown = #parts == 1 and parts[1] or table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
        actions[#actions + 1] = "show " .. mark(Model.BadgeText(alert, ctx and ctx.unitName or "Name")) .. " as " .. shown
    end
    if Model.CanSound(alert) and Model.PlaysSound(alert) and alert.soundfilepath ~= "" then actions[#actions + 1] = "play " .. mark(alert.soundfilepath) end
    if Model.CanSound(alert) and alert.chatAlert then actions[#actions + 1] = "post a chat line" end
    if #actions == 0 then return "do nothing yet: turn on a badge, a glow, an icon or a sound" end
    if #actions == 1 then return actions[1] end
    return table.concat(actions, ", ", 1, #actions - 1) .. " and " .. actions[#actions]
end

local EVENT_WORD = { SPELL_CAST_SUCCESS = "cast", SPELL_CAST_START = "starts casting", SPELL_AURA_APPLIED = "applied", SPELL_AURA_REMOVED = "removed", SPELL_INTERRUPT = "interrupted" }
local UNIT_WORD = { player = "you", target = "your target", focus = "your focus", mouseover = "your mouseover", party = "a party member", arena = "an arena enemy" }

function Model.Describe(alert, ctx)
    ctx = ctx or {}
    if Model.IsResource(alert) then
        local parts = {}
        for index, check in ipairs(alert.checks) do
            local whose = index == 1 and WHOSE[alert.unit] or (alert.unit == "party" and "their" or WHOSE[alert.unit])
            parts[index] = mark(whose .. " " .. RES_WORD[check.res]) .. (check.res == "combo" and " are " or " is ") .. mark(Model.CheckText(check))
        end
        local text = "When " .. table.concat(parts, " and ")
        if alert.combat == "in" then text = text .. ", " .. mark("in combat") elseif alert.combat == "out" then text = text .. ", " .. mark("out of combat") end
        if alert.zone ~= "all" then text = text .. " " .. mark(ZONE_WORD[alert.zone]) end
        if alert.form == -1 then
            text = text .. ", " .. mark("out of any form")
        elseif alert.form ~= 0 then
            text = text .. ", " .. mark("in " .. (ctx.formName or "that form"))
        end
        if alert.aura ~= "" then text = text .. ", while " .. mark(alert.aura) .. (alert.auraWant == "missing" and " is missing" or " is up") end
        local item = alert.item or ""
        if item ~= "" then
            local word = Model.ITEM_WORD[item] or (item == "id" and "an item (set its ID)") or (ctx.itemName or ("item " .. item))
            text = text .. ", while " .. mark(word) .. (alert.itemWant == "cooldown" and " is not ready" or " is ready")
        end
        local seconds = Model.ShowFor(alert)
        return text .. ", " .. outputsText(alert, ctx) .. (seconds and (" for " .. mark(seconds .. " s")) or "") .. "."
    end
    local events = {}
    for _, event in ipairs(Model.EVENTS) do
        if alert.eventtype and alert.eventtype[event[1]] and EVENT_WORD[event[1]] then events[#events + 1] = mark(EVENT_WORD[event[1]]) end
    end
    local spell = alert.spellid ~= "" and alert.spellname ~= "" and alert.spellname ~= Model.INVALID and (alert.spellname .. " (" .. alert.spellid .. ")") or nil
    local text = "When " .. (spell and mark(spell) or "a spell (set its ID below)")
    if #events == 0 then
        text = text .. " " .. mark("does something (pick an event)")
    else
        text = text .. " is " .. table.concat(events, " or ")
    end
    if alert.sourceuidfilter and alert.sourceuidfilter ~= "any" then text = text .. " by " .. mark(UNIT_WORD[alert.sourceuidfilter] or alert.sourcecustomname or "someone") end
    if alert.destuidfilter and alert.destuidfilter ~= "any" then text = text .. " on " .. mark(UNIT_WORD[alert.destuidfilter] or alert.destcustomname or "someone") end
    return text .. ", " .. outputsText(alert, ctx) .. "."
end

function Model.Explain(alert)
    local lines = {}
    if not Model.IsEnabled(alert) then lines[#lines + 1] = "This alert is switched off." end
    if Model.IsResource(alert) then
        if Model.Hidden(alert) then
            lines[#lines + 1] = "The game hides health, mana, rage and energy from addons. The game itself draws this alert from your numbers, so it shows for as long as the rule holds and cannot play a sound or post in chat."
        elseif alert.unit == "player" then
            lines[#lines + 1] = "Combo points are readable: the sound and chat line fire once each time the rule becomes true, and the visual shows while it holds."
        end
        if alert.unit == "party" then lines[#lines + 1] = "Each party member gets their own badge. Write %name in the text to show who." end
        if alert.unit == "target" or alert.unit == "focus" or alert.unit == "party" or alert.unit == "pet" then
            lines[#lines + 1] = "In battlegrounds and arenas the game may refuse this unit. The alert then stays hidden instead of guessing."
        end
        if #alert.checks > 1 then lines[#lines + 1] = "Both checks must hold at once. Make a second alert for either one." end
        if (alert.item or "") ~= "" then
            lines[#lines + 1] = "Ready means at least one in your bags and its cooldown over. If the game hides the cooldown, the alert stays hidden instead of guessing."
        end
        if (alert.showFor or 0) > 0 then
            local by = Model.TimedBy(alert)
            if by == "rule" then
                lines[#lines + 1] = "It hides " .. alert.showFor .. " s after the rule becomes true, until the rule stops and starts again."
            elseif by == "condition" then
                lines[#lines + 1] = "It hides " .. alert.showFor .. " s after its conditions (combat, zone, form, buff or item) become true. Crossing the line itself cannot start the timer, because the game hides that value."
            else
                lines[#lines + 1] = "Hide after needs a combat, zone, form, buff or item condition here: the game hides the value, so nothing else can start the timer."
            end
        end
        lines[#lines + 1] = "Each alert keeps its own place in the stack, because the game does not tell addons which ones are showing."
    else
        lines[#lines + 1] = "Plays each time the event happens. Keep the events to the fewest you need."
        if (alert.visual or {}).badge or (alert.visual or {}).glow or (alert.visual or {}).icon then
            lines[#lines + 1] = "The visual shows for " .. (alert.duration or Model.DURATION) .. " seconds."
        end
    end
    return lines
end

function Model.Icon(alert, spellIcon)
    if Model.IsResource(alert) then
        local item = alert.item or ""
        if Model.ITEM_ICONS[item] then return Model.ITEM_ICONS[item] end
        if item ~= "" and spellIcon then return spellIcon end
        return Model.ICONS[alert.checks[1].res]
    end
    return spellIcon
end

function Model.Sorted(custom, into)
    local list = into or {}
    for index = #list, 1, -1 do list[index] = nil end
    for key in pairs(custom) do list[#list + 1] = key end
    table.sort(list, function(a, b)
        local left = (custom[a].name or a):lower()
        local right = (custom[b].name or b):lower()
        if left ~= right then return left < right end
        return a < b
    end)
    return list
end

function Model.Count(custom)
    local count = 0
    for _ in pairs(custom) do count = count + 1 end
    return count
end

function Model.Add(custom, name, everything, kind)
    if custom[name] then return nil end
    local alert
    if kind == "potion" then
        alert = Model.NewPotionAlert(name)
    elseif kind == "resource" then
        alert = Model.NewResource(name)
    else
        alert = Model.NewAlert(name, everything)
    end
    custom[name] = alert
    return alert
end

function Model.Remove(custom, key)
    if custom[key] == nil then return false end
    custom[key] = nil
    return true
end

function Model.Rename(custom, key, value)
    local name = trim(value)
    if name == "" then return false, "The entry needs a name." end
    if #name > Model.NAME_LIMIT then return false, "Use at most " .. Model.NAME_LIMIT .. " characters." end
    if name == key then return true, nil, key end
    if custom[name] then return false, "same name already exists" end
    local alert = custom[key]
    if not alert then return false, "That alert no longer exists." end
    alert.name = name
    alert.order = 100
    custom[name] = alert
    custom[key] = nil
    return true, nil, name
end

function Model.IsSpellId(text)
    return type(text) == "string" and text:match("^%d+$") ~= nil
end

function Model.CommitSpellId(alert, value, lookup)
    local text = trim(value)
    if text == "" then
        alert.spellid = ""
        alert.spellname = ""
        alert.spellidNum, alert.spellidNumSrc = nil, nil
        return true
    end
    if not Model.IsSpellId(text) then
        return false, "Spell IDs are numbers only."
    end
    alert.spellid = text
    alert.spellidNum, alert.spellidNumSrc = nil, nil
    local name = lookup(tonumber(text))
    alert.spellname = name or Model.INVALID
    return true, nil, name ~= nil
end

function Model.SpellHint(alert)
    if alert.spellname == Model.INVALID then return "Invalid spell ID", "bad" end
    if alert.spellname and alert.spellname ~= "" and alert.spellid ~= "" then return "Spell: " .. alert.spellname, nil end
    return "Visible in the spell tooltip when tooltip spell IDs are on", nil
end

function Model.SetEvent(alert, event, on)
    alert.eventtype = alert.eventtype or {}
    alert.eventtype[event] = on and true or false
end

function Model.EventCount(alert)
    local count = 0
    for _, event in ipairs(Model.EVENTS) do
        if alert.eventtype and alert.eventtype[event[1]] then count = count + 1 end
    end
    return count
end

function Model.TracksAuras(alert)
    local events = alert.eventtype
    return events ~= nil and (events.SPELL_AURA_APPLIED or events.SPELL_AURA_REMOVED) and true or false
end

function Model.TouchesTracking(field)
    return field == "spellid" or field == "eventtype" or field == "acceptSpellName" or field == "spellname" or field == "enabled" or field == "kind"
end

function Model.SoundPath(alert, folder)
    return folder .. (alert.soundfilepath or "")
end

function Model.SoundActive(alert)
    return Model.CanSound(alert) and Model.PlaysSound(alert)
end

function Model.CustomNameActive(alert, side)
    return alert[side .. "uidfilter"] == "custom"
end

function Model.Initials(alert)
    return ((alert.spellname and alert.spellname ~= "" and alert.spellname ~= Model.INVALID and alert.spellname) or alert.name or "?"):sub(1, 2):upper()
end

function Model.HeaderText(count)
    return count .. (count == 1 and " custom alert" or " custom alerts") .. ". Your own sound or visual for spell events and for health, mana, rage, energy or combo points."
end

function Model.EventTip(key, labels)
    return labels[key] or key
end

do
SA_CustomExport = {}

local CUSTOM_EVENT_ORDER = { "SPELL_CAST_SUCCESS", "SPELL_CAST_START", "SPELL_AURA_APPLIED", "SPELL_AURA_REMOVED", "SPELL_INTERRUPT", "SPELL_SUMMON" }
local FS, ES = "\031", "\030"
local V2 = "@v2"
local V1_FIELDS, V2_FIELDS = 15, 31

local function hex(c)
    c = c or {}
    local function byte(value) return math.floor(math.max(0, math.min(1, tonumber(value) or 1)) * 255 + 0.5) end
    return string.format("%02x%02x%02x", byte(c.r), byte(c.g), byte(c.b))
end

local function unhex(text)
    if type(text) ~= "string" or not text:match("^%x%x%x%x%x%x$") then return nil end
    return { r = tonumber(text:sub(1, 2), 16) / 255, g = tonumber(text:sub(3, 4), 16) / 255, b = tonumber(text:sub(5, 6), 16) / 255 }
end

local function encodeChecks(checks)
    local parts = {}
    for index, check in ipairs(checks or {}) do
        parts[index] = table.concat({ check.res, check.op, tostring(check.a), tostring(check.b), tostring(check.ramp or 0) }, ",")
    end
    return table.concat(parts, ";")
end

local function decodeChecks(text)
    local checks = {}
    for part in (text or ""):gmatch("[^;]+") do
        local res, op, a, b, ramp = part:match("^(%a+),(%a+),([%d%.]+),([%d%.]+),([%d%.]+)$")
        if not res then error("bad check") end
        checks[#checks + 1] = { res = res, op = op, a = tonumber(a), b = tonumber(b), ramp = tonumber(ramp) }
    end
    return checks
end

local function splitFields(entry)
    local fields = {}
    for field in (entry .. FS):gmatch("(.-)" .. FS) do fields[#fields + 1] = field end
    return fields
end

local function spellFields(fields)
    local name, spellid, soundfilepath, chatAlert, chatalerttext, acceptSpellName, spellname, bits, sourceuidfilter, destuidfilter, sourcetypefilter, desttypefilter, sourcecustomname, destcustomname, order = unpack(fields, 1, V1_FIELDS)
    if name == "" then error("empty alert name") end
    local eventtype = {}
    for i, ev in ipairs(CUSTOM_EVENT_ORDER) do
        eventtype[ev] = (bits:sub(i, i) == "1")
    end
    return {
        name = name,
        spellid = spellid,
        soundfilepath = soundfilepath,
        chatAlert = (chatAlert == "1"),
        chatalerttext = chatalerttext,
        acceptSpellName = (acceptSpellName == "1"),
        spellname = spellname,
        eventtype = eventtype,
        sourceuidfilter = sourceuidfilter,
        destuidfilter = destuidfilter,
        sourcetypefilter = tonumber(sourcetypefilter) or COMBATLOG_FILTER_EVERYTHING,
        desttypefilter = tonumber(desttypefilter) or COMBATLOG_FILTER_EVERYTHING,
        sourcecustomname = sourcecustomname,
        destcustomname = destcustomname,
        order = tonumber(order) or 0,
    }
end

local function addV2(alert, fields)
    local kind, playSound, enabled, visual, text, colorHex, duration, unit, checks, combat, zone, form, aura, auraWant, glow, item = unpack(fields, V1_FIELDS + 1, V1_FIELDS + 16)
    alert.kind = kind == "resource" and "resource" or "spell"
    alert.playSound = playSound == "1"
    alert.enabled = enabled ~= "0"
    alert.visual = { badge = visual:sub(1, 1) == "1", glow = visual:sub(2, 2) == "1", icon = visual:sub(3, 3) == "1" }
    alert.text = text
    alert.color = unhex(colorHex)
    alert.duration = tonumber(duration)
    local strength, sides = (glow or ""):match("^(%d+):([01][01][01][01])$")
    if strength then
        alert.glowStrength = tonumber(strength)
        for index, side in ipairs(Model.GLOW_SIDES) do alert[side[1]] = sides:sub(index, index) == "1" end
    end
    if alert.kind == "resource" then
        alert.unit = unit
        alert.checks = decodeChecks(checks)
        alert.combat, alert.zone, alert.form, alert.aura, alert.auraWant = combat, zone, tonumber(form) or 0, aura, auraWant
        local key, want, seconds = (item or ""):match("^(%w*):(%a*):?(%d*)$")
        alert.item, alert.itemWant, alert.showFor = key or "", want ~= "" and want or "ready", tonumber(seconds) or 0
    end
    return alert
end

function SA_CustomExport.Decode(str)
    if type(str) ~= "string" or str:sub(1, 1) ~= "@" or str:sub(-1) ~= "#" then
        return nil, "Import failed: not a valid export string."
    end
    local v2 = str:sub(1, #V2) == V2
    local body = v2 and str:sub(#V2 + 1, -2) or str:sub(2, -2)
    local ok, parsed = pcall(function()
        local result = {}
        if body == "" then return result end
        for entry in (body .. ES):gmatch("(.-)" .. ES) do
            local fields = splitFields(entry)
            local want = v2 and V2_FIELDS or V1_FIELDS
            if #fields ~= want then error("bad field count: " .. #fields) end
            local alert = spellFields(fields)
            if v2 then addV2(alert, fields) end
            result[alert.name] = Model.Normalize(alert)
        end
        return result
    end)
    if not ok or not parsed then
        return nil, "Import failed: malformed data, no changes made."
    end
    return parsed
end

function SA_CustomExport.Encode(custom)
    if not custom or not next(custom) then return V2 .. "#" end
    local entries = {}
    for _, css in pairs(custom) do
        local bits = ""
        for _, ev in ipairs(CUSTOM_EVENT_ORDER) do
            bits = bits .. ((css.eventtype and css.eventtype[ev]) and "1" or "0")
        end
        local visual = css.visual or {}
        local fields = {
            css.name or "",
            tostring(css.spellid or "0"),
            css.soundfilepath or "",
            css.chatAlert and "1" or "0",
            css.chatalerttext or "",
            css.acceptSpellName and "1" or "0",
            css.spellname or "",
            bits,
            css.sourceuidfilter or "any",
            css.destuidfilter or "any",
            tostring(css.sourcetypefilter or COMBATLOG_FILTER_EVERYTHING),
            tostring(css.desttypefilter or COMBATLOG_FILTER_EVERYTHING),
            css.sourcecustomname or "",
            css.destcustomname or "",
            tostring(css.order or 0),
            css.kind == "resource" and "resource" or "spell",
            Model.PlaysSound(css) and "1" or "0",
            css.enabled == false and "0" or "1",
            (visual.badge and "1" or "0") .. (visual.glow and "1" or "0") .. (visual.icon and "1" or "0"),
            css.text or "",
            hex(css.color),
            tostring(css.duration or Model.DURATION),
            css.unit or "",
            encodeChecks(css.checks),
            css.combat or "any",
            css.zone or "all",
            tostring(css.form or 0),
            css.aura or "",
            css.auraWant or "up",
            string.format("%d:%s%s%s%s", math.floor(css.glowStrength or Model.GLOW_STRENGTH), css.glowTop ~= false and "1" or "0", css.glowBottom ~= false and "1" or "0", css.glowLeft ~= false and "1" or "0", css.glowRight ~= false and "1" or "0"),
            ((css.item or "") ~= "" or (css.showFor or 0) > 0) and ((css.item or "") .. ":" .. (css.itemWant == "cooldown" and "cooldown" or "ready") .. ((css.showFor or 0) > 0 and (":" .. css.showFor) or "")) or "",
        }
        entries[#entries + 1] = table.concat(fields, FS)
    end
    return V2 .. table.concat(entries, ES) .. "#"
end
end
