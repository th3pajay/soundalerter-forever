local SpellTracker = {}
local GetSpellInfo = SA_COMPAT.GetSpellInfo
local Game = SA_TrackerGame
local Border = SA_TrackerBorder
local FX = SA_TrackerFX
local Plate = SA_TrackerPlate
local View = SA_CooldownView
local Lethal = SA_TrackerLethal

local Settings = SA_TrackerSettings
local ICON_SIZE = Settings.DEFAULT_ICON_SIZE
local ICON_SPACING = 4
local ICON_POOL_SIZE = 20
local BORDER_RING_TEXTURE = "Interface\\AddOns\\SoundAlerter\\Textures\\border_ring.tga"

local CONSTANTS = {
    INACTIVE_ALPHA = 0.3,
    ACTIVE_ALPHA = 1.0,
    ICON_INSET = 4,
    BACKDROP_EDGE_SIZE = 16,
    DEFAULT_POS_X_OFFSET = -200,
    DEFAULT_POS_Y = -100,
    DEFAULT_COOLDOWN_TEXT_SIZE = Settings.IconDefault("cooldownTextSize"),
}

local iconFrames = {}
local throttleTime = 0
local spellTextureCache = {}
local trackedSpellsByUnit = { player = {}, target = {} }
local MINUTES_FROM, HOURS_FROM = 90, 5400
local trackedByName = { player = {}, target = {} }
local playerAuraOwners = {}
local castMemo = {}
local castNames = {}
local auraOwnerMemo = {}
local linkNames
local BLEED_SUFFIX = " Bleed"
local CAST_LINKS = { [9005] = 9007, [9823] = 9824, [9827] = 9826, [27006] = 27007 }

local cooldownThrottle = 0
local COOLDOWN_UPDATE_INTERVAL = 0.1
local FINISHER_CHECK_DELAY = 0.5
local FINISHER_DROP_LEEWAY = 0.3

local cooldownEnabledTrackers = {}
local timedTrackers = {}
local timedSet = {}

local VIEW_UNITS = { "player", "target" }
local STACK_TEXT_SCALE = 0.2
local STACK_TEXT_MIN = 7
local LAND_WINDOW = 0.5
local RETARGET_GRACE = 0.15
local entryByIndex = {}
local landDeadline = {}
local viewNames = {}
local mirrored = {}
local skullIcons = {}
local lethalStart = {}
local lethalSlotAt = {}
local castPoints = {}
local fightSeconds = {}
local fightMixed = {}
local meterTotals = {}
local priors = {}
local descInfo = {}
local descStamp = 0
local targetPlayer = false
local DRModel = SA_DRModel
local ledger = SA_DRLedger.New()
local ccSpells = {}
local presentCC = {}
local ccStale = true
local MAX_DEBUFFS = 40
local NO_KEY = "target"

local function OnDriverUpdate(_, elapsed)
    SpellTracker:OnUpdate(elapsed)
end

local scanDirty = { player = false, target = false }
local scanPending = false

local function FlushScans()
    scanPending = false
    if scanDirty.player then
        scanDirty.player = false
        SpellTracker:ScanAuras("player")
    end
    if scanDirty.target then
        scanDirty.target = false
        SpellTracker:ScanAuras("target")
    end
end

local function QueueScan(unit)
    scanDirty[unit] = true
    if scanPending then return end
    scanPending = true
    C_Timer.After(0, FlushScans)
end

local function TargetKey()
    if not (SA_Plates and SA_Plates.UnitKey) then return nil end
    return (SA_Plates.UnitKey("target"))
end

local function TargetDead()
    if not UnitIsDead then return false end
    return Game.Readable(UnitIsDead("target")) == true
end

local function TargetIsPlayer()
    if not UnitIsPlayer then return false end
    return Game.Readable(UnitIsPlayer("target")) == true
end

local function trackTimed(index)
    if not timedSet[index] then
        timedSet[index] = true
        timedTrackers[#timedTrackers + 1] = index
        SpellTracker:UpdateDriver()
    end
end

local function untrackTimed(index)
    if not timedSet[index] then return end
    timedSet[index] = nil
    for i = #timedTrackers, 1, -1 do
        if timedTrackers[i] == index then
            timedTrackers[i] = timedTrackers[#timedTrackers]
            timedTrackers[#timedTrackers] = nil
            SpellTracker:UpdateDriver()
            return
        end
    end
end

local stats = { ticks = 0, visited = 0, shifts = 0, idle = 0, cooldownTicks = 0, since = 0 }

function SpellTracker:Initialize()
    if self.initialized then return end

    self.state = SA_TrackerState.New()
    stats.since = GetTime()
    self.cachedTime = 0
    self.lookupFailed = {}

    self.timeStrings = {}
    for i = 0, 60 do
        self.timeStrings[i] = tostring(i)
    end

    self:CreateIconFrames()
    self:RegisterEvents()
    Plate:Setup(self)
    local global = SoundAlerter.db1.global
    global.cooldownView = global.cooldownView or {}
    View.Configure(global.cooldownView)
    View.Listen("tracker", function(name, on) SpellTracker:OnViewChange(name, on) end)

    self.initialized = true
end

function SpellTracker:CreateIconFrames()
    local container = CreateFrame("Frame", "SoundAlerter_SpellTrackerContainer", UIParent)
    container:SetSize(ICON_POOL_SIZE * (ICON_SIZE + ICON_SPACING), ICON_SIZE)
    container:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    container:SetMovable(true)
    container:EnableMouse(false)

    self.container = container
    self.frames = iconFrames
    self.screen = self.addon.BarUtils:Anchors(function() SpellTracker:ClearIconPositions() end)
    self.screen.onRescale = function() SpellTracker:ReplaceIcons() end

    for i = 1, ICON_POOL_SIZE do
        local icon = self:CreateIcon(i)
        iconFrames[i] = icon
    end
end

function SpellTracker:CreateIconFrame(index)
    local frame = CreateFrame("Frame", "SoundAlerter_SpellTracker_Icon" .. index, self.container, "BackdropTemplate")
    frame:SetSize(ICON_SIZE, ICON_SIZE)

    local idle = Border.COLORS.IDLE
    frame.borderKey = "IDLE"
    frame.baseBorder = idle
    self.addon.BarUtils:CreateBackdrop(frame, idle[1], idle[2], idle[3], 1,
        "Interface\\DialogFrame\\UI-DialogBox-Background", 0, 0, 0, 0.8,
        CONSTANTS.BACKDROP_EDGE_SIZE, CONSTANTS.ICON_INSET)

    return frame
end

function SpellTracker:CreateIconTexture(frame)
    local texture = frame:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", frame, "TOPLEFT", CONSTANTS.ICON_INSET, -CONSTANTS.ICON_INSET)
    texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CONSTANTS.ICON_INSET, CONSTANTS.ICON_INSET)
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    frame.texture = texture
end

function SpellTracker:CreateIconCooldown(frame)
    local cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    cooldown:SetAllPoints(frame.texture)
    cooldown:SetReverse(true)
    frame.cooldown = cooldown

    frame.cooldownNumbers = self:CreateNumbersFrame(frame)
    frame.auraNumbers = self:CreateNumbersFrame(frame)
    frame.borderCooldown = self:CreateBorderTimer(frame)
end

function SpellTracker:CreateBorderTimer(frame)
    local ring = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    if not ring.SetSwipeTexture then return nil end

    ring:SetAllPoints(frame)
    ring:SetFrameLevel(frame.cooldown:GetFrameLevel() + 1)
    ring:SetSwipeTexture(BORDER_RING_TEXTURE)
    ring:SetDrawSwipe(true)
    ring:SetDrawEdge(false)
    ring:SetDrawBling(false)
    ring:SetHideCountdownNumbers(true)
    ring:SetReverse(true)
    return ring
end

function SpellTracker:UpdateBorderTimer(frame, config, decision, auraDuration)
    local ring = frame.borderCooldown
    if not ring then return end

    local mode = Border.TimerMode(self.db.showBorderTimer, decision)
    if mode == "plain" then
        local color = Border.TimerColor(config.auraType)
        ring:SetSwipeColor(color[1], color[2], color[3], 1)
        ring:SetCooldown(decision.expiration - decision.duration, decision.duration)
        frame.shiftDuration = decision.duration
        frame.shiftBase = config.auraType == "HELPFUL" and color or nil
        frame.shiftStep = nil
    elseif mode == "secret" and auraDuration and ring.SetCooldownFromDurationObject then
        local color = Border.TimerColor(config.auraType)
        ring:SetSwipeColor(color[1], color[2], color[3], 1)
        ring:SetCooldownFromDurationObject(auraDuration, true)
        frame.shiftBase = nil
    else
        ring:Clear()
        frame.shiftBase = nil
    end
end

function SpellTracker:CreateNumbersFrame(frame)
    local numbers = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    numbers:SetAllPoints(frame.texture)
    numbers:SetFrameLevel(frame.cooldown:GetFrameLevel() + 3)
    numbers:SetIgnoreParentAlpha(true)
    numbers:SetDrawSwipe(false)
    numbers:SetDrawEdge(false)
    numbers:SetDrawBling(false)
    numbers:SetHideCountdownNumbers(false)
    for _, region in ipairs({ numbers:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then
            numbers.text = region
        end
    end
    return numbers
end

function SpellTracker:StyleCooldownNumbers(frame, size)
    local text = frame.cooldownNumbers and frame.cooldownNumbers.text
    if not text then return end
    text:ClearAllPoints()
    text:SetPoint("TOP", frame, "TOP", 0, -1)
    text:SetFont("Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    text:SetTextColor(1, 0.82, 0, 1)

    local auraText = frame.auraNumbers and frame.auraNumbers.text
    if auraText then
        auraText:ClearAllPoints()
        auraText:SetPoint("BOTTOM", frame, "BOTTOM", 0, 2)
        auraText:SetFont("Fonts\\FRIZQT__.TTF", CONSTANTS.DEFAULT_COOLDOWN_TEXT_SIZE, "OUTLINE")
        auraText:SetTextColor(1, 1, 1, 1)
    end
end

function SpellTracker:CreateIconText(frame)
    local textLayer = CreateFrame("Frame", nil, frame)
    textLayer:SetAllPoints(frame)
    textLayer:SetFrameLevel(frame.cooldown:GetFrameLevel() + 2)
    textLayer:SetIgnoreParentAlpha(true)
    frame.textLayer = textLayer

    local timerText = textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    timerText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 2)
    timerText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 2)
    timerText:SetJustifyH("CENTER")
    timerText:SetTextColor(1, 1, 1, 1)
    timerText:SetFont("Fonts\\FRIZQT__.TTF", CONSTANTS.DEFAULT_COOLDOWN_TEXT_SIZE, "OUTLINE")
    timerText:SetText("")
    frame.timerText = timerText

    local cooldownText = textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cooldownText:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -1)
    cooldownText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -1)
    cooldownText:SetJustifyH("CENTER")
    cooldownText:SetWordWrap(false)
    cooldownText:SetTextColor(1, 0.82, 0, 1)
    cooldownText:SetFont("Fonts\\FRIZQT__.TTF", CONSTANTS.DEFAULT_COOLDOWN_TEXT_SIZE, "OUTLINE")
    cooldownText:SetText("")
    frame.cooldownText = cooldownText

    local stackText = textLayer:CreateFontString(nil, "OVERLAY")
    stackText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CONSTANTS.ICON_INSET, CONSTANTS.ICON_INSET + 1)
    stackText:SetJustifyH("RIGHT")
    stackText:SetTextColor(1, 1, 1, 1)
    stackText:SetFont("Fonts\\FRIZQT__.TTF", math.max(STACK_TEXT_MIN, math.floor(ICON_SIZE * STACK_TEXT_SCALE + 0.5)), "OUTLINE")
    stackText:SetText("")
    stackText.saCleared = true
    frame.stackText = stackText
