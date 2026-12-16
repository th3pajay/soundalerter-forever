SA_HitListGrove = {}
local Grove = SA_HitListGrove

local MEDIA = "Interface\\AddOns\\SoundAlerter\\Textures\\"
local CRESTS = MEDIA .. "hall_crests.blp"
local VINES = MEDIA .. "hall_vines.blp"
local GLOW = MEDIA .. "cp_glow"

Grove.FONT = "Fonts\\MORPHEUS.TTF"
Grove.GOLD = { 0.949, 0.808, 0.514 }
Grove.ART_WIDTH, Grove.ART_HEIGHT = 1440, 520
Grove.MAX = 900
Grove.ORDER = { "tracker", "stalker", "bounty", "manhunter", "headhunter", "legend", "week", "month", "wanted" }
Grove.STONES = {
    { key = "week", title = "Hunter of the week", waiting = "Crowned at the weekly reset", x = 400, y = 260, size = 124, pick = true },
    { key = "month", title = "Champion of the month", waiting = "Crowned when the month ends", x = 720, y = 196, size = 164, pick = true },
    { key = "wanted", title = "Most wanted", waiting = "Set at the weekly reset", x = 1040, y = 260, size = 124 },
}
Grove.STONE_WIDTH = 300
Grove.FLIES = { { 0.08, 0.5 }, { 0.17, 0.72 }, { 0.22, 0.36 }, { 0.37, 0.6 }, { 0.4, 0.3 }, { 0.6, 0.66 }, { 0.63, 0.4 }, { 0.8, 0.58 }, { 0.87, 0.34 }, { 0.94, 0.7 } }
Grove.LEAVES = { { 0.16, 1 }, { 0.46, 2 }, { 0.82, 3 } }
Grove.ASLEEP = "The grove is asleep. Your first takedown wakes it."

local function Cell(x, y, size)
    return { x / 512, (x + size) / 512, y / 512, (y + size) / 512 }
end

local CELLS, MINIS = {}, {}
for index, key in ipairs(Grove.ORDER) do
    CELLS[key] = Cell((index - 1) % 4 * 128, math.floor((index - 1) / 4) * 128, 128)
    MINIS[key] = Cell((index - 1) * 32, 384, 32)
end

local function Cut(texture, cell)
    texture:SetTexCoord(cell[1], cell[2], cell[3], cell[4])
end

function Grove.RankKey(index)
    return index and index > 0 and Grove.ORDER[index] or nil
end

function Grove.Crest(texture, key, small)
    Cut(texture, (small and MINIS or CELLS)[key])
end

function Grove.NewCrest(parent, size, layer)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    texture:SetTexture(CRESTS)
    texture:SetSize(size, size)
    return texture
end

local tags = {}
function Grove.Tag(key)
    local tag = tags[key]
    if not tag then
        local cell = MINIS[key]
        if not cell then return "" end
        tag = string.format("|T%s:16:16:0:0:512:512:%d:%d:%d:%d|t ", CRESTS, cell[1] * 512, cell[2] * 512, cell[3] * 512, cell[4] * 512)
        tags[key] = tag
    end
    return tag
end

function Grove.NewVine(parent, layer, leafy)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(VINES)
    Grove.Grow(texture, 1, leafy)
    return texture
end

function Grove.Grow(texture, share, leafy)
    local top = leafy and 0 or 48
    texture:SetTexCoord(0, share, top / 128, (top + 48) / 128)
end

function Grove.NewDivider(parent)
    local texture = parent:CreateTexture(nil, "BORDER")
    texture:SetTexture(VINES)
    texture:SetTexCoord(0, 1, 96 / 128, 1)
    return texture
end

function Grove.NewTree(parent)
    local texture = parent:CreateTexture(nil, "BORDER")
    texture:SetTexture(MEDIA .. "hall_tree.blp")
    texture:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -1, 1)
    texture:SetAlpha(0.6)
    return texture
end

local function Stone(view, spec, onPick)
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Button", nil, view.frame)
    frame:RegisterForClicks("LeftButtonUp")
    local glow = frame:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(GLOW)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(0.75, 0.94, 0.86)
    glow:SetAlpha(0.35)
    local stone = { spec = spec, frame = frame, glow = glow }
    stone.crest = Grove.NewCrest(frame, 64)
    Grove.Crest(stone.crest, spec.key)
    glow:SetPoint("CENTER", stone.crest, "CENTER", 0, 0)
    stone.crest:SetPoint("TOP", frame, "TOP", 0, 0)
    stone.name = K.Text(frame, 13, K.COLOR.text, "CENTER")
    stone.name:SetShadowOffset(1, -1)
    stone.name:SetPoint("TOP", stone.crest, "BOTTOM", 0, 3)
    stone.title = K.Text(frame, 11, K.COLOR.text, "CENTER")
    stone.title:SetShadowOffset(1, -1)
    stone.title:SetPoint("TOP", stone.name, "BOTTOM", 0, -2)
    frame:SetScript("OnClick", function()
        if stone.hunter then onPick(stone.hunter) end
    end)
    stone.breath = SA_MenuFX.Breathe(glow, 0.2, 0.6)
    return stone
end

