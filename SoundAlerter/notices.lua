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

function Notices:TryBreath()
    Breath:Try()
end

function Notices:TryPops()
    Defense:Try()
end

function Notices:TryBuffs()
    Buff:Try()
end

function Notices:Apply()
    if not self.db or not self.frame then return end
    local db = self.db
    self.frame:UnregisterAllEvents()
    Defense:Apply(db)
    Buff:Apply(db)
    Breath:Apply(db)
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
local NoticesPreview = { height = 64, tabs = { defense = true, buffs = true, swimming = true } }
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

local function previewSwim(state, settings)
    local size = math.min(PREVIEW_CAP, settings.breathSize or BREATH_SIZE)
    if state.tab == "swimming" and state.size == size then return end
    local ring = previewRing(state)
    if state.tab ~= "swimming" then
        for index = 1, 2 do
            local line = state.lines[index]
            line.text:SetText("")
            line.icon:SetShown(false)
        end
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
    local look = PREVIEW_LOOKS[tab]
    if not look then return end
    local size = math.min(PREVIEW_CAP, settings[look.size] or look.fallback)
    local withIcon = look.icons ~= nil and settings[look.iconKey] == true
    if state.tab == tab and state.size == size and state.withIcon == withIcon then return end
    if state.tab == "swimming" then
        state.ring.back:SetShown(false)
        state.ring.number:SetShown(false)
    end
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

    return Page.Module({
        key = "Notices",
        title = "Notices",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        desc = "Short cues for things that cost you time when you miss them: duel requests, summons, resurrections, group invites, queue pops, ready checks, low durability and drowning. Defense pops show a gold word above you when an attack misses you, and buff reminders show a cyan word when a class buff is missing.",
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
        },
        lock = {
            key = "locked",
            hint = "Unlocked: drag the gold defense anchor, the cyan buff anchor and the blue breath ring. Lock again when you are done.",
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
