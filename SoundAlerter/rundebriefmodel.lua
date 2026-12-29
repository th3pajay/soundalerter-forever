local Meter = SA_MeterModel
local Gold = SA_MeterGold

local Model = {}

Model.SPELLS = 5
Model.MOBS = 4
Model.ITEMS = 4
Model.TANK_SHARE = 0.4
Model.TANK_MIN_PARTY = 3
Model.ROLE_ORDER = { tank = 1, heal = 2, dps = 3 }
Model.ROLE_FIELD = { tank = "taken", heal = "healing", dps = "damage" }
Model.ROLES = { TANK = "tank", HEALER = "heal", DAMAGER = "dps", tank = "tank", heal = "heal", dps = "dps" }
Model.AWARDS = {
    { field = "damage", label = "Top damage" },
    { field = "interrupts", label = "Most kicks" },
    { field = "healing", label = "Top healing" },
    { field = "taken", label = "Iron wall" },
    { field = "dispels", label = "Cleanser" },
}
Model.HISTORY = { "Run time", "DPS", "Damage", "Deaths" }
Model.LOOT = { "coins", "quest", "items", "other" }

local cache = setmetatable({}, { __mode = "k" })
local EMPTY = {}

local function wipe(list)
    for i = #list, 1, -1 do list[i] = nil end
    return list
end

local function slot(list, i)
    local pool = list.pool
    if not pool then
        pool = {}
        list.pool = pool
    end
    local entry = pool[i]
    if not entry then
        entry = {}
        pool[i] = entry
    end
    list[i] = entry
    return entry
end

function Model.Eligible(session)
    if not session or session.kind ~= "run" or not Meter.HasContent(session) then return false end
    local fights = session.fights
    for i = 1, #fights do
        if fights[i].boss then return true end
    end
    return false
end

function Model.RoleOf(member, partyTaken, partySize)
    local saved = member.role and Model.ROLES[member.role]
    if saved then return saved end
    if (member.healing or 0) > (member.damage or 0) then return "heal" end
    if (partySize or 0) >= Model.TANK_MIN_PARTY and (partyTaken or 0) > 0 and (member.taken or 0) / partyTaken >= Model.TANK_SHARE then return "tank" end
    return "dps"
end

function Model.RunTime(session)
    return math.max(0, (session.lastAt or 0) - (session.start or 0))
end

local function fillHead(head, session, runRow, bosses)
    head.name = session.name
    head.time = Model.RunTime(session)
    head.best = runRow and runRow.best or nil
    head.change = head.best and head.time - head.best or nil
    head.isNew = head.best ~= nil and head.time < head.best
    head.pulls = session.count
    head.bosses = bosses
    head.deaths = session.deaths
    head.dps = Meter.Average(session)
    head.finish = session.lastAt
    head.xp = session.gold and session.gold.xp or 0
end

local function priorOf(session, store, name)
    local priors = session.priors
    if type(priors) == "table" and priors[name] ~= nil then return priors[name] or nil end
    local bosses = store.bosses
    local place = type(bosses) == "table" and bosses[session.instance or session.name]
    return place and place[name] or nil
end

local function fillBosses(list, session, store)
    wipe(list)
    local byName = list.byName
    if not byName then
        byName = {}
        list.byName = byName
    end
    for name in pairs(byName) do byName[name] = nil end
    local fights, n = session.fights, 0
    for i = 1, #fights do
        local fight = fights[i]
        if fight.boss and fight.name then
            local row = byName[fight.name]
            if row then
                row.wipes = row.wipes + 1
                row.deaths = row.deaths + (fight.deaths or 0)
            else
                n = n + 1
                row = slot(list, n)
                row.name, row.wipes, row.deaths = fight.name, 0, fight.deaths or 0
                byName[fight.name] = row
            end
            row.seconds, row.dps = fight.seconds, Meter.FightDps(fight)
        end
    end
    for i = 1, n do
        local row = list[i]
        row.prior = priorOf(session, store, row.name)
        row.change = row.prior and row.seconds - row.prior or nil
    end
    return list
end

local function ratio(row)
    local now, best = row.now or 0, row.best
    if not best then return 1 end
    if row.lower then
        if now <= 0 then return 1 end
        return math.min(1, best / now)
    end
    if best <= 0 then return 1 end
    return math.min(1, now / best)
end

