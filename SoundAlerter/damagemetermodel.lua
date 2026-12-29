local Model = {}

Model.MIN_SECONDS = 5
Model.IDLE_SECONDS = 1800
Model.RUN_GRACE = 900
Model.SESSION_FIGHTS = 80
Model.RUNS = 20
Model.PVP = 20
Model.WORLD_DAYS = 14
Model.WORLD_MAX = 60
Model.TOP_SPELLS = 5
Model.RUN_PULLS = 40
Model.PARTY = 5
Model.TREND = 0.25
Model.SPELL_CAP = 60
Model.KICK_HIDDEN = "?"
Model.ICON_CAP = 300
Model.TARGET_CAP = 30
Model.MEMBER_CAP = 12
Model.MEMBER_FIELDS = { "damage", "healing", "taken", "interrupts", "dispels", "deaths" }
Model.MEMBER_SPELL_FIELDS = { "damage", "healing", "taken" }
Model.MEMBER_SPELL_CAP = 12

Model.KINDS = { "world", "pvp", "run" }

Model.HIT, Model.CRIT, Model.GLANCE, Model.CRUSH = 1, 2, 3, 4
Model.MISS, Model.DODGE, Model.PARRY, Model.BLOCK = 5, 6, 7, 8
Model.RESIST, Model.IMMUNE, Model.ABSORB, Model.REFLECT, Model.EVADE = 9, 10, 11, 12, 13
Model.SLOTS = 13
Model.AVOIDED = { [5] = true, [6] = true, [7] = true, [8] = true, [9] = true, [10] = true, [11] = true, [12] = true, [13] = true }

local ACTION = {
    MISS = Model.MISS, DODGE = Model.DODGE, PARRY = Model.PARRY, BLOCK = Model.BLOCK, RESIST = Model.RESIST,
    IMMUNE = Model.IMMUNE, ABSORB = Model.ABSORB, REFLECT = Model.REFLECT, EVADE = Model.EVADE, DEFLECT = Model.PARRY,
}
local FLAG = { CRITICAL = Model.CRIT, GLANCING = Model.GLANCE, CRUSHING = Model.CRUSH }

function Model.HitSlot(action, flag)
    if action == "WOUND" then return FLAG[flag] or Model.HIT end
    return ACTION[action]
end

function Model.NewCounts()
    local counts = {}
    for i = 1, Model.SLOTS do counts[i] = 0 end
    return counts
end

function Model.Avoided(counts)
    local total, avoided = 0, 0
    for i = 1, Model.SLOTS do
        local n = counts[i] or 0
        total = total + n
        if Model.AVOIDED[i] then avoided = avoided + n end
    end
    return avoided, total
end

function Model.KindOf(zoneKind, pvp)
    if zoneKind == "instance" then return "run" end
    if zoneKind == "battleground" or zoneKind == "arena" then return nil end
    if pvp then return "pvp" end
    return "world"
end

function Model.FightName(raw)
    if type(raw) ~= "string" or raw == "" then return nil, false end
    local boss = raw:match("^%(!%)%s*(.+)$")
    if boss then return boss, true end
    return raw, false
end

local hidden = issecretvalue or function() return false end

local function nameOf(entry)
    if not entry or hidden(entry.name) then return nil end
    return (Model.FightName(entry.name))
end

