local Supplies = {}

local Model = SA_SuppliesModel
local Stock = SA_Stock
local Auras = SA_PlayerAuras
local COMPAT = SA_COMPAT
local Plain = COMPAT.Plain
local math_ceil, math_floor, math_max, math_min = math.ceil, math.floor, math.max, math.min

local TINT = { 0.95, 0.76, 0.31 }
local WHITE = { 1, 1, 1 }
local MUTED = { 0.725, 0.765, 0.827 }
local GREY = { 0.54, 0.576, 0.64 }
local EDGE = { 0.29, 0.333, 0.408 }
local NAME = { 1, 1, 1 }
local WORD = { 0.725, 0.765, 0.827 }
local FILL = { 0.059, 0.071, 0.094 }
local PLAIN = {
    bare = true, plate = { 0.039, 0.047, 0.063, 0.6 }, list = { 0.059, 0.071, 0.094 }, line = { 0.29, 0.333, 0.408 },
    key = { 0.95, 0.76, 0.31 }, name = { 1, 1, 1 }, word = { 0.725, 0.765, 0.827 }, edge = { 0.29, 0.333, 0.408 }, second = { 0.29, 0.333, 0.408 },
}
local FONT = "Fonts\\ARIALN.TTF"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local CHIME_FILE = "buffchime.mp3"
local ICON_CROP = 0.08
local HOME_X, HOME_Y = 260, 40
local SIZE = 36
local FADE_LIMIT = 1
local PAD, GAP, SPACE = 5, 6, 7
local CORNER = 2
local TEXT_RATIO, CELL_RATIO, WORDS_RATIO = 3.5, 1.8, 0.95
local FADE = 0.25
local HOLD = 2
local ENTRY_WAIT = 3
local TOLD_GAP = 1800
local FLIGHT_CHECK, SELL_WAIT = 1, 1
local WARN_MINUTES = 5
local MINUTE = 60
local MAIN_HAND, OFF_HAND = 16, 17
local USE_WORD, SOON_WORD = "Use", "Ends soon"
local TIME_WORDS = {
    [false] = { minutes = "%d min left", seconds = "%d s left" },
    [true] = { minutes = "%d min", seconds = "%d s" },
}
local TICK_SLACK = 0.02
local DEMO_LEFT = 50
local USE_MACRO = "/use [nocombat] item:%d"
local HAND_MACRO = USE_MACRO .. "\n/use [nocombat] %d"
local HANDS = { main = MAIN_HAND, off = OFF_HAND }
local BUTTON_NAME, NEXT_NAME, LIST_NAME = "SA_SuppliesButton", "SA_SuppliesNext", "SA_SuppliesList"
local OWNER = "supplies"
local EVENTS = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE",
    "READY_CHECK", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_MOUNT_DISPLAY_CHANGED",
}
local MOMENT_EVENTS = {
    flight = { "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" },
    leave = { "PLAYER_UPDATE_RESTING" },
    queue = { "LFG_PROPOSAL_SHOW" },
    summon = { "CONFIRM_SUMMON" },
    group = { "GROUP_JOINED" },
    auction = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" },
    vendor = { "MERCHANT_SHOW", "MERCHANT_CLOSED" },
    mail = { "MAIL_SHOW", "MAIL_CLOSED" },
}
local CALLS = { LFG_PROPOSAL_SHOW = "queue", CONFIRM_SUMMON = "summon", GROUP_JOINED = "group" }
local OPENS = { AUCTION_HOUSE_SHOW = "auction", MERCHANT_SHOW = "vendor", MAIL_SHOW = "mail" }
local CLOSES = { AUCTION_HOUSE_CLOSED = "auction", MERCHANT_CLOSED = "vendor", MAIL_CLOSED = "mail" }
local WINDOWS = { auction = "AuctionHouseFrame", bank = "BankFrame", vendor = "MerchantFrame", mail = "MailFrame" }
local READY_WHY = "Ready check"
local DEMO_LINES = {
    { slot = 1, state = "use", count = 2 },
    { slot = 6, state = "use", count = 12 },
    { slot = 7, state = "none" },
}

Supplies.TIMES = { { "seconds", "Minutes, last minute in seconds" }, { "minutes", "Minutes only" }, { "off", "Just \"Ends soon\"" } }
Supplies.WHERE = { { "instances", "Dungeons and raids" }, { "group", "Any group" }, { "always", "Everywhere" } }

Supplies.keys = { "suppl" }
Supplies.tab = { key = "supplies", label = "Flask & food", groups = { "Flask & food", "Shopping list" } }

local SHORT_NAMES = {
    elixir_attack = "Attack", elixir_spell = "Spell", elixir_defence = "Defence", elixir_regen = "Regen",
    fed = "Food", stone_main = "Main hand", stone_off = "Off hand", special = "Special",
}
local slotIndex = {}
for index, slot in ipairs(Model.SLOTS) do slotIndex[slot.key] = index end

local function Fighting()
    return InCombatLockdown() and true or false
