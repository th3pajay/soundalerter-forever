local SoundAlerter = SoundAlerter
local AceGUI = LibStub("AceGUI-3.0")
local Kit = SoundAlerter.Page.Kit
local QuickStart = SA_QuickStart
local FX = SA_MenuFX

local COLOR, Paint, Outline, Text, Tint = Kit.COLOR, Kit.Paint, Kit.Outline, Kit.Text, Kit.Tint

local WIDGET = "SoundAlerterQuickStart"
local WINDOW_NAME = "SoundAlerterSetupWindow"
local WINDOW_WIDTH, WINDOW_HEIGHT, TITLE_HEIGHT = 680, 520, 30
local WINDOW_COLOR = { 0.059, 0.071, 0.094 }
local GOLD = { 0.95, 0.85, 0.6 }
local PAD, GAP = 18, 8
local SEGMENT_HEIGHT = 4
local HEAD_Y, BODY_Y = 50, 112
local FOOTER_HEIGHT = 46
local ROW_HEIGHT, CARD_HEIGHT, HEADING_HEIGHT, CHOICE_HEIGHT, SUMMARY_HEIGHT = 34, 58, 22, 36, 26
local VALUE_X = 170
local FIRST_RUN_DELAY = 3
local PILL_WIDTH, PILL_OPEN_WIDTH, PILL_HEIGHT, PILL_OPEN_HEIGHT = 178, 262, 26, 124
local PILL_ICON = [[Interface\Icons\Spell_Nature_ForceOfNature]]
local PILL_EDGE = { 0.54, 0.39, 0.13 }
local PILL_FILL = { 0.055, 0.067, 0.086 }
local TEST_SOUND = "trinket.mp3"
local MAX_STEPS = #QuickStart.STEPS
local SCOPES = { { "myself", "Target and focus" }, { "enemyinrange", "All enemies in range" } }

local wizard, window
local environment = { supported = false }

local function profile()
    return SoundAlerter.db1 and SoundAlerter.db1.profile
end

local function volume()
    return math.floor((tonumber(GetCVar("Sound_MasterVolume")) or 1) * 100 + 0.5)
end

local function markDone()
    local global = SoundAlerter.db1 and SoundAlerter.db1.global
    if global then global.quickStartDone = true end
end

local function writeItem(item, current, value)
    local owner = SoundAlerter[item.owner]
    if not owner then return end
    if item.set then
        item.set(current, value)
        owner:Apply(nil)
    else
        for _, path in ipairs(item.paths) do owner:SetSetting(path, value) end
    end
    if item.consent then SoundAlerter:AnswerSightingsConsent(value) end
end

local function Take(pool, index, factory, owner, parent)
    local frame = pool[index]
    if not frame then
        frame = factory(owner, parent)
        pool[index] = frame
    end
    return frame
end

local function HideFrom(pool, first)
    for index = first, #pool do pool[index]:Hide() end
end

local function NewHeading(_, parent)
    local heading = CreateFrame("Frame", nil, parent)
    heading.text = Text(heading, 11, COLOR.muted)
    heading.text:SetPoint("BOTTOMLEFT", heading, "BOTTOMLEFT", 8, 3)
    return heading
end

local function NewRow(owner, parent)
    local row = CreateFrame("Button", nil, parent)
    row.tint = Paint(row, COLOR.line, 0.5)
    row.tint:SetAllPoints(row)
    row.tint:Hide()
    row.title = Text(row, 13, COLOR.text)
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -4)
    row.title:SetPoint("RIGHT", row, "RIGHT", -64, 0)
    row.hint = Text(row, 11, COLOR.muted)
    row.hint:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
    row.hint:SetPoint("RIGHT", row, "RIGHT", -64, 0)
    row.switch = Kit.MakeToggle(row, function(value) owner:Toggle(row, value) end)
    row.switch.frame:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row:SetScript("OnClick", function() row.switch.frame:Click() end)
    FX.Hover(row, row.tint, row.switch.frame)
    return row
end