local function scan(db, list, out)
    local last, newest, top, known = db.last, 0, nil, nil
    for i = 1, #list do
        local entry = list[i]
        local id = entry.sessionID
        if not hidden(id) and type(id) == "number" then
            if id > newest then newest, top = id, entry end
            if id == last then known = entry end
            if out and id > last then out[#out + 1] = entry end
        end
    end
    local name = db.lastName and nameOf(known)
    local restarted = newest > 0 and newest < last or name and name ~= db.lastName or false
    if restarted then db.last, db.lastName, db.epoch = 0, nil, (db.epoch or 1) + 1 end
    return newest, top, restarted
end

local function byNumber(a, b) return a.sessionID < b.sessionID end

function Model.Pending(db, list, busy, out)
    for i = #out, 1, -1 do out[i] = nil end
    if db.skipAll then return Model.SkipAll(db, list) end
    local newest, _, restarted = scan(db, list, out)
    if restarted then
        for i = #out, 1, -1 do out[i] = nil end
        scan(db, list, out)
    end
    for i = 2, #out do
        if out[i].sessionID < out[i - 1].sessionID then
            table.sort(out, byNumber)
            break
        end
    end
    local held = busy and #out > 0
    if held then out[#out] = nil end
    return newest, held
end

function Model.SkipAll(db, list)
    db.skipAll = not list or nil
    if not list then return 0 end
    local newest, top = scan(db, list)
    if newest > db.last then db.last, db.lastName = newest, nameOf(top) end
    return newest
end

function Model.Pass(db, id, name)
    if id <= db.last then return false end
    db.last, db.lastName = id, name
    return true
end

function Model.Live(db, session)
    return session == nil or session.epoch == (db.epoch or 1)
end

function Model.GroupSpells(list, nameOf, out, ids)
    for key in pairs(out) do out[key] = nil end
    for i = 1, #list do
        local entry = list[i]
        local id, amount = entry.spellID, entry.totalAmount
        if type(id) == "number" and type(amount) == "number" then
            local name = nameOf(id, entry) or ("#" .. id)
            out[name] = (out[name] or 0) + amount
            if ids and not ids[name] then ids[name] = id end
        end
    end
    return out
end

function Model.NoteIcons(db, ids)
    local icons = db.icons
    if not icons then
        icons = {}
        db.icons, db.iconCount = icons, 0
    end
    for name, id in pairs(ids) do
        if icons[name] ~= id then
            if not icons[name] then db.iconCount = (db.iconCount or 0) + 1 end
            icons[name] = id
        end
    end
    if db.iconCount > Model.ICON_CAP then
        for name in pairs(icons) do icons[name] = nil end
        db.iconCount = 0
        for name, id in pairs(ids) do
            icons[name] = id
            db.iconCount = db.iconCount + 1
        end
    end
end

function Model.AddCapped(into, from, cap)
    if not from then return end
    local size = 0
    for name, amount in pairs(from) do into[name] = (into[name] or 0) + amount end
    for _ in pairs(into) do size = size + 1 end
    if size <= cap then return end
    local list = {}
    for name, amount in pairs(into) do list[#list + 1] = { name, amount } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i = cap + 1, #list do into[list[i][1]] = nil end
end

local function newSession(kind, now, fight)
    return {
        kind = kind, start = now, lastAt = now, seconds = 0,
        damage = 0, healing = 0, taken = 0, count = 0, deaths = 0,
        name = fight and fight.place, instance = fight and fight.instance,
        spells = {}, casts = {}, kicks = {}, targets = {}, takenSpells = {}, healSpells = {}, hits = Model.NewCounts(), avoid = Model.NewCounts(), fights = {},
        best = 0,
    }
end

local function topSpells(spells, limit)
    local list = {}
    for name, amount in pairs(spells) do list[#list + 1] = { name, amount } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i = #list, limit + 1, -1 do list[i] = nil end
    return list
end

function Model.Average(session)
    local damage, seconds = 0, 0
    local fights = session.fights
    for i = 1, #fights do
        local fight = fights[i]
        if fight.seconds >= Model.MIN_SECONDS then
            damage = damage + fight.damage
            seconds = seconds + fight.seconds
        end
    end
    if seconds == 0 then return 0 end
    return damage / seconds
end

function Model.Trend(session, out)
    for i = #out, 1, -1 do out[i] = nil end
    local run
    local fights = session.fights
    for i = 1, #fights do
        local fight = fights[i]
        if fight.seconds >= Model.MIN_SECONDS then
            local dps = fight.damage / fight.seconds
            run = run and (run * (1 - Model.TREND) + dps * Model.TREND) or dps
        end
        out[i] = run or 0
    end
    return out
end

local function summary(session)
    local item = {
        kind = session.kind, name = session.name, start = session.start, finish = session.lastAt,
        seconds = session.seconds, damage = session.damage, healing = session.healing, taken = session.taken,
        count = session.count, deaths = session.deaths, best = session.best, dps = Model.Average(session),
        spells = topSpells(session.spells, Model.TOP_SPELLS),
    }
    if session.kind == "run" then
        local pulls = {}
        local fights = session.fights
        local first = math.max(1, #fights - Model.RUN_PULLS + 1)
        for i = first, #fights do
            local fight = fights[i]
            pulls[#pulls + 1] = { o = fight.at - session.start, s = fight.seconds, d = fight.damage, b = fight.boss and fight.name or nil }
        end
        item.pulls = pulls
        item.share, item.shareOf = Model.Share(session)
    end
    return item
end

Model.ARCHIVE = { world = 3, pvp = 3, run = 5 }
Model.ARCHIVE_FIGHTS = 60
Model.BROWSE = 12

local function prune(db, now)
    local history = db.history
    while #history.run > Model.RUNS do table.remove(history.run, 1) end
    while #history.pvp > Model.PVP do table.remove(history.pvp, 1) end
    local world = history.world
    local cutoff = now - Model.WORLD_DAYS * 86400
    while world[1] and (world[1].finish < cutoff or #world > Model.WORLD_MAX) do table.remove(world, 1) end
    for i = 1, #Model.KINDS do
        local kind = Model.KINDS[i]
        local list = history[kind]
        for n = 1, #list - Model.ARCHIVE[kind] do list[n].full = nil end
    end
end

function Model.New()
    return { last = 0, epoch = 1, current = {}, history = { world = {}, pvp = {}, run = {} }, records = {}, icons = {}, iconCount = 0, bosses = {} }
end

local FOOTPRINT_DEPTH = 12

local function sizeOf(value, depth)
    local kind = type(value)
    if kind == "string" then return #value + 3 end
    if kind == "number" then return 8 end
    if kind == "boolean" then return 6 end
    if kind ~= "table" or depth > FOOTPRINT_DEPTH then return 0 end
    local total = 4
    for key, item in pairs(value) do
        total = total + sizeOf(key, depth + 1) + sizeOf(item, depth + 1) + 4
    end
    return total
end

function Model.Footprint(db)
    local full, summaries, fights = 0, 0, 0
    for _, session in pairs(db.current or {}) do
        full = full + 1
        fights = fights + #(session.fights or {})
    end
    for _, list in pairs(db.history or {}) do
        for _, item in ipairs(list) do
            summaries = summaries + 1
            if item.full then
                full = full + 1
                fights = fights + #(item.full.fights or {})
            end
        end
    end
    return { bytes = sizeOf(db, 0), full = full, summaries = summaries, fights = fights }
end

function Model.Archive(session)
    local fights = session.fights
    local extra = #fights - Model.ARCHIVE_FIGHTS
    if extra > 0 then
        for i = 1, Model.ARCHIVE_FIGHTS do fights[i] = fights[i + extra] end
        for i = #fights, Model.ARCHIVE_FIGHTS + 1, -1 do fights[i] = nil end
    end
    session.closed = true
    return session
end

function Model.HasContent(session)
    if not session then return false end
    return session.count > 0 or (session.gold ~= nil and session.gold.touched == true)
end

local function placeKey(session)
    return session.instance or session.name
end

function Model.SettleBosses(db, session)
    local key = placeKey(session)
    if not key then return end
    local fights = session.fights
    local kills
    for i = 1, #fights do
        local fight = fights[i]
        if fight.boss and fight.name then
            kills = kills or {}
            kills[fight.name] = fight.seconds
        end
    end
    if not kills then return end
    if type(db.bosses) ~= "table" then db.bosses = {} end
    local place = db.bosses[key]
    if not place then
        place = {}
        db.bosses[key] = place
    end
    local priors = session.priors
    if type(priors) ~= "table" then
        priors = {}
        session.priors = priors
    end
    for name, seconds in pairs(kills) do
        if priors[name] == nil then priors[name] = place[name] or false end
        if seconds >= Model.MIN_SECONDS and (not place[name] or seconds < place[name]) then place[name] = seconds end
    end
end

function Model.Left(db, place, dead, now)
    local run = db.current.run
    if not run then return nil end
    if place.zone == "instance" then
        if run.leftAt and placeKey(run) == (place.instance or place.name) then run.leftAt = nil end
        return nil
    end
    if dead or run.leftAt then return nil end
    run.leftAt = now
    Model.SettleBosses(db, run)
    return run
end

function Model.Close(db, kind, now)
    local session = db.current[kind]
    if not session then return end
    db.current[kind] = nil
    if kind == "run" then Model.SettleBosses(db, session) end
    if Model.HasContent(session) then
        local list = db.history[kind]
        local item = summary(session)
        item.full = Model.Archive(session)
        list[#list + 1] = item
        prune(db, now)
    end
end

function Model.OnLogin(db, now)
    Model.Close(db, "world", now)
    Model.Close(db, "pvp", now)
end

function Model.Holds(db, session)
    if not session then return false end
    local kind = session.kind
    if db.current[kind] == session then return true end
    local list = db.history[kind]
    if not list then return false end
    for i = #list, 1, -1 do
        if list[i].full == session then return true end
    end
    return false
end

local browsePool, archived = {}, {}

local function byFinish(a, b) return a.finish > b.finish end

local function browseEntry(n, session, live, finish)
    local entry = browsePool[n]
    if not entry then
        entry = {}
        browsePool[n] = entry
    end
    entry.session, entry.live, entry.finish = session, live, finish
    return entry
end

function Model.Browse(db, out)
    for i = #out, 1, -1 do out[i] = nil end
    for i = #archived, 1, -1 do archived[i] = nil end
    local n = 0
    for i = 1, #Model.KINDS do
        local session = db.current[Model.KINDS[i]]
        if Model.HasContent(session) then
            n = n + 1
            out[n] = browseEntry(n, session, true, session.lastAt)
        end
    end
    local used = n
    for i = 1, #Model.KINDS do
        local list = db.history[Model.KINDS[i]]
        for k = #list, 1, -1 do
            local item = list[k]
            if item.full then
                used = used + 1
                archived[#archived + 1] = browseEntry(used, item.full, false, item.finish or 0)
            end
        end
    end
    table.sort(archived, byFinish)
    for i = 1, #archived do
        if n >= Model.BROWSE then break end
        n = n + 1
        out[n] = archived[i]
    end
    return out
end

local function stale(session, kind, now, fight)
    if kind == "run" then
        return session.instance ~= fight.instance or now - session.lastAt > Model.RUN_GRACE
    end
    return now - session.lastAt > Model.IDLE_SECONDS
end

function Model.SessionFor(db, kind, now, fight)
    local session = db.current[kind]
    if session and stale(session, kind, now, fight) then
        Model.Close(db, kind, now)
        session = nil
    end
    if not session then
        session = newSession(kind, now, fight)
        db.current[kind] = session
    end
    Model.Complete(session)
    return session
end

local MAPS = { "spells", "casts", "kicks", "targets", "takenSpells", "healSpells", "fights", "members" }

function Model.Complete(session)
    for i = 1, #MAPS do
        if type(session[MAPS[i]]) ~= "table" then session[MAPS[i]] = {} end
    end
    if type(session.hits) ~= "table" then session.hits = Model.NewCounts() end
    if type(session.avoid) ~= "table" then session.avoid = Model.NewCounts() end
    return session
end

local function addCounts(into, from)
    if not from then return end
    for i = 1, Model.SLOTS do into[i] = into[i] + (from[i] or 0) end
end

local function record(db, kind, fight, now)
    if fight.seconds < Model.MIN_SECONDS then return false end
    local best = db.records[kind]
    if not best then
        best = { dps = 0, damage = 0, healing = 0 }
        db.records[kind] = best
    end
    local dps = fight.damage / fight.seconds
    local fresh = false
    if dps > best.dps then
        best.dps, best.dpsAt, fresh = dps, now, true
    end
    if fight.damage > best.damage then
        best.damage, best.damageAt, fresh = fight.damage, now, true
    end
    if fight.healing > (best.healing or 0) then
        best.healing, best.healingAt, fresh = fight.healing, now, true
    end
    return fresh
end

function Model.OwnInterrupts(session)
    for _, m in pairs(session.members) do
        if m.me then return m.interrupts or 0 end
    end
    return 0
end

local secret = issecretvalue or function() return false end

function Model.NoteRecords(records, spells, casts, index, place)
    if type(spells) ~= "table" then return end
    for name, amount in pairs(spells) do
        if not secret(amount) and type(amount) == "number" and amount > 0 then
            local rec = records[name]
            if not rec then
                rec = { f = 0, t = 0 }
                records[name] = rec
            end
            rec.f = rec.f + 1
            if amount > rec.t then rec.t, rec.ti, rec.tn = amount, index, place end
            local count = casts and casts[name]
            if type(count) == "number" and not secret(count) and count > 0 then
                rec.cd, rec.cn = (rec.cd or 0) + amount, (rec.cn or 0) + count
                local per = amount / count
                if per > (rec.b or 0) then rec.b, rec.c, rec.bi, rec.bn = per, count, index, place end
            end
        end
    end
end

function Model.PruneRecords(records, keep)
    for name in pairs(records) do
        if not keep[name] then records[name] = nil end
    end
end

local function recordsFor(owner, field)
    local all = owner.records
    if type(all) ~= "table" then
        all = {}
        owner.records = all
    end
    local map = all[field]
    if not map then
        map = {}
        all[field] = map
    end
    return map
end

Model.RecordsFor = recordsFor

local recordOut = {}

function Model.Records(owner, field, name, total)
    local all = owner and owner.records
    local rec = type(all) == "table" and type(all[field]) == "table" and all[field][name]
    if type(rec) ~= "table" or (rec.f or 0) < 1 or type(total) ~= "number" or secret(total) then return nil end
    local out = recordOut
    out.mark, out.where = nil, nil
    if field ~= "taken" and rec.b and (rec.cn or 0) > 0 then
        out.avgLabel, out.avg = "Average cast", rec.cd / rec.cn
        out.bestLabel, out.best = "Best cast", rec.b
        out.mark = rec.c == 1 and "exact" or "approx"
        out.index, out.place = rec.bi, rec.bn
    else
        out.avgLabel, out.avg = "Average per fight", total / rec.f
        out.bestLabel, out.best = field == "taken" and "Worst fight" or "Best fight", rec.t
        out.index, out.place = rec.ti, rec.tn
    end
    if out.index then
        out.where = "Fight " .. out.index .. (out.place and out.place ~= "" and (" · " .. out.place) or "")
    elseif out.place then
        out.where = out.place
    end
    if out.mark == "approx" and rec.c then
        out.where = (out.where and (out.where .. " · ") or "") .. rec.c .. " casts"
    end
    return out
end

function Model.AddMembers(session, fight)
    if not fight.members then return end
    local members = session.members
    for name, m in pairs(fight.members) do
        local into = members[name]
        if not into then
            into = { name = name }
            for _, field in ipairs(Model.MEMBER_FIELDS) do into[field] = 0 end
            members[name] = into
        end
        for _, field in ipairs(Model.MEMBER_FIELDS) do into[field] = into[field] + (m[field] or 0) end
        into.class = m.class or into.class
        into.role = m.role or into.role
        into.guid = m.guid or into.guid
        if m.me then into.me = true end
        into.lastId = fight.id
        if m.spells then
            local spells = type(into.spells) == "table" and into.spells or {}
            into.spells = spells
            for _, field in ipairs(Model.MEMBER_SPELL_FIELDS) do
                local from = m.spells[field]
                if from and next(from) then
                    local map = spells[field] or {}
                    spells[field] = map
                    Model.AddCapped(map, from, Model.MEMBER_SPELL_CAP)
                    local recs = recordsFor(into, field)
                    Model.NoteRecords(recs, from, nil, session.count, fight.name)
                    Model.PruneRecords(recs, map)
                end
            end
        end
    end
    local size = 0
    for _ in pairs(members) do size = size + 1 end
    if size <= Model.MEMBER_CAP then return end
    local list = {}
    for name, m in pairs(members) do list[#list + 1] = { name, m.damage + m.healing, m.me } end
    table.sort(list, function(a, b)
        if a[3] ~= b[3] then return a[3] == true end
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[1] < b[1]
    end)
    for i = Model.MEMBER_CAP + 1, #list do members[list[i][1]] = nil end
end

local function byDamage(a, b)
    if a.damage ~= b.damage then return a.damage > b.damage end
    return a.name < b.name
end

local function byTotal(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.name < b.name
end

local OWN_SPELLS = { damage = "spells", healing = "healSpells", taken = "takenSpells" }

function Model.MemberBreakdown(member, field, session)
    if not member then return nil end
    if member.me and session then
        local own = session[OWN_SPELLS[field]]
        if type(own) == "table" and next(own) then return own end
    end
    local spells = type(member.spells) == "table" and member.spells[field]
    if type(spells) == "table" and next(spells) then return spells end
    return nil
end

function Model.TopParty(members, limit, out)
    for i = #out, 1, -1 do out[i] = nil end
    for name, m in pairs(members or {}) do
        local damage, healing = m.damage or 0, m.healing or 0
        if damage > 0 or healing > 0 then
            out[#out + 1] = { name = name, class = m.class, damage = damage, healing = healing, taken = m.taken or 0, me = m.me }
        end
    end
    table.sort(out, byDamage)
    for i = #out, limit + 1, -1 do out[i] = nil end
    return out
end

Model.METRIC_COLUMN = { damage = 3, healing = 4, taken = 5 }

function Model.MemberValue(fight, name, column)
    local party = fight and fight.party
    if not party then return nil end
    for i = 1, #party do
        local member = party[i]
        if member[1] == name then return member[column] or 0 end
    end
    return nil
end

local rosterAll, rosterPool, rosterIndex = {}, {}, {}

function Model.PartyRoster(points, count, limit, out, column)
    column = column or Model.METRIC_COLUMN.damage
    for i = #out, 1, -1 do out[i] = nil end
    for i = #rosterAll, 1, -1 do rosterAll[i] = nil end
    for name in pairs(rosterIndex) do rosterIndex[name] = nil end
    for i = 1, count do
        local party = points[i].party
        if party and #party > 1 then
            for p = 1, #party do
                local member = party[p]
                local name = member[1]
                local entry = rosterIndex[name]
                if not entry then
                    local n = #rosterAll + 1
                    entry = rosterPool[n]
                    if not entry then
                        entry = {}
                        rosterPool[n] = entry
                    end
                    entry.name, entry.class, entry.total, entry.me = name, member[2], 0, nil
                    rosterAll[n], rosterIndex[name] = entry, entry
                end
                entry.total = entry.total + (member[column] or 0)
                entry.class = member[2] or entry.class
                if member[6] then entry.me = true end
            end
        end
    end
    table.sort(rosterAll, byTotal)
    local me
    for i = 1, #rosterAll do
        if rosterAll[i].me then
            me = rosterAll[i]
            out[1] = me
            break
        end
    end
    for i = 1, #rosterAll do
        if #out >= limit then break end
        if rosterAll[i] ~= me then out[#out + 1] = rosterAll[i] end
    end
    return #out
end

function Model.RankMembers(members, field, limit, out)
    for i = #out, 1, -1 do out[i] = nil end
    local total = 0
    for _, m in pairs(members or {}) do
        if m[field] > 0 then
            out[#out + 1] = m
            total = total + m[field]
        end
    end
    table.sort(out, function(a, b) if a[field] ~= b[field] then return a[field] > b[field] end return a.name < b.name end)
    for i = #out, limit + 1, -1 do out[i] = nil end
    return out, total
end

local function Short(n)
    n = math.floor(n + 0.5)
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fK", n / 1000) end
    return tostring(n)
end
Model.ShortNumber = Short

function Model.Fold(db, fight, now)
    if not Model.Pass(db, fight.id, fight.name) then return nil end
    local kind = fight.kind
    local session = Model.SessionFor(db, kind, now, fight)
    session.lastAt = now
    session.epoch = db.epoch or 1
    session.seconds = session.seconds + fight.seconds
    session.damage = session.damage + fight.damage
    session.healing = session.healing + fight.healing
    session.taken = session.taken + fight.taken
    session.deaths = session.deaths + (fight.deaths or 0)
    session.count = session.count + 1
    Model.AddCapped(session.spells, fight.spells, Model.SPELL_CAP)
    Model.AddCapped(session.casts, fight.casts, Model.SPELL_CAP)
    Model.AddCapped(session.kicks, fight.kicks, Model.SPELL_CAP)
    Model.AddCapped(session.targets, fight.targets, Model.TARGET_CAP)
    Model.AddCapped(session.takenSpells, fight.takenSpells, Model.TARGET_CAP)
    Model.AddCapped(session.healSpells, fight.healSpells, Model.TARGET_CAP)
    for field, key in pairs(OWN_SPELLS) do
        local from = fight[key]
        if from and next(from) then
            local recs = recordsFor(session, field)
            Model.NoteRecords(recs, from, field ~= "taken" and fight.casts or nil, session.count, fight.name)
            Model.PruneRecords(recs, session[key])
        end
    end
    Model.AddMembers(session, fight)
    addCounts(session.hits, fight.hits)
    addCounts(session.avoid, fight.avoid)
    if fight.seconds >= Model.MIN_SECONDS then
        local dps = fight.damage / fight.seconds
        if dps > session.best then session.best = dps end
    end
    local entry = { id = fight.id, at = now, seconds = fight.seconds, damage = fight.damage, healing = fight.healing, taken = fight.taken, name = fight.name, boss = fight.boss or nil, deaths = (fight.deaths or 0) > 0 and fight.deaths or nil }
    if fight.party and (kind == "run" or #fight.party > 1) then
        local party = {}
        for i = 1, math.min(#fight.party, Model.PARTY) do
            local member = fight.party[i]
            party[i] = { member.name, member.class, member.damage or 0, member.healing or 0, member.taken or 0, member.me or nil }
        end
        entry.party = party
    end
    local fights = session.fights
    fights[#fights + 1] = entry
    while #fights > Model.SESSION_FIGHTS do table.remove(fights, 1) end
    return session, record(db, kind, fight, now)
end

function Model.Compare(db, kind, name, value)
    local list = db.history[kind]
    local sum, count, best = 0, 0, 0
    for i = 1, #list do
        local item = list[i]
        if (not name or item.name == name) and item.dps > 0 then
            sum = sum + item.dps
            count = count + 1
            if item.dps > best then best = item.dps end
        end
    end
    local average = count > 0 and sum / count or 0
    local rec = db.records[kind]
    if rec and rec.dps > best and not name then best = rec.dps end
    return value or 0, average, best, count
end

function Model.Change(value, average)
    if not average or average <= 0 then return nil end
    return math.floor((value / average - 1) * 100 + 0.5)
end

function Model.Clock(seconds)
    seconds = math.floor((seconds or 0) + 0.5)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds % 3600 / 60)
    if hours > 0 then return string.format("%d:%02d:%02d", hours, minutes, seconds % 60) end
    return string.format("%d:%02d", minutes, seconds % 60)
end

function Model.FightDps(fight)
    if not fight or fight.seconds <= 0 then return 0 end
    return fight.damage / fight.seconds
end

local trendAll = {}

function Model.Timeline(session, limit, points, trend)
    for i = #points, 1, -1 do points[i] = nil end
    for i = #trend, 1, -1 do trend[i] = nil end
    local fights = session.fights
    Model.Trend(session, trendAll)
    local first = math.max(1, #fights - limit + 1)
    local top = 0
    for i = first, #fights do
        local n = #points + 1
        points[n], trend[n] = fights[i], trendAll[i]
        local dps = Model.FightDps(fights[i])
        if dps > top then top = dps end
        if trendAll[i] > top then top = trendAll[i] end
    end
    return #points, top
end

local function pullEntry(out, i)
    local pool = out.pool
    if not pool then
        pool = {}
        out.pool = pool
    end
    local entry = pool[i]
    if not entry then
        entry = {}
        pool[i] = entry
    end
    out[i] = entry
    return entry
end

function Model.Pulls(source, out, metric)
    for i = #out, 1, -1 do out[i] = nil end
    metric = Model.METRIC_COLUMN[metric] and metric or "damage"
    local column = Model.METRIC_COLUMN[metric]
    if source.fights then
        local start = source.start
        for i, fight in ipairs(source.fights) do
            local e = pullEntry(out, i)
            e.t0, e.s, e.d, e.party, e.boss, e.deaths = fight.at - start - fight.seconds, fight.seconds, fight.damage, fight.party, fight.boss and fight.name or nil, fight.deaths
            e.name, e.id = fight.name, fight.id
            local party = fight.party
            if party and #party > 0 then
                local sum = 0
                for p = 1, #party do sum = sum + (party[p][column] or 0) end
                e.v = sum
            else
                e.v = fight[metric] or 0
            end
        end
    else
        for i, pull in ipairs(source.pulls or {}) do
            local e = pullEntry(out, i)
            e.t0, e.s, e.d, e.party, e.boss, e.deaths = pull.o - pull.s, pull.s, pull.d, nil, pull.b, nil
            e.name, e.id = nil, nil
            e.v = metric == "damage" and pull.d or 0
        end
    end
    return out
end

function Model.PullLayout(pulls, width, gap)
    local n = #pulls
    if n == 0 then return 0, 0, 0 end
    local t0 = pulls[1].t0
    local t1, top, longest = t0, 0, 0
    for i = 1, n do
        local pull = pulls[i]
        local s = pull.s
        if pull.t0 < t0 then t0 = pull.t0 end
        if pull.t0 + s > t1 then t1 = pull.t0 + s end
        if s > longest then longest = s end
        local value = pull.v or pull.d
        if value > top then top = value end
    end
    local step = width / n
    local w = math.max(1, step - gap)
    for i = 1, n do
        local pull = pulls[i]
        pull.x, pull.w = (i - 1) * step, w
        pull.lw = longest > 0 and math.max(1, pull.s / longest * w) or w
    end
    return math.max(1, t1 - t0), top, step
end

local function compareRow(out, n, label, now, history, field, lower, best, percent)
    local sum, count = 0, 0
    for _, item in ipairs(history) do
        local value = field(item)
        if value then
            sum = sum + value
            count = count + 1
            if best == nil or (lower and value < best) or (not lower and value > best) then best = value end
        end
    end
    local row = out[n] or {}
    row.label, row.now, row.lower, row.percent = label, now, lower, percent
    row.average = count > 0 and sum / count or nil
    row.best = best
    out[n] = row
    return n
end

local function itemDps(item) return item.dps > 0 and item.dps or nil end
local function itemDamage(item) return item.damage end
local function itemHealing(item) return item.healing end
local function itemDeaths(item) return item.deaths end
local function itemTime(item) return item.finish - item.start end
local function itemCount(item) return item.count end
local shareField

local function itemShare(item)
    if item.share == nil and type(item.full) == "table" then
        item.share, item.shareOf = Model.Share(item.full)
        if item.share == nil then item.share = false end
    end
    if item.share and item.shareOf == shareField then return item.share end
    return nil
end

function Model.Share(session)
    local members = session and session.members
    if type(members) ~= "table" then return nil end
    local me, damage, healing, others = nil, 0, 0, 0
    for _, m in pairs(members) do
        damage = damage + (m.damage or 0)
        healing = healing + (m.healing or 0)
        if m.me then me = m elseif (m.damage or 0) > 0 or (m.healing or 0) > 0 then others = others + 1 end
    end
    if not me or others == 0 then return nil end
    local field = (me.healing or 0) > (me.damage or 0) and "healing" or "damage"
    local total = field == "healing" and healing or damage
    if total <= 0 then return nil end
    return (me[field] or 0) / total, field
end

local compareHistory = {}

function Model.CompareRows(store, session, out)
    for i = #out, 1, -1 do out[i] = nil end
    local history = compareHistory
    for i = #history, 1, -1 do history[i] = nil end
    for _, item in ipairs(store.history[session.kind] or {}) do
        if item.full ~= session and (session.kind ~= "run" or item.name == session.name) then history[#history + 1] = item end
    end
    local record = store.records[session.kind]
    local n = 0
    n = compareRow(out, n + 1, "DPS", Model.Average(session), history, itemDps, false, session.kind ~= "run" and record and record.dps > 0 and record.dps or nil)
    n = compareRow(out, n + 1, "Damage", session.damage, history, itemDamage, false)
    n = compareRow(out, n + 1, "Healing", session.healing, history, itemHealing, false)
    n = compareRow(out, n + 1, "Deaths", session.deaths, history, itemDeaths, true)
    if session.kind == "run" then
        n = compareRow(out, n + 1, "Run time", session.lastAt - session.start, history, itemTime, true)
        local share, of = Model.Share(session)
        if share then
            shareField = of
            compareRow(out, n + 1, of == "healing" and "Heal share" or "Your share", share, history, itemShare, false, nil, true)
        end
    else
        compareRow(out, n + 1, "Fights", session.count, history, itemCount, false)
    end
    return out, #history
end

Model.SLOT_NAMES = { "Hit", "Crit", "Glancing", "Crushing", "Miss", "Dodge", "Parry", "Block", "Resist", "Immune", "Absorb", "Reflect", "Evade" }

local function byAmount(a, b)
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[1] < b[1]
end

function Model.Ranked(map, limit, out)
    local pool = out.pool
    if not pool then
        pool = {}
        out.pool = pool
    end
    for i = #out, 1, -1 do out[i] = nil end
    local total, n = 0, 0
    for name, amount in pairs(map or {}) do
        n = n + 1
        local pair = pool[n]
        if not pair then
            pair = {}
            pool[n] = pair
        end
        pair[1], pair[2] = name, amount
        out[n] = pair
        total = total + amount
    end
    table.sort(out, byAmount)
    for i = #out, limit + 1, -1 do out[i] = nil end
    return out, total
end

function Model.CritRate(counts)
    local landed = counts[Model.HIT] + counts[Model.CRIT] + counts[Model.GLANCE] + counts[Model.CRUSH]
    if landed == 0 then return nil end
    return counts[Model.CRIT] / landed
end

function Model.AvoidRate(counts)
    local avoided, total = Model.Avoided(counts)
    if total == 0 then return nil end
    return avoided / total
end

local function lastFight(session)
    return session.fights[#session.fights]
end

local function perFight(session, field)
    if session.count == 0 then return 0 end
    return session[field] / session.count
end

local function fightDps(fight)
    if not fight or fight.seconds <= 0 then return 0 end
    return fight.damage / fight.seconds
end

function Model.CurrentSession(store, zone)
    local kind = Model.KindOf(zone, false) or "world"
    local session = store.current[kind]
    if not session and kind == "world" and store.current.pvp then return store.current.pvp, "pvp" end
    return session, kind
end

function Model.LastRun(store, session)
    if session and session.kind == "run" then return session end
    if store.current.run then return store.current.run end
    local list = store.history.run
    return list[#list]
end

function Model.BestDps(store, kind)
    local record = store.records[kind]
    if record and record.dps > 0 then return record.dps end
    return nil
end

local RATIO_EMPTY = {}
local fightRatios, sessionRatios = {}, {}

local function Ratio(value, best)
    if not best or best <= 0 then return value > 0 and 1 or 0 end
    return math.min(1, value / best)
end
Model.Ratio = Ratio

function Model.FightRatios(store, fight, kind)
    local dps = fight.seconds > 0 and fight.damage / fight.seconds or 0
    local record = store.records[kind] or RATIO_EMPTY
    local out = fightRatios
    out[1], out[2], out[3] = Ratio(dps, record.dps), Ratio(fight.damage, record.damage), Ratio(fight.healing, record.healing)
    return dps, out
end

function Model.SessionRatios(store, session)
    local dps = Model.Average(session)
    local history = store.history[session.kind]
    local damage, healing = 0, 0
    for i = 1, #history do
        local item = history[i]
        if item.damage > damage then damage = item.damage end
        if item.healing > healing then healing = item.healing end
    end
    local out = sessionRatios
    out[1], out[2], out[3] = Ratio(dps, (store.records[session.kind] or RATIO_EMPTY).dps), Ratio(session.damage, damage), Ratio(session.healing, healing)
    return dps, out
end

local function HelpHeroes(session, store)
    local counted = 0
    local fights = session.fights
    for i = 1, #fights do
        if fights[i].seconds >= Model.MIN_SECONDS then counted = counted + 1 end
    end
    local saved, records = 0, 0
    if store then
        for _, kind in ipairs(Model.KINDS) do
            saved = saved + #store.history[kind]
            local record = store.records[kind]
            if record and record.dps > 0 then records = records + 1 end
        end
    end
    return {
        { label = session.kind == "run" and "Pulls" or "Fights", value = session.count, note = "this session" },
        { label = "In averages", value = counted, note = Model.MIN_SECONDS .. " s or longer" },
        { label = "Saved", value = saved, note = "earlier sessions" },
        { label = "Records", text = records .. " / " .. #Model.KINDS, note = "world, PvP, runs" },
    }
end

function Model.Heroes(tab, session, store)
    if tab == "?" then return HelpHeroes(session, store) end
    local last = lastFight(session)
    if tab == "GRAPH" then
        local record = store and store.records[session.kind]
        local average = Model.Average(session)
        local wall = session.lastAt - session.start
        return {
            { label = "Best DPS", value = record and record.dps > 0 and record.dps or nil, note = record and "your record" or "no record yet" },
            { label = "Average", value = average, note = session.count .. (session.count == 1 and " fight" or " fights") },
            { label = "Time fighting", text = Model.Clock(session.seconds), note = wall > 0 and ("of " .. Model.Clock(wall)) or nil },
            { label = session.kind == "run" and "Pulls" or "Fights", value = session.count, note = session.kind == "run" and session.name or nil },
        }
    end
    if tab == "DEF" then
        local avoid = Model.AvoidRate(session.avoid)
        return {
            { label = "Taken", value = session.taken, change = last and Model.Change(last.taken, perFight(session, "taken")) },
            { label = "Avoided", value = avoid, percent = true, note = avoid and "of attacks on you" or "no attacks yet" },
            { label = "Healing", value = session.healing, change = last and Model.Change(last.healing, perFight(session, "healing")) },
            { label = "Deaths", value = session.deaths, note = "this session" },
        }
    end
    if tab == "PARTY" then
        local ranked, total = Model.RankMembers(session.members, "damage", Model.MEMBER_CAP, {})
        local rank, mine, interrupts, myInterrupts = nil, nil, 0, 0
        for i, m in ipairs(ranked) do
            if m.me then rank, mine = i, m.damage end
        end
        for _, m in pairs(session.members) do
            interrupts = interrupts + m.interrupts
            if m.me then myInterrupts = m.interrupts end
        end
        return {
            { label = "Your rank", text = rank and (rank .. " / " .. #ranked) or "-", note = #ranked > 1 and "by damage" or "solo" },
            { label = "Your share", value = (mine and total > 0) and mine / total or nil, percent = true, note = "of group damage" },
            { label = "Group DPS", value = session.seconds > 0 and total / session.seconds or 0, note = "while you fought" },
            { label = "Interrupts", value = interrupts, note = myInterrupts .. " yours" },
        }
    end
    local top, total = Model.Ranked(session.spells, 1, {})
    local crit = Model.CritRate(session.hits)
    return {
        { label = "DPS", value = fightDps(last), change = last and Model.Change(fightDps(last), Model.Average(session)) },
        { label = "Damage", value = session.damage, change = last and Model.Change(last.damage, perFight(session, "damage")) },
        { label = "Crit", value = crit, percent = true, note = crit and "of your hits" or "no hits yet" },
        { label = "Top ability", text = top[1] and top[1][1] or "-", note = top[1] and total > 0 and string.format("%d%% of damage", math.floor(top[1][2] / total * 100 + 0.5)) or nil },
    }
end

SA_MeterModel = Model

do
local Gold = {}

Gold.ITEMS, Gold.REWARDS, Gold.ZONES, Gold.DAYS, Gold.WEEK = 30, 20, 20, 28, 7
Gold.RATE_MIN, Gold.XP_MIN = 600, 120
Gold.SOURCES = { "coins", "quest", "other", "grey", "white", "green" }
Gold.CASH = { coins = true, quest = true, other = true }
Gold.LABELS = { coins = "Loot coins", quest = "Quest rewards", other = "Other income", grey = "Grey items", white = "White items", green = "Green and better" }

function Gold.New()
    return { coins = 0, quest = 0, other = 0, grey = 0, white = 0, green = 0, best = 0, spent = 0, sold = 0, seconds = 0, xp = 0, xpQuest = 0, items = {}, rewards = {}, zones = {} }
end

function Gold.Complete(book)
    for i = 1, #Gold.SOURCES do book[Gold.SOURCES[i]] = book[Gold.SOURCES[i]] or 0 end
    book.spent, book.seconds, book.sold = book.spent or 0, book.seconds or 0, book.sold or 0
    book.xp, book.xpQuest = book.xp or 0, book.xpQuest or 0
    book.best = book.best or book.grey + book.white + book.green
    if type(book.items) ~= "table" then book.items = {} end
    if type(book.rewards) ~= "table" then book.rewards = {} end
    if type(book.zones) ~= "table" then book.zones = {} end
    return book
end

function Gold.Bucket(quality)
    if quality == 0 then return "grey" end
    if quality == 1 then return "white" end
    return "green"
end

local function total(entry) return entry.coins + entry.quest + entry.other + entry.items end

local function cap(map, limit, value, keep)
    local size = 0
    for _ in pairs(map) do size = size + 1 end
    while size > limit do
        local low, lowValue
        for name, entry in pairs(map) do
            local v = value(entry)
            if name ~= keep and (lowValue == nil or v < lowValue or (v == lowValue and name > low)) then low, lowValue = name, v end
        end
        map[low] = nil
        size = size - 1
    end
end

local function itemBest(entry) return entry.best or entry.value end
local function rewardValue(entry) return entry end

local function newZone() return { coins = 0, quest = 0, other = 0, items = 0, farm = 0, seconds = 0 } end

local function zoneOf(book, zone)
    if type(zone) ~= "string" or zone == "" then return nil end
    local entry = book.zones[zone]
    if not entry then
        entry = newZone()
        book.zones[zone] = entry
        cap(book.zones, Gold.ZONES, total, zone)
    end
    return entry
end

local function farm(entry, copper) entry.farm = (entry.farm or 0) + copper end

function Gold.Add(book, source, copper, zone)
    if not Gold.CASH[source] or type(copper) ~= "number" or copper <= 0 then return false end
    book[source] = book[source] + copper
    local entry = zoneOf(book, zone)
    if entry then
        entry[source] = entry[source] + copper
        if source == "coins" then farm(entry, copper) end
    end
    book.touched = true
    return true
end

function Gold.Move(book, from, to, copper, zone)
    if not Gold.CASH[from] or not Gold.CASH[to] or type(copper) ~= "number" or copper <= 0 then return false end
    copper = math.min(copper, book[from])
    if copper <= 0 then return false end
    book[from], book[to] = book[from] - copper, book[to] + copper
    local entry = zone and book.zones[zone]
    if entry then
        local moved = math.min(copper, entry[from])
        entry[from], entry[to] = entry[from] - moved, entry[to] + moved
        if to == "coins" then farm(entry, moved) end
    end
    return true
end

function Gold.Quest(book, name, copper, zone, moved)
    if type(copper) ~= "number" or copper <= 0 then return false end
    if moved then
        Gold.Move(book, "other", "quest", copper, zone)
    else
        Gold.Add(book, "quest", copper, zone)
    end
    if type(name) == "string" and name ~= "" then
        local before = book.rewards[name]
        book.rewards[name] = (before or 0) + copper
        if not before then cap(book.rewards, Gold.REWARDS, rewardValue) end
    end
    book.touched = true
    return true
end

function Gold.Item(book, name, quality, count, copper, zone, best)
    if type(name) ~= "string" or type(copper) ~= "number" or copper < 0 then return false end
    best = math.max(best or copper, copper)
    if best <= 0 then return false end
    local bucket = Gold.Bucket(quality)
    book[bucket], book.best = book[bucket] + copper, book.best + best
    local entry = book.items[name]
    local fresh = not entry
    if fresh then
        entry = { value = 0, best = 0, count = 0, quality = quality }
        book.items[name] = entry
    end
    entry.best = itemBest(entry) + best
    entry.value, entry.count = entry.value + copper, entry.count + (count or 1)
    if fresh then cap(book.items, Gold.ITEMS, itemBest) end
    local zoneEntry = zoneOf(book, zone)
    if zoneEntry then
        zoneEntry.items = zoneEntry.items + copper
        farm(zoneEntry, best)
    end
    book.touched = true
    return true
end

function Gold.Spend(book, copper)
    if type(copper) ~= "number" or copper <= 0 then return false end
    book.spent = book.spent + copper
    book.touched = true
    return true
end

function Gold.Sell(book, copper)
    if type(copper) ~= "number" or copper <= 0 then return false end
    book.sold = book.sold + copper
    return true
end

function Gold.Time(book, seconds, zone)
    if type(seconds) ~= "number" or seconds <= 0 then return false end
    book.seconds = book.seconds + seconds
    local entry = zoneOf(book, zone)
    if entry then entry.seconds = (entry.seconds or 0) + seconds end
    return true
end

function Gold.XP(book, amount)
    if type(amount) ~= "number" or amount <= 0 then return false end
    book.xp = book.xp + amount
    return true
end

function Gold.QuestXP(book, amount)
    if type(amount) ~= "number" or amount <= 0 then return false end
    book.xpQuest = book.xpQuest + amount
    return true
end

function Gold.XPRate(book, waiting)
    local seconds = book.seconds + (waiting or 0)
    if book.xp <= 0 or seconds < Gold.XP_MIN then return nil end
    return book.xp / seconds * 3600
end

function Gold.ZoneRate(entry)
    local seconds = entry.seconds or 0
    if seconds < Gold.RATE_MIN then return nil end
    return (entry.farm or 0) / seconds * 3600
end

function Gold.Totals(book)
    local cash = book.coins + book.quest + book.other
    local items = book.grey + book.white + book.green
    local unsold = math.max(0, items - book.sold)
    return cash, items, cash - book.spent, cash + unsold, unsold
end

function Gold.Kept(book, key, keep)
    if Gold.CASH[key] then return book[key] end
    return book[key] * keep
end

function Gold.PerHour(book, value)
    if book.seconds <= 0 then return nil end
    return value / book.seconds * 3600
end

local LISTS = { "items", "rewards", "zones" }

function Gold.Clear(book)
    for i = 1, #Gold.SOURCES do book[Gold.SOURCES[i]] = 0 end
    book.best, book.spent, book.seconds, book.sold, book.touched = 0, 0, 0, 0, nil
    book.xp, book.xpQuest = 0, 0
    for i = 1, #LISTS do
        local map = book[LISTS[i]]
        for name in pairs(map) do map[name] = nil end
    end
    return book
end

function Gold.Merge(into, from)
    for i = 1, #Gold.SOURCES do
        local key = Gold.SOURCES[i]
        into[key] = into[key] + (from[key] or 0)
    end
    into.xp, into.xpQuest = into.xp + (from.xp or 0), into.xpQuest + (from.xpQuest or 0)
    into.best = into.best + (from.best or (from.grey or 0) + (from.white or 0) + (from.green or 0))
    into.spent, into.seconds, into.sold = into.spent + (from.spent or 0), into.seconds + (from.seconds or 0), into.sold + (from.sold or 0)
    for name, entry in pairs(from.items or {}) do
        local mine = into.items[name]
        if not mine then
            mine = { value = 0, best = 0, count = 0, quality = entry.quality }
            into.items[name] = mine
        end
        mine.value, mine.best, mine.count = mine.value + entry.value, mine.best + itemBest(entry), mine.count + entry.count
    end
    for name, copper in pairs(from.rewards or {}) do into.rewards[name] = (into.rewards[name] or 0) + copper end
    for name, entry in pairs(from.zones or {}) do
        local mine = into.zones[name]
        if not mine then
            mine = newZone()
            into.zones[name] = mine
        end
        mine.coins, mine.quest, mine.other, mine.items = mine.coins + entry.coins, mine.quest + entry.quest, mine.other + entry.other, mine.items + entry.items
        mine.farm, mine.seconds = mine.farm + (entry.farm or 0), mine.seconds + (entry.seconds or 0)
    end
    if from.touched then into.touched = true end
    return into
end

function Gold.Week(days, keys, out)
    Gold.Clear(out)
    for i = 1, #keys do
        local book = days[keys[i]]
        if book then Gold.Merge(out, book) end
    end
    return out
end

function Gold.PruneDays(days, keep)
    local keys = {}
    for key in pairs(days) do keys[#keys + 1] = key end
    if #keys <= keep then return 0 end
    table.sort(keys)
    local removed = #keys - keep
    for i = 1, removed do days[keys[i]] = nil end
    return removed
end

local rankPool = {}

local function byValue(a, b)
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[1] < b[1]
end

local RANK = {
    items = function(row, entry)
        row[2], row[3], row[4] = entry.value, entry.quality, entry.count
        return entry.value > 0
    end,
    best = function(row, entry)
        row[2], row[3], row[4], row[5] = itemBest(entry), entry.quality, entry.count, entry.value
        return true
    end,
    rewards = function(row, entry)
        row[2] = entry
        return true
    end,
    zones = function(row, entry)
        row[2], row[3] = total(entry), entry
        return row[2] > 0
    end,
    rates = function(row, entry)
        row[2], row[3] = Gold.ZoneRate(entry) or -1, entry
        return (entry.farm or 0) > 0
    end,
}

function Gold.Ranked(map, kind, limit, out)
    for i = #out, 1, -1 do out[i] = nil end
    local pool = rankPool[kind]
    if not pool then
        pool = {}
        rankPool[kind] = pool
    end
    local n, read = 1, RANK[kind]
    for name, entry in pairs(map) do
        local row = pool[n]
        if not row then
            row = {}
            pool[n] = row
        end
        row[1] = name
        if read(row, entry) then
            out[n] = row
            n = n + 1
        end
    end
    table.sort(out, byValue)
    for i = #out, limit + 1, -1 do out[i] = nil end
    return out
end

function Gold.CoinText(copper, short)
    copper = math.floor((copper or 0) + 0.5)
    local sign = copper < 0 and "-" or ""
    copper = math.abs(copper)
    local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
    if g > 0 then
        if short then return string.format("%s%d|cffffd100g|r %d|cffc7ccd4s|r", sign, g, s) end
        return string.format("%s%d|cffffd100g|r %d|cffc7ccd4s|r %d|cffc8814ac|r", sign, g, s, c)
    end
    if s > 0 then return string.format("%s%d|cffc7ccd4s|r %d|cffc8814ac|r", sign, s, c) end
    return string.format("%s%d|cffc8814ac|r", sign, c)
end

local MAGIC = "([%(%)%.%+%-%*%?%[%]%^%$])"

function Gold.LootPattern(format)
    if type(format) ~= "string" or format == "" then return nil end
    local pattern = format:gsub("%.$", "")
    pattern = pattern:gsub(MAGIC, "%%%1")
    pattern = pattern:gsub("%%s", "(.-)")
    pattern = pattern:gsub("%%d", "(%%d+)")
    return "^" .. pattern .. "%.?$"
end

function Gold.ParseLoot(text, single, multi)
    if type(text) ~= "string" then return nil end
    if multi then
        local link, count = text:match(multi)
        if link then return link, tonumber(count) or 1 end
    end
    if single then
        local link = text:match(single)
        if link then return link, 1 end
    end
    return nil
end

SA_MeterGold = Gold
end