end

local function Is(read, ...)
    return read ~= nil and Plain(read(...)) == true
end

Supplies.moments = SA_SupplyMoments.New({
    Taxi = function() return Is(UnitOnTaxi, "player") end,
    Resting = function() return Is(IsResting) end,
    Mounted = function() return Is(IsMounted) end,
    Grouped = function() return Is(IsInGroup) end,
    Dead = function() return Is(UnitIsDeadOrGhost, "player") end,
    Kind = function() return SA_ZoneKind.Kind() end,
})

local function textWidth(side) return math_floor(side * TEXT_RATIO + 0.5) end
local function runCheck() Supplies:Check() end
local function runRequest() Supplies:Request() end
local function runTick() Supplies:Tick() end
local function runEntry() Supplies:TellMissing() end
local function runFlight()
    Supplies.flightPending = false
    Supplies.moments:TookOff()
end
local function runSelling() Supplies:ReadVendor(true) end

local hooked = {}

local function onWindowHide()
    if Supplies.town then Supplies:Window(Supplies.town) end
end

local function runTown()
    Supplies.townQueued = false
    local window = Supplies.town and hooked[Supplies.town]
    if window and not window:IsVisible() then Supplies.town = nil end
    if Supplies.town == "vendor" then Supplies:ReadVendor() end
    Supplies:ShowTown()
end

local function onStock()
    if Supplies.onList then Supplies.onList() end
    if Supplies.town then Supplies:ShowTown() end
    Supplies:Request()
end

local function onBank()
    if Supplies.onList then Supplies.onList() end
    Supplies:ShowTown()
end

local function rowGone(group)
    local row = group.row
    row.leaving = false
    if Fighting() then return end
    row.button:Hide()
    Supplies:Place()
end

local Host = { fighting = Fighting, now = GetTime }

function Host.after(delay, fn) C_Timer.After(delay, fn) end
function Host.hovers() return false end
function Host.enter() end
function Host.rest() end
function Host.pinned() end
function Host.leave(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
function Host.retip(button)
    if GameTooltip:IsOwned(button) then button.kind.tip(button) end
end
function Host.size() return Supplies.side, not Supplies.wide end

function Host.list()
    local BarUtils = Supplies.addon.BarUtils
    local list = CreateFrame("Frame", LIST_NAME, UIParent, "BackdropTemplate")
    list:SetFrameStrata("DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    BarUtils:CreateBackdrop(list, EDGE[1], EDGE[2], EDGE[3], 1, BarUtils.BACKDROP_TEXTURES.Solid, FILL[1], FILL[2], FILL[3], 0.92, 8, 2)
    Supplies.list = list
    list.notch = list:CreateTexture(nil, "BACKGROUND")
    list.notch:SetSize(1, 1)
    list:Hide()
    return list
end

local function crispText(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, size, "")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetTextColor(color[1], color[2], color[3], 1)
    text:SetJustifyH("LEFT")
    return text
end

local function newFace(button)
    local edge = button:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(button)
    edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    button.edge, button.icon = edge, icon
end

function Host.tile(list)
    local tile = CreateFrame("Button", nil, list)
    tile:RegisterForClicks("LeftButtonUp")
    newFace(tile)
    tile.count = crispText(tile, 12, WHITE)
    tile.count:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -2, 2)
    tile:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.entry.id)
        GameTooltip:AddLine("Click: offer this one. It is not used yet.", MUTED[1], MUTED[2], MUTED[3], true)
        GameTooltip:Show()
    end)
    tile:SetScript("OnLeave", Host.leave)
    return tile
end

function Host.resize(tile, size) tile:SetSize(size, size) end

function Host.mark(tile, on)
    local color = on and TINT or EDGE
    tile.edge:SetColorTexture(color[1], color[2], color[3], 1)
end

local function lineOf(kind, list, color)
    local line = CreateFrame(kind, nil, list)
    line.text = crispText(line, 12, color)
    line.text:SetPoint("LEFT", line, "LEFT", 4, 0)
    line.label, line.wide = false, 0
    return line
end

function Host.action(list)
    local action = lineOf("Button", list, WHITE)
    local fill = action:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(action)
    fill:SetColorTexture(1, 1, 1, 0.08)
    action:SetScript("OnEnter", function(self) self.text:SetTextColor(TINT[1], TINT[2], TINT[3], 1) end)
    action:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 1, 1, 1) end)
    return action
end

function Host.title(list) return lineOf("Frame", list, MUTED) end

function Host.actionText(action, text)
    if action.label ~= text then
        action.label = text
        action.text:SetText(text)
        action.wide = math_floor(action.text:GetStringWidth() + 8.5)
        action:SetSize(action.wide, SA_TrinketControls.ACTION_HEIGHT - 2)
    end
    return action.wide
end

local Row = {
    secure = true, verb = "use", tileVerb = "offer this one",
    key = function(entry) return entry.id end,
    current = function(button) return button.row.id end,
    title = function(button) return Model.SlotName(button.row.slot) end,
    paint = function() end,
}