local function NewCard(owner, parent)
    local card = CreateFrame("Button", nil, parent)
    card.fill = Paint(card, COLOR.card)
    card.fill:SetAllPoints(card)
    Outline(card, COLOR.line)
    card.title = Text(card, 13, COLOR.text)
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
    card.title:SetPoint("RIGHT", card, "RIGHT", -10, 0)
    card.hint = Text(card, 11, COLOR.muted)
    card.hint:SetWordWrap(true)
    card.hint:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
    card.hint:SetPoint("RIGHT", card, "RIGHT", -10, 0)
    card:SetScript("OnClick", function() owner:Preset(card.key) end)
    return card
end

local function NewCardRow(owner, parent)
    local row = CreateFrame("Frame", nil, parent)
    row.cards = {}
    for index = 1, #QuickStart.PRESETS do
        row.cards[index] = NewCard(owner, row)
    end
    row:SetScript("OnSizeChanged", function(self, width)
        local count = #self.cards
        local size = (width - (count - 1) * GAP) / count
        for index, card in ipairs(self.cards) do
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", self, "TOPLEFT", (index - 1) * (size + GAP), 0)
            card:SetSize(size, CARD_HEIGHT)
        end
    end)
    return row
end

local function NewChoice(owner, parent)
    local row = CreateFrame("Frame", nil, parent)
    row.title = Text(row, 13, COLOR.text)
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -4)
    row.hint = Text(row, 11, COLOR.muted)
    row.hint:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
    row.chips = {}
    local anchor
    for index = #SCOPES, 1, -1 do
        local option = SCOPES[index]
        local chip = Kit.MakeChip(row, option[2], function() owner:Scope(option[1]) end)
        if anchor then
            chip.frame:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
        else
            chip.frame:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        end
        anchor = chip.frame
        row.chips[index] = chip
    end
    return row
end

local function NewVolume(_, parent)
    local row = CreateFrame("Frame", nil, parent)
    row.title = Text(row, 13, COLOR.text)
    row.title:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.test = Kit.MakeButton(row, "Play test sound", function()
        local current = profile()
        if current then SoundAlerter:PlayVoice(current.sapath .. TEST_SOUND) end
    end)
    row.test.frame:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.slider = Kit.MakeRange(row, { min = 0, max = 100, step = 10, unit = "%" }, function(value)
        SetCVar("Sound_MasterVolume", tostring(value / 100))
    end)
    row.slider.frame:SetPoint("RIGHT", row.test.frame, "LEFT", -12, 0)
    return row
end

local function NewSummary(_, parent)
    local row = CreateFrame("Frame", nil, parent)
    row.label = Text(row, 12, COLOR.muted)
    row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.value = Text(row, 12, COLOR.text)
    row.value:SetPoint("LEFT", row, "LEFT", VALUE_X, 0)
    row.value:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    return row
end

local Wizard = {}
Wizard.__index = Wizard

function Wizard:Place(frame, height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -self.y)
    frame:SetPoint("TOPRIGHT", self.body, "TOPRIGHT", 0, -self.y)
    frame:SetHeight(height)
    frame:Show()
    self.y = self.y + height + 2
end

function Wizard:Heading(text)
    self.headingCount = self.headingCount + 1
    local heading = Take(self.headings, self.headingCount, NewHeading, self, self.body)
    heading.text:SetText(text)
    self:Place(heading, HEADING_HEIGHT)
end

function Wizard:Row(source, key, item, title, hint, on)
    self.rowCount = self.rowCount + 1
    local row = Take(self.rows, self.rowCount, NewRow, self, self.body)
    row.source, row.key, row.item = source, key, item
    row.title:SetText(title)
    row.hint:SetText(hint)
    row.switch:Set(on)
    self:Place(row, ROW_HEIGHT)
end

function Wizard:Summary(label, value)
    self.summaryCount = self.summaryCount + 1
    local row = Take(self.summaries, self.summaryCount, NewSummary, self, self.body)
    row.label:SetText(label)
    row.value:SetText(value)
    self:Place(row, SUMMARY_HEIGHT)