local function fillHistory(list, rows)
    wipe(list)
    local byLabel = list.byLabel
    if not byLabel then
        byLabel = {}
        list.byLabel = byLabel
    end
    for label in pairs(byLabel) do byLabel[label] = nil end
    for i = 1, #rows do byLabel[rows[i].label] = rows[i] end
    for i = 1, #Model.HISTORY do
        local row = byLabel[Model.HISTORY[i]]
        if row then
            local best = row.best
            row.isNew = best ~= nil and ((row.lower and row.now < best) or (not row.lower and row.now > best))
            row.ratio = ratio(row)
            list[#list + 1] = row
        end
    end
    return list
end

local function byRole(a, b)
    local ra, rb = Model.ROLE_ORDER[a.role], Model.ROLE_ORDER[b.role]
    if ra ~= rb then return ra < rb end
    if a.main ~= b.main then return a.main > b.main end
    return a.name < b.name
end

local function fillParty(list, members)
    wipe(list)
    local taken, size = 0, 0
    members = members or EMPTY
    for _, m in pairs(members) do
        taken = taken + (m.taken or 0)
        size = size + 1
    end
    local n = 0
    for name, m in pairs(members) do
        n = n + 1
        local row = slot(list, n)
        row.name, row.class, row.me = name, m.class, m.me or nil
        row.damage, row.healing, row.taken = m.damage or 0, m.healing or 0, m.taken or 0
        row.interrupts, row.dispels, row.deaths = m.interrupts or 0, m.dispels or 0, m.deaths or 0
        row.role = Model.RoleOf(m, taken, size)
        row.main = row[Model.ROLE_FIELD[row.role]]
    end
    table.sort(list, byRole)
    return list
end

local function fillAwards(list, party)
    wipe(list)
    for i = 1, #Model.AWARDS do
        local award = Model.AWARDS[i]
        local field, top = award.field, nil
        for p = 1, #party do
            local member = party[p]
            local value = member[field]
            if value > 0 and (not top or value > top[field] or (value == top[field] and member.name < top.name)) then top = member end
        end
        if top then
            local row = slot(list, #list + 1)
            row.label, row.field, row.name, row.class, row.value, row.me = award.label, field, top.name, top.class, top[field], top.me
        end
    end
    return list
end

local function fillItems(list, book)
    wipe(list)
    local shared = Gold.Ranked(book.items, "items", Model.ITEMS, list.ranked or {})
    list.ranked = shared
    for i = 1, #shared do
        local from, row = shared[i], slot(list, i)
        row[1], row[2], row[3], row[4] = from[1], from[2], from[3], from[4]
    end
    wipe(shared)
    return list
end

local function fillLoot(loot, session)
    local book = session.gold
    if not (book and book.touched) then
        loot.total = 0
        wipe(loot.items)
        return loot
    end
    Gold.Complete(book)
    loot.coins, loot.quest, loot.other = book.coins, book.quest, book.other
    local _, itemValue, _, total = Gold.Totals(book)
    loot.itemValue, loot.total = itemValue, total
    fillItems(loot.items, book)
    return loot
end

local function newData()
    return {
        head = {}, pulls = {}, bosses = {}, compare = {}, history = {}, party = {}, awards = {},
        spells = {}, dealt = {}, taken = {}, loot = { items = {} },
    }
end

local function goldMarks(book)
    if not (book and book.touched) then return 0, 0 end
    return (book.coins or 0) + (book.quest or 0) + (book.other or 0) + (book.grey or 0) + (book.white or 0) + (book.green or 0), book.quest or 0
end

function Model.Build(session, store)
    local runs = store.history and store.history.run
    local runCount = runs and #runs or 0
    local goldTotal, goldQuest = goldMarks(session.gold)
    local data = cache[session]
    if data and data.count == session.count and data.runs == runCount and data.lastAt == session.lastAt and data.leftAt == session.leftAt
        and data.goldTotal == goldTotal and data.goldQuest == goldQuest then return data end
    data = data or newData()
    cache[session] = data
    data.count, data.runs, data.lastAt, data.leftAt = session.count, runCount, session.lastAt, session.leftAt
    data.goldTotal, data.goldQuest = goldTotal, goldQuest
    data.version = (data.version or 0) + 1
    Meter.CompareRows(store, session, data.compare)
    fillHistory(data.history, data.compare)
    fillBosses(data.bosses, session, store)
    fillHead(data.head, session, data.history.byLabel["Run time"], #data.bosses)
    Meter.Pulls(session, data.pulls, "damage")
    fillParty(data.party, session.members)
    fillAwards(data.awards, data.party)
    local _, spellTotal = Meter.Ranked(session.spells, Model.SPELLS, data.spells)
    data.spellTotal = spellTotal
    Meter.Ranked(session.targets, Model.MOBS, data.dealt)
    Meter.Ranked(session.takenSpells, Model.MOBS, data.taken)
    fillLoot(data.loot, session)
    return data
end

function Model.Latest(store)
    local current = store.current and store.current.run
    if Model.Eligible(current) then return current end
    local runs = store.history and store.history.run or EMPTY
    for i = #runs, 1, -1 do
        local full = runs[i].full
        if Model.Eligible(full) then return full end
    end
    return nil
end

function Model.Newest(bgRecord, run)
    local bgAt = bgRecord and bgRecord.at or nil
    local runAt = run and run.lastAt or nil
    if bgAt and runAt then return runAt > bgAt and "run" or "bg" end
    if runAt then return "run" end
    if bgAt then return "bg" end
    return nil
end

SA_RunDebrief = Model