function Row.choices(button)
    return Model.Choices(button.row.slot, Supplies:Who(), button.row.choices)
end

function Row.fill(tile, entry)
    local _, icon = COMPAT.ItemBasics(entry.id)
    tile.icon:SetTexture(icon or UNKNOWN_ICON)
    tile.count:SetText(tostring(entry.count))
end

function Row.click(button) Supplies:Clicked(button) end

function Row.choose(button, id)
    Supplies.db.supplyPicks[button.row.slot.key] = id
    Supplies:Check()
end
Row.keep = Row.choose

function Row.tip(button)
    local row = button.row
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    if row.id then
        GameTooltip:SetItemByID(row.id)
        GameTooltip:AddLine(Supplies.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    else
        GameTooltip:AddLine(Model.SlotName(row.slot))
        GameTooltip:AddLine(row.state == "In bank" and "Your bags have none. Your bank does." or "Nothing to use in your bags.", MUTED[1], MUTED[2], MUTED[3], true)
    end
    GameTooltip:Show()
end

Row.actions = {
    { text = "Hide until next ready check", run = function() Supplies:Dismiss() end },
    { text = "Open settings", run = function() Supplies:OpenSettings() end },
}

local function Arm(button, macro)
    macro = macro or ""
    if button.macro == macro then return end
    button.macro = macro
    button:SetAttribute("*macrotext1", macro)
end

local function secureButton(name, parent)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type1", "macro")
    button:RegisterForClicks("AnyUp")
    Arm(button, nil)
    return button
end

local function macroFor(slot, id)
    if slot.hand then return HAND_MACRO:format(id, HANDS[slot.hand]) end
    return USE_MACRO:format(id)
end

function Supplies:Attach(owner)
    self.addon, self.screen = owner.addon, owner.screen
    self.rows, self.told, self.rung = {}, {}, {}
    self.entries, self.short, self.soon = {}, {}, {}
    self.lines, self.absent, self.sold, self.watched = {}, {}, {}, {}
    self.side = SIZE
    self.upkeep = self.upkeep or Auras.Upkeep(runCheck)
    self.have, self.ends, self.lengths = {}, {}, {}
    self.context = { have = {}, weapons = {}, enchants = {}, count = Stock.Count, banked = Stock.Banked, eating = false, readable = false }
end

function Supplies:Index()
    local index = self.index
    if index then return index end
    index = {}
    local catalog = Model.Catalog()
    self.eatingAt = #catalog.kinds + 1
    for id in pairs(catalog.eating) do index[id] = self.eatingAt end
    for id, position in pairs(catalog.buffs) do index[id] = position end
    self.index = index
    return index
end

function Supplies:Build()
    if self.holder then return self.holder end
    local addon = self.addon
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(SIZE + textWidth(SIZE) + PAD * 2, SIZE + PAD * 2)
    holder:SetFrameStrata("MEDIUM")
    self.holder = holder
    self.anchor = self.screen:Add(holder, {
        name = "Flask & food", tint = TINT, x = HOME_X, y = HOME_Y,
        store = addon.BarUtils.Keys(function() return self.db end, "supply"),
    })
    local plate = CreateFrame("Frame", nil, holder)
    plate:SetFrameLevel(holder:GetFrameLevel())
    plate.skin = SA_BarTheme.Skin(plate)
    plate:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    plate:Hide()
    self.plate = plate
    self.why = crispText(plate, 13, TINT)
    self.why:SetPoint("BOTTOMLEFT", plate, "TOPLEFT", 0, 4)
    self.controls = SA_TrinketControls.New(Host)
    self.next = secureButton(NEXT_NAME, UIParent)
    self.next:SetSize(1, 1)
    self.next:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    self.next:SetAlpha(0)
    self.next:EnableMouse(false)
    self.next:SetScript("PostClick", function(button) Supplies:Clicked(button) end)
    self:Style()
    return holder
end

function Supplies:Drive(on)
    on = on and true or false
    if not self.holder or self.driven == on then return end
    self.driven = on
    if on then
        RegisterStateDriver(self.holder, "visibility", "[combat] hide; show")
    else
        UnregisterStateDriver(self.holder, "visibility")
        self:StopFades()
        self.holder:Hide()
    end
end

local function cellWidth(side) return math_floor(side * CELL_RATIO + 0.5) end

function Supplies.Extent(count, side, wide)
    if wide then
        return count * (cellWidth(side) + GAP) - GAP + PAD * 2, side + math_floor(side * WORDS_RATIO + 0.5) + PAD * 2
    end
    return side + textWidth(side) + PAD * 2, count * (side + GAP) - GAP + PAD * 2
end

function Supplies.Spot(before, side, wide)
    if wide then
        local cell = cellWidth(side)
        return PAD + math_floor((cell - side) / 2) + before * (cell + GAP), -PAD
    end
    return PAD, -PAD - before * (side + GAP)
end

function Supplies.Face(face, button, slot)
    face.button, face.slot = button, slot
    newFace(button)
    face.name = crispText(button, 14, NAME)
    face.name:SetWordWrap(false)
    face.text = crispText(button, 12, WORD)
    face.amount = crispText(button, 12, WHITE)
    face.amount:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -CORNER, CORNER)
    return face
