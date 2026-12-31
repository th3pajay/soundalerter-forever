local SoundAlerter = SoundAlerter
local FX = SA_MenuFX
local Meter = SoundAlerter.DamageMeterKit
local COLOR, Paint, flat, tint, ink, refont = Meter.COLOR, Meter.Paint, Meter.Flat, Meter.Tint, Meter.Ink, Meter.Refont

local Frame = {}

Frame.NAME = "SoundAlerterDebrief"
Frame.WIDTH, Frame.PAD, Frame.HEAD, Frame.FOOT, Frame.GAP, Frame.LABEL = 480, 12, 30, 30, 14, 18
Frame.INNER = Frame.WIDTH - 2 * Frame.PAD
Frame.TEXT_SCALE = 1.18
Frame.TITLE_FONT = "Fonts\\MORPHEUS.TTF"
Frame.ACCENT = { 1, 0.49, 0.039 }
Frame.INK = Meter.INK
Frame.DIAMOND, Frame.BAR, Frame.ROW, Frame.TAB_H, Frame.TAB_GAP = 6, 3, 24, 20, 3
Frame.UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local GROW_TIME, GROW_FROM = 0.45, 0.001
local EDGE_ALPHA, TOP_LINE = 0.22, 94
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local views, shell = {}, nil

local function crisp(owner, parent, units, color, justify, font)
    return Meter.OwnText(owner, parent, units * Frame.TEXT_SCALE, color, justify, font)
end

local function diamond(parent)
    return Meter.Diamond(parent, Frame.DIAMOND)
end

local function grow(owner, texture, origin)
    local group = texture:CreateAnimationGroup()
    local scale = group:CreateAnimation("Scale")
    scale:SetDuration(GROW_TIME)
    scale:SetScaleFrom(GROW_FROM, 1)
    scale:SetScaleTo(1, 1)
    scale:SetOrigin(origin, 0, 0)
    if scale.SetSmoothing then scale:SetSmoothing("OUT") end
    group.bar = texture
    owner.grows[#owner.grows + 1] = group
    return group
end

local function sectionLabel(owner, section)
    section.label = crisp(owner, section, 10, COLOR.muted)
    section.label:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
end

local function track(parent, width, height)
    local back = Paint(parent, COLOR.line, "ARTWORK")
    back:SetSize(width, height or Frame.BAR)
    return back
end

local function meterRow(owner, parent, width, iconSize)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, Frame.ROW)
    local x = 0
    if iconSize then
        row.ring = Paint(row, COLOR.black, "ARTWORK")
        row.ring:SetSize(iconSize + 2, iconSize + 2)
        row.ring:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.icon = row:CreateTexture(nil, "OVERLAY")
        row.icon:SetSize(iconSize, iconSize)
        row.icon:SetPoint("CENTER", row.ring, "CENTER", 0, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        x = iconSize + 8
    end
    row.barW = width - x
    row.value = crisp(owner, row, 10.5, COLOR.white, "RIGHT")
    row.value:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -2)
    row.name = crisp(owner, row, 10.5, COLOR.text)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", x, -2)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
    row.track = track(row, row.barW)
    row.track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x, 3)
    row.bar = flat(row, "OVERLAY")
    row.bar:SetHeight(Frame.BAR)
    row.bar:SetPoint("LEFT", row.track, "LEFT", 0, 0)
    tint(row.bar, Frame.ACCENT, 1)
    grow(owner, row.bar, "LEFT")
    return row
end

local function setBar(row, share)
    row.bar:SetWidth(math.max(1, share * row.barW))
end

local function lit(button, on)
    button.on = on
    tint(button.back, on and Frame.ACCENT or COLOR.row, on and 1 or nil)
    ink(button.label, on and Frame.INK or COLOR.muted)
end

local function buttonEnter(button)
    if not button.on then ink(button.label, COLOR.white) end
end

local function buttonLeave(button)
    lit(button, button.on)
end

