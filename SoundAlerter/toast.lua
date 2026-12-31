local SoundAlerter = LibStub("AceAddon-3.0"):GetAddon("SoundAlerter")
if not SoundAlerter then
    return
end

local Toast = {}
SA_Toast = Toast

local AfterCombat = SA_AfterCombat

local FADE_IN_DURATION = 0.2
local FADE_OUT_DURATION = 0.5
local SLIDE_DURATION = 0.2
local DISMISS_DELAY = 0.15
local MAX_SEGMENTS = 30

Toast.FADE_IN_DURATION = FADE_IN_DURATION

local Engine = {}
Engine.__index = Engine

function Toast.RainbowColor(time)
    local frequency = math.pi * 2 / 6.0
    local r = math.sin(frequency * time + 0) * 0.5 + 0.5
    local g = math.sin(frequency * time + 2.0944) * 0.5 + 0.5
    local b = math.sin(frequency * time + 4.1888) * 0.5 + 0.5
    return r, g, b
end

function Toast.GrowsUp(y, height, screen)
    return y - height / 2 < -screen / 2
end

local function IsLocked(toast)
    return toast.isSecure and InCombatLockdown()
end

local function BeginPause(toast)
    if not toast.inUse or toast.pendingDismiss then
        return
    end
    local now = GetTime()
    local elapsed = now - toast.startTime - toast.pauseState.totalTime
    if elapsed >= FADE_IN_DURATION and elapsed < (FADE_IN_DURATION + toast.displayDuration) then
        toast.pauseState.active = true
        toast.pauseState.startTime = now
    end
end

local function EndPause(toast)
    local pause = toast.pauseState
    if pause.active then
        pause.active = false
        pause.totalTime = pause.totalTime + (GetTime() - pause.startTime)
        pause.startTime = 0
    end
end

local function SlideFinished(group)
    local toast = group.toast
    toast:SetPoint("TOP", UIParent, "TOP", toast.slideBaseX, toast.slideToY)
end

local function EngineSlide(toast, baseX, targetY)
    local group = toast.slideGroup
    if not group then
        group = toast:CreateAnimationGroup()
        group.toast = toast
        local move = group:CreateAnimation("Translation")
        move:SetDuration(SLIDE_DURATION)
        move:SetSmoothing("OUT")
        group.move = move
        group:SetScript("OnFinished", SlideFinished)
        toast.slideGroup = group
    end
    local fromY = toast.currentY
    if group:IsPlaying() then
        fromY = toast.slideFromY + (toast.slideToY - toast.slideFromY) * group.move:GetSmoothProgress()
        group:Stop()
    end
    toast:SetPoint("TOP", UIParent, "TOP", baseX, fromY)
    toast.slideFromY, toast.slideToY, toast.slideBaseX = fromY, targetY, baseX
    toast.currentY = targetY
    group.move:SetOffset(0, targetY - fromY)
    group:Play()
end

local function ByCreationTime(a, b)
    return a.creationTime < b.creationTime
end

local function UpdateCountdownSegments(toast, displayElapsed)
    local data = toast.cachedSegmentData
    if not toast.countdownBar or not data then
        return
    end

    local segments = toast.countdownBar.segments
    local secondsElapsed = math.floor(displayElapsed)
    local currentSegmentIndex = secondsElapsed + 1
    if currentSegmentIndex <= data.duration and segments[currentSegmentIndex] then
        segments[currentSegmentIndex]:SetAlpha(1 - (displayElapsed % 1))
    end

    for i = (data.lastHiddenSegment or 0) + 1, secondsElapsed do
        if segments[i] then
            segments[i]:SetAlpha(0)
        end
    end
    data.lastHiddenSegment = secondsElapsed
end

