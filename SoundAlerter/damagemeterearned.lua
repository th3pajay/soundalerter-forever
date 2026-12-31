local SoundAlerter = SoundAlerter
local Model, Gold, Runs = SA_MeterModel, SA_MeterGold, SA_DungeonRuns
local Kit = SoundAlerter.DamageMeterKit
local COLOR, Num = Kit.COLOR, Kit.Num

local Earned = {
    key = "earned", label = "Earned", cell = "net", money = true, frame = "session", zoneList = "zones",
    views = { { "income", "Income" }, { "items", "Items" }, { "quests", "Quests" }, { "zones", "Zones" }, { "runs", "Runs" }, { "xp", "XP" } },
}

Earned.FRAMES = { { "session", "Session" }, { "today", "Today" }, { "week", "Week" } }
Earned.ZONE_LISTS = { { "zones", "Total" }, { "rates", "Per hour" } }
Earned.CORRECT = { { "remove", "Remove last" }, { "add", "Add one" } }
Earned.COLORS = {
    coins = { 0.902, 0.706, 0.133 }, quest = { 1, 0.49, 0.039 }, other = { 0.4, 0.62, 0.9 },
    grey = { 0.54, 0.56, 0.6 }, white = { 0.85, 0.87, 0.89 }, green = { 0.18, 0.75, 0.23 }, zone = { 1, 0.82, 0 },
}
Earned.QUALITY = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
Earned.EMPTY = {
    session = "No gold yet this session. Loot, quests and sales show here.",
    today = "No gold yet today.",
    week = "No gold in the last seven days.",
}
Earned.WHEN = { session = "This session", today = "Today", week = "Last seven days" }
Earned.AUCTION_NOTE = "Auctionator's last seen price when you looted it, before the auction house cut. Not part of Net or Gold per hour."
Earned.RUNS_NOTE = "Each entry frees up about an hour after you went in. Going back into the same dungeon is free. The game has no counter, so if you joined another group's dungeon or the number is off, correct it here."

local blank, week = Gold.New(), Gold.New()
local ranked, xp, entries, xpRows = {}, {}, {}, {}
local shownBook = blank

local function At(when) return date("%H:%M", when) end
Earned.At = At

local function Coins(copper) return Gold.CoinText(copper, true) end

local function Share(part, whole)
    if whole <= 0 then return "" end
    return math.floor(part / whole * 100 + 0.5) .. "%"
end

function Earned.Book(window, session)
    return Gold.Complete(window.meter:GoldBook(Earned.frame, session, week) or blank)
end

