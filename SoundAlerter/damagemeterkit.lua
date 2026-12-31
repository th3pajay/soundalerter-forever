local SoundAlerter = SoundAlerter
local Plain = SA_COMPAT.Plain
local BarUtils = SoundAlerter.BarUtils

local Kit = {}

Kit.FLAT = "Interface\\Buttons\\WHITE8X8"
Kit.CIRCLE = "Interface\\AddOns\\SoundAlerter\\Textures\\circle"
Kit.COUNT = 0.6
Kit.CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
Kit.GLOW = "Interface\\AddOns\\SoundAlerter\\Textures\\cp_glow"
Kit.ROW_H, Kit.ROW_GAP = 18, 2
Kit.ICON, Kit.BAR_H = 14, 3
Kit.TIPS = {}
Kit.KIND_COLOR = {
    world = { 0.851, 0.467, 0.086 },
    pvp = { 0.224, 0.529, 0.898 },
    run = { 0.239, 0.863, 0.592 },
}
Kit.KIND_LABEL = { world = "World", pvp = "World PvP" }

local COLOR = {
    window = { 0.039, 0.047, 0.063, 0.97 },
    line = { 1, 1, 1, 0.07 },
    row = { 1, 1, 1, 0.045 },
    hover = { 1, 1, 1, 0.05 },
    black = { 0, 0, 0, 1 },
    gold = { 1, 0.82, 0 },
    bad = { 0.91, 0.4, 0.49 },
    text = { 0.906, 0.918, 0.941 },
    white = { 1, 1, 1 },
    muted = { 0.588, 0.627, 0.698 },
    dim = { 0.478, 0.518, 0.588 },
    accent = { 1, 0.49, 0.039, 1 },
    good = { 0.239, 0.863, 0.592 },
    dmg = { 0.851, 0.467, 0.086 },
    taken = { 0.835, 0.318, 0.506 },
    heal = { 0.098, 0.62, 0.439 },
}
Kit.COLOR = COLOR
Kit.INK = { 0.1, 0.07, 0.02 }

local ACCENT = { 1, 0.49, 0.039 }
local ease = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut

function Kit.Flat(parent, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    texture:SetTexture(Kit.FLAT)
    return texture
end

function Kit.Tint(region, color, alpha)
    region:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

function Kit.Ink(text, color)
    text:SetTextColor(color[1], color[2], color[3])
end

local function Paint(parent, color, layer)
    local texture = Kit.Flat(parent, layer or "BACKGROUND")
    Kit.Tint(texture, color)
    return texture
end
Kit.Paint = Paint

function Kit.Diamond(parent, size)
    local mark = Paint(parent, COLOR.gold, "OVERLAY")
    mark:SetSize(size, size)
    if mark.SetRotation then mark:SetRotation(math.pi / 4) end
    return mark
end

local function Short(value)
    if AbbreviateNumbers then return AbbreviateNumbers(value) end
    if type(value) ~= "number" then return "" end
    return string.format("%d", value)
end

Kit.Short = Short

local function Rate(value)
    if C_StringUtil and C_StringUtil.RoundToNearestString then return C_StringUtil.RoundToNearestString(value) end
    return Short(value)
end
Kit.Rate = Rate

function Kit.Counter(frame, duration)
    local group = frame:CreateAnimationGroup()
    local step = group:CreateAnimation("Animation")
    step:SetDuration(duration or Kit.COUNT)
    local counter = { group = group, step = step, n = 0, items = {} }
    group:SetScript("OnUpdate", function() Kit.CountTick(counter, step:GetProgress() or 1) end)
    group:SetScript("OnFinished", function() Kit.CountTick(counter, 1) counter.n = 0 end)
    return counter
end

function Kit.CountAdd(counter, text, value, format)
    local n = counter.n + 1
    counter.n = n
    local item = counter.items[n]
    if not item then
        item = {}
        counter.items[n] = item
    end
    item[1], item[2], item[3] = text, value, format
end

function Kit.CountTick(counter, progress)
    local eased = 1 - (1 - progress) ^ 3
    local items = counter.items
    for i = 1, counter.n do
        local item = items[i]
        item[1]:SetText(item[3](item[2] * eased))
    end
end

function Kit.CountPlay(counter)
    if counter.n == 0 then return false end
    counter.group:Stop()
    Kit.CountTick(counter, 0)
    counter.group:Play()
    return true
end

function Kit.CountStop(counter)
    if counter.n == 0 then return end
    counter.group:Stop()
    Kit.CountTick(counter, 1)
    counter.n = 0
end

function Kit.PlayerColor()
    local _, class = UnitClass("player")
    class = Plain(class)
    local colors = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if colors then return colors.r, colors.g, colors.b end
    return ACCENT[1], ACCENT[2], ACCENT[3]
end

function Kit.Edges(frame)
    local edges = { Paint(frame, COLOR.line, "BORDER"), Paint(frame, COLOR.line, "BORDER"), Paint(frame, COLOR.line, "BORDER"), Paint(frame, COLOR.line, "BORDER") }
    edges[1]:SetPoint("TOPLEFT") edges[1]:SetPoint("TOPRIGHT") edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT") edges[2]:SetPoint("BOTTOMRIGHT") edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT") edges[3]:SetPoint("BOTTOMLEFT") edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT") edges[4]:SetPoint("BOTTOMRIGHT") edges[4]:SetWidth(1)
    return edges
