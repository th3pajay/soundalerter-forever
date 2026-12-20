SA_WatchlistView = {}

local View = SA_WatchlistView

local ROW_HEIGHT = 40
local EMPTY_HEIGHT = 30
local HEAD_HEIGHT = 22
local ADD_HEIGHT = 22
local PREVIEW_HEIGHT = 16
local NOTE_HEIGHT = 16
local GAP = 6
local NEVER = { 0.353, 0.38, 0.439 }
local NEVER_NAME = { 0.706, 0.729, 0.776 }
local WARN = { 1, 0.42, 0.369 }
local FIELD = { [false] = "watchNamesText", [true] = "watchGuildsText" }
local TITLE = { [false] = "Players on your list", [true] = "Guilds on your list" }
local EMPTY = { [false] = "No players on your list yet.", [true] = "No guilds on your list yet." }
local HINT = { [false] = "Add a player: Main Second", [true] = "Add a guild" }
local NOTE = {
    [false] = "Right-click an enemy on the map, a toast or the Enemy Finder, or /sa hit Name, adds here too.",
    [true] = "Guild rows show the last member seen this session.",
}
local sortMode = { [false] = "seen", [true] = "seen" }

function View.Ago(seconds)
    if seconds < 60 then return "just now" end
    local minutes = math.floor(seconds / 60 + 0.5)
    if minutes < 60 then return minutes .. " min ago" end
    local hours = math.floor(minutes / 60 + 0.5)
    if hours < 24 then return hours .. " h ago" end
    return math.floor(hours / 24 + 0.5) .. " d ago"
end

local function Known(class)
    return type(class) == "string" and class ~= "" and class ~= "UNKNOWN" and class or nil
end

local raceNames = {}

function View.RaceName(race)
    if type(race) == "string" then return race ~= "" and race or nil end
    if type(race) ~= "number" then return nil end
    local cached = raceNames[race]
    if cached == nil then
        local info = C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(race)
        cached = info and info.raceName ~= "" and info.raceName or false
        raceNames[race] = cached
    end
    return cached or nil
end

function View.ClassName(class)
    if not class then return nil end
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or (class:sub(1, 1) .. class:sub(2):lower())
end

function View.Who(item)
    local level = item.level and (item.level < 0 and "??" or tostring(item.level)) or nil
    local race, class = View.RaceName(item.race), View.ClassName(item.class)
    if not (level or race or class) then return nil end
    local text = level and ("Level " .. level) or ""
    if race then text = text ~= "" and (text .. " " .. race) or race end
    if class then text = text ~= "" and (text .. " " .. class) or class end
    return text
end

function View.Where(item, precise)
    if not item.zone then return nil end
    if type(item.x) ~= "number" or type(item.y) ~= "number" then return item.zone end
    local pattern = precise and "%s (%.1f, %.1f)" or "%s %d, %d"
    local x, y = item.x * 100, item.y * 100
    if not precise then x, y = math.floor(x + 0.5), math.floor(y + 0.5) end
    return string.format(pattern, item.zone, x, y)
end

