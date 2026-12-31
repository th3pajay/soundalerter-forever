do
local Model, Gold = SA_MeterModel, SA_MeterGold
local Post = {}

Post.LINE, Post.MAX_ROWS = 255, 8
Post.ROWS = { 3, 5, 0 }

local RATE = { damage = "DPS", healing = "HPS", taken = "DTPS" }
local STAT = { damage = "Party damage", healing = "Party healing", taken = "Party damage taken", interrupts = "Interrupts", dispels = "Dispels", deaths = "Deaths" }
local MEMBER = { damage = "damage", healing = "healing", taken = "damage taken" }
local FRAME = { today = "today", week = "last 7 days" }

local pairsPool, membersPool, goldPool, pullPool, comparePool, countPool = {}, {}, {}, {}, {}, {}

local function Coins(copper) return Gold.CoinText(copper, true) end

local function Percent(part, whole)
    if whole <= 0 then return "" end
    return string.format(" %d%%", math.floor(part / whole * 100 + 0.5))
end

function Post.Clean(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[|%c]", "")
    if #text <= Post.LINE then return text end
    local last = Post.LINE
    while last > 0 do
        local byte = text:byte(last + 1)
        if byte < 128 or byte >= 192 then break end
        last = last - 1
    end
    return text:sub(1, last)
end

local function Place(view, session)
    if session.pull then return (session.title or "Fight") .. " in " .. view.kindText(session.kind, session.name) .. " " .. Model.Clock(session.seconds) end
    return view.kindText(session.kind, session.name) .. " " .. Model.Clock(session.kind == "run" and math.max(0, session.lastAt - session.start) or session.seconds)
end

local function Amounts(map, cap, rows, whole)
    local list, total = Model.Ranked(map, cap, pairsPool)
    if whole and whole > total then total = whole end
    for i = 1, #list do rows[i] = list[i][1] .. " " .. Model.ShortNumber(list[i][2]) .. Percent(list[i][2], total) end
    return Model.ShortNumber(total)
end

local function Spells(field, whole, cap)
    return function(view, rows)
        local session = view.session
        return Amounts(session[field], cap, rows, whole and session[whole])
    end
end

local function Slots(field)
    return function(view, rows)
        local counts = view.session[field]
        for name in pairs(countPool) do countPool[name] = nil end
        for i = 1, Model.SLOTS do
            if counts[i] > 0 then countPool[Model.SLOT_NAMES[i]] = counts[i] end
        end
        return Amounts(countPool, Post.MAX_ROWS, rows) .. " attacks"
    end
end

local function Members(stat)
    return function(view, rows)
        local field = stat or view.stat
        local list, total = Model.RankMembers(view.session.members, field, view.memberRows, membersPool)
        for i = 1, #list do rows[i] = list[i].name .. " " .. Model.ShortNumber(list[i][field]) .. Percent(list[i][field], total) end
        return Model.ShortNumber(total)
    end
end

local function Pulls(view, rows)
    local metric = RATE[view.stat] and view.stat or "damage"
    local list = Model.Pulls(view.whole, pullPool, metric, view.tab ~= "group")
    for i = #list, math.max(1, #list - Post.MAX_ROWS + 1), -1 do
        local pull = list[i]
        rows[#rows + 1] = string.format("%s %s in %s, %s %s", pull.name or ("Pull " .. i), Model.ShortNumber(pull.v), Model.Clock(pull.s), Model.ShortNumber(pull.v / math.max(1, pull.s)), RATE[metric])
    end
end

local function CompareValue(item, value)
    if item.percent then return math.floor(value * 100 + 0.5) .. "%" end
    if item.clock then return Model.Clock(value) end
    if item.lower and value ~= math.floor(value) then return string.format("%.1f", value) end
    return Model.ShortNumber(value)
end

local function Compare(view, rows)
    local list
    if view.session ~= view.whole then list = Model.PullCompare(view.whole, view.session, comparePool) else list = Model.CompareRows(view.store, view.whole, comparePool) end
    for i, item in ipairs(list) do
        local text = item.label .. " " .. CompareValue(item, item.now)
        if item.average then
            text = text .. " (average " .. CompareValue(item, item.average) .. (item.best and ", best " .. CompareValue(item, item.best) or "") .. ")"
        end
        rows[i] = text
    end
end

local function Income(view, rows)
    local book = view.book
    local _, items, _, all, unsold = Gold.Totals(book)
    local keep = items > 0 and unsold / items or 0
    for name in pairs(countPool) do countPool[name] = nil end
    for i = 1, #Gold.SOURCES do
        local key = Gold.SOURCES[i]
        local value = Gold.Kept(book, key, keep)
        if value >= 1 then countPool[Gold.LABELS[key]] = value end
    end
    local list = Model.Ranked(countPool, #Gold.SOURCES, pairsPool)
    for i = 1, #list do rows[i] = list[i][1] .. " " .. Coins(list[i][2]) .. Percent(list[i][2], all) end
    return Coins(all) .. (book.spent > 0 and ", spent " .. Coins(book.spent) or "")
end

local function GoldList(kind, cap, share)
    return function(view, rows)
        local book = view.book
        local _, _, _, all = Gold.Totals(book)
        local list = Gold.Ranked(book[kind], kind == "items" and "best" or kind, cap, goldPool)
        for i = 1, #list do
            local entry = list[i]
            local count = kind == "items" and entry[4] > 1 and " x" .. entry[4] or ""
            rows[i] = entry[1] .. count .. " " .. Coins(entry[2]) .. (share and Percent(entry[2], all) or "")
        end
        return Coins(kind == "items" and book.best or kind == "rewards" and book.quest or all)
    end
end

local ZoneTotals = GoldList("zones", 6, true)

local function Zones(view, rows)
    if view.zoneList ~= "rates" then return ZoneTotals(view, rows) end
    local list = Gold.Ranked(view.book.zones, "rates", 6, goldPool)
    for i = 1, #list do rows[i] = list[i][1] .. " " .. (list[i][2] < 0 and "-" or Coins(list[i][2])) end
end

local function Entries(view, rows)
    for i = 1, #view.entries do
        local entry = view.entries[i]
        rows[i] = string.format("%s %d left, next at about %s", entry.name, entry.left, SoundAlerter.DamageMeterEarned.At(entry.free))
    end
end

local LISTS = {
    abilities = { label = "Damage by ability", fill = Spells("spells", "damage", 8) },
    targets = { label = "Targets", fill = Spells("targets", nil, 6) },
    hits = { label = "Hit table", fill = Slots("hits") },
    taken = { label = "Damage taken", fill = Spells("takenSpells", "taken", 6) },
    heals = { label = "Healing done", fill = Spells("healSpells", "healing", 6) },
    avoid = { label = "Incoming attacks", fill = Slots("avoid") },
    stat = { label = function(view) return STAT[view.stat] end, fill = Members() },
    interrupts = { label = STAT.interrupts, fill = Members("interrupts") },
    dispels = { label = STAT.dispels, fill = Members("dispels") },
    deaths = { label = STAT.deaths, fill = Members("deaths") },
    member = {
        label = function(view) return view.member .. ": " .. MEMBER[view.stat] end,
        place = function(view) if view.memberScope == "fight" then return "last fight" end end,
        fill = function(view, rows) return Amounts(view.memberSpells, 5, rows) end,
    },
    pulls = {
        label = function(view)
            local what = view.whole.kind == "run" and "Last pulls" or "Last fights"
            return view.stat == "damage" and what or what .. ", " .. MEMBER[view.stat]
        end,
        place = function(view) return Place(view, view.whole) end,
        fill = Pulls,
    },
    compare = {
        label = function(view) return view.session ~= view.whole and "Against my average fight" or "Against my average" end,
        fill = Compare, plain = true,
    },
    income = { label = "Income", fill = Income, gold = true },
    items = { label = "Top items", fill = GoldList("items", 6), gold = true },
    quests = { label = "Quests", fill = GoldList("rewards", 6), gold = true },
    zones = { label = function(view) return view.zoneList == "rates" and "Gold per hour by zone" or "Zones" end, fill = Zones, gold = true },
    entries = { label = "Dungeon entries this hour", fill = Entries, free = true },
}

local TABS = {
    dealt = { "abilities", "targets", "hits", "compare", "pulls" },
    taken = { "taken", "heals", "avoid", "pulls" },
    group = { "stat", "interrupts", "dispels", "deaths" },
    member = { "member", "stat", "interrupts", "dispels", "deaths" },
    earned = { "income", "items", "quests", "zones", "entries" },
}
local PAGES = {
    dealtspells = "abilities", dealttargets = "targets", dealthits = "hits",
    takentaken = "taken", takenhealing = "heals", takenavoid = "avoid", groupother = "interrupts",
    earnedincome = "income", earneditems = "items", earnedquests = "quests", earnedzones = "zones", earnedruns = "entries",
}

local function Keys(view)
    if view.tab == "group" and view.member then return TABS.member end
    return TABS[view.tab]
end

local function Wipe(list)
    for i = #list, 1, -1 do list[i] = nil end
    return list
end

local probe = {}

local function Fill(view, list, rows)
    Wipe(rows)
    if list.free then return list.fill(view, rows) end
    if list.gold then
        if not view.book.touched then return nil end
    elseif not view.session then
        return nil
    end
    if list.fill == LISTS.member.fill and not view.memberSpells then return nil end
    return list.fill(view, rows)
end

function Post.Lists(view, wanted, out)
    wanted = wanted or PAGES[view.page]
    out = Wipe(out)
    local pool = out.pool or {}
    out.pool = pool
    local first, chosen
    for i, key in ipairs(Keys(view) or {}) do
        local list = LISTS[key]
        Fill(view, list, probe)
        local entry = pool[i] or {}
        pool[i], out[i] = entry, entry
        entry.key, entry.has = key, #probe > 0
        entry.label = type(list.label) == "function" and (list.free or list.gold or view.session) and list.label(view) or type(list.label) == "string" and list.label or ""
        if entry.has then
            first = first or key
            if key == wanted then chosen = key end
        end
    end
    return out, chosen or first
end

function Post.Lines(view, key, limit, out)
    out = Wipe(out)
    local list = LISTS[key]
    if not list then return out end
    local total = Fill(view, list, probe)
    local count = #probe
    if count == 0 then return out end
    if limit > 0 and limit < count then count = limit end
    if count > Post.MAX_ROWS then count = Post.MAX_ROWS end
    local label = type(list.label) == "function" and list.label(view) or list.label
    local place = list.place and list.place(view) or list.gold and FRAME[view.frame] or not list.free and view.session and Place(view, view.session)
    out[1] = Post.Clean(label .. (place and ", " .. place or "") .. (total and ": " .. total or ""))
    for i = 1, count do out[i + 1] = Post.Clean((list.plain and "" or i .. ". ") .. probe[i]) end
    return out
end

local NAMES = { SAY = "Say", INSTANCE = "Instance", PARTY = "Party", RAID = "Raid", GUILD = "Guild", ME = "Only me" }
Post.CHANNELS = { "SAY", "PARTY", "RAID", "GUILD", "WHISPER", "ME" }
Post.INSTANCE_CHANNELS = { "SAY", "INSTANCE", "GUILD", "WHISPER", "ME" }

function Post.Channels(state)
    return state.instance and Post.INSTANCE_CHANNELS or Post.CHANNELS
end

function Post.Works(channel, state)
    if channel == "SAY" or channel == "ME" then return true end
    if channel == "PARTY" then return state.group and not state.instance end
    if channel == "RAID" then return state.raid and not state.instance end
    if channel == "INSTANCE" then return state.instance end
    if channel == "GUILD" then return state.guild end
    return channel == "WHISPER" and state.target ~= nil
end

function Post.Channel(wanted, state)
    if Post.Works(wanted, state) then return wanted end
    if state.instance then return "INSTANCE" end
    if state.raid then return "RAID" end
    if state.group then return "PARTY" end
    return "ME"
end

function Post.ChannelName(channel, state)
    if channel == "WHISPER" then return state.target and "Whisper " .. state.name or "Whisper" end
    return NAMES[channel]
end

function Post.ButtonText(channel, state)
    if channel == "ME" then return "Show only me" end
    if channel == "WHISPER" then return Post.ChannelName(channel, state) end
    return "Post to " .. NAMES[channel]
end

SA_MeterPost = Post
end

do
local SoundAlerter = SoundAlerter
local Post = SA_MeterPost
local Plain = SA_COMPAT.Plain
local Kit = SoundAlerter.DamageMeterKit
local View = {}

View.MENU_W, View.PAD, View.CELL, View.GAP, View.PREVIEW_H = 250, 8, 17, 3, 12
View.FEEDBACK, View.LEVEL = 2, 60
View.RESULT = { combat = "After combat", blocked = "Chat is locked", wait = "Wait a moment", failed = "Not sent", empty = "Nothing to post", shown = "Shown in your chat" }

local state, source, lists, lines, picks = {}, {}, {}, {}, {}

local function Flag(value) return Plain(value) and true or false end

local function ReadState()
    state.group = Flag(IsInGroup())
    state.raid = state.group and Flag(IsInRaid())
    state.instance = state.group and Flag(IsInGroup(LE_PARTY_CATEGORY_INSTANCE))
    state.guild = Flag(IsInGuild())
    state.target, state.name = nil, nil
    if Flag(UnitExists("target")) and Flag(UnitIsPlayer("target")) and Flag(UnitIsFriend("player", "target")) and not Flag(UnitIsUnit("target", "player")) then
        local full, name = Plain(GetUnitName("target", true)), Plain((UnitName("target")))
        if type(full) == "string" and type(name) == "string" then state.target, state.name = full, name end
    end
    return state
end

local function Settings() return View.window.meter:GetSettings() end

local function Button(parent, width, height, size)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.back = Kit.Paint(button, Kit.COLOR.row)
    button.back:SetAllPoints()
    button.label = Kit.Text(button, size or 10, Kit.COLOR.muted, "CENTER")
    button.label:SetPoint("LEFT", button, "LEFT", 3, 0)
    button.label:SetPoint("RIGHT", button, "RIGHT", -3, 0)
    button:SetScript("OnEnter", function() if not button.off then button.label:SetTextColor(1, 1, 1) end end)
    button:SetScript("OnLeave", function() View.Light(button, button.on, button.off) end)
    return button
end

function View.Light(button, on, off)
    local COLOR = Kit.COLOR
    button.on, button.off = on, off
    local back = on and COLOR.accent or COLOR.row
    button.back:SetVertexColor(back[1], back[2], back[3], on and 0.33 or back[4] or 1)
    local color = on and COLOR.white or COLOR.muted
    button.label:SetTextColor(color[1], color[2], color[3])
    button:SetAlpha(off and 0.35 or 1)
end

local function Label(text, force)
    if not force and View.feedback then return end
    if View.shown == text then return end
    View.shown = text
    View.button.label:SetText(text)
end

local function Feedback(text)
    View.feedback = true
    Label(text, true)
    View.token = (View.token or 0) + 1
    local token = View.token
    C_Timer.After(View.FEEDBACK, function()
        if token ~= View.token then return end
        View.feedback = nil
        View.Refresh()
    end)
end

function View.Build(window, content, body, right)
    View.window, View.content = window, content
    local arrow = Button(body, 18, 18)
    arrow:SetPoint("RIGHT", right, "LEFT", -3, 0)
    arrow.label:SetText("v")
    arrow:SetScript("OnClick", function() View.Toggle() end)
    local button = Button(body, 118, 18)
    button:SetPoint("RIGHT", arrow, "LEFT", -1, 0)
    button:SetScript("OnClick", function() View.Quick() end)
    View.button, View.arrow = button, arrow
    View.events = CreateFrame("Frame", nil, body)
    View.events:SetScript("OnEvent", function() View.Refresh() end)
    return button
end

local function BuildMenu()
    local menu = CreateFrame("Frame", nil, View.content)
    menu:SetFrameLevel(View.LEVEL)
    menu:SetPoint("TOPRIGHT", View.arrow, "BOTTOMRIGHT", 0, -3)
    menu:SetWidth(View.MENU_W)
    menu:EnableMouse(true)
    Kit.Paint(menu, { 0.02, 0.024, 0.032, 0.98 }):SetAllPoints()
    Kit.Edges(menu)
    menu.what = Kit.Text(menu, 10, Kit.COLOR.dim, "LEFT")
    menu.what:SetPoint("TOPLEFT", menu, "TOPLEFT", View.PAD, -View.PAD)
    menu.what:SetText("What")
    menu.rowsTitle = Kit.Text(menu, 10, Kit.COLOR.dim, "LEFT")
    menu.rowsTitle:SetText("Rows")
    menu.sendTitle = Kit.Text(menu, 10, Kit.COLOR.dim, "LEFT")
    menu.sendTitle:SetText("Post to")
    menu.lists, menu.rows, menu.channels, menu.preview = {}, {}, {}, {}
    local inner = View.MENU_W - View.PAD * 2
    for i = 1, 5 do
        local button = Button(menu, (inner - View.GAP) / 2, View.CELL)
        button:SetScript("OnClick", function()
            if button.off then return end
            picks[source.page] = button.key
            View.Refresh()
        end)
        menu.lists[i] = button
    end
    for i, rows in ipairs(Post.ROWS) do
        local button = Button(menu, 34, View.CELL)
        button.label:SetText(rows == 0 and "All" or tostring(rows))
        button:SetScript("OnClick", function()
            Settings().postRows = rows
            View.Refresh()
        end)
        button.rows = rows
        menu.rows[i] = button
    end
    for i = 1, #Post.CHANNELS do
        local button = Button(menu, (inner - View.GAP * 2) / 3, View.CELL + 2)
        button:SetScript("OnClick", function() if not button.off then View.Choose(button.channel) end end)
        menu.channels[i] = button
    end
    for i = 1, Post.MAX_ROWS + 1 do
        local text = Kit.Text(menu, 10, i == 1 and Kit.COLOR.text or Kit.COLOR.muted, "LEFT")
        text:SetWidth(inner)
        menu.preview[i] = text
    end
    menu:Hide()
    View.menu = menu
    return menu
end

local function Grid(buttons, count, columns, y)
    local pad, gap = View.PAD, View.GAP
    for i, button in ipairs(buttons) do
        button:SetShown(i <= count)
        if i <= count then
            local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", View.menu, "TOPLEFT", pad + column * (button:GetWidth() + gap), y - row * (button:GetHeight() + gap))
        end
    end
    return y - math.ceil(count / columns) * (buttons[1]:GetHeight() + gap)
end

local function DrawMenu()
    local menu, settings = View.menu, Settings()
    local view = View.window:Shown(source)
    local _, key = Post.Lists(view, picks[view.page], lists)
    Post.Lines(view, key, settings.postRows, lines)
    for i, entry in ipairs(lists) do
        local button = menu.lists[i]
        button.key = entry.key
        button.label:SetText(entry.label)
        View.Light(button, entry.key == key, not entry.has)
    end
    local y = Grid(menu.lists, #lists, 2, -View.PAD - 14) - 5
    menu.rowsTitle:ClearAllPoints()
    menu.rowsTitle:SetPoint("TOPLEFT", menu, "TOPLEFT", View.PAD, y - 3)
    for i, button in ipairs(menu.rows) do
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", View.PAD + 40 + (i - 1) * (34 + View.GAP), y)
        View.Light(button, button.rows == settings.postRows)
    end
    y = y - View.CELL - 8
    menu.sendTitle:ClearAllPoints()
    menu.sendTitle:SetPoint("TOPLEFT", menu, "TOPLEFT", View.PAD, y)
    local channels = Post.Channels(state)
    for i, channel in ipairs(channels) do
        local button = menu.channels[i]
        button.channel = channel
        button.label:SetText(Post.ChannelName(channel, state))
        View.Light(button, channel == View.channel, not Post.Works(channel, state) or #lines == 0)
    end
    y = Grid(menu.channels, #channels, 3, y - 14) - 4
    for i, text in ipairs(menu.preview) do
        text:SetShown(i <= math.max(1, #lines))
        text:SetText(lines[i] or i == 1 and View.RESULT.empty or "")
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", menu, "TOPLEFT", View.PAD, y - (i - 1) * View.PREVIEW_H)
    end
    menu:SetHeight(-y + math.max(1, #lines) * View.PREVIEW_H + View.PAD - 2)
end

local function Watch()
    local events = View.events
    local need = View.IsOpen() or Settings().postChannel == "WHISPER"
    if need == View.watching then return end
    View.watching = need
    if need then events:RegisterEvent("PLAYER_TARGET_CHANGED") else events:UnregisterEvent("PLAYER_TARGET_CHANGED") end
end

function View.IsOpen()
    return View.menu ~= nil and View.menu:IsShown()
end

function View.Refresh()
    if not View.running then return end
    ReadState()
    View.channel = Post.Channel(Settings().postChannel, state)
    View.aim = Post.ButtonText(View.channel, state)
    Label(View.aim)
    Watch()
    if View.IsOpen() then DrawMenu() end
end

function View.Sync(tab)
    local shown = tab ~= "?"
    if View.button:IsShown() ~= shown then
        View.button:SetShown(shown)
        View.arrow:SetShown(shown)
    end
    if View.IsOpen() then DrawMenu() end
end

function View.Start()
    View.running = true
    View.events:RegisterEvent("GROUP_ROSTER_UPDATE")
    View.Refresh()
end

function View.Stop()
    View.running = false
    View.events:UnregisterEvent("GROUP_ROSTER_UPDATE")
    if View.watching then View.events:UnregisterEvent("PLAYER_TARGET_CHANGED") end
    View.watching = nil
    for tab in pairs(picks) do picks[tab] = nil end
    View.token, View.feedback = (View.token or 0) + 1, nil
    View.Close()
end

function View.Close()
    if not View.IsOpen() then return end
    View.menu:Hide()
    if View.running then Watch() end
end

function View.Toggle()
    if View.IsOpen() then
        View.Close()
        return false
    end
    local window = View.window
    if window.meter:InCombat() or InCombatLockdown() then
        Feedback(View.RESULT.combat)
        return false
    end
    window:ClosePicker()
    if not View.menu then BuildMenu() end
    View.menu:Show()
    View.Refresh()
    return true
end

local function Send(channel)
    local view = View.window:Shown(source)
    local _, key = Post.Lists(view, picks[view.page], lists)
    Post.Lines(view, key, Settings().postRows, lines)
    if #lines == 0 then
        Feedback(View.RESULT.empty)
        return false
    end
    local result = SoundAlerter:PostChat(lines, channel, state.target)
    local sent = result == "sent"
    Feedback(View.RESULT[result] or channel == "WHISPER" and "Sent to " .. state.name or "Posted to " .. Post.ChannelName(channel, state))
    if sent or result == "shown" then View.Close() end
    return sent or result == "shown"
end

function View.Choose(channel)
    ReadState()
    if not Post.Works(channel, state) then return View.Refresh() end
    if Send(channel) then Settings().postChannel = channel end
end

function View.Quick()
    ReadState()
    local channel = Post.Channel(Settings().postChannel, state)
    if Post.ButtonText(channel, state) ~= View.aim then return View.Refresh() end
    Send(channel)
end

SoundAlerter.DamageMeterPost = View
end
