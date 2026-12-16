local SoundAlerter = SoundAlerter
local Kit = SA_PvPKit
local Catalog, Sources, Rules = Kit.Catalog, Kit.Sources, Kit.Rules
local Plain = SA_COMPAT.Plain

local PvPKit = {}

local ICON = "Interface\\Icons\\INV_Misc_Bomb_08"
local CIRCLE = "Interface\\AddOns\\SoundAlerter\\Textures\\circle"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local STRIP_MAX = 8
local SLOT_SIZE = 30
local SLOT_GAP = 3
local ACCENT = { 1, 0.49, 0.04 }
local WARN = { 1, 0.7, 0.28 }
local GOLD = { 1, 0.83, 0.42 }
local LOW = { 1, 0.42, 0.35 }
local BLACK = { 0, 0, 0 }
local INSTANCE = { 0.71, 0.42, 1 }
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
local EFFECT_COLOR = {
    stun = { 1, 0.42, 0.35 }, incap = { 0.78, 0.55, 1 }, root = { 0.37, 0.82, 0.54 }, fear = { 0.69, 0.48, 0.31 },
    silence = { 0.44, 0.71, 1 }, charm = { 1, 0.48, 0.78 }, disarm = { 0.88, 0.75, 0.38 }, slow = { 0.5, 0.84, 0.82 },
}
local PAGE_KEYS = { sortKey = true, sortDesc = true, search = true, tooltip = true, ["filters.effect"] = true, ["filters.anyone"] = true,
    ["filters.players"] = true, ["filters.known"] = true, ["filters.maps"] = true, ["filters.bags"] = true }

local counts, worn, carried = {}, {}, {}
local readCount, readEquipped, readCooldown
local frame

PvPKit.stats = { bagReads = 0, bagMs = 0, bagMax = 0, cooldownEvents = 0, cooldownReads = 0, cooldownSets = 0, tooltips = 0, tooltipLines = 0 }
local stats = PvPKit.stats

local function Clock()
    return debugprofilestop and debugprofilestop() or 0
end

local function Want(event, on)
    if not frame then return end
    if on then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
end

local function ItemName(id)
    local name = SA_COMPAT.ItemName(id)
    if type(name) == "string" and name ~= "" then return name end
    local item = Catalog.Item(id)
    return item and item.name or tostring(id)
end

local function ItemIcon(id)
    local _, icon = SA_COMPAT.ItemBasics(id)
    return icon or ICON
end

function PvPKit:GetSettings()
    return self.db
end

function PvPKit:Counts()
    return counts, worn
end

function PvPKit:ReadCounts()
    local started = Clock()
    local ids = Catalog.KitIDs()
    for i = 1, #ids do
        local id = ids[i]
        local value = readCount and Plain(readCount(id)) or 0
        counts[id] = type(value) == "number" and value or 0
        local item = Catalog.Item(id)
        if item.slot ~= "" and readEquipped then
            worn[id] = Plain(readEquipped(id)) == true
        end
    end
    local n = 0
    for i = 1, #ids do
        local id = ids[i]
        if counts[id] > 0 or worn[id] then
            n = n + 1
            carried[n] = id
        end
    end
    for i = #carried, n + 1, -1 do carried[i] = nil end
    self.version = (self.version or 0) + 1
    local ms = Clock() - started
    stats.bagReads, stats.bagMs = stats.bagReads + 1, stats.bagMs + ms
    if ms > stats.bagMax then stats.bagMax = ms end
    return n
end

function PvPKit:CarriedIDs()
    return carried
end

function PvPKit:StripShown()
    local menu = SoundAlerter.TrinketMenu
    if not (menu and menu.KitShown) then return false end
    return menu:KitShown()
end

local PAGE_READ_GAP = 2

function PvPKit:PageCounts()
    if self.bagsLive then return false end
    local now = GetTime and GetTime() or 0
    if self.pageRead and now - self.pageRead < PAGE_READ_GAP then return false end
    self.pageRead = now
    self:ReadCounts()
    return true
end

local function NewSlot(parent)
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetSize(SLOT_SIZE, SLOT_SIZE)
    local edge = slot:CreateTexture(nil, "BACKGROUND")
    edge:SetTexture(FLAT)
    edge:SetPoint("TOPLEFT", slot, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 1, -1)
    edge:SetVertexColor(0, 0, 0, 1)
    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(slot)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local cooldown = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
    cooldown:SetAllPoints(slot)
    local count = slot:CreateFontString(nil, "OVERLAY")
    SA_COMPAT.SetFont(count, 11, "")
    count:SetShadowOffset(1, -1)
    count:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -1, 1)
    count:SetJustifyH("RIGHT")
    slot:EnableMouse(true)
    slot:SetScript("OnEnter", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) else GameTooltip:SetText(ItemName(self.id), 1, 1, 1) end
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return { frame = slot, edge = edge, icon = icon, cooldown = cooldown, count = count }
end

function PvPKit:BuildStrip()
    if self.strip then return self.strip end
    local _, bar = self:StripShown()
    if not bar then return nil end
    local strip = CreateFrame("Frame", "SoundAlerterPvPKitStrip", bar)
    strip:Hide()
    self.strip = strip
    self.slots, self.slotLook, self.slotCount = {}, false, 0
    return strip
end