local function ToastOnUpdate(toast)
    if not toast.inUse then
        toast:SetScript("OnUpdate", nil)
        return
    end

    local engine = toast.engine
    local config = engine.config
    local now = GetTime()
    local locked = IsLocked(toast)

    if toast.isSliding and not locked then
        local t = (now - toast.slideStartTime) / SLIDE_DURATION
        if t >= 1 then
            toast.currentY = toast.slideToY
            toast.isSliding = false
        else
            local eased = 1 - (1 - t) * (1 - t)
            toast.currentY = toast.slideFromY + (toast.slideToY - toast.slideFromY) * eased
        end
        toast:SetPoint("TOP", UIParent, "TOP", toast.slideBaseX, toast.currentY)
    end

    if toast.pauseState.active then
        return
    end

    local elapsed = now - toast.startTime - toast.pauseState.totalTime
    local secureButton = config.mirrorSecureAlpha and toast.secureButton

    config.tickBorder(toast, now)

    if elapsed < FADE_IN_DURATION then
        local linear = elapsed / FADE_IN_DURATION
        local progress = 1 - (1 - linear) * (1 - linear)
        toast:SetAlpha(progress)
        if not locked then
            local motion = config.motion
            if not (motion and motion(toast, progress, 1)) then
                toast:SetScale(1.15 - (0.15 * progress))
            end
        end
        if secureButton then
            secureButton:SetAlpha(progress)
        end
    elseif elapsed < (FADE_IN_DURATION + toast.displayDuration) then
        if not toast.displayApplied then
            toast:SetAlpha(1)
            if secureButton then
                secureButton:SetAlpha(1)
            end
            if not locked then
                toast:SetScale(1.0)
                if config.motion then config.motion(toast, 1, 1) end
                toast.displayApplied = true
            end
        end
        UpdateCountdownSegments(toast, elapsed - FADE_IN_DURATION)
    elseif elapsed < (FADE_IN_DURATION + toast.displayDuration + FADE_OUT_DURATION) then
        local linear = (elapsed - FADE_IN_DURATION - toast.displayDuration) / FADE_OUT_DURATION
        local fadeProgress = linear * linear
        toast:SetAlpha(1 - fadeProgress)
        if not locked and config.motion then config.motion(toast, fadeProgress, 2) end
        if secureButton then
            secureButton:SetAlpha(1 - fadeProgress)
        end

        if not toast.segmentsHidden and toast.countdownBar and toast.cachedSegmentData then
            for i = 1, toast.cachedSegmentData.duration do
                local segment = toast.countdownBar.segments[i]
                if segment then
                    segment:SetAlpha(0)
                end
            end
            toast.segmentsHidden = true
        end
    else
        toast:SetScript("OnUpdate", nil)
        engine:Release(toast)
    end
end

function Toast.New(config)
    return setmetatable({
        config = config,
        securePool = {},
        insecurePool = {},
        active = {},
        swapMetrics = {count = 0, frames = 0, totalTime = 0, maxTime = 0, histogram = {}},
        deferred = {},
    }, Engine)
end

local function Segment(bar, index)
    local segment = bar.segments[index]
    if segment or index > MAX_SEGMENTS then return segment end
    segment = bar:CreateTexture(nil, "OVERLAY")
    segment:SetTexture("Interface\\Buttons\\WHITE8X8")
    segment:SetHeight(bar:GetHeight())
    segment:SetVertexColor(0.8, 0.2, 0.2, 1)
    segment:Hide()
    bar.segments[index] = segment
    return segment
end

