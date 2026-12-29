SA_BarTheme = {}

local Theme = SA_BarTheme
local math_floor = math.floor

local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local WHITE = { 1, 1, 1 }
local PLATE_ALPHA = 0.82
local KEY_PIXELS = 2
local CLASS = "class"

local function rgb(hex, alpha)
    return { math_floor(hex / 65536) / 255, math_floor(hex / 256) % 256 / 255, hex % 256 / 255, alpha }
end

local function shade(color, amount, alpha)
    return { color[1] * amount, color[2] * amount, color[3] * amount, alpha }
end

local function lighten(color, amount)
    return { color[1] + (1 - color[1]) * amount, color[2] + (1 - color[2]) * amount, color[3] + (1 - color[3]) * amount }
end

local THEMES = {
    tavern = { plate = rgb(0x20140a, PLATE_ALPHA), line = rgb(0x5a3c1c), key = rgb(0xf0b14a), name = rgb(0xfff3dc), word = rgb(0xe6bd7c), edge = rgb(0xdc9c4a), second = rgb(0xa87434) },
    sapphire = { plate = rgb(0x081124, PLATE_ALPHA), line = rgb(0x24406e), key = rgb(0x5aa8ff), name = rgb(0xe6f1ff), word = rgb(0x9cc6f5), edge = rgb(0x6fa9ec), second = rgb(0x4d78b0) },
    alchemist = { plate = rgb(0x091a12, PLATE_ALPHA), line = rgb(0x1f4a35), key = rgb(0x8fe05a), name = rgb(0xeafbe0), word = rgb(0xa5dd86), edge = rgb(0x7cc46a), second = rgb(0x4f9a5c) },
    violet = { plate = rgb(0x1b0c22, PLATE_ALPHA), line = rgb(0x54306a), key = rgb(0xe08bff), name = rgb(0xf8eaff), word = rgb(0xcfa0e6), edge = rgb(0xc48ae0), second = rgb(0x8a55a8) },
    engineer = { plate = rgb(0x141313, PLATE_ALPHA), line = rgb(0x55402f), key = rgb(0xe08a4a), name = rgb(0xfff0e4), word = rgb(0xe3b48c), edge = rgb(0xd08850), second = rgb(0x9c7a4e) },
    gladiator = { plate = rgb(0x210a0c, PLATE_ALPHA), line = rgb(0x642428), key = rgb(0xff5d55), name = rgb(0xffe9e7), word = rgb(0xeba39c), edge = rgb(0xd9807a), second = rgb(0x9a5a50) },
}

Theme.OPTIONS = {
    { "tavern", "Tavern (amber)" },
    { "sapphire", "Sapphire (blue)" },
    { "alchemist", "Alchemist (green)" },
    { "violet", "Elixir violet" },
    { "engineer", "Engineer (copper)" },
    { "gladiator", "Gladiator (red)" },
    { CLASS, "Your class colour" },
    { "plain", "Plain" },
}

local function ofClass()
    local _, class = UnitClass("player")
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not color then return nil end
    local base = { color.r, color.g, color.b }
    local theme = {
        plate = shade(base, 0.11, PLATE_ALPHA), line = shade(base, 0.42), key = base, name = WHITE,
        word = lighten(base, 0.35), edge = shade(base, 0.85), second = shade(base, 0.6),
    }
    THEMES[CLASS] = theme
    return theme
end

function Theme.Get(key, plain)
    return THEMES[key] or key == CLASS and ofClass() or plain
end

function Theme.Fill(target, source)
    target[1], target[2], target[3] = source[1], source[2], source[3]
end

local Skin = {}
Skin.__index = Skin

function Theme.Skin(parent, area)
    local skin = setmetatable({ textures = {} }, Skin)
    area = area or parent
    local function piece(level, from, to)
        local texture = parent:CreateTexture(nil, "BACKGROUND", nil, level)
        texture:SetTexture(FLAT_TEXTURE)
        texture:SetPoint(from, area, from, 0, 0)
        texture:SetPoint(to, area, to, 0, 0)
        skin.textures[#skin.textures + 1] = texture
        return texture
    end
    skin.fill = piece(1, "TOPLEFT", "BOTTOMRIGHT")
    skin.flat = { piece(2, "TOPLEFT", "TOPRIGHT"), piece(2, "BOTTOMLEFT", "BOTTOMRIGHT") }
    skin.upright = { piece(2, "TOPLEFT", "BOTTOMLEFT"), piece(2, "TOPRIGHT", "BOTTOMRIGHT") }
    skin.key = piece(3, "TOPLEFT", "TOPRIGHT")
    return skin
end

local function tint(texture, color, alpha)
    texture:SetVertexColor(color[1], color[2], color[3], alpha)
end

function Skin:Paint(theme, pixel)
    local lines = theme.bare and 0 or 1
    tint(self.fill, theme.plate, theme.plate[4])
    for index = 1, 2 do
        self.flat[index]:SetHeight(pixel)
        self.upright[index]:SetWidth(pixel)
        tint(self.flat[index], theme.line, lines)
        tint(self.upright[index], theme.line, lines)
    end
    self.key:SetHeight(pixel * KEY_PIXELS)
    tint(self.key, theme.key, lines)
end

function Skin:SetShown(on)
    for index = 1, #self.textures do self.textures[index]:SetShown(on) end
end