function PvPKit:PlaceSlots(count)
    local size, horizontal = SoundAlerter.TrinketMenu:MountKit(self.strip, count, SLOT_GAP)
    local look = horizontal and size or -size
    if self.slotLook == look and self.slotCount >= count then return end
    self.slotLook, self.slotCount = look, count
    local step = size + SLOT_GAP
    for i = 1, count do
        local frame = self.slots[i].frame
        frame:SetSize(size, size)
        frame:ClearAllPoints()
        if horizontal then
            frame:SetPoint("TOPLEFT", self.strip, "TOPLEFT", (i - 1) * step, 0)
        else
            frame:SetPoint("TOPLEFT", self.strip, "TOPLEFT", 0, -(i - 1) * step)
        end
    end
end

function PvPKit:RefreshStrip()
    local db = self.db
    local want = db ~= nil and #carried > 0 and self:StripShown()
    local strip = want and self:BuildStrip() or self.strip
    if not strip then return false end
    if not want then
        strip:Hide()
        SoundAlerter.TrinketMenu:MountKit(strip, 0, SLOT_GAP)
        Want("BAG_UPDATE_COOLDOWN", false)
        return false
    end
    local shown = math.min(#carried, STRIP_MAX)
    for i = 1, shown do
        local slot = self.slots[i]
        if not slot then
            slot = NewSlot(strip)
            self.slots[i] = slot
            self.slotCount = 0
        end
        local id = carried[i]
        local item = Catalog.Item(id)
        if slot.id ~= id then
            slot.id = id
            slot.start, slot.duration = nil, nil
            slot.icon:SetTexture(ItemIcon(id))
        end
        slot.count:SetText(counts[id] > 1 and tostring(counts[id]) or "")
        local low = item.shared and counts[id] <= db.restockAt
        local edge = low and LOW or BLACK
        slot.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
        slot.frame:Show()
    end
    for i = shown + 1, #self.slots do
        self.slots[i].id = nil
        self.slots[i].frame:Hide()
    end
    self:PlaceSlots(shown)
    strip:Show()
    Want("BAG_UPDATE_COOLDOWN", true)
    self:RefreshCooldowns()
    return true
end

function PvPKit:RefreshCooldowns()
    if not (self.strip and self.strip:IsShown() and readCooldown) then return 0 end
    stats.cooldownEvents = stats.cooldownEvents + 1
    local reads = 0
    local sharedStart, sharedDuration
    for i = 1, #self.slots do
        local slot = self.slots[i]
        local id = slot.id
        if id then
            local item = Catalog.Item(id)
            local start, duration
            if item.shared and sharedStart ~= nil then
                start, duration = sharedStart, sharedDuration
            else
                start, duration = readCooldown(id)
                reads = reads + 1
                if item.shared then sharedStart, sharedDuration = start or 0, duration or 0 end
            end
            if not (type(start) == "number" and type(duration) == "number" and duration > 1.5) then start, duration = 0, 0 end
            if slot.start ~= start or slot.duration ~= duration then
                slot.start, slot.duration = start, duration
                stats.cooldownSets = stats.cooldownSets + 1
                if duration > 0 then slot.cooldown:SetCooldown(start, duration) else slot.cooldown:Clear() end
            end
        end
    end
    stats.cooldownReads = stats.cooldownReads + reads
    return reads
end

function PvPKit:SharedLockout(now)
    for i = 1, #carried do
        local item = Catalog.Item(carried[i])
        if item.shared and readCooldown then
            local start, duration = readCooldown(item.id)
            return Rules.Lockout(start, duration, now)
        end
    end
    return 0
end

local function ReadQueue(out)
    local n = 0
    if GetMaxBattlefieldID and GetBattlefieldStatus then
        local ok, limit = pcall(GetMaxBattlefieldID)
        limit = ok and Plain(limit) or nil
        if type(limit) == "number" then
            for index = 1, limit do
                local readable, status = pcall(GetBattlefieldStatus, index)
                n = n + 1
                out[n] = readable and Plain(status) or "none"
            end
        end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out
end

function PvPKit:CheckQueue()
    local db = self.db
    if not (db and db.restock) then return false end
    if not Rules.NewlyQueued(self.known, ReadQueue(self.statuses)) then return false end
    self:ReadCounts()
    local low, n = Rules.Low(counts, db.restockAt, self.low)
    if n == 0 then return false end
    local addon = self.addon
    local emitter = addon and addon.Emitter
    if emitter and not emitter:Open("notice") then return false end
    if addon and addon.Print then addon:Print("|cffFF7D0APvP Kit|r: " .. Rules.RestockLine(low, n, counts, ItemName)) end
    return true
end

function PvPKit:Waypoint(spot)
    local map = C_Map
    local create = UiMapPoint and UiMapPoint.CreateFromCoordinates
    if not (map and map.SetUserWaypoint and create) then return false, "Waypoints are not available on this client." end
    local mapID, x, y, label = Sources.Point(spot)
    if map.CanSetUserWaypointOnMap then
        local ok, can = pcall(map.CanSetUserWaypointOnMap, mapID)
        if not (ok and can) then return false, "The game allows no waypoint in " .. spot.zone .. "." end
    end
    local made, point = pcall(create, mapID, x, y)
    local ok, set = false, false
    if made and point then ok, set = pcall(map.SetUserWaypoint, point) end
    if not ok or set == false then return false, "The waypoint could not be placed." end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    return true, string.format("Waypoint set: %s, %s (%d, %d).", label, spot.zone, spot.x, spot.y)
end

function PvPKit:SetWaypoint(spot)
    local ok, message = self:Waypoint(spot)
    local addon = self.addon
    if addon and addon.Print then addon:Print("|cffFF7D0APvP Kit|r: " .. message) end
    return ok
end

local function AddLines(tooltip, id)
    local db = PvPKit.db
    if not (db and db.tooltip) then return 0 end
    id = Plain(id)
    if type(id) ~= "number" then return 0 end
    stats.tooltips = stats.tooltips + 1
    local lines = Catalog.Lines(id)
    if not lines then return 0 end
    for i = 1, #lines do tooltip:AddLine(lines[i], ACCENT[1], ACCENT[2], ACCENT[3]) end
    stats.tooltipLines = stats.tooltipLines + #lines
    return #lines
end
PvPKit.AddLines = AddLines

local function OnTooltipItem(tooltip)
    if not (PvPKit.db and PvPKit.db.tooltip) then return end
    if not tooltip.GetItem then return end
    local _, link = tooltip:GetItem()
    link = Plain(link)
    if type(link) ~= "string" then return end
    local id = tonumber(link:match("item:(%d+)"))
    if id then AddLines(tooltip, id) end
end

function PvPKit:HookTooltip()
    if self.hookPath then return self.hookPath end
    local item = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and item then
        TooltipDataProcessor.AddTooltipPostCall(item, function(tooltip, data)
            if data then AddLines(tooltip, data.id) end
        end)
        self.hookPath = "processor"
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
        self.hookPath = "script"
    else
        self.hookPath = "none"
    end
    return self.hookPath
end

function PvPKit:ApplyEvents()
    local db = self.db
    local strip = db ~= nil and self:StripShown() or false
    local restock = db ~= nil and db.restock == true
    local bags = strip or restock
    self.bagsLive = bags
    Want("BAG_UPDATE_DELAYED", bags)
    Want("PLAYER_EQUIPMENT_CHANGED", strip)
    Want("UPDATE_BATTLEFIELD_STATUS", restock)
    Want("PLAYER_ENTERING_WORLD", bags)
    return bags
end

function PvPKit:MenuChanged()
    if not self.db or not frame then return end
    local was = self.bagsLive
    if self:ApplyEvents() and not was then self:ReadCounts() end
    self:RefreshStrip()
end

function PvPKit:OnEvent(event)
    if event == "BAG_UPDATE_COOLDOWN" then
        self:RefreshCooldowns()
    elseif event == "UPDATE_BATTLEFIELD_STATUS" then
        self:CheckQueue()
    else
        self:ReadCounts()
        self:RefreshStrip()
    end
end

function PvPKit:Apply(key)
    if not self.db or not frame then return end
    if key and PAGE_KEYS[key] then return end
    if self:ApplyEvents() then self:ReadCounts() end
    self:RefreshStrip()
end

function PvPKit:Initialize()
    if self.initialized then return end
    readCount = C_Item and C_Item.GetItemCount
    readEquipped = C_Item and C_Item.IsEquippedItem
    readCooldown = SA_COMPAT.ItemCooldown
    frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event) PvPKit:OnEvent(event) end)
    self.frame = frame
    self.known, self.statuses, self.low = {}, {}, {}
    self:HookTooltip()
    local function MenuChanged() PvPKit:MenuChanged() end
    SA_Modules.OnEnabledChanged(function(key)
        if key == nil or key == "TrinketMenu" then MenuChanged() end
    end)
    local menu = SoundAlerter.TrinketMenu
    if menu and menu.WatchKit then menu:WatchKit(MenuChanged) end
    self.initialized = true
