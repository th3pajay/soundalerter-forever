local SoundAlerter = SoundAlerter

SA_HitListHunters = {}
local Hunters = SA_HitListHunters
local Grove = SA_HitListGrove

Hunters.HEIGHT = 452
Hunters.ROW = 24
Hunters.ROWS = 14
Hunters.HALL_ROWS = 12
Hunters.HALL_OWN = 4
Hunters.HEAD = 50
Hunters.GAP = 12
Hunters.SHARE = 0.42
Hunters.MIN = 220
Hunters.LATEST = 60
Hunters.OWN = 7
Hunters.BADGE = 16
Hunters.BAR = 28
Hunters.PAD = 10
Hunters.CREST = 72
Hunters.TREE = 0.886
Hunters.MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

local PERIODS = { { "week", "Week" }, { "month", "Month" }, { "all", "All time" }, { "latest", "Latest" }, { "hall", "Hall of Fame" } }
local CONFIRMED = { 0.239, 0.863, 0.592 }
local CLAIMED = { 0.62, 0.65, 0.7 }
local GOLD = { 1, 0.82, 0.2 }
local LABEL = { 0.55, 0.58, 0.64 }

local function hitList()
    return SoundAlerter.HitList
end

local function Safe(text)
    return (tostring(text or ""):gsub("|", "||"))
end

local function ClassRGB(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return nil
end

local function Hex(r, g, b, text)
    return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), text)
end

local function Colored(name, class)
    local r, g, b = ClassRGB(class)
    if not r then return Safe(name) end
    return Hex(r, g, b, Safe(name))
end

local function Zone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