end

local function Shade(texture, r, g, b, fromAlpha, toAlpha)
    if texture.SetGradient and CreateColor then
        texture:SetVertexColor(1, 1, 1, 1)
        texture:SetGradient("HORIZONTAL", CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha))
    else
        texture:SetVertexColor(r, g, b, (fromAlpha + toAlpha) / 2)
    end
end
Kit.Shade = Shade

local function Glow(parent, width, height, point, layer)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetTexture(Kit.GLOW)
    texture:SetSize(width, height)
    texture:SetPoint("CENTER", parent, point, 0, 0)
    texture:SetBlendMode("ADD")
    return texture
end
Kit.Glow = Glow

local function Num(value)
    value = math.floor(value + 0.5)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(value) end
    return string.format("%d", value)
end
Kit.Num = Num

local function Live(value)
    if AbbreviateNumbers then return AbbreviateNumbers(value) end
    return ""
end
Kit.Live = Live

local function Percent(value)
    return string.format("%d%%", math.floor(value * 100 + 0.5))
end
Kit.Percent = Percent

local shared = { texts = {} }

local function Sharpen(owner, text)
    BarUtils:CrispFont(text, text.crispUnits, owner.ppu, text.crispFont)
end

local function Register(owner, text, units, font)
    text.crispUnits, text.crispFont = units, font
    owner.texts[#owner.texts + 1] = text
    if owner.ppu then Sharpen(owner, text) end
    return text
end

function Kit.Refont(owner, ppu)
    if owner.ppu == ppu then return 0 end
    owner.ppu = ppu
    local texts = owner.texts
    for i = 1, #texts do Sharpen(owner, texts[i]) end
    return #texts
end

function Kit.Crisp(ppu)
    return Kit.Refont(shared, ppu)
end

function Kit.OwnText(owner, parent, units, color, justify, font)
    local text = parent:CreateFontString(nil, "OVERLAY")
    Register(owner, text, units, font)
    text:SetShadowColor(0, 0, 0, 0.95)
    text:SetTextColor(color[1], color[2], color[3])
    text:SetJustifyH(justify or "LEFT")
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

function Kit.Text(parent, units, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    color = color or COLOR.text
    text:SetTextColor(color[1], color[2], color[3])
    if justify then text:SetJustifyH(justify) end
    text:SetWordWrap(false)
    return Register(shared, text, units)
end

local function Bar(row, x, height, y)
    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetStatusBarTexture(Kit.FLAT)
    bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x, y)
    bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, y)
    bar:SetHeight(height)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    return bar
end

function Kit.BarColor(row, r, g, b)
    if row.barR == r and row.barG == g and row.barB == b then return end
    row.barR, row.barG, row.barB = r, g, b
    row.bar:SetStatusBarColor(r, g, b, 1)
    row.halo:SetStatusBarColor(r, g, b, 0.16)
end

