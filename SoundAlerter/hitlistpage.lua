local SoundAlerter = SoundAlerter

SA_HitListPage = {}
local Board = SA_HitListPage

Board.HEIGHT = 452
Board.ROW = 26
Board.MARK = 20
Board.ROWS = 14
Board.HEAD = 26
Board.LIST_SHARE = 0.42
Board.LIST_MIN = 230
Board.GAP = 12
Board.MAP_MAX = 236
Board.OTHERS = 40
Board.TRAIL_HOURS = 48
Board.MEMBERS = 5

local MODES = { { "off", "Off" }, { "view", "View" }, { "vote", "View and vote" } }
local RANGES = { { "zone", "My zone" }, { "all", "Everywhere" } }
local MODE_TEXT = { off = "Off", view = "View", vote = "View and vote" }
local NEVER = { 0.353, 0.38, 0.439 }
local UP = { 0.239, 0.863, 0.592 }
local DOWN = { 1, 0.42, 0.369 }
local WANTED = { 1, 0.69, 0.23 }

local function profile()
    return SoundAlerter.db1 and SoundAlerter.db1.profile
end

local function hitList()
    return SoundAlerter.HitList
end

local function view()
    local current = profile()
    if not current then return nil end
    return { enabled = current.watchlistEnabled, p = current }
end

local function write(key, value)
    local active = hitList()
    if not active or not profile() then return end
    if key == "enabled" then
        active:SetSetting("watchlistEnabled", value)
        return
    end
    local scope, name = key:match("^(%a+)%.(.+)$")
    if scope == "p" then active:SetSetting(name, value) end
end

local function Safe(text)
    return (tostring(text or ""):gsub("|", "||"))
end