function Hunters.Left(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    if days > 0 then return string.format("%d d %d h", days, hours) end
    local minutes = math.floor((seconds % 3600) / 60)
    if hours > 0 then return string.format("%d h %d min", hours, minutes) end
    return string.format("%d min", math.max(1, minutes))
end

function Hunters.MonthName(key)
    local year, month = SA_HitListModel.MonthParts(key)
    return Hunters.MONTHS[month] .. " " .. year
end

function Hunters.ShortMonth(key)
    local year, month = SA_HitListModel.MonthParts(key)
    return string.sub(Hunters.MONTHS[month], 1, 3) .. " " .. year
end

function Hunters.Date(day)
    local clock = date("!*t", day * 86400)
    return clock.day .. " " .. string.sub(Hunters.MONTHS[clock.month], 1, 3) .. " " .. clock.year
end

function Hunters.Progress(count)
    local index, rank, nextRank = SA_HitListModel.Rank(count)
    if not rank then return string.format("No rank yet  ·  1 takedown to %s", nextRank.name), 0, nil end
    local text = string.format("%s  ·  %d takedown%s", rank.name, count, count == 1 and "" or "s")
    if not nextRank then return text .. "  ·  highest rank", 1, rank, index end
    local share = (count - rank.at) / (nextRank.at - rank.at)
    return text .. string.format("  ·  %d more to %s", nextRank.at - count, nextRank.name), share, rank, index
end

function Hunters.Header(period, titles, champion, weekLeft, monthLeft)
    if period == "month" then
        local text = "This month ends in " .. Hunters.Left(monthLeft) .. "."
        if champion and champion.hunter then text = text .. string.format("  Last month: Champion %s (%d).", Safe(champion.hunter), champion.count or 0) end
        return text
    end
    if period == "all" then return "Every takedown you have heard of, counted since you started listening." end
    if period == "latest" then return "The newest takedowns by you and your faction. Click one to see the hunter." end
    if period == "hall" then return "Records, champions and top ranks. \"Agreed\": other players recorded the same winner. Click a name." end
    local text = "This week ends in " .. Hunters.Left(weekLeft) .. "."
    if not titles or not (titles.hunter or titles.wanted) then return text end
    local parts = {}
    if titles.hunter then parts[#parts + 1] = string.format("Hunter of the week %s (%d)", Safe(titles.hunter), titles.count or 0) end
    if titles.wanted then parts[#parts + 1] = "Most wanted " .. Safe(titles.wanted) end
    return text .. "  Last week: " .. table.concat(parts, "  ·  ") .. "."
end

local SPAN = { week = "this week", month = "this month", all = "in all" }

function Hunters.Mine(items, count, period, sharing)
    local place, mine
    for index = 1, count do
        if items[index].me then
            place, mine = index, items[index]
            break
        end
    end
    local span = SPAN[period] or SPAN.week
    local text
    if mine then
        text = string.format("You: #%d with %d ranked takedown%s %s, %d confirmed.", place, mine.count, mine.count == 1 and "" or "s", span, mine.confirmed)
    else
        text = "You have no ranked takedowns " .. span .. "."
    end
    return text .. (sharing and "" or " Share my takedowns is off: yours stay on this tab.")
end

function Hunters.Who(person)
    if not person then return "They have not shared who they are." end
    local who = (person.level or person.race or person.class) and SA_WatchlistView.Who(person) or nil
    local guild = person.guild and ("<" .. Safe(person.guild) .. ">") or nil
    if not who and not guild then return "They have not shared who they are." end
    return (who and Safe(who) or "") .. ((who and guild) and "  " or "") .. (guild or "")
end

function Hunters.Honors(weeks, months)
    local parts = {}
    if weeks > 0 then parts[#parts + 1] = Grove.Tag("week") .. "Hunter of the week" .. (weeks > 1 and (" x" .. weeks) or "") end
    for index = #months, math.max(1, #months - 2), -1 do
        parts[#parts + 1] = Grove.Tag("month") .. "Champion of " .. Hunters.MonthName(months[index])
    end
    if #months > 3 then parts[#parts + 1] = (#months - 3) .. " more months" end
    return table.concat(parts, "  ·  ")
end

function Hunters.Stats(record, span)
    if not record then return "No ranked takedowns " .. span .. "." end
    local parts = { string.format("%d takedown%s %s, %d confirmed", record.count, record.count == 1 and "" or "s", span, record.confirmed) }
    if (record.best or 0) > 1 then parts[#parts + 1] = "best day " .. record.best end
    local zone = SA_HitListModel.Favourite(record.zones)
    zone = zone and Zone(zone)
    if zone then parts[#parts + 1] = "mostly in " .. Safe(zone) end
    local key, most = SA_HitListModel.Favourite(record.targets)
    local target = key and record.targets[key]
    if target and most > 1 then parts[#parts + 1] = string.format("took down %s %d times", Colored(target.name, target.c), most) end
    return table.concat(parts, "  ·  ")
end

local function Slot(out, count)
    local item = out[count] or {}
    out[count] = item
    item.head, item.hunter, item.label, item.name, item.class, item.value, item.right, item.color, item.crest = nil, nil, nil, nil, nil, nil, nil, nil, nil
    return item
end

local function Head(out, count, text)
    count = count + 1
    local item = Slot(out, count)
    item.head, item.name = true, text
    return count
end

local function Entry(out, count, label, name, value, right, class, hunter, color, crest)
    count = count + 1
    local item = Slot(out, count)
    item.label, item.name, item.value, item.right, item.class, item.hunter, item.color, item.crest = label, name, value, right, class, hunter, color, crest
    return count
end

local function ClassOf(active, name)
    local person = active:Person(name)
    return person and person.class or nil
end

local function Records(active, hall, out, count)
    local records = hall.records
    local start = count
    count = Head(out, count, "Records")
    local day, week, month = records.day, records.week, records.month
    if day then count = Entry(out, count, "Best day", day.name, day.n, Hunters.Date(day.key), ClassOf(active, day.name), day.name, nil, "stalker") end
    if week then count = Entry(out, count, "Best week", week.name, week.n, Hunters.Date(week.key), ClassOf(active, week.name), week.name, nil, "week") end
    if month then count = Entry(out, count, "Best month", month.name, month.n, Hunters.ShortMonth(month.key), ClassOf(active, month.name), month.name, nil, "month") end
    local key, most = SA_HitListModel.Favourite(hall.wins)
    if key and most > 0 then
        local win = hall.wins[key]
        count = Entry(out, count, "Weeks won", win.name, most, "weeks", ClassOf(active, win.name), win.name, nil, "week")
    end
    key, most = SA_HitListModel.Favourite(hall.hunted)
    if key and most > 0 then
        local target = hall.hunted[key]
        count = Entry(out, count, "Most hunted", target.name, most, "times taken", target.c, nil, nil, "wanted")
    end
    if count == start + 1 then return start end
    return count
end

local function Proof(item)
    return item.shared and "agreed" or (item.confirmed or 0) .. " confirmed"
end

function Hunters.HallItems(active, out, scratch)
    local count = 0
    local hall = active:Hall()
    if hall then count = Records(active, hall, out, count) end
    local months = active:Champions("month", scratch)
    if months > 0 then
        count = Head(out, count, "Champions of the month")
        for index = 1, months do
            local item = scratch[index]
            count = Entry(out, count, Hunters.ShortMonth(item.key), item.name, item.count, Proof(item), ClassOf(active, item.name), item.name, nil, "month")
        end
    end
    local weeks = active:Champions("week", scratch)
    if weeks > 0 then
        count = Head(out, count, "Hunters of the week")
        for index = 1, weeks do
            local item = scratch[index]
            count = Entry(out, count, Hunters.Date(item.key), item.name, item.count, Proof(item), ClassOf(active, item.name), item.name, nil, "week")
        end
    end
    local ranks = active:TopRanks(scratch)
    if ranks > 0 then
        count = Head(out, count, "Legends and Headhunters")
        for index = 1, ranks do
            local item = scratch[index]
            local rank = SA_HitListModel.RANKS[item.rank]
            count = Entry(out, count, rank and rank.name or "", item.name, nil, Hunters.Date(math.floor(item.at / 1440)), ClassOf(active, item.name), item.name, rank and rank.color, Grove.RankKey(item.rank))
        end
    end
    for index = #scratch, 1, -1 do scratch[index] = nil end
    for index = count + 1, #out do out[index] = nil end
    return count
end

local function Repaint(state)
    state.page:Refresh()
end

local function NewRow(parent, index, height)
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Button", nil, parent)
    frame:SetHeight(height)
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(index - 1) * height)
    frame:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    frame:RegisterForClicks("LeftButtonUp")
    local hover = K.Paint(frame, K.COLOR.line, 0.55)
    hover:SetAllPoints(frame)
    hover:Hide()
    local pick = K.Paint(frame, K.COLOR.accent, 0.14)
    pick:SetAllPoints(frame)
    pick:Hide()
    local left = K.Text(frame, 11, K.COLOR.muted, "RIGHT")
    left:SetPoint("LEFT", frame, "LEFT", 4, 0)
    left:SetWidth(24)
    local badge = Grove.NewCrest(frame, Hunters.BADGE)
    badge:SetPoint("LEFT", left, "RIGHT", 6, 0)
    badge:Hide()
    local right = K.Text(frame, 11, K.COLOR.muted, "RIGHT")
    right:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    right:SetWidth(84)
    local value = K.Text(frame, 12, K.COLOR.text, "RIGHT")
    value:SetPoint("RIGHT", right, "LEFT", -6, 0)
    value:SetWidth(28)
    local name = K.Text(frame, 12, K.COLOR.text)
    name:SetPoint("LEFT", badge, "RIGHT", 6, 0)
    name:SetPoint("RIGHT", value, "LEFT", -6, 0)
    local row = { frame = frame, pick = pick, left = left, badge = badge, name = name, value = value, right = right }
    frame:SetScript("OnEnter", function()
        if not row.head then hover:Show() end
        if row.tip then
            GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
            GameTooltip:SetText(row.tip, row.tipColor[1], row.tipColor[2], row.tipColor[3])
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave", function()
        hover:Hide()
        if row.tip then GameTooltip:Hide() end
    end)
    return row
end

local function Heading(row, text)
    if not row.heading then
        if not text then return end
        local K = SoundAlerter.Page.Kit
        row.divider = Grove.NewDivider(row.frame)
        row.divider:SetSize(150, 12)
        row.divider:SetPoint("BOTTOM", row.frame, "BOTTOM", 0, 0)
        row.heading = K.Text(row.frame, 13, Grove.GOLD, "CENTER")
        row.heading:SetFont(Grove.FONT, 13, "")
        row.heading:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 4, -1)
        row.heading:SetPoint("RIGHT", row.frame, "RIGHT", -4, 0)
    end
    row.heading:SetText(text or "")
    row.divider:SetShown(text ~= nil)
end

local function Chip(state, period, label)
    local K = SoundAlerter.Page.Kit
    local chip = K.MakeChip(state.frame, label, function()
        if state.period == period then return end
        state.period, state.offset = period, 0
        Repaint(state)
    end)
    chip.period = period
    return chip
end

function Hunters.Build(parent, page)
    local K = SoundAlerter.Page.Kit
    local state
    state = { frame = parent, page = page, height = Hunters.HEIGHT, period = "week", offset = 0, items = {}, hall = {}, scratch = {}, winners = {}, classes = {}, own = {}, months = {}, rows = {}, ownRows = {}, chips = {} }
    for index, item in ipairs(PERIODS) do
        local chip = Chip(state, item[1], item[2])
        if index == 1 then chip.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, 0) else chip.frame:SetPoint("LEFT", state.chips[index - 1].frame, "RIGHT", 4, 0) end
        state.chips[index] = chip
    end
    state.header = K.Text(parent, 11.5, K.COLOR.muted)
    state.header:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -28)
    state.header:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
    state.list = CreateFrame("Frame", nil, parent)
    state.list:EnableMouseWheel(true)
    state.list:SetScript("OnMouseWheel", function(_, delta)
        local most = math.max(0, state.count - Hunters.Rows(state.period))
        local offset = math.max(0, math.min(most, state.offset - delta * 3))
        if offset ~= state.offset then
            state.offset = offset
            Repaint(state)
        end
    end)
    local fill = K.Paint(state.list, K.BOX.FILL, 1)
    fill:SetAllPoints(state.list)
    K.Outline(state.list, K.COLOR.line)
    state.empty = K.Text(state.list, 12, K.COLOR.muted)
    state.empty:SetPoint("TOPLEFT", state.list, "TOPLEFT", 10, -10)
    state.empty:SetPoint("RIGHT", state.list, "RIGHT", -10, 0)
    if state.empty.SetWordWrap then state.empty:SetWordWrap(true) end
    state.foot = K.Text(parent, 11, K.COLOR.muted)
    state.foot:SetPoint("TOPLEFT", state.list, "BOTTOMLEFT", 0, -8)
    state.foot:SetPoint("RIGHT", state.list, "RIGHT", 0, 0)
    if state.foot.SetWordWrap then state.foot:SetWordWrap(true) end
    state.panel = CreateFrame("Frame", nil, parent)
    state.panel:SetPoint("TOPLEFT", state.list, "TOPRIGHT", Hunters.GAP, 0)
    state.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 4)
    local back = K.Paint(state.panel, K.BOX.FILL, 1)
    back:SetAllPoints(state.panel)
    K.Outline(state.panel, K.COLOR.line)
    state.tree = Grove.NewTree(state.panel)
    local d = CreateFrame("Frame", nil, state.panel)
    d:SetPoint("TOPLEFT", state.panel, "TOPLEFT", Hunters.PAD, -Hunters.PAD)
    d:SetPoint("BOTTOMRIGHT", state.panel, "BOTTOMRIGHT", -Hunters.PAD, Hunters.PAD)
    state.dossier = d
    state.crest = Grove.NewCrest(d, Hunters.CREST)
    state.crest:SetPoint("TOPLEFT", d, "TOPLEFT", -4, 6)
    state.title = K.Text(d, 17, K.COLOR.text)
    state.title:SetPoint("TOPLEFT", d, "TOPLEFT", Hunters.CREST + 4, -8)
    state.title:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.rank = K.Text(d, 12, K.COLOR.text)
    state.rank:SetPoint("TOPLEFT", state.title, "BOTTOMLEFT", 0, -5)
    state.rank:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.rank.SetWordWrap then state.rank:SetWordWrap(true) end
    state.bar = CreateFrame("Frame", nil, d)
    state.bar:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -(Hunters.CREST - 2))
    state.bar:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.bar:SetHeight(Hunters.BAR)
    Grove.NewVine(state.bar, "BORDER", false):SetAllPoints(state.bar)
    state.fill = Grove.NewVine(state.bar, "ARTWORK", true)
    state.fill:SetPoint("TOPLEFT", state.bar, "TOPLEFT", 0, 0)
    state.fill:SetPoint("BOTTOMLEFT", state.bar, "BOTTOMLEFT", 0, 0)
    state.who = K.Text(d, 11.5, K.COLOR.text)
    state.who:SetPoint("TOPLEFT", state.bar, "BOTTOMLEFT", 0, -5)
    state.who:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.honors = K.Text(d, 11.5, GOLD)
    state.honors:SetPoint("TOPLEFT", state.who, "BOTTOMLEFT", 0, -4)
    state.honors:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.honors.SetWordWrap then state.honors:SetWordWrap(true) end
    state.stats = K.Text(d, 11, K.COLOR.muted)
    state.stats:SetPoint("TOPLEFT", state.honors, "BOTTOMLEFT", 0, -4)
    state.stats:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.stats.SetWordWrap then state.stats:SetWordWrap(true) end
    state.ownTitle = K.Text(d, 12, K.COLOR.text)
    state.ownTitle:SetPoint("TOPLEFT", state.stats, "BOTTOMLEFT", 0, -12)
    state.ownList = CreateFrame("Frame", nil, d)
    state.ownList:SetPoint("TOPLEFT", state.ownTitle, "BOTTOMLEFT", 0, -4)
    state.ownList:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.ownList:SetHeight(Hunters.ROW * Hunters.OWN)
    state.blank = K.Text(d, 12, K.COLOR.muted)
    state.blank:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -2)
    state.blank:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.blank.SetWordWrap then state.blank:SetWordWrap(true) end
    return state
end

local function Row(state, index)
    local row = state.rows[index]
    if row then return row end
    row = NewRow(state.list, index, Hunters.ROW)
    row.frame:SetScript("OnClick", function()
        if row.hunter and state.selected ~= row.hunter:lower() then
            state.selected = row.hunter:lower()
            Repaint(state)
        end
    end)
    state.rows[index] = row
    return row
end

local function Badge(row, count)
    local index, rank = SA_HitListModel.Rank(count)
    row.badge:SetShown(rank ~= nil)
    row.tip = rank and string.format("%s  ·  %d takedown%s", rank.name, count, count == 1 and "" or "s") or nil
    row.tipColor = rank and rank.color or nil
    if rank then Grove.Crest(row.badge, Grove.RankKey(index), true) end
end

local function FillHunter(row, item, place)
    local K = SoundAlerter.Page.Kit
    local active = hitList()
    local person = active:Person(item.name)
    local _, _, _, total = active:Rank(item.name)
    row.hunter, row.head, row.key = item.name, nil, item.name:lower()
    row.left:SetWidth(24)
    Heading(row, nil)
    Badge(row, total)
    row.left:SetText("#" .. place)
    row.name:SetText(Colored(item.name, person and person.class) .. (item.me and "  (you)" or ""))
    K.Tint(row.name, place == 1 and GOLD or K.COLOR.text)
    row.value:SetText(tostring(item.count))
    row.right:SetText(item.confirmed > 0 and (item.confirmed .. " confirmed") or "claimed")
    K.Tint(row.right, item.confirmed > 0 and CONFIRMED or CLAIMED)
    row.frame:Show()
end

local function FillTakedown(row, item, now, withHunter)
    local K = SoundAlerter.Page.Kit
    row.hunter, row.head, row.tip, row.key = item.h, nil, nil, item.hk
    row.left:SetWidth(24)
    Heading(row, nil)
    row.badge:Hide()
    row.left:SetText("")
    local zone = Zone(item.map)
    row.name:SetText(Colored(item.t, item.c) .. (withHunter and (" by " .. Safe(item.h)) or "") .. (zone and ("  ·  " .. Safe(zone)) or ""))
    K.Tint(row.name, K.COLOR.text)
    row.value:SetText("")
    row.right:SetText((item.u and "not ranked, " or item.ok and "confirmed, " or "") .. SA_WatchlistView.Ago(math.max(0, now - item.m * 60)))
    K.Tint(row.right, item.ok and CONFIRMED or CLAIMED)
    row.frame:Show()
end

local function FillHall(row, item)
    local K = SoundAlerter.Page.Kit
    row.hunter, row.head, row.tip, row.key = item.hunter, item.head, nil, item.hunter and item.hunter:lower() or nil
    row.badge:SetShown(item.crest ~= nil)
    if item.crest then Grove.Crest(row.badge, item.crest, true) end
    row.left:SetText("")
    row.left:SetWidth(1)
    Heading(row, item.head and item.name or nil)
    if item.head then
        row.name:SetText("")
        row.value:SetText("")
        row.right:SetText("")
        row.frame:Show()
        return
    end
    local color = item.color or LABEL
    local label, who = Hex(color[1], color[2], color[3], Safe(item.label)), Colored(item.name, item.class)
    row.name:SetText(item.color and (who .. "  " .. label) or (label .. "  " .. who))
    K.Tint(row.name, K.COLOR.text)
    row.value:SetText(item.value and tostring(item.value) or "")
    row.right:SetText(Safe(item.right))
    K.Tint(row.right, CLAIMED)
    row.frame:Show()
end

local function HideFrom(rows, from)
    for index = from, #rows do
        rows[index].hunter, rows[index].key = nil, nil
        rows[index].frame:Hide()
    end
end

local function ShowDossier(state, shown)
    state.parts = state.parts or { state.crest, state.title, state.rank, state.bar, state.who, state.honors, state.stats, state.ownTitle, state.ownList }
    for _, region in ipairs(state.parts) do region:SetShown(shown) end
    state.blank:SetShown(not shown)
end

local VIEW = { latest = "week", hall = "all" }

local function FillRank(state, name)
    local K = SoundAlerter.Page.Kit
    local _, _, _, count = hitList():Rank(name)
    local text, share, rank, index = Hunters.Progress(count)
    Grove.Crest(state.crest, Grove.RankKey(index) or "tracker")
    state.crest:SetDesaturated(rank == nil)
    state.crest:SetAlpha(rank and 1 or 0.4)
    state.rank:SetText(text)
    K.Tint(state.rank, rank and rank.color or K.COLOR.muted)
    local width = math.floor((state.barWidth or 0) * math.max(0, math.min(1, share)))
    state.fill:SetShown(width > 0)
    if width > 0 then
        state.fill:SetWidth(width)
        Grove.Grow(state.fill, math.min(1, share), true)
    end
end

local function FillDossier(state, name, now)
    local active = hitList()
    local K = SoundAlerter.Page.Kit
    local period = VIEW[state.period] or state.period
    local person = active:Person(name)
    local record = active:HunterOf(period, name)
    local display = (record and record.name) or (person and person.name) or name
    state.title:SetText(Colored(display, person and person.class) .. ((record and record.me) and "  (you)" or ""))
    FillRank(state, display)
    state.who:SetText(Hunters.Who(person))
    local weeks = active:TitlesOf(display, state.months)
    local honors = Hunters.Honors(weeks, state.months)
    local title, champion = active:Title(display), active:Champion(display)
    if champion then honors = Grove.Tag("month") .. "Champion of the month" .. (honors ~= "" and ("  ·  " .. honors) or "") end
    if title == "hunter" and weeks == 0 then honors = Grove.Tag("week") .. "Hunter of the week" .. (honors ~= "" and ("  ·  " .. honors) or "") end
    state.honors:SetText(honors)
    state.stats:SetText(Hunters.Stats(record, SPAN[period]))
    state.ownTitle:SetText("Their latest takedowns")
    local count = active:Recent(state.own, state.period == "hall" and Hunters.HALL_OWN or Hunters.OWN, period, display)
    for index = 1, count do
        local row = state.ownRows[index] or NewRow(state.ownList, index, Hunters.ROW)
        state.ownRows[index] = row
        FillTakedown(row, state.own[index], now, false)
    end
    HideFrom(state.ownRows, count + 1)
    if count == 0 then
        state.ownTitle:SetText("No takedowns of theirs kept " .. SPAN[period] .. ".")
        K.Tint(state.ownTitle, K.COLOR.muted)
    else
        K.Tint(state.ownTitle, K.COLOR.text)
    end
end

function Hunters.Rows(period)
    return period == "hall" and Hunters.HALL_ROWS or Hunters.ROWS
end

local function NewGrove(state)
    state.grove = Grove.Build(state.frame, function(hunter)
        if state.selected == hunter then return end
        state.selected = hunter
        Repaint(state)
    end)
end

local function Arrange(state, width, hall)
    local rows = Hunters.Rows(state.period)
    local top, scene = Hunters.HEAD, 0
    if hall then
        if not state.grove then NewGrove(state) end
        local wide = Grove.Size(width - 8)
        scene = Grove.Layout(state.grove, width - 8) + Hunters.PAD
        state.grove.frame:ClearAllPoints()
        state.grove.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4 + math.max(0, math.floor((width - 8 - wide) / 2)), -top)
    end
    if state.grove then state.grove.frame:SetShown(hall) end
    state.list:ClearAllPoints()
    state.list:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4, -(top + scene))
    state.list:SetHeight(Hunters.ROW * rows)
    state.height = Hunters.HEIGHT + scene - (Hunters.ROWS - rows) * Hunters.ROW
    local tall = state.height - top - scene - 6
    state.tree:SetSize(math.floor(math.min(tall * Hunters.TREE, math.max(60, state.barWidth))), tall)