end

function Supplies.Tint(face, edge, name, word)
    face.button.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
    face.name:SetTextColor(name[1], name[2], name[3], 1)
    face.text:SetTextColor(word[1], word[2], word[3], 1)
end

function Supplies.LayoutFace(face, side, wide)
    if face.side == side and face.wide == wide then return end
    local name, text, button = face.name, face.text, face.button
    if face.side ~= side then
        button:SetSize(side, side)
        name:SetFont(FONT, math_max(12, math_floor(side * 0.39 + 0.5)), "")
        text:SetFont(FONT, math_max(11, math_floor(side * 0.33 + 0.5)), "")
        face.amount:SetFont(FONT, math_max(11, math_floor(side * 0.36 + 0.5)), "")
    end
    name:SetWidth(wide and cellWidth(side) or textWidth(side) - SPACE)
    face.side = side
    if face.wide == wide then return end
    face.wide = wide
    name:ClearAllPoints()
    text:ClearAllPoints()
    if wide then
        name:SetJustifyH("CENTER")
        name:SetPoint("TOP", button, "BOTTOM", 0, -2)
        text:SetPoint("TOP", name, "BOTTOM", 0, -1)
        name:SetText(Supplies.ShortName(face.slot))
    else
        name:SetJustifyH("LEFT")
        name:SetPoint("BOTTOMLEFT", button, "RIGHT", SPACE, 0)
        text:SetPoint("TOPLEFT", button, "RIGHT", SPACE, 0)
        name:SetText((Model.SlotName(face.slot):gsub(" oil or stone$", "")))
    end
end

function Supplies.Theme(key) return SA_BarTheme.Get(key, PLAIN) end

function Supplies.ShortName(slot) return SHORT_NAMES[slot.key] or Model.SlotName(slot) end

function Supplies:ApplyTheme()
    local theme = Supplies.Theme(self.db.supplyTheme)
    if self.look == theme then return end
    self.look = theme
    local Fill = SA_BarTheme.Fill
    Fill(TINT, theme.key)
    Fill(NAME, theme.name)
    Fill(WORD, theme.word)
    Fill(EDGE, theme.second)
    Fill(FILL, theme.list or theme.plate)
    for _, row in pairs(self.rows) do
        Supplies.Tint(row, EDGE, row.dim and GREY or NAME, WORD)
    end
    if self.controls then self.controls:Reset() end
    for _, frame in pairs({ self.list or false, self.panel or false }) do
        if frame then
            frame:SetBackdropColor(FILL[1], FILL[2], FILL[3], frame == self.list and 0.92 or 0.95)
            frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
    end
    if self.panel then self.panel.take:SetTextColor(TINT[1], TINT[2], TINT[3], 1) end
    if self.why then self.why:SetTextColor(TINT[1], TINT[2], TINT[3], 1) end
end

function Supplies:Style()
    if not self.holder then return end
    self.plate.skin:Paint(self.look, 1 / self.addon.BarUtils:PixelsPerUnit(UIParent))
    local side = self.db.supplySize or SIZE
    local wide = self.db.supplyOrientation == "horizontal"
    if self.styled ~= side or self.wide ~= wide then
        self.styled, self.side, self.wide = side, side, wide
        self.placed = nil
        self.holder:SetSize(Supplies.Extent(1, side, wide))
        for _, row in pairs(self.rows) do
            Supplies.LayoutFace(row, side, wide)
            row.at = nil
        end
        self.controls:Reset()
        self:Place()
    end
    self.anchor:Place()
end

function Supplies:Row(slot)
    local row = self.rows[slot.key]
    if row then return row end
    local button = secureButton(BUTTON_NAME .. slotIndex[slot.key], self.holder)
    row = Supplies.Face({ choices = {}, leaving = false, active = false }, button, slot)
    button.row = row
    local gone = button:CreateAnimationGroup()
    local fade = gone:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(FADE)
    gone:SetScript("OnFinished", rowGone)
    gone.row, row.gone = row, gone
    local fresh = button:CreateAnimationGroup()
    local rise = fresh:CreateAnimation("Alpha")
    rise:SetFromAlpha(0)
    rise:SetToAlpha(1)
    rise:SetDuration(FADE)
    row.fresh = fresh
    button:Hide()
    self.controls:Attach(button, Row)
    Supplies.LayoutFace(row, self.side, self.wide)
    self.rows[slot.key] = row
    return row
end

