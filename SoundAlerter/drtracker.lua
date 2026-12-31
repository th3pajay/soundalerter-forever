local SoundAlerter = SoundAlerter
local DRTracker = {}

local Model = SA_DRModel
local Plain = SA_COMPAT.Plain
local GetTime = GetTime
local issecretvalue = issecretvalue or function() return false end

local UNITS = { "player", "target", "focus" }
local SPOT_DEFAULTS = { player = { 0, -150 }, target = { 0, -200 }, focus = { 0, -250 } }
local SPOT_NAMES = { player = "Player DR", target = "Target DR", focus = "Focus DR" }
local MAX_AURAS = 40
local LAND_WAIT = 0.5
local RENEWED = 0.5
local TEST_TIME = 8
local EDGE_SIZE = 16
local INSET = 4
local TEXT_RATIO = 0.42
local TAG_HEIGHT = 0.3
local TAG_WIDTH = 0.55
local LEVEL_WIDTH = 0.5
local LEVEL_MIN = 30
local LEVEL_FONT = "Fonts\\ARIALN.TTF"
local BADGE_FONT = 10
local RESET_ALPHA = 0.7
local RESET_SHADE = 0.75
local RESET_SWIPE = 0.45
local CC_SWIPE = 0.65
local FONT = "Fonts\\FRIZQT__.TTF"
local BG_FILE = "Interface\\DialogFrame\\UI-DialogBox-Background"
local WHITE = { 1, 1, 1 }
local GREY = { 0.75, 0.78, 0.84 }


local IMMUNE_VOICE = "immune.mp3"

local records = {}
local watch = { player = { auras = {} }, target = { auras = {} }, focus = { auras = {} } }
local playerKey
local present = {}
local NO_KEY = { target = "unit:target", focus = "unit:focus" }

function DRTracker:Category(aura)
    if type(aura) ~= "table" or issecretvalue(aura) then return nil end
    if Plain(aura.isHarmful) == false then return nil end
    local id = Plain(aura.spellId)
    local category = Model.Known(id)
    if category == nil then category = Model.CategoryOf(id, Plain(aura.name)) end
    if not category then return nil end
    return category, id
end

function DRTracker:Wants(unit, category)
    local set = self.db.cats[unit]
    return set ~= nil and set[category] == true
end

function DRTracker:SayImmune(category, unit)
    local addon = self.addon
    if not (self.db.say[unit] and addon) then return end
    if not addon.Emitter:Open("dr") then return end
    addon:Debug("DR", "%s on %s: next is immune", category, unit)
    local context = addon.Emitter:Context("dr")
    context.sound = IMMUNE_VOICE
    addon.Emitter:Emit(context)
end

local function Record(key, category)
    local list = records[key]
    if not list then
        list = {}
        records[key] = list
    end
    local record = list[category]
    if not record then
        record = Model.New()
        list[category] = record
    end
    return record
end

local function Timing(aura)
    local expires, duration = Plain(aura.expirationTime), Plain(aura.duration)
    if type(expires) ~= "number" or expires <= 0 or type(duration) ~= "number" or duration <= 0 then return nil, nil end
    return expires, duration
end

local function IconOf(aura, id)
    local icon = aura.icon
    if icon == nil and id and C_Spell and C_Spell.GetSpellTexture then icon = C_Spell.GetSpellTexture(id) end
    return icon
end

function DRTracker:KeyFor(unit)
    if unit == "player" then
        if not playerKey then
            local guid = Plain(UnitGUID("player"))
            playerKey = type(guid) == "string" and guid ~= "" and guid or "unit:player"
        end
        return playerKey
    end
    if not UnitExists(unit) then return nil end
    if Plain(UnitCanAttack("player", unit)) == false then return nil end
    local key, byName = SA_Plates.UnitKey(unit)
    if not key or (byName and Plain(UnitIsPlayer(unit)) ~= true) then return NO_KEY[unit] end
    return key
end

local function Hidden()
    if InCombatLockdown() then return true end
    if not (C_Secrets and C_Secrets.ShouldAurasBeSecret) then return false end
    local ok, hidden = pcall(C_Secrets.ShouldAurasBeSecret)
    return ok and Plain(hidden) ~= false
