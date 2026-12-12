local SoundAlerter = SoundAlerter
local Model = {}

local DURABILITY_REARM = 5

Model.NOTICES = {
    { key = "duel", label = "Duel request", file = "noticeduel", phrase = "Duel request", always = false, group = "Requests", when = "Someone challenges you to a duel." },
    { key = "summon", label = "Summon", file = "noticesummon", phrase = "Summon", always = false, group = "Requests", when = "You are being summoned." },
    { key = "resurrect", label = "Resurrect request", file = "resurrection", phrase = "Resurrection", always = false, group = "Requests", when = "Someone offers to resurrect you." },
    { key = "invite", label = "Group invite", file = "noticeinvite", phrase = "Group invite", always = false, group = "Requests", when = "Someone invites you to a group." },
    { key = "queue", label = "Queue ready", file = "noticequeue", phrase = "Queue ready", always = true, group = "Queues", when = "A queue pops." },
    { key = "readyCheck", label = "Ready check", file = "noticereadycheck", phrase = "Ready check", always = true, group = "Queues", when = "A ready check starts." },
    { key = "durability", label = "Low durability", file = "noticedurability", phrase = "Low durability", always = false, group = "Warnings", when = "Your most worn item runs low." },
    { key = "drowning", label = "Drowning", file = "noticedrowning", phrase = "Drowning", always = true, group = "Swimming", when = "Your breath runs low under water. A ring counts down the last seconds until you surface." },
}

Model.AVOIDS = { DODGE = "Dodge", PARRY = "Parry", MISS = "Miss", BLOCK = "Block", RESIST = "Resist", IMMUNE = "Immune", EVADE = "Evade", REFLECT = "Reflect" }
Model.POP_LANES = 3
Model.POP_WINDOW = 1.5
Model.TICK_GAP = 0.08

function Model.NewLanes()
    local lanes = {}
    for index = 1, Model.POP_LANES do lanes[index] = { count = 0, last = 0, since = 0 } end
    return lanes
end

function Model.Pop(lanes, word, now, window)
    local free, oldest
    for index = 1, #lanes do
        local lane = lanes[index]
        local held = lane.word
        if held == word and now - lane.last < window then
            lane.count = lane.count + 1
            lane.last = now
            return index, false
        end
        if not held then
            free = free or index
        elseif not oldest or lane.since < lanes[oldest].since then
            oldest = index
        end
    end
    local index = free or oldest
    local lane = lanes[index]
    lane.word, lane.count, lane.last, lane.since = word, 1, now, now
    return index, true
end

function Model.Free(lane)
    lane.word, lane.count = nil, 0
end

function Model.Rows(lanes, rows)
    for index = 1, #lanes do
        local lane = lanes[index]
        local row
        if lane.word then
            row = 0
            for other = 1, #lanes do
                local peer = lanes[other]
                if other ~= index and peer.word and (peer.since > lane.since or (peer.since == lane.since and other > index)) then row = row + 1 end
            end
        end
        rows[index] = row
    end
    return rows
end

Model.BUFF_LANES = 3
Model.BUFF_WARN = 60
Model.BUFF_LONG = 600

Model.BUFFS = {
    PRIEST = {
        { key = "innerFire", ids = { 588, 7128, 602, 1006, 10951, 10952 } },
        { key = "fortitude", party = true, ids = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 } },
    },
    MAGE = {
        { key = "armor", ids = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 } },
        { key = "intellect", party = true, manaOnly = true, ids = { 1459, 1460, 1461, 10156, 10157, 23028 } },
    },
    DRUID = {
        { key = "wild", party = true, ids = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 } },
        { key = "thorns", ids = { 467, 782, 1075, 8914, 9756, 9910 } },
    },
    PALADIN = {
        { key = "aura", ids = { 465, 643, 1032, 10290, 10291, 10292, 10293, 7294, 10298, 10299, 10300, 10301, 19746, 19876, 19895, 19896, 19888, 19897, 19898, 19891, 19899, 19900 } },
        { key = "blessing", party = true, ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 19742, 19850, 19852, 19853, 19854, 25290, 20217, 25898, 25782, 25916, 25894, 25918 } },
    },
    SHAMAN = {
        { key = "shield", ids = { 324, 325, 905, 945, 8134, 10431, 10432, 408510, 408514, 408519 } },
        { key = "imbue", weapon = "main", label = "Weapon imbue", ids = { 8017, 8018, 8019, 10399, 16314, 16315, 16316, 8024, 8027, 8030, 16339, 16341, 16342, 8033, 8038, 10456, 16355, 16356, 8232, 8235, 10486, 16362 } },
    },
    ROGUE = {
        { key = "mainPoison", weapon = "main", long = true, label = "Main hand poison", ids = { 2842 } },
        { key = "offPoison", weapon = "off", long = true, label = "Off hand poison", ids = { 2842 } },
    },
    WARLOCK = {
        { key = "armor", ids = { 687, 696, 706, 1086, 11733, 11734, 11735, 403619 } },
    },
    HUNTER = {
        { key = "aspect", ids = { 13161, 1299445, 1299446, 1299447, 5118, 469145, 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 13159, 415423, 20043, 20190 } },
    },
    WARRIOR = {
        { key = "shout", ids = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },
    },
}