function Supplies:Place()
    local side, wide, shown = self.side, self.wide, 0
    for index = 1, #Model.SLOTS do
        local row = self.rows[Model.SLOTS[index].key]
        if row and row.button:IsShown() then
            if row.at ~= shown then
                row.at = shown
                row.button:ClearAllPoints()
                row.button:SetPoint("TOPLEFT", self.holder, "TOPLEFT", Supplies.Spot(shown, side, wide))
            end
            shown = shown + 1
        end
    end
    if self.placed == shown then return end
    self.placed = shown
    self.plate:SetShown(shown > 0)
    if shown > 0 then self.plate:SetSize(Supplies.Extent(shown, side, wide)) end
end

function Supplies:Leave(row)
    row.active, row.id, row.word, row.value, row.count, row.icon, row.ends = false, nil, nil, nil, nil, nil, nil
    Arm(row.button, nil)
    row.fresh:Stop()
    row.leaving = GetTime() + FADE_LIMIT
    row.gone:Play()
end

function Supplies.Sample(ends, wide, mode)
    if not ends then return USE_WORD end
    return mode == "off" and SOON_WORD or TIME_WORDS[wide].minutes:format(4)
end

function Supplies:Words(row, now)
    local ends, mode = row.ends, self.db.supplyTime
    local word, value, wait = row.state, nil, nil
    if ends and mode ~= "off" then
        local left = math_max(ends - now, 0)
        local unit = (left > MINUTE or mode == "minutes") and MINUTE or 1
        value = math_max(math_ceil(left / unit), 1)
        wait = left - (value - 1) * unit
        word = TIME_WORDS[self.wide][unit == MINUTE and "minutes" or "seconds"]
    elseif ends then
        word, wait = SOON_WORD, ends - now
    end
    if row.word ~= word or row.value ~= value then
        row.word, row.value = word, value
        if value then row.text:SetFormattedText(word, value) else row.text:SetText(word) end
    end
    return wait
end

function Supplies:Tick()
    if self.ticker then self.ticker:Cancel() end
    self.ticker = nil
    if Fighting() then return end
    local now, soonest = GetTime(), nil
    for _, row in pairs(self.rows) do
        if row.active and row.ends then
            if row.ends <= now then
                row.ends = nil
            else
                local wait = self:Words(row, now)
                if not soonest or wait < soonest then soonest = wait end
            end
        end
    end
    if soonest then self.ticker = C_Timer.NewTimer(soonest + TICK_SLACK, runTick) end
end

function Supplies:Paint(row, entry, armed)
    local slot, button, id = row.slot, row.button, entry.id
    local dim = entry.state == "none"
    row.state = dim and ((entry.bank or 0) > 0 and "In bank" or "None") or USE_WORD
    local now, ends = GetTime(), not dim and self.soon[slot.key] or nil
    row.ends = ends and ends > now and ends or nil
    self:Words(row, now)
    if row.id ~= id or not row.icon then
        local _, icon = COMPAT.ItemBasics(id)
        row.icon = icon or Model.Catalog().byKey[slot.kind].icon or UNKNOWN_ICON
        button.icon:SetTexture(row.icon)
    end
    row.id = id
    local count = not dim and self.db.supplyCount ~= false and entry.count or 0
    if row.count ~= count then
        row.count = count
        if count > 0 then row.amount:SetFormattedText("%d", count) else row.amount:SetText("") end
    end
    if row.dim ~= dim then
        button.icon:SetDesaturated(dim)
        button.icon:SetAlpha(dim and 0.45 or 1)
        row.dim = dim
        local color = dim and GREY or NAME
        row.name:SetTextColor(color[1], color[2], color[3], 1)
    end
    if id and row.macroID ~= id then row.macroID, row.macro = id, macroFor(slot, id) end
    Arm(button, armed and id and row.macro or nil)
    if row.active then return false end
    row.active, row.leaving = true, false
    row.gone:Stop()
    button:Show()
    row.fresh:Stop()
    row.fresh:Play()
    return true
end

function Supplies:Why(moment, nudge)
    if not moment then return end
    local why = moment == "ready" and READY_WHY or nudge and nudge.why or ""
    if self.reason == why then return end
    self.reason = why
    self.why:SetText(why)
end

function Supplies:Show(entries, count, moment, nudge)
    if not self.holder then return false end
    self:Why(moment, nudge)
    local lacks, chimes, any = moment == "ready" or moment == "demo", moment == "offer" or moment == "nudge", false
    local rows, wanted = self.rows, self.wantedRows or {}
    self.wantedRows = wanted
    for key in pairs(wanted) do wanted[key] = nil end
    local armed, first, ring, moved = moment ~= "demo", nil, false, false
    for index = 1, count do
        local entry = entries[index]
        local slot = entry.slot
        local visible = entry.state == "use" or entry.state == "none" and lacks
        if visible then
            any = true
            local row = self:Row(slot)
            wanted[slot.key] = true
            moved = self:Paint(row, entry, armed) or moved
            if armed and entry.id then
                first = first or row.macro
                if not self.rung[slot.key] then
                    self.rung[slot.key] = true
                    ring = ring or chimes
                end
            end
        elseif entry.state == "ok" then
            self.rung[slot.key] = nil
        end
    end
    for key, row in pairs(rows) do
        if not wanted[key] then
            if row.active then
                self:Leave(row)
            elseif row.button:IsShown() and not (row.leaving and GetTime() < row.leaving) then
                row.leaving = false
                row.button:Hide()
                moved = true
            end
        end
    end
    if moved then self:Place() end
    self:Tick()
    Arm(self.next, first)
    if ring and self.db.supplyChime ~= false then self:Chime() end
    return any