end

function SpellTracker:CreateSkull(frame)
    local window = CreateFrame("Frame", nil, frame.textLayer)
    window:SetClipsChildren(true)
    window:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    local reach = CreateFrame("StatusBar", nil, window)
    reach:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
    reach:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
    reach:SetWidth(Lethal.SKULL_BAR)
    reach:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    reach:GetStatusBarTexture():SetAlpha(0)
    reach:SetMinMaxValues(0, 1)
    reach:SetValue(0)
    local mark = window:CreateTexture(nil, "OVERLAY")
    mark:SetPoint("TOPRIGHT", reach:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    mark:SetPoint("BOTTOMRIGHT", reach:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    frame.skull = { window = window, reach = reach, mark = mark, value = 0 }
    return frame.skull
end

function SpellTracker:StyleSkull(frame)
    local skull = frame.skull
    if not skull then return end
    local side = math.max(6, math.floor((frame.iconSize or ICON_SIZE) * (self.db.skullSize or 36) / 100 + 0.5))
    skull.window:SetSize(side, side)
    skull.mark:SetWidth(side)
    skull.mark:SetTexture(Lethal.ART[self.db.skullArt] or Lethal.ART.skull)
    self:ApplySkullPop(skull)
end

function SpellTracker:ApplySkullPop(skull)
    local wanted = self.db.skullPop == true and FX.tier.throb == true
    if not wanted then
        if skull.pop then skull.pop:Stop() end
        return
    end
    local pop = skull.pop
    if not pop then
        pop = skull.window:CreateAnimationGroup()
        pop:SetLooping("REPEAT")
        local grow = pop:CreateAnimation("Scale")
        grow:SetOrder(1)
        grow:SetStartDelay(Lethal.POP_REST)
        grow:SetDuration(Lethal.POP_GROW)
        grow:SetScale(Lethal.POP_SCALE, Lethal.POP_SCALE)
        grow:SetSmoothing("OUT")
        local settle = pop:CreateAnimation("Scale")
        settle:SetOrder(2)
        settle:SetDuration(Lethal.POP_SETTLE)
        settle:SetScale(1 / Lethal.POP_SCALE, 1 / Lethal.POP_SCALE)
        settle:SetSmoothing("IN_OUT")
        skull.pop = pop
    end
    if not pop:IsPlaying() then pop:Play() end
end

function SpellTracker:CreateIconGlow(frame)
    local glowFrame = CreateFrame("Frame", nil, frame)
    glowFrame:SetAllPoints(frame)
    glowFrame:SetIgnoreParentAlpha(true)

    local glow = glowFrame:CreateTexture(nil, "OVERLAY")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER", frame, "CENTER")
    glow:Hide()

    frame.glow = glow
end

local function applyGlow(frame, key)
    if key == frame.glowKey then return end
    local previous = frame.glowKey
    frame.glowKey = key

    if previous == "expiring" then
        FX:ClearWarn(frame)
    end

    local style = key and Border.GLOWS[key]
    if not style then
        frame.glow:Hide()
        return
    end

    if style.mode == "tint" then
        frame.glow:Hide()
        FX:Warn(frame)
        return
    end

    frame.glow:SetVertexColor(style[1], style[2], style[3])
    frame.glow:SetAlpha(0.3)
    frame.glow:Show()
    if key == "ready" then
        FX:Shine(frame)
    end
end

function SpellTracker:RefreshBorder(trackerIndex, now)
    local frame = iconFrames[trackerIndex]
    local config = self.db.icons[trackerIndex]
    if not frame or not config then return end

    local active = self.state:IsActive(trackerIndex)
    local borderKey = Border.BorderKey(config.auraType, active)
    if borderKey ~= frame.borderKey then
        frame.borderKey = borderKey
        local color = Border.COLORS[borderKey]
        frame.baseBorder = color
        frame:SetBackdropBorderColor(color[1], color[2], color[3], 1)
    end

    local remaining = active and self.state:Remaining(trackerIndex, now or GetTime())
    local readout = config.trackCooldown and self.state:CooldownReadout(trackerIndex)
    applyGlow(frame, Border.GlowKey(active, remaining, readout))
end

function SpellTracker:SetupIconDragging(frame)
    local function config()
        local db, index = SpellTracker.db, frame.trackerIndex
        return db and index and db.icons[index]
    end
    frame.anchor = self.screen:Add(frame, {
        name = "",
        auto = true,
        held = function() return frame.onPlate end,
        store = {
            read = function()
                local icon = config()
                if icon then return icon.posX, icon.posY end
            end,
            write = function(x, y)
                local icon = config()
                if icon then icon.posX, icon.posY = x, y end
            end,
        },
        onMoved = function() frame.lastPosition = nil end,
    })
end

function SpellTracker:ClearIconPositions()
    for i = 1, #self.db.icons do
        local config = self.db.icons[i]
        config.posX, config.posY = nil, nil
        local frame = iconFrames[i]
        if frame then frame.lastPosition = nil end
    end
    self:RestoreIconStates()
end

function SpellTracker:ReplaceIcons()
    if not self.db then return end
    for i = 1, #self.db.icons do
        local frame = iconFrames[i]
        if frame and frame.trackerIndex and not frame.anchor.moving then
            frame.lastPosition = nil
            self:SetFramePosition(frame, i)
        end
    end
end

function SpellTracker:CreateIcon(index)
    local frame = self:CreateIconFrame(index)
    self:CreateIconTexture(frame)
    self:CreateIconCooldown(frame)
    self:CreateIconText(frame)
    self:CreateIconGlow(frame)
    self:SetupIconDragging(frame)

    frame.finishHide = function()
        SpellTracker:FinishHide(frame)
    end
    frame:SetAlpha(CONSTANTS.INACTIVE_ALPHA)
    frame:Hide()
    frame.trackerIndex = nil
    frame.spellID = nil

    return frame
end

function SpellTracker:RegisterEvents()
    local eventFrame = self.container
    eventFrame:RegisterUnitEvent("UNIT_AURA", "player", "target")
    eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    pcall(eventFrame.RegisterEvent, eventFrame, "UPDATE_SHAPESHIFT_FORM")
    pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")

    eventFrame:SetScript("OnEvent", function(self, event, ...)
        SpellTracker:OnEvent(event, ...)
    end)
end

function SpellTracker:UpdateDriver()
    local container = self.container
    if not container then return end
    local needed = #timedTrackers > 0 or #cooldownEnabledTrackers > 0
    if needed == self.driverOn then return end
    self.driverOn = needed
    container:SetScript("OnUpdate", needed and OnDriverUpdate or nil)
end

function SpellTracker:SetComboEvents(needed)
    local container = self.container
    if not container or needed == self.comboEvents then return end
    self.comboEvents = needed
    if needed then
        pcall(container.RegisterUnitEvent, container, "UNIT_POWER_FREQUENT", "player")
        self:OnComboPoints()
    else
        container:UnregisterEvent("UNIT_POWER_FREQUENT")
        self.comboPoints = nil
    end
end

function SpellTracker:SetLethalEvents(needed)
    local container = self.container
    if not container or needed == self.lethalEvents then return end
    self.lethalEvents = needed
    if needed then
        pcall(container.RegisterUnitEvent, container, "UNIT_HEALTH", "target")
        container:RegisterEvent("PLAYER_REGEN_ENABLED")
        container:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        targetPlayer = TargetIsPlayer()
        self:RefreshSkullMax()
    else
        container:UnregisterEvent("UNIT_HEALTH")
        container:UnregisterEvent("PLAYER_REGEN_ENABLED")
        container:UnregisterEvent("PLAYER_EQUIPMENT_CHANGED")
    end
end

local function TouchesCC(instances)
    if issecretvalue(instances) then return true end
    for index = 1, instances and #instances or 0 do
        local instance = instances[index]
        if issecretvalue(instance) or presentCC[instance] then return true end
    end
    return false
end

local function ChangesCC(info)
    local readable, added, removed = Game.AuraDelta(info)
    if not readable or info.isFullUpdate or TouchesCC(removed) or TouchesCC(info.updatedAuraInstanceIDs) then return true end
    for index = 1, added and #added or 0 do
        local aura = added[index]
        if issecretvalue(aura) then return true end
        if Game.Readable(aura.isHarmful) ~= false then
            local id = Game.Readable(aura.spellId)
            if not id or DRModel.CategoryOf(id, Game.Readable(aura.name)) then return true end
        end
    end
    return false
end

function SpellTracker:OnEvent(event, ...)
    if event == "UNIT_HEALTH" then
        self:RefreshSkullMax()
        return
    elseif event == "UNIT_AURA" then
        local unit, info = ...
        if unit == "player" then
            self:ReadAuraChanges(info)
            QueueScan(unit)
        elseif unit == "target" then
            if self.ccTracked and not ccStale then ccStale = InCombatLockdown() or ChangesCC(info) end
            QueueScan(unit)
        end
    elseif event == "UNIT_POWER_FREQUENT" then
        local _, powerType = ...
        if powerType == "COMBO_POINTS" then
            self:OnComboPoints()
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        spellID = Game.Readable(spellID)
        if unit == "player" and spellID ~= nil then
            self:OnTrackedCast(spellID)
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        self:OnTargetChanged()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:CloseFight()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        descStamp = descStamp + 1
    elseif event == "PLAYER_ENTERING_WORLD" then
        self.targetKey = TargetKey()
        self:RefreshAllTrackers()
    elseif event == "UPDATE_SHAPESHIFT_FORM" then
        self:RefreshAllTrackers()
    end
end

function SpellTracker:OnTargetChanged()
    local targetSpells = trackedSpellsByUnit.target
    local state = self.state
    local oldKey, newKey = self.targetKey, TargetKey()
    self.targetKey = newKey
    ledger:Forget(NO_KEY)
    ccStale = true
    self.retargetAt = GetTime()
    if self.lethalEvents then
        targetPlayer = TargetIsPlayer()
        if oldKey ~= newKey then
            for index in pairs(lethalStart) do
                local entry = entryByIndex[index]
                if entry and entry.name then fightMixed[entry.name] = true end
            end
            for index in pairs(castPoints) do castPoints[index] = nil end
        end
    end
    for index in pairs(landDeadline) do
        if entryByIndex[index] and entryByIndex[index].unit == "target" then landDeadline[index] = nil end
    end
    if next(targetSpells) and (oldKey == nil or oldKey ~= newKey) then
        local now = GetTime()
        local dead = newKey ~= nil and TargetDead()
        if dead then state:DropParked(newKey) end
        for _, config in pairs(targetSpells) do
            local index = config.trackerIndex
            state:Park(oldKey, index, now)
            state:ClearPredicted(index)
        end
        if newKey ~= nil and not dead then
            local icons = self.db.icons
            for spellID, config in pairs(targetSpells) do
                local index = config.trackerIndex
                local decision = state:Unpark(newKey, index, now)
                local icon = icons[index]
                if decision and icon and icon.enabled then
                    self:UpdateTracker(index, spellID, decision)
                end
            end
        end
    end
    Plate:TargetChanged()
    QueueScan("target")
    if #skullIcons > 0 then
        self:RefreshSkullMax()
        self:RefreshLethal(GetTime())
    end
end

function SpellTracker:OnViewChange(name, on)
    local now = GetTime()
    for u = 1, #VIEW_UNITS do
        local unit = VIEW_UNITS[u]
        local config = trackedByName[unit][name]
        local icon = config and self.db.icons[config.trackerIndex]
        if icon and icon.enabled then
            local index = config.trackerIndex
            if on == nil then
                landDeadline[index] = nil
                if self.state:IsHeld(index) then
                    self:HideTracker(index)
                    QueueScan(unit)
                end
            elseif on then
                landDeadline[index] = nil
                if not self.state:IsActive(index) then
                    local decision = self.state:Predict(index, config.spellID, icon.auraDuration, now, config.category and ledger:Factor(self:EnemyKey(), config.category, now)) or self.state:Hold(index)
                    if decision and decision.action == "show" then self:UpdateTracker(index, config.spellID, decision, unit) end
                end
            elseif not (unit == "target" and self.retargetAt and now - self.retargetAt < RETARGET_GRACE) and self.state:IsActive(index) then
                self:HideTracker(index)
            end
        end
    end
end

function SpellTracker:OnComboPoints()
    local points = Game.ComboPoints()
    if points == nil then return end
    if self.comboPoints and points < self.comboPoints then
        self.comboDropTime = GetTime()
        self.comboSpent = self.comboPoints
    end
    self.comboPoints = points
end

function SpellTracker:SpentPoints(now)
    if self.comboSpent and self.comboDropTime and self.comboDropTime >= now - FINISHER_DROP_LEEWAY then return self.comboSpent end
    return self.comboPoints
end

function SpellTracker:CheckFinisher(trackerIndex, spellID, castTime, key)
    local frame = iconFrames[trackerIndex]
    if not frame or frame.spellID ~= spellID or not self.state:IsActive(trackerIndex) then return end
    if self.comboDropTime and self.comboDropTime >= castTime - FINISHER_DROP_LEEWAY then
        self.addon:Debug("SpellTracker", "finisher %d spent its combo points, timer kept", spellID)
        return
    end
    self.addon:Debug("SpellTracker", "finisher %d kept its combo points, timer cancelled", spellID)
    self:TakeBackCC(trackerIndex, key)
    self:HideTracker(trackerIndex)
end

function SpellTracker:TakeBackCC(trackerIndex, key)
    local entry = entryByIndex[trackerIndex]
    if entry and entry.category then ledger:Undo(key, entry.category) end
end

local CAST_UNITS = { "player", "target" }

local function LinkNames()
    if linkNames then return linkNames end
    linkNames = {}
    for castID, auraID in pairs(CAST_LINKS) do
        local castName, auraName = GetSpellInfo(castID), GetSpellInfo(auraID)
        if castName and auraName then linkNames[castName] = auraName end
    end
    return linkNames
end

local function ByName(unit, name)
    if not name then return nil end
    return trackedByName[unit][name]
end

local function AddMatch(list, config)
    if not config then return list end
    list = list or {}
    for i = 1, #list do
        if list[i] == config then return list end
    end
    list[#list + 1] = config
    return list
end

local function CastName(spellID)
    local name = castNames[spellID]
    if name == nil then
        name = GetSpellInfo(spellID) or false
        castNames[spellID] = name
    end
    return name or nil
end

local function ResolveCast(spellID)
    local resolved = castMemo[spellID]
    if resolved ~= nil then return resolved end
    local name = CastName(spellID)
    local linked = name and LinkNames()[name]
    local list
    for u = 1, #CAST_UNITS do
        local unit = CAST_UNITS[u]
        local named = trackedByName[unit]
        list = AddMatch(list, trackedSpellsByUnit[unit][spellID])
        if name then
            list = AddMatch(list, named[name])
            list = AddMatch(list, linked and named[linked])
            list = AddMatch(list, named[name .. BLEED_SUFFIX])
        end
    end
    castMemo[spellID] = list or false
    return list or false
end
SpellTracker.ResolveCast = ResolveCast

local function AuraOwner(spellID)
    local owner = playerAuraOwners[spellID]
    if owner then return owner end
    owner = auraOwnerMemo[spellID]
    if owner ~= nil then return owner or nil end
    local config = ByName("player", CastName(spellID))
    owner = config and config.trackerIndex or false
    auraOwnerMemo[spellID] = owner
    return owner or nil
end

function SpellTracker:EnemyKey()
    return self.targetKey or NO_KEY
end

function SpellTracker:CountCC(spellID, resolved, now)
    local name = CastName(spellID)
    local category = DRModel.CategoryOf(spellID, name)
    if not category or not DRModel.Applies(category, TargetIsPlayer()) then return nil end
    local state, icons = self.state, self.db.icons
    local length = state:Length(spellID)
    for r = 1, resolved and #resolved or 0 do
        local config = resolved[r]
        if config.category == category then
            length = state:Length(config.spellID, icons[config.trackerIndex].auraDuration) or length
        end
    end
    local factor = ledger:Cast(self:EnemyKey(), category, name, length, now)
    if factor < 1 then
        self.addon:Debug("SpellTracker", "%s diminished to %d%%", name or "CC", factor * 100)
    end
    return factor
end

function SpellTracker:ReadTargetCC(now)
    local getAura = C_UnitAuras.GetAuraDataByIndex
    if not getAura then return end
    local key, isPlayer = self:EnemyKey(), TargetIsPlayer()
    for instance in pairs(presentCC) do presentCC[instance] = nil end
    for index = 1, MAX_DEBUFFS do
        local ok, aura = pcall(getAura, "target", index, "HARMFUL")
        if not ok or issecretvalue(aura) then return end
        if aura == nil then break end
        local id, instance = Game.Readable(aura.spellId), Game.Readable(aura.auraInstanceID)
        if not id or not instance then return end
        local category = DRModel.Known(id)
        if category ~= false then
            local name = Game.Readable(aura.name) or CastName(id)
            category = category or DRModel.CategoryOf(id, name)
            if category and DRModel.Applies(category, isPlayer) then
                local expires = Game.Readable(aura.expirationTime)
                presentCC[instance] = true
                ledger:See(key, category, instance, name, expires and expires > 0 and expires or nil, now)
            end
        end
    end
    ledger:Sweep(key, presentCC, now)
    ccStale = false
end

function SpellTracker:OnTrackedCast(spellID)
    local resolved = ResolveCast(spellID)
    local now = GetTime()
    local factor = self.ccTracked and self:CountCC(spellID, resolved, now) or nil
    if not resolved then return end

    local fighting = InCombatLockdown()
    local state, icons = self.state, self.db.icons
    for r = 1, #resolved do
        local config = resolved[r]
        if fighting or config.unit == "target" then self:PredictCast(config, spellID, state, icons, now, config.category and factor) end
    end
end

function SpellTracker:PredictCast(config, spellID, state, icons, now, factor)
    local trackerIndex, trackedID = config.trackerIndex, config.spellID
    local iconConfig = icons[trackerIndex]
    local manual = iconConfig and iconConfig.auraDuration
    local decision = state:Predict(trackerIndex, trackedID, manual, now, factor)
    if not decision and spellID ~= trackedID and CastName(spellID) == config.name then
        decision = state:Predict(trackerIndex, spellID, manual, now, factor)
    end
    if decision then
        if config.unit == "target" and View.State(config.name) == false then
            landDeadline[trackerIndex] = now + LAND_WINDOW
        end
        if config.unit == "target" and self.lethalEvents then
            if lethalStart[trackerIndex] then self:EndLethal(trackerIndex, now) end
            castPoints[trackerIndex] = Game.IsFinisher(spellID) and self:SpentPoints(now) or nil
        end
        self:UpdateTracker(trackerIndex, trackedID, decision)
        if config.unit == "target" and self.comboPoints ~= nil and Game.IsFinisher(spellID) then
            local key = self:EnemyKey()
            C_Timer.After(FINISHER_CHECK_DELAY, function()
                self:CheckFinisher(trackerIndex, trackedID, now, key)
            end)
        end
    end
end

function SpellTracker:ReadAuraChanges(info)
    if next(playerAuraOwners) == nil then return end
    local readable, added, removed = Game.AuraDelta(info)
    if not readable then
        if not self.auraDeltaHidden then
            self.auraDeltaHidden = true
            self.addon:Debug("SpellTracker", "player aura changes are hidden, in-combat timers run in full (reported once)")
        end
        return
    end

    if added then
        for _, aura in ipairs(added) do
            local spellID, instanceID = Game.AddedAura(aura)
            local owner = spellID and AuraOwner(spellID)
            if owner and instanceID then
                self.state:NoteAura(owner, instanceID)
            end
        end
    end

    if removed then
        for _, instanceID in ipairs(removed) do
            local plain = Game.Readable(instanceID)
            if plain and self.state:AuraRemoved(plain) then
                self.addon:Debug("SpellTracker", "aura instance %d removed, its timer stops", plain)
            end
        end
    end
end

function SpellTracker:ScanAuras(unit)
    if not unit then return end

    local trackedSpells = trackedSpellsByUnit[unit]
    if not trackedSpells or not next(trackedSpells) then return end

    local lookup, byName, state, now = Game.LookupAura, Game.LookupAuraByName, self.state, GetTime()
    local nameFallback = unit == "player" or not InCombatLockdown()
    if unit == "target" and nameFallback and self.ccTracked and ccStale then self:ReadTargetCC(now) end
    Plate:Begin()
    for spellID, config in pairs(trackedSpells) do
        local auraType = config.auraType
        local ok, observation, auraInstanceID = lookup(unit, spellID, auraType)
        local aliases = config.aliases
        if ok and not observation and aliases then
            for a = 1, #aliases do
                ok, observation, auraInstanceID = lookup(unit, aliases[a], auraType)
                if not ok or observation then break end
            end
        end
        if ok and not observation and nameFallback and config.name then
            ok, observation, auraInstanceID = byName(unit, config.name, spellID, auraType)
        end
        if observation and observation.kind == "real" then observation.spellID = spellID end

        if not ok then
            if not self.lookupFailed[unit] then
                self.lookupFailed[unit] = true
                self.addon:Debug("SpellTracker", "aura lookup failed for %s (reported once per unit)", unit)
            end
        else
            local decision = state:Observe(config.trackerIndex, observation, now, not nameFallback)
            if decision.action == "show" then
                self:UpdateTracker(config.trackerIndex, spellID, decision, unit, auraInstanceID)
            elseif decision.action == "hide" then
                self:HideTracker(config.trackerIndex)
            end
        end
    end
    Plate:Finish()
end

function SpellTracker:UpdateTracker(trackerIndex, spellID, decision, unit, auraInstanceID)
    if not trackerIndex or trackerIndex < 1 or trackerIndex > ICON_POOL_SIZE then
        return
    end

    if not spellID or spellID <= 0 then
        return
    end

    local config = self.db.icons[trackerIndex]
    if not config or not config.enabled then return end

    local frame = iconFrames[trackerIndex]
    if not frame then return end

    FX:CancelExit(frame)
    frame.exiting = nil
    frame.trackerIndex = trackerIndex
    frame.spellID = spellID

    local texture = self:GetSpellTexture(spellID)
    if texture and texture ~= "" then
        frame.texture:SetTexture(texture)
    else
        frame.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end

    local auraDuration
    if decision.expiration then
        local startTime = decision.expiration - decision.duration
        if startTime > 0 then
            frame.cooldown:SetCooldown(startTime, decision.duration)
            frame.cooldown:Show()
        else
            frame.cooldown:Clear()
        end
        frame.auraNumbers:Clear()
    else
        frame.cooldown:Clear()
        auraDuration = decision.secret and Game.AuraDurationObject(unit, auraInstanceID)
        if auraDuration and frame.cooldown.SetCooldownFromDurationObject then
            frame.cooldown:SetCooldownFromDurationObject(auraDuration, true)
            frame.auraNumbers:SetHideCountdownNumbers(not self.db.showTimerText)
            frame.auraNumbers:SetCooldownFromDurationObject(auraDuration, true)
            frame.timerText:SetText("")
            frame.lastTimerText = ""
        else
            frame.auraNumbers:Clear()
        end
    end

    self:UpdateBorderTimer(frame, config, decision, auraDuration)
    if not Plate:Holds(config) then
        self:SetFramePosition(frame, trackerIndex)
        local shouldShow, alpha = self:DetermineVisibility(trackerIndex, true)
        if shouldShow then
            frame:SetAlpha(alpha)
            frame:Show()
        else
            frame:Hide()
        end
    end

    if decision.expiration then
        trackTimed(trackerIndex)
        if config.unit == "target" and self.lethalEvents and not lethalStart[trackerIndex] and InCombatLockdown() then
            lethalStart[trackerIndex] = GetTime()
            lethalSlotAt[trackerIndex] = Lethal.Slot(targetPlayer, castPoints[trackerIndex])
        end
    else
        untrackTimed(trackerIndex)
    end

    if decision.isNew then
        FX:Appear(frame)
    end
    self:RefreshBorder(trackerIndex)
    Plate:Touch(trackerIndex)

    if decision.isNew then
        self.addon:Debug("SpellTracker", "tracker %d activated: spell %d, %s", trackerIndex, spellID, decision.secret and "secret timing (duration object)" or "readable timing")
    end
end

function SpellTracker:DetermineVisibility(trackerIndex, isActive)
    local config = self.db.icons[trackerIndex]
    if not config then
        return false, CONSTANTS.INACTIVE_ALPHA
    end

    if Plate:Owns(config) then
        if Plate.plate then
            if isActive then return true, CONSTANTS.ACTIVE_ALPHA end
            return self.db.plateShowIdle == true, CONSTANTS.INACTIVE_ALPHA
        end
        if self.db.plateFallback == "hide" then return false, CONSTANTS.INACTIVE_ALPHA end
    end

    if isActive then
        return true, CONSTANTS.ACTIVE_ALPHA
    end

    if not self.db.locked then
        return true, CONSTANTS.INACTIVE_ALPHA
    end

    if config.showWhenInactive then
        return true, CONSTANTS.INACTIVE_ALPHA
    end

    return false, CONSTANTS.INACTIVE_ALPHA
end

function SpellTracker:HideTracker(trackerIndex)
    local frame = iconFrames[trackerIndex]
    if not frame then return end

    local wasShown = frame:IsShown() and self.state:IsActive(trackerIndex)
    frame.timerText:SetText("")
    frame.lastTimerText = ""
    frame.cooldown:Clear()
    frame.auraNumbers:Clear()
    if frame.borderCooldown then frame.borderCooldown:Clear() end
    frame.shiftBase = nil
    untrackTimed(trackerIndex)
    landDeadline[trackerIndex] = nil
    if lethalStart[trackerIndex] then self:EndLethal(trackerIndex, GetTime()) end
    castPoints[trackerIndex] = nil
    self.state:Hide(trackerIndex)
    self:RefreshBorder(trackerIndex)
    if #skullIcons > 0 then self:RefreshLethal(GetTime()) end

    local shouldShow, alpha = self:DetermineVisibility(trackerIndex, false)
    frame.hideShow = shouldShow
    frame.hideAlpha = alpha
    frame.plateAlpha = nil

    if wasShown and FX:Exit(frame, shouldShow and alpha or 0, frame.finishHide) then
        frame.exiting = true
        return
    end
    self:FinishHide(frame)
end

function SpellTracker:FinishHide(frame)
    frame.exiting = nil
    local index = frame.trackerIndex
    if not Plate:Holds(index and self.db.icons[index]) then
        if frame.hideShow then
            frame:SetAlpha(frame.hideAlpha)
            frame:Show()
        else
            frame:Hide()
        end
    end
    Plate:Touch(index)
end

function SpellTracker:OnUpdate(elapsed)
    if #timedTrackers == 0 and #cooldownEnabledTrackers == 0 then
        stats.idle = stats.idle + 1
        return
    end

    throttleTime = throttleTime + elapsed
    if #timedTrackers > 0 and throttleTime >= FX.tier.throttle then
        throttleTime = 0

        local now = GetTime()
        self.cachedTime = now
        stats.ticks = stats.ticks + 1
        local state, showText = self.state, self.db.showTimerText

        for slot = #timedTrackers, 1, -1 do
            local trackerIndex = timedTrackers[slot]
            local frame = iconFrames[trackerIndex]
            local remaining = frame and state:Remaining(trackerIndex, now)
            stats.visited = stats.visited + 1
            local deadline = landDeadline[trackerIndex]
            if deadline and now >= deadline then
                landDeadline[trackerIndex] = nil
                local entry = entryByIndex[trackerIndex]
                if entry and View.State(entry.name) == false then
                    self.addon:Debug("SpellTracker", "%s never landed, timer dropped", entry.name)
                    self:TakeBackCC(trackerIndex, self:EnemyKey())
                    remaining = 0
                end
            end
            if not remaining then
                untrackTimed(trackerIndex)
            else
                if remaining <= 0 then
                    self:HideTracker(trackerIndex)
                else
                    if showText then
                        local newText = self:FormatTime(remaining)
                        if newText ~= frame.lastTimerText then
                            frame.timerText:SetText(newText)
                            frame.lastTimerText = newText
                        end
                    else
                        if frame.lastTimerText ~= "" then
                            frame.timerText:SetText("")
                            frame.lastTimerText = ""
                        end
                    end
                    if frame.shiftBase then
                        stats.shifts = stats.shifts + 1
                        FX:BorderShift(frame, remaining)
                    end
                    if remaining <= Border.EXPIRING_SECONDS then
                        self:RefreshBorder(trackerIndex, now)
                    end
                end
            end
        end
        if #skullIcons > 0 then self:RefreshLethal(now) end
    end

    cooldownThrottle = cooldownThrottle + elapsed
    if #cooldownEnabledTrackers > 0 and cooldownThrottle >= COOLDOWN_UPDATE_INTERVAL then
        cooldownThrottle = 0

        local now = GetTime()
        self.cachedTime = now
        stats.cooldownTicks = stats.cooldownTicks + 1
        for j = 1, #cooldownEnabledTrackers do
            local i = cooldownEnabledTrackers[j]
            self:UpdateCooldown(i, now)
        end
    end
end

function SpellTracker:GetFxStats(reset)
    local now = GetTime()
    local snapshot = { ticks = stats.ticks, visited = stats.visited, shifts = stats.shifts, idle = stats.idle, cooldownTicks = stats.cooldownTicks, seconds = now - stats.since, quality = FX.quality, timed = #timedTrackers }
    if reset then
        stats.ticks, stats.visited, stats.shifts, stats.idle, stats.cooldownTicks = 0, 0, 0, 0, 0
        stats.since = now
    end
    return snapshot
end

function SpellTracker:FormatTime(seconds)
    if not seconds or type(seconds) ~= "number" or seconds ~= seconds then
        return "0"
    end
    if seconds < 0 then seconds = 0 end

    if seconds >= MINUTES_FROM then
        local step, unit = 60, "m"
        if seconds >= HOURS_FROM then step, unit = 3600, "h" end
        return math.floor(seconds / step + 0.5) .. unit
    end
    if seconds >= 10 then
        local sec = math.floor(seconds)
        if sec <= 60 then
            return self.timeStrings[sec] or tostring(sec)
        end
        return tostring(sec)
    else
        local wholeSecs = math.floor(seconds)
        local tenths = math.floor((seconds - wholeSecs) * 10)
        return string.format("%d.%d", wholeSecs, tenths)
    end
end

function SpellTracker:GetSpellTexture(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end

    if spellTextureCache[spellID] then
        return spellTextureCache[spellID]
    end

    local _, _, texture = GetSpellInfo(spellID)

    if texture and texture ~= "" then
        spellTextureCache[spellID] = texture
        return texture
    end

    return nil
end

local READY_TEXT = "Ready!"
local READY_COLOR = { 0.2, 1, 0.2 }
local COUNTDOWN_COLOR = { 1, 0.82, 0 }

local cooldownReading = {}

local READY_WIDTH_FACTOR = 3.6
local READY_MIN_FONT = 7

local function applyCooldownFont(frame, ready)
    local size = frame.cooldownFontSize or CONSTANTS.DEFAULT_COOLDOWN_TEXT_SIZE
    if ready and frame.iconSize then
        local fit = math.floor((frame.iconSize - 2) / READY_WIDTH_FACTOR)
        size = math.min(size, math.max(READY_MIN_FONT, fit))
    end
    frame.cooldownText:SetFont("Fonts\\FRIZQT__.TTF", size, "OUTLINE")
end

local function applyCooldownText(frame, text)
    if text == frame.lastCooldownText then
        return
    end
    if text == READY_TEXT then
        applyCooldownFont(frame, true)
        frame.cooldownText:SetTextColor(READY_COLOR[1], READY_COLOR[2], READY_COLOR[3], 1)
    elseif frame.lastCooldownText == READY_TEXT then
        applyCooldownFont(frame, false)
        frame.cooldownText:SetTextColor(COUNTDOWN_COLOR[1], COUNTDOWN_COLOR[2], COUNTDOWN_COLOR[3], 1)
    end
    frame.cooldownText:SetText(text)
    frame.lastCooldownText = text
end

local function clearCooldownNumbers(numbers)
    if numbers.secretShown then
        numbers:Clear()
        numbers.secretShown = nil
    end
    if numbers.sentStart then
        numbers:Clear()
        numbers.sentStart = nil
        numbers.sentDuration = nil
    end
end

function SpellTracker:DrawCooldownNumbers(numbers, spellID, readout)
    if readout.numbers == "secret" then
        numbers.sentStart = nil
        numbers.sentDuration = nil
        numbers:SetHideCountdownNumbers(not self.db.showCooldownText)
        local durationObject = Game.SpellCooldownDurationObject(spellID)
        if durationObject and numbers.SetCooldownFromDurationObject then
            numbers:SetCooldownFromDurationObject(durationObject, true)
            numbers.secretShown = true
        elseif numbers.secretShown then
            numbers:Clear()
            numbers.secretShown = nil
        end
    elseif readout.numbers == "countdown" then
        if numbers.secretShown then
            numbers:Clear()
            numbers.secretShown = nil
        end
        numbers:SetHideCountdownNumbers(not self.db.showCooldownText)
        if numbers.sentStart ~= readout.start or numbers.sentDuration ~= readout.duration then
            numbers:SetCooldown(readout.start, readout.duration)
            numbers.sentStart = readout.start
            numbers.sentDuration = readout.duration
        end
    else
        clearCooldownNumbers(numbers)
    end
end

function SpellTracker:UpdateCooldown(trackerIndex, now)
    local config = self.db.icons[trackerIndex]
    if not config or not config.enabled or not config.trackCooldown then
        return
    end

    local spellID = config.spellID
    if not spellID or spellID <= 0 then
        return
    end

    local frame = iconFrames[trackerIndex]
    if not frame or not frame.cooldownText then
        return
    end

    local reading = Game.ReadSpellCooldown(spellID, cooldownReading)

    local readout = self.state:ReadCooldown(trackerIndex, reading, now, self.db.showReadyText)

    if frame.cooldownNumbers then
        self:DrawCooldownNumbers(frame.cooldownNumbers, spellID, readout)
    end
    applyCooldownText(frame, readout.ready and READY_TEXT or "")
    self:RefreshBorder(trackerIndex, now)
end

function SpellTracker:RefreshAllTrackers()
    for i = 1, #self.db.icons do
        local config = self.db.icons[i]
        if config.enabled then
            self:ScanAuras(config.unit)
        else
            self:HideTracker(i)
        end
    end
end

function SpellTracker:SetFramePosition(frame, trackerIndex)
    if not frame or not trackerIndex then return end

    local config = self.db.icons[trackerIndex]
    if not config or Plate:Holds(config) then return end

    local relativeX = config.posX or ((trackerIndex - 1) * (ICON_SIZE + ICON_SPACING) + CONSTANTS.DEFAULT_POS_X_OFFSET)
    local relativeY = config.posY or CONSTANTS.DEFAULT_POS_Y
    local size = config.size or ICON_SIZE
    local cooldownTextSize = config.cooldownTextSize or CONSTANTS.DEFAULT_COOLDOWN_TEXT_SIZE

    local lastPos = frame.lastPosition
    if lastPos and lastPos.x == relativeX and lastPos.y == relativeY and lastPos.size == size and lastPos.textSize == cooldownTextSize then
        return
    end

    local screenWidth, screenHeight = UIParent:GetSize()
    local x = relativeX + (screenWidth / 2)
    local y = relativeY + (screenHeight / 2)

    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    self:SizeIcon(frame, size, cooldownTextSize)

    frame.lastPosition = {
        x = relativeX,
        y = relativeY,
        size = size,
        textSize = cooldownTextSize
    }
end

function SpellTracker:SizeIcon(frame, size, cooldownTextSize)
    if frame.iconSize == size and frame.cooldownFontSize == cooldownTextSize then return end
    frame:SetSize(size, size)
    frame.glow:SetSize(size * 1.75, size * 1.75)
    frame.cooldownFontSize = cooldownTextSize
    frame.iconSize = size
    frame.stackText:SetFont("Fonts\\FRIZQT__.TTF", math.max(STACK_TEXT_MIN, math.floor(size * STACK_TEXT_SCALE + 0.5)), "OUTLINE")
    self:StyleSkull(frame)
    if frame.cooldownText then
        applyCooldownFont(frame, frame.lastCooldownText == READY_TEXT)
    end
    self:StyleCooldownNumbers(frame, cooldownTextSize)
end

function SpellTracker:MigrateIconSettings()
    for i = 1, #self.db.icons do
        if self.db.icons[i] then
            Settings.Backfill(self.db.icons[i])
        end
    end
end

function SpellTracker:UpdateContainerVisibility()
    local anyEnabled = false
    for i = 1, #self.db.icons do
        if self.db.icons[i].enabled then
            anyEnabled = true
            break
        end
    end

    if anyEnabled then
        self.container:Show()
    else
        self.container:Hide()
    end
end

function SpellTracker:RestoreIcon(i)
    local config = self.db.icons[i]
    local frame = iconFrames[i]
    if not frame or not config then return end
    if not config.enabled then
        frame:Hide()
        return
    end

    frame.trackerIndex = i
    frame.spellID = config.spellID

    local texture = self:GetSpellTexture(config.spellID)
    if texture and texture ~= "" then
        frame.texture:SetTexture(texture)
    else
        frame.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end

    self:RefreshBorder(i)
    if Plate:Holds(config) then return end

    self:SetFramePosition(frame, i)
    local shouldShow, alpha = self:DetermineVisibility(i, self.state:IsActive(i))
    if shouldShow then
        frame:SetAlpha(alpha)
        frame:Show()
    else
        frame:Hide()
    end
end

function SpellTracker:RestoreIconStates()
    for i = 1, #self.db.icons do
        self:RestoreIcon(i)
    end
end

function SpellTracker:RebuildTrackingLookups()
    trackedSpellsByUnit = { player = {}, target = {} }
    trackedByName = { player = {}, target = {} }
    playerAuraOwners = {}
    castMemo = {}
    auraOwnerMemo = {}
    for index in pairs(entryByIndex) do entryByIndex[index] = nil end
    for name in pairs(viewNames) do viewNames[name] = nil end
    for index = #skullIcons, 1, -1 do skullIcons[index] = nil end
    for k in pairs(cooldownEnabledTrackers) do
        cooldownEnabledTrackers[k] = nil
    end

    for id in pairs(ccSpells) do ccSpells[id] = nil end
    self.ccTracked, ccStale = false, true

    local needsCombo = false
    for i = 1, #self.db.icons do
        local config = self.db.icons[i]
        if config.enabled then
            if config.unit == "target" and Game.IsFinisher(config.spellID) then needsCombo = true end
            if not trackedSpellsByUnit[config.unit] then
                trackedSpellsByUnit[config.unit] = {}
            end
            local aliases = SA_TrackerModel.RANK_ALIASES[config.spellID]
            local name = GetSpellInfo(config.spellID)
            local entry = {
                trackerIndex = i,
                spellID = config.spellID,
                unit = config.unit,
                auraType = config.auraType,
                aliases = aliases,
                name = name,
                category = config.unit == "target" and DRModel.CategoryOf(config.spellID, name) or nil,
            }
            if entry.category then
                self.ccTracked = true
                ccSpells[config.spellID] = true
            end
            trackedSpellsByUnit[config.unit][config.spellID] = entry
            entryByIndex[i] = entry
            local named = trackedByName[config.unit]
            if name and named and not named[name] then named[name] = entry end
            if name then viewNames[name] = true end
            if config.unit == "target" and config.lethalSkull and iconFrames[i] then
                skullIcons[#skullIcons + 1] = i
                local frame = iconFrames[i]
                if not frame.skull then self:CreateSkull(frame) end
                self:StyleSkull(frame)
                frame.skull.window:Show()
            end
            if config.unit == "player" then
                playerAuraOwners[config.spellID] = i
                if aliases then
                    for a = 1, #aliases do playerAuraOwners[aliases[a]] = i end
                end
            end
            if config.trackCooldown then
                cooldownEnabledTrackers[#cooldownEnabledTrackers + 1] = i
            else
                local frame = iconFrames[i]
                if frame and frame.cooldownText then
                    applyCooldownText(frame, "")
                end
            end
        end
    end
    if self.ccTracked then DRModel.Names() end
    if self.state then self.state:SetCrowdControl(ccSpells) end
    self:SetComboEvents(needsCombo)
    self:UpdateDriver()
    self:ApplyViewLinks()
end

function SpellTracker:ApplyViewLinks()
    for i = 1, ICON_POOL_SIZE do
        local frame = iconFrames[i]
        if frame and frame.skull then
            local config = entryByIndex[i] and self.db.icons[i]
            if not (config and config.unit == "target" and config.lethalSkull) then frame.skull.window:Hide() end
        end
    end
    for name in pairs(mirrored) do
        View.Mirror(name, nil)
        mirrored[name] = nil
    end
    for name, entry in pairs(trackedByName.target) do
        local frame = iconFrames[entry.trackerIndex]
        if frame and entry.auraType == "HARMFUL" then
            View.Mirror(name, frame.stackText)
            mirrored[name] = true
        end
    end
    View.Want("tracker", viewNames)
    self:SetLethalEvents(#skullIcons > 0)
end

local function DescInfo(name, spellID)
    local info = descInfo[name]
    if info and info.stamp == descStamp then return info end
    if not info then
        info = { points = {} }
        descInfo[name] = info
    end
    info.stamp = descStamp
    local id = spellID or info.spellID
    info.spellID = id
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(info) == "table" and Game.Readable(info.spellID) then id = info.spellID end
    end
    local text
    if id and C_Spell and C_Spell.GetSpellDescription then
        local ok, value = pcall(C_Spell.GetSpellDescription, id)
        if ok then text = Game.Readable(value) end
    end
    return Lethal.Describe(text, name, info)
end

function SpellTracker:LethalRates()
    local char = self.addon.db1.char
    char.lethalLearn = char.lethalLearn or {}
    return char.lethalLearn
end

function SpellTracker:RefreshLethal(now)
    local rates = self:LethalRates()
    local total = 0
    for _, entry in pairs(trackedSpellsByUnit.target) do
        local name = entry.name
        local index = entry.trackerIndex
        local expiration = name and self.state:Expiration(index)
        if expiration then
            local points = castPoints[index]
            local info = DescInfo(name, entry.spellID)
            local rate = Lethal.Rate(rates, name, Lethal.Slot(targetPlayer, points), Lethal.DescFor(info, points))
            total = total + Lethal.Remaining(rate, expiration, now, info.interval)
        end
    end
    total = math.floor(total + 0.5)
    for s = 1, #skullIcons do
        local skull = iconFrames[skullIcons[s]].skull
        if skull and skull.value ~= total then
            skull.value = total
            skull.reach:SetValue(total)
        end
    end
end

function SpellTracker:RefreshSkullMax()
    if #skullIcons == 0 then return end
    local ok, health = pcall(UnitHealth, "target")
    if not ok or health == nil then health = 0 end
    for s = 1, #skullIcons do
        local skull = iconFrames[skullIcons[s]].skull
        if skull then
            skull.reach:SetMinMaxValues(0, health)
            skull.reach:SetValue(skull.value)
        end
    end
end

function SpellTracker:EndLethal(index, now)
    local start = lethalStart[index]
    lethalStart[index] = nil
    local entry = entryByIndex[index]
    if not start or not entry or not entry.name then return end
    local seconds = now - start
    local record = self.state.records[index]
    local duration = record and record.predictedDuration
    if duration and seconds > duration then seconds = duration end
    if seconds <= 0 then return end
    local parts = fightSeconds[entry.name]
    if not parts then
        parts = {}
        fightSeconds[entry.name] = parts
    end
    local slot = lethalSlotAt[index] or 0
    parts[slot] = (parts[slot] or 0) + seconds
    self.fightHas = true
end

function SpellTracker:CloseFight()
    local now = GetTime()
    for index in pairs(lethalStart) do
        self:EndLethal(index, now)
        if self.state:IsActive(index) then lethalStart[index] = now end
    end
    descStamp = descStamp + 1
    if self.fightHas then
        SA_FightTotals.AfterFight(self, self.ReadMeter)
    else
        for name in pairs(fightMixed) do fightMixed[name] = nil end
    end
end

local function MeterName(spellID)
    local ok, name = pcall(C_Spell.GetSpellName, spellID)
    return ok and Game.Readable(name) or nil
end

local function AddTotals(source)
    Lethal.MeterByName(source.combatSpells, MeterName, meterTotals)
end

function SpellTracker:ReadMeter(fights)
    for name in pairs(meterTotals) do meterTotals[name] = nil end
    SA_FightTotals.EachFight("DamageDone", fights, AddTotals)
    if next(meterTotals) then
        local rates = self:LethalRates()
        for name, parts in pairs(fightSeconds) do
            local damage = meterTotals[name]
            if damage and not fightMixed[name] and next(parts) then
                local info = DescInfo(name)
                for slot in pairs(priors) do priors[slot] = nil end
                for slot in pairs(parts) do priors[slot] = Lethal.DescFor(info, slot % Lethal.PLAYER_SLOT) end
                Lethal.Spread(rates, name, damage * info.share, parts, priors)
            end
        end
    end
    for _, parts in pairs(fightSeconds) do
        for slot in pairs(parts) do parts[slot] = nil end
    end
    for name in pairs(fightMixed) do fightMixed[name] = nil end
    self.fightHas = nil
end

function SpellTracker:Reload()
    if not self.db then return end

    self.db.knownDurations = self.db.knownDurations or {}
    self.state:SetKnownDurations(self.db.knownDurations)
    self.db.animQuality = FX:SetQuality(self.db.animQuality)
    if not Lethal.ART[self.db.skullArt] then self.db.skullArt = "skull" end
    local char = self.addon and self.addon.db1 and self.addon.db1.char
    if char then char.lethalRates = nil end

    self:MigrateIconSettings()
    self.screen:SetLocked(self.db.locked, true)
    self:UpdateContainerVisibility()
    self:RestoreIconStates()
    self:RebuildTrackingLookups()
    self:RebuildTimed()
    self:RefreshAllTrackers()
    Plate:Refresh()
end

function SpellTracker:RebuildTimed()
    for i = #timedTrackers, 1, -1 do
        timedSet[timedTrackers[i]] = nil
        timedTrackers[i] = nil
    end
    local now = GetTime()
    for i = 1, #self.db.icons do
        if self.state:Remaining(i, now) then
            trackTimed(i)
        end
    end
    self:UpdateDriver()
end

function SpellTracker:GetSettings()
    return self.db
end

local SKULL_KEYS = { skullSize = true, skullArt = true, skullPop = true, animQuality = true }

function SpellTracker:Apply(changedKey)
    if changedKey == nil then
        self:Reload()
        return
    end
    local db = self.db
    if changedKey == "locked" then
        self:SetLocked(db.locked)
        return
    end
    if changedKey == "animQuality" then
        db.animQuality = FX:SetQuality(db.animQuality)
    end
    if changedKey == "showBorderTimer" then
        self:RefreshAllTrackers()
    end
    if SKULL_KEYS[changedKey] then
        for i = 1, ICON_POOL_SIZE do
            local frame = iconFrames[i]
            if frame then self:StyleSkull(frame) end
        end
    end
    if Settings.IsPlateKey(changedKey) then
        self:Reload()
    end
end

function SpellTracker:SetIconSetting(index, key, value)
    local icon = self.db and self.db.icons[index]
    if not icon then return end
    if Settings.SetIcon(icon, key, value) then
        self:Reload()
    end
end

function SpellTracker:SetLocked(locked)
    if not self.db then return end
    self.db.locked = locked
    self.screen:SetLocked(locked, true)
    self:RestoreIconStates()
end

function SpellTracker:ReloadIcons()
    self.db = self.addon.db1.profile.spellTracker
    if not self.db then return end
    self.state = SA_TrackerState.New()
    for i = 1, ICON_POOL_SIZE do
        self:ResetFrameDisplay(iconFrames[i])
    end
    for _, icon in ipairs(self.db.icons) do
        Settings.Backfill(icon)
    end
    self:Reload()
end

function SpellTracker:AddTrackedSpell(spellID, unit, auraType)
    if not self.db then return false end
    local newIndex = #self.db.icons + 1
    if newIndex > ICON_POOL_SIZE then
        self.addon:Print("Cannot add more than " .. ICON_POOL_SIZE .. " tracked spells.")
        return false
    end

    local defaultX = (newIndex - 1) * (ICON_SIZE + ICON_SPACING) + CONSTANTS.DEFAULT_POS_X_OFFSET
    local defaultY = CONSTANTS.DEFAULT_POS_Y

    self.db.icons[newIndex] = Settings.NewIcon({
        spellID = spellID,
        unit = unit,
        auraType = auraType,
        posX = defaultX,
        posY = defaultY,
    })

    self:Reload()
    return true
end

function SpellTracker:RemoveTrackedSpell(index)
    if not self.db then return end
    if index < 1 or index > #self.db.icons then return end

    local count = #self.db.icons
    table.remove(self.db.icons, index)
    self.state:Remove(index, count)
    for i = index, count do
        self:ResetFrameDisplay(iconFrames[i])
    end
    self:Reload()
    self:ReapplyPredictedAuras(index)
end

function SpellTracker:ResetFrameDisplay(frame)
    if not frame then return end
    frame.timerText:SetText("")
    frame.lastTimerText = ""
    frame.cooldown:Clear()
    frame.auraNumbers:Clear()
    if frame.borderCooldown then frame.borderCooldown:Clear() end
    frame.cooldownNumbers:Clear()
    frame.cooldownNumbers.sentStart = nil
    frame.cooldownNumbers.sentDuration = nil
    frame.cooldownNumbers.secretShown = nil
    FX:Rest(frame)
    frame.shiftBase = nil
    frame.cooldownText:SetText("")
    frame.cooldownText:SetTextColor(1, 0.82, 0, 1)
    frame.lastCooldownText = ""
    applyGlow(frame, nil)
    frame.lastPosition = nil
    frame.plateShown, frame.plateAlpha, frame.plateKey = nil, nil, nil
    frame.trackerIndex = nil
    frame.spellID = nil
    frame:Hide()
end

function SpellTracker:ReapplyPredictedAuras(fromIndex)
    local now = GetTime()
    for i = fromIndex, #self.db.icons do
        local config = self.db.icons[i]
        local decision = config and config.enabled and self.state:Resume(i, now)
        if decision then
            self:UpdateTracker(i, config.spellID, decision)
        end
    end
end

SpellTracker.MAX_ICONS = ICON_POOL_SIZE

SoundAlerter.SpellTracker = SpellTracker
SA_Modules.Register({ key = "SpellTracker", module = SpellTracker, db = "spellTracker", title = "Spell Tracker", nav = { section = "Displays", order = 27 }, options = "BuildSpellTrackerOptions", check = function(path) return Settings.IsGlobalKey(path) end })
