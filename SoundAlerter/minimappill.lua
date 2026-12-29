local SoundAlerter = SoundAlerter
local AfterCombat = SA_AfterCombat
local Kit = SoundAlerter.Page.Kit
local FX = SA_MenuFX

local MinimapPill = {}

local OFFSET_Y = -22
local CLOSE_WIDTH, LINE_HEIGHT, DRAIN_END = 20, 2, 0.002
local FILL, EDGE = { 0.082, 0.094, 0.118 }, { 0.54, 0.39, 0.13 }
local JOB = "minimapPill"

MinimapPill.CLOSE_WIDTH = CLOSE_WIDTH

local result, question, showing, timer

local function StopTimer()
    if timer then timer:Cancel() end
    timer = nil
end

local function PutAway(frame)
    if showing ~= frame then return end
    showing = nil
    frame:Hide()
    if frame ~= result then return end
    StopTimer()
    if frame.drain then frame.drain:Stop() end
end

local function TimeUp()
    timer = nil
    MinimapPill.Drop(result)
end

local function Turn()
    local front = result or question
    if front == showing or AfterCombat.Hold(JOB, Turn) then return end
    if showing then PutAway(showing) end
    if not front then return end
    showing = front
    if front.Reveal then front:Reveal() end
    front:Show()
    if FX and FX.Appear then FX.Appear(front) end
    if front ~= result then return end
    if front.drain then
        front.drain:Stop()
        front.drain:Play()
    end
    timer = C_Timer.NewTimer(front.seconds, TimeUp)
end

function MinimapPill.Place(frame)
    frame:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, OFFSET_Y)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:Hide()
end

function MinimapPill.New(height, seconds, onClick)
    local DK = SoundAlerter.DebriefFrame.Kit
    local frame = CreateFrame("Button", nil, UIParent)
    frame:SetHeight(height)
    MinimapPill.Place(frame)
    frame.seconds = seconds
    frame.texts, frame.ppu = {}, SoundAlerter.BarUtils:PixelsPerUnit(UIParent)
    local fill = DK.flat(frame, "BACKGROUND")
    fill:SetAllPoints(frame)
    fill:SetVertexColor(FILL[1], FILL[2], FILL[3], 0.95)
    Kit.Outline(frame, EDGE)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(CLOSE_WIDTH, height)
    close:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    local cross = DK.crisp(frame, close, 12, Kit.COLOR.muted, "CENTER")
    cross:SetAllPoints(close)
    cross:SetText("x")
    close:SetScript("OnClick", function() MinimapPill.Drop(frame) end)
    local line = DK.flat(frame, "OVERLAY")
    line:SetHeight(LINE_HEIGHT)
    line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    local drain = line:CreateAnimationGroup()
    local shrink = drain:CreateAnimation("Scale")
    shrink:SetDuration(seconds)
    shrink:SetScaleFrom(1, 1)
    shrink:SetScaleTo(DRAIN_END, 1)
    shrink:SetOrigin("LEFT", 0, 0)
    frame.close, frame.line, frame.drain = close, line, drain
    frame:SetScript("OnClick", onClick)
    return frame
end

function MinimapPill.Show(frame)
    if frame.seconds then
        if result then PutAway(result) end
        result = frame
    else
        question = frame
    end
    Turn()
end

function MinimapPill.Drop(frame)
    if not frame or (frame ~= result and frame ~= question) then return end
    PutAway(frame)
    if frame == result then result = nil else question = nil end
    if result or question then Turn() else AfterCombat.Cancel(JOB) end
end

SoundAlerter.MinimapPill = MinimapPill