function Model.BuffIndex(defs, index)
    for id in pairs(index) do index[id] = nil end
    for position = 1, #defs do
        local ids = defs[position].ids
        if not defs[position].weapon then
            for slot = 1, #ids do index[ids[slot]] = position end
        end
    end
    return index
end

function Model.Expiring(left, long, window)
    return long and type(left) == "number" and left > 0 and left <= window or false
end

function Model.IsLong(def, duration)
    if def.long then return true end
    return type(duration) == "number" and duration >= Model.BUFF_LONG
end

function Model.NextWake(now, expiration, long, window, current)
    if type(expiration) ~= "number" or expiration <= now then return current end
    local wake = expiration
    if long and expiration - window > now then wake = expiration - window end
    if not current or wake < current then return wake end
    return current
end

function Model.BuffRows(active, rows)
    local row = 0
    for index = 1, Model.BUFF_LANES do
        if active[index] then
            rows[index] = row
            row = row + 1
        else
            rows[index] = nil
        end
    end
    return rows
end

local BY_KEY = {}
for index = 1, #Model.NOTICES do BY_KEY[Model.NOTICES[index].key] = Model.NOTICES[index] end

local names

function Model.Names()
    if not names then
        local keys = {}
        for index = 1, #Model.NOTICES do keys[index] = Model.NOTICES[index].key end
        names = table.concat(keys, ", ")
    end
    return names
end

function Model.Find(key)
    return BY_KEY[key]
end

function Model.ShouldFire(state, key, now, spacing)
    local last = state[key]
    if last and now - last < spacing then return false end
    state[key] = now
    return true
end

function Model.Message(notice, who)
    if type(who) == "string" and who ~= "" then
        return notice.label .. " from " .. who
    end
    return notice.label
end

function Model.LowestPercent(readings)
    local lowest
    for index = 1, #readings do
        local current, maximum = readings[index][1], readings[index][2]
        if type(current) == "number" and type(maximum) == "number" and maximum > 0 then
            local percent = current / maximum * 100
            if not lowest or percent < lowest then lowest = percent end
        end
    end
    return lowest
end

function Model.DurabilityCrossing(state, percent, threshold)
    if type(percent) ~= "number" then return false end
    if percent >= threshold + DURABILITY_REARM then
        state.armed = true
        return false
    end
    if percent < threshold and state.armed ~= false then
        state.armed = false
        return true
    end
    return false
end

function Model.NewConfirmations(known, statuses)
    local fresh = 0
    for index = 1, #statuses do
        local status = statuses[index]
        if status == "confirm" and known[index] ~= "confirm" then fresh = fresh + 1 end
        known[index] = status
    end
    for index = #statuses + 1, #known do known[index] = nil end
    return fresh
end

function Model.BreathDelay(value, scale, paused, threshold)
    if type(value) ~= "number" or type(scale) ~= "number" or type(threshold) ~= "number" then return nil end
    if scale >= 0 or (paused and paused ~= 0) then return nil end
    local delay = value / (1000 * -scale) - threshold
    if delay < 0 then return 0 end
    return delay
end

function Model.BreathLeft(progress, scale)
    if type(progress) ~= "number" then return nil end
    scale = type(scale) == "number" and scale < 0 and scale or -1
    local left = math.ceil(progress / (1000 * -scale))
    if left < 0 then return 0 end
    return left
end

Model.CAST_SLOT = { target = 1, focus = 2, arena1 = 3, arena2 = 4, arena3 = 5 }
Model.CAST_SLOTS = 5
Model.CAST_UNIT_KEYS = { "enemyCastTarget", "enemyCastFocus", "enemyCastArena", "enemyCastArena", "enemyCastArena" }
Model.CAST_ZONE_KEYS = { world = "enemyCastWorld", battleground = "enemyCastBattleground", arena = "enemyCastArenaZone", instance = "enemyCastInstance" }

function Model.CastWatched(db, slot, zone)
    local unitKey = Model.CAST_UNIT_KEYS[slot]
    if not unitKey or not db[unitKey] then return false end
    local zoneKey = Model.CAST_ZONE_KEYS[zone]
    return zoneKey ~= nil and db[zoneKey] == true
end

function Model.CastEnd(state, outcome, channel)
    if state ~= "casting" and state ~= "channeling" then return nil end
    if outcome == "done" then
        if (state == "channeling") ~= (channel == true) then return nil end
        return "done"
    end
    if outcome == "interrupted" or outcome == "failed" then return outcome end
    return nil
end

function Model.CastRows(cards, rows)
    local row = 0
    for slot = 1, Model.CAST_SLOTS do
        local card = cards[slot]
        if card and card.live then
            rows[slot] = row
            row = row + 1
        else
            rows[slot] = nil
        end
    end
    return rows
end

function Model.FileLines()
    local lines = {}
    for index = 1, #Model.NOTICES do
        local notice = Model.NOTICES[index]
        lines[#lines + 1] = notice.file .. ".mp3 - say \"" .. notice.phrase .. "\""
    end
    return lines
end

SoundAlerter.NoticesModel = Model
