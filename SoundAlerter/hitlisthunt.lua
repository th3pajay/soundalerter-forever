local SoundAlerter = SoundAlerter
local Model = SA_HitListModel
local Plain = SA_COMPAT.Plain
local HitList = SoundAlerter.HitList

HitList.HUNT_TICK = 60
HitList.DEATH_DELAY = 0.5
HitList.CARD_SECONDS = 45
HitList.STRIP_WIDTH = 260
HitList.STRIP_HEIGHT = 38
HitList.STRIP_MARK = 28
HitList.STRIP_Y = 300
HitList.CLOSE = 0.04
HitList.NEARBY = 0.15
HitList.MOVED = 0.02
HitList.SAME = 0.001

local WANTED = { 1, 0.69, 0.23 }
local RED = { 1, 0.16, 0.16 }

local hunt, huntTicker, strip, card, screen, anchor
local deathFrame, cardPending
local lastPoint = {}

local function Say(text)
    SoundAlerter:Print(text)
end

local function Today()
    return SA_GlobalSight.Day(GetServerTime())
end

local function ClassRGB(class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return nil
end

local function ClassName(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return class and names and names[class] or nil
end

local function Zone(mapID)
    local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name ~= "" and info.name or nil
end

local function Safe(text)
    return (tostring(text or ""):gsub("|", "||"))
end

local function PlayerSpot()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local mapID = Plain(C_Map.GetBestMapForUnit("player"))
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then return mapID end
    local x, y = position:GetXY()
    return mapID, Plain(x), Plain(y)
end

HitList.PlayerSpot = PlayerSpot

function HitList.Band(seen, mapID, x, y)
    if not (seen and seen.mapID) then return nil end
    if seen.mapID ~= mapID then return Zone(seen.mapID) or "another zone" end
    local zone = Zone(seen.mapID) or "this zone"
    if not (x and seen.x and seen.y) then return zone end
    local dx, dy = seen.x - x, seen.y - y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance < HitList.CLOSE then return zone .. ", close" end
    if distance < HitList.NEARBY then return zone .. ", nearby" end
    return zone .. ", across the zone"
end

local function Seen()
    return hunt and SoundAlerter.WatchSeen and SoundAlerter:WatchSeen(hunt.key) or nil
end

local function Keep()
    local char = SoundAlerter.db1.char
    if not char then return end
    char.hunt = hunt and { name = hunt.name, class = hunt.class, mapID = lastPoint.mapID, x = lastPoint.x, y = lastPoint.y } or nil
end

local function Waypoint(seen, quiet, again)
    local map = C_Map
    local create = UiMapPoint and UiMapPoint.CreateFromCoordinates
    if not (seen and seen.mapID and seen.x and seen.y and map and map.SetUserWaypoint and create) then return false end
    if not again and lastPoint.mapID == seen.mapID and lastPoint.x and math.abs(lastPoint.x - seen.x) < HitList.MOVED and math.abs(lastPoint.y - seen.y) < HitList.MOVED then return false end
    if map.CanSetUserWaypointOnMap then
        local ok, can = pcall(map.CanSetUserWaypointOnMap, seen.mapID)
        if not (ok and can) then return false end
    end
    local made, point = pcall(create, seen.mapID, seen.x, seen.y)
    local ok, set = false, false
    if made and point then ok, set = pcall(map.SetUserWaypoint, point) end
    if not ok or set == false then return false end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    lastPoint.mapID, lastPoint.x, lastPoint.y = seen.mapID, seen.x, seen.y
    Keep()
    if not quiet then Say("Hunt: waypoint moved to " .. hunt.name .. "'s last spot in " .. (Zone(seen.mapID) or "their zone") .. ".") end
    return true
end

local function OwnWaypoint()
    if not C_Map.GetUserWaypoint then return true end
    local ok, point = pcall(C_Map.GetUserWaypoint)
    local spot = ok and point and point.position
    local x, y = spot and Plain(spot.x), spot and Plain(spot.y)
    if type(x) ~= "number" or type(y) ~= "number" or Plain(point.uiMapID) ~= lastPoint.mapID then return false end
    return math.abs(x - lastPoint.x) < HitList.SAME and math.abs(y - lastPoint.y) < HitList.SAME
end

local function ClearWaypoint()
    if not lastPoint.mapID then return end
    local own = C_Map and C_Map.ClearUserWaypoint and OwnWaypoint()
    lastPoint.mapID, lastPoint.x, lastPoint.y = nil, nil, nil
    if own then pcall(C_Map.ClearUserWaypoint) end
end

local function Guided()
    local db = HitList.db
    return not db or db.hitListWaypoint ~= false
end

local function StripShown()
    local db = HitList.db
    return hunt ~= nil or (db and db.watchlistEnabled and db.hitListLocked == false) or false
end

local function Crisp(view)
    local BarUtils = SoundAlerter.BarUtils
    local ppu = BarUtils:PixelsPerUnit(view.frame)
    if view.ppu == ppu then return end
    view.ppu = ppu
    for text, units in pairs(view.fonts) do BarUtils:CrispFont(text, units, ppu) end
end

local function FillStrip()
    if not strip then return end
    local shown = StripShown()
    strip.frame:SetShown(shown)
    if not shown then return end
    Crisp(strip)
    SA_WantedMark.Set(strip.mark, "hunted", hunt and hunt.class)
    local K = SoundAlerter.Page.Kit
    if not hunt then
        strip.name:SetText("Hunt strip")
        K.Tint(strip.name, K.COLOR.text)
        strip.where:SetText("Drag to move, then click Lock all displays.")
        strip.bar:SetVertexColor(WANTED[1], WANTED[2], WANTED[3], 1)
        return
    end
    local r, g, b = ClassRGB(hunt.class)
    strip.name:SetText(Safe(hunt.name))
    strip.name:SetTextColor(r or 1, g or 1, b or 1)
    strip.bar:SetVertexColor(r or WANTED[1], g or WANTED[2], b or WANTED[3], 1)
    local seen = Seen()
    if seen and seen.at then
        local band = HitList.Band(seen, PlayerSpot())
        strip.where:SetText((band and (Safe(band) .. "  ·  ") or "") .. "reported " .. SA_WatchlistView.Ago(math.max(0, time() - seen.at)))
    else
        strip.where:SetText("No report yet: waiting for your faction to spot them.")
    end
end

local function OpenStripMenu()
    if hunt then HitList:OpenMenu(strip.frame, Safe(hunt.name), hunt.name, hunt.class, { class = hunt.class }, "p") end
end

local function BuildStrip()
    if strip then return strip end
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Button", nil, UIParent)
    frame:SetSize(HitList.STRIP_WIDTH, HitList.STRIP_HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, HitList.STRIP_Y)
    frame:RegisterForClicks("LeftButtonUp")
    local fill = K.Paint(frame, K.BOX.FILL, 0.92)
    fill:SetAllPoints(frame)
    K.Outline(frame, K.COLOR.line)
    local bar = K.Paint(frame, WANTED, 1, "ARTWORK")
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bar:SetWidth(3)
    local mark = SA_WantedMark.New(frame, HitList.STRIP_MARK)
    mark.frame:SetPoint("LEFT", frame, "LEFT", 7, 0)
    local tag = K.Text(frame, 10, RED)
    tag:SetPoint("TOPLEFT", frame, "TOPLEFT", HitList.STRIP_MARK + 12, -6)
    tag:SetText("HUNTING")
    local name = K.Text(frame, 13, K.COLOR.text)
    name:SetPoint("LEFT", tag, "RIGHT", 6, 0)
    name:SetPoint("RIGHT", frame, "RIGHT", -26, 0)
    local where = K.Text(frame, 11, K.COLOR.muted)
    where:SetPoint("TOPLEFT", tag, "BOTTOMLEFT", 0, -4)
    where:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -3)
    local cross = K.Text(close, 13, K.COLOR.muted, "CENTER")
    cross:SetPoint("CENTER", close, "CENTER", 0, 0)
    cross:SetText("x")
    close:SetScript("OnClick", function() HitList:StopHunt() end)
    close:SetScript("OnEnter", function() K.Tint(cross, K.COLOR.text) end)
    close:SetScript("OnLeave", function() K.Tint(cross, K.COLOR.muted) end)
    frame:SetScript("OnClick", function()
        if not hunt then return end
        if not Waypoint(Seen(), false, true) then Say("Hunt: no waypoint for " .. hunt.name .. " yet.") end
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then OpenStripMenu() end
    end)
    frame:SetScript("OnEnter", function()
        if not hunt then return end
        GameTooltip:SetOwner(frame, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Hunting " .. Safe(hunt.name), 1, 1, 1)
        GameTooltip:AddLine("Click: waypoint to their last spot", 0.55, 0.58, 0.64)
        GameTooltip:AddLine("Right-click: Hit List and Stop hunting", 0.55, 0.58, 0.64)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame:Hide()
    strip = { frame = frame, name = name, where = where, bar = bar, mark = mark, fonts = { [tag] = 10, [name] = 13, [where] = 11, [cross] = 13 } }
    screen = SoundAlerter.BarUtils:Anchors()
    anchor = screen:Add(frame, {
        name = "Hunt strip",
        x = 0, y = HitList.STRIP_Y,
        store = SoundAlerter.BarUtils.Keys(function() return HitList.db end, "hitListStrip"),
    })
    anchor:Place()
    return strip
end

local function SyncStrip()
    local db = HitList.db
    if not strip and not StripShown() then return end
    BuildStrip()
    screen:SetLocked(not db or db.hitListLocked ~= false, db and db.watchlistEnabled)
    FillStrip()
end

local function Tick()
    if not hunt then return end
    FillStrip()
end

local function HuntChanged()
    if SoundAlerter.RefreshGlobalMarks then SoundAlerter:RefreshGlobalMarks() end
    if SoundAlerter.RefreshWatched then SoundAlerter:RefreshWatched(true) end
end

function HitList:IsHunting(name)
    if not hunt then return false end
    if name == nil then return true end
    return SA_Watchlist.Covers(hunt.key, SA_Watchlist.Normalize(name, false))
end

function HitList:Hunting()
    return hunt
end

function HitList:StopHunt(quiet)
    if not hunt then return nil end
    local name = hunt.name
    hunt = nil
    if huntTicker then huntTicker:Cancel() end
    huntTicker = nil
    ClearWaypoint()
    Keep()
    SyncStrip()
    HuntChanged()
    if not quiet then Say("Stopped hunting " .. name .. ".") end
    return "stopped"
end

function HitList:Hunt(name, class)
    local display = Model.Display("p", name)
    if not display or not Model.Valid("p", display) then
        Say("That name cannot be hunted.")
        return nil
    end
    local db = self.db
    if not (db and db.watchlistEnabled) then
        Say("The Hit List is off: turn it on under /sa -> Hit List.")
        return nil
    end
    if self:IsHunting(display) then return self:StopHunt() end
    if not SA_HitMatch.Of(nil, display) then
        SoundAlerter:ToggleWatchName(display, Model.CLASSES[class] and { class = class } or nil)
    end
    local entry = self:Global(display)
    hunt = { name = display, key = SA_Watchlist.Normalize(display, false), class = Model.CLASSES[class] and class or (entry and entry.class) or nil }
    local seen = Seen()
    if seen and Model.CLASSES[seen.class] then hunt.class = seen.class end
    ClearWaypoint()
    Keep()
    if not huntTicker then huntTicker = C_Timer.NewTicker(HitList.HUNT_TICK, Tick) end
    SyncStrip()
    HuntChanged()
    local guided = Guided()
    if guided then Waypoint(seen, true) end
    Say("Hunting " .. display .. (guided and ". The strip and waypoint follow every report from your faction; right-click the strip to stop." or ". The strip follows every report from your faction; click it for a waypoint, right-click it to stop."))
    return "hunting"
end

local resumed = false

local function Resume(on)
    resumed = true
    local char = SoundAlerter.db1.char
    local saved = on and char and char.hunt
    local display = type(saved) == "table" and type(saved.name) == "string" and Model.Display("p", saved.name)
    if display and Model.Valid("p", display) then
        hunt = { name = display, key = SA_Watchlist.Normalize(display, false), class = Model.CLASSES[saved.class] and saved.class or nil }
        lastPoint.mapID, lastPoint.x, lastPoint.y = saved.mapID, saved.x, saved.y
        if not (lastPoint.mapID and lastPoint.x and lastPoint.y and C_Map and OwnWaypoint()) then
            lastPoint.mapID, lastPoint.x, lastPoint.y = nil, nil, nil
        end
        huntTicker = C_Timer.NewTicker(HitList.HUNT_TICK, Tick)
    end
    Keep()
end

function HitList:OnTrail(key)
    if not hunt or not SA_Watchlist.Covers(hunt.key, key) then return end
    FillStrip()
    if Guided() then Waypoint(Seen(), false) end
end

local function UnitTargetsMe(unit)
    local token = SA_TargetToken and SA_TargetToken[unit] or (unit .. "target")
    local gate = C_Secrets and C_Secrets.ShouldUnitComparisonBeSecret
    if gate then
        local ok, secret = pcall(gate, token, "player")
        if not ok or secret then return false end
    end
    local ok, same = pcall(UnitIsUnit, token, "player")
    return ok and Plain(same) == true
end

local function Candidate(unit)
    if not SA_EnemyUnit.IsEnemyPlayer(unit) then return nil end
    local who = SA_EnemyUnit.Read(unit)
    if not who.full then return nil end
    return who.full, who.class
end

function HitList.Likely()
    local best, bestClass
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for _, plate in ipairs(plates) do
                local unit = plate.namePlateUnitToken
                if unit and UnitTargetsMe(unit) then
                    local name, class = Candidate(unit)
                    if name then
                        if Plain(UnitAffectingCombat(unit)) == true then return name, class end
                        if not best then best, bestClass = name, class end
                    end
                end
            end
        end
    end
    if best then return best, bestClass end
    if UnitTargetsMe("target") then return Candidate("target") end
    return nil
end

local function GuidClass(guid)
    if not GetPlayerInfoByGUID then return nil end
    local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
    return ok and Plain(class) or nil
end

local PLAYER_FLAG = 0x400

local function PlayerSource(event)
    local guid = Plain(event.sourceGUID)
    if type(guid) == "string" then return guid:find("^Player%-") ~= nil, guid end
    local flags = Plain(event.sourceFlags)
    return type(flags) == "number" and bit and bit.band(flags, PLAYER_FLAG) ~= 0 or false, nil
end

local function FullKiller(name, guid, likely)
    local display = Model.Display("p", name)
    if not display or Model.Main(display) then return display end
    local key = display:lower()
    local sights = guid and SoundAlerter.GlobalSightStore and SoundAlerter:GlobalSightStore()
    local record = sights and sights.records[guid]
    for _, full in ipairs({ record and record.name or display, likely or display }) do
        if full ~= display and Model.Main(full:lower()) == key then return full end
    end
    return display
end

HitList.FullKiller = FullKiller

function HitList.FromRecap(events)
    if type(events) ~= "table" then return nil end
    local name, class, newest, from
    local own, ownFull = Plain((UnitName("player"))), SA_EnemyUnit.Name("player")
    for index = 1, #events do
        local event = events[index]
        if type(event) == "table" then
            local source, at = Plain(event.sourceName), Plain(event.timestamp) or 0
            if type(source) == "string" and source ~= "" and source ~= own and Model.Display("p", source) ~= ownFull and type(at) == "number" and (not newest or at > newest) then
                local player, guid = PlayerSource(event)
                if player then name, class, newest, from = source, guid and GuidClass(guid) or nil, at, guid end
            end
        end
    end
    return name, class, from
end

local function Recap()
    local recap = C_DeathRecap
    if not (recap and recap.GetRecapEvents) then return nil end
    local ok, name, class, guid = pcall(function() return HitList.FromRecap(Plain(recap.GetRecapEvents())) end)
    if not ok then return nil end
    return name, class, guid
end

local function InInstance()
    return SA_ZoneKind.InInstance() == true
end

HitList.InInstance = InInstance

local function Ordinal(count)
    if count == 2 then return "twice" end
    return count .. " times"
end

local function HideCard()
    cardPending = nil
    if card then card.frame:Hide() end
    if deathFrame then deathFrame:UnregisterEvent("PLAYER_REGEN_ENABLED") end
end

local function CardButton(parent, label, onClick)
    local K = SoundAlerter.Page.Kit
    local button = K.MakeButton(parent, label, onClick)
    button.frame:SetHeight(20)
    return button
end

local function Relabel(button, text, enabled)
    local K = SoundAlerter.Page.Kit
    if button.label:GetText() ~= text then
        button.label:SetText(text)
        button.frame:SetWidth(math.max(56, button.label:GetStringWidth() + 18))
    end
    button.frame:SetEnabled(enabled ~= false)
    K.Tint(button.label, enabled ~= false and K.COLOR.text or K.COLOR.muted)
end

local function FillCard()
    local offer = card and card.offer
    if not offer then return end
    Relabel(card.mine, HitList:OnMyList("p", offer.name) and "Remove from my list" or "Add to my list")
    Relabel(card.up, HitList:MyVote("p", offer.name) > 0 and "Remove upvote" or "Upvote", HitList:VoteNote() == nil)
    Relabel(card.hunt, HitList:IsHunting(offer.name) and "Stop hunting" or "Hunt")
end

local function BuildCard()
    if card then return card end
    BuildStrip()
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(HitList.STRIP_WIDTH + 60, 66)
    frame:SetFrameStrata("MEDIUM")
    frame:SetPoint("TOP", strip.frame, "BOTTOM", 0, -6)
    frame:EnableMouse(true)
    local fill = K.Paint(frame, K.BOX.FILL, 0.95)
    fill:SetAllPoints(frame)
    K.Outline(frame, RED)
    local title = K.Text(frame, 12, K.COLOR.text)
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -8)
    title:SetPoint("RIGHT", frame, "RIGHT", -26, 0)
    local sub = K.Text(frame, 11, K.COLOR.muted)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    local cross = K.Text(close, 13, K.COLOR.muted, "CENTER")
    cross:SetPoint("CENTER", close, "CENTER", 0, 0)
    cross:SetText("x")
    close:SetScript("OnClick", HideCard)
    card = { frame = frame, title = title, sub = sub }
    card.mine = CardButton(frame, "Add to my list", function()
        HitList:TogglePersonal("p", card.offer.name, card.offer.record)
        FillCard()
    end)
    card.up = CardButton(frame, "Upvote", function()
        HitList:Toggle("p", card.offer.name, card.offer.class, 1)
        FillCard()
    end)
    card.hunt = CardButton(frame, "Hunt", function()
        HitList:Hunt(card.offer.name, card.offer.class)
        FillCard()
    end)
    card.fonts = { [title] = 12, [sub] = 11, [cross] = 13, [card.mine.label] = 11, [card.up.label] = 11, [card.hunt.label] = 11 }
    card.mine.frame:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 8)
    card.up.frame:SetPoint("LEFT", card.mine.frame, "RIGHT", 6, 0)
    card.hunt.frame:SetPoint("LEFT", card.up.frame, "RIGHT", 6, 0)
    frame:Hide()
    return card
end

local function ShowCard(offer)
    if InCombatLockdown() then
        cardPending = offer
        if deathFrame then deathFrame:RegisterEvent("PLAYER_REGEN_ENABLED") end
        return
    end
    BuildCard()
    Crisp(card)
    card.offer = offer
    local r, g, b = ClassRGB(offer.class)
    local colored = r and string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), Safe(offer.name)) or Safe(offer.name)
    card.title:SetText(colored .. " killed you " .. Ordinal(offer.today) .. " today" .. (offer.likely and " (likely)" or ""))
    local zone = Zone(offer.mapID)
    card.sub:SetText(string.format("%s%s%d this week. Get even?", ClassName(offer.class) and (ClassName(offer.class) .. "  ·  ") or "", zone and (Safe(zone) .. "  ·  ") or "", offer.week))
    FillCard()
    card.frame:Show()
    local shown = card.offer
    C_Timer.After(HitList.CARD_SECONDS, function()
        if card.offer == shown then HideCard() end
    end)