end

function DRTracker:Learn(record, id, duration)
    if not id or not duration or record.count ~= 1 then return end
    local lengths = self.db.lengths
    lengths[id] = Model.FullLength(duration, lengths[id])
end

function DRTracker:Length(id, category)
    local tracker = SoundAlerter.SpellTracker
    return self.db.lengths[id] or (tracker and tracker.state and tracker.state:Length(id)) or Model.CATEGORIES[category].base
end

function DRTracker:Count(record, unit, aura, category, id, now)
    local expires, duration = Timing(aura)
    local _, immune = Model.Apply(record, now, IconOf(aura, id), expires, duration)
    record.landID, record.landAt, record.castID, record.control = id, now, nil, nil
    self:Learn(record, id, duration)
    if immune then self:SayImmune(category, unit) end
end

function DRTracker:Land(unit, aura, category, id)
    local state = watch[unit]
    local record = Record(state.key, category)
    local now = GetTime()
    local instance = Plain(aura.auraInstanceID)
    local expires, duration = Timing(aura)
    local up = Model.Up(record, now)
    local same = up and instance ~= nil and record.instance == instance and not (expires and record.expires and expires > record.expires + RENEWED)
    if instance then state.auras[instance] = category end
    record.unit, record.instance = unit, instance
    if Model.Claim(record, now, id) then
        Model.Hold(record, expires, duration)
        self:Learn(record, id, duration)
        return
    end
    if same or (up and record.appliedAt == now and record.castID == nil) then return end
    self:Count(record, unit, aura, category, id, now)
end

function DRTracker:Rescan(unit)
    local state = watch[unit]
    wipe(state.auras)
    if not state.key then return false end
    for category in pairs(present) do present[category] = nil end
    local getAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    local whole = false
    state.changed = false
    if getAura and not (state.blind and Hidden()) then
        state.readable = false
        local ok, done = pcall(self.Scan, self, unit, state, getAura)
        local hidden = Hidden()
        whole = ok and done and not hidden
        state.blind = hidden and not (ok and done) and not state.readable
    end
    local list = records[state.key]
    if not list then return state.changed end
    local now = GetTime()
    for category, record in pairs(list) do
        if not present[category] and Model.Up(record, now) and not Model.Pending(record, now) then
            local ended
            if whole then
                ended = Model.Fade(record, now, Model.RESET)
            else
                ended = Model.Lose(record, now, Model.RESET, Model.CATEGORIES[category].base)
            end
            if ended then state.changed = true end
        end
    end
    return state.changed
end

function DRTracker:Scan(unit, state, getAura)
    local now, whole = GetTime(), true
    for index = 1, MAX_AURAS do
        local aura = getAura(unit, index, "HARMFUL")
        if aura == nil then break end
        if issecretvalue(aura) then return false end
        local category, id = self:Category(aura)
        if category or Plain(aura.spellId) ~= nil then
            state.readable = true
        else
            whole = false
        end
        if category and self:Wants(unit, category) then
            present[category] = aura
            local instance = Plain(aura.auraInstanceID)
            if instance then state.auras[instance] = category end
            local record = Record(state.key, category)
            record.unit, record.instance = unit, instance
            local expires, duration = Timing(aura)
            if Model.Expired(record, now) or (record.fadeAt and now >= record.fadeAt) then
                self:Count(record, unit, aura, category, id, now)
                state.changed = true
            else
                Model.Claim(record, now, id)
                if Model.Hold(record, expires, duration) then state.changed = true end
            end
        end
    end
    return whole
end

function DRTracker:OnCast(spellID)
    local id, key = Plain(spellID), watch.target.key
    local category = key and Model.Known(id)
    if not category or not self:Wants("target", category) then return end
    if not Model.Applies(category, Plain(UnitIsPlayer("target")) == true) then return end
    local now = GetTime()
    local record = Record(key, category)
    local count, immune = Model.Cast(record, now, id, C_Spell.GetSpellTexture(id), self:Length(id, category), Model.RESET)
    if not count then return end
    self:Refresh(key, "target")
    local name = SA_COMPAT.GetSpellInfo(id)
    if not name or SA_CooldownView.State(name) ~= false then
        if immune then self:SayImmune(category, "target") end
        return
    end
    C_Timer.After(LAND_WAIT, function()
        if SA_CooldownView.State(name) == false then
            if Model.Uncast(record, now) then self:Refresh(key, "target") end
        elseif immune then
            self:SayImmune(category, "target")
        end
    end)