end

local function pvpKit()
    return SoundAlerter.PvPKit
end

local TABS = {
    { key = "catalog", label = "Catalog", groups = { "Filter", "Items", "Where to farm" } },
    { key = "kit", label = "My kit", groups = { "Carried", "Kit strip", "Restock" } },
    { key = "rules", label = "Rules", groups = { "Cooldowns", "Diminishing returns" } },
    { key = "alerts", label = "Alerts", groups = { "Voice", "Enemy explosives" } },
}

local COLUMN_LABEL = { name = "Item", effect = "Effect", dur = "Dur", radius = "Radius", cd = "Cooldown", use = "Skill", src = "How to get" }
local COLUMN_GAP = 10
local MAP_ROOM = 34
local NAME_LEFT = 26
local NAME_MIN = 120
local ROW_HEIGHT = 20
local HEADER_HEIGHT = 22
local farmView

local function Seconds(value)
    if value >= 60 and value % 60 == 0 then return (value / 60) .. " min" end
    return string.format("%g s", value)
end

local function CooldownText(item)
    if item.proc then return "proc" end
    return Seconds(item.cd)
end

local function CellText(item, column)
    if column == "effect" then return Kit.EFFECT_LABEL[item.effect] end
    if column == "dur" then return Seconds(item.dur) end
    if column == "radius" then return item.radius > 0 and (item.radius .. " yd") or "1" end
    if column == "cd" then return CooldownText(item) end
    if column == "use" then return item.useRank > 0 and ("Eng " .. item.useRank) or "-" end
    return Kit.KIND_LABEL[item.kind]
end

local function FilterQuery(state, settings)
    local query = state.query
    local filters = settings.filters
    query.effect = filters.effect
    query.anyone, query.players, query.known, query.maps, query.bags = filters.anyone, filters.players, filters.known, filters.maps, filters.bags
    query.text = settings.search or ""
    query.sortKey, query.sortDesc = settings.sortKey, settings.sortDesc
    return query
end

local QUERY_FIELDS = { "effect", "anyone", "players", "known", "maps", "bags", "text", "sortKey", "sortDesc" }

local function QueryChanged(state, query, version)
    local last = state.last
    local changed = last.version ~= version
    for _, field in ipairs(QUERY_FIELDS) do
        if last[field] ~= query[field] then
            changed = true
            last[field] = query[field]
        end
    end
    last.version = version
    return changed
end