end

local function FillGrove(state, active, count)
    local titles, champion = active:Titles(), active:ChampionTitle()
    local winners = state.winners
    winners.week, winners.wanted, winners.month = titles and titles.hunter, titles and titles.wanted, champion and champion.hunter
    local classes = state.classes
    classes.week, classes.wanted, classes.month = winners.week and ClassOf(active, winners.week), titles and titles.wantedClass, winners.month and ClassOf(active, winners.month)
    Grove.Update(state.grove, count > 0, winners, classes, Colored)
end

local function FirstHunter(items, count, latest, hall)
    for index = 1, count do
        local item = items[index]
        local key
        if latest then
            key = item.hk
        else
            local name = item.name
            if hall then name = item.hunter end
            key = name and name:lower()
        end
        if key then return key end
    end
    return nil
end

local function Gather(state, active, period)
    if period == "latest" then return active:Recent(state.items, Hunters.LATEST) end
    if period == "hall" then return Hunters.HallItems(active, state.hall, state.scratch) end
    return active:Hunters(period, state.items)
end

local function FillRows(state, items, period, shown, now)
    for index = 1, shown do
        local item, row = items[state.offset + index], Row(state, index)
        if period == "latest" then
            FillTakedown(row, item, now, true)
        elseif period == "hall" then
            FillHall(row, item)
        else
            FillHunter(row, item, state.offset + index)
        end
    end
    HideFrom(state.rows, math.max(0, shown) + 1)