function Earned.Focus(meter, now)
    local db = meter:GetSettings()
    local list = meter:Entries()
    local map = meter:InsideDungeon()
    local last = list[#list]
    if not map and last and now - last.at < Runs.HOUR then map = last.map end
    if not map then return db.runLimit, nil, nil end
    local _, left, free = Runs.State(list, map, db.runLimit, db.runShared, now)
    return left, free, map
end

local function WeekRate(window)
    local book = window.meter:GoldBook("week", nil, week)
    if not book then return nil end
    Gold.Complete(book)
    local _, _, net = Gold.Totals(book)
    return Gold.PerHour(book, net)
end

local function SetFrame(window, key)
    Earned.frame = key
    window:Refresh()
end

local function SetZoneList(window, key)
    Earned.zoneList = key
    window:Refresh()
end

local function Correct(window, key) window.meter:CorrectEntries(key) end

local sourceRows = {}
for i = 1, #Gold.SOURCES do sourceRows[i] = { kind = "source", key = Gold.SOURCES[i] } end

local LISTS = {}

function LISTS.income(window, book, all, keep)
    local top = 1
    for i = 1, #sourceRows do top = math.max(top, book[sourceRows[i].key]) end
    for i = 1, #sourceRows do
        local item = sourceRows[i]
        item.value = book[item.key]
        window:Row(i, "gold", item, Gold.LABELS[item.key], Coins(item.value), Share(Gold.Kept(book, item.key, keep), all), top, math.max(0, item.value), Earned.COLORS[item.key])
    end
    return #sourceRows
end

local function RankedRows(window, list, shares, color)
    local top = list[1] and math.max(1, list[1][2]) or 1
    for i = 1, #list do
        local entry = list[i]
        window:Row(i, "gold", entry, entry[1], Coins(entry[2]), shares and shares(entry) or "", top, math.max(0, entry[2]), color)
    end
    return #list
end

local function Times(entry) return entry[4] > 1 and "x" .. entry[4] or "" end

function LISTS.items(window, book)
    local list = Gold.Ranked(book.items, "best", #window.rows, ranked)
    local shown = RankedRows(window, list, Times, COLOR.good)
    for i = 1, shown do
        local color = Earned.QUALITY[list[i][3]] or Earned.QUALITY[1]
        Kit.BarColor(window.rows[i], color[1], color[2], color[3])
        window.rows[i].name:SetTextColor(color[1], color[2], color[3])
    end
    return shown, "No items looted yet."
end

function LISTS.quests(window, book)
    return RankedRows(window, Gold.Ranked(book.rewards, "rewards", #window.rows, ranked), nil, Earned.COLORS.quest), "No quest rewards yet."
end

function LISTS.zones(window, book, all)
    local rates = Earned.zoneList == "rates"
    local list = Gold.Ranked(book.zones, Earned.zoneList, #window.rows, ranked)
    local shown = RankedRows(window, list, not rates and function(entry) return Share(entry[2], all) end or nil, Earned.COLORS.zone)
    for i = 1, shown do if list[i][2] < 0 then window.rows[i].value:SetText("-") end end
    return shown, "No gold from any zone yet."
end

local function FillGold(window, view, book, now)
    local cash, itemValue, net, all, unsold = Gold.Totals(book)
    local keep = itemValue > 0 and unsold / itemValue or 0
    local has, meter = book.touched == true, window.meter
    local rate = Gold.PerHour(book, net)
    local change = rate and Earned.frame ~= "week" and Model.Change(rate, WeekRate(window)) or nil
    window:Head(Earned.WHEN[Earned.frame], "Earned", has and Coins(net) or "-", "net: cash in minus spent", rate and Coins(rate) .. " per hour" or "No gold per hour yet", change and string.format("%+d%% against your week", change) or "")
    if has then window:Count(net, Coins) end
    local shown, note
    if has then shown, note = LISTS[view](window, book, all, keep) else shown, note = 0, Earned.EMPTY[Earned.frame] end
    window:EndRows(shown + 1, shown == 0 and note or nil)
    window:Side("Gold and time", has and Gold.CoinText(cash, true) .. " cash in" or "")
    local n = window:Line(1, "Spent", has and Coins(-book.spent) or "-")
    n = window:Line(n, "Items not sold yet", has and Coins(unsold) or "-")
    if book.best > itemValue then n = window:Line(n, "Items at auction, about", Coins(book.best)) end
    if view ~= "zones" then
        n = window:Line(n, "Active time", Model.Clock(book.seconds))
        window:Line(n, "Entries left this hour", tostring((Earned.Focus(meter, now))) .. " of " .. meter:GetSettings().runLimit)
    else
        window:Line(n, "Active time", Model.Clock(book.seconds))
        window:SideButtons(2, Earned.ZONE_LISTS, Earned.zoneList, SetZoneList)
    end
    window:SideButtons(1, Earned.FRAMES, Earned.frame, SetFrame)
end

local function Wake(window, now)
    local soonest
    for i = 1, #entries do
        local free = entries[i].free
        if free and (not soonest or free < soonest) then soonest = free end
    end
    if not soonest or Earned.wakeAt == soonest then return end
    Earned.wakeAt = soonest
    Earned.wake = Earned.wake or function()
        Earned.wakeAt = nil
        if window:IsOpen() and window:Page() == Earned then window:Refresh() end
    end
    C_Timer.After(math.max(1, soonest - now + 1), Earned.wake)
end

local function FillRuns(window, now)
    local meter = window.meter
    local db = meter:GetSettings()
    local left, free = Earned.Focus(meter, now)
    Runs.Rows(meter:Entries(), db.runLimit, db.runShared, now, entries)
    window:Head("Last hour", "Dungeon entries", tostring(left), "left of " .. db.runLimit .. " this hour", free and "Next frees up at " .. At(free) or "All are free", db.runShared and "All dungeons share them" or "Counted per dungeon")
    for i = 1, math.min(#entries, #window.rows) do
        local item = entries[i]
        local color = item.left == 0 and COLOR.bad or item.left == 1 and COLOR.gold or COLOR.good
        local row = window:Row(i, "runs", item, item.name, item.left .. " left", At(item.free), db.runLimit, math.min(item.used, db.runLimit), color)
        row.value:SetTextColor(color[1], color[2], color[3])
    end
    window:EndRows(#entries + 1, #entries == 0 and "No dungeon entered in the last hour." or nil)
    window:Side("Is the number off?")
    window:SideText(Earned.RUNS_NOTE)
    window:SideButtons(1, Earned.CORRECT, nil, Correct)
    Wake(window, now)
end

local function FillXP(window, book)
    local meter = window.meter
    local known = meter:XPNow(xp)
    local open = known and not xp.capped
    local rate = Gold.XPRate(book, meter:GoldSince(book))
    local left = open and rate and rate > 0 and Runs.Span((xp.max - xp.cur) / rate * 3600)
    window:Head(Earned.WHEN[Earned.frame], "Experience", rate and Num(rate) or "-", "XP per hour", known and xp.capped and "Highest level" or left and "Level up in " .. left or "No pace yet", book.xp > 0 and Num(book.xp) .. " gained" or "")
    if rate then window:Count(rate) end
    Runs.XPRows(meter:Store(), #window.rows, xpRows)
    local top = 1
    for i = 1, #xpRows do top = math.max(top, xpRows[i].xp) end
    for i = 1, #xpRows do
        local item = xpRows[i]
        window:Row(i, "runs", item, item.name, Num(item.xp), item.rate and Num(item.rate) .. "/h" or "", top, item.xp, COLOR.good)
    end
    window:EndRows(#xpRows + 1, #xpRows == 0 and "No dungeon run with XP yet. Each run shows its XP here." or nil)
    window:Side("XP")
    window:Line(1, "This level", open and string.format("%d%%, %s to go", math.floor(xp.cur / xp.max * 100), Num(xp.max - xp.cur)) or known and "highest level" or "-")
    window:Line(2, "Rested", open and (xp.rested > 0 and Num(xp.rested) or "none") or "-")
    window:Line(3, "Last gain", open and xp.gain and string.format("%s, %d more", Num(xp.gain), math.ceil((xp.max - xp.cur) / xp.gain)) or "-")
    window:Line(4, "From quests", book.xp > 0 and Num(book.xpQuest) or "-")
    window:Line(5, "Kills and the rest", book.xp > 0 and Num(math.max(0, book.xp - book.xpQuest)) or "-")
    window:SideButtons(1, Earned.FRAMES, Earned.frame, SetFrame)
end

function Earned.Stat() return "damage" end

function Earned.Saved(window, view, session)
    local now = time()
    if view == "runs" then return FillRuns(window, now) end
    local book = Earned.Book(window, session)
    shownBook = book
    if view == "xp" then return FillXP(window, book) end
    FillGold(window, view, book, now)
end

local function Pair(left, right)
    local gold = COLOR.gold
    GameTooltip:AddDoubleLine(left, right, gold[1], gold[2], gold[3], 1, 1, 1)
end

function Kit.TIPS.gold(_, item)
    local book = shownBook
    if item.kind == "source" then
        local _, itemValue, _, all, unsold = Gold.Totals(book)
        GameTooltip:AddLine(Gold.LABELS[item.key], 1, 1, 1)
        Pair("Total", Gold.CoinText(item.value))
        local rate = Gold.PerHour(book, item.value)
        if rate then Pair("Per hour", Gold.CoinText(rate)) end
        Pair("Share", Share(Gold.Kept(book, item.key, itemValue > 0 and unsold / itemValue or 0), all))
        if item.key == "other" and book.sold > 0 then Pair("Of which vendor sales", Gold.CoinText(book.sold)) end
        return
    end
    local name, value, extra, count, vendor = item[1], item[2], item[3], item[4], item[5]
    GameTooltip:AddLine(name, 1, 1, 1)
    if type(extra) == "table" then
        Pair("Coins", Gold.CoinText(extra.coins))
        Pair("Quests", Gold.CoinText(extra.quest))
        Pair("Other income", Gold.CoinText(extra.other))
        Pair("Item value", Gold.CoinText(extra.items))
        local rate, seconds = Gold.ZoneRate(extra), extra.seconds or 0
        if seconds > 0 then Pair("Time here", Model.Clock(seconds)) end
        Pair("Gold per hour", rate and Gold.CoinText(rate) or "after 10 minutes here")
        GameTooltip:AddLine("Per hour counts loot coins and looted items at the better of vendor and auction price. Quests, sales, mail and flights are left out.", 0.6, 0.65, 0.72, true)
    elseif count then
        Pair("Looted", "x" .. count)
        local each = 1 / math.max(1, count)
        if vendor > 0 then
            Pair("Vendor each", Gold.CoinText(vendor * each))
            Pair("Vendor total", Gold.CoinText(vendor))
        end
        if value > vendor then
            Pair("Best price each", Gold.CoinText(value * each))
            Pair("Best price total", Gold.CoinText(value))
            GameTooltip:AddLine(Earned.AUCTION_NOTE, 0.6, 0.65, 0.72, true)
        end
    else
        Pair("Reward", Gold.CoinText(value))
    end
end

function Kit.TIPS.runs(_, item)
    GameTooltip:AddLine(item.name, 1, 1, 1)
    if item.xp then
        Pair("XP", Num(item.xp))
        Pair("Run time", Model.Clock(item.seconds))
        if item.rate then Pair("XP per hour", Num(item.rate)) end
        return
    end
    Pair("Entered this hour", tostring(item.used))
    Pair("Left", tostring(item.left))
    Pair("Next frees up", "about " .. At(item.free))
end

function Earned.Shown(window, out, session)
    local db = window.meter:GetSettings()
    out.book, out.frame, out.zoneList = Earned.Book(window, session), Earned.frame, Earned.zoneList
    out.entries = Runs.Rows(window.meter:Entries(), db.runLimit, db.runShared, time(), entries)
end

SoundAlerter.DamageMeterWindow.AddPage(Earned)
SoundAlerter.DamageMeterEarned = Earned