local function NewHeader(state, parent, column)
    local Page = SoundAlerter.Page
    local K = Page.Kit
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(HEADER_HEIGHT)
    local label = K.Text(button, 10.5, K.COLOR.muted)
    label:SetPoint("LEFT", button, "LEFT", 0, 0)
    button:SetScript("OnClick", function()
        local active = pvpKit()
        if not active or not active.db then return end
        local key, desc = Catalog.NextSort(column, active.db.sortKey, active.db.sortDesc)
        active:SetSetting("sortKey", key)
        active:SetSetting("sortDesc", desc)
        state.page:Refresh()
    end)
    button:SetScript("OnEnter", function(self) K.ShowTip(self, "Sort by " .. COLUMN_LABEL[column], "Click: ascending, again: descending, a third time: the default order.") end)
    button:SetScript("OnLeave", K.HideTip)
    return { frame = button, label = label, column = column }
end

local function NewRow(state, parent)
    local K = SoundAlerter.Page.Kit
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(ROW_HEIGHT)
    local fill = K.Paint(button, K.COLOR.card)
    fill:SetAllPoints(button)
    local tint = K.Paint(button, K.COLOR.line, 0.6, "BORDER")
    tint:SetAllPoints(button)
    tint:Hide()
    local selected = K.Paint(button, ACCENT, 1, "ARTWORK")
    selected:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    selected:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    selected:SetWidth(2)
    selected:Hide()
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", button, "LEFT", 4, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local row = { frame = button, tint = tint, selected = selected, icon = icon, cells = {} }
    row.name = K.Text(button, 12, K.COLOR.text)
    row.name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    for _, column in ipairs(Kit.COLUMNS) do
        if column ~= "name" then row.cells[column] = K.Text(button, 11, K.COLOR.text) end
    end
    local mapButton = CreateFrame("Button", nil, button)
    mapButton:SetSize(34, ROW_HEIGHT)
    mapButton:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    row.map = K.Text(mapButton, 10.5, GOLD, "RIGHT")
    row.map:SetPoint("RIGHT", mapButton, "RIGHT", -4, 0)
    local underline = K.Paint(mapButton, GOLD, 1, "ARTWORK")
    underline:SetHeight(1)
    underline:SetPoint("TOPLEFT", row.map, "BOTTOMLEFT", 0, -1)
    underline:SetPoint("TOPRIGHT", row.map, "BOTTOMRIGHT", 0, -1)
    underline:Hide()
    mapButton:SetScript("OnClick", function()
        local active = pvpKit()
        if not (active and row.id and Sources.Of(row.id)) then return end
        active.selected = row.id
        active.zone = nil
        state.page:Refresh()
        if farmView then state.page:Reveal(farmView, 30) end
    end)
    mapButton:SetScript("OnEnter", function(self) K.ShowTip(self, "Farm map", "Show where to get this item, with a Set waypoint button for each spot.") end)
    mapButton:SetScript("OnLeave", K.HideTip)
    SA_MenuFX.Hover(mapButton, underline)
    row.mapButton = mapButton
    button:SetScript("OnClick", function()
        if not row.id then return end
        if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
            local _, link = GetItemInfo(row.id)
            if link then ChatEdit_InsertLink(link) end
            return
        end
        local active = pvpKit()
        if active then
            active.selected = row.id
            active.zone = nil
        end
        state.page:Refresh()
    end)
    SA_MenuFX.Hover(button, tint)
    return row
end

local function MeasureColumns(state)
    local K = SoundAlerter.Page.Kit
    local cell = K.Text(state.frame, 11, K.COLOR.text)
    local head = K.Text(state.frame, 10.5, K.COLOR.muted)
    cell:Hide()
    head:Hide()
    local natural = {}
    for _, column in ipairs(Kit.COLUMNS) do
        if column ~= "name" then
            head:SetText(COLUMN_LABEL[column] .. " v")
            local widest = head:GetStringWidth()
            for _, item in ipairs(Catalog.All()) do
                cell:SetText(CellText(item, column))
                widest = math.max(widest, cell:GetStringWidth())
            end
            natural[column] = math.ceil(widest) + COLUMN_GAP + (column == "src" and MAP_ROOM or 0)
        end
    end
    return natural
end

local function PlaceColumns(state, width)
    if state.width == width then return end
    state.width = width
    state.natural = state.natural or MeasureColumns(state)
    local fixed = 0
    for _, w in pairs(state.natural) do fixed = fixed + w end
    local room = width - NAME_LEFT - NAME_MIN
    local scale = fixed > room and math.max(0.5, room / fixed) or 1
    local right = width
    local x, widths = {}, {}
    for i = #Kit.COLUMNS, 2, -1 do
        local column = Kit.COLUMNS[i]
        widths[column] = math.floor(state.natural[column] * scale)
        right = right - widths[column]
        x[column] = right
    end
    state.nameWidth = math.max(60, right - NAME_LEFT - 4)
    for _, header in ipairs(state.headers) do
        header.frame:ClearAllPoints()
        if header.column == "name" then
            header.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", NAME_LEFT, 0)
            header.frame:SetWidth(state.nameWidth)
        else
            header.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", x[header.column], 0)
            header.frame:SetWidth(widths[header.column] - 4)
        end
    end
    state.x, state.widths = x, widths
    for _, row in ipairs(state.rows) do row.placed = nil end
end

local function PlaceRow(state, row)
    if row.placed == state.width then return end
    row.placed = state.width
    row.name:SetWidth(state.nameWidth)
    for column, cell in pairs(row.cells) do
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", row.frame, "LEFT", state.x[column], 0)
        cell:SetWidth(state.widths[column] - (column == "src" and MAP_ROOM or 4))
    end
end