function Kit.Row(parent, width, color, kind)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, Kit.ROW_H)
    row.kind = kind
    local x = 0
    if kind ~= "target" then
        row.iconBack = Paint(row, COLOR.black, "ARTWORK")
        row.iconBack:SetSize(Kit.ICON + 2, Kit.ICON + 2)
        row.iconBack:SetPoint("LEFT", row, "LEFT", 0, 1)
        row.icon = row:CreateTexture(nil, "OVERLAY")
        row.icon:SetSize(Kit.ICON, Kit.ICON)
        row.icon:SetPoint("CENTER", row.iconBack, "CENTER", 0, 0)
        row.iconBack:Hide()
        row.icon:Hide()
        x = Kit.ICON + 6
    end
    row.hl = Paint(row, COLOR.hover)
    row.hl:SetAllPoints()
    row.hl:Hide()
    local track = Paint(row, COLOR.row, "BORDER")
    track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x, 1)
    track:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
    track:SetHeight(Kit.BAR_H)
    row.halo = Bar(row, x, Kit.BAR_H + 2, 0)
    row.bar = Bar(row, x, Kit.BAR_H, 1)
    Kit.BarColor(row, color[1], color[2], color[3])
    row.name = Kit.Text(row, 11, COLOR.white, "LEFT")
    row.name:SetPoint("LEFT", row, "LEFT", x, 2)
    row.share = Kit.Text(row, 10, COLOR.muted, "RIGHT")
    row.share:SetPoint("RIGHT", row, "RIGHT", 0, 2)
    row.value = Kit.Text(row, 11, COLOR.white, "RIGHT")
    row.value:SetPoint("RIGHT", row.share, "LEFT", -6, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
    row:EnableMouse(true)
    row:SetScript("OnEnter", Kit.RowEnter)
    row:SetScript("OnLeave", Kit.RowLeave)
    row:Hide()
    return row
end

local function FillBar(bar, maxValue, value, sweep)
    bar:SetMinMaxValues(0, maxValue)
    if sweep then bar:SetValue(0) end
    if ease then bar:SetValue(value, ease) else bar:SetValue(value) end
end

Kit.FillBar = FillBar

local function Fill(row, maxValue, value, sweep)
    FillBar(row.bar, maxValue, value, sweep)
    FillBar(row.halo, maxValue, value, sweep)
end
Kit.Fill = Fill

function Kit.SetIcon(row, texture, coords)
    if not row.icon then return end
    if texture then
        row.icon:SetTexture(texture)
        if coords then
            row.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        else
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    row.icon:SetShown(texture ~= nil)
    row.iconBack:SetShown(texture ~= nil)
end

function Kit.SetClassIcon(row, class)
    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    Kit.SetIcon(row, coords and Kit.CLASS_ICONS or nil, coords)
end

function Kit.LiveIcon(row, spellID)
    if not row.icon then return end
    local shown = false
    if not Kit.iconRefused and C_Spell and C_Spell.GetSpellTexture then
        local ok, texture = pcall(C_Spell.GetSpellTexture, spellID)
        shown = ok and pcall(row.icon.SetTexture, row.icon, texture)
        if not shown then Kit.iconRefused = true end
    end
    if shown then row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    row.icon:SetShown(shown)
    row.iconBack:SetShown(shown)
end

function Kit.RowEnter(row)
    row.hl:Show()
    if not GameTooltip then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if not row.item then
        GameTooltip:AddLine("Details show after the fight", 0.6, 0.65, 0.72)
    else
        Kit.TIPS[row.kind](row, row.item)
    end
    GameTooltip:Show()
end

function Kit.RowLeave(row)
    row.hl:Hide()
    if GameTooltip then GameTooltip:Hide() end
end

function Kit.Rows(parent, count, width, color, x, y, kind)
    local rows = {}
    for i = 1, count do
        local row = Kit.Row(parent, width, color, kind)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - (i - 1) * (Kit.ROW_H + Kit.ROW_GAP))
        rows[i] = row
    end
    return rows
end

function Kit.Label(parent, x, y, width, left, right)
    local a = Kit.Text(parent, 10, COLOR.muted, "LEFT")
    a:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    a:SetText(left or "")
    local b = Kit.Text(parent, 10, COLOR.muted, "RIGHT")
    b:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, y)
    b:SetText(right or "")
    return a, b
end

local function ClassColor(class)
    local r, g, b = SA_EnemyRow.ClassRGB(class)
    if r then return r, g, b end
    return COLOR.dmg[1], COLOR.dmg[2], COLOR.dmg[3]
end
Kit.ClassColor = ClassColor

function Kit.KindText(kind, name)
    if kind == "run" then return name or "Dungeon" end
    return Kit.KIND_LABEL[kind] or "World"
end

SoundAlerter.DamageMeterKit = Kit
