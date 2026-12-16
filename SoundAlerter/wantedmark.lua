SA_WantedMark = {}

local Mark = SA_WantedMark
local MEDIA = "Interface\\AddOns\\SoundAlerter\\Textures\\"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local CREST_SHARE = 0.625
local GOLD = { 1, 0.76, 0.29 }
local CHIP_COLOR = { hunted = { 1, 0.35, 0.28 }, first = GOLD, wanted = GOLD }

Mark.ICONS = MEDIA .. "gs_marks.blp"
Mark.FRAMES = MEDIA .. "gs_hunt.blp"
Mark.CELL = { wanted = 0, first = 1, hunted = 2, star = 3 }
Mark.PRIORITY = { hunted = 3, first = 2, wanted = 1 }
Mark.GROW, Mark.FRAME, Mark.NOTCH, Mark.FLOOR = 1.15, 1.6, 1.5, 0.75
Mark.EYE_X, Mark.EYE_Y = -0.18, 1.12
Mark.CHIP_BASE, Mark.CHIP_AT, Mark.CHIP_HEIGHT, Mark.CHIP_FONT = 20, 0.8, 11, 9

function Mark.Load(texture, path)
    texture:SetTexture(path, "CLAMP", "CLAMP", "TRILINEAR")
end

function Mark.Cut(texture, cell)
    local left = Mark.CELL[cell] / 4
    texture:SetTexCoord(left, left + 0.25, 0, 1)
end

function Mark.New(parent, size)
    local view = { frame = parent:CreateTexture(nil, "OVERLAY", nil, 2), crest = parent:CreateTexture(nil, "OVERLAY", nil, 3) }
    Mark.Load(view.frame, Mark.FRAMES)
    Mark.Load(view.crest, Mark.ICONS)
    view.crest:SetPoint("CENTER", view.frame, "CENTER", 0, 0)
    view.frame:Hide()
    view.crest:Hide()
    Mark.Resize(view, size)
    return view
end

function Mark.Resize(view, size)
    if view.size == size then return end
    view.size = size
    view.frame:SetSize(size, size)
    view.crest:SetSize(size * CREST_SHARE, size * CREST_SHARE)
end

function Mark.Set(view, kind, class, plain)
    local cell = kind and (plain and kind == "wanted" and "star" or kind) or false
    local map = SA_GlobalMap
    local crest = cell and cell ~= "star" and map and (map.CREST[class] or map.CELL.FALLBACK) or false
    if view.cell ~= cell then
        view.cell = cell
        if cell then Mark.Cut(view.frame, cell) end
        view.frame:SetShown(cell ~= false)
    end
    if view.crestCell == crest and view.class == class then return end
    view.crestCell, view.class = crest, class
    if crest then
        local coords = map.COORDS[crest]
        view.crest:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then view.crest:SetVertexColor(color.r, color.g, color.b, 1) else view.crest:SetVertexColor(0.6, 0.6, 0.6, 1) end
    end
    view.crest:SetShown(crest ~= false)
end

function Mark.Pulse(texture, scale, duration, fromAlpha)
    local pulse = texture:CreateAnimationGroup()
    pulse:SetLooping("REPEAT")
    local grow = pulse:CreateAnimation("Scale")
    if grow.SetScaleFrom then
        grow:SetScaleFrom(1, 1)
        grow:SetScaleTo(scale, scale)
    else
        grow:SetScale(scale, scale)
    end
    grow:SetDuration(duration)
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(fromAlpha)
    fade:SetToAlpha(0)
    fade:SetDuration(duration)
    return pulse
end

function Mark.Fit(mark, size)
    local side = size * Mark.FRAME
    if mark.frame then mark.frame:SetSize(side, side) end
    if mark.hunt then mark.hunt:SetSize(side, side) end
end