end

function HitList:Died(name, class, likely)
    local data = self:Local()
    if not data or not name then return nil end
    local mapID, x, y = PlayerSpot()
    local day = Today()
    local killer, today, week = Model.AddDeath(data, name, class, day, time(), mapID, x, y, likely)
    if not killer then return nil end
    self:Touch()
    local listed = SA_HitMatch.Of(nil, killer.name)
    if listed and mapID then SoundAlerter:NoteSpot(killer.name, killer.class, mapID, x, y, time()) end
    if listed then
        Say(string.format("%s %s killed you%s%s.", listed == "global" and "|cffFFB03BWanted|r" or "|cffFF7D0AHit List:|r", killer.name, likely and " (likely)" or "", today > 1 and (" (" .. Ordinal(today) .. " today)") or ""))
    end
    if not likely then self:ReportKill(killer.name, killer.class, mapID, x, y) end
    local db = self.db
    if db and db.hitListRevenge ~= false and Model.Offer(data, killer.name, day, today) then
        ShowCard({ name = killer.name, class = killer.class, record = { class = killer.class, mapID = mapID, fx = x, fy = y }, today = today, week = week, mapID = mapID, likely = likely })
    end
    return killer, today, week
end

local function OnEvent(_, event)
    if event == "PLAYER_DEAD" then
        if InInstance() then return end
        local likelyName, likelyClass = HitList.Likely()
        C_Timer.After(HitList.DEATH_DELAY, function()
            if InInstance() then return end
            local name, class, guid = Recap()
            if name then
                HitList:Died(FullKiller(name, guid, likelyName), class, false)
            elseif likelyName then
                HitList:Died(likelyName, likelyClass, true)
            end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        deathFrame:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local offer = cardPending
        cardPending = nil
        if offer then ShowCard(offer) end
    end
end

function HitList:Nemesis()
    local data = self:Local()
    if not data then return nil, 0 end
    return Model.Nemesis(data, Today())
end

function HitList:DeathsBy(name)
    local data = self:Local()
    if not data then return 0, 0 end
    return Model.Deaths(data, name, Today())
end

function HitList:HuntUnit()
    local name, class = Candidate("target")
    if name then return self:Hunt(name, class) end
    if hunt then return self:StopHunt() end
    for _, entry in ipairs(self:Ranked()) do
        if entry.kind == "p" and (entry.score or 0) > 0 then return self:Hunt(entry.name, entry.class) end
    end
    Say("Target an enemy player to hunt them; the global list has no one wanted yet.")
    return nil
end

function HitList:IsLocked()
    local db = self.db
    return not db or db.hitListLocked ~= false
end

function HitList:SetLocked(locked)
    if not self.db then return end
    self:SetSetting("hitListLocked", locked and true or false)
end

function HitList:ResetStrip()
    BuildStrip()
    screen:Reset()
end

function HitList:ApplyHunt(changedKey)
    local db = self.db
    local on = db and db.watchlistEnabled
    if on and not deathFrame then
        deathFrame = CreateFrame("Frame")
        deathFrame:SetScript("OnEvent", OnEvent)
    end
    if deathFrame then
        if on then deathFrame:RegisterEvent("PLAYER_DEAD") else deathFrame:UnregisterEvent("PLAYER_DEAD") end
    end
    if not on then
        HideCard()
        if hunt then self:StopHunt(true) end
    end
    if changedKey == nil and not resumed then Resume(on) end
    if changedKey == "hitListWaypoint" and hunt then
        if Guided() then Waypoint(Seen(), true) else ClearWaypoint() end
    end
    if changedKey == nil or changedKey == "watchlistEnabled" or changedKey == "hitListLocked" then
        SyncStrip()
        if anchor and changedKey == nil then anchor:Place() end
    end
end