end

function Supplies:Chime()
    local emitter = self.addon.Emitter
    local context = emitter:Context("notice")
    context.sound, context.channel = CHIME_FILE, "Master"
    emitter:Emit(context)
end

function Supplies:Who(world)
    local context = self.context
    local _, class = UnitClass("player")
    context.class, context.level = Plain(class) or "", Plain(UnitLevel("player")) or 0
    context.chosen, context.picks = world and self.db.supplyWorldKinds or self.db.supplyKinds, self.db.supplyPicks
    context.world, context.also = world or nil, nil
    return context
end

function Supplies:Weapons(now, warn)
    local context, soon, upkeep = self.context, self.soon, self.upkeep
    for hand, slot in pairs(HANDS) do
        local kind = Auras.Weapon(slot)
        local on, ends = nil, nil
        if kind then on, ends = Auras.Enchant(slot, now) end
        local due = on and ends and upkeep:Due(ends, warn)
        context.weapons[hand] = kind
        soon["stone_" .. hand] = due and ends or nil
        if due then on = false end
        context.enchants[hand] = on
    end
end

function Supplies:Read(now, world)
    local context = self:Who(world)
    local have, ends, lengths, soon = self.have, self.ends, self.lengths, self.soon
    local index = self:Index()
    for position = 1, self.eatingAt do have[position], ends[position], lengths[position] = false, nil, nil end
    context.readable = Auras.Read(index, have, ends, lengths)
    context.eating = have[self.eatingAt] == true
    local warn = (self.db.supplyWarn or WARN_MINUTES) * MINUTE
    for slotAt = 1, #Model.SLOTS do
        local slot = Model.SLOTS[slotAt]
        if not slot.hand then
            local position = Model.Catalog().byKey[slot.kind].position
            local finish, length = ends[position], lengths[position]
            local on = have[position]
            local due = false
            if on and type(finish) == "number" and finish > 0 then
                due = self.upkeep:Due(finish, math_min(warn, type(length) == "number" and length > 0 and length / 2 or warn))
            end
            soon[slot.key] = due and finish or nil
            context.have[position] = on and not due
        end
    end
    self:Weapons(now, warn)
    self.upkeep:Readable(context.readable)
    return context
end

function Supplies:Request()
    if self.on and not Fighting() then self.upkeep:Request() end
end

function Supplies:Demo(ends)
    local lines = self.demoLines
    if not lines then
        lines = {}
        for index, line in ipairs(DEMO_LINES) do
            lines[index] = { slot = Model.SLOTS[line.slot], state = line.state, count = line.count, bank = line.state == "none" and 1 or nil }
        end
        self.demoLines = lines
    end
    for index, line in ipairs(lines) do self.soon[line.slot.key] = index == 2 and ends + DEMO_LEFT or nil end
    return lines, #lines
end

function Supplies:Check()
    if Fighting() then return end
    local now, upkeep = GetTime(), self.upkeep
    upkeep:Begin(now)
    local moment, nudge, wake, fresh = self.moments:Now(now)
    if self.on or moment then self:Build() end
    if self.holder then self:Drive(self.on or moment ~= nil or self.unlocked) end
    if fresh then wipe(self.rung) end
    if self.holder and moment == "demo" then
        local lines, count = self:Demo(wake)
        self:Show(lines, count, moment)
    elseif self.holder and moment then
        local entries, count = Model.Evaluate(self:Read(now, nudge and nudge.world), self.entries)
        local shown = self:Show(entries, count, moment, nudge)
        if nudge then wake = self.moments:Shown(shown, self.context.readable) end
    else
        self:Show(self.entries, 0, nil)
    end
    if wake then upkeep:Wake(wake) end
    upkeep:Rest()
end

function Supplies:Clicked(button)
    if Fighting() then return end
    Arm(button, nil)
    Arm(self.next, nil)
    if button == self.next then
        for _, row in pairs(self.rows) do Arm(row.button, nil) end
    end
    C_Timer.After(HOLD, runRequest)
end

function Supplies:Dismiss()
    self.moments:Dismiss()
    self:Check()
end

function Supplies:OpenSettings()
    local global = self.addon.db1 and self.addon.db1.global
    if global then
        global.optionsTabs = global.optionsTabs or {}
        global.optionsTabs.Notices = Supplies.tab.key
    end
    SA_Actions.OpenPage("Notices")
end

