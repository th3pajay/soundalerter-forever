do
local Runs = {}

Runs.HOUR, Runs.EMPTY, Runs.DAY, Runs.CAP, Runs.LIMIT = 3600, 1800, 86400, 40, 5

function Runs.Prune(list, now)
    local kept = 0
    for i = 1, #list do
        local entry = list[i]
        local age = now - entry.at
        if age < Runs.HOUR or (entry.open and age < Runs.DAY) then
            kept = kept + 1
            list[kept] = entry
        end
    end
    for i = #list, kept + 1, -1 do list[i] = nil end
    while #list > Runs.CAP do table.remove(list, 1) end
end

local function openFor(list, map)
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry.map == map and entry.open then return entry end
    end
    return nil
end

function Runs.Add(list, map, name, now)
    list[#list + 1] = { map = map, name = name, at = now, seen = now, open = true }
    Runs.Prune(list, now)
end

function Runs.Enter(list, map, name, now)
    local entry = openFor(list, map)
    if entry then
        if now - entry.seen <= Runs.EMPTY then
            entry.seen = now
            return false
        end
        entry.open = nil
    end
    Runs.Add(list, map, name, now)
    return true
end

function Runs.Leave(list, map, now)
    local entry = openFor(list, map)
    if entry then entry.seen = now end
end

function Runs.Reset(list, name)
    local found = false
    for i = 1, #list do
        if list[i].open and list[i].name == name then list[i].open, found = nil, true end
    end
    if found then return end
    for i = 1, #list do list[i].open = nil end
end

function Runs.HasOpen(list)
    for i = 1, #list do if list[i].open then return true end end
    return false
end

function Runs.RemoveLast(list, now)
    local entry = list[#list]
    if not entry or now - entry.at >= Runs.HOUR then return false end
    list[#list] = nil
    return true
end

function Runs.AddAgain(list, now)
    local entry = list[#list]
    if not entry then return false end
    Runs.Add(list, entry.map, entry.name, now)
    return true
end

function Runs.Used(list, map, now)
    local used, oldest = 0, nil
    for i = 1, #list do
        local entry = list[i]
        if now - entry.at < Runs.HOUR and (map == nil or entry.map == map) then
            used = used + 1
            if not oldest or entry.at < oldest then oldest = entry.at end
        end
    end
    return used, oldest and oldest + Runs.HOUR or nil
end

function Runs.State(list, map, limit, shared, now)
    local used, free = Runs.Used(list, map, now)
    local counted, freed = used, free
    if shared then counted, freed = Runs.Used(list, nil, now) end
    return used, math.max(0, limit - counted), freed
end

local function byNewest(a, b) return a.last > b.last end

function Runs.Rows(list, limit, shared, now, out)
    local pool, n = out.pool or {}, 0
    out.pool = pool
    for i = #out, 1, -1 do out[i] = nil end
    for i = #list, 1, -1 do
        local entry = list[i]
        if now - entry.at < Runs.HOUR then
            local known = false
            for k = 1, n do if out[k].map == entry.map then known = true end end
            if not known then
                n = n + 1
                local row = pool[n] or {}
                pool[n], out[n] = row, row
                row.map, row.name, row.last = entry.map, entry.name, entry.at
                row.used, row.left, row.free = Runs.State(list, entry.map, limit, shared, now)
            end
        end
    end
    table.sort(out, byNewest)
    return out
end

function Runs.Line(name, used, left, limit, free, clock)
    if left > 0 then return string.format("%s: %d of %d entries used this hour, %d left.", name, used, limit, left) end
    return string.format("%s: no entries left this hour. The next one frees up at about %s.", name, clock(free))
end

function Runs.Span(seconds)
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return minutes .. "m" end
    if minutes < 6000 then return string.format("%dh %02dm", math.floor(minutes / 60), minutes % 60) end
    return "100h+"
end

function Runs.XPRows(store, limit, out)
    local pool, n = out.pool or {}, 0
    out.pool = pool
    for i = #out, 1, -1 do out[i] = nil end
    local function add(session)
        local xp = session and session.gold and session.gold.xp or 0
        if n >= limit or xp <= 0 then return end
        n = n + 1
        local row = pool[n] or {}
        pool[n], out[n] = row, row
        row.name, row.xp, row.seconds = session.name or "Dungeon", xp, math.max(0, session.lastAt - session.start)
        row.rate = row.seconds >= SA_MeterGold.XP_MIN and xp / row.seconds * 3600 or nil
    end
    add(store.current.run)
    local list = store.history.run
    for i = #list, 1, -1 do add(list[i].full) end
    return out
end

SA_DungeonRuns = Runs
end

do
local SoundAlerter = SoundAlerter
local Runs, Gold = SA_DungeonRuns, SA_MeterGold
local Kit = SoundAlerter.DamageMeterKit
local View = {}

View.ENTRY_ROWS, View.RUN_ROWS, View.LINE = 6, 4, 16
View.LINES = { "This level", "Rested", "Last gain", "From quests", "Kills and the rest" }
View.NOTE = "Each entry frees up about an hour after you went in. Going back into the same dungeon is free. The game has no counter, so if you joined another group's dungeon or the number is off, correct it here."

local xp, entries, xpRows, heroes = {}, {}, {}, { {}, {}, {}, {} }

local function At(when) return date("%H:%M", when) end
View.At = At

local function Correct(window, parent, x, y, text, act)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(82, 16)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button.back = Kit.Paint(button, Kit.COLOR.row)
    button.back:SetAllPoints()
    button.label = Kit.Text(button, 10, Kit.COLOR.muted, "CENTER")
    button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.label:SetText(text)
    button:SetScript("OnEnter", function() button.label:SetTextColor(1, 1, 1) end)
    button:SetScript("OnLeave", function()
        local color = Kit.COLOR.muted
        button.label:SetTextColor(color[1], color[2], color[3])
    end)
    button:SetScript("OnClick", function() window.meter:CorrectEntries(act) end)
    return button
end

function View.Build(window, body, width)
    local GoldView = SoundAlerter.DamageMeterGold
    local pane = CreateFrame("Frame", nil, body)
    pane:SetAllPoints(body)
    pane.window, pane.frame = window, "session"
    local left = math.floor((width - 14) / 2)
    local rx = left + 14
    local step = Kit.ROW_H + Kit.ROW_GAP
    pane.title, pane.sub = Kit.Label(pane, 0, 0, left, "Dungeon entries", "")
    pane.rows = Kit.Rows(pane, View.ENTRY_ROWS, left, Kit.COLOR.accent, 0, -18, "runs")
    pane.empty = Kit.Text(pane, 11, Kit.COLOR.dim, "LEFT")
    pane.empty:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -20)
    pane.empty:SetWidth(left)
    pane.empty:SetText("No dungeon entered in the last hour.")
    local y = -18 - View.ENTRY_ROWS * step - 6
    pane.remove = Correct(window, pane, 0, y, "Remove last", "remove")
    pane.add = Correct(window, pane, 88, y, "Add one", "add")
    pane.note = Kit.Text(pane, 10, Kit.COLOR.dim, "LEFT")
    pane.note:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y - 24)
    pane.note:SetWidth(left)
    pane.note:SetWordWrap(true)
    pane.note:SetText(View.NOTE)
    Kit.Label(pane, rx, 0, left, "XP", "")
    pane.frames = GoldView.Choices(pane, GoldView.FRAMES, rx + left, 2, "frame")
    pane.lines = {}
    for i, text in ipairs(View.LINES) do
        local name, value = Kit.Label(pane, rx, -4 - i * View.LINE, left, text, "")
        pane.lines[i] = { name = name, value = value }
    end
    local ry = -4 - (#View.LINES + 1) * View.LINE - 6
    pane.runTitle, pane.runSub = Kit.Label(pane, rx, ry, left, "XP per run", "per hour")
    pane.runs = Kit.Rows(pane, View.RUN_ROWS, left, Kit.COLOR.good, rx, ry - 16, "runs")
    pane.runEmpty = Kit.Text(pane, 11, Kit.COLOR.dim, "LEFT")
    pane.runEmpty:SetPoint("TOPLEFT", pane, "TOPLEFT", rx, ry - 18)
    pane.runEmpty:SetWidth(left)
    pane.runEmpty:SetText("No dungeon run with XP yet.")
    pane.week = Gold.New()
    pane.wake = function()
        pane.wakeAt = nil
        if pane:IsVisible() then window:Render() end
    end
    return pane
end

local function Wake(pane, now)
    local soonest
    for i = 1, #entries do
        local free = entries[i].free
        if free and (not soonest or free < soonest) then soonest = free end
    end
    if not soonest or pane.wakeAt == soonest then return end
    pane.wakeAt = soonest
    C_Timer.After(math.max(1, soonest - now + 1), pane.wake)
end

local function Rate(pane, session)
    local book = SoundAlerter.DamageMeterGold.Book(pane, session)
    local rate = Gold.XPRate(book, pane.window.meter:GoldSince(book))
    return book, rate
end

function View.Focus(meter, now)
    local db = meter:GetSettings()
    local list = meter:Entries()
    local map = meter:InsideDungeon()
    local last = list[#list]
    if not map and last and now - last.at < Runs.HOUR then map = last.map end
    if not map then return db.runLimit, nil, nil end
    local _, left, free = Runs.State(list, map, db.runLimit, db.runShared, now)
    return left, free, map
end

function View.Heroes(pane, session)
    local window, now = pane.window, time()
    local meter = window.meter
    local limit = meter:GetSettings().runLimit
    local known = meter:XPNow(xp)
    local book, rate = Rate(pane, session)
    local hero = heroes[1]
    hero.label, hero.text = "XP per hour", rate and Kit.Num(rate) or "-"
    hero.note = book.xp > 0 and Kit.Num(book.xp) .. " gained" or "no XP yet"
    hero = heroes[2]
    hero.label = "Level up in"
    if known and xp.capped then
        hero.text, hero.note = "-", "highest level"
    else
        hero.text = known and rate and rate > 0 and Runs.Span((xp.max - xp.cur) / rate * 3600) or "-"
        hero.note = "at this pace"
    end
    local left, free = View.Focus(meter, now)
    hero = heroes[3]
    hero.label, hero.text, hero.note = "Entries left", tostring(left), "of " .. limit .. " this hour"
    hero = heroes[4]
    hero.label, hero.text, hero.note = "Next frees up", free and At(free) or "-", free and "about" or "all are free"
    return heroes, book
end

function View.Render(pane, session, book)
    local window, now = pane.window, time()
    local meter, db = window.meter, window.meter:GetSettings()
    SoundAlerter.DamageMeterGold.Light(pane, pane.frames, pane.frame)
    Runs.Rows(meter:Entries(), db.runLimit, db.runShared, now, entries)
    pane.sub:SetText(db.runShared and "all dungeons share " .. db.runLimit or db.runLimit .. " per dungeon and hour")
    pane.empty:SetShown(#entries == 0)
    for i, row in ipairs(pane.rows) do
        local item = entries[i]
        row.item = item
        if item then
            local color = item.left == 0 and Kit.COLOR.bad or item.left == 1 and Kit.COLOR.gold or Kit.COLOR.good
            row.name:SetText(item.name)
            row.value:SetText(item.left .. " left")
            row.value:SetTextColor(color[1], color[2], color[3])
            row.share:SetText(At(item.free))
            Kit.BarColor(row, color[1], color[2], color[3])
            Kit.Fill(row, db.runLimit, math.min(item.used, db.runLimit), false)
            row:Show()
        else
            row:Hide()
        end
    end
    Wake(pane, now)
    book = book or SoundAlerter.DamageMeterGold.Book(pane, session)
    local known, lines = meter:XPNow(xp), pane.lines
    local open = known and not xp.capped
    lines[1].value:SetText(open and string.format("%d%%, %s to go", math.floor(xp.cur / xp.max * 100), Kit.Num(xp.max - xp.cur)) or known and "highest level" or "-")
    lines[2].value:SetText(open and (xp.rested > 0 and Kit.Num(xp.rested) or "none") or "-")
    lines[3].value:SetText(open and xp.gain and string.format("%s, %d more to level", Kit.Num(xp.gain), math.ceil((xp.max - xp.cur) / xp.gain)) or "-")
    lines[4].value:SetText(book.xp > 0 and Kit.Num(book.xpQuest) or "-")
    lines[5].value:SetText(book.xp > 0 and Kit.Num(math.max(0, book.xp - book.xpQuest)) or "-")
    Runs.XPRows(meter:Store(), View.RUN_ROWS, xpRows)
    pane.runEmpty:SetShown(#xpRows == 0)
    local top = 1
    for i = 1, #xpRows do top = math.max(top, xpRows[i].xp) end
    for i, row in ipairs(pane.runs) do
        local item = xpRows[i]
        row.item = item
        if item then
            row.name:SetText(item.name)
            row.value:SetText(Kit.Num(item.xp))
            row.share:SetText(item.rate and Kit.Num(item.rate) .. "/h" or "")
            Kit.Fill(row, top, item.xp, false)
            row:Show()
        else
            row:Hide()
        end
    end
end

function View.Tip(_, item)
    local gold = Kit.COLOR.gold
    local function Pair(left, right) GameTooltip:AddDoubleLine(left, right, gold[1], gold[2], gold[3], 1, 1, 1) end
    GameTooltip:AddLine(item.name, 1, 1, 1)
    if item.xp then
        Pair("XP", Kit.Num(item.xp))
        Pair("Run time", SA_MeterModel.Clock(item.seconds))
        if item.rate then Pair("XP per hour", Kit.Num(item.rate)) end
        return
    end
    Pair("Entered this hour", tostring(item.used))
    Pair("Left", tostring(item.left))
    Pair("Next frees up", "about " .. At(item.free))
end

function View.Shown(out)
    out.entries = entries
end

SoundAlerter.DamageMeterRuns = View
Kit.TIPS.runs = View.Tip
end