end

function Wizard:Toggle(row, value)
    local current = profile()
    if not current then return end
    if row.source == "zone" then
        SoundAlerter.Alerts:Write({ [row.key] = value })
    elseif row.source == "heard" then
        SoundAlerter.Alerts:Write(QuickStart.SetHeard(row.key, value))
    else
        writeItem(row.item, current, value)
    end
    self:Render()
end

function Wizard:Preset(key)
    local changes = profile() and QuickStart.ApplyPreset(key)
    if not changes then return end
    SoundAlerter.Alerts:Write(changes)
    self:Render()
end

function Wizard:Scope(value)
    if not profile() then return end
    SoundAlerter.Alerts:Write(QuickStart.SetScope(value))
    self:Render()
end

function Wizard:Move(delta)
    local target = self.index + delta
    if target > #self.steps then
        self:Finish()
        return
    end
    self.index = math.max(1, target)
    self:Render()
    FX.SlideIn(self.content, self.holder)
end

function Wizard:Finish()
    markDone()
    if self.mode == "window" then
        window.frame:Hide()
        return
    end
    SoundAlerter:Print("Quick Start: your choices are saved.")
    self.index = 1
    self:Render()
end

function Wizard:LayoutProgress()
    local width = self.root:GetWidth() - 2 * PAD
    local count = #self.steps
    if width <= 0 or count == 0 then return end
    local cell = (width + GAP) / count
    for index = 1, MAX_STEPS do
        local segment, label = self.segments[index], self.labels[index]
        if index <= count then
            local x = PAD + (index - 1) * cell
            segment:ClearAllPoints()
            segment:SetPoint("TOPLEFT", self.root, "TOPLEFT", x, -14)
            segment:SetSize(cell - GAP, SEGMENT_HEIGHT)
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", self.root, "TOPLEFT", x, -24)
            label:SetWidth(cell - GAP)
            segment:Show()
            label:Show()
        else
            segment:Hide()
            label:Hide()
        end
    end
end

function Wizard:DrawProgress()
    for index, step in ipairs(self.steps) do
        local current = index == self.index
        if current then
            Tint(self.segments[index], COLOR.accent, 1)
        elseif index < self.index then
            Tint(self.segments[index], COLOR.accent, 0.5)
        else
            Tint(self.segments[index], COLOR.line, 1)
        end
        Tint(self.labels[index], current and COLOR.accent or COLOR.muted)
        self.labels[index]:SetText(step.label)
    end
end

function Wizard:DrawStyle(current)
    local active = QuickStart.ActivePreset(current)
    self:Place(self.cardRow, CARD_HEIGHT)
    for index, preset in ipairs(QuickStart.PRESETS) do
        local card = self.cardRow.cards[index]
        card.key = preset.key
        card.title:SetText(preset.label)
        card.hint:SetText(preset.hint)
        if active and active.key == preset.key then
            Tint(card.fill, COLOR.accent, 0.25)
        else
            Tint(card.fill, COLOR.card, 1)
        end
    end
    self.y = self.y + 6
    self:Heading("Where should it be active?")
    for _, zone in ipairs(QuickStart.ZONES) do
        self:Row("zone", zone.key, nil, zone.label, zone.hint, current[zone.key] and true or false)
    end
    self:Heading("Who triggers alerts?")
    local choice = self.choice
    choice.title:SetText("Alert source")
    choice.hint:SetText("Recommended: target and focus for Arena, all enemies for Battlegrounds")
    local scope = QuickStart.Scope(current)
    for index, option in ipairs(SCOPES) do choice.chips[index]:Set(scope == option[1]) end
    self:Place(choice, CHOICE_HEIGHT)
end

function Wizard:DrawHear(current)
    local row = self.volume
    row.title:SetText("Master volume")
    row.slider:Set(volume())
    self:Place(row, CHOICE_HEIGHT)
    for _, category in ipairs(QuickStart.CATEGORIES) do
        self:Row("heard", category.key, nil, category.label, category.hint, QuickStart.Heard(current, category.key))
    end