end

local controlAura = {}

local function ControlEntry(index)
    if not C_LossOfControl then return nil end
    local ok, data = pcall(C_LossOfControl.GetActiveLossOfControlData, index)
    if not ok or type(data) ~= "table" or issecretvalue(data) then return nil end
    return data, Plain(data.spellID)
end

local function ControlCategory(id)
    local category = Model.Known(id)
    if category == nil then category = Model.CategoryOf(id, SA_COMPAT.GetSpellInfo(id)) end
    return category or nil
end

function DRTracker:OnControl(first, second)
    local key = watch.player.key
    local index = key and SA_LossOfControl.PlayerIndex(Plain(first), Plain(second))
    if not index then return end
    local data, id = ControlEntry(index)
    local category = id and ControlCategory(id)
    if not category or not self:Wants("player", category) then return end
    local start, duration = Plain(data.startTime), Plain(data.duration)
    controlAura.auraInstanceID, controlAura.icon = data.auraInstanceID, data.iconTexture
    controlAura.duration, controlAura.expirationTime = duration, start and duration and start + duration or nil
    self:Land("player", controlAura, category, id)
    records[key][category].control = true
    self:Refresh(key, "player")
end

local function Controlled(list, now)
    for _, record in pairs(list) do
        if record.control and Model.Up(record, now) then return true end
    end
    return false
end

function DRTracker:OnControlUpdate()
    local key = watch.player.key
    local list = key and records[key]
    if not list or not C_LossOfControl or not Controlled(list, GetTime()) then return end
    local ok, count = pcall(C_LossOfControl.GetActiveLossOfControlDataCount)
    count = ok and Plain(count) or nil
    if type(count) ~= "number" then return end
    for category in pairs(present) do present[category] = nil end
    for index = 1, count do
        local _, id = ControlEntry(index)
        if not id then return end
        local category = ControlCategory(id)
        if category then present[category] = true end
    end
    local now, changed = GetTime(), false
    for category, record in pairs(list) do
        if record.control and not present[category] and Model.Up(record, now) and Model.Fade(record, now, Model.RESET) then changed = true end
    end
    if changed then self:Refresh(key, "player") end
end

function DRTracker:Lose(unit)
    local state = watch[unit]
    local key = state.key
    if not key then return end
    for _, other in ipairs(UNITS) do
        if other ~= unit and watch[other].key == key then return end
    end
    local list = records[key]
    if not list then return end
    local now = GetTime()
    for category, record in pairs(list) do
        Model.Lose(record, now, Model.RESET, Model.CATEGORIES[category].base)
    end
end

local rescanQueue = SA_Coalesce.New(function(flush) C_Timer.After(0, flush) end, function(unit)
    local state = watch[unit]
    if not state or not state.key then return end
    if DRTracker:Rescan(unit) then DRTracker:Refresh(state.key, unit) end
end)

function DRTracker:Switch(unit)
    rescanQueue.Cancel(unit)
    self:Lose(unit)
    local state = watch[unit]
    wipe(state.auras)
    records[NO_KEY[unit]] = nil
    state.key = self.db[unit] and self:KeyFor(unit) or nil
    state.blind = false
    self:Rescan(unit)
    self:Refresh(state.key, unit)
end

function DRTracker:OnAura(unit, info)
    local state = watch[unit]
    if not state or not state.key then return end
    if type(info) ~= "table" or issecretvalue(info) then
        rescanQueue.Request(unit)
        return
    end
    local full, added, removed = info.isFullUpdate, info.addedAuras, info.removedAuraInstanceIDs
    if issecretvalue(full) or issecretvalue(added) or issecretvalue(removed) or full then
        rescanQueue.Request(unit)
        return
    end
    local changed = false
    if added then
        for _, aura in ipairs(added) do
            local category, id = self:Category(aura)
            if category and self:Wants(unit, category) then
                self:Land(unit, aura, category, id)
                changed = true
            end
        end
    end
    if removed then
        local now = GetTime()
        for _, instance in ipairs(removed) do
            local plain = Plain(instance)
            local category = plain and state.auras[plain]
            if category then
                state.auras[plain] = nil
                local list = records[state.key]
                local record = list and list[category]
                if record and record.instance == plain and Model.Fade(record, now, Model.RESET) then changed = true end
            end
        end
    end
    if changed then self:Refresh(state.key, unit) end