local function StyleFrame(mark, kind)
    mark.kind = kind
    if kind then
        if not mark.frame then
            mark.frame = mark:CreateTexture(nil, "ARTWORK", nil, 1)
            Mark.Load(mark.frame, Mark.FRAMES)
            mark.frame:SetPoint("CENTER", mark, "CENTER", 0, 0)
            Mark.Fit(mark, mark.size)
        end
        Mark.Cut(mark.frame, kind)
        mark.frame:Show()
    elseif mark.frame then
        mark.frame:Hide()
    end
    mark:SetFrameLevel(mark.layer:GetFrameLevel() + 1 + 2 * (Mark.PRIORITY[kind] or 0))
end

local function StyleHunt(mark, on)
    if on then
        if not mark.hunt then
            mark.hunt = mark:CreateTexture(nil, "ARTWORK", nil, 0)
            local coords = SA_GlobalMap.COORDS[SA_GlobalMap.CELL.PULSE]
            Mark.Load(mark.hunt, Mark.ICONS)
            mark.hunt:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            mark.hunt:SetBlendMode("ADD")
            mark.hunt:SetVertexColor(1, 0.23, 0.19, 1)
            mark.hunt:SetPoint("CENTER", mark, "CENTER", 0, 0)
            mark.huntPulse = Mark.Pulse(mark.hunt, 1.8, 1.6, 0.9)
            Mark.Fit(mark, mark.size)
        end
        if not mark.huntOn then
            mark.huntOn = true
            mark.hunt:Show()
        end
        if not mark.huntPulse:IsPlaying() then mark.huntPulse:Play() end
    elseif mark.huntOn then
        mark.huntOn = false
        mark.huntPulse:Stop()
        mark.hunt:Hide()
    end
end

local function NewChip(mark)
    local chip = CreateFrame("Frame", nil, mark)
    chip:SetHeight(Mark.CHIP_HEIGHT)
    chip:SetPoint("CENTER", mark, "CENTER", 0, -Mark.CHIP_BASE * Mark.CHIP_AT)
    chip.edge = chip:CreateTexture(nil, "BACKGROUND")
    chip.edge:SetTexture(FLAT)
    chip.edge:SetVertexColor(0.04, 0.035, 0.03, 1)
    chip.edge:SetAllPoints(chip)
    chip.fill = chip:CreateTexture(nil, "BORDER")
    chip.fill:SetTexture(FLAT)
    chip.fill:SetPoint("TOPLEFT", chip, "TOPLEFT", 1, -1)
    chip.fill:SetPoint("BOTTOMRIGHT", chip, "BOTTOMRIGHT", -1, 1)
    chip.text = chip:CreateFontString(nil, "OVERLAY")
    chip.text:SetPoint("CENTER", chip, "CENTER", 0, 0)
    mark.chip = chip
    return chip
end

local function StyleRank(mark, rank, kind)
    local chip = mark.chip
    if not rank then
        if chip and chip.rank then
            chip.rank = nil
            chip:Hide()
        end
        return
    end
    chip = chip or NewChip(mark)
    if chip.forSize ~= mark.size then
        chip.forSize = mark.size
        chip:SetScale(mark.size / Mark.CHIP_BASE)
        local BarUtils = SoundAlerter.BarUtils
        BarUtils:CrispFont(chip.text, Mark.CHIP_FONT, BarUtils:PixelsPerUnit(chip))
        chip.text:SetShadowOffset(0, 0)
        chip.text:SetTextColor(0.08, 0.05, 0.01)
    end
    if chip.rank ~= rank then
        chip.rank = rank
        chip:SetWidth(rank > 9 and 17 or 12)
        chip.text:SetText(rank)
        chip:Show()
    end
    if chip.kind ~= kind then
        chip.kind = kind
        local color = CHIP_COLOR[kind]
        chip.fill:SetVertexColor(color[1], color[2], color[3], 1)
    end
end

function Mark.Dress(mark, kind, rank, pulse)
    if (mark.kind or false) ~= kind then StyleFrame(mark, kind) end
    StyleHunt(mark, pulse and kind == "hunted")
    StyleRank(mark, rank, kind)
end