end

function Wizard:DrawItems(current, stepKey)
    for _, item in ipairs(QuickStart.Items(stepKey, current, environment)) do
        self:Row("item", item.key, item, item.label, item.hint, item.get(current))
    end
end

function Wizard:DrawDone(current)
    for _, pair in ipairs(QuickStart.SummaryRows(current, volume(), environment)) do
        self:Summary(pair[1], pair[2])
    end
end

function Wizard:Render()
    local current = profile()
    if not current then return end
    environment.supported = SA_Messaging.Supported()
    self.steps = QuickStart.ActiveSteps(current, environment)
    self.index = math.min(math.max(self.index, 1), #self.steps)
    local step = self.steps[self.index]
    local last = self.index == #self.steps
    self:LayoutProgress()
    self:DrawProgress()
    self.title:SetText(step.title)
    self.hint:SetText(step.hint)
    self.y, self.rowCount, self.headingCount, self.summaryCount = 0, 0, 0, 0
    self.cardRow:Hide()
    self.choice:Hide()
    self.volume:Hide()
    if step.key == "style" then
        self:DrawStyle(current)
    elseif step.key == "hear" then
        self:DrawHear(current)
    elseif step.key == "done" then
        self:DrawDone(current)
    else
        self:DrawItems(current, step.key)
    end
    HideFrom(self.rows, self.rowCount + 1)
    HideFrom(self.headings, self.headingCount + 1)
    HideFrom(self.summaries, self.summaryCount + 1)
    self.back.frame:SetShown(self.index > 1)
    self.skip:SetShown(self.mode == "window" and not last)
    self.next.label:SetText(last and "Done" or "Next")
end

function Wizard:Attach(parent, mode)
    local root = self.root
    root:SetParent(parent)
    root:ClearAllPoints()
    root:SetAllPoints(parent)
    root:Show()
    self.parent, self.mode, self.index = parent, mode, 1
    self:Render()
end

function Wizard:Detach()
    self.root:Hide()
    self.root:SetParent(UIParent)
    self.parent = nil
end

local function NewWizard()
    local self = setmetatable({ steps = {}, index = 1, y = 0, rows = {}, headings = {}, summaries = {}, segments = {}, labels = {} }, Wizard)
    local root = CreateFrame("Frame", nil, UIParent)
    root:Hide()
    self.root = root
    for index = 1, MAX_STEPS do
        self.segments[index] = Paint(root, COLOR.line)
        self.labels[index] = Text(root, 11, COLOR.muted)
    end
    root:SetScript("OnSizeChanged", function() self:LayoutProgress() end)
    self.title = Text(root, 17, GOLD)
    self.title:SetPoint("TOPLEFT", root, "TOPLEFT", PAD, -HEAD_Y)
    self.hint = Text(root, 12, COLOR.muted)
    self.hint:SetWordWrap(true)
    self.hint:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -4)
    self.hint:SetPoint("RIGHT", root, "RIGHT", -PAD, 0)
    self.holder = CreateFrame("Frame", nil, root)
    self.holder:SetPoint("TOPLEFT", root, "TOPLEFT", PAD, -BODY_Y)
    self.holder:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -PAD, FOOTER_HEIGHT)
    self.content = CreateFrame("Frame", nil, self.holder)
    self.content:SetAllPoints(self.holder)
    self.body = self.content
    self.cardRow = NewCardRow(self, self.body)
    self.choice = NewChoice(self, self.body)
    self.volume = NewVolume(self, self.body)
    self.next = Kit.MakeButton(root, "Next", function() self:Move(1) end)
    self.next.frame:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -PAD, 12)
    self.next.label:SetTextColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3])
    self.back = Kit.MakeButton(root, "Back", function() self:Move(-1) end)
    self.back.frame:SetPoint("RIGHT", self.next.frame, "LEFT", -8, 0)
    self.skip = CreateFrame("Button", nil, root)
    self.skip:SetSize(100, 22)
    self.skip:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", PAD, 12)
    local skipLabel = Text(self.skip, 12, COLOR.muted, "LEFT")
    skipLabel:SetPoint("LEFT", self.skip, "LEFT", 0, 0)
    skipLabel:SetText("Skip setup")
    self.skip:SetScript("OnClick", function() window.frame:Hide() end)
    return self