function View.Items(text, isGuild, statsFor, seenFor)
    local items = {}
    for _, entry in ipairs(SA_Watchlist.Entries(text)) do
        local key = SA_Watchlist.Normalize(entry, isGuild)
        local main, second = SA_Watchlist.Split(entry, isGuild)
        if key and main then
            local item = { entry = entry, key = key, main = main, second = second, at = 0 }
            item.full = second ~= "" and (main .. " " .. second) or main
            local stat = statsFor and statsFor(item.full)
            local seen = seenFor and seenFor(key)
            if stat then
                item.alerts, item.at, item.class = stat.totalAlerts, stat.lastSeen or 0, Known(stat.class)
            end
            if seen then
                if (seen.at or 0) >= item.at then item.at = seen.at or 0 end
                item.class = Known(seen.class) or item.class
                item.zone, item.spotter = seen.zone, seen.spotter
                if isGuild then
                    item.who = seen.name
                else
                    if second == "" and type(seen.name) == "string" and seen.name:lower() ~= key then item.seenAs = seen.name end
                    item.level, item.race = seen.level, seen.race
                    item.x, item.y = seen.x, seen.y
                end
            end
            items[#items + 1] = item
        end
    end
    return items
end

local function BySeen(a, b)
    if a.at ~= b.at then return a.at > b.at end
    return a.key < b.key
end

local function ByKey(a, b)
    return a.key < b.key
end

function View.Sort(items, mode)
    table.sort(items, mode == "seen" and BySeen or ByKey)
    return items
end

function View.Known(items)
    local known = {}
    for _, item in ipairs(items) do known[item.key] = item.entry end
    return known
end

local function KnownKeys(text, isGuild)
    local known = {}
    for _, entry in ipairs(SA_Watchlist.Entries(text)) do
        local key = SA_Watchlist.Normalize(entry, isGuild)
        if key then known[key] = entry end
    end
    return known
end

function View.Preview(text, value, isGuild, known)
    local several
    value, several = SA_Watchlist.Single(value, isGuild)
    if several then return "Add one " .. (isGuild and "guild" or "player") .. " at a time.", true end
    local main, second = SA_Watchlist.Split(value, isGuild)
    if not main then return nil end
    known = known or KnownKeys(text, isGuild)
    local entry = known[SA_Watchlist.Normalize(value, isGuild)]
    if entry then return "Already on your list as " .. entry .. ".", true end
    if isGuild then return "Adds guild " .. main .. "." end
    if second == "" then return "Adds every player named " .. main .. ". Type both names for one player." end
    if known[main:lower()] then return "Replaces " .. main .. " with only " .. main .. " " .. second .. "." end
    return "Adds " .. main .. " with second name " .. second .. "."
end

local function Safe(text)
    return (tostring(text or ""):gsub("|", "||"))
end

local function ClassRGB(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return nil
end

local function StatsOn(settings)
    local stats = settings and settings.p and settings.p.statistics
    return stats and stats.enabled and true or false
end

local function StatsFor(name)
    local stats = SoundAlerter.Statistics
    return stats and stats.EnemyRecord and stats:EnemyRecord(name) or nil
end

local function SeenFor(isGuild)
    return function(key) return SoundAlerter.WatchSeen and SoundAlerter:WatchSeen(key, isGuild) or nil end
end

local seenPlayers, seenGuilds = SeenFor(false), SeenFor(true)

local function Write(state, text)
    state.page:Change("p." .. FIELD[state.isGuild], text)
    if SoundAlerter.RefreshWatched then SoundAlerter:RefreshWatched() end
end

local function ShowTooltip(row)
    local item, state = row.item, row.state
    if not item then return end
    GameTooltip:SetOwner(row.frame, "ANCHOR_RIGHT")
    local r, g, b = ClassRGB(item.class)
    GameTooltip:SetText(Safe(item.full), r or 1, g or 1, b or 1)
    local dim, any = 0.6, false
    local who = not state.isGuild and View.Who(item)
    if who then
        GameTooltip:AddLine(Safe(who), 0.9, 0.92, 0.94)
        any = true
    end
    if not state.isGuild and item.second == "" then
        GameTooltip:AddLine("Matches every player named " .. Safe(item.main), dim, 0.65, 0.7)
        any = true
    end
    if item.seenAs then
        GameTooltip:AddLine("Last seen as " .. Safe(item.seenAs), dim, 0.65, 0.7)
        any = true
    end
    if state.statsOn and item.at > 0 then
        GameTooltip:AddLine("Last seen " .. View.Ago(math.max(0, time() - item.at)), 0.9, 0.92, 0.94)
        any = true
    end
    if item.who then
        GameTooltip:AddLine("Last member seen: " .. Safe(item.who), dim, 0.65, 0.7)
        any = true
    end
    if item.zone then
        GameTooltip:AddLine("Where: " .. Safe(View.Where(item, true)), dim, 0.65, 0.7)
        any = true
    end
    if item.spotter then
        GameTooltip:AddLine("Spotted by " .. Safe(item.spotter), dim, 0.65, 0.7)
        any = true
    end
    if state.statsOn and item.alerts then
        GameTooltip:AddLine((item.second == "" and "Alerts from players named " .. Safe(item.main) or "Alerts from them") .. ": " .. item.alerts, dim, 0.65, 0.7)
        any = true
    end
    if not any then GameTooltip:AddLine("Not seen yet.", dim, 0.65, 0.7) end
    local hitList = SoundAlerter.HitList
    if hitList and hitList.Entry then
        local kind = state.isGuild and "g" or "p"
        local entry = hitList:Entry(kind, item.full)
        if entry then GameTooltip:AddLine(string.format("Wanted #%d on the global list, score %+d", entry.rank or 0, entry.score or 0), 1, 0.69, 0.23) end
        GameTooltip:AddLine("Right-click: your list and votes", dim, 0.65, 0.7)
    end
    GameTooltip:Show()
end

local function NewRow(state, index)
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Button", nil, state.list)
    frame:SetHeight(ROW_HEIGHT)
    frame:SetPoint("TOPLEFT", state.list, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    frame:SetPoint("RIGHT", state.list, "RIGHT", 0, 0)
    local hover = K.Paint(frame, K.COLOR.line, 0.55)
    hover:SetAllPoints(frame)
    hover:Hide()
    local flash = K.Paint(frame, { 1, 0.82, 0 }, 0.18, "BORDER")
    flash:SetAllPoints(frame)
    flash:Hide()
    local rule = K.Paint(frame, K.COLOR.line, 1, "BORDER")
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    rule:SetHeight(1)
    local crest = K.Paint(frame, NEVER, 1, "ARTWORK")
    crest:SetSize(14, 14)
    crest:SetPoint("LEFT", frame, "LEFT", 10, 0)
    local remove = CreateFrame("Button", nil, frame)
    remove:SetSize(20, 20)
    remove:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
    local removeFill = K.Paint(remove, K.COLOR.danger, 1)
    removeFill:SetAllPoints(remove)
    removeFill:Hide()
    local cross = K.Text(remove, 14, K.COLOR.muted, "CENTER")
    cross:SetPoint("CENTER", remove, "CENTER", 0, 1)
    cross:SetText("x")
    local meta = K.Text(frame, 11, K.COLOR.muted, "RIGHT")
    meta:SetPoint("RIGHT", remove, "LEFT", -8, 0)
    local main = K.Text(frame, 12.5, K.COLOR.text)
    main:SetPoint("TOPLEFT", crest, "TOPRIGHT", 8, 5)
    main:SetPoint("RIGHT", meta, "LEFT", -8, 0)
    local second = K.Text(frame, 11, K.COLOR.muted)
    second:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, -3)
    second:SetPoint("RIGHT", meta, "LEFT", -8, 0)
    local row = { frame = frame, crest = crest, main = main, second = second, meta = meta, rule = rule, flash = flash, remove = remove, state = state }
    local function enter()
        hover:Show()
        ShowTooltip(row)
    end
    local function leave()
        if frame:IsMouseOver() then return end
        hover:Hide()
        GameTooltip:Hide()
    end
    frame:SetScript("OnEnter", enter)
    frame:SetScript("OnLeave", leave)
    remove:SetScript("OnEnter", function()
        removeFill:Show()
        cross:SetTextColor(1, 1, 1)
        enter()
    end)
    remove:SetScript("OnLeave", function()
        removeFill:Hide()
        K.Tint(cross, K.COLOR.muted)
        leave()
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        local item = row.item
        local hitList = SoundAlerter.HitList
        if button ~= "RightButton" or not item or not (hitList and hitList.OpenMenu) then return end
        hitList:OpenMenu(frame, Safe(item.full), item.full, item.class, { class = item.class }, state.isGuild and "g" or "p")
    end)
    remove:SetScript("OnClick", function()
        local item = row.item
        if not item then return end
        GameTooltip:Hide()
        local current = state.text or ""
        local text, removed = SA_Watchlist.Remove(current, item.entry, state.isGuild)
        if removed then Write(state, text) end
    end)
    state.rows[index] = row
    return row
end

local parts = {}

local function FillRow(row, item, statsOn, flashKey, now)
    local K = SoundAlerter.Page.Kit
    row.item = item
    local r, g, b = ClassRGB(item.class)
    if r then
        row.crest:SetVertexColor(r, g, b, 1)
        row.main:SetTextColor(r, g, b)
    else
        row.crest:SetVertexColor(NEVER[1], NEVER[2], NEVER[3], 1)
        K.Tint(row.main, item.at > 0 and K.COLOR.text or NEVER_NAME)
    end
    row.main:SetText(Safe(item.main))
    local n = 0
    if not row.state.isGuild then
        n = n + 1
        parts[n] = item.second ~= "" and Safe(item.second) or item.seenAs and ("any second name, last " .. Safe(item.seenAs)) or "any second name"
    end
    if item.who then n = n + 1 parts[n] = Safe(item.who) end
    local who = not row.state.isGuild and View.Who(item)
    if who then n = n + 1 parts[n] = Safe(who) end
    if item.zone then n = n + 1 parts[n] = Safe(View.Where(item, false)) end
    row.second:SetText(table.concat(parts, " · ", 1, n))
    if statsOn then
        local age = now - item.at
        row.meta:SetText(item.at > 0 and View.Ago(math.max(0, age)) or "not seen yet")
        K.Tint(row.meta, item.at > 0 and age < 3600 and K.COLOR.text or K.COLOR.muted)
        row.meta:Show()
    else
        row.meta:Hide()
    end
    row.frame:Show()
    if flashKey and flashKey == item.key then SA_MenuFX.Flash(row.flash) end
end

local function SortButton(state, mode, label)
    local K = SoundAlerter.Page.Kit
    local button = CreateFrame("Button", nil, state.head)
    button:SetHeight(18)
    local fill = K.Paint(button, K.COLOR.line, 1)
    fill:SetAllPoints(button)
    local text = K.Text(button, 11, K.COLOR.muted, "CENTER")
    text:SetPoint("CENTER", button, "CENTER", 0, 0)
    text:SetText(label)
    button:SetWidth(text:GetStringWidth() + 14)
    button:SetScript("OnClick", function()
        sortMode[state.isGuild] = mode
        state.page:Refresh()
    end)
    return { frame = button, fill = fill, text = text, mode = mode }
end

local function SortLook(button, on)
    local K = SoundAlerter.Page.Kit
    if on then button.fill:Show() else button.fill:Hide() end
    K.Tint(button.text, on and K.COLOR.text or K.COLOR.muted)
end

local function UpdatePreview(state)
    local K = SoundAlerter.Page.Kit
    local message, warn = View.Preview(state.text or "", state.box:GetText(), state.isGuild, state.known)
    state.preview:SetText(message and Safe(message) or "")
    K.Tint(state.preview, warn and WARN or K.COLOR.muted)
end

local function Add(state)
    local value, several = SA_Watchlist.Single(state.box:GetText(), state.isGuild)
    if several then SA_MenuFX.Shake(state.box) end
    local main, second = SA_Watchlist.Split(value, state.isGuild)
    if not main then return end
    local clean = second ~= "" and (main .. " " .. second) or main
    local text, added = SA_Watchlist.Add(state.text or "", clean, state.isGuild)
    if not added then
        UpdatePreview(state)
        SA_MenuFX.Shake(state.box)
        return
    end
    state.flashKey = SA_Watchlist.Normalize(value, state.isGuild)
    state.box:SetText("")
    Write(state, text)
end

local function Build(isGuild)
    return function(parent, page)
        local K = SoundAlerter.Page.Kit
        local state = { frame = parent, page = page, isGuild = isGuild, rows = {} }
        state.head = CreateFrame("Frame", nil, parent)
        state.head:SetHeight(HEAD_HEIGHT)
        state.head:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, 0)
        state.head:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, 0)
        state.title = K.Text(state.head, 12.5, K.COLOR.text)
        state.title:SetPoint("LEFT", state.head, "LEFT", 0, 0)
        state.sortAZ = SortButton(state, "az", "A-Z")
        state.sortAZ.frame:SetPoint("RIGHT", state.head, "RIGHT", 0, 0)
        state.sortSeen = SortButton(state, "seen", "Last seen")
        state.sortSeen.frame:SetPoint("RIGHT", state.sortAZ.frame, "LEFT", -4, 0)
        state.list = CreateFrame("Frame", nil, parent)
        state.list:SetPoint("TOPLEFT", state.head, "BOTTOMLEFT", 0, -4)
        state.list:SetPoint("TOPRIGHT", state.head, "BOTTOMRIGHT", 0, -4)
        local listFill = K.Paint(state.list, K.BOX.FILL, 1)
        listFill:SetAllPoints(state.list)
        K.Outline(state.list, K.COLOR.line)
        state.empty = K.Text(state.list, 12, K.COLOR.muted)
        state.empty:SetPoint("LEFT", state.list, "LEFT", 10, 0)
        state.empty:SetText(EMPTY[isGuild])
        local box = CreateFrame("EditBox", nil, parent)
        box:SetAutoFocus(false)
        K.SetFont(box, 12, "")
        box:SetTextInsets(8, 8, 3, 3)
        box:SetMultiLine(false)
        box:SetMaxLetters(48)
        box:SetHeight(ADD_HEIGHT)
        local boxFill = K.Paint(box, K.BOX.FILL, 1)
        boxFill:SetAllPoints(box)
        local edges = K.Outline(box, K.BOX.EDGE)
        local hint = K.Text(box, 12, NEVER)
        hint:SetPoint("LEFT", box, "LEFT", 8, 0)
        hint:SetText(HINT[isGuild])
        state.box, state.hint = box, hint
        local addButton = K.MakeButton(parent, "Add", function() Add(state) end)
        addButton.frame:SetPoint("TOPRIGHT", state.list, "BOTTOMRIGHT", 0, -GAP)
        box:SetPoint("TOPLEFT", state.list, "BOTTOMLEFT", 0, -GAP)
        box:SetPoint("RIGHT", addButton.frame, "LEFT", -6, 0)
        box:SetScript("OnTextChanged", function(self)
            if self:GetText() == "" then hint:Show() else hint:Hide() end
            UpdatePreview(state)
        end)
        box:SetScript("OnEnterPressed", function() Add(state) end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEditFocusGained", function()
            for index = 1, 4 do K.Tint(edges[index], K.COLOR.accent) end
        end)
        box:SetScript("OnEditFocusLost", function()
            for index = 1, 4 do K.Tint(edges[index], K.BOX.EDGE) end
        end)
        state.preview = K.Text(parent, 11, K.COLOR.muted)
        state.preview:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -3)
        state.preview:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
        state.note = K.Text(parent, 11, K.COLOR.muted)
        state.note:SetPoint("TOPLEFT", state.preview, "BOTTOMLEFT", 0, -2)
        state.note:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
        state.note:SetText(NOTE[isGuild])
        return state
    end