local function newButton(owner, parent, width, height, units, text, click)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.back = Paint(button, COLOR.row)
    button.back:SetAllPoints(button)
    button.label = crisp(owner, button, units, COLOR.muted, "CENTER")
    button.label:SetAllPoints(button)
    button.label:SetText(text)
    button.on = false
    button:SetScript("OnEnter", buttonEnter)
    button:SetScript("OnLeave", buttonLeave)
    button:SetScript("OnClick", click)
    return button
end

local function when(at)
    return type(at) == "number" and date and date("%b %d, %H:%M", at) or ""
end

local function classColor(class)
    local colors = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if colors then return colors.r, colors.g, colors.b end
    return COLOR.text[1], COLOR.text[2], COLOR.text[3]
end

local function setClassIcon(texture, class)
    if texture.class == class then return end
    texture.class = class
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        texture:SetTexture(CLASS_ICONS)
        texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    else
        texture:SetTexture(Frame.UNKNOWN_ICON)
        texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
end

local function spellIcon(spellID)
    if type(spellID) ~= "number" or not (C_Spell and C_Spell.GetSpellTexture) then return Frame.UNKNOWN_ICON end
    local ok, icon = pcall(C_Spell.GetSpellTexture, spellID)
    return ok and icon or Frame.UNKNOWN_ICON
end

local function ordinal(n)
    local tens = n % 100
    if tens >= 11 and tens <= 13 then return n .. "th" end
    local last = n % 10
    return n .. (last == 1 and "st" or last == 2 and "nd" or last == 3 and "rd" or "th")
end

local function place(content, section, y, height)
    section:ClearAllPoints()
    section:SetPoint("TOPLEFT", content, "TOPLEFT", Frame.PAD, -y)
    section:SetSize(Frame.INNER, height)
    section:Show()
    return y + height + Frame.GAP
end

local function footRule(content)
    local rule = Paint(content, COLOR.line, "BORDER")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 1, Frame.FOOT)
    rule:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -1, Frame.FOOT)
    return rule
end

Frame.Kit = {
    crisp = crisp, flat = flat, tint = tint, ink = ink, diamond = diamond, grow = grow, sectionLabel = sectionLabel,
    track = track, meterRow = meterRow, setBar = setBar, button = newButton, lit = lit, when = when,
    classColor = classColor, setClassIcon = setClassIcon, spellIcon = spellIcon,
    refont = refont, ordinal = ordinal, place = place, footRule = footRule,
}

local function charStore()
    local db = SoundAlerter.db1
    local char = db and db.char
    if not char then return nil end
    char.bgDebrief = char.bgDebrief or {}
    return char.bgDebrief
end

local function startDrag(head)
    head.owner:StartMoving()
end

local function stopDrag(head)
    local frame = head.owner
    frame:StopMovingOrSizing()
    local x, y = SoundAlerter.BarUtils:Offset(frame)
    local store = charStore()
    if store and x then store.PositionX, store.PositionY = x, y end
end

local function hideFrame(button)
    button.owner:Hide()
end

local function settle(frame)
    for _, content in pairs(frame.contents) do
        local grows = content.grows
        for index = 1, #grows do grows[index]:Stop() end
    end
    if FX and FX.StopAppear then FX.StopAppear(frame) end
end

local function buildChrome(frame)
    local accent = Frame.ACCENT
    accent[1], accent[2], accent[3] = Meter.PlayerColor()
    Paint(frame, COLOR.window):SetAllPoints(frame)
    frame.edges = Meter.Edges(frame)
    for index = 1, #frame.edges do tint(frame.edges[index], accent, EDGE_ALPHA) end
end