function Engine:BuildFrame(index, isSecure)
    local config = self.config
    local engine = self
    local frameName = config.prefix..(isSecure and "SecureToast" or "InsecureToast")..index
    local toast = CreateFrame("Button", frameName, UIParent, "BackdropTemplate")
    toast:SetSize(config.width, config.height)
    toast:SetFrameStrata("HIGH")
    toast:SetFrameLevel(100)
    toast:Hide()
    toast:SetAlpha(0)

    toast:SetBackdrop({
        bgFile = config.backdropFile(),
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = {left = 4, right = 4, top = 4, bottom = 4}
    })
    toast:SetBackdropColor(0, 0, 0, 0.85)
    toast:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)

    toast.icon = toast:CreateTexture(nil, "ARTWORK")
    toast.icon:SetSize(56, 56)
    toast.icon:SetPoint("LEFT", 8, 0)

    toast.titleText = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    toast.titleText:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, -4)
    toast.titleText:SetPoint("RIGHT", -8, 0)
    toast.titleText:SetJustifyH("LEFT")
    toast.titleText:SetTextColor(1, 1, 1)

    toast.detailText = toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    toast.detailText:SetPoint("TOPLEFT", toast.titleText, "BOTTOMLEFT", 0, -4)
    toast.detailText:SetPoint("RIGHT", -8, 0)
    toast.detailText:SetJustifyH("LEFT")
    toast.detailText:SetTextColor(0.8, 0.8, 0.8)

    if config.buildContent then
        config.buildContent(toast)
    end

    toast.countdownBar = CreateFrame("Frame", nil, toast)
    toast.countdownBar:SetHeight(3)
    toast.countdownBar:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 4, 4)
    toast.countdownBar:SetPoint("BOTTOMRIGHT", toast, "BOTTOMRIGHT", -4, 4)
    toast.countdownBar:SetFrameLevel(toast:GetFrameLevel() + 2)
    toast.countdownBar.segments = {}

    toast.engine = self
    toast.startTime = 0
    toast.displayDuration = 0
    toast.elapsedTime = 0
    toast.poolIndex = index
    toast.inUse = false
    toast.creationTime = 0
    toast.pauseState = {active = false, startTime = 0, totalTime = 0}
    toast.cachedSegmentData = nil
    toast.userData = {}
    toast.isSecure = isSecure

    if isSecure then
        local secureButton = CreateFrame("Button", frameName.."SecureAction", UIParent, "SecureActionButtonTemplate")
        secureButton:SetAllPoints(toast)
        secureButton:SetFrameStrata("HIGH")
        secureButton:SetFrameLevel(101)
        secureButton:Hide()
        if config.onMenu then
            secureButton:RegisterForClicks("LeftButtonDown", "RightButtonUp")
        else
            secureButton:RegisterForClicks("LeftButtonDown")
        end
        secureButton:SetAttribute("type1", "macro")

        if config.onSecureCreated then
            config.onSecureCreated(secureButton, toast)
        end

        secureButton:SetScript("OnEnter", function() BeginPause(toast) end)
        secureButton:SetScript("OnLeave", function() EndPause(toast) end)

        toast.secureButton = secureButton
    end

    toast:EnableMouse(true)
    if config.onMenu then
        toast:RegisterForClicks("LeftButtonDown", "RightButtonUp")
    else
        toast:RegisterForClicks("LeftButtonDown")
    end
    toast:SetScript("OnClick", function(frame, button)
        if button == "RightButton" then
            if not frame.isSecure and config.onMenu then config.onMenu(frame) end
            return
        end
        if frame.isSecure or not config.canDismissOnClick() then
            return
        end

        if not (frame.userData and frame.userData.unitName) then
            return
        end

        frame.pendingDismiss = true
        frame.dismissTime = GetTime() + DISMISS_DELAY

        frame:SetScript("OnUpdate", function(dismissing)
            if dismissing.pendingDismiss and GetTime() >= dismissing.dismissTime then
                dismissing.pendingDismiss = false
                dismissing:SetScript("OnUpdate", nil)
                engine:Release(dismissing)
            end
        end)
    end)

    toast:SetScript("OnEnter", BeginPause)
    toast:SetScript("OnLeave", EndPause)

    if config.styleFrame then config.styleFrame(toast) end

    return toast
end

local function ResizePool(pool, width, height, styleFrame)
    for i = 1, #pool do
        local toast = pool[i]
        toast:SetSize(width, height)
        if styleFrame then styleFrame(toast) end
    end
end

function Engine:Later()
    return InCombatLockdown() and AfterCombat.Hold(self, self.Settle, self)
end

function Engine:Resize(width, height, style)
    local config = self.config
    if config.width == width and config.height == height and config.style == style then
        self.pendingSize = nil
        return true
    end
    if self.securePool[1] and self:Later() then
        local pending = self.pendingSize or {}
        pending[1], pending[2], pending[3] = width, height, style
        self.pendingSize = pending
        return false
    end
    self.pendingSize = nil
    self:ReleaseAll()
    config.width, config.height, config.style = width, height, style
    ResizePool(self.insecurePool, width, height, config.styleFrame)
    ResizePool(self.securePool, width, height, config.styleFrame)
    return true