local function BindRow(row, item, selectedId)
    local K = SoundAlerter.Page.Kit
    if row.id ~= item.id then
        row.id = item.id
        row.icon:SetTexture(ItemIcon(item.id))
        row.name:SetText(ItemName(item.id))
        local q = QUALITY[item.quality] or QUALITY[1]
        row.name:SetTextColor(q[1], q[2], q[3])
        local cells = row.cells
        for column, cell in pairs(cells) do cell:SetText(CellText(item, column)) end
        local color = EFFECT_COLOR[item.effect]
        cells.effect:SetTextColor(color[1], color[2], color[3])
        K.Tint(cells.cd, item.shared and WARN or K.COLOR.text)
        K.Tint(cells.src, (item.kind == "none" or item.kind == "gone") and K.COLOR.muted or K.COLOR.text)
        row.map:SetText(item.spots and "Map" or "")
        row.mapButton:SetShown(item.spots ~= nil)
    end
    row.selected:SetShown(item.id == selectedId)
end

local Table = {}

function Table.build(parent, page)
    local state = { frame = parent, page = page, query = {}, last = {}, out = {}, headers = {}, rows = {}, sorts = 0 }
    for _, column in ipairs(Kit.COLUMNS) do state.headers[#state.headers + 1] = NewHeader(state, parent, column) end
    local K = SoundAlerter.Page.Kit
    state.legend = K.Text(parent, 10.5, K.COLOR.muted)
    state.legend:SetText("Orange cooldown = shared 60 s with all throwables. Radius 1 = one target. Skill = Engineering needed to use it. Shift-click to link.")
    state.empty = K.Text(parent, 12, K.COLOR.muted)
    state.empty:SetText("No items match these filters.")
    state.empty:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -(HEADER_HEIGHT + 6))
    return state
end

function Table.update(state, settings, width)
    local active = pvpKit()
    if not active or not settings then return HEADER_HEIGHT end
    if settings.filters.bags then active:PageCounts() end
    PlaceColumns(state, width)
    for _, header in ipairs(state.headers) do
        local on = settings.sortKey == header.column
        local arrow = on and (settings.sortDesc and " v" or " ^") or ""
        header.label:SetText(COLUMN_LABEL[header.column] .. arrow)
        SoundAlerter.Page.Kit.Tint(header.label, on and ACCENT or SoundAlerter.Page.Kit.COLOR.muted)
    end
    local query = FilterQuery(state, settings)
    local out, n = state.out, state.n or 0
    if QueryChanged(state, query, active.version) then
        out, n = Catalog.Rows(query, state.out, counts)
        state.n = n
        state.sorts = state.sorts + 1
    end
    if not active.selected or not Catalog.Item(active.selected) then active.selected = n > 0 and out[1].id or nil end
    for i = 1, n do
        local row = state.rows[i]
        if not row then
            row = NewRow(state, state.frame)
            row.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 0, -(HEADER_HEIGHT + (i - 1) * (ROW_HEIGHT + 1)))
            row.frame:SetPoint("RIGHT", state.frame, "RIGHT", 0, 0)
            state.rows[i] = row
        end
        PlaceRow(state, row)
        BindRow(row, out[i], active.selected)
        row.frame:Show()
    end
    for i = n + 1, #state.rows do
        state.rows[i].id = nil
        state.rows[i].frame:Hide()
    end
    state.empty:SetShown(n == 0)
    local bottom = HEADER_HEIGHT + math.max(1, n) * (ROW_HEIGHT + 1) + 4
    state.legend:ClearAllPoints()
    state.legend:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4, -bottom)
    return bottom + 18
end

local Farm = {}
local MAP_WIDTH, MAP_HEIGHT = 240, 160
local GRID = 9
local RING_MAX = 6

local function FarmSelected()
    local active = pvpKit()
    local item = active and active.selected and Catalog.Item(active.selected)
    return active, item
end

function Farm.build(parent, page)
    local K = SoundAlerter.Page.Kit
    local state = { frame = parent, page = page, chips = {}, rings = {}, mobs = {}, zones = {}, spots = {} }
    farmView = state
    state.title = K.Text(parent, 12, GOLD)
    state.title:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -2)
    local map = CreateFrame("Frame", nil, parent)
    map:SetSize(MAP_WIDTH, MAP_HEIGHT)
    local fill = K.Paint(map, { 0.114, 0.102, 0.078 })
    fill:SetAllPoints(map)
    K.Outline(map, { 0.29, 0.247, 0.165 })
    for i = 1, GRID do
        local v = K.Paint(map, { 1, 1, 1 }, 0.05, "BORDER")
        v:SetPoint("TOPLEFT", map, "TOPLEFT", MAP_WIDTH * i / (GRID + 1), 0)
        v:SetSize(1, MAP_HEIGHT)
        local h = K.Paint(map, { 1, 1, 1 }, 0.05, "BORDER")
        h:SetPoint("TOPLEFT", map, "TOPLEFT", 0, -MAP_HEIGHT * i / (GRID + 1))
        h:SetSize(MAP_WIDTH, 1)
    end
    state.zoneName = K.Text(map, 13, { 0.95, 0.89, 0.72 })
    state.zoneName:SetPoint("TOPLEFT", map, "TOPLEFT", 6, -4)
    state.map = map
    state.note = K.Text(parent, 10.5, K.COLOR.muted)
    state.note:SetText("Spots are rough estimates, except vendors. Set waypoint places the game's own pin and replaces any waypoint you had.")
    return state
end