local function buildShell()
    local frame = CreateFrame("Frame", Frame.NAME, UIParent)
    frame:SetSize(Frame.WIDTH, 300)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame.texts, frame.contents, frame.kind = {}, {}, false
    frame.ppu = SoundAlerter.BarUtils:PixelsPerUnit(UIParent)
    buildChrome(frame)

    local head = CreateFrame("Frame", nil, frame)
    head.owner = frame
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    head:SetHeight(Frame.HEAD - 1)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", startDrag)
    head:SetScript("OnDragStop", stopDrag)
    frame.head = head
    Paint(head, { 1, 1, 1, 0.025 }):SetAllPoints(head)
    local under = Paint(head, COLOR.line, "BORDER")
    under:SetHeight(1)
    under:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
    under:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
    local top = Paint(head, COLOR.accent, "OVERLAY")
    top:SetSize(TOP_LINE, 2)
    top:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
    Meter.Shade(top, Frame.ACCENT[1], Frame.ACCENT[2], Frame.ACCENT[3], 1, 0)
    frame.topLine = top
    frame.title = crisp(frame, head, 11, COLOR.white)
    frame.title:SetPoint("LEFT", head, "LEFT", Frame.PAD - 1, 0)
    frame.map = crisp(frame, head, 10, COLOR.muted)
    frame.map:SetPoint("LEFT", frame.title, "RIGHT", 8, 0)
    local close = newButton(frame, head, 20, 18, 12, "x", hideFrame)
    close.owner = frame
    close:SetPoint("RIGHT", head, "RIGHT", -4, 0)
    frame.close = close

    local store = charStore()
    if store and store.PositionX then
        SoundAlerter.BarUtils:Place(frame, store.PositionX, store.PositionY or 0)
    else
        frame:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -14, 0)
    end
    frame:SetScript("OnHide", settle)
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, Frame.NAME) end
    return frame
end

local function contentFor(kind)
    local content = shell.contents[kind]
    if content then return content end
    content = CreateFrame("Frame", nil, shell)
    content:SetAllPoints(shell)
    content.texts, content.grows, content.record, content.kind = {}, {}, false, kind
    content.ppu = shell.ppu
    content.shell = shell
    views[kind].Build(content, Frame.Kit)
    content:Hide()
    shell.contents[kind] = content
    return content
end

local function fill(content, record)
    local view = views[content.kind]
    local stamp = view.Stamp and view.Stamp(record) or true
    if content.record == record and content.stamp == stamp then return end
    content.record, content.stamp = record, stamp
    local height, meta = view.Fill(content, record)
    shell:SetHeight(height)
    shell.map:SetText(meta or "")
end

local function playGrow(content)
    local grows = content.grows
    for index = 1, #grows do
        local group = grows[index]
        if group.bar:IsVisible() then
            group:Stop()
            group:Play()
        end
    end
end

function Frame.Register(kind, view)
    views[kind] = view
end

function Frame.Open(kind, record, toggle)
    local view = views[kind]
    if not (view and record) then return false end
    shell = shell or buildShell()
    local content = contentFor(kind)
    if toggle and shell:IsShown() and shell.kind == kind and content.record == record then
        shell:Hide()
        return false
    end
    for other, box in pairs(shell.contents) do
        if other ~= kind then box:Hide() end
    end
    local ppu = SoundAlerter.BarUtils:PixelsPerUnit(UIParent)
    refont(shell, ppu)
    refont(content, ppu)
    if shell.kind ~= kind then
        shell.kind = kind
        shell.title:SetText(view.title)
        shell.map:SetText("")
        content.record = false
    end
    fill(content, record)
    content:Show()
    shell:Show()
    if FX and FX.Appear and FX.Appear(shell) then playGrow(content) end
    return true
end

function Frame.Refill(kind, record)
    if not (shell and shell:IsShown() and shell.kind == kind) then return false end
    fill(shell.contents[kind], record)
    return true
end

function Frame.Hide(kind)
    if shell and (not kind or shell.kind == kind) then shell:Hide() end
end

function Frame.Shown()
    if not (shell and shell:IsShown()) then return nil end
    local content = shell.contents[shell.kind]
    return shell.kind, content and content.record
end

function Frame.Get()
    return shell
end

SoundAlerter.DebriefFrame = Frame