end

local function Get()
    if not wizard then wizard = NewWizard() end
    return wizard
end

local function BuildWindow()
    local frame = CreateFrame("Frame", WINDOW_NAME, UIParent)
    frame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    Paint(frame, WINDOW_COLOR):SetAllPoints(frame)
    Outline(frame, COLOR.line)
    local title = Text(frame, 14, GOLD)
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -9)
    title:SetText("Welcome to SoundAlerter")
    local line = Paint(frame, COLOR.line, 1, "BORDER")
    line:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -TITLE_HEIGHT)
    line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -TITLE_HEIGHT)
    line:SetHeight(1)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(TITLE_HEIGHT, TITLE_HEIGHT)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    local cross = Text(close, 14, COLOR.muted, "CENTER")
    cross:SetPoint("CENTER", close, "CENTER", 0, 0)
    cross:SetText("x")
    close:SetScript("OnClick", function() frame:Hide() end)
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -TITLE_HEIGHT - 1)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame:SetScript("OnHide", function()
        markDone()
        if wizard and wizard.parent == content then wizard:Detach() end
    end)
    tinsert(UISpecialFrames, WINDOW_NAME)
    return { frame = frame, content = content }
end

local function OpenWindow()
    if not profile() then return end
    window = window or BuildWindow()
    Get():Attach(window.content, "window")
    window.frame:Show()
end

function SoundAlerter:ShowQuickStartSetup()
    OpenWindow()
end

function SoundAlerter:ShowSightingsNotice()
    local global = self.db1 and self.db1.global
    if global then global.sightingsNoticeDone, global.statsNoticeDone = true, true end
    self:Print(QuickStart.SIGHTINGS_NOTICE)
end

function SoundAlerter:ShowStatsNotice()
    local global = self.db1 and self.db1.global
    if global then global.statsNoticeDone = true end
    self:Print(QuickStart.STATS_NOTICE)
end

local pill

local function ClearPill(frame)
    frame:Hide()
    frame:UnregisterAllEvents()
    for _, region in ipairs(frame.scripted) do
        if region:HasScript("OnClick") then region:SetScript("OnClick", nil) end
        region:SetScript("OnEnter", nil)
        region:SetScript("OnLeave", nil)
    end
    frame:SetScript("OnEvent", nil)
end

local function DropPill(kind)
    if pill and pill.kind == kind then
        ClearPill(pill)
        pill = nil
    end
end

function SoundAlerter:AnswerSpotConsent(keep)
    local global, current = self.db1 and self.db1.global, profile()
    if not global or not current or not QuickStart.AnswerSpot(global) then return false end
    if not keep then self.Core:SetSetting("globalSightings", false) end
    DropPill("spot")
    self:UpdateGlobalSight()
    if not keep then self:Print(QuickStart.CONSENT_OFF) end
    return true
end

function SoundAlerter:AnswerSightingsConsent(keep)
    local global, current = self.db1 and self.db1.global, profile()
    if not global or not current or not QuickStart.AnswerSightings(global) then return false end
    if not keep then self.Core:SetSetting("globalSightings", false) end
    DropPill("sightings")
    self:UpdateGlobalSight()
    if not keep then self:Print(QuickStart.CONSENT_OFF) end
    return true
end

local function SetPillOpen(frame, open)
    if frame.open == open then return end
    frame.open = open
    frame:SetSize(open and PILL_OPEN_WIDTH or PILL_WIDTH, open and PILL_OPEN_HEIGHT or PILL_HEIGHT)
    if open then
        frame.body:Show()
        FX.Appear(frame.body)
    else
        frame.body:Hide()
    end