end

function Engine:BuildFrameChecked(index, isSecure)
    local ok, frame = pcall(self.BuildFrame, self, index, isSecure)
    if not ok then
        error(self.config.label..": "..(isSecure and "secure" or "insecure").." frame "..index.." failed to create — "..tostring(frame))
    end
    return frame
end

function Engine:Free(isSecure)
    local pool = isSecure and self.securePool or self.insecurePool
    local built = #pool
    for i = 1, built do
        if not pool[i].inUse then return pool[i] end
    end
    if built >= self.config.maxToasts then return nil end
    pool[built + 1] = self:BuildFrameChecked(built + 1, isSecure)
    return pool[built + 1]
end

function Engine:Acquire()
    local locked = InCombatLockdown() and true or false
    local toast = self:Free(not locked)
    if toast then
        toast.inUse = true
        if locked then self:Later() end
        return toast
    end
    local active = self.active
    for i = 1, #active do
        local oldest = active[i]
        if oldest.isSecure ~= locked then
            self:Clear(oldest)
            oldest.inUse = true
            if self.config.onExhausted then self.config.onExhausted(oldest) end
            return oldest
        end
    end
    return nil
end

function Engine:HideToast(toast)
    toast:SetAlpha(0)
    if not IsLocked(toast) then
        toast:Hide()
        return
    end
    if toast.secureButton then toast.secureButton:SetAlpha(0) end
    self.deferred[toast] = true
    self:Later()
end

function Engine:Arm(toast, alpha)
    local button, unitName = toast.secureButton, toast.userData.unitName
    if not button or not unitName or InCombatLockdown() then return false end
    self.config.armClick(button, unitName)
    button:SetAlpha(alpha or 1)
    button:Show()
    return true
end

function Engine:Disarm(toast)
    local config, button = self.config, toast.secureButton
    toast:SetScale(1.0)
    if config.manageMouse then toast:EnableMouse(false) end
    if not button then return end
    button:Hide()
    button:SetAlpha(1)
    if config.manageMouse then button:EnableMouse(false) end
    for _, attribute in ipairs(config.secureAttributes) do button:SetAttribute(attribute, nil) end
end

function Engine:Settle()
    for toast in pairs(self.deferred) do
        self.deferred[toast] = nil
        if not toast.inUse then
            toast:Hide()
            self:Disarm(toast)
        elseif toast.secureButton then
            toast.secureButton:SetAlpha(1)
        end
    end
    local pending = self.pendingSize
    if pending then self:Resize(pending[1], pending[2], pending[3]) end
    if #self.active == 0 then return end
    self:Swap()
    self:UpdateLayout()
end

function Engine:Clear(toast)
    local config = self.config

    toast:SetScript("OnUpdate", nil)
    self:HideToast(toast)
    if not IsLocked(toast) then self:Disarm(toast) end

    toast.inUse = false
    toast.creationTime = 0
    toast.startTime = 0
    toast.displayDuration = 0
    toast.elapsedTime = 0
    toast.pendingDismiss = false
    toast.dismissTime = nil
    toast.segmentsHidden = false
    toast.displayApplied = false

    local segments = toast.countdownBar.segments
    local data = toast.cachedSegmentData
    toast.cachedSegmentData = nil
    for i = 1, data and math.min(data.duration, #segments) or 0 do
        segments[i]:Hide()
    end

    toast.pauseState.active = false
    toast.pauseState.startTime = 0
    toast.pauseState.totalTime = 0

    if toast.slideGroup then toast.slideGroup:Stop() end
    toast.currentY = nil
    toast.isSliding = false
    toast.slideFromY = nil
    toast.slideToY = nil
    toast.slideStartTime = nil
    toast.slideBaseX = nil

    toast.titleText:SetText("")
    toast.detailText:SetText("")
    toast.icon:SetTexture(nil)
    toast:SetBackdropColor(0, 0, 0, 0.85)
    toast:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)

    if config.onRelease then
        config.onRelease(toast)
    end

    for _, field in ipairs(config.userFields) do
        toast.userData[field] = nil
    end

    local active = self.active
    for i = #active, 1, -1 do
        if active[i] == toast then
            table.remove(active, i)
            break
        end
    end