function Supplies:Try()
    if Fighting() then
        self.addon:Print("Flask & food: try it again after combat.")
        return false
    end
    self.moments:Demo(GetTime())
    self:Check()
    C_Timer.After(SA_SupplyMoments.DEMO + 0.05, runCheck)
    return true
end

function Supplies.UsesWorld(settings)
    return settings.supplyWhere ~= "always" and Model.AnyWorld(settings.supplyMoments)
end

function Supplies:Missing(everywhere)
    local context = self:Who()
    if everywhere and Supplies.UsesWorld(self.db) then context.also = self.db.supplyWorldKinds end
    return Model.Short(context, self.db.supplyTargets, self.short)
end

local function shortText(entry)
    local text = entry.kind.name
    if entry.target > 1 then text = text .. " " .. entry.count .. " of " .. entry.target end
    if (entry.bank or 0) > 0 then text = text .. " (" .. entry.bank .. " in the bank)" end
    return text
end

function Supplies:TellMissing()
    if not (self.on and self.db.supplyList ~= false) or SA_ZoneKind.Kind() ~= "instance" then return end
    local _, map = SA_ZoneKind.Instance()
    local now, told = GetTime(), self.told[map or 0]
    if told and now - told < TOLD_GAP then return end
    local list, count, unknown = self:Missing()
    if unknown then return end
    self.told[map or 0] = now
    if count == 0 then return end
    local parts = {}
    for index = 1, count do parts[index] = shortText(list[index]) end
    self.addon:Print("Missing from your bags: " .. table.concat(parts, ", ") .. ".")
end

local function countText(entry)
    local text = entry.kind.name .. ": " .. entry.count .. " of " .. entry.target
    if (entry.bank or 0) > 0 then return text .. ", " .. entry.bank .. " in the bank" end
    return text
end

function Supplies:MissingText()
    local list, count, unknown = self:Missing(true)
    if unknown then return "Your bags are not loaded yet." end
    if count == 0 then return "Everything packed." end
    local lines = {}
    for index = 1, count do
        local entry = list[index]
        lines[index] = countText(entry) .. (entry.bank == 0 and ", none in the bank" or "")
    end
    if list[1].bank == nil then lines[count + 1] = "Open your bank once to see what is in it." end
    return table.concat(lines, "\n")
end

function Supplies:TownPanel()
    local panel = self.panel
    if panel then return panel end
    panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    panel:SetFrameStrata("HIGH")
    panel:SetClampedToScreen(true)
    local BarUtils = self.addon.BarUtils
    BarUtils:CreateBackdrop(panel, EDGE[1], EDGE[2], EDGE[3], 1, BarUtils.BACKDROP_TEXTURES.Solid, FILL[1], FILL[2], FILL[3], 0.95, 8, 2)
    panel.title = crispText(panel, 14, WHITE)
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -9)
    panel.take = crispText(panel, 13, TINT)
    panel.take:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
    panel.none = crispText(panel, 12, GREY)
    panel.none:SetPoint("TOPLEFT", panel.take, "BOTTOMLEFT", 0, -6)
    panel:Hide()
    self.panel = panel
    return panel
end

function Supplies:ReadVendor(again)
    local sold = self.sold
    wipe(sold)
    if self.town ~= "vendor" then return end
    local total = GetMerchantNumItems and Plain(GetMerchantNumItems())
    local read = GetMerchantItemID
    local unknown = total == 0
    for index = 1, read and type(total) == "number" and total or 0 do
        local id = Plain(read(index))
        if type(id) == "number" then sold[id] = true else unknown = true end
    end
    if again then
        self:ShowTown()
    elseif unknown then
        C_Timer.After(SELL_WAIT, runSelling)
    end
end

function Supplies:Lists(place)
    return self.on and self.db.supplyList ~= false and self.db.supplyMoments[place] ~= false
end