end

local function PillLeave()
    local frame = pill
    if frame and not frame.pinned and not frame:IsMouseOver() then SetPillOpen(frame, false) end
end

local function PillEnter()
    if pill then SetPillOpen(pill, true) end
end

local function BuildPill(spec)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame.kind = spec.kind
    frame:SetSize(PILL_WIDTH, PILL_HEIGHT)
    frame:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -22)
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:Hide()
    Paint(frame, PILL_FILL, 0.95):SetAllPoints(frame)
    Outline(frame, PILL_EDGE)
    local head = CreateFrame("Button", nil, frame)
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    head:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PILL_HEIGHT, 0)
    head:SetHeight(PILL_HEIGHT)
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", head, "LEFT", 6, 0)
    icon:SetTexture(PILL_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = Text(head, 12, GOLD)
    title:SetPoint("LEFT", icon, "RIGHT", 7, 0)
    title:SetText(spec.title)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(PILL_HEIGHT, PILL_HEIGHT)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    local cross = Text(close, 13, COLOR.muted, "CENTER")
    cross:SetPoint("CENTER", close, "CENTER", 0, 0)
    cross:SetText("x")
    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -PILL_HEIGHT)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    body:Hide()
    local text = Text(body, 11, COLOR.text)
    text:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    text:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    if text.SetWordWrap then text:SetWordWrap(true) end
    text:SetJustifyV("TOP")
    text:SetText(spec.text)
    local keep = Kit.MakeButton(body, spec.keep, function() spec.answer(true) end)
    keep.frame:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
    keep.label:SetTextColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3])
    local off = Kit.MakeButton(body, spec.off, function() spec.answer(false) end)
    off.frame:SetPoint("RIGHT", keep.frame, "LEFT", -6, 0)
    frame.body, frame.open, frame.pinned = body, false, false
    frame.scripted = { frame, head, close, keep.frame, off.frame }
    frame:SetScript("OnEnter", PillEnter)
    frame:SetScript("OnLeave", PillLeave)
    head:SetScript("OnEnter", PillEnter)
    head:SetScript("OnLeave", PillLeave)
    head:SetScript("OnClick", function()
        frame.pinned = not frame.pinned
        SetPillOpen(frame, frame.pinned or frame:IsMouseOver())
    end)
    close:SetScript("OnEnter", PillEnter)
    close:SetScript("OnLeave", PillLeave)
    close:SetScript("OnClick", function() spec.answer(spec.closeKeeps) end)
    keep.frame:HookScript("OnLeave", PillLeave)
    off.frame:HookScript("OnLeave", PillLeave)
    return frame
end

local function RevealPill(frame)
    frame:Show()
    FX.Appear(frame)
end

local SIGHTINGS_PILL = {
    kind = "sightings", title = QuickStart.CONSENT_TITLE, text = QuickStart.CONSENT_TEXT, keep = "Keep", off = "Turn off", closeKeeps = true,
    answer = function(keep) SoundAlerter:AnswerSightingsConsent(keep) end,
}

local SPOT_PILL = {
    kind = "spot", title = QuickStart.SPOT_TITLE, text = QuickStart.SPOT_TEXT, keep = "Keep", off = "Turn off", closeKeeps = true,
    answer = function(keep) SoundAlerter:AnswerSpotConsent(keep) end,
}

local VIEW_PILL = {
    kind = "view", title = QuickStart.VIEW_TITLE, text = QuickStart.VIEW_TEXT, keep = "Use it", off = "Not now", closeKeeps = false,
    answer = function(use) SoundAlerter:SetCooldownViewUse(use) end,
}

local function OpenPill(spec)
    pill = BuildPill(spec)
    if not InCombatLockdown() then
        RevealPill(pill)
        return
    end
    pill:RegisterEvent("PLAYER_REGEN_ENABLED")
    pill:SetScript("OnEvent", function(frame)
        frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
        frame:SetScript("OnEvent", nil)
        RevealPill(frame)
    end)
end