end

function Engine:Release(toast)
    if not toast then return end
    self:Clear(toast)
    self:UpdateLayout()
end

function Engine:ReleaseAll()
    local active = self.active
    for i = #active, 1, -1 do
        self:Clear(active[i])
    end
end

function Engine:UpdateLayout()
    local active = self.active
    if #active == 0 then return end
    local config = self.config
    local baseX, baseY = config.position()
    local up = Toast.GrowsUp(baseY, config.height, UIParent:GetHeight())
    self:Later()
    if #active > 1 then table.sort(active, ByCreationTime) end

    if config.slide then
        local step = (config.height + config.spacing) * (up and 1 or -1)
        for i, toast in ipairs(active) do
            local targetY = baseY + (i - 1) * step
            toast.layoutX = baseX

            if toast.currentY == nil then
                toast.currentY = targetY
                toast:ClearAllPoints()
                toast:SetPoint("TOP", UIParent, "TOP", baseX, targetY)
            elseif toast.currentY ~= targetY and not toast.isSecure then
                EngineSlide(toast, baseX, targetY)
            elseif toast.currentY ~= targetY then
                toast.slideFromY = toast.currentY
                toast.slideToY = targetY
                toast.slideStartTime = GetTime()
                toast.slideBaseX = baseX
                toast.isSliding = true
            end
        end
        return
    end

    for i, toast in ipairs(active) do
        if not IsLocked(toast) then
            toast:ClearAllPoints()
            if i == 1 then
                toast:SetPoint("TOP", UIParent, "TOP", baseX, baseY)
            elseif up then
                toast:SetPoint("BOTTOM", active[i - 1], "TOP", 0, config.spacing)
            else
                toast:SetPoint("TOP", active[i - 1], "BOTTOM", 0, -config.spacing)
            end
        end
    end
end

function Engine:Start(toast, displayDuration, segmentColor)
    local config = self.config

    local now = GetTime()
    toast.creationTime = now
    table.insert(self.active, toast)
    self:UpdateLayout()

    toast.startTime = now
    toast.displayDuration = displayDuration
    toast.elapsedTime = 0

    local duration = math.ceil(displayDuration)
    local segmentWidth = config.segmentWidth(toast, duration)
    local bar = toast.countdownBar

    toast.cachedSegmentData = {
        duration = duration,
        segmentWidth = segmentWidth,
        lastHiddenSegment = 0
    }

    for i = 1, math.min(duration, MAX_SEGMENTS) do
        local segment = Segment(bar, i)
        if segment then
            segment:ClearAllPoints()
            segment:SetPoint("LEFT", bar, "LEFT", (i - 1) * segmentWidth, 0)
            segment:SetWidth(segmentWidth - 2)
            if segmentColor then
                segment:SetVertexColor(segmentColor[1], segmentColor[2], segmentColor[3], segmentColor[4])
            end
            segment:SetAlpha(1)
            segment:Show()
        end
    end

    toast.pauseState.active = false
    toast.pauseState.startTime = 0
    toast.pauseState.totalTime = 0
    toast.segmentsHidden = false
    toast.displayApplied = false

    self:Arm(toast)
    local locked = IsLocked(toast)
    toast:SetAlpha(0)
    if not locked then
        toast:SetScale(1.0)
    end
    toast:Show()

    if config.manageMouse then
        if not locked then
            toast:EnableMouse(true)
        end
        if toast.secureButton and not InCombatLockdown() then
            toast.secureButton:EnableMouse(true)
        end
    end

    toast:SetScript("OnUpdate", ToastOnUpdate)
end