function Supplies:ShowTown()
    local take, none = self.lines, self.absent
    wipe(take)
    wipe(none)
    local place = Stock.AtBank() and "bank" or self.town
    if place and self:Lists(place) then
        local list, count, unknown = self:Missing(true)
        if unknown then count = 0 end
        if place == "vendor" then count = Model.Sold(list, count, self.context, self.sold) end
        for index = 1, count do
            local entry = list[index]
            local bank = entry.bank
            if place ~= "bank" then
                take[#take + 1] = countText(entry)
            elseif bank and bank > 0 then
                take[#take + 1] = entry.kind.name .. ": " .. math_min(entry.target - entry.count, bank) .. " of " .. bank
            elseif bank then
                none[#none + 1] = entry.kind.name
            end
        end
    end
    if #take + #none == 0 then
        if self.panel then self.panel:Hide() end
        return
    end
    local panel = self:TownPanel()
    panel.title:SetText(Model.MOMENT[place].list)
    panel.take:SetText(#take > 0 and table.concat(take, "\n") or "Nothing you need is here.")
    panel.none:SetText(#none > 0 and "Not in the bank:\n" .. table.concat(none, "\n") or "")
    local wide = math_max(panel.title:GetStringWidth(), panel.take:GetStringWidth(), #none > 0 and panel.none:GetStringWidth() or 0)
    local tall = 14 + 13 * math_max(1, #take) * 1.15 + (#none > 0 and 12 * (#none + 1) * 1.15 + 6 or 0)
    panel:SetSize(math_floor(wide + 21), math_floor(tall + 28))
    panel:ClearAllPoints()
    local window = _G[WINDOWS[place]]
    if window and window.IsVisible and window:IsVisible() then
        panel:SetPoint("TOPLEFT", window, "TOPRIGHT", 8, 0)
        if place ~= "bank" and not hooked[place] then
            hooked[place] = window
            window:HookScript("OnHide", onWindowHide)
        end
    else
        panel:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
    panel:Show()
end

function Supplies:StopFades()
    for _, row in pairs(self.rows) do
        if row.leaving then
            row.leaving = false
            row.gone:Stop()
        end
    end
end

function Supplies:Watcher()
    local frame = self.frame
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, ...) Supplies:OnEvent(...) end)
        self.frame = frame
    end
    return frame
end

function Supplies:Settle()
    if SA_AfterCombat.Hold(OWNER, self.Settle, self) then return end
    if self.on or self.unlocked then self:Build() end
    self:Style()
    self:Check()
end

function Supplies:Window(place)
    if self.town == nil and place == nil then return end
    self.town = place
    if self.townQueued then return end
    self.townQueued = true
    C_Timer.After(0, runTown)
end

local ON = {}

function ON.PLAYER_CONTROL_LOST(self)
    if self.flightPending or self.moments.flying or Fighting() then return false end
    self.flightPending = true
    C_Timer.After(FLIGHT_CHECK, runFlight)
    return false
end

function ON.PLAYER_CONTROL_GAINED(self, now)
    return self.moments:Landed(now)
end

function ON.PLAYER_UPDATE_RESTING(self, now)
    return self.moments:Rested(now)
end

function ON.ZONE_CHANGED_NEW_AREA(self, now)
    local zone = GetZoneText and Plain(GetZoneText())
    if type(zone) == "string" and zone ~= "" then self.moments:Zone(zone, now) end
    return true
end

function ON.PLAYER_DEAD(self)
    self.moments:Died()
    return true
end

function Supplies:WatchMoments(on)
    local frame, watched, chosen = self:Watcher(), self.watched, self.db.supplyMoments
    for key, events in pairs(MOMENT_EVENTS) do
        local wants = on and chosen[key] ~= false and (not Model.MOMENT[key].list or self.db.supplyList ~= false)
        if wants ~= (watched[key] or false) then
            watched[key] = wants
            for index = 1, #events do
                if wants then pcall(frame.RegisterEvent, frame, events[index]) else frame:UnregisterEvent(events[index]) end
            end
            if self.town == key then self.town = nil end
        end
    end
end

function Supplies:OnEvent(event, login, reload)
    if OPENS[event] then return self:Window(OPENS[event]) end
    if CLOSES[event] then
        if self.town == CLOSES[event] then self:Window(nil) end
        return
    end
    if CALLS[event] then
        if self.moments:Happened(CALLS[event], GetTime()) then self:Request() end
        return
    end
    local handle = ON[event]
    if handle and not handle(self, GetTime()) then return end
    if event == "PLAYER_REGEN_DISABLED" then
        self.moments:Fight()
        if self.controls then self.controls:Reset() end
        self:StopFades()
        return
    end
    if event == "READY_CHECK" then
        if self.db.supplyReady ~= false then self.moments:Ready(GetTime()) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        wipe(self.rung)
        self.moments:Look()
        self:Window(nil)
        if login or reload then
            self.moments:Login(GetTime())
        else
            C_Timer.After(ENTRY_WAIT, runEntry)
        end
    end
    self:Request()
end

function Supplies:Apply(db)
    self.db = db
    self:ApplyTheme()
    local on = db.enabled and db.supplies and true or false
    self.unlocked = db.enabled and db.locked == false
    self.moments:Use(db, on)
    if on ~= (self.on or false) then
        self.on = on
        local frame = self:Watcher()
        frame:UnregisterAllEvents()
        wipe(self.watched)
        self.town = nil
        Auras.Watch(OWNER, on and runRequest or nil)
        Stock.Watch(OWNER, on and onStock or nil)
        if on then
            for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
            pcall(frame.RegisterUnitEvent, frame, "UNIT_INVENTORY_CHANGED", "player")
            local char = self.addon.db1.char
            char.supplyBank = char.supplyBank or {}
            self.items = self.items or Model.Items()
            Stock.KeepBank(char.supplyBank, self.items, onBank)
        else
            Stock.KeepBank(nil)
        end
    end
    if on or self.frame then self:WatchMoments(on) end
    if self.panel then self:ShowTown() end
    if not (on or self.holder or self.unlocked) then return end
    self:Settle()
end

SA_Supplies = Supplies
