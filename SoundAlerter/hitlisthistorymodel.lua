local Model = SA_HitListModel

Model.FIRST_WEEK = 20790
Model.FIRST_MONTH = 24323
Model.HISTORY_MONTHS = 120
Model.AGREE = 3
Model.SETTLE = 600
Model.ANSWERS = 20
Model.PENDING_KEEP = 30 * 86400
Model.SETTLED_KEEP = 7 * 86400
Model.ASK_MAX = 28

local KINDS = { w = "week", m = "month" }
local LETTERS = { week = "w", month = "m" }
local TOP = { w = 7 * Model.CLAIM_DAILY, m = 31 * Model.CLAIM_DAILY }
local HEAD_HISTORY, HEAD_WIDE, HEAD_ASK = "W1|H|", "W2|H|", "W1|Q|"
local VOTERS = 2

local string_sub, string_match, string_gmatch = string.sub, string.match, string.gmatch
local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local table_insert, table_sort = table.insert, table.sort

local function Step(letter)
    return letter == "w" and Model.WEEK or 1
end

function Model.HistoryId(kind, key)
    return LETTERS[kind] .. key
end

function Model.HistoryParts(id)
    local letter, key = string_match(id, "^([wm])(%d+)$")
    return letter, tonumber(key)
end

function Model.Finished(letter, key, week, month)
    if type(key) ~= "number" then return false end
    if letter == "w" then
        local age = week - key
        return key >= Model.FIRST_WEEK and age > 0 and age % Model.WEEK == 0 and age <= Model.TITLE_LOG * Model.WEEK
    end
    return letter == "m" and key >= Model.FIRST_MONTH and key < month and month - key <= Model.HISTORY_MONTHS
end

function Model.CheckHistory(data)
    local history = data.history
    if type(history) ~= "table" then
        history = {}
        data.history = history
    end
    if type(history.pending) ~= "table" or history.voters ~= VOTERS then history.pending = {} end
    history.voters = VOTERS
    for id, period in pairs(history.pending) do
        local good = type(id) == "string" and string_match(id, "^[wm]%d+$") and type(period) == "table" and type(period.at) == "number" and type(period.last) == "number" and type(period.answers) == "table"
        if not good then
            history.pending[id] = nil
        else
            local count = 0
            for voter, answer in pairs(period.answers) do
                if type(answer) ~= "table" or type(answer.name) ~= "string" or type(answer.n) ~= "number" then
                    period.answers[voter] = nil
                else
                    count = count + 1
                end
            end
            period.count, period.tried = count, nil
        end
    end
    history.asks = type(history.asks) == "number" and history.asks or 0
    history.askDay = type(history.askDay) == "number" and history.askDay or 0
    return history
end

function Model.TitleItem(data, letter, key)
    local kind, log = KINDS[letter], data.titleLog
    for index = #log, 1, -1 do
        local item = log[index]
        if item.kind == kind and item.key == key then return item end
    end
    return nil
end