end

local function OnEvent(_, event, unit, info, spellID)
    if event == "UNIT_AURA" then
        DRTracker:OnAura(unit, info)
    elseif event == "PLAYER_TARGET_CHANGED" then
        DRTracker:Switch("target")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        DRTracker:Switch("focus")
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        DRTracker:OnCast(spellID)
    elseif event == "LOSS_OF_CONTROL_ADDED" then
        DRTracker:OnControl(unit, info)
    elseif event == "LOSS_OF_CONTROL_UPDATE" then
        DRTracker:OnControlUpdate()
    end
end

local function Watched(key)
    return watch.target.key == key or watch.focus.key == key or watch.player.key == key
end

function DRTracker:Prune(now)
    for key, list in pairs(records) do
        local watched = Watched(key)
        for category, record in pairs(list) do
            if not watched then Model.Cap(record, now, Model.RESET, Model.CATEGORIES[category].base) end
            if Model.Expired(record, now) then list[category] = nil end
        end
        if next(list) == nil then records[key] = nil end
    end
end

local function OnTimer(token)
    if token ~= DRTracker.timerToken then return end
    DRTracker.timerToken = nil
    DRTracker:Refresh()
end

local function OnTicket()
    DRTracker.ticket = nil
    DRTracker.timerAt = nil
    DRTracker:Refresh()
end

function DRTracker:Schedule(now)
    local soonest
    for key, list in pairs(records) do
        local watched = Watched(key)
        for category, record in pairs(list) do
            local at = Model.NextChange(record, now)
            if not at and not watched then at = Model.Deadline(record, Model.CATEGORIES[category].base) end
            if at and (not soonest or at < soonest) then soonest = at end
        end
    end
    if self.testUntil and (not soonest or self.testUntil < soonest) then soonest = self.testUntil end
    if self.timerAt == soonest and (self.ticket or self.timerToken) then return end
    if self.ticket then
        self.ticket:Cancel()
        self.ticket = nil
    end
    self.timerToken, self.timerAt = nil, soonest
    if not soonest then return end
    local delay = math.max(0.05, soonest - now + 0.05)
    if C_Timer.NewTimer then
        self.ticket = C_Timer.NewTimer(delay, OnTicket)
    else
        local token = {}
        self.timerToken = token
        C_Timer.After(delay, function() OnTimer(token) end)
    end
end

