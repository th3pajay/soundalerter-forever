local SoundAlerter = SoundAlerter
local FX = SA_MenuFX
local Kit = SoundAlerter.Page.Kit
local COLOR, Outline = Kit.COLOR, Kit.Outline

local Frame = {}

Frame.NAME = "SoundAlerterDebrief"
Frame.WIDTH, Frame.PAD, Frame.HEAD, Frame.FOOT, Frame.GAP, Frame.LABEL = 480, 12, 30, 30, 14, 18
Frame.INNER = Frame.WIDTH - 2 * Frame.PAD
Frame.TEXT_SCALE = 1.18
Frame.TITLE_FONT = "Fonts\\MORPHEUS.TTF"
Frame.DIM = { 0.42, 0.455, 0.525 }
Frame.GREY = { 0.6, 0.63, 0.7 }
Frame.CELL_FILL = { 0.106, 0.122, 0.153 }
Frame.UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local GROW_TIME, GROW_FROM = 0.45, 0.001
local SHADOWS = { { 3, 0.32 }, { 6, 0.18 }, { 10, 0.09 }, { 15, 0.04 } }
local SHADOW_DROP = 4
local BODY_TOP, BODY_BOTTOM = { 0.102, 0.122, 0.157 }, { 0.059, 0.071, 0.094 }
local HEAD_TOP, HEAD_BOTTOM = { 0.137, 0.165, 0.216 }, { 0.090, 0.110, 0.145 }
local EDGE_COLOR = { 0.227, 0.267, 0.337 }
local TRACK_FILL = { 0.075, 0.086, 0.11 }
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local views, shell = {}, nil

local function crisp(owner, parent, units, color, justify, font)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label.crispUnits, label.crispFont = units * Frame.TEXT_SCALE, font
    SoundAlerter.BarUtils:CrispFont(label, label.crispUnits, owner.ppu, font)
    label:SetShadowColor(0, 0, 0, 0.95)
    label:SetTextColor(color[1], color[2], color[3])
    label:SetJustifyH(justify or "LEFT")
    if label.SetWordWrap then label:SetWordWrap(false) end
    owner.texts[#owner.texts + 1] = label
    return label
end

local function refont(owner, ppu)
    if owner.ppu == ppu then return end
    owner.ppu = ppu
    local BarUtils = SoundAlerter.BarUtils
    local texts = owner.texts
    for index = 1, #texts do
        local label = texts[index]
        BarUtils:CrispFont(label, label.crispUnits, ppu, label.crispFont)
    end
end

local function flat(parent, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    texture:SetTexture(Kit.FLAT)
    return texture
end

local canShade = nil

local function shade(texture, orientation, low, high, alpha)
    if texture.shadeLow == low and texture.shadeHigh == high then return end
    texture.shadeLow, texture.shadeHigh = low, high
    if canShade == nil then canShade = texture.SetGradient ~= nil and CreateColor ~= nil end
    if not canShade then
        texture:SetVertexColor(high[1], high[2], high[3], alpha or 1)
        return
    end
    texture:SetVertexColor(1, 1, 1, 1)
    texture:SetGradient(orientation, CreateColor(low[1], low[2], low[3], alpha or 1), CreateColor(high[1], high[2], high[3], alpha or 1))
end

local barShades = {}

local function barShade(color)
    local entry = barShades[color]
    if not entry then
        entry = { { color[1] * 0.62, color[2] * 0.62, color[3] * 0.62 }, { math.min(1, color[1] * 1.25), math.min(1, color[2] * 1.25), math.min(1, color[3] * 1.25) } }
        barShades[color] = entry
    end
    return entry[1], entry[2]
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
    section.label = crisp(owner, section, 9.5, Frame.DIM)
    section.label:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
end

local function recessed(parent, width, height)
    local track = flat(parent, "ARTWORK")
    track:SetVertexColor(TRACK_FILL[1], TRACK_FILL[2], TRACK_FILL[3], 1)
    track:SetSize(width, height)
    local lip = flat(parent, "ARTWORK", 1)
    lip:SetVertexColor(0, 0, 0, 0.55)
    lip:SetHeight(1)
    lip:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
    lip:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0, 0)
    return track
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
    local rule = flat(content, "BORDER", 1)
    rule:SetVertexColor(1, 1, 1, 0.06)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 1, Frame.FOOT)
    rule:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -1, Frame.FOOT)
    return rule
end

Frame.Kit = {
    crisp = crisp, flat = flat, shade = shade, barShade = barShade, grow = grow, sectionLabel = sectionLabel,
    recessed = recessed, classColor = classColor, setClassIcon = setClassIcon, spellIcon = spellIcon,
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
    for index = 1, #SHADOWS do
        local spec = SHADOWS[index]
        local size = spec[1]
        local layer = flat(frame, "BACKGROUND", -8 + index - 1)
        layer:SetVertexColor(0, 0, 0, spec[2])
        layer:SetPoint("TOPLEFT", frame, "TOPLEFT", -size, size - SHADOW_DROP)
        layer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", size, -size - SHADOW_DROP)
    end
    local body = flat(frame, "BACKGROUND", 0)
    body:SetAllPoints(frame)
    shade(body, "VERTICAL", BODY_BOTTOM, BODY_TOP, 0.98)
    Outline(frame, EDGE_COLOR)
    local lit = flat(frame, "BORDER", 2)
    lit:SetVertexColor(1, 1, 1, 0.07)
    lit:SetHeight(1)
    lit:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    lit:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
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
    local band = flat(head, "ARTWORK")
    band:SetAllPoints(head)
    shade(band, "VERTICAL", HEAD_BOTTOM, HEAD_TOP)
    frame.title = crisp(frame, head, 10, COLOR.muted)
    frame.title:SetPoint("LEFT", head, "LEFT", Frame.PAD, 0)
    frame.map = crisp(frame, head, 11, Frame.DIM, "RIGHT")
    frame.map:SetPoint("RIGHT", head, "RIGHT", -28, 0)
    local close = CreateFrame("Button", nil, head)
    close.owner = frame
    close:SetSize(20, 20)
    close:SetPoint("RIGHT", head, "RIGHT", -4, 0)
    local cross = crisp(frame, close, 13, COLOR.muted, "CENTER")
    cross:SetAllPoints(close)
    cross:SetText("x")
    close:SetScript("OnClick", hideFrame)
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