local function NewRing(state, index)
    local K = SoundAlerter.Page.Kit
    local ring = CreateFrame("Button", nil, state.map)
    local glow = ring:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(CIRCLE)
    glow:SetAllPoints(ring)
    local number = K.Text(ring, 11, { 0.05, 0.05, 0.05 }, "CENTER")
    number:SetPoint("CENTER", ring, "CENTER", 0, 0)
    number:SetText(tostring(index))
    local entry = { frame = ring, glow = glow, number = number }
    ring:SetScript("OnClick", function()
        if entry.spot then
            state.chosen = entry.spot
            state.page:Refresh()
        end
    end)
    ring:SetScript("OnEnter", function(self)
        if entry.spot then K.ShowTip(self, entry.spot.name, Sources.Label(entry.spot)) end
    end)
    ring:SetScript("OnLeave", K.HideTip)
    return entry
end

local function NewMob(state)
    local K = SoundAlerter.Page.Kit
    local row = CreateFrame("Frame", nil, state.frame)
    row:SetHeight(34)
    local fill = K.Paint(row, K.COLOR.card)
    fill:SetAllPoints(row)
    local name = K.Text(row, 12, K.COLOR.text)
    name:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
    local detail = K.Text(row, 10.5, K.COLOR.muted)
    detail:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    local entry = { frame = row, name = name, detail = detail }
    entry.button = K.MakeButton(row, "Set waypoint", function()
        local active = pvpKit()
        if active and entry.spot then
            state.chosen = entry.spot
            active:SetWaypoint(entry.spot)
            state.page:Refresh()
        end
    end)
    entry.button.frame:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    name:SetPoint("RIGHT", entry.button.frame, "LEFT", -6, 0)
    detail:SetPoint("RIGHT", entry.button.frame, "LEFT", -6, 0)
    return entry
end

function Farm.visible()
    local _, item = FarmSelected()
    return item ~= nil and item.spots ~= nil
end

function Farm.update(state, settings, width)
    local K = SoundAlerter.Page.Kit
    local active, item = FarmSelected()
    if not (active and item and item.spots and settings) then return 30 end
    state.title:SetText("Where to farm " .. ItemName(item.id))
    local zones, zn = Sources.Zones(item.id, state.zones)
    if not active.zone or not Sources.Spots(item.id, active.zone, state.spots)[1] then active.zone = zones[1] end
    local y = 20
    for i = 1, math.max(zn, #state.chips) do
        local chip = state.chips[i]
        if i <= zn and zn > 1 then
            if not chip then
                chip = K.MakeChip(state.frame, "", nil)
                chip.frame:SetScript("OnClick", function()
                    active.zone = chip.mapID
                    state.chosen = nil
                    state.page:Refresh()
                end)
                state.chips[i] = chip
            end
            chip.mapID = zones[i]
            local spot = Sources.Spots(item.id, zones[i], state.spots)[1]
            chip:SetLabel(spot.zone)
            chip:Set(zones[i] == active.zone, true)
            chip.frame:ClearAllPoints()
            chip.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4 + (i - 1) * 120, -y)
            chip.frame:Show()
        elseif chip then
            chip.frame:Hide()
        end
    end
    if zn > 1 then y = y + 28 end
    local spots, sn = Sources.Spots(item.id, active.zone, state.spots)
    if not state.chosen or state.chosen.mapID ~= active.zone then state.chosen = spots[1] end
    state.map:ClearAllPoints()
    state.map:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4, -y)
    state.zoneName:SetText(spots[1] and spots[1].zone or "")
    for i = 1, RING_MAX do
        local ring = state.rings[i]
        local spot = i <= sn and spots[i] or nil
        if spot then
            if not ring then
                ring = NewRing(state, i)
                state.rings[i] = ring
            end
            ring.spot = spot
            local size = math.max(spot.instance ~= "" and 14 or 18, spot.r * 2 / 100 * MAP_WIDTH)
            ring.frame:SetSize(size, size)
            ring.frame:ClearAllPoints()
            ring.frame:SetPoint("CENTER", state.map, "TOPLEFT", spot.x / 100 * MAP_WIDTH, -spot.y / 100 * MAP_HEIGHT)
            local color = spot.instance ~= "" and INSTANCE or GOLD
            ring.glow:SetVertexColor(color[1], color[2], color[3], spot == state.chosen and 0.75 or 0.4)
            ring.frame:Show()
        elseif ring then
            ring.spot = nil
            ring.frame:Hide()
        end
    end
    local listX = MAP_WIDTH + 14
    local listWidth = math.max(160, width - listX - 4)
    local my = y
    for i = 1, math.max(sn, #state.mobs) do
        local mob = state.mobs[i]
        local spot = i <= sn and spots[i] or nil
        if spot then
            if not mob then
                mob = NewMob(state)
                state.mobs[i] = mob
            end
            mob.spot = spot
            mob.name:SetText(i .. ". " .. spot.name)
            local where = spot.instance ~= "" and ("Inside " .. spot.instance .. ", entrance at ") or ((spot.level ~= "" and ("Level " .. spot.level .. ", ") or "") .. "about ")
            local chance = spot.chance ~= "" and (", drop " .. spot.chance) or ""
            mob.detail:SetText(string.format("%s%d, %d%s · %s", where, spot.x, spot.y, chance, Kit.CONF_LABEL[spot.conf]))
            mob.frame:ClearAllPoints()
            mob.frame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", listX, -my)
            mob.frame:SetWidth(listWidth)
            mob.frame:Show()
            my = my + 37
        elseif mob then
            mob.spot = nil
            mob.frame:Hide()
        end
    end
    local bottom = math.max(y + MAP_HEIGHT, my) + 6
    state.note:ClearAllPoints()
    state.note:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 4, -bottom)
    return bottom + 18
end

local Carried = {}