function Engine:CopyToast(oldFrame, newFrame)
    if not oldFrame or not newFrame then
        return false
    end

    local config = self.config

    for _, field in ipairs(config.userFields) do
        newFrame.userData[field] = oldFrame.userData and oldFrame.userData[field]
    end

    newFrame.startTime = oldFrame.startTime
    newFrame.displayDuration = oldFrame.displayDuration
    newFrame.creationTime = oldFrame.creationTime
    newFrame.elapsedTime = oldFrame.elapsedTime
    newFrame.currentY = oldFrame.currentY

    if newFrame.currentY then
        local baseX = config.position()
        newFrame:ClearAllPoints()
        newFrame:SetPoint("TOP", UIParent, "TOP", baseX, newFrame.currentY)
    end

    newFrame:SetAlpha(oldFrame:GetAlpha())
    newFrame.pauseState.active = oldFrame.pauseState.active
    newFrame.pauseState.startTime = oldFrame.pauseState.active and GetTime() or 0
    newFrame.pauseState.totalTime = oldFrame.pauseState.totalTime

    newFrame.pendingDismiss = oldFrame.pendingDismiss
    newFrame.dismissTime = oldFrame.dismissTime

    local data = oldFrame.cachedSegmentData
    if data then
        newFrame.cachedSegmentData = data

        for i = 1, math.min(data.duration, MAX_SEGMENTS) do
            local oldSegment = oldFrame.countdownBar.segments[i]
            local newSegment = oldSegment and Segment(newFrame.countdownBar, i)
            if newSegment then
                newSegment:ClearAllPoints()
                newSegment:SetPoint("LEFT", newFrame.countdownBar, "LEFT", (i - 1) * data.segmentWidth, 0)
                newSegment:SetWidth(data.segmentWidth - 2)
                newSegment:SetVertexColor(oldSegment:GetVertexColor())
                newSegment:SetAlpha(oldSegment:GetAlpha())
                if oldSegment:IsShown() then
                    newSegment:Show()
                else
                    newSegment:Hide()
                end
            end
        end
    end

    newFrame:SetBackdropColor(oldFrame:GetBackdropColor())
    newFrame:SetBackdropBorderColor(oldFrame:GetBackdropBorderColor())

    if config.copyContent then
        config.copyContent(oldFrame, newFrame)
    end
    self:Arm(newFrame, config.mirrorSecureAlpha and newFrame:GetAlpha() or 1)

    if config.manageMouse then
        newFrame:EnableMouse(true)
        if newFrame.secureButton then newFrame.secureButton:EnableMouse(true) end
    end

    newFrame.inUse = true
    newFrame:SetScript("OnUpdate", oldFrame:GetScript("OnUpdate"))

    return true
end

function Engine:Swap()
    local active, metrics, config = self.active, self.swapMetrics, self.config
    local startTime = debugprofilestop()
    local swapped, index = 0, 1
    while index <= #active do
        local old = active[index]
        if old.isSecure then
            index = index + 1
        else
            local new = self:Free(true)
            if new then
                self:CopyToast(old, new)
                active[index] = new
                new:Show()
                self:Clear(old)
                swapped, index = swapped + 1, index + 1
            else
                local oldest
                for i = 1, #active do
                    if active[i].isSecure then
                        oldest = active[i]
                        break
                    end
                end
                if not oldest then break end
                self:Clear(oldest)
                index = 1
            end
        end
    end
    if swapped == 0 then return end

    local elapsed = debugprofilestop() - startTime
    metrics.count = metrics.count + 1
    metrics.frames = metrics.frames + swapped
    metrics.totalTime = metrics.totalTime + elapsed
    metrics.maxTime = math.max(metrics.maxTime, elapsed)
    metrics.histogram[swapped] = (metrics.histogram[swapped] or 0) + 1
    SoundAlerter:Debug("BarSwap", "%s: %d frames swapped in %.2fms (avg %.2fms, max %.2fms)",
        config.swapLabel, swapped, elapsed, metrics.totalTime / metrics.count, metrics.maxTime)
    if elapsed > config.swapBudgetMs then
        SoundAlerter:Print(string.format("[%s SWAP WARNING] Frame swap took %.2fms (exceeds %.1fms budget)",
            config.swapLabel, elapsed, config.swapBudgetMs))
    end
end