function SoundAlerter:ShowSightingsConsent()
    local global = self.db1 and self.db1.global
    if pill or not QuickStart.SightingsHeld(global) then return end
    OpenPill(SIGHTINGS_PILL)
end

function SoundAlerter:ShowSpotConsent()
    local global = self.db1 and self.db1.global
    if pill or not global or global.sightingsSpot ~= "pending" then return end
    OpenPill(SPOT_PILL)
end

function SoundAlerter:SetCooldownViewUse(use)
    local View = SA_CooldownView
    if not View then return end
    View.SetUse(use)
    DropPill("view")
    self:Print(use and QuickStart.VIEW_ON or QuickStart.VIEW_OFF)
end

function SoundAlerter:ShowCooldownViewConsent()
    local View = SA_CooldownView
    if pill or not View or View.Use() ~= nil then return end
    OpenPill(VIEW_PILL)
end

local function WantsCooldownView(addon)
    local View = SA_CooldownView
    if not View or View.Use() ~= nil or not View.Available() then return false end
    local current = profile() or {}
    if current.procVoices then return true end
    local tracker = addon.SpellTracker and addon.SpellTracker:GetSettings()
    for _, icon in ipairs(tracker and tracker.icons or {}) do
        if icon.enabled and icon.unit == "target" then return true end
    end
    return false
end

function SoundAlerter:CheckQuickStartSetup()
    local global = self.db1 and self.db1.global
    if not global then return end
    if QuickStart.NeedsSetup(global) then self:ScheduleTimer("ShowQuickStartSetup", FIRST_RUN_DELAY) end
    local current, supported = profile() or {}, SA_Messaging.Supported()
    local consent = QuickStart.SightingsConsentDue(global, current, supported)
    if consent == "ask" then
        self:ScheduleTimer("ShowSightingsConsent", FIRST_RUN_DELAY)
    elseif consent == "keep" then
        self:UpdateGlobalSight()
    end
    local spot = consent == nil and QuickStart.SightingsSpotDue(global, current, supported) or nil
    if spot == "ask" then
        self:ScheduleTimer("ShowSpotConsent", FIRST_RUN_DELAY)
    elseif spot == "keep" then
        self:UpdateGlobalSight()
    end
    if consent ~= "ask" and spot ~= "ask" and WantsCooldownView(self) then
        self:ScheduleTimer("ShowCooldownViewConsent", FIRST_RUN_DELAY)
    end
    local notice = QuickStart.SightingsNoticeDue(global, current, supported)
    if notice == "tell" then
        self:ScheduleTimer("ShowSightingsNotice", FIRST_RUN_DELAY)
        return
    elseif notice == "skip" then
        global.sightingsNoticeDone = true
    end
    local stats = QuickStart.StatsNoticeDue(global, current, supported)
    if stats == "tell" then
        self:ScheduleTimer("ShowStatsNotice", FIRST_RUN_DELAY)
    elseif stats == "skip" then
        global.statsNoticeDone = true
    end
end

local WidgetMethods = {}

function WidgetMethods:OnAcquire()
    self.frame:SetHeight(Kit.PAGE_HEIGHT)
    self.frame:Show()
end

function WidgetMethods:OnRelease()
    if wizard and wizard.parent == self.frame then wizard:Detach() end
    self.page = nil
end

function WidgetMethods:SetText() end
function WidgetMethods:SetFontObject() end

function WidgetMethods:SetCustomData()
    if window and window.frame:IsShown() then window.frame:Hide() end
    local active = Get()
    self.page = active
    active:Attach(self.frame, "page")
    FX.SlideIn(active.root, self.frame)
    Kit.FitWidget(self)
end

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetHeight(Kit.PAGE_HEIGHT)
    local widget = { type = WIDGET, frame = frame }
    frame.obj = widget
    for name, method in pairs(WidgetMethods) do widget[name] = method end
    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(WIDGET, Constructor, 1)

SoundAlerter.QuickStartWizard = { Widget = WIDGET, Get = Get }