function Carried.build(parent, page)
    local K = SoundAlerter.Page.Kit
    local state = { frame = parent, page = page, rows = {} }
    state.empty = K.Text(parent, 12, K.COLOR.muted)
    state.empty:SetText("You carry none of the catalog items right now.")
    state.empty:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -4)
    return state
end

function Carried.update(state, settings)
    local K = SoundAlerter.Page.Kit
    local active = pvpKit()
    if not active or not settings then return 24 end
    active:PageCounts()
    local n = #carried
    for i = 1, math.max(n, #state.rows) do
        local row = state.rows[i]
        local id = carried[i]
        if id then
            if not row then
                local f = CreateFrame("Frame", nil, state.frame)
                f:SetHeight(24)
                local fill = K.Paint(f, K.COLOR.card)
                fill:SetAllPoints(f)
                local icon = f:CreateTexture(nil, "ARTWORK")
                icon:SetSize(18, 18)
                icon:SetPoint("LEFT", f, "LEFT", 4, 0)
                local name = K.Text(f, 12, K.COLOR.text)
                name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                local count = K.Text(f, 11, K.COLOR.muted, "RIGHT")
                count:SetPoint("RIGHT", f, "RIGHT", -6, 0)
                row = { frame = f, icon = icon, name = name, count = count }
                f:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 0, -(i - 1) * 26)
                f:SetPoint("RIGHT", state.frame, "RIGHT", 0, 0)
                state.rows[i] = row
            end
            local item = Catalog.Item(id)
            row.icon:SetTexture(ItemIcon(id))
            row.name:SetText(ItemName(id) .. "  |cff96a0b2" .. Kit.EFFECT_LABEL[item.effect] .. " " .. Seconds(item.dur) .. (item.shared and ", shared 60 s" or (item.proc and "" or ", " .. Seconds(item.cd))) .. "|r")
            local low = item.shared and counts[id] <= settings.restockAt
            row.count:SetText(worn[id] and "worn" or ("x" .. counts[id]))
            K.Tint(row.count, low and LOW or K.COLOR.muted)
            row.frame:Show()
        elseif row then
            row.frame:Hide()
        end
    end
    state.empty:SetShown(n == 0)
    return math.max(24, n * 26)
end

local function NameList(test)
    local names = {}
    for _, item in ipairs(SA_PvPKitData and SA_PvPKitData.ITEMS or {}) do
        if test(item) then names[#names + 1] = item.name end
    end
    return table.concat(names, ", ")
end

local Preview = { height = 150, caption = "ITEM CARD" }

function Preview.build(stage)
    local K = SoundAlerter.Page.Kit
    local state = { stage = stage, lines = {} }
    state.icon = stage:CreateTexture(nil, "ARTWORK")
    state.icon:SetSize(36, 36)
    state.icon:SetPoint("TOPLEFT", stage, "TOPLEFT", 10, -10)
    state.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    state.title = K.Text(stage, 14, K.COLOR.text)
    state.title:SetPoint("TOPLEFT", state.icon, "TOPRIGHT", 8, 0)
    state.title:SetPoint("RIGHT", stage, "RIGHT", -10, 0)
    local last = state.title
    for i = 1, 7 do
        local line = K.Text(stage, 11.5, K.COLOR.text)
        line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -3)
        line:SetPoint("RIGHT", stage, "RIGHT", -10, 0)
        state.lines[i] = line
        last = line
    end
    return state
end

local function PreviewLines(state, list, colors)
    for i = 1, #state.lines do
        local text = list[i]
        state.lines[i]:SetText(text or "")
        local color = colors and colors[i]
        if color then state.lines[i]:SetTextColor(color[1], color[2], color[3]) else state.lines[i]:SetTextColor(0.906, 0.918, 0.941) end
    end
end

function Preview.update(state, settings, tab)
    local active = pvpKit()
    if not state or not settings or not active then return end
    if tab == "kit" then
        state.icon:SetTexture(ICON)
        state.title:SetText("Kit strip")
        active:PageCounts()
        PreviewLines(state, {
            #carried .. " catalog item" .. (#carried == 1 and "" or "s") .. " in your bags or worn.",
            active:StripShown() and "The strip is on the Trinket Menu." or "The strip is set on the Trinket Menu's PvP Kit tab.",
            "One cooldown read covers all shared throwables.",
            "A red edge means " .. settings.restockAt .. " or fewer left.",
        })
        return
    end
    if tab == "alerts" then
        state.icon:SetTexture(ICON)
        state.title:SetText("Alerts")
        local sadb = active.addon and active.addon.db1 and active.addon.db1.profile
        local on = sadb and sadb.lossOfControlVoice
        PreviewLines(state, {
            "Item stuns, nets, sleeps and fears on you are spoken",
            "by the Loss of control voice: it is " .. (on and "on." or "off."),
            "Turn it on under Voice Alerts.",
        })
        return
    end
    local item = active.selected and Catalog.Item(active.selected)
    if not item then
        state.icon:SetTexture(ICON)
        state.title:SetText("Pick an item")
        PreviewLines(state, {})
        return
    end
    state.icon:SetTexture(ItemIcon(item.id))
    state.title:SetText(ItemName(item.id))
    local q = QUALITY[item.quality] or QUALITY[1]
    state.title:SetTextColor(q[1], q[2], q[3])
    local effect = (item.proc and "Chance on hit: " or "Use: ") .. Kit.EFFECT_LABEL[item.effect] .. " for " .. Seconds(item.dur) .. (item.radius > 0 and (" within " .. item.radius .. " yd") or "") .. (item.only ~= "" and (", " .. item.only .. " only") or "")
    local cooldown = item.proc and ("Worn: " .. item.slot) or ("Cooldown " .. Seconds(item.cd) .. (item.shared and ", shared with all throwables" or ""))
    local list = {
        effect,
        cooldown,
        item.useRank > 0 and ("Needs Engineering " .. item.useRank .. " to use") or "Anyone can use it",
        Kit.KIND_LABEL[item.kind] .. ": " .. item.source .. " (" .. Kit.CONF_LABEL[item.conf] .. ")",
        item.note ~= "" and item.note or nil,
    }
    local colors = { { 0.12, 1, 0 }, nil, item.useRank > 0 and LOW or nil, GOLD, { 0.588, 0.627, 0.698 } }
    if settings.tooltip then
        local n = #list
        list[n + 1] = "Tooltip: " .. table.concat(item.lines, " · ")
        colors[n + 1] = ACCENT
    end
    PreviewLines(state, list, colors)
