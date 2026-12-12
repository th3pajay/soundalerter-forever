local SoundAlerter = SoundAlerter
local Notices = {}

local Model = SoundAlerter.NoticesModel
local Plain = SA_COMPAT.Plain

local SPACING = 2
local DEFAULT_THRESHOLD = 20
local AVOIDS = Model.AVOIDS
local POP_FONT = "Fonts\\FRIZQT__.TTF"
local POP_GOLD = { 0.95, 0.76, 0.31 }
local POP_COUNT = "%s |cffe9e4d6x%d|r"
local POP_SIZE = 22
local POP_IN = 0.12
local POP_FADE = 0.35
local POP_FRESH = 1.6
local POP_BUMP = 1.25
local POP_ROW = 1.15
local POP_Y = 150
local TICK_FILE = "defensetick.mp3"
local BUFF_CYAN = { 0.37, 0.85, 0.91 }
local BUFF_SIZE = 20
local BUFF_Y = 60
local BUFF_FADE = 0.25
local BUFF_SETTLE = 0.25
local BUFF_RETRY = 2
local BUFF_DEMO = 4
local BUFF_CHIME_GAP = 1
local BUFF_PARTY = "%s: %d"
local BUFF_CLOCK = "%s |cffe9e4d6%d:%02d|r"
local CHIME_FILE = "buffchime.mp3"
local BREATH_TIMER = "BREATH"
local BREATH_EVENTS = { "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE" }
local BREATH_BLUE = { 0.44, 0.71, 1 }
local BREATH_SIZE = 20
local BREATH_RING = 2.4
local BREATH_BACK = 0.55
local BREATH_Y = 330
local BREATH_SECONDS = 15
local BREATH_BUMP = 1.25
local BREATH_BUMP_TIME = 0.2
local BREATH_FADE = 0.25
local BREATH_DEMO = 6
local RING_TEXTURE = "Interface\\AddOns\\SoundAlerter\\Textures\\cp_ring"
local ICON_SCALE = 0.85
local ICON_GAP = 4
local ICON_CROP = 0.08
local MAIN_HAND = 16
local PARTY_UNITS = { "party1", "party2", "party3", "party4" }
local BUFF_EVENTS = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "GROUP_ROSTER_UPDATE",
}
local DEMO_DEFS = {
    { key = "demoSelf", label = "Inner Fire", ids = {} },
    { key = "demoParty", label = "Fortitude", party = true, ids = {} },
}
local math_floor = math.floor
local TEXT_STEPS = 32
local EVENTS = {
    "DUEL_REQUESTED", "CONFIRM_SUMMON", "RESURRECT_REQUEST", "PARTY_INVITE_REQUEST", "UPDATE_BATTLEFIELD_STATUS",
    "LFG_PROPOSAL_SHOW", "READY_CHECK", "UPDATE_INVENTORY_DURABILITY",
}
local CAST_RED = { 1, 0.29, 0.24 }
local CAST_WHITE = { 1, 1, 1 }
local CAST_RESULTS = { interrupted = { "Interrupted", { 0.56, 0.82, 0.56 } }, failed = { "Failed", { 0.55, 0.57, 0.62 } } }
local CAST_FONT = "Fonts\\ARIALN.TTF"
local CAST_PLAIN = "Interface\\Buttons\\WHITE8X8"
local CAST_GREY = { 0.6, 0.64, 0.7 }
local CAST_Y = 220
local CAST_WIDTH = 240
local CAST_ICON = 22
local CAST_SPACE = 6
local CAST_LIFT = 2
local CAST_GAP = 6
local CAST_NAME = 15
local CAST_SUB = 11
local CAST_BAR = 2
local CAST_BAR_WIDTH = 160
local CAST_TROUGH = 0.35
local CAST_IN = 0.15
local CAST_HOLD = 0.6
local CAST_FADE = 0.3
local CAST_TICK_GAP = 0.5
local CAST_DEMO = 2.5
local CAST_DEMO_NAME = "Aimed Shot"
local CAST_DEMO_ICON = "Interface\\Icons\\INV_Spear_07"
local CAST_DISPATCH = "noticescast"
local CAST_SWAPS = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus" }
local SWAP_TINT = { 0.88, 0.66, 0.31 }
local SWAP_Y = 280
local SWAP_WIDTH = 220
local SWAP_ICON = 32
local SWAP_SPACE = 8
local SWAP_SIZE = 18
local SWAP_IN = 0.15
local SWAP_HOLD = 1.2
local SWAP_OUT = 0.4
local SWAP_DEMO_ICON = "Interface\\Icons\\INV_Staff_08"
local SWAP_DEMO_TEXT = "Healing weapons"
local SWAP_DEMO_COLOR = { 0.37, 0.83, 0.54 }
local INSTANT_EVENTS = { "PLAYER_REGEN_ENABLED", "UNIT_FACTION", "DUEL_FINISHED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }
local INSTANT_FACTION = { target = true, focus = true, player = true }
local INSTANT_TILE = 28
local INSTANT_GAP = 4
local INSTANT_MAX = 8
local INSTANT_FADE_IN = 0.1
local INSTANT_HOLD = 2
local INSTANT_FADE_OUT = 0.3
local INSTANT_ZONE_DELAY = 0.2
local INSTANT_ROWS = { { key = "target", kind = "buff" }, { key = "duel", kind = "debuff" }, { key = "focus", kind = "buff" } }

local function ReadDurability()
    local readings = {}
    if not GetInventoryItemDurability then return readings end
    for slot = 1, 18 do
        local ok, current, maximum = pcall(GetInventoryItemDurability, slot)
        if ok then
            current, maximum = Plain(current), Plain(maximum)
            if type(current) == "number" and type(maximum) == "number" then
                readings[#readings + 1] = { current, maximum }
            end
        end
    end
    return readings
end

local function ReadQueueStatuses()
    local statuses = {}
    if not (GetMaxBattlefieldID and GetBattlefieldStatus) then return statuses end
    local ok, limit = pcall(GetMaxBattlefieldID)
    limit = ok and Plain(limit) or nil
    if type(limit) ~= "number" then return statuses end
    for index = 1, limit do
        local readable, status = pcall(GetBattlefieldStatus, index)
        statuses[index] = readable and Plain(status) or "none"
    end
    return statuses
end

local function Name(value)
    value = Plain(value)
    if type(value) == "string" then return value end
    return nil
end

function Notices:GetSettings()
    return self.db
end


function Notices:Fire(key, who, test)
    local notice = Model.Find(key)
    if not notice or not self.db then return false end
    if not test then
        if not self.db.enabled or not self.db[key] then return false end
        if not notice.always and not self.addon.Emitter:Open("notice") then return false end
        if not Model.ShouldFire(self.fired, key, GetTime(), SPACING) then return false end
    end

    local context = self.addon.Emitter:Context(test and "preview" or notice.always and "noticeUrgent" or "notice")
    context.sound, context.channel, context.category = notice.file .. ".mp3", "Master", "noticeAlerts"
    local _, played = self.addon.Emitter:Emit(context)
    if self.db.flash and FlashClientIcon then pcall(FlashClientIcon) end
    if self.db.chat then self.addon:Print("|cffFF7D0ANotice|r: " .. Model.Message(notice, who)) end
    return true, played
end

function Notices:Preview(key)
    local _, played = self:Fire(key, "Test", true)
    return played
end

function Notices:CheckDurability()
    local percent = Model.LowestPercent(ReadDurability())
    if Model.DurabilityCrossing(self.durability, percent, self.db.durabilityThreshold or DEFAULT_THRESHOLD) then
        self:Fire("durability", nil)
    end
end

function Notices:CheckQueue()
    if Model.NewConfirmations(self.queue, ReadQueueStatuses()) > 0 then
        self:Fire("queue", nil)
    end
end

function Notices:OnEvent(event, ...)
    if event == "DUEL_REQUESTED" then
        self:Fire("duel", Name((...)))
    elseif event == "CONFIRM_SUMMON" then
        self:Fire("summon", nil)
    elseif event == "RESURRECT_REQUEST" then
        self:Fire("resurrect", Name((...)))
    elseif event == "PARTY_INVITE_REQUEST" then
        self:Fire("invite", Name((...)))
    elseif event == "UPDATE_BATTLEFIELD_STATUS" then
        self:CheckQueue()
    elseif event == "LFG_PROPOSAL_SHOW" then
        self:Fire("queue", nil)
    elseif event == "READY_CHECK" then
        self:Fire("readyCheck", Name((...)))
    elseif event == "UPDATE_INVENTORY_DURABILITY" then
        self:CheckDurability()
    end
end

local Lanes = {}

local function setTextScale(text, value)
    value = math_floor(value * TEXT_STEPS + 0.5) / TEXT_STEPS
    if (text.saTextScale or 1) == value then return end
    text.saTextScale = value
    text:SetTextScale(value)
end

local function popStart(animation)
    setTextScale(animation.text, animation.from)
end

local function popUpdate(animation)
    local from = animation.from
    setTextScale(animation.text, from + (1 - from) * animation:GetSmoothProgress())
end

local function popRest(animation)
    setTextScale(animation.text, 1)
end

function Lanes.Pop(group, text, from, duration, order)
    local pop = group:CreateAnimation("Animation")
    pop.text, pop.from = text, from
    pop:SetOrder(order)
    pop:SetDuration(duration)
    pop:SetSmoothing("OUT")
    pop:SetScript("OnPlay", popStart)
    pop:SetScript("OnUpdate", popUpdate)
    pop:SetScript("OnFinished", popRest)
    pop:SetScript("OnStop", popRest)
    return pop
end

function Lanes.Holder(owner, key, name, color, defaultY)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(180, 30)
    holder:SetFrameStrata("HIGH")
    local BarUtils = owner.addon.BarUtils
    local anchor = owner.screen:Add(holder, { name = name, tint = color, store = BarUtils.Keys(function() return owner.db end, key), x = 0, y = defaultY })
    return holder, anchor
end

function Lanes.Lane(holder, color, withIcon)
    local frame = CreateFrame("Frame", nil, holder)
    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    text:SetTextColor(color[1], color[2], color[3], 1)
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    local icon
    if withIcon then
        icon = frame:CreateTexture(nil, "OVERLAY")
        icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
        icon:SetPoint("RIGHT", text, "LEFT", -ICON_GAP, 0)
        icon:Hide()
    end
    frame:Hide()
    return { frame = frame, text = text, icon = icon }
end

function Lanes.IconSize(size)
    return math.floor(size * ICON_SCALE + 0.5)
end

function Lanes.Style(lanes, size)
    local iconSize = Lanes.IconSize(size)
    for index = 1, #lanes do
        local lane = lanes[index]
        lane.text:SetFont(POP_FONT, size, "OUTLINE")
        lane.frame:SetSize(size * 9, size * 1.4)
        if lane.icon then
            lane.icon:SetSize(iconSize, iconSize)
            lane.iconSpan = iconSize + ICON_GAP
        end
    end
    return size * POP_ROW
end

function Lanes.ShowIcon(lane, texture)
    local icon = lane.icon
    if not icon then return false end
    if texture and lane.iconTexture ~= texture then icon:SetTexture(texture) end
    local changed = (lane.iconTexture ~= nil) ~= (texture ~= nil)
    lane.iconTexture = texture
    icon:SetShown(texture ~= nil)
    return changed
end

function Lanes.Pin(lane)
    local span = lane.iconTexture and lane.iconSpan or 0
    local x = math_floor((span - lane.text:GetUnboundedStringWidth()) / 2 + 0.5)
    if lane.pin == x then return end
    lane.pin = x
    lane.text:ClearAllPoints()
    lane.text:SetPoint("LEFT", lane.frame, "CENTER", x, 0)
end

function Lanes.Place(lanes, holder, step, rows)
    for index = 1, #lanes do
        local row = rows[index]
        if row then
            local frame = lanes[index].frame
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", holder, "CENTER", 0, row * step)
        end
    end
end

local Defense = {}

local function popGroup(frame, text, from, lane)
    local group = frame:CreateAnimationGroup()
    Lanes.Pop(group, text, from, POP_IN, 1)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(Model.POP_WINDOW)
    fade:SetDuration(POP_FADE)
    fade:SetOrder(1)
    group:SetScript("OnFinished", lane.done)
    return group
end

function Defense:Build()
    local lanes = self.lanes
    if lanes then return lanes end
    self.holder, self.anchor = Lanes.Holder(self, "defense", "Defense pops", POP_GOLD, POP_Y)
    self.state = Model.NewLanes()
    self.rows = {}
    lanes = {}
    for index = 1, Model.POP_LANES do
        local state = self.state[index]
        local lane = Lanes.Lane(self.holder, POP_GOLD)
        local frame = lane.frame
        lane.done = function()
            frame:Hide()
            Model.Free(state)
        end
        lane.fresh = popGroup(frame, lane.text, POP_FRESH, lane)
        lane.bump = popGroup(frame, lane.text, POP_BUMP, lane)
        lanes[index] = lane
    end
    self.lanes = lanes
    self:Style()
    return lanes
end

function Defense:Style()
    if not self.lanes then return end
    self.step = Lanes.Style(self.lanes, self.db.defenseSize or POP_SIZE)
    self.anchor:Place()
end

function Defense:Pop(word)
    local lanes = self:Build()
    local now = GetTime()
    local index, fresh = Model.Pop(self.state, word, now, Model.POP_WINDOW)
    local lane, count = lanes[index], self.state[index].count
    if count > 1 then
        lane.text:SetFormattedText(POP_COUNT, word, count)
    else
        lane.text:SetText(word)
    end
    lane.fresh:Stop()
    lane.bump:Stop()
    if fresh then Lanes.Place(lanes, self.holder, self.step, Model.Rows(self.state, self.rows)) end
    lane.frame:Show()
    if fresh then lane.fresh:Play() else lane.bump:Play() end
    if self.db.defenseTick ~= false and Model.ShouldFire(self.fired, "defenseTick", now, Model.TICK_GAP) then
        self.addon:PlayVoice(self.tickPath, "Master")
    end
end

local function onCombat(_, _, _, action)
    local word = AVOIDS[Plain(action) or ""]
    if word then Defense:Pop(word) end
end

function Defense:Attach(owner)
    self.addon, self.screen, self.fired = owner.addon, owner.screen, owner.fired
end

function Defense:Try()
    self:Pop("Dodge")
    C_Timer.After(0.3, function() Defense:Pop("Dodge") end)
    C_Timer.After(0.7, function() Defense:Pop("Parry") end)
end

function Defense:Apply(db)
    self.db = db
    local wanted = db.enabled and db.defense
    local combat = self.frame
    self.tickPath = (self.addon.db1.profile.sapath or "") .. TICK_FILE
    if wanted and not combat then
        combat = CreateFrame("Frame")
        combat:SetScript("OnEvent", onCombat)
        self.frame = combat
    end
    if combat then
        combat:UnregisterAllEvents()
        if wanted then pcall(combat.RegisterUnitEvent, combat, "UNIT_COMBAT", "player") end
    end
    if db.enabled and db.locked == false then self:Build() end
    local lanes = self.lanes
    if not lanes then return end
    self:Style()
    if wanted then return end
    for index = 1, #lanes do
        local lane = lanes[index]
        lane.fresh:Stop()
        lane.bump:Stop()
        lane.done()
    end
end

local Buff = {}

local function NewBuffState()
    return {
        defs = {}, index = {}, have = {}, expires = {}, durations = {}, names = {}, probe = {},
        kinds = {}, counts = {}, ends = {}, active = {}, rows = {}, seen = {}, spellNames = {}, spellIcons = {},
        partyMissing = {}, partyDirty = {}, knownDirty = true, pending = false, combat = false,
    }
end

local function runBuffCheck() Buff:Check() end
local function runBuffClock() Buff:Clock() end

local function Dead()
    return Plain(UnitIsDeadOrGhost("player")) and true or false
end

local function Flag(value)
    if issecretvalue(value) then return nil end
    return value and true or false
end

local function KnowsAny(ids)
    local known = SA_COMPAT.IsSpellKnown
    for index = 1, #ids do
        if known(ids[index]) then return true end
    end
    return false
end

local function ScanLoop(read, unit, index, have, expires, durations, names)
    for slot = 1, 40 do
        local data = read(unit, slot, "HELPFUL")
        if data == nil then return true end
        if issecretvalue(data) then return false end
        local spellId = data.spellId
        if issecretvalue(spellId) then return false end
        local position = index[spellId or 0]
        if position then
            have[position] = true
            if expires then
                expires[position], durations[position], names[position] = Plain(data.expirationTime), Plain(data.duration), Plain(data.name)
            end
        end
    end
    return true
end

local function Scan(unit, index, have, expires, durations, names)
    local read = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not read then return false end
    local ok, complete = pcall(ScanLoop, read, unit, index, have, expires, durations, names)
    return ok and complete
end

local function ReadWeapons()
    if not GetWeaponEnchantInfo then return nil end
    local ok, hasMain, mainLeft, _, _, hasOff, offLeft = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    return Flag(hasMain), Plain(mainLeft), Flag(hasOff), Plain(offLeft)
end

local function Armed(slot)
    if slot == "off" then
        local test = C_PaperDollInfo and C_PaperDollInfo.OffhandHasWeapon
        if not test then return false end
        local ok, armed = pcall(test)
        return ok and Plain(armed) and true or false
    end
    return GetInventoryItemID ~= nil and Plain(GetInventoryItemID("player", MAIN_HAND)) ~= nil
end

local function Eligible(unit, def)
    if not Plain(UnitExists(unit)) or not Plain(UnitIsConnected(unit)) or Plain(UnitIsDeadOrGhost(unit)) or not Plain(UnitIsVisible(unit)) then return false end
    return not def.manaOnly or Plain(UnitPowerType(unit)) == 0
end

local function onPartyAura(_, _, unit)
    local state = Buff.state
    if not state then return end
    state.partyDirty[unit] = true
    Buff:Request()
end

local function onBuffEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then return Buff:Combat(true) end
    if event == "PLAYER_REGEN_ENABLED" then return Buff:Combat(false) end
    if event == "SPELLS_CHANGED" then
        Buff.state.knownDirty = true
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        Buff:MarkParty()
    end
    Buff:Request()
end

local function buffGroups(lane)
    local frame = lane.frame
    local fresh = frame:CreateAnimationGroup()
    local rise = fresh:CreateAnimation("Alpha")
    rise:SetFromAlpha(0)
    rise:SetToAlpha(1)
    rise:SetDuration(BUFF_FADE)
    rise:SetOrder(1)
    local gone = frame:CreateAnimationGroup()
    local fade = gone:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(BUFF_FADE)
    fade:SetOrder(1)
    gone:SetScript("OnFinished", function() frame:Hide() end)
    lane.fresh, lane.gone = fresh, gone
end

function Buff:Attach(owner)
    self.addon, self.screen, self.fired = owner.addon, owner.screen, owner.fired
end

function Buff:Build()
    local lanes = self.lanes
    if lanes then return lanes end
    self.state = self.state or NewBuffState()
    self.holder, self.anchor = Lanes.Holder(self, "buff", "Buff reminders", BUFF_CYAN, BUFF_Y)
    lanes = {}
    for index = 1, Model.BUFF_LANES do
        local lane = Lanes.Lane(self.holder, BUFF_CYAN, true)
        buffGroups(lane)
        lanes[index] = lane
    end
    self.lanes = lanes
    self:Style()
    if self.state.combat then self.holder:Hide() end
    return lanes
end

function Buff:Style()
    if not self.lanes then return end
    self.step = Lanes.Style(self.lanes, self.db.buffSize or BUFF_SIZE)
    self.anchor:Place()
    self:Place()
    local shown = self.state and self.state.shown
    for index, lane in ipairs(self.lanes) do
        lane.pin = nil
        local def = lane.active and shown and shown[index]
        self:Icon(lane, def or nil, true)
    end
end

function Buff:Texture(def)
    local state = self.state
    local texture = state.spellIcons[def.key]
    if texture == nil then
        local read = C_Spell and C_Spell.GetSpellTexture
        local ok, value = false, nil
        if read then ok, value = pcall(read, def.ids[1]) end
        texture = ok and Plain(value) or false
        state.spellIcons[def.key] = texture
    end
    return texture or nil
end

function Buff:Icon(lane, def, force)
    local texture = def and self.db.buffIcon == true and self:Texture(def) or nil
    if Lanes.ShowIcon(lane, texture) or force then Lanes.Pin(lane) end
end

function Buff:Place()
    local state, lanes = self.state, self.lanes
    if not state or not lanes then return end
    Lanes.Place(lanes, self.holder, self.step, Model.BuffRows(state.active, state.rows))
end

function Buff:MarkParty()
    local state = self.state
    if not state then return end
    for index = 1, #PARTY_UNITS do state.partyDirty[PARTY_UNITS[index]] = true end
end

function Buff:WatchParty()
    local state = self.state
    local wanted = state.partyDef ~= nil and self.db.enabled and self.db.buffs and self.db.buffParty ~= false
    local frames = state.partyFrames
    if wanted and not frames then
        frames = {}
        for index = 1, 2 do
            frames[index] = CreateFrame("Frame")
            frames[index]:SetScript("OnEvent", onPartyAura)
        end
        state.partyFrames = frames
    end
    if not frames then return end
    for index = 1, 2 do
        local frame = frames[index]
        frame:UnregisterAllEvents()
        if wanted then pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", PARTY_UNITS[index * 2 - 1], PARTY_UNITS[index * 2]) end
    end
    self:MarkParty()
end

function Buff:Defs()
    local state = self.state
    if not state.knownDirty then return state.defs end
    state.knownDirty = false
    local defs = state.defs
    for index = #defs, 1, -1 do defs[index] = nil end
    state.partyDef = nil
    local _, class = UnitClass("player")
    local list = Model.BUFFS[Plain(class) or ""]
    if list then
        for index = 1, #list do
            local def = list[index]
            if #defs < Model.BUFF_LANES and KnowsAny(def.ids) then
                defs[#defs + 1] = def
                if def.party then state.partyDef = #defs end
            end
        end
    end
    Model.BuffIndex(defs, state.index)
    self:WatchParty()
    return defs
end

function Buff:CountParty(def)
    local state = self.state
    if self.db.buffParty == false then return 0 end
    local missing, dirty, probe, position = state.partyMissing, state.partyDirty, state.probe, state.partyDef
    local count = 0
    for slot = 1, #PARTY_UNITS do
        local unit = PARTY_UNITS[slot]
        if dirty[unit] then
            dirty[unit] = false
            local lacks = false
            if Eligible(unit, def) then
                probe[position] = false
                if Scan(unit, state.index, probe) then lacks = not probe[position] end
            end
            missing[unit] = lacks
        end
        if missing[unit] then count = count + 1 end
    end
    return count
end

function Buff:Read(defs, now)
    local state = self.state
    local have, expires, durations, names = state.have, state.expires, state.durations, state.names
    for index = 1, #defs do have[index], expires[index], durations[index], names[index] = false, nil, nil, nil end
    local readable = Scan("player", state.index, have, expires, durations, names)
    local partyCount = state.partyDef and self:CountParty(defs[state.partyDef]) or 0
    local warn = self.db.buffExpire ~= false
    local weaponRead, mainHas, mainLeft, offHas, offLeft = false, nil, nil, nil, nil
    local wake
    for index = 1, #defs do
        local def = defs[index]
        local kind, count, expiration, long = nil, 0, nil, false
        if def.weapon then
            if not weaponRead then
                weaponRead = true
                mainHas, mainLeft, offHas, offLeft = ReadWeapons()
            end
            local has, left = mainHas, mainLeft
            if def.weapon == "off" then has, left = offHas, offLeft end
            if Armed(def.weapon) then
                if has == false then
                    kind, count = "missing", 1
                elseif has and type(left) == "number" then
                    expiration, long = now + left / 1000, def.long == true
                end
            end
        elseif readable then
            if names[index] then state.seen[def.key] = names[index] end
            if not have[index] then
                kind, count = "missing", 1
            else
                expiration = expires[index]
                if type(expiration) ~= "number" or expiration <= 0 then expiration = nil end
                long = Model.IsLong(def, durations[index])
            end
            if index == state.partyDef and partyCount > 0 then
                count = count + partyCount
                kind = kind or "party"
            end
        end
        if not kind and warn and expiration and Model.Expiring(expiration - now, long, Model.BUFF_WARN) then kind = "expiring" end
        state.kinds[index], state.counts[index], state.ends[index] = kind, count, expiration
        wake = Model.NextWake(now, expiration, long and warn, Model.BUFF_WARN, wake)
    end
    if not readable and not (wake and wake <= now + BUFF_RETRY) then wake = now + BUFF_RETRY end
    return wake
end

function Buff:Name(def)
    local state = self.state
    local name = state.seen[def.key] or def.label
    if name then return name end
    name = state.spellNames[def.key]
    if name == nil then
        local read = C_Spell and C_Spell.GetSpellName
        local ok, value = false, nil
        if read then ok, value = pcall(read, def.ids[1]) end
        name = ok and Plain(value) or def.key
        state.spellNames[def.key] = name
    end
    return name
end

function Buff:Text(lane, def, kind, count, ends, now)
    local left = kind == "expiring" and ends and math_floor(ends - now + 0.5) or nil
    local name = self:Name(def)
    if lane.kind == kind and lane.count == count and lane.left == left and lane.name == name then return end
    local repin = lane.kind ~= kind or lane.name ~= name
    lane.kind, lane.count, lane.left, lane.name = kind, count, left, name
    if left then
        lane.text:SetFormattedText(BUFF_CLOCK, name, math_floor(left / 60), left % 60)
    elseif kind == "party" or count > 1 then
        lane.text:SetFormattedText(BUFF_PARTY, name, count)
    else
        lane.text:SetText(name)
    end
    if repin then Lanes.Pin(lane) end
end

function Buff:Show(defs, now)
    local state = self.state
    local kinds, active = state.kinds, state.active
    local lanes = self.lanes
    if not lanes then
        if not (kinds[1] or kinds[2] or kinds[3]) then return end
        lanes = self:Build()
    end
    state.shown = defs
    local moved, fresh, ticking = false, false, false
    for index = 1, Model.BUFF_LANES do
        local lane, kind = lanes[index], kinds[index]
        if kind then
            if not lane.active then
                lane.active, lane.kind, lane.count, lane.left, lane.name = true, nil, nil, nil, nil
                lane.gone:Stop()
                lane.fresh:Stop()
                lane.frame:Show()
                lane.fresh:Play()
                moved, fresh = true, fresh or kind ~= "expiring"
            end
            ticking = ticking or kind == "expiring"
            self:Text(lane, defs[index], kind, state.counts[index], state.ends[index], now)
            self:Icon(lane, defs[index])
        elseif lane.active then
            lane.active, lane.kind = false, nil
            lane.fresh:Stop()
            lane.gone:Play()
            moved = true
        end
        active[index] = lane.active
    end
    if moved then self:Place() end
    if fresh and self.db.buffChime ~= false and Model.ShouldFire(self.fired, "buffChime", now, BUFF_CHIME_GAP) then
        self.addon:PlayVoice(self.chimePath, "Master")
    end
    if ticking and not state.clock then
        state.clock = C_Timer.NewTicker(1, runBuffClock)
    elseif not ticking then
        self:StopClock()
    end
end

function Buff:Clock()
    local state, lanes = self.state, self.lanes
    local now, ticking = GetTime(), false
    for index = 1, Model.BUFF_LANES do
        local lane = lanes[index]
        if lane.active and lane.kind == "expiring" then
            local ends = state.ends[index]
            if not ends or ends <= now then
                self:Request()
            else
                ticking = true
                self:Text(lane, state.shown[index], "expiring", lane.count, ends, now)
            end
        end
    end
    if not ticking then self:StopClock() end
end

function Buff:StopClock()
    local state = self.state
    if state.clock then
        state.clock:Cancel()
        state.clock = nil
    end
end

function Buff:Schedule(wake, now)
    local state = self.state
    if state.wakeAt == wake then return end
    if state.timer then state.timer:Cancel() end
    state.timer, state.wakeAt = nil, wake
    if wake then state.timer = C_Timer.NewTimer(wake - now + 0.1, runBuffCheck) end
end

function Buff:StopTimers()
    local state = self.state
    self:StopClock()
    if state.timer then state.timer:Cancel() end
    state.timer, state.wakeAt = nil, nil
end

function Buff:Request()
    local state = self.state
    if not state or state.pending or state.combat then return end
    state.pending = true
    C_Timer.After(BUFF_SETTLE, runBuffCheck)
end

function Buff:Check()
    local state = self.state
    if not state then return end
    state.pending = false
    if state.combat then return end
    local now = GetTime()
    if state.demoUntil and now >= state.demoUntil then state.demoUntil = nil end
    local defs, wake = DEMO_DEFS, nil
    if state.demoUntil then
        if #state.defs > 0 then defs = state.defs end
        for index = 1, #defs do
            state.kinds[index], state.counts[index], state.ends[index] = "missing", defs[index].party and 2 or 1, nil
        end
    elseif self.db.enabled and self.db.buffs and not Dead() then
        defs = self:Defs()
        wake = self:Read(defs, now)
    else
        defs = state.defs
        for index = 1, #defs do state.kinds[index] = nil end
    end
    for index = #defs + 1, Model.BUFF_LANES do state.kinds[index] = nil end
    self:Show(defs, now)
    if state.reshow and self.lanes then self:Reshow() end
    self:Schedule(wake, now)
end

function Buff:Combat(on)
    local state = self.state
    state.combat = on
    local holder = self.holder
    state.reshow = not on and holder ~= nil
    if on then
        self:StopTimers()
        if holder then holder:Hide() end
        return
    end
    self:MarkParty()
    self:Request()
end

function Buff:Reshow()
    self.state.reshow = false
    local lanes = self.lanes
    for index = 1, #lanes do
        local lane = lanes[index]
        if lane.active then
            lane.fresh:Stop()
            lane.fresh:Play()
        else
            lane.gone:Stop()
            lane.frame:Hide()
        end
    end
    self.holder:Show()
end

function Buff:Clear()
    local lanes, state = self.lanes, self.state
    if not lanes then return end
    for index = 1, #lanes do
        local lane = lanes[index]
        lane.fresh:Stop()
        lane.gone:Stop()
        lane.frame:Hide()
        lane.active, lane.kind = false, nil
        state.active[index] = false
    end
end

function Buff:Try()
    self.state = self.state or NewBuffState()
    self.state.demoUntil = GetTime() + BUFF_DEMO
    self:Check()
    C_Timer.After(BUFF_DEMO + 0.05, runBuffCheck)
end

function Buff:Apply(db)
    self.db = db
    local wanted = db.enabled and db.buffs
    self.chimePath = (self.addon.db1.profile.sapath or "") .. CHIME_FILE
    if db.enabled and db.locked == false then self:Build() end
    local frame = self.frame
    if wanted and not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onBuffEvent)
        self.frame = frame
        self.state = self.state or NewBuffState()
    end
    self:Style()
    if not frame then return end
    frame:UnregisterAllEvents()
    local state = self.state
    state.knownDirty = true
    if not wanted then
        self:WatchParty()
        self:StopTimers()
        self:Clear()
        return
    end
    for _, event in ipairs(BUFF_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
    pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", "player")
    pcall(frame.RegisterUnitEvent, frame, "UNIT_INVENTORY_CHANGED", "player")
    state.combat = InCombatLockdown and Plain(InCombatLockdown()) and true or false
    self:Defs()
    self:Request()
end

local Breath = {}

local function breathTick()
    Breath:Tick()
end

local function breathStart()
    Breath.timer = nil
    Breath:Tick()
    if Breath.shown then Breath.ticker = C_Timer.NewTicker(1, breathTick) end
end

local function breathWarn()
    Breath.timer = nil
    Breath:Warn()
end

local function breathEvent(_, event, name, ...)
    if Plain(name) ~= BREATH_TIMER then return end
    if event == "MIRROR_TIMER_START" then
        local value, _, scale, paused = ...
        Breath:Start(Plain(value), Plain(scale), Plain(paused))
    elseif event == "MIRROR_TIMER_STOP" then
        Breath:Stop()
    else
        Breath:Pause(Plain((...)))
    end
end

function Breath:Attach(owner)
    self.addon, self.screen, self.owner = owner.addon, owner.screen, owner
end

function Breath:Build()
    local ring = self.ring
    if ring then return ring end
    self.holder, self.anchor = Lanes.Holder(self, "breath", "Breath", BREATH_BLUE, BREATH_Y)
    ring = CreateFrame("Frame", nil, self.holder)
    ring:SetPoint("CENTER", self.holder, "CENTER", 0, 0)
    ring:Hide()
    local back = ring:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(RING_TEXTURE)
    back:SetAllPoints(ring)
    back:SetVertexColor(0, 0, 0, BREATH_BACK)
    local swipe = CreateFrame("Cooldown", nil, ring, "CooldownFrameTemplate")
    if swipe.SetSwipeTexture and swipe.SetSwipeColor then
        swipe:SetAllPoints(ring)
        swipe:SetSwipeTexture(RING_TEXTURE)
        swipe:SetDrawSwipe(true)
        swipe:SetDrawEdge(false)
        swipe:SetDrawBling(false)
        swipe:SetHideCountdownNumbers(true)
        swipe:SetReverse(true)
        swipe:SetSwipeColor(BREATH_BLUE[1], BREATH_BLUE[2], BREATH_BLUE[3], 1)
    else
        swipe:Hide()
        back:Hide()
        swipe = nil
    end
    local text = ring:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER", ring, "CENTER", 0, 0)
    text:SetTextColor(BREATH_BLUE[1], BREATH_BLUE[2], BREATH_BLUE[3], 1)
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    local bump = ring:CreateAnimationGroup()
    Lanes.Pop(bump, text, BREATH_BUMP, BREATH_BUMP_TIME, 1)
    local fade = ring:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0)
    alpha:SetDuration(BREATH_FADE)
    fade:SetScript("OnFinished", function() ring:Hide() end)
    ring.swipe, ring.text, ring.bump, ring.fade = swipe, text, bump, fade
    self.ring = ring
    self:Style()
    return ring
end

function Breath:Style()
    local ring = self.ring
    if not ring then return end
    local size = self.db.breathSize or BREATH_SIZE
    if self.size ~= size then
        self.size = size
        local side = math_floor(size * BREATH_RING + 0.5)
        ring:SetSize(side, side)
        self.holder:SetSize(side, side)
        ring.text:SetFont(POP_FONT, size, "OUTLINE")
    end
    self.anchor:Place()
end

function Breath:Cancel()
    if self.timer then
        self.timer:Cancel()
        self.timer = nil
    end
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

function Breath:Start(value, scale, paused)
    self:Cancel()
    local delay = Model.BreathDelay(value, scale, paused, self.db.drowningSeconds or BREATH_SECONDS)
    if not delay then
        self:Stop()
        return
    end
    self.value, self.scale, self.startAt, self.demoEnd = value, scale, GetTime(), nil
    if delay == 0 then
        self:Warn()
        return
    end
    if self.shown then self:Stop(true) end
    self.timer = C_Timer.NewTimer(delay, breathWarn)
end

function Breath:Pause(paused)
    if paused and paused ~= 0 then
        self:Stop(true)
        return
    end
    if not self.scale then return end
    local ok, progress = pcall(GetMirrorTimerProgress, BREATH_TIMER)
    self:Start(ok and Plain(progress) or nil, self.scale, 0)
end

function Breath:Left()
    if self.demoEnd then return (self.demoEnd - GetTime()) * 1000, -1 end
    local scale = self.scale or -1
    local ok, progress = pcall(GetMirrorTimerProgress, BREATH_TIMER)
    progress = ok and Plain(progress) or nil
    if type(progress) ~= "number" then
        progress = (self.value or 0) + (GetTime() - (self.startAt or GetTime())) * 1000 * scale
    end
    return progress, scale
end

function Breath:Warn(test)
    if not (test or self.warned) then
        self.warned = true
        self.owner:Fire("drowning", nil)
    end
    local ring = self:Build()
    local progress, scale = self:Left()
    local exact = progress / (1000 * -scale)
    local total = self.db.drowningSeconds or BREATH_SECONDS
    if exact <= 0 then return end
    ring.fade:Stop()
    ring:SetAlpha(1)
    if ring.swipe then ring.swipe:SetCooldown(GetTime() - (total - math.min(exact, total)), total) end
    self.shown = Model.BreathLeft(progress, scale)
    ring.text:SetText(self.shown)
    ring:Show()
    ring.bump:Stop()
    ring.bump:Play()
    local step = exact - math_floor(exact)
    self.timer = C_Timer.NewTimer(step > 0 and step or 1, breathStart)
end

function Breath:Tick()
    local ring = self.ring
    if not (ring and self.shown) then return end
    local left = Model.BreathLeft(self:Left())
    if not left or left <= 0 then
        self:Stop()
        return
    end
    if left == self.shown then return end
    self.shown = left
    ring.text:SetText(left)
    ring.bump:Stop()
    ring.bump:Play()
end

function Breath:Stop(paused)
    self:Cancel()
    self.demoEnd = nil
    if not paused then self.warned = nil end
    local ring = self.ring
    if not (ring and self.shown) then
        self.shown = nil
        return
    end
    self.shown = nil
    ring.bump:Stop()
    if ring.swipe then ring.swipe:Clear() end
    ring.fade:Play()
end

function Breath:Try()
    self:Cancel()
    self.demoEnd = GetTime() + math.min(BREATH_DEMO, self.db.drowningSeconds or BREATH_SECONDS)
    self.owner:Preview("drowning")
    self:Warn(true)
end

function Breath:Apply(db)
    self.db = db
    local wanted = db.enabled and db.drowning
    local frame = self.frame
    if wanted and not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", breathEvent)
        self.frame = frame
    end
    if wanted and db.locked == false then self:Build() end
    self:Style()
    if not frame then return end
    frame:UnregisterAllEvents()
    if not wanted then
        self:Stop()
        return
    end
    for _, event in ipairs(BREATH_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
end

local Cast = {}
local CAST_SLOT = Model.CAST_SLOT

local function castPx(value, scale)
    return math_floor(value * scale + 0.5)
end

local function castFont(card, size)
    local text = card:CreateFontString(nil, "OVERLAY")
    text:SetFont(CAST_FONT, size, "")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function castDone(group)
    Cast:Hidden(group.card)
end

local function castAlpha(group, from, to, duration)
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(from)
    alpha:SetToAlpha(to)
    alpha:SetDuration(duration)
    return alpha
end

local function castCard(holder)
    local card = CreateFrame("Frame", nil, holder)
    card:Hide()
    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    local bar = CreateFrame("StatusBar", nil, card)
    bar:SetStatusBarTexture(CAST_PLAIN)
    bar:SetStatusBarColor(CAST_RED[1], CAST_RED[2], CAST_RED[3], 1)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local trough = bar:CreateTexture(nil, "BACKGROUND")
    trough:SetAllPoints(bar)
    trough:SetColorTexture(0, 0, 0, CAST_TROUGH)
    local appear = card:CreateAnimationGroup()
    castAlpha(appear, 0, 1, CAST_IN)
    local fade = card:CreateAnimationGroup()
    local alpha = castAlpha(fade, 1, 0, CAST_FADE)
    fade.card = card
    fade:SetScript("OnFinished", castDone)
    card.icon, card.bar, card.appear, card.fade, card.fadeAlpha = icon, bar, appear, fade, alpha
    card.name = castFont(card, CAST_NAME)
    card.who = castFont(card, CAST_SUB)
    card.time = castFont(card, CAST_SUB)
    card.name:SetTextColor(CAST_WHITE[1], CAST_WHITE[2], CAST_WHITE[3], 1)
    card.who:SetTextColor(CAST_GREY[1], CAST_GREY[2], CAST_GREY[3], 1)
    card.time:SetTextColor(0.9, 0.9, 0.9, 1)
    return card
end

local function castDraw(card, name, texture, who)
    card.name:SetText(name)
    card.icon:SetTexture(texture)
    card.who:SetText(who)
end

local function castStart(unit) Cast:Start(unit, false, true) end
local function channelStart(unit) Cast:Start(unit, true, true) end
local function castRetime(unit) Cast:Retime(unit, false) end
local function channelRetime(unit) Cast:Retime(unit, true) end
local function castStop(unit) Cast:End(unit, "done", false) end
local function channelStop(unit) Cast:End(unit, "done", true) end
local function castInterrupted(unit) Cast:End(unit, "interrupted") end
local function castFailed(unit) Cast:End(unit, "failed") end

local CAST_HANDLERS = {
    UNIT_SPELLCAST_START = castStart,
    UNIT_SPELLCAST_CHANNEL_START = channelStart,
    UNIT_SPELLCAST_DELAYED = castRetime,
    UNIT_SPELLCAST_CHANNEL_UPDATE = channelRetime,
    UNIT_SPELLCAST_STOP = castStop,
    UNIT_SPELLCAST_CHANNEL_STOP = channelStop,
    UNIT_SPELLCAST_INTERRUPTED = castInterrupted,
    UNIT_SPELLCAST_FAILED = castFailed,
}

local function castFollowLater()
    Cast:Follow(false)
end

local function castEvent(_, event, unit)
    local swap = CAST_SWAPS[event]
    if swap then
        Cast:Swap(swap)
        Cast:Follow(true)
    elseif event == "UNIT_FACTION" then
        if INSTANT_FACTION[unit] then Cast:Follow(false) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        C_Timer.After(INSTANT_ZONE_DELAY, castFollowLater)
    else
        Cast:Follow(false)
    end
end

local function instantFade(group, from, to, duration, order)
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(from)
    alpha:SetToAlpha(to)
    alpha:SetDuration(duration)
    alpha:SetOrder(order)
end

local function instantTile(button)
    local edge = button:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(0, 0, 0, 1)
    edge:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    edge:SetSize(INSTANT_TILE, INSTANT_TILE)
    local line = button:CreateTexture(nil, "BORDER")
    line:SetColorTexture(CAST_RED[1], CAST_RED[2], CAST_RED[3], 1)
    line:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    line:SetSize(INSTANT_TILE - 2, INSTANT_TILE - 2)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
    icon:SetSize(INSTANT_TILE - 4, INSTANT_TILE - 4)
    local name = button:CreateFontString(nil, "OVERLAY")
    name:SetFont(CAST_FONT, CAST_SUB, "")
    name:SetAlpha(0)
    local flash = button:CreateAnimationGroup()
    flash:SetToFinalAlpha(true)
    instantFade(flash, 0, 1, INSTANT_FADE_IN, 1)
    instantFade(flash, 1, 1, INSTANT_HOLD, 2)
    instantFade(flash, 1, 0, INSTANT_FADE_OUT, 3)
    button:SetAlpha(0)
    button:EnableMouse(false)
    button:SetSize(INSTANT_TILE + INSTANT_GAP, INSTANT_TILE)
    button:SetIcon(icon)
    button:SetSpellName(name)
    button:AddAuraAssignedAnimation(flash)
end

local INSTANT_STYLE = { build = instantTile, axis = "Horizontal", max = INSTANT_MAX, settle = INSTANT_FADE_IN + INSTANT_HOLD + INSTANT_FADE_OUT + 0.1 }

local function castDemoEnd()
    Cast.demoTimer = nil
    local card = Cast.cards and Cast.cards[1]
    if card and card.state == "casting" then Cast:Finish(card, "done") end
end

local function Same(unit, other)
    return Plain(UnitIsUnit(unit, other)) == true
end

local function Hostile(unit, playersOnly)
    if Plain(UnitIsEnemy("player", unit)) ~= true and Plain(UnitCanAttack("player", unit)) ~= true then return false end
    return not playersOnly or Plain(UnitIsPlayer(unit)) == true
end

local function Present(value)
    return issecretvalue(value) or value ~= nil
end

function Cast:Attach(owner)
    self.addon, self.screen, self.fired = owner.addon, owner.screen, owner.fired
end

function Cast:Build()
    local cards = self.cards
    if cards then return cards end
    self.holder, self.anchor = Lanes.Holder(self, "enemyCast", "Enemy casts", CAST_RED, CAST_Y)
    self.cards, self.rows = {}, {}
    cards = self.cards
    self:Style()
    return cards
end

function Cast:Card(slot)
    local cards = self:Build()
    local card = cards[slot]
    if card then return card end
    card = castCard(self.holder)
    cards[slot] = card
    self:StyleCard(card)
    return card
end

function Cast:StyleCard(card)
    local scale = self.scale
    local side, space = castPx(CAST_ICON, scale), castPx(CAST_SPACE, scale)
    card:SetSize(castPx(CAST_WIDTH, scale), side)
    card.icon:SetSize(side, side)
    card.icon:ClearAllPoints()
    card.icon:SetPoint("LEFT", card, "LEFT", 0, 0)
    card.name:SetFont(CAST_FONT, castPx(CAST_NAME, scale), "")
    card.who:SetFont(CAST_FONT, castPx(CAST_SUB, scale), "")
    card.time:SetFont(CAST_FONT, castPx(CAST_SUB, scale), "")
    card.name:ClearAllPoints()
    card.name:SetPoint("LEFT", card.icon, "RIGHT", space, castPx(CAST_LIFT, scale))
    card.who:ClearAllPoints()
    card.who:SetPoint("BOTTOMLEFT", card.name, "BOTTOMRIGHT", space, 0)
    card.time:ClearAllPoints()
    card.time:SetPoint("BOTTOMLEFT", self.named and card.who or card.name, "BOTTOMRIGHT", space, 0)
    card.bar:ClearAllPoints()
    card.bar:SetPoint("BOTTOMLEFT", card.icon, "BOTTOMRIGHT", space, 0)
    card.bar:SetSize(castPx(CAST_BAR_WIDTH, scale), math.max(1, castPx(CAST_BAR, scale)))
    card.row = nil
end

function Cast:Style()
    local cards = self.cards
    if not cards then return end
    local scale = (self.db.enemyCastScale or 100) / 100
    local named = self.db.enemyCastName ~= false
    if self.scale ~= scale or self.named ~= named then
        self.scale, self.named = scale, named
        local height = castPx(CAST_ICON, scale)
        self.holder:SetSize(castPx(CAST_WIDTH, scale), height)
        self.step = height + castPx(CAST_GAP, scale)
        for _, card in pairs(cards) do self:StyleCard(card) end
        if self.strip then self.strip.frame:SetScale(scale) end
        self:Place()
    end
    self.anchor:Place()
end

function Cast:Place()
    local cards = self.cards
    local rows = Model.CastRows(cards, self.rows)
    for slot, card in pairs(cards) do
        local row = rows[slot]
        if row and card.row ~= row then
            card.row = row
            card:ClearAllPoints()
            card:SetPoint("TOP", self.holder, "TOP", 0, -row * self.step)
        end
    end
end

function Cast:Formatter()
    local formatter = self.formatter
    if formatter ~= nil then return formatter or nil end
    formatter = false
    local create = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if create then
        local ok, made = pcall(create)
        if ok and made then
            local modes = Enum and Enum.NumericRuleFormatRounding
            local rule = { threshold = 0, step = 0.1, rounding = modes and modes.Down or 2, format = "%.1f" }
            if pcall(made.SetBreakpoints, made, { rule }) then formatter = made end
        end
    end
    self.formatter = formatter
    return formatter or nil
end

function Cast:Binding(card)
    if self.bindingBroken then return nil end
    local binding = card.binding
    if binding then return binding end
    local create = C_DurationUtil and C_DurationUtil.CreateDurationTextBinding
    local ok, made = false, nil
    if create then ok, made = pcall(create) end
    if not ok or not made or not pcall(made.SetFontString, made, card.time) then
        self.bindingBroken = true
        return nil
    end
    if made.SetZeroDurationText then pcall(made.SetZeroDurationText, made, "") end
    if made.SetExpiredText then pcall(made.SetExpiredText, made, "") end
    local formatter = self:Formatter()
    if formatter then pcall(made.SetFormatter, made, formatter) end
    card.binding = made
    return made
end

function Cast:StopCount(card)
    if not card.counting then return end
    card.counting = false
    pcall(card.binding.SetEnabled, card.binding, false)
end

function Cast:Count(card, duration)
    local binding = duration and self.db.enemyCastTime ~= false and self:Binding(card)
    if not binding then
        self:StopCount(card)
        card.time:SetText("")
        return
    end
    if pcall(binding.SetDuration, binding, duration) and pcall(binding.SetEnabled, binding, true) then
        card.counting = true
        return
    end
    self.bindingBroken = true
    card.counting = true
    self:StopCount(card)
    card.time:SetText("")
end

function Cast:Time(card, duration)
    local bar = card.bar
    local direction = Enum and Enum.StatusBarTimerDirection
    direction = direction and direction.RemainingTime
    local timed = duration ~= nil and bar.SetTimerDuration ~= nil and pcall(bar.SetTimerDuration, bar, duration, nil, direction)
    bar:SetShown(timed == true)
    self:Count(card, timed and duration or nil)
end

function Cast:Duration(unit, channeling)
    local read = channeling and UnitChannelDuration or UnitCastingDuration
    if not read then return nil end
    local ok, duration = pcall(read, unit)
    if ok then return duration end
    return nil
end

function Cast:Watched(unit, slot)
    local db = self.db
    if not Model.CastWatched(db, slot, SA_ZoneKind.Kind()) then return false end
    if not Hostile(unit, db.enemyCastPlayers ~= false) then return false end
    if slot == 1 then return true end
    if db.enemyCastTarget and Same(unit, "target") then return false end
    return slot == 2 or not (db.enemyCastFocus and Same(unit, "focus"))
end

function Cast:Show(card, name, texture, who, state)
    card.fade:Stop()
    card:SetAlpha(1)
    card.state = state
    if not pcall(castDraw, card, name, texture, who) then castDraw(card, "Enemy cast", nil, "") end
    if card.tinted then
        card.tinted = false
        card.name:SetTextColor(CAST_WHITE[1], CAST_WHITE[2], CAST_WHITE[3], 1)
        card.who:SetTextColor(CAST_GREY[1], CAST_GREY[2], CAST_GREY[3], 1)
    end
    if not card.live then
        card.live = true
        self:Place()
    end
    card:Show()
end

function Cast:Alert(card)
    card.appear:Stop()
    card.appear:Play()
    if self.db.enemyCastTick ~= false and Model.ShouldFire(self.fired, "enemyCastTick", GetTime(), CAST_TICK_GAP) then
        self.addon:PlayVoice(self.tickPath, "Master")
    end
end

function Cast:Start(unit, channeling, fresh)
    local slot = CAST_SLOT[unit]
    if not slot or not self:Watched(unit, slot) then return end
    local read = channeling and UnitChannelInfo or UnitCastingInfo
    local ok, name, _, _, texture = pcall(read, unit)
    if not ok or not Present(name) then return end
    local who = ""
    if self.db.enemyCastName ~= false then
        local caster = UnitName(unit)
        if Present(caster) then who = caster end
    end
    if slot == 1 then self:StopDemo() end
    local card = self:Card(slot)
    self:Show(card, name, texture, who, channeling and "channeling" or "casting")
    self:Time(card, self:Duration(unit, channeling))
    if fresh then self:Alert(card) end
end

function Cast:Retime(unit, channeling)
    local card = self.cards and self.cards[CAST_SLOT[unit] or 0]
    if not card or card.state ~= (channeling and "channeling" or "casting") then return end
    self:Time(card, self:Duration(unit, channeling))
end

function Cast:End(unit, outcome, channel)
    local card = self.cards and self.cards[CAST_SLOT[unit] or 0]
    if not card then return end
    local result = Model.CastEnd(card.state, outcome, channel)
    if result then self:Finish(card, result) end
end

function Cast:Finish(card, result)
    card.state = result
    self:StopCount(card)
    local mark = CAST_RESULTS[result]
    if mark and self.db.enemyCastResult ~= false then
        local color = mark[2]
        card.tinted = true
        card.name:SetTextColor(color[1], color[2], color[3], 1)
        card.who:SetTextColor(color[1], color[2], color[3], 1)
        card.who:SetText(mark[1])
        card.time:SetText("")
        card.bar:Hide()
        card.fadeAlpha:SetStartDelay(CAST_HOLD)
    else
        card.fadeAlpha:SetStartDelay(0)
    end
    card.fade:Play()
end

function Cast:Hidden(card)
    card:Hide()
    card.state = nil
    if not card.live then return end
    card.live = false
    self:Place()
end

function Cast:Drop(card)
    if not card.live then return end
    card.fade:Stop()
    card.appear:Stop()
    self:StopCount(card)
    self:Hidden(card)
end

function Cast:Swap(unit)
    local card = self.cards and self.cards[CAST_SLOT[unit]]
    if card then self:Drop(card) end
    local ok, name = pcall(UnitCastingInfo, unit)
    if ok and Present(name) then
        self:Start(unit, false, false)
        return
    end
    ok, name = pcall(UnitChannelInfo, unit)
    if ok and Present(name) then self:Start(unit, true, false) end
end

function Cast:StopDemo()
    if not self.demoTimer then return end
    self.demoTimer:Cancel()
    self.demoTimer = nil
end

function Cast:Clear()
    self:StopDemo()
    local cards = self.cards
    if not cards then return end
    for _, card in pairs(cards) do self:Drop(card) end
end

function Cast:Strip()
    local strip = self.strip
    if strip then return strip end
    self:Build()
    local frame = CreateFrame("Frame", nil, self.holder)
    frame:SetSize(INSTANT_TILE, INSTANT_TILE)
    frame:EnableMouse(false)
    frame:SetPoint("BOTTOMLEFT", self.holder, "TOPLEFT", 0, INSTANT_GAP)
    frame:SetScale(self.scale)
    strip = { frame = frame, feeds = {} }
    local width = (INSTANT_TILE + INSTANT_GAP) * INSTANT_MAX
    for index, row in ipairs(INSTANT_ROWS) do
        local line = CreateFrame("Frame", nil, frame)
        line:SetSize(width, INSTANT_TILE)
        line:EnableMouse(false)
        line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, (index - 1) * (INSTANT_TILE + INSTANT_GAP))
        strip.feeds[row.key] = SA_AuraFeed.New(line, row.kind, INSTANT_STYLE)
    end
    self.strip = strip
    return strip
end

function Cast:FollowFeeds(fresh)
    local feeds = self:Strip().feeds
    local want = self.instants
    local target = want and self:Watched("target", 1)
    local focus = want and self:Watched("focus", 2)
    feeds.target:SetUnit(target and "target" or "none", fresh)
    feeds.duel:SetUnit((target and SA_AuraFeed.IsDuelOpponent("target")) and "player" or "none", false)
    feeds.focus:SetUnit(focus and "focus" or "none", fresh)
end

function Cast:Follow(fresh)
    if not (self.instants or self.strip) then return end
    if self.instants and not SA_Secret.Usable("aura") then self.instants = false end
    local ok, err = pcall(self.FollowFeeds, self, fresh)
    if not ok then SA_Secret.Block("aura", err) end
end

function Cast:Try()
    self:StopDemo()
    local card = self:Card(1)
    self:Show(card, CAST_DEMO_NAME, CAST_DEMO_ICON, self.db.enemyCastName ~= false and "Test" or "", "casting")
    local duration
    local create = C_DurationUtil and C_DurationUtil.CreateDuration
    if create then
        local ok, made = pcall(create)
        if ok and made and pcall(made.SetTimeFromStart, made, GetTime(), CAST_DEMO) then duration = made end
    end
    self:Time(card, duration)
    self:Alert(card)
    self.demoTimer = C_Timer.NewTimer(CAST_DEMO, castDemoEnd)
end

function Cast:Apply(db)
    self.db = db
    local wanted = db.enabled and db.enemyCast
    self.tickPath = (self.addon.db1.profile.sapath or "") .. TICK_FILE
    self.instants = wanted and db.enemyInstants == true and SA_Secret.Usable("aura") or false
    if wanted and not self.on then
        self.on = true
        SA_CastDispatch.Subscribe(CAST_DISPATCH, CAST_HANDLERS)
    elseif not wanted and self.on then
        self.on = false
        SA_CastDispatch.Unsubscribe(CAST_DISPATCH)
    end
    local frame = self.frame
    if wanted and not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", castEvent)
        self.frame = frame
    end
    if frame then
        frame:UnregisterAllEvents()
        if wanted then
            for event in pairs(CAST_SWAPS) do pcall(frame.RegisterEvent, frame, event) end
        end
        if self.instants then
            for _, event in ipairs(INSTANT_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
        end
    end
    if wanted and db.locked == false then self:Build() end
    self:Style()
    if not wanted then self:Clear() end
    self:Follow(true)
end

local Swap = {}

local function swapDone(group)
    group:GetParent():Hide()
    Swap.kind = nil
end

local function swapStep(group, from, to, duration, order)
    local alpha = castAlpha(group, from, to, duration)
    alpha:SetOrder(order)
    return alpha
end

function Swap:Attach(owner)
    self.addon, self.screen = owner.addon, owner.screen
end

function Swap:Hold()
    if self.holder then return end
    self.holder, self.anchor = Lanes.Holder(self, "gearSwap", "Gear swaps", SWAP_TINT, SWAP_Y)
    self:Style()
end

function Swap:Build()
    local frame = self.frame
    if frame then return frame end
    self:Hold()
    frame = CreateFrame("Frame", nil, self.holder)
    frame:SetPoint("CENTER", self.holder, "CENTER", 0, 0)
    frame:Hide()
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    local flash = frame:CreateAnimationGroup()
    swapStep(flash, 0, 1, SWAP_IN, 1)
    swapStep(flash, 1, 0, SWAP_OUT, 2):SetStartDelay(SWAP_HOLD)
    flash:SetScript("OnFinished", swapDone)
    self.frame, self.icon, self.text, self.flash = frame, icon, text, flash
    self:Style()
    return frame
end

function Swap:Pin()
    local x = -math_floor((self.side + self.space + self.text:GetUnboundedStringWidth()) / 2 + 0.5)
    if self.pin == x then return end
    self.pin = x
    self.icon:ClearAllPoints()
    self.icon:SetPoint("LEFT", self.frame, "CENTER", x, 0)
end

function Swap:Style()
    if not self.holder then return end
    local scale = (self.db.gearSwapScale or 100) / 100
    if self.scale ~= scale then
        self.scale = scale
        self.side, self.space = castPx(SWAP_ICON, scale), castPx(SWAP_SPACE, scale)
        self.width = castPx(SWAP_WIDTH, scale)
        self.holder:SetSize(self.width, self.side)
    end
    if self.frame and self.styled ~= scale then
        self.styled = scale
        self.frame:SetSize(self.width, self.side)
        self.icon:SetSize(self.side, self.side)
        self.text:SetFont(CAST_FONT, castPx(SWAP_SIZE, scale), "")
        self.text:ClearAllPoints()
        self.text:SetPoint("LEFT", self.icon, "RIGHT", self.space, 0)
        self.pin = nil
        self:Pin()
    end
    self.anchor:Place()
end

function Swap:Show(kind, texture, label, color)
    if not self.on then return false end
    if kind == "weapon" and self.kind == "gear" then return true end
    local frame = self:Build()
    if self.texture ~= texture then
        self.texture = texture
        self.icon:SetTexture(texture)
    end
    if self.label ~= label then
        self.label = label
        self.text:SetText(label)
        self:Pin()
    end
    if self.color ~= color then
        self.color = color
        self.text:SetTextColor(color[1], color[2], color[3], 1)
    end
    self.kind = kind
    self.flash:Stop()
    frame:Show()
    self.flash:Play()
    return true
end

function Swap:Try()
    local on = self.on
    self.on = true
    self:Show("demo", SWAP_DEMO_ICON, SWAP_DEMO_TEXT, SWAP_DEMO_COLOR)
    self.on = on
end

function Swap:Apply(db)
    self.db = db
    self.on = db.enabled and db.gearSwap ~= false
    if db.enabled and db.locked == false then self:Hold() end
    self:Style()
    if self.on or not self.frame then return end
    self.flash:Stop()
    self.frame:Hide()
    self.kind = nil
end

function Notices:ShowsSwaps()
    return Swap.on == true
end

function Notices:Swapped(kind, texture, label, color)
    return Swap:Show(kind, texture, label, color)
end

function Notices:TrySwaps()
    Swap:Try()
end

function Notices:TryBreath()
    Breath:Try()
end

function Notices:TryPops()
    Defense:Try()
end

function Notices:TryBuffs()
    Buff:Try()
end

function Notices:TryCasts()
    Cast:Try()
end

function Notices:Apply()
    if not self.db or not self.frame then return end
    local db = self.db
    self.frame:UnregisterAllEvents()
    Defense:Apply(db)
    Buff:Apply(db)
    Breath:Apply(db)
    Cast:Apply(db)
    Swap:Apply(db)
    self.screen:SetLocked(db.locked ~= false, db.enabled)
    if not db.enabled then return end
    for _, event in ipairs(EVENTS) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self.queue = {}
    Model.NewConfirmations(self.queue, ReadQueueStatuses())
    local percent = Model.LowestPercent(ReadDurability())
    self.durability = {}
    if percent then Model.DurabilityCrossing(self.durability, percent, db.durabilityThreshold or DEFAULT_THRESHOLD) end
end

function Notices:Test(which)
    local sent = 0
    for _, notice in ipairs(Model.NOTICES) do
        if which == "all" or which == notice.key then
            self:Fire(notice.key, "Test", true)
            sent = sent + 1
        end
    end
    return sent
end

function Notices:PrintHelp()
    self.addon:Print("  |cffFFFFFF/sa notices test [name|all]|r / |cffFFFFFF/sa notices files|r - Try a notice, or list the voice files to record")
end

function Notices:HandleCommand(input)
    local command, rest = (input or ""):match("^(%S*)%s*(.-)$")
    command = command:lower()
    if command == "test" then
        local which = rest ~= "" and rest or "all"
        if Notices:Test(which) == 0 then
            self.addon:Print("|cffFF7D0ANotices|r: no notice called '" .. which .. "'. Names: " .. Model.Names())
        end
    elseif command == "files" then
        self.addon:Print("|cffFF7D0ANotices|r: record these into the Voice folder. A notice stays silent until its file exists.")
        for _, line in ipairs(Model.FileLines()) do self.addon:Print("  " .. line) end
    else
        self:PrintHelp()
    end
end

function Notices:Initialize()
    if self.initialized then return end
    self.fired = {}
    self.queue = {}
    self.durability = {}
    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...) Notices:OnEvent(event, ...) end)
    self.screen = self.addon.BarUtils:Anchors()
    Defense:Attach(self)
    Buff:Attach(self)
    Breath:Attach(self)
    Cast:Attach(self)
    Swap:Attach(self)
    self.initialized = true
end

local function module()
    return SoundAlerter.Notices
end

local function summary(settings)
    local Page = SoundAlerter.Page
    local on = 0
    for index = 1, #Model.NOTICES do
        if settings[Model.NOTICES[index].key] then on = on + 1 end
    end
    return Page.Summary(settings, on .. " of " .. #Model.NOTICES .. " notices on",
        "flash " .. (settings.flash and "on" or "off"), "chat " .. (settings.chat and "on" or "off"))
end

local PREVIEW_CAP = 22
local PREVIEW_LOOKS = {
    defense = { color = POP_GOLD, size = "defenseSize", fallback = POP_SIZE, lines = { "Dodge |cffe9e4d6x3|r", "Parry" } },
    buffs = { color = BUFF_CYAN, size = "buffSize", fallback = BUFF_SIZE, lines = { "Fortitude: 2", "Inner Fire |cffe9e4d60:45|r" },
        icons = { "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_InnerFire" }, iconKey = "buffIcon" },
}
local NoticesPreview = { height = 64, tabs = { defense = true, buffs = true, swimming = true, enemycasts = true, gearswaps = true } }
local PREVIEW_CAST_SCALE = 1.15
local PREVIEW_CAST_FILL = 0.6
local PREVIEW_CAST_TIME = "1.4"
local PREVIEW_CASTER = "Hunterman"
local PREVIEW_SECONDS = "12"

local function previewRing(state)
    local ring = state.ring
    if ring then return ring end
    local stage = state.stage
    local back = stage:CreateTexture(nil, "ARTWORK")
    back:SetTexture(RING_TEXTURE)
    back:SetPoint("CENTER", stage, "CENTER", 0, 0)
    back:SetVertexColor(BREATH_BLUE[1], BREATH_BLUE[2], BREATH_BLUE[3], 1)
    local number = stage:CreateFontString(nil, "OVERLAY")
    number:SetPoint("CENTER", stage, "CENTER", 0, 0)
    number:SetTextColor(BREATH_BLUE[1], BREATH_BLUE[2], BREATH_BLUE[3], 1)
    number:SetFont(POP_FONT, PREVIEW_CAP, "OUTLINE")
    number:SetText(PREVIEW_SECONDS)
    ring = { back = back, number = number }
    state.ring = ring
    return ring
end

local function previewPartsShown(group, shown)
    for index = 1, #group.parts do group.parts[index]:SetShown(shown) end
end

local function previewClear(state, keep)
    local tab = state.tab
    if tab == keep then return end
    if tab == "enemycasts" and state.card then previewPartsShown(state.card, false) end
    if tab == "gearswaps" and state.swap then previewPartsShown(state.swap, false) end
    if tab == "swimming" and state.ring then
        state.ring.back:SetShown(false)
        state.ring.number:SetShown(false)
    end
    if tab == "defense" or tab == "buffs" then
        for index = 1, 2 do
            local line = state.lines[index]
            line.text:SetText("")
            line.icon:SetShown(false)
        end
    end
end

local function previewText(stage, size, color)
    local text = stage:CreateFontString(nil, "OVERLAY")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetTextColor(color[1], color[2], color[3], 1)
    text:SetFont(CAST_FONT, size, "")
    return text
end

local function previewIcon(stage, texture)
    local icon = stage:CreateTexture(nil, "OVERLAY")
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    icon:SetTexture(texture)
    return icon
end

local function previewCard(state)
    local card = state.card
    if card then return card end
    local stage = state.stage
    local icon = previewIcon(stage, CAST_DEMO_ICON)
    local name = previewText(stage, CAST_NAME, CAST_WHITE)
    name:SetText(CAST_DEMO_NAME)
    local who = previewText(stage, CAST_SUB, CAST_GREY)
    who:SetText(PREVIEW_CASTER)
    local time = previewText(stage, CAST_SUB, CAST_WHITE)
    time:SetText(PREVIEW_CAST_TIME)
    local trough = stage:CreateTexture(nil, "ARTWORK")
    trough:SetColorTexture(0, 0, 0, CAST_TROUGH)
    local bar = stage:CreateTexture(nil, "OVERLAY")
    bar:SetColorTexture(CAST_RED[1], CAST_RED[2], CAST_RED[3], 1)
    card = { icon = icon, name = name, who = who, time = time, trough = trough, bar = bar, parts = { icon, name, who, time, trough, bar } }
    state.card = card
    return card
end

local function previewCast(state, settings)
    local scale = math.min(PREVIEW_CAST_SCALE, (settings.enemyCastScale or 100) / 100)
    local named = settings.enemyCastName ~= false
    local timed = settings.enemyCastTime ~= false
    if state.tab == "enemycasts" and state.size == scale and state.withIcon == named and state.timed == timed then return end
    local card = previewCard(state)
    if state.tab ~= "enemycasts" then
        previewClear(state, "enemycasts")
        previewPartsShown(card, true)
    end
    state.tab, state.size, state.withIcon, state.timed = "enemycasts", scale, named, timed
    local side, space = castPx(CAST_ICON, scale), castPx(CAST_SPACE, scale)
    local width = castPx(CAST_BAR_WIDTH, scale)
    card.icon:SetSize(side, side)
    card.icon:ClearAllPoints()
    card.icon:SetPoint("LEFT", state.stage, "CENTER", -math_floor((side + space + width) / 2), 0)
    card.name:SetFont(CAST_FONT, castPx(CAST_NAME, scale), "")
    card.name:ClearAllPoints()
    card.name:SetPoint("LEFT", card.icon, "RIGHT", space, castPx(CAST_LIFT, scale))
    card.who:SetFont(CAST_FONT, castPx(CAST_SUB, scale), "")
    card.who:ClearAllPoints()
    card.who:SetPoint("BOTTOMLEFT", card.name, "BOTTOMRIGHT", space, 0)
    card.who:SetShown(named)
    card.time:SetFont(CAST_FONT, castPx(CAST_SUB, scale), "")
    card.time:ClearAllPoints()
    card.time:SetPoint("BOTTOMLEFT", named and card.who or card.name, "BOTTOMRIGHT", space, 0)
    card.time:SetShown(timed)
    local height = math.max(1, castPx(CAST_BAR, scale))
    card.trough:SetSize(width, height)
    card.trough:ClearAllPoints()
    card.trough:SetPoint("BOTTOMLEFT", card.icon, "BOTTOMRIGHT", space, 0)
    card.bar:SetSize(math_floor(width * PREVIEW_CAST_FILL + 0.5), height)
    card.bar:ClearAllPoints()
    card.bar:SetPoint("BOTTOMLEFT", card.trough, "BOTTOMLEFT", 0, 0)
end

local function previewSwap(state, settings)
    local scale = math.min(PREVIEW_CAST_SCALE, (settings.gearSwapScale or 100) / 100)
    if state.tab == "gearswaps" and state.size == scale then return end
    local swap = state.swap
    if not swap then
        local icon = previewIcon(state.stage, SWAP_DEMO_ICON)
        local text = previewText(state.stage, SWAP_SIZE, SWAP_DEMO_COLOR)
        text:SetText(SWAP_DEMO_TEXT)
        swap = { icon = icon, text = text, parts = { icon, text } }
        state.swap = swap
    end
    if state.tab ~= "gearswaps" then
        previewClear(state, "gearswaps")
        previewPartsShown(swap, true)
    end
    state.tab, state.size = "gearswaps", scale
    local side, space = castPx(SWAP_ICON, scale), castPx(SWAP_SPACE, scale)
    swap.icon:SetSize(side, side)
    swap.text:SetFont(CAST_FONT, castPx(SWAP_SIZE, scale), "")
    swap.text:ClearAllPoints()
    swap.text:SetPoint("LEFT", swap.icon, "RIGHT", space, 0)
    swap.icon:ClearAllPoints()
    swap.icon:SetPoint("LEFT", state.stage, "CENTER", -math_floor((side + space + swap.text:GetUnboundedStringWidth()) / 2 + 0.5), 0)
end

local function previewSwim(state, settings)
    local size = math.min(PREVIEW_CAP, settings.breathSize or BREATH_SIZE)
    if state.tab == "swimming" and state.size == size then return end
    local ring = previewRing(state)
    if state.tab ~= "swimming" then
        previewClear(state, "swimming")
        ring.back:SetShown(true)
        ring.number:SetShown(true)
    end
    state.tab, state.size, state.withIcon = "swimming", size, nil
    local side = math_floor(size * BREATH_RING + 0.5)
    ring.back:SetSize(side, side)
    ring.number:SetFont(POP_FONT, size, "OUTLINE")
end

function NoticesPreview.build(stage)
    local lines = {}
    for index = 1, 2 do
        local y = index == 1 and 14 or -14
        local line = stage:CreateFontString(nil, "OVERLAY")
        line:SetFont(POP_FONT, PREVIEW_CAP, "OUTLINE")
        line:SetPoint("CENTER", stage, "CENTER", 0, y)
        local icon = stage:CreateTexture(nil, "OVERLAY")
        icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
        icon:SetPoint("RIGHT", line, "LEFT", -ICON_GAP, 0)
        icon:Hide()
        lines[index] = { text = line, icon = icon, shift = 0, y = y }
    end
    return { lines = lines, stage = stage }
end

function NoticesPreview.update(state, settings, tab)
    if tab == "swimming" then return previewSwim(state, settings) end
    if tab == "enemycasts" then return previewCast(state, settings) end
    if tab == "gearswaps" then return previewSwap(state, settings) end
    local look = PREVIEW_LOOKS[tab]
    if not look then return end
    local size = math.min(PREVIEW_CAP, settings[look.size] or look.fallback)
    local withIcon = look.icons ~= nil and settings[look.iconKey] == true
    if state.tab == tab and state.size == size and state.withIcon == withIcon then return end
    previewClear(state, tab)
    state.tab, state.size, state.withIcon = tab, size, withIcon
    local iconSize = Lanes.IconSize(size)
    for index = 1, 2 do
        local line = state.lines[index]
        local text = line.text
        text:SetFont(POP_FONT, size, "OUTLINE")
        text:SetTextColor(look.color[1], look.color[2], look.color[3], 1)
        text:SetText(look.lines[index])
        line.icon:SetSize(iconSize, iconSize)
        local texture = withIcon and look.icons[index] or nil
        if texture then line.icon:SetTexture(texture) end
        line.icon:SetShown(texture ~= nil)
        local shift = texture and (iconSize + ICON_GAP) / 2 or 0
        if line.shift ~= shift then
            line.shift = shift
            text:ClearAllPoints()
            text:SetPoint("CENTER", state.stage, "CENTER", shift, line.y)
        end
    end
end

function SoundAlerter:BuildNoticesOptions()
    local Page = SoundAlerter.Page
    local rows = {}
    for _, notice in ipairs(Model.NOTICES) do
        local row = Page.Toggle(notice.key, notice.label, notice.when .. (notice.always and " Ignores the quiet rules." or ""), false, notice.group)
        rows[#rows + 1] = Page.Playable(row, function()
            local active = module()
            return active and active:Preview(notice.key)
        end)
        if notice.key == "durability" then
            rows[#rows + 1] = Page.When("durability", Page.Range("durabilityThreshold", "Warn below", "Warn once when your most worn item drops below this. It warns again after you repair above this plus 5 percent.", 5, 50, 5, false, notice.group, " %"))
        end
        if notice.key == "drowning" then
            rows[#rows + 1] = Page.When("drowning", Page.Range("drowningSeconds", "Warn at", "Warn once per dive when this much breath is left, then count down in a blue ring until you surface. Water Breathing and Aquatic Form have no breath bar, so they never warn.", 5, 30, 1, false, notice.group, " s"))
            rows[#rows + 1] = Page.When("drowning", Page.Action("Try it", "Hear the voice and see a short countdown.", function()
                local active = module()
                if active then active:TryBreath() end
            end, false, notice.group))
            rows[#rows + 1] = Page.When("drowning", Page.Range("breathSize", "Text size", "How big the seconds are; the ring grows with them. Unlock the page to drag it where you want.", 14, 34, 1, true, notice.group))
        end
    end
    local group = "How it alerts"
    rows[#rows + 1] = Page.Toggle("flash", "Flash the taskbar icon", "Flash the game's taskbar icon when a notice fires, for when the game is in the background.", false, group)
    rows[#rows + 1] = Page.Toggle("chat", "Print in my chat window", "Print a short line in your own chat window when a notice fires. Nobody else sees it.", false, group)
    rows[#rows + 1] = Page.Action("Play all", "Hear every notice once, ignoring the switches.", function()
        local active = module()
        if active then active:Test("all") end
    end, false, group)
    group = "Defense pops"
    rows[#rows + 1] = Page.Toggle("defense", "Defense pops", "Show a gold word above your character when an attack does nothing to you: Dodge, Parry, Miss, Block, Resist, Immune, Evade or Reflect. The same word again within 1.5 seconds counts up, like Dodge x3.", false, group)
    rows[#rows + 1] = Page.When("defense", Page.Toggle("defenseTick", "Soft tick", "Play a quiet click with each avoid.", false, group))
    rows[#rows + 1] = Page.When("defense", Page.Action("Try it", "Pop Dodge, Dodge and Parry once.", function()
        local active = module()
        if active then active:TryPops() end
    end, false, group))
    rows[#rows + 1] = Page.When("defense", Page.Range("defenseSize", "Text size", "How big the words are. Unlock the page to drag them where you want.", 14, 34, 1, true, group))
    group = "Buff reminders"
    rows[#rows + 1] = Page.Toggle("buffs", "Buff reminders", "Show a cyan word over you when one of your own class buffs is missing out of combat, like Inner Fire, an armor, a shield, an aspect or a weapon poison. It stays until you rebuff and hides in combat.", false, group)
    rows[#rows + 1] = Page.When("buffs", Page.Toggle("buffParty", "Party members", "Also count party members missing a buff you can give, like Fortitude: 2. Mana buffs only count mana users.", false, group))
    rows[#rows + 1] = Page.When("buffs", Page.Toggle("buffExpire", "Expiring soon", "Count down the last minute of a long buff, like Inner Fire 0:45.", false, group))
    rows[#rows + 1] = Page.When("buffs", Page.Toggle("buffChime", "Soft chime", "Play a quiet chime when a buff goes missing. It does not repeat after combat.", false, group))
    rows[#rows + 1] = Page.When("buffs", Page.Toggle("buffIcon", "Spell icon", "Show the buff's icon, small, to the left of its name.", false, group))
    rows[#rows + 1] = Page.When("buffs", Page.Action("Try it", "Show your class reminders for a few seconds.", function()
        local active = module()
        if active then active:TryBuffs() end
    end, false, group))
    rows[#rows + 1] = Page.When("buffs", Page.Range("buffSize", "Text size", "How big the words are. Unlock the page to drag them where you want.", 14, 34, 1, true, group))
    group = "Enemy casts"
    local function cast(row) return Page.When("enemyCast", row) end
    rows[#rows + 1] = Page.Toggle("enemyCast", "Enemy casts", "Show a slim red line when an enemy starts a spell with a cast bar: the spell's icon and name, who casts it, the seconds left and a thin bar that drains until the spell goes off. It fades in, ends with the cast, or shows Interrupted or Failed for a moment.", false, group)
    rows[#rows + 1] = cast(Page.Toggle("enemyCastTarget", "Your target", "Watch the enemy you have targeted.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastFocus", "Your focus", "Watch your focus. An enemy that is also your target shows once.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastArena", "Arena enemies", "Watch the three arena enemies. One that is also your target or focus shows once.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastPlayers", "Players only", "Leave out enemy creatures and bosses.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastWorld", "In the world", "Outdoors, duels included.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastBattleground", "In battlegrounds", "", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastArenaZone", "In arenas", "", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastInstance", "In dungeons and raids", "Turn Players only off too, to see creature casts.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastName", "Caster name", "Show who casts the spell, in grey after its name.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastTime", "Time left", "Show the seconds left, drawn by the game. The bar drains either way.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastTick", "Soft tick", "Play the quiet click from Defense pops when a cast appears. It is the same click for every spell.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyInstants", "Enemy instants", "Flash the icon of a buff your enemy target or focus just gained, like Divine Shield, Evasion or a trinket, in a small row above the cast line for 2 seconds. In a duel it also flashes debuffs the opponent just put on you, like Kidney Shot. The game draws these icons itself, so they show even though the spell is hidden, but SoundAlerter cannot see them: no tick, and instants that leave no buff or debuff, like Kick or Arcane Shot, never show. It follows the same unit and place switches as the casts and starts out of combat.", false, group))
    rows[#rows + 1] = cast(Page.Toggle("enemyCastResult", "Show interrupts", "Keep the line for a moment with a green Interrupted or grey Failed when the cast does not finish.", false, group))
    rows[#rows + 1] = cast(Page.Action("Try it", "Show a test cast of Aimed Shot.", function()
        local active = module()
        if active then active:TryCasts() end
    end, false, group))
    rows[#rows + 1] = cast(Page.Range("enemyCastScale", "Size", "How big the cast line is. Unlock the page to drag it where you want.", 70, 150, 5, true, group, " %"))
    rows[#rows + 1] = cast(Page.Block("What it cannot do", function() return "The game hides which spell an enemy casts. SoundAlerter can show the icon and name, but cannot read them, so every enemy cast with a cast bar shows, heals included, and no spell can have its own voice. Instant spells never get a card: the game sends nothing for them, and Enemy instants shows only those that leave a buff or debuff. It cannot tell whether a cast is aimed at you." end, false, group))

    group = "Gear swaps"
    local function swap(row) return Page.When("gearSwap", row) end
    rows[#rows + 1] = Page.Toggle("gearSwap", "Gear swaps", "Flash the change on screen for a moment when the Trinket Menu switches between your DPS and Healing weapons, or between its main and alt gear sets: the weapon's or the set's icon and its name, in the Trinket Menu's colours. Silent. It needs the Trinket Menu's weapon or gear button turned on, and follows swaps made there, in the game's equipment manager or by hand. A set that is neither the main nor the alt set does not flash. With this on, it replaces the small word under the folded Trinket Menu.", false, group)
    rows[#rows + 1] = swap(Page.Action("Try it", "Flash a test swap to Healing weapons.", function()
        local active = module()
        if active then active:TrySwaps() end
    end, false, group))
    rows[#rows + 1] = swap(Page.Range("gearSwapScale", "Size", "How big the notice is. Unlock the page to drag it where you want.", 70, 150, 5, true, group, " %"))

    return Page.Module({
        key = "Notices",
        title = "Notices",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        desc = "Short cues for things that cost you time when you miss them: duel requests, summons, resurrections, group invites, queue pops, ready checks, low durability and drowning. Defense pops show a gold word above you when an attack misses you, buff reminders show a cyan word when a class buff is missing, enemy casts show a slim red line while an enemy casts a spell with a cast bar, and gear swaps flash the Trinket Menu weapons or gear set you just put on.",
        blurb = "Short cues for things that cost you time when missed. A notice stays silent until its voice file exists; /sa notices files lists them. Queue pops, ready checks and drowning ignore the quiet rules.",
        order = 2.55,
        module = module,
        defaults = function() return dbDefaults.profile.notices end,
        summary = summary,
        preview = NoticesPreview,
        tabs = {
            { key = "notices", label = "Notices", groups = { "Requests", "Queues", "Warnings", "How it alerts" } },
            { key = "defense", label = "Defense pops", groups = { "Defense pops" } },
            { key = "buffs", label = "Buff reminders", groups = { "Buff reminders" } },
            { key = "swimming", label = "Swimming", groups = { "Swimming" } },
            { key = "enemycasts", label = "Enemy casts", groups = { "Enemy casts" } },
            { key = "gearswaps", label = "Gear swaps", groups = { "Gear swaps" } },
        },
        lock = {
            key = "locked",
            hint = "Unlocked: drag the gold defense anchor, the cyan buff anchor, the blue breath ring, the red enemy cast line and the gear swap notice. Lock again when you are done.",
            screen = function()
                local active = module()
                return active and active.screen
            end,
        },
        rows = rows,
    })
end

SoundAlerter.Notices = Notices
SA_Modules.Register({ key = "Notices", module = Notices, db = "notices", title = "Notices", nav = { section = "Alerts", order = 15 }, options = "BuildNoticesOptions", enabled = { "enabled" } })