local function ClassRGB(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return nil
end

local function Seen(entry)
    if not SoundAlerter.WatchSeen then return nil end
    return SoundAlerter:WatchSeen(entry.name:lower(), entry.kind == "g")
end

function Board.Score(entry)
    local score = entry.score or 0
    return (score > 0 and "+" or "") .. score
end

function Board.Filter(ranked, kind, out)
    local count = 0
    for index = 1, #ranked do
        local entry = ranked[index]
        if entry.kind == kind then
            count = count + 1
            out[count] = entry
        end
    end
    for index = count + 1, #out do out[index] = nil end
    return count
end

function Board.Mark(entry)
    if entry.kind == "p" then
        local _, frame = SA_HitMatch.Of(nil, entry.name)
        return frame
    end
    return (entry.score or 0) > 0 and (entry.rank or 0) <= SA_HitListModel.SHOW and "wanted" or false
end

function Board.Status(mode, wanted, sightings)
    if wanted == "off" then return "The global list is off. Pick View or View and vote under Settings to see it." end
    if not sightings then return "The global list travels on Global sightings: turn it on under Proximity Alerts -> Sharing." end
    if mode == "off" then return "The Hit List is off." end
    return nil
end

local function SelectRow(state, entry)
    state.selected = entry and entry.id or nil
    state.page:Refresh()
end

local function Repaint(state)
    state.data = nil
    state.page:Refresh()
end

local function RowMenu(state, row, button)
    local entry = row.entry
    if button ~= "RightButton" or not entry then return end
    if state.selected ~= entry.id then SelectRow(state, entry) end
    hitList():OpenMenu(row.frame, Safe(entry.name), entry.name, entry.class, { class = entry.class }, entry.kind)
end

local function RowClick(state, row)
    local entry = row.entry
    if entry and state.selected ~= entry.id then SelectRow(state, entry) end
end

local function NewRow(state, index)
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Button", nil, state.list)
    frame:SetHeight(Board.ROW)
    frame:SetPoint("TOPLEFT", state.list, "TOPLEFT", 0, -(index - 1) * Board.ROW)
    frame:SetPoint("RIGHT", state.list, "RIGHT", 0, 0)
    frame:RegisterForClicks("LeftButtonUp")
    local hover = K.Paint(frame, K.COLOR.line, 0.55)
    hover:SetAllPoints(frame)
    hover:Hide()
    local pick = K.Paint(frame, K.COLOR.accent, 0.14)
    pick:SetAllPoints(frame)
    pick:Hide()
    local rank = K.Text(frame, 11, K.COLOR.muted, "RIGHT")
    rank:SetPoint("LEFT", frame, "LEFT", 4, 0)
    rank:SetWidth(24)
    local ago = K.Text(frame, 11, K.COLOR.muted, "RIGHT")
    ago:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    ago:SetWidth(52)
    local score = K.Text(frame, 12, K.COLOR.text, "RIGHT")
    score:SetPoint("RIGHT", ago, "LEFT", -6, 0)
    score:SetWidth(34)
    local mine = K.Text(frame, 11, K.COLOR.muted, "CENTER")
    mine:SetPoint("RIGHT", score, "LEFT", -2, 0)
    mine:SetWidth(14)
    local name = K.Text(frame, 12.5, K.COLOR.text)
    local mark = SA_WantedMark.New(frame, Board.MARK)
    mark.frame:SetPoint("LEFT", rank, "RIGHT", 5, 0)
    name:SetPoint("LEFT", mark.frame, "RIGHT", 5, 0)
    name:SetPoint("RIGHT", mine, "LEFT", -4, 0)
    local row = { frame = frame, hover = hover, pick = pick, rank = rank, mark = mark, name = name, score = score, mine = mine, ago = ago }
    frame:SetScript("OnEnter", function()
        hover:Show()
        local entry = row.entry
        if not entry then return end
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        local r, g, b = ClassRGB(entry.class)
        GameTooltip:SetText(Safe(entry.name), r or 1, g or 1, b or 1)
        GameTooltip:AddLine(string.format("%d up, %d down from %d players", entry.ups or 0, entry.downs or 0, entry.voters or 0), 0.9, 0.92, 0.94)
        if entry.kind == "p" and not entry.name:find(" ", 1, true) then GameTooltip:AddLine("Matches every player named " .. Safe(entry.name), 0.55, 0.58, 0.64) end
        GameTooltip:AddLine("Right-click: your list and votes", 0.55, 0.58, 0.64)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        hover:Hide()
        GameTooltip:Hide()
    end)
    frame:SetScript("OnClick", function() RowClick(state, row) end)
    frame:SetScript("OnMouseUp", function(_, button) RowMenu(state, row, button) end)
    state.rows[index] = row
    return row
end

local function FillRow(state, row, entry, now)
    local K = SoundAlerter.Page.Kit
    row.entry = entry
    row.rank:SetText(entry.rank and ("#" .. entry.rank) or "")
    row.name:SetText(Safe(entry.name))
    SA_WantedMark.Set(row.mark, Board.Mark(entry), entry.class, true)
    local r, g, b = ClassRGB(entry.class)
    if r then row.name:SetTextColor(r, g, b) else K.Tint(row.name, K.COLOR.text) end
    row.score:SetText(Board.Score(entry))
    K.Tint(row.score, (entry.score or 0) > 0 and K.COLOR.text or NEVER)
    local vote = hitList():MyVote(entry.kind, entry.name)
    row.mine:SetText(vote > 0 and "+" or vote < 0 and "-" or "")
    K.Tint(row.mine, vote > 0 and UP or DOWN)
    local seen = Seen(entry)
    row.ago:SetText(seen and seen.at and SA_WatchlistView.Ago(math.max(0, now - seen.at)) or "")
    row.pick:SetShown(state.selected == entry.id)
    row.frame:Show()
end

local function Chip(state, kind, label)
    local K = SoundAlerter.Page.Kit
    local chip = K.MakeChip(state.frame, label, function()
        state.kind = kind
        state.offset = 0
        state.page:Refresh()
    end)
    chip.kind = kind
    return chip
end

local function Button(state, label, onClick)
    local K = SoundAlerter.Page.Kit
    local button = K.MakeButton(state.dossier, label, onClick)
    return button
end

local function Selected(state)
    local active = hitList()
    if not state.selected or not active then return nil end
    for _, entry in ipairs(state.items) do
        if entry.id == state.selected then return entry end
    end
    return nil
end

local function Act(state, sign)
    local entry = Selected(state)
    if entry then
        hitList():Toggle(entry.kind, entry.name, entry.class, sign)
        Repaint(state)
    end
end

local function TogglePersonal(state)
    local entry = Selected(state)
    if not entry then return end
    hitList():TogglePersonal(entry.kind, entry.name, { class = entry.class })
    Repaint(state)
end

local function HuntSelected(state)
    local entry = Selected(state)
    if not entry or entry.kind ~= "p" then return end
    hitList():Hunt(entry.name, entry.class)
    Repaint(state)
end

function Board.Members(ranked, guild, seen, limit)
    local key = type(guild) == "string" and guild:lower()
    if not key then return "" end
    local parts = {}
    for _, other in ipairs(ranked) do
        if #parts >= limit then break end
        if other.kind == "p" and (other.score or 0) > 0 then
            local record = seen(other)
            if record and type(record.guild) == "string" and record.guild:lower() == key then
                parts[#parts + 1] = other.name .. " #" .. (other.rank or 0)
            end
        end
    end
    if #parts == 0 then return "" end
    return "Wanted members: " .. table.concat(parts, ", ")
end

local function Ordinal(count)
    if count == 1 then return "once" end
    if count == 2 then return "twice" end
    return count .. " times"
end

local function Zone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

function Board.Intel(entry, today, killedWeek, taken, takenBy, lead)
    local parts = {}
    if lead and lead ~= "" then parts[1] = lead end
    local report = type(entry.report) == "table" and entry.report or nil
    if report and report.day == today and (report.count or 0) > 0 then
        local zone = Zone(report.mapID)
        parts[#parts + 1] = string.format("Killed %s of your faction today%s", report.count == 1 and "1 player" or (report.count .. " players"), zone and (", last in " .. zone) or "")
    end
    if (killedWeek or 0) > 0 then
        parts[#parts + 1] = string.format("killed you %s this week", Ordinal(killedWeek))
    end
    if (taken or 0) > 0 then
        parts[#parts + 1] = string.format("taken down %s this week%s", Ordinal(taken), takenBy and (", last by " .. takenBy) or "")
    end
    if #parts == 0 then return "" end
    local text = table.concat(parts, "  ·  ")
    return text:sub(1, 1):upper() .. text:sub(2)
end

function Board.Build(parent, page)
    local K = SoundAlerter.Page.Kit
    local state = { frame = parent, page = page, rows = {}, items = {}, kind = "p", offset = 0 }
    state.players = Chip(state, "p", "Players")
    state.players.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, 0)
    state.guilds = Chip(state, "g", "Guilds")
    state.guilds.frame:SetPoint("LEFT", state.players.frame, "RIGHT", 4, 0)
    state.count = K.Text(parent, 11, K.COLOR.muted, "RIGHT")
    state.list = CreateFrame("Frame", nil, parent)
    state.list:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -Board.HEAD)
    state.list:SetHeight(Board.ROW * Board.ROWS)
    state.list:EnableMouseWheel(true)
    state.list:SetScript("OnMouseWheel", function(_, delta)
        local most = math.max(0, #state.items - Board.ROWS)
        local offset = math.max(0, math.min(most, state.offset - delta * 3))
        if offset ~= state.offset then
            state.offset = offset
            page:Refresh()
        end
    end)
    local listFill = K.Paint(state.list, K.BOX.FILL, 1)
    listFill:SetAllPoints(state.list)
    K.Outline(state.list, K.COLOR.line)
    state.empty = K.Text(state.list, 12, K.COLOR.muted)
    state.empty:SetPoint("TOPLEFT", state.list, "TOPLEFT", 10, -10)
    state.empty:SetPoint("RIGHT", state.list, "RIGHT", -10, 0)
    if state.empty.SetWordWrap then state.empty:SetWordWrap(true) end
    state.foot = K.Text(parent, 11, K.COLOR.muted)
    state.foot:SetPoint("TOPLEFT", state.list, "BOTTOMLEFT", 0, -8)
    state.dossier = CreateFrame("Frame", nil, parent)
    state.dossier:SetPoint("TOPLEFT", state.list, "TOPRIGHT", Board.GAP, Board.HEAD)
    state.dossier:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 0)
    local d = state.dossier
    state.mine = Button(state, "Add to my list", function() TogglePersonal(state) end)
    state.mine.frame:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
    state.title = K.Text(d, 16, K.COLOR.text)
    state.title:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -2)
    state.title:SetPoint("RIGHT", state.mine.frame, "LEFT", -8, 0)
    state.sub = K.Text(d, 11.5, WANTED)
    state.sub:SetPoint("TOPLEFT", state.title, "BOTTOMLEFT", 0, -4)
    state.sub:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.who = K.Text(d, 11.5, K.COLOR.text)
    state.who:SetPoint("TOPLEFT", state.sub, "BOTTOMLEFT", 0, -6)
    state.who:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.where = K.Text(d, 11, K.COLOR.muted)
    state.where:SetPoint("TOPLEFT", state.who, "BOTTOMLEFT", 0, -3)
    state.where:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.intel = K.Text(d, 11, DOWN)
    state.intel:SetPoint("TOPLEFT", state.where, "BOTTOMLEFT", 0, -3)
    state.intel:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    state.art = SA_MapArt.New(d)
    state.art.frame:SetPoint("TOPLEFT", state.intel, "BOTTOMLEFT", 0, -8)
    state.points = {}
    K.Outline(state.art.frame, K.COLOR.line)
    state.up = Button(state, "Upvote", function() Act(state, 1) end)
    state.down = Button(state, "Downvote", function() Act(state, -1) end)
    state.hunt = Button(state, "Hunt", function() HuntSelected(state) end)
    state.up.frame:SetPoint("TOPLEFT", state.art.frame, "BOTTOMLEFT", 0, -8)
    state.down.frame:SetPoint("LEFT", state.up.frame, "RIGHT", 6, 0)
    state.hunt.frame:SetPoint("LEFT", state.down.frame, "RIGHT", 6, 0)
    state.left = K.Text(d, 11, K.COLOR.muted)
    state.left:SetPoint("TOPLEFT", state.up.frame, "BOTTOMLEFT", 0, -6)
    state.left:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.left.SetWordWrap then state.left:SetWordWrap(true) end
    state.blank = K.Text(d, 12, K.COLOR.muted)
    state.blank:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -2)
    state.blank:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    if state.blank.SetWordWrap then state.blank:SetWordWrap(true) end
    return state
end

local function ShowDossier(state, shown)
    for _, region in ipairs({ state.title, state.sub, state.who, state.where, state.intel, state.left, state.art.frame, state.up.frame, state.down.frame, state.mine.frame, state.hunt.frame }) do
        region:SetShown(shown)
    end
    state.blank:SetShown(not shown)
end

local function PlayerContinent()
    local mapID = C_Map and C_Map.GetBestMapForUnit and SA_COMPAT.Plain(C_Map.GetBestMapForUnit("player"))
    return mapID and SA_MapArt.Continent(mapID) or nil
end

local function DrawMap(state, entry, seen, width, now)
    local art = state.art
    local continent = seen and SA_MapArt.Continent(seen.mapID) or PlayerContinent()
    local height = SA_MapArt.Draw(art, continent, width, Board.MAP_MAX)
    SA_MapArt.ClearMarks(art)
    SA_MapArt.Light(art, seen and seen.mapID or nil)
    if not continent then return height end
    local shown = 0
    for _, other in ipairs(state.ranked) do
        if shown >= Board.OTHERS then break end
        if other ~= entry and other.kind == "p" and (other.score or 0) > 0 then
            local spot = Seen(other)
            if spot and spot.mapID and now - (spot.at or 0) < 86400 then
                local x, y = SA_MapArt.ToContinent(spot.mapID, continent, spot.x, spot.y)
                if x then
                    local r, g, b = ClassRGB(other.class)
                    SA_MapArt.Mark(art, x, y, 5, r or 0.7, g or 0.7, b or 0.7, 0.55, false)
                    shown = shown + 1
                end
            end
        end
    end
    local trail = entry.kind == "p" and hitList():Points(entry.name, math.floor(now / 60) - Board.TRAIL_HOURS * 60, state.points) or 0
    if trail > 0 then
        local r, g, b = ClassRGB(entry.class)
        local span = Board.TRAIL_HOURS * 60
        for index = trail, 1, -1 do
            local point = state.points[index]
            local x, y = SA_MapArt.ToContinent(point[1], continent, point[2], point[3])
            if x then
                local age = math.max(0, math.floor(now / 60) - point[4])
                SA_MapArt.Mark(art, x, y, 4, r or WANTED[1], g or WANTED[2], b or WANTED[3], 0.85 - 0.6 * math.min(1, age / span), false)
            end
        end
    end
    if seen and seen.mapID then
        local x, y = SA_MapArt.ToContinent(seen.mapID, continent, seen.x, seen.y)
        if x then
            local r, g, b = ClassRGB(entry.class)
            SA_MapArt.Mark(art, x, y, 9, r or WANTED[1], g or WANTED[2], b or WANTED[3], 1, true)
        end
    end
    return height
end

local function Enable(button, on)
    local K = SoundAlerter.Page.Kit
    button.frame:SetEnabled(on)
    K.Tint(button.label, on and K.COLOR.text or NEVER)
end

local function Label(button, text)
    if button.label:GetText() == text then return end
    button.label:SetText(text)
    button.frame:SetWidth(math.max(70, button.label:GetStringWidth() + 24))
end

local function FillDossier(state, entry, width, now, mode)
    local K = SoundAlerter.Page.Kit
    local active = hitList()
    local seen = Seen(entry)
    state.title:SetText(Safe(entry.name))
    local r, g, b = ClassRGB(entry.class)
    if r then state.title:SetTextColor(r, g, b) else K.Tint(state.title, K.COLOR.text) end
    state.sub:SetText(string.format("%s#%d  ·  score %s  ·  %d up, %d down", entry.kind == "g" and "Guild  ·  " or "", entry.rank or 0, Board.Score(entry), entry.ups or 0, entry.downs or 0))
    if entry.kind == "g" then
        state.who:SetText(seen and seen.name and ("Last member seen: " .. Safe(seen.name)) or "No member seen this session.")
    else
        local who = seen and SA_WatchlistView.Who(seen)
        state.who:SetText(who and Safe(who) or "Level, race and class show once they are seen.")
    end
    if seen and seen.at then
        local where = seen.zone and SA_WatchlistView.Where(seen, false)
        state.where:SetText("Last seen " .. SA_WatchlistView.Ago(math.max(0, now - seen.at)) .. (where and ("  ·  " .. Safe(where)) or "") .. (seen.spotter and ("  ·  spotted by " .. Safe(seen.spotter)) or ""))
    else
        state.where:SetText("Not seen by you or your faction yet.")
    end
    local killedWeek = entry.kind == "p" and select(2, active:DeathsBy(entry.name)) or 0
    local taken, last = active:Taken(entry.kind, entry.name)
    local members = entry.kind == "g" and Board.Members(state.ranked, entry.name, Seen, Board.MEMBERS) or nil
    state.intel:SetText(Safe(Board.Intel(entry, active:Day(), killedWeek, taken, last and last.h, members)))
    local mapHeight = DrawMap(state, entry, entry.kind == "p" and seen or nil, width, now)
    local vote = active:MyVote(entry.kind, entry.name)
    local voting = mode == "vote"
    Label(state.up, vote > 0 and "Remove upvote" or "Upvote")
    Label(state.down, vote < 0 and "Remove downvote" or "Downvote")
    Enable(state.up, voting)
    Enable(state.down, voting)
    local onList = entry.kind == "g" and SoundAlerter:IsWatchedGuild(entry.name) or (entry.kind == "p" and SoundAlerter:IsWatchedName(entry.name))
    Label(state.mine, onList and "Remove from my list" or "Add to my list")
    Label(state.hunt, active:IsHunting(entry.name) and "Stop hunting" or "Hunt")
    state.hunt.frame:SetShown(entry.kind == "p")
    if voting then
        local up, down = active:Left()
        state.left:SetText(string.format("Your votes today: %d up and %d down left. Votes last %d days after you were last online.", up, down, SA_HitListModel.LIFE))
    else
        state.left:SetText("View only: set the global list to View and vote under Settings to vote.")
    end
    return mapHeight
end

local function ListWidth(width)
    return math.max(Board.LIST_MIN, math.floor(width * Board.LIST_SHARE))
end

local function FillHead(state, width, status)
    local K = SoundAlerter.Page.Kit
    state.list:SetWidth(ListWidth(width))
    state.count:ClearAllPoints()
    state.count:SetPoint("RIGHT", state.list, "TOPRIGHT", 0, Board.HEAD / 2 + 1)
    local count = Board.Filter(state.ranked, state.kind, state.items)
    state.total = count
    K.Tint(state.players.label, state.kind == "p" and K.COLOR.text or K.COLOR.muted)
    K.Tint(state.guilds.label, state.kind == "g" and K.COLOR.text or K.COLOR.muted)
    state.count:SetText(count > 0 and (count .. " wanted, top " .. SA_HitListModel.SHOW .. " alert") or "")
    if status then
        state.empty:SetText(status)
    elseif count == 0 then
        state.empty:SetText(state.kind == "p" and "No one is wanted yet. Right-click an enemy on a toast, the map or the Enemy Finder, or a player on your own list, and pick Upvote." or "No guild is wanted yet. /sa hit up guild <name> upvotes one.")
    end
    state.empty:SetShown(status ~= nil or count == 0)
end

Board.ONLY_MINE = "Only your votes so far. Others show as they arrive."

local function FillRows(state, count, now)
    for index = 1, Board.ROWS do
        local entry, row = state.items[state.offset + index], state.rows[index]
        if entry then
            FillRow(state, row or NewRow(state, index), entry, now)
        elseif row then
            row.entry = nil
            row.frame:Hide()
        end
    end
    if count > Board.ROWS then
        state.foot:SetText(string.format("%d-%d of %d  ·  scroll for more", state.offset + 1, math.min(count, state.offset + Board.ROWS), count))
    else
        state.foot:SetText(count > 0 and state.onlyMine and Board.ONLY_MINE or "")
    end
end

function Board.Update(state, settings, width)
    local active = hitList()
    if not active or not settings or not settings.p then return Board.HEIGHT end
    local p = settings.p
    local wanted = active:WantedMode()
    local mode = active:Mode()
    local ranked = active:Ranked()
    local seenVersion = SoundAlerter.WatchSeenVersion and SoundAlerter:WatchSeenVersion() or 0
    local _, _, _, version = active:GlobalSets()
    local now = time()
    local minute = math.floor(now / 60)
    local up, down = active:Left()
    local hunting = active:Hunting()
    local onlyMine = active:OnlyMine()
    local data = table.concat({ wanted, mode, version, #ranked, seenVersion, minute, width, state.kind, up, down, p.watchNamesText or "", p.watchGuildsText or "", active:Intel(), hunting and hunting.key or "", onlyMine and "m" or "o" }, ";")
    local fresh = data ~= state.data
    if not fresh and state.offset == state.drawnOffset and state.selected == state.drawnEntry then return Board.HEIGHT end
    local status = Board.Status(mode, wanted, p.globalSightings)
    if fresh then
        state.data, state.ranked, state.onlyMine = data, ranked, onlyMine
        FillHead(state, width, status)
    end
    local count = state.total
    state.offset = math.min(state.offset, math.max(0, count - Board.ROWS))
    if fresh or state.offset ~= state.drawnOffset then FillRows(state, count, now) end
    local entry = not status and (Selected(state) or state.items[1]) or nil
    if entry then state.selected = entry.id end
    for _, row in ipairs(state.rows) do row.pick:SetShown(entry ~= nil and row.entry == entry) end
    if fresh or state.selected ~= state.drawnEntry then
        ShowDossier(state, entry ~= nil)
        if entry then
            FillDossier(state, entry, math.max(120, width - ListWidth(width) - Board.GAP - 8), now, mode)
        else
            state.blank:SetText(status and "" or "Pick a wanted player to see where they were last seen.")
        end
    end
    state.drawnOffset, state.drawnEntry = state.offset, state.selected
    return Board.HEIGHT
end

local Preview = { height = 150, caption = "IN GAME" }

local PREVIEW_RED = { 1, 0.16, 0.16 }
local PREVIEW_ORANGE = { 1, 0.6, 0.15 }
local SAMPLE_DRUID = { 1, 0.49, 0.04 }
local SAMPLE_ROGUE = { 1, 0.96, 0.41 }

local function Swatch(stage, color, x, y)
    local K = SoundAlerter.Page.Kit
    local dot = K.Paint(stage, color, 1, "ARTWORK")
    dot:SetSize(8, 8)
    dot:SetPoint("TOPLEFT", stage, "TOPLEFT", x, y)
    return dot
end

function Preview.build(stage)
    local Page = SoundAlerter.Page
    local K = Page.Kit
    local state = { toasts = { Page.Toast.Build(stage, 1), Page.Toast.Build(stage, 2) } }
    state.mine = K.Text(stage, 10.5, K.COLOR.text)
    state.mine:SetPoint("TOPLEFT", stage, "TOPLEFT", 2, -92)
    state.mine:SetPoint("RIGHT", stage, "RIGHT", 0, 0)
    state.wanted = K.Text(stage, 10.5, K.COLOR.text)
    state.wanted:SetPoint("TOPLEFT", state.mine, "BOTTOMLEFT", 0, -3)
    state.wanted:SetPoint("RIGHT", stage, "RIGHT", 0, 0)
    state.redDot = Swatch(stage, PREVIEW_RED, 2, -128)
    state.redLabel = K.Text(stage, 10, K.COLOR.muted)
    state.redLabel:SetPoint("LEFT", state.redDot, "RIGHT", 4, 0)
    state.redLabel:SetText("your list")
    state.orangeDot = Swatch(stage, PREVIEW_ORANGE, 64, -128)
    state.orangeLabel = K.Text(stage, 10, K.COLOR.muted)
    state.orangeLabel:SetPoint("LEFT", state.orangeDot, "RIGHT", 4, 0)
    state.orangeLabel:SetText("wanted")
    state.legend = K.Text(stage, 10, K.COLOR.muted)
    state.legend:SetPoint("LEFT", state.orangeLabel, "RIGHT", 10, 0)
    state.legend:SetText("on map, finder, toasts + sound")
    state.note = K.Text(stage, 11, K.COLOR.muted, "CENTER")
    state.note:SetPoint("CENTER", stage, "CENTER", 0, 0)
    return state
end

function Preview.update(state, settings)
    if not state or not settings or not settings.p then return end
    local Page = SoundAlerter.Page
    local p = settings.p
    local on = settings.enabled and true or false
    local wanted = on and p.hitListGlobal ~= "off" and p.globalSightings and p.hitListGlobalAlerts ~= false and true or false
    Page.Toast.Update(state.toasts[1], {
        shown = on,
        name = "Kebab",
        second = "Gum",
        sub = "HIT LIST  ·  Level 55 Tauren Druid",
        nameColor = SAMPLE_DRUID,
        border = PREVIEW_RED,
        icon = "Interface\\Icons\\Ability_Druid_CatForm",
    })
    Page.Toast.Update(state.toasts[2], {
        shown = wanted,
        name = "Gankalot",
        sub = "WANTED #1  ·  spotted by Pal",
        nameColor = SAMPLE_ROGUE,
        border = PREVIEW_ORANGE,
        icon = "Interface\\Icons\\Ability_Stealth",
    })
    state.mine:SetText("|cffFF7D0AHit List:|r Kebab is nearby")
    state.mine:SetShown(on)
    state.wanted:SetText(p.hitListWantedRange == "all" and "|cffFFB03BWanted #1:|r Gankalot reported in Durotar 52.3, 30.1" or "|cffFFB03BWanted #1:|r Gankalot is nearby at 52.3, 30.1")
    state.wanted:SetShown(wanted)
    for _, region in ipairs({ state.redDot, state.redLabel, state.orangeDot, state.orangeLabel, state.legend }) do region:SetShown(on) end
    state.note:SetText(on and "" or "The Hit List is off: nothing alerts.")
end

local function summary(settings)
    local Page = SoundAlerter.Page
    local count = #SA_Watchlist.Entries(settings.p.watchNamesText) + #SA_Watchlist.Entries(settings.p.watchGuildsText)
    local active = hitList()
    return Page.Summary(settings, count .. " on your list", "global " .. (MODE_TEXT[active and active:WantedMode() or "view"] or "View"):lower())
end

local function playSound()
    local current = profile()
    return current and SA_COMPAT.PlayFile(current.sapath .. "watchlist.mp3") or false
end

local function gestures()
    local lines = {
        "Right-click an enemy on a proximity toast, the world or minimap, the Enemy Finder, or a row on this page: Add to my Hit List / Remove from my Hit List, Upvote / Remove my upvote, Downvote / Remove my downvote.",
        "The Global tab and the Enemy Finder have the same actions as buttons.",
        "Voting needs the global list set to View and vote.",
        "Hunt: right-click an enemy and pick Hunt, or use the Hunt button on the Global tab. The strip on screen and a waypoint follow every report of them.",
        "Key bindings (Esc -> Options -> Keybindings -> SoundAlerter): add or remove your target, hunt your target (or the top wanted player), open the Hit List.",
        "Chat: /sa hit opens this page, /sa hit Main Second adds, /sa hit up|down|clear Main Second votes. With only the main name, an entry matches every player who has it.",
    }
    return table.concat(lines, "\n")
end

local function takedownRules()
    local lines = {
        "A takedown counts when a player on your Hit List dies in the open world within 3 seconds of your honorable kill count going up. Group members who run SoundAlerter claim it too.",
        "A claim from a second player for the same death makes it confirmed.",
        "Week, Month and All time rank the hunters. The week ends with the weekly reset: its top hunter becomes Hunter of the week and the top wanted player Most wanted. The month ends with the calendar month: its top hunter becomes Champion of the month. Winners are named ten minutes later, so a late takedown still counts. Titles show in tooltips, and Most wanted on toasts.",
        "Takedowns in all give a rank: Tracker at 1, Stalker at 5, Bounty Hunter at 15, Manhunter at 40, Headhunter at 100 and Legend of the Hunt at 250. Ranks show in tooltips and on the lists. Each player counts the takedowns they heard, so ranks can differ a little between players.",
        "Hall of Fame keeps the records, every Champion of the month, the Hunters of the week and the Legends and Headhunters.",
        "Click a hunter for who they are, their titles, their stats and their latest takedowns. Hunters who share takedowns also share their class, race, level and guild; turn Share my takedowns off under Settings to send nothing.",
        "Only wanted players and members of wanted guilds count for the ranking, up to " .. SA_HitListModel.CLAIM_DAILY .. " a day for each hunter. Takedowns of players on your own list show under Latest as not ranked.",
    }
    return table.concat(lines, "\n")
end

local function NemesisText()
    local active = hitList()
    if not active then return "" end
    local killer, week = active:Nemesis()
    if not killer then return "No one has killed you twice in the open world this week. When someone does, they show here, and after two deaths in a day a card offers to add, upvote or hunt them." end
    local class = killer.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[killer.class]
    local zone = killer.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(killer.mapID)
    zone = zone and zone.name ~= "" and zone.name or nil
    return string.format("%s%s killed you %d times this week%s, last %s%s.", Safe(killer.name), class and (" (" .. class .. ")") or "", week, killer.likely and " (some likely)" or "", SA_WatchlistView.Ago(math.max(0, time() - (killer.last or time()))), zone and (" in " .. Safe(zone)) or "")
end

local function NemesisLabel()
    local active = hitList()
    local killer = active and active:Nemesis()
    if not killer then return "Hunt your nemesis" end
    return active:IsHunting(killer.name) and ("Stop hunting " .. killer.name) or ("Hunt " .. killer.name)
end

local function HuntNemesis()
    local active = hitList()
    local killer = active and active:Nemesis()
    if not killer then
        SoundAlerter:Print("You have no nemesis this week.")
        return false
    end
    active:Hunt(killer.name, killer.class)
end

local function StripLabel()
    local active = hitList()
    return active and not active:IsLocked() and "Lock the hunt strip" or "Move the hunt strip"
end

local function ToggleStrip()
    local active = hitList()
    if active then active:SetLocked(not active:IsLocked()) end
end

local function ResetStrip()
    local active = hitList()
    if active then active:ResetStrip() end
end

local function FinderLabel()
    return SoundAlerter.IsEnemyFinderOpen and SoundAlerter:IsEnemyFinderOpen() and "Close Enemy Finder" or "Open Enemy Finder"
end

local function ToggleFinder()
    if not SoundAlerter.ToggleEnemyFinder then return false end
    SoundAlerter:ToggleEnemyFinder()
end

local function FinderCount()
    local count = SoundAlerter.EnemyFinderCount and SoundAlerter:EnemyFinderCount()
    if count == nil then return "Global sightings is off: turn it on under Proximity Alerts -> Sharing to collect the enemies your faction spots." end
    return string.format("%d %s spotted in the last %s.", count, count == 1 and "enemy" or "enemies", SA_GlobalMap and SA_GlobalMap.SPAN or "while")
end

local FACTION_TABS = { global = true, hunters = true }
local pageSpec

function SoundAlerter:RefreshHitListPage()
    return pageSpec ~= nil and SoundAlerter.Page.RefreshShown(pageSpec, FACTION_TABS)
end

function SoundAlerter:BuildHitListOptions()
    local Page = SoundAlerter.Page
    local spec = Page.Spec({
        key = "HitList",
        title = "Hit List",
        icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath",
        blurb = "Your own list of enemies to watch for, and the global list your faction votes on. Wanted players alert you when they come near or are reported in your zone.",
        get = view,
        set = write,
        defaults = function() return { p = dbDefaults.profile } end,
        summary = summary,
        preview = Preview,
        tabs = {
            { key = "personal", label = "Personal", groups = { "Nemesis", "Players", "Guilds" } },
            { key = "global", label = "Global", groups = { "Wanted" } },
            { key = "hunters", label = "Hunters", groups = { "Hunters", "How takedowns count" } },
            { key = "finder", label = "Enemy Finder", groups = { "Enemy Finder" } },
            { key = "settings", label = "Settings", groups = { "Global list", "Hunting", "Chat and tooltips", "Adding and voting" } },
        },
        rows = {
            Page.Block("Nemesis", NemesisText, false, "Nemesis"),
            Page.Action(NemesisLabel, "Hunt whoever killed you most this week: a strip on screen and a waypoint follow every report of them from your faction.", HuntNemesis, false, "Nemesis"),
            SA_WatchlistView.Row(false, Page, false, "Players"),
            SA_WatchlistView.Row(true, Page, false, "Guilds"),
            Page.Custom(Board.HEIGHT, Board.Build, Board.Update, false, "Wanted"),
            Page.Custom(SA_HitListHunters.HEIGHT, SA_HitListHunters.Build, SA_HitListHunters.Update, false, "Hunters"),
            Page.Block("Takedowns", takedownRules, false, "How takedowns count"),
            Page.Select("p.hitListGlobal", "Global list", "Off hides the global list. View shows it and alerts you for wanted players, without sending anything. View and vote also lets you vote: 3 upvotes and 3 downvotes a day, and your votes are shared with your faction while you play. Your own list is never shared. Needs Global sightings.", MODES, false, "Global list"),
            Page.Playable(Page.Toggle("p.hitListGlobalAlerts", "Alert for wanted players", "Play the Hit List sound and print a line when a player in the global top 50 comes near you or is reported in your zone. Your own list always alerts. Play plays the Hit List sound.", false, "Global list"), playSound),
            Page.Toggle("p.hitListMapIcons", "Wanted players on the maps", "Show wanted players and the player you hunt on the world map and the minimap, even when the other enemy icons are off. Wanted players wear a gold frame, the highest-ranked one a crown, and the player you hunt a red frame that pulses. The world map adds their rank and a line in its corner card. Needs Global sightings.", false, "Global list"),
            Page.Select("p.hitListWantedRange", "Wanted alerts from", "My zone alerts you only for wanted players near you or reported in your zone. Everywhere adds a chat line when one is reported in another zone. Your own list always alerts from everywhere.", RANGES, false, "Global list"),
            Page.Toggle("p.hitListRevenge", "Revenge offers", "After the same player kills you twice in a day in the open world, a card offers to add them to your list, upvote them or hunt them. Never in combat, once per player a day.", false, "Hunting"),
            Page.Toggle("p.hitListKillReports", "Kill reports", "When a wanted player kills you, tell your faction (View and vote only), and show the kills your faction reports in the Global tab, and in chat with Hit List news on.", false, "Hunting"),
            Page.Toggle("p.hitListShareTakedowns", "Share my takedowns", "When you take down a wanted player, claim it for your faction (View and vote only). You show on the Hunters lists with your name, class, race, level and guild, and can be Hunter of the week or Champion of the month. Past champions are passed on to other players too. Off sends nothing and keeps your takedowns on your own Hunters tab.", false, "Hunting"),
            Page.Toggle("p.hitListWaypoint", "Move my waypoint while hunting", "Every new report of the player you hunt moves your map waypoint to them, replacing one you set yourself. Off leaves your waypoint alone; clicking the hunt strip still sets it.", false, "Hunting"),
            Page.Action(StripLabel, "The hunt strip shows who you hunt, where they were last reported and how long ago. Move it here or with the lock displays key binding.", ToggleStrip, false, "Hunting"),
            Page.Action("Reset strip position", "Puts the hunt strip back where it started.", ResetStrip, false, "Hunting"),
            Page.Toggle("p.hitListNews", "Hit List news in chat", "Chat lines for kills by wanted players, takedowns by others, and the weekly and monthly winners. Off keeps them on the Global and Hunters tabs only. Alerts for wanted players and your own takedowns and deaths are not affected.", false, "Chat and tooltips"),
            Page.Toggle("p.hitListTooltips", "Hit List lines in tooltips", "Show hunter ranks, titles and wanted ranks when you point at a player.", false, "Chat and tooltips"),
            Page.Block("How to add", gestures, false, "Adding and voting"),
            Page.Action(FinderLabel, "Search every enemy your faction spotted recently by name, class, race or zone. Right-click a row, or use the buttons under the details, for your Hit List and votes.", ToggleFinder, false, "Enemy Finder"),
            Page.Block("Spotted", FinderCount, false, "Enemy Finder"),
        },
    })
    pageSpec = spec
    local options = Page.Options(spec, "Hit List", "Interface\\Icons\\Ability_Hunter_MarkedForDeath", "Your own list of enemies to watch for, and the global list your faction votes on.", 2.6)
    return Page.Guard(options, "Hit List", "HitList", hitList)
end