function Model.EncodeHistory(data, ids, used)
    local text, count = HEAD_HISTORY, 0
    for index = #used, 1, -1 do used[index] = nil end
    for _, id in ipairs(ids) do
        local letter, key = Model.HistoryParts(id)
        local item = letter and Model.TitleItem(data, letter, key)
        if item and item.count >= 1 and Model.Valid("p", item.name) then
            local part = (count > 0 and "," or "") .. id .. ":" .. item.name .. ":" .. math.min(item.count, TOP[letter])
            if count >= Model.MAX_ITEMS or #text + #part > Model.MAX_LENGTH then break end
            text, count = text .. part, count + 1
            if Model.Main(item.name) then text = HEAD_WIDE .. string_sub(text, 6) end
        end
        used[#used + 1] = id
    end
    if count == 0 then return nil end
    return text
end

function Model.DecodeHistory(text, out)
    if type(text) ~= "string" or #text > Model.MAX_LENGTH or Model.Letter(text) ~= "H" then return nil end
    local count = 0
    for part in string_gmatch(string_sub(text, 6) .. ",", "([^,]*),") do
        local letter, key, name, n = string_match(part, "^([wm])(%d+):([^:|]+):(%d+)$")
        key, n = tonumber(key), tonumber(n)
        count = count + 1
        if not letter or count > Model.MAX_ITEMS or not Model.Valid("p", name) or n < 1 or n > TOP[letter] then return nil end
        local item = out[count] or {}
        out[count] = item
        item.id, item.letter, item.key, item.name, item.n = letter .. key, letter, key, name, n
    end
    return count
end

function Model.MissingHistory(data, week, month, out)
    local count = 0
    for _, letter in ipairs({ "m", "w" }) do
        local step = Step(letter)
        local key = (letter == "w" and week or month) - step
        while Model.Finished(letter, key, week, month) do
            local item = Model.TitleItem(data, letter, key)
            if not (item and item.shared) then
                count = count + 1
                out[count] = letter .. key
            end
            key = key - step
        end
    end
    for index = count + 1, #out do out[index] = nil end
    return count
end

function Model.EncodeAsk(ids)
    local text, index, parts = HEAD_ASK, 1, 0
    while ids[index] do
        local letter, key = Model.HistoryParts(ids[index])
        local step, run = Step(letter), 1
        while ids[index + run] == letter .. (key - run * step) do run = run + 1 end
        local part = (parts > 0 and "," or "") .. letter .. key .. "x" .. run
        if parts >= Model.MAX_ITEMS or #text + #part > Model.MAX_LENGTH then break end
        text, parts, index = text .. part, parts + 1, index + run
    end
    if parts == 0 then return nil end
    return text
end

function Model.DecodeAsk(text, out)
    if type(text) ~= "string" or #text > Model.MAX_LENGTH or string_sub(text, 1, 5) ~= HEAD_ASK then return nil end
    local count, parts = 0, 0
    for part in string_gmatch(string_sub(text, 6) .. ",", "([^,]*),") do
        local letter, key, run = string_match(part, "^([wm])(%d+)x(%d+)$")
        key, run = tonumber(key), tonumber(run)
        parts = parts + 1
        if not letter or parts > Model.MAX_ITEMS or run < 1 or run > Model.HISTORY_MONTHS then return nil end
        for index = 0, run - 1 do
            count = count + 1
            out[count] = letter .. (key - index * Step(letter))
        end
    end
    for index = count + 1, #out do out[index] = nil end
    return count
end

function Model.HearHistory(data, heard, voter, now, week, month)
    if not Model.Finished(heard.letter, heard.key, week, month) then return false end
    Model.Board(data)
    local pending = Model.CheckedHistory(data).pending
    local period = pending[heard.id]
    if not period then
        period = { at = now, last = now, count = 0, answers = {} }
        pending[heard.id] = period
    end
    local answer = period.answers[voter]
    if not answer then
        if period.count >= Model.ANSWERS then return false end
        answer = {}
        period.answers[voter] = answer
        period.count = period.count + 1
    end
    if answer.name ~= heard.name then period.tried = nil end
    answer.name, answer.n = heard.name, heard.n
    period.last = now
    return true
end

local checked = setmetatable({}, { __mode = "k" })

function Model.CheckedHistory(data)
    if not checked[data] then
        Model.CheckHistory(data)
        checked[data] = true
    end
    return data.history
end

function Model.Agreed(period, item)
    local votes, names, counts = {}, {}, {}
    local function add(name, n)
        local key = name:lower()
        votes[key] = (votes[key] or 0) + 1
        names[key] = names[key] or name
        counts[key] = counts[key] or {}
        counts[key][votes[key]] = n
    end
    local own = item and item.own
    if item and own == nil then own = item end
    if own then add(own.name, own.count) end
    for _, answer in pairs(period.answers) do add(answer.name, answer.n) end
    local best, second
    for key, count in pairs(votes) do
        if not best or count > votes[best] then
            best, second = key, best and votes[best] or 0
        elseif count > second then
            second = count
        end
    end
    if not best or votes[best] < Model.AGREE or votes[best] <= second then return nil end
    if item and item.shared and item.name:lower() ~= best and votes[best] <= (item.voices or 0) then return nil end
    table_sort(counts[best])
    return names[best], counts[best][math.floor((#counts[best] + 1) / 2)], votes[best]
end

local function Unmark(wins, key)
    local win = wins[key]
    if not win then return end
    win.n = win.n - 1
    if win.n < 1 then wins[key] = nil end
end

function Model.AdoptTitle(data, letter, key, name, n)
    Model.Board(data)
    local log, hk, kind = data.titleLog, name:lower(), KINDS[letter]
    local item = Model.TitleItem(data, letter, key)
    local before = item and item.hk
    if item then
        if item.own == nil and (before ~= hk or item.count ~= n) then item.own = { name = item.name, count = item.count } end
        if before ~= hk then item.confirmed = 0 end
        item.name, item.hk, item.count, item.confirmed = name, hk, n, math.min(item.confirmed or 0, n)
    else
        item = { kind = kind, key = key, name = name, hk = hk, count = n, confirmed = 0, own = false }
        local slot = #log + 1
        for index = 1, #log do
            if log[index].kind == kind and log[index].key > key then
                slot = index
                break
            end
        end
        table_insert(log, slot, item)
    end
    item.shared = true
    if letter == "w" and before ~= hk then
        if before then Unmark(data.hall.wins, before) end
        Model.Mark(data.hall.wins, hk, name, nil, Model.HALL_WINS)
        Model.TrimWeeks(log)
    end
    local current = letter == "w" and data.titles or letter == "m" and data.champion or nil
    if current and current.season - Step(letter) == key then
        current.hunter, current.hunterKey, current.count = name, hk, n
    end
    return item
end

function Model.SettleHistory(data, now, week, month)
    local pending, adopted = Model.CheckedHistory(data).pending, 0
    for id, period in pairs(pending) do
        local letter, key = Model.HistoryParts(id)
        local keep = period.settled and Model.SETTLED_KEEP or Model.PENDING_KEEP
        if not Model.Finished(letter, key, week, month) or now - period.last > keep then
            pending[id] = nil
        elseif now - period.at >= Model.SETTLE and period.tried ~= period.count then
            period.tried = period.count
            Model.Board(data)
            local item = Model.TitleItem(data, letter, key)
            local name, n, voices = Model.Agreed(period, item)
            if name then
                if not (item and item.shared and item.hk == name:lower() and item.count == n) then
                    item = Model.AdoptTitle(data, letter, key, name, n)
                    adopted = adopted + 1
                end
                item.voices, period.settled = voices, true
            end
        end
    end
    return adopted
end

function Model.AdoptRealm(root, key, guid)
    if root[key] ~= nil then return false end
    local realm, faction = string_match(key, "^(.*)|([^|]*)$")
    if not realm then return false end
    local known, blank, blanks = nil, nil, 0
    for other, data in pairs(root) do
        local otherRealm, otherFaction = string_match(tostring(other), "^(.*)|([^|]*)$")
        if otherFaction == faction and type(data) == "table" then
            if guid and type(data.chars) == "table" and data.chars[guid] then
                known = other
            elseif realm == "" or otherRealm == "" then
                blank, blanks = other, blanks + 1
            end
        end
    end
    local from = known or (blanks == 1 and blank) or nil
    if not from then return false end
    root[key], root[from] = root[from], nil
    return true
end

function Model.StampRealm(data, guid)
    if not guid then return end
    if type(data.chars) ~= "table" then data.chars = {} end
    data.chars[guid] = true
end