local function Numbers(cooldown)
    for _, region in ipairs({ cooldown:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then return region end
    end
    return nil
end

local function Badge(icon, cooldown, font)
    local tag = CreateFrame("Frame", nil, icon)
    tag:SetFrameLevel(cooldown:GetFrameLevel() + 2)
    tag.edge = tag:CreateTexture(nil, "BACKGROUND")
    tag.edge:SetPoint("TOPLEFT", tag, "TOPLEFT", -1, 1)
    tag.edge:SetPoint("BOTTOMRIGHT", tag, "BOTTOMRIGHT", 1, -1)
    tag.edge:SetColorTexture(0, 0, 0, 1)
    tag.fill = tag:CreateTexture(nil, "BORDER")
    tag.fill:SetAllPoints(tag)
    tag.text = tag:CreateFontString(nil, "OVERLAY")
    tag.text:SetFont(font, BADGE_FONT, "")
    tag.text:SetPoint("CENTER", tag, "CENTER", 0, 0)
    return tag
end

function DRTracker:CreateIcon(holder)
    local icon = CreateFrame("Frame", nil, holder, "BackdropTemplate")
    self.addon.BarUtils:CreateBackdrop(icon, 0.3, 0.3, 0.3, 1, BG_FILE, 0, 0, 0, 0.8, EDGE_SIZE, INSET)
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", icon, "TOPLEFT", INSET, -INSET)
    texture:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -INSET, INSET)
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon.texture = texture
    local cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cooldown:SetAllPoints(texture)
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(false)
    cooldown:SetDrawBling(false)
    icon.cooldown = cooldown
    icon.numbers = Numbers(cooldown)
    icon.tag = Badge(icon, cooldown, FONT)
    icon.level = Badge(icon, cooldown, LEVEL_FONT)
    icon.level.fill:SetColorTexture(0.08, 0.09, 0.12, 1)
    icon.level:Hide()
    icon.levels = false
    icon.visible = false
    icon:Hide()
    return icon
end

function DRTracker:CreateRow(unit)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(1, 1)
    local default = SPOT_DEFAULTS[unit]
    holder.anchor = self.screen:Add(holder, {
        name = SPOT_NAMES[unit],
        x = default[1], y = default[2],
        store = {
            read = function()
                local db = DRTracker.db
                local spot = db and db.spots and db.spots[unit]
                if spot then return spot.x, spot.y end
            end,
            write = function(x, y)
                local db = DRTracker.db
                if not db then return end
                db.spots = db.spots or {}
                db.spots[unit] = { x = x, y = y }
            end,
        },
    })
    holder.icons = {}
    holder.unit = unit
    holder:Hide()
    return holder
end

function DRTracker:Place(unit)
    local holder = self.rows[unit]
    holder.anchor:Place()
    holder.count = nil
end

local function Size(icon, size, text)
    if icon.size == size then return end
    icon.size = size
    icon:SetSize(size, size)
    local tag = icon.tag
    tag:SetSize(math.floor(size * TAG_WIDTH + 0.5), math.floor(size * TAG_HEIGHT + 0.5))
    tag:ClearAllPoints()
    tag:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
    tag.text:SetFont(FONT, math.max(6, math.floor(size * TAG_HEIGHT * 0.8)), "")
    local level = icon.level
    local height = math.floor(size * TAG_HEIGHT + 0.5)
    local ppu = DRTracker.addon.BarUtils:PixelsPerUnit(icon)
    level:SetSize(math.floor(size * LEVEL_WIDTH + 0.5), height)
    level:ClearAllPoints()
    level:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
    level.text:SetFont(LEVEL_FONT, math.max(1, math.floor(height * ppu + 0.5)) / ppu, "")
    level.text:SetShadowColor(0, 0, 0, 1)
    level.text:SetShadowOffset(1 / ppu, -1 / ppu)
    if icon.numbers then icon.numbers:SetFont(FONT, text, "OUTLINE") end
end

function DRTracker:Dress(icon, db)
    Size(icon, db.size, math.max(8, math.floor(db.size * TEXT_RATIO)))
    if icon.tags ~= db.tags then
        icon.tags = db.tags
        icon.tag:SetShown(db.tags)
    end
    local levels = db.levels and db.size >= LEVEL_MIN or false
    if icon.levels ~= levels then
        icon.levels = levels
        icon.level:SetShown(levels)
    end
    if icon.digits ~= db.numbers then
        icon.digits = db.numbers
        icon.cooldown:SetHideCountdownNumbers(not db.numbers)
    end
end

function DRTracker:Paint(icon, category, record, now)
    local up = Model.Up(record, now)
    local phase = up and "up" or "reset"
    if icon.record == record and icon.version == record.version and icon.phase == phase and icon.category == category then return end
    icon.record, icon.version, icon.phase, icon.category = record, record.version, phase, category

    local level = Model.Level(record.count)
    icon:SetBackdropBorderColor(level[1], level[2], level[3], 1)
    icon.texture:SetTexture(record.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    icon.level.text:SetText(Model.LevelText(record.count))
    local info = Model.CATEGORIES[category]
    icon.tag.fill:SetColorTexture(info.color[1], info.color[2], info.color[3], 1)
    icon.tag.text:SetText(info.tag)
    icon.tag.text:SetTextColor(0, 0, 0, 1)

    local cooldown = icon.cooldown
    local color = WHITE
    if up then
        icon.texture:SetDesaturated(false)
        icon.texture:SetVertexColor(1, 1, 1)
        icon:SetAlpha(1)
        cooldown:SetSwipeColor(0, 0, 0, CC_SWIPE)
        if record.expires and record.duration then
            cooldown:SetCooldown(record.expires - record.duration, record.duration)
        elseif record.fadeAt then
            cooldown:SetCooldown(record.appliedAt, record.fadeAt - record.appliedAt)
        else
            local object = record.instance and record.unit and C_UnitAuras.GetAuraDuration and C_UnitAuras.GetAuraDuration(record.unit, record.instance)
            if object and cooldown.SetCooldownFromDurationObject then
                cooldown:SetCooldownFromDurationObject(object, true)
            else
                cooldown:Clear()
            end
        end
    else
        icon.texture:SetDesaturated(true)
        icon.texture:SetVertexColor(RESET_SHADE, RESET_SHADE, RESET_SHADE)
        icon:SetAlpha(RESET_ALPHA)
        cooldown:SetSwipeColor(0, 0, 0, RESET_SWIPE)
        cooldown:SetCooldown(record.fadeAt, record.resetAt - record.fadeAt)
        color = GREY
    end
    if icon.numbers then icon.numbers:SetTextColor(color[1], color[2], color[3], 1) end
end

local TEST_COUNTS = { 1, 2, 3, 1 }

function DRTracker:TestRecords(now)
    local list = self.testRecords
    if not list then
        list = {}
        self.testRecords = list
    end
    local shown = 0
    for _, category in ipairs(Model.ORDER) do
        if shown < #TEST_COUNTS then
            shown = shown + 1
            local record = list[category] or Model.New()
            list[category] = record
            if record.testAt ~= self.testUntil then
                record.testAt = self.testUntil
                local _, _, icon = SA_COMPAT.GetSpellInfo(Model.CATEGORIES[category].icon)
                record.count = TEST_COUNTS[shown]
                record.icon = icon
                record.appliedAt = now
                record.expires, record.duration, record.estimate = nil, nil, false
                if shown % 2 == 1 then
                    record.fadeAt, record.resetAt = now + 4, now + 4 + Model.RESET
                else
                    record.fadeAt, record.resetAt = now, now + Model.RESET
                end
                record.version = record.version + 1
            end
        end
    end
    return list
end

function DRTracker:Render(unit, now)
    local holder, db = self.rows[unit], self.db
    local list
    if self.testUntil then
        list = self:TestRecords(now)
    elseif db.enabled and db[unit] and watch[unit].key then
        list = records[watch[unit].key]
    end
    local size, spacing = db.size, db.spacing
    local cats = db.cats[unit] or {}
    local count = 0
    if list then
        for _, category in ipairs(Model.ORDER) do
            local record = list[category]
            if record and cats[category] and not Model.Expired(record, now) then
                count = count + 1
                local icon = holder.icons[count]
                if not icon then
                    icon = self:CreateIcon(holder)
                    holder.icons[count] = icon
                end
                self:Dress(icon, db)
                self:Paint(icon, category, record, now)
                if not icon.visible then
                    icon.visible = true
                    icon:Show()
                end
            end
        end
    end
    for index = count + 1, #holder.icons do
        local icon = holder.icons[index]
        if icon.visible then
            icon.visible = false
            icon:Hide()
            icon.record = nil
        end
    end

    if holder.count ~= count or holder.size ~= size or holder.spacing ~= spacing then
        holder.count, holder.size, holder.spacing = count, size, spacing
        local step = size + spacing
        for index = 1, count do
            local icon = holder.icons[index]
            icon:ClearAllPoints()
            icon:SetPoint("LEFT", holder, "LEFT", (index - 1) * step, 0)
        end
        holder:SetSize(math.max(size * 3, count * step - spacing), size)
    end
    holder:SetShown(count > 0 or (not db.locked and db.enabled) or false)
end

function DRTracker:Refresh(key, unit)
    if not self.rows then return end
    local now = GetTime()
    if self.testUntil then
        if now >= self.testUntil then self.testUntil = nil end
        key, unit = nil, nil
    end
    self:Prune(now)
    for _, other in ipairs(UNITS) do
        if not unit or other == unit or (key and watch[other].key == key) then self:Render(other, now) end
    end
    self:Schedule(now)
end

function DRTracker:Listen(target, focus, player)
    local mode = (target and 1 or 0) + (focus and 2 or 0) + (player and 4 or 0)
    if self.listening == mode then return end
    self.listening = mode
    local selfEvents = self.selfEvents
    selfEvents:UnregisterAllEvents()
    if player then
        selfEvents:RegisterUnitEvent("UNIT_AURA", "player")
        pcall(selfEvents.RegisterUnitEvent, selfEvents, "LOSS_OF_CONTROL_ADDED", "player")
        pcall(selfEvents.RegisterUnitEvent, selfEvents, "LOSS_OF_CONTROL_UPDATE", "player")
    end
    local events = self.events
    events:UnregisterAllEvents()
    if target and focus then
        events:RegisterUnitEvent("UNIT_AURA", "target", "focus")
    elseif target or focus then
        events:RegisterUnitEvent("UNIT_AURA", target and "target" or "focus")
    end
    if target then
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
        events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    end
    if focus then events:RegisterEvent("PLAYER_FOCUS_CHANGED") end
end

function DRTracker:GetSettings()
    return self.db
end

function DRTracker:CopyRow(from)
    local source = self.db.cats[from]
    if not source then return end
    for _, unit in ipairs(UNITS) do
        if unit ~= from then
            local set = self.db.cats[unit]
            for category in pairs(Model.CATEGORIES) do set[category] = source[category] == true end
        end
    end
    self:Apply()
end

local function Migrate(db)
    db.cats = db.cats or {}
    db.say = db.say or {}
    for _, unit in ipairs(UNITS) do db.cats[unit] = db.cats[unit] or {} end
    local old = db.categories
    if type(old) == "table" then
        for _, unit in ipairs(UNITS) do
            local set = db.cats[unit]
            for category, on in pairs(old) do
                if Model.CATEGORIES[category] then set[category] = on and true or false end
            end
        end
    end
    db.categories = nil
    if db.voice ~= nil then
        db.say.target, db.say.focus = db.voice and true or false, db.voice and true or false
        db.voice = nil
    end
    if db.voicePlayer ~= nil then
        db.say.player = db.voicePlayer and true or false
        db.voicePlayer = nil
    end
end
DRTracker.Migrate = Migrate

function DRTracker:Apply()
    local db = self.db
    if not db or not self.rows then return end
    Migrate(db)
    db.spots = db.spots or {}
    db.lengths = db.lengths or {}
    self:Listen(db.enabled and db.target, db.enabled and db.focus, db.enabled and db.player)
    if not db.enabled then
        wipe(records)
        for _, unit in ipairs(UNITS) do
            watch[unit].key = nil
            wipe(watch[unit].auras)
        end
    end
    self.screen:SetLocked(db.locked, db.enabled)
    for _, unit in ipairs(UNITS) do
        self:Place(unit)
        if db.enabled then
            local key = db[unit] and self:KeyFor(unit) or nil
            if key ~= watch[unit].key then
                self:Lose(unit)
                wipe(watch[unit].auras)
                watch[unit].key = key
                watch[unit].blind = false
                self:Rescan(unit)
            end
        end
    end
    self:Refresh()
end

function DRTracker:RunTest()
    if not self.rows then return end
    self.testUntil = GetTime() + TEST_TIME
    self:Refresh()
end

function DRTracker:Initialize()
    if self.initialized then return end
    self.events = CreateFrame("Frame")
    self.events:SetScript("OnEvent", OnEvent)
    self.selfEvents = CreateFrame("Frame")
    self.selfEvents:SetScript("OnEvent", OnEvent)
    self.screen = self.addon.BarUtils:Anchors()
    self.rows = { player = self:CreateRow("player"), target = self:CreateRow("target"), focus = self:CreateRow("focus") }
    self.initialized = true
end

DRTracker.records = records
DRTracker.watch = watch
SoundAlerter.DRTracker = DRTracker
local function SwitchProfile(module)
    wipe(records)
    module:Apply(nil)
end
SA_Modules.Register({ key = "DRTracker", module = DRTracker, db = "drTracker", whole = true, title = "Diminishing Returns", nav = { section = "Displays", order = 29 }, options = "BuildDRTrackerOptions", enabled = { "enabled" }, profile = SwitchProfile })