local function Motion(view, on)
    on = on and SA_MenuFX.Enabled()
    if view.moving == on then return end
    view.moving = on
    for _, group in ipairs(view.groups) do
        if on then group:Play() else group:Stop() end
    end
end

local function Settle(view)
    Motion(view, view.awake and view.frame:IsVisible())
end

function Grove.Build(parent, onPick)
    local K = SoundAlerter.Page.Kit
    local frame = CreateFrame("Frame", nil, parent)
    local view = { frame = frame, stones = {}, flies = {}, leaves = {}, groups = {}, awake = true, moving = false }
    view.art = frame:CreateTexture(nil, "BACKGROUND")
    view.art:SetTexture(MEDIA .. "hall_moonwell.blp")
    view.art:SetAllPoints(frame)
    K.Outline(frame, K.COLOR.line)
    for index, spec in ipairs(Grove.STONES) do
        view.stones[index] = Stone(view, spec, onPick)
        view.groups[#view.groups + 1] = view.stones[index].breath
    end
    for index = 1, #Grove.FLIES do
        local fly = frame:CreateTexture(nil, "ARTWORK")
        fly:SetTexture(GLOW)
        fly:SetBlendMode("ADD")
        fly:SetVertexColor(1, 0.86, 0.45)
        fly:SetSize(11, 11)
        fly:SetAlpha(0)
        view.flies[index] = fly
        view.groups[#view.groups + 1] = SA_MenuFX.Firefly(fly, index)
    end
    for index, spec in ipairs(Grove.LEAVES) do
        local leaf = Grove.NewCrest(frame, 13)
        Cut(leaf, Cell(256 + spec[2] * 32, 384, 32))
        leaf:SetAlpha(0)
        view.leaves[index] = leaf
    end
    view.asleep = K.Text(frame, 13, Grove.GOLD, "CENTER")
    view.asleep:SetShadowOffset(1, -1)
    view.asleep:SetPoint("BOTTOM", frame, "BOTTOM", 0, 14)
    view.asleep:SetText(Grove.ASLEEP)
    view.asleep:Hide()
    frame:SetScript("OnShow", function() Settle(view) end)
    frame:SetScript("OnHide", function() Motion(view, false) end)
    return view
end

function Grove.Size(width)
    width = math.max(200, math.min(Grove.MAX, math.floor(width)))
    return width, math.floor(width * Grove.ART_HEIGHT / Grove.ART_WIDTH)
end

function Grove.Layout(view, width)
    local wide, high = Grove.Size(width)
    if view.wide == wide then return high end
    view.wide = wide
    local scale = wide / Grove.ART_WIDTH
    local frame = view.frame
    frame:SetSize(wide, high)
    for _, stone in ipairs(view.stones) do
        local spec = stone.spec
        local size = math.floor(spec.size * scale + 0.5)
        stone.frame:ClearAllPoints()
        stone.frame:SetPoint("TOP", frame, "TOPLEFT", math.floor(spec.x * scale + 0.5), -math.floor(spec.y * scale + 0.5))
        stone.frame:SetSize(math.floor(Grove.STONE_WIDTH * scale), size + 34)
        stone.crest:SetSize(size, size)
        stone.glow:SetSize(size * 2, size * 2)
        stone.name:SetWidth(math.floor(Grove.STONE_WIDTH * scale))
        stone.title:SetWidth(math.floor(Grove.STONE_WIDTH * scale))
    end
    for index, spot in ipairs(Grove.FLIES) do
        view.flies[index]:ClearAllPoints()
        view.flies[index]:SetPoint("CENTER", frame, "TOPLEFT", math.floor(spot[1] * wide), -math.floor(spot[2] * high))
    end
    for index, spec in ipairs(Grove.LEAVES) do
        local leaf = view.leaves[index]
        leaf:ClearAllPoints()
        leaf:SetPoint("CENTER", frame, "TOPLEFT", math.floor(spec[1] * wide), -14)
        if not leaf.fall then
            leaf.fall = SA_MenuFX.Fall(leaf, index)
            view.groups[#view.groups + 1] = leaf.fall.group
            if view.moving then leaf.fall.group:Play() end
        end
        leaf.fall.Aim(-0.09 * wide, -(high - 34))
    end
    return high
end

local function Wake(view, awake)
    if view.drawn == awake then return end
    view.drawn, view.awake = awake, awake
    local tint = awake and 1 or 0.62
    view.art:SetDesaturated(not awake)
    view.art:SetVertexColor(tint, tint, tint)
    view.asleep:SetShown(not awake)
end

function Grove.Update(view, awake, winners, classes, colored)
    local K = SoundAlerter.Page.Kit
    Wake(view, awake)
    for _, stone in ipairs(view.stones) do
        local spec = stone.spec
        local winner = winners[spec.key]
        local held = winner ~= nil
        stone.hunter = held and spec.pick and winner:lower() or nil
        stone.crest:SetDesaturated(not held)
        stone.crest:SetAlpha(held and 1 or 0.45)
        stone.glow:SetShown(held)
        stone.name:SetText(held and colored(winner, classes[spec.key]) or spec.title)
        stone.title:SetText(held and spec.title or spec.waiting)
        K.Tint(stone.title, held and K.COLOR.text or K.COLOR.muted)
    end
    Settle(view)
end