end

local function Summary(settings)
    if not settings then return "" end
    local Page = SoundAlerter.Page
    return Page.Summary(settings, #carried > 0 and (#carried .. " carried") or "", settings.tooltip and "tooltip lines" or "", settings.restock and ("restock at " .. settings.restockAt) or "")
end

local function EffectOptions()
    local out = { { "all", "All" } }
    for _, key in ipairs(Kit.EFFECTS) do out[#out + 1] = { key, Kit.EFFECT_LABEL[key] } end
    return out
end

function SoundAlerter:BuildPvPKitOptions()
    local Page = SoundAlerter.Page
    local rows = {
        Page.Select("filters.effect", "Effect", "Show one kind of control, or all of them.", EffectOptions(), false, "Filter"),
        Page.Text("search", "Search", "Part of an item name.", false, "Filter"),
        Page.Toggle("filters.anyone", "Anyone can use", "Hide items that need Engineering to use.", false, "Filter"),
        Page.Toggle("filters.players", "Works on players", "Hide items that only work on beasts or other creatures.", false, "Filter"),
        Page.Toggle("filters.known", "Known source", "Hide items whose source is unknown or gone.", false, "Filter"),
        Page.Toggle("filters.maps", "Has a map", "Only items with a map of where to get them.", false, "Filter"),
        Page.Toggle("filters.bags", "In my bags", "Only items you carry or wear.", false, "Filter"),
        Page.Toggle("tooltip", "Tooltip lines", "Adds the shared cooldown, DR and source to these items' game tooltips.", false, "Filter"),
        Page.Custom(HEADER_HEIGHT + 60, Table.build, Table.update, false, "Items"),
        Page.Visible(Farm.visible, Page.Custom(210, Farm.build, Farm.update, false, "Where to farm")),
        Page.Custom(30, Carried.build, Carried.update, false, "Carried"),
        Page.Block("Kit strip", function() return "Show your carried items with counts and cooldowns on the Trinket Menu: Displays > Trinket Menu > PvP Kit. There you also place it under the bar or on a bar of its own." end, false, "Kit strip"),
        Page.Toggle("restock", "Remind me to restock", "When you queue for a battleground and a throwable is low, a line in chat names it.", false, "Restock"),
        Page.When("restock", Page.Range("restockAt", "Remind at", "Remind when this many or fewer are left.", 1, 10, 1, false, "Restock")),
        Page.Block("One shared 60 s cooldown", function() return "Using any of these locks all of them for 60 s, for you and for the enemy: " .. NameList(function(item) return item.shared end) .. "." end, false, "Cooldowns"),
        Page.Block("Own cooldowns", function() return NameList(function(item) return not item.shared and not item.proc end) .. "." end, false, "Cooldowns"),
        Page.Block("No DR", function() return "These never diminish and chain freely: " .. NameList(function(item) return item.dr == "" end) .. "." end, false, "Diminishing returns"),
        Page.Block("Stun and incap", function() return "Grenades and bombs share the stun DR with class stuns; on Forever, Kidney Shot has its own. Dusts and the Poultryizer are incapacitates. Weapon procs have their own proc stun DR." end, false, "Diminishing returns"),
        Page.Block("Item control on you", function()
            local active = pvpKit()
            local sadb = active and active.addon and active.addon.db1 and active.addon.db1.profile
            return "Stuns, nets, sleeps and fears from items are spoken by the Loss of control voice, from the game's own data, so no separate voice is added here. It is " .. ((sadb and sadb.lossOfControlVoice) and "on" or "off") .. "; change it under Voice Alerts."
        end, false, "Voice"),
        Page.Block("Enemy explosives timer", function() return "After an enemy throws any of these, they have none for 60 s." end, false, "Enemy explosives"),
    }
    return Page.Module({
        key = "PvPKit",
        title = "PvP Kit",
        icon = ICON,
        desc = "Crowd-control items: what they do, where to get them, what you carry.",
        blurb = "Every Forever item that stuns, roots, sleeps, fears, silences or charms another player, from the game's own data. Sort the table by any column, pick an item for its card and, for mob drops, a farm map with waypoints. The Trinket Menu can show what you carry in a kit strip.",
        order = 3.4,
        module = pvpKit,
        defaults = function() return dbDefaults.profile.pvpKit end,
        summary = Summary,
        preview = Preview,
        tabs = TABS,
        rows = rows,
        master = false,
    })
end

PvPKit.Table, PvPKit.Farm, PvPKit.Carried, PvPKit.Preview = Table, Farm, Carried, Preview
SoundAlerter.PvPKit = PvPKit
SA_Modules.Register({ key = "PvPKit", module = PvPKit, db = "pvpKit", title = "PvP Kit", nav = { section = "Tools", order = 34 }, options = "BuildPvPKitOptions" })