end

local function Mark(state, shown)
    for index = 1, shown do
        local row = state.rows[index]
        row.pick:SetShown(row.key ~= nil and row.key == state.selected)
    end
end

local function EmptyText(period, mode)
    if mode == "off" then return "The ranking travels on the global list: set it to View or View and vote under Settings, with Global sightings on." end
    if period == "hall" then return "The Hall of Fame is empty. Records start with the first takedown, and the first Hunter of the week is crowned at the weekly reset." end
    if period == "latest" then return "No takedowns yet. Takedowns of wanted players by you and your faction show here, newest first." end
    return "No ranked takedowns " .. SPAN[period] .. " yet. Take down a wanted player in the open world: your honorable kill and their death within 3 seconds count."
end

function Hunters.Update(state, settings, width)
    local active = hitList()
    if not active or not settings or not settings.p then return Hunters.HEIGHT end
    local p = settings.p
    local season, weekLeft = active:Season()
    local month, monthLeft = active:Month()
    local now = GetServerTime()
    local mode = active:Mode()
    local period, sharing = state.period, p.hitListShareTakedowns ~= false
    local data = string.format("%s;%s;%s;%d;%s;%s;%s;%s", active:Intel(), season, month, math.floor(now / 60), width, mode, tostring(sharing), period)
    local fresh = data ~= state.data
    if not fresh and state.offset == state.drawnOffset and state.selected == state.drawnHunter then return state.height end
    local latest, hall = period == "latest", period == "hall"
    local items = hall and state.hall or state.items
    if fresh then
        state.data = data
        local K = SoundAlerter.Page.Kit
        for _, chip in ipairs(state.chips) do K.Tint(chip.label, chip.period == period and K.COLOR.text or K.COLOR.muted) end
        local listWidth = math.max(Hunters.MIN, math.floor(width * Hunters.SHARE))
        state.list:SetWidth(listWidth)
        state.barWidth = math.max(0, width - listWidth - Hunters.GAP - 8 - 2 * Hunters.PAD)
        state.header:SetText(Hunters.Header(period, active:Titles(), active:ChampionTitle(), weekLeft, monthLeft))
        Arrange(state, width, hall)
        state.count = Gather(state, active, period)
        if hall then FillGrove(state, active, state.count) end
        state.empty:SetText(EmptyText(period, mode))
        state.empty:SetShown(state.count == 0)
    end
    local count, rows = state.count, Hunters.Rows(period)
    state.offset = math.min(state.offset, math.max(0, count - rows))
    state.selected = state.selected or FirstHunter(items, count, latest, hall)
    local shown = math.min(rows, count - state.offset)
    if fresh or state.offset ~= state.drawnOffset then
        FillRows(state, items, period, shown, now)
        state.foot:SetText((count > rows and string.format("%d-%d of %d  ·  scroll for more.  ", state.offset + 1, state.offset + shown, count) or "") .. ((latest or hall) and "" or Hunters.Mine(items, count, period, sharing)))
    end
    Mark(state, shown)
    if fresh or state.selected ~= state.drawnHunter then
        ShowDossier(state, state.selected ~= nil)
        if state.selected then
            FillDossier(state, state.selected, now)
        else
            state.blank:SetText("Pick a hunter to see who they are, their titles and their takedowns.")
        end
    end
    state.drawnOffset, state.drawnHunter = state.offset, state.selected
    return state.height
end