end

local function Update(state, settings)
    if not settings or not settings.p then return EMPTY_HEIGHT end
    local isGuild = state.isGuild
    local text = settings.p[FIELD[isGuild]] or ""
    local statsOn = StatsOn(settings)
    local mode = statsOn and sortMode[isGuild] or "az"
    local now = time()
    local seenVersion = SoundAlerter.WatchSeenVersion and SoundAlerter:WatchSeenVersion() or 0
    local minute = math.floor(now / 60)
    if state.height and not state.flashKey and state.text == text and state.statsOn == statsOn and state.mode == mode
        and state.seenVersion == seenVersion and state.minute == minute then
        return state.height
    end
    state.text, state.statsOn, state.mode, state.seenVersion, state.minute = text, statsOn, mode, seenVersion, minute
    local items = View.Items(text, isGuild, (statsOn and not isGuild) and StatsFor or nil, isGuild and seenGuilds or seenPlayers)
    View.Sort(items, mode)
    state.known = View.Known(items)
    state.title:SetText(TITLE[isGuild] .. "  |cff96a0b2(" .. #items .. ")|r")
    if statsOn then
        state.sortSeen.frame:Show()
        state.sortAZ.frame:Show()
        SortLook(state.sortSeen, mode == "seen")
        SortLook(state.sortAZ, mode == "az")
    else
        state.sortSeen.frame:Hide()
        state.sortAZ.frame:Hide()
    end
    local flashKey = state.flashKey
    state.flashKey = nil
    for index = 1, math.max(#items, #state.rows) do
        local item = items[index]
        if item then
            local row = state.rows[index] or NewRow(state, index)
            if index == 1 then row.rule:Hide() else row.rule:Show() end
            FillRow(row, item, statsOn, flashKey, now)
        else
            state.rows[index].item = nil
            state.rows[index].frame:Hide()
        end
    end
    local listHeight = #items > 0 and #items * ROW_HEIGHT or EMPTY_HEIGHT
    if #items > 0 then state.empty:Hide() else state.empty:Show() end
    state.list:SetHeight(listHeight)
    UpdatePreview(state)
    state.height = HEAD_HEIGHT + 4 + listHeight + GAP + ADD_HEIGHT + 3 + PREVIEW_HEIGHT + 2 + NOTE_HEIGHT + 4
    return state.height
end

function View.Row(isGuild, Page, advanced, group)
    local height = HEAD_HEIGHT + 4 + EMPTY_HEIGHT + GAP + ADD_HEIGHT + 3 + PREVIEW_HEIGHT + 2 + NOTE_HEIGHT + 4
    local row = Page.Custom(height, Build(isGuild), Update, advanced, group)
    row.writes = "p." .. FIELD[isGuild]
    return row
end
