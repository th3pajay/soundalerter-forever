SA_MapArt = {}

local Art = SA_MapArt
local Plain = SA_COMPAT.Plain

local FLAT = "Interface\\Buttons\\WHITE8X8"
local DOT = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local CONTINENT, ZONE = 2, 3
local ASPECT = 668 / 1002
local MAX_DEPTH = 8

local parents, rects, layers, children = {}, {}, {}, {}

local function MapType(name, fallback)
    local types = Enum and Enum.UIMapType
    return types and types[name] or fallback
end

local function Info(mapID)
    if not (C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    if not ok or type(info) ~= "table" then return nil end
    return info
end

function Art.Continent(mapID)
    if type(mapID) ~= "number" then return nil end
    local cached = parents[mapID]
    if cached ~= nil then return cached or nil end
    local wanted = MapType("Continent", CONTINENT)
    local found, id, depth = false, mapID, 0
    while type(id) == "number" and id > 0 and depth < MAX_DEPTH do
        local info = Info(id)
        if not info then break end
        if Plain(info.mapType) == wanted then
            found = id
            break
        end
        id = Plain(info.parentMapID)
        depth = depth + 1
    end
    parents[mapID] = found
    return found or nil
end

function Art.Name(mapID)
    local info = type(mapID) == "number" and Info(mapID)
    local name = info and Plain(info.name)
    if type(name) ~= "string" or name == "" then return nil end
    return name
end

function Art.Rect(zoneID, continentID)
    if type(zoneID) ~= "number" or type(continentID) ~= "number" then return nil end
    local byContinent = rects[continentID]
    if not byContinent then
        byContinent = {}
        rects[continentID] = byContinent
    end
    local rect = byContinent[zoneID]
    if rect == nil then
        rect = false
        if zoneID == continentID then
            rect = { 0, 1, 0, 1 }
        elseif C_Map and C_Map.GetMapRectOnMap then
            local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, zoneID, continentID)
            minX, maxX, minY, maxY = Plain(minX), Plain(maxX), Plain(minY), Plain(maxY)
            if ok and type(minX) == "number" and type(maxX) == "number" and type(minY) == "number" and type(maxY) == "number" and maxX > minX and maxY > minY then
                rect = { minX, maxX, minY, maxY }
            end
        end
        byContinent[zoneID] = rect
    end
    return rect or nil
end

function Art.ToContinent(zoneID, continentID, x, y)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    local rect = Art.Rect(zoneID, continentID)
    if not rect then return nil end
    return rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3])
end

function Art.Layer(mapID)
    local cached = layers[mapID]
    if cached ~= nil then return cached or nil end
    local layer = false
    if C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures then
        local ok, list = pcall(C_Map.GetMapArtLayers, mapID)
        local first = ok and type(list) == "table" and list[1]
        if type(first) == "table" then
            local width, height = Plain(first.layerWidth), Plain(first.layerHeight)
            local tileWidth, tileHeight = Plain(first.tileWidth), Plain(first.tileHeight)
            local okFiles, files = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
            if okFiles and type(files) == "table" and #files > 0 and type(width) == "number" and type(height) == "number"
                and type(tileWidth) == "number" and type(tileHeight) == "number" and width > 0 and height > 0 and tileWidth > 0 and tileHeight > 0 then
                local cols, rows = math.ceil(width / tileWidth), math.ceil(height / tileHeight)
                if #files >= cols * rows then
                    layer = { width = width, height = height, tileWidth = tileWidth, tileHeight = tileHeight, cols = cols, rows = rows, files = files }
                end
            end
        end
    end
    layers[mapID] = layer
    return layer or nil
end

function Art.Zones(continentID)
    local cached = children[continentID]
    if cached then return cached end
    local list = {}
    if C_Map and C_Map.GetMapChildrenInfo then
        local ok, items = pcall(C_Map.GetMapChildrenInfo, continentID, MapType("Zone", ZONE), false)
        if ok and type(items) == "table" then
            for _, item in ipairs(items) do
                local id = Plain(item.mapID)
                if type(id) == "number" and Art.Rect(id, continentID) then list[#list + 1] = id end
            end
        end
    end
    children[continentID] = list
    return list
end

local function Flat(frame, layer, r, g, b, a, sublevel)
    local texture = frame:CreateTexture(nil, layer, nil, sublevel or 0)
    texture:SetTexture(FLAT)
    texture:SetVertexColor(r, g, b, a)
    return texture
end

function Art.New(parent)
    local frame = CreateFrame("Frame", nil, parent)
    if frame.SetClipsChildren then frame:SetClipsChildren(true) end
    local art = { frame = frame, tiles = {}, boxes = {}, marks = {}, used = 0 }
    art.back = Flat(frame, "BACKGROUND", 0.035, 0.045, 0.07, 1)
    art.back:SetAllPoints(frame)
    art.light = Flat(frame, "ARTWORK", 1, 0.82, 0.3, 0.16)
    art.light:Hide()
    art.lightLabel = frame:CreateFontString(nil, "OVERLAY")
    art.lightLabel:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "")
    art.lightLabel:SetShadowOffset(1, -1)
    art.lightLabel:SetTextColor(1, 0.9, 0.7)
    art.lightLabel:Hide()
    art.note = frame:CreateFontString(nil, "OVERLAY")
    art.note:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "")
    art.note:SetTextColor(0.588, 0.627, 0.698)
    art.note:SetPoint("CENTER", frame, "CENTER", 0, 0)
    return art
end

local function DrawTiles(art, layer, width, height)
    local scaleX, scaleY = width / layer.width, height / layer.height
    local index = 0
    for row = 1, layer.rows do
        for col = 1, layer.cols do
            index = index + 1
            local tile = art.tiles[index]
            if not tile then
                tile = art.frame:CreateTexture(nil, "BACKGROUND", nil, 1)
                art.tiles[index] = tile
            end
            tile:SetTexture(layer.files[index])
            tile:SetSize(layer.tileWidth * scaleX, layer.tileHeight * scaleY)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", art.frame, "TOPLEFT", (col - 1) * layer.tileWidth * scaleX, -(row - 1) * layer.tileHeight * scaleY)
            tile:Show()
        end
    end
    for extra = index + 1, #art.tiles do art.tiles[extra]:Hide() end
    for _, box in ipairs(art.boxes) do box:Hide() end
end

local function DrawBoxes(art, continentID, width, height)
    for _, tile in ipairs(art.tiles) do tile:Hide() end
    local zones = Art.Zones(continentID)
    for index, zoneID in ipairs(zones) do
        local box = art.boxes[index]
        if not box then
            box = Flat(art.frame, "BACKGROUND", 0.16, 0.2, 0.26, 0.55, 1)
            art.boxes[index] = box
        end
        local rect = Art.Rect(zoneID, continentID)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", art.frame, "TOPLEFT", rect[1] * width + 1, -rect[3] * height - 1)
        box:SetSize(math.max(2, (rect[2] - rect[1]) * width - 2), math.max(2, (rect[4] - rect[3]) * height - 2))
        box:Show()
    end
    for extra = #zones + 1, #art.boxes do art.boxes[extra]:Hide() end
    return #zones > 0
end

function Art.Draw(art, continentID, width, most)
    width = math.floor(width + 0.5)
    local layer = continentID and Art.Layer(continentID)
    local aspect = layer and layer.height / layer.width or ASPECT
    local height = math.floor(width * aspect + 0.5)
    if most and height > most then
        width = math.floor(most / height * width + 0.5)
        height = math.floor(width * aspect + 0.5)
    end
    if art.mapID == continentID and art.width == width then return height, art.real end
    art.mapID, art.width, art.height = continentID, width, height
    art.frame:SetSize(width, height)
    art.light:Hide()
    art.lightLabel:Hide()
    if layer then
        DrawTiles(art, layer, width, height)
        art.real = true
        art.note:SetText("")
    else
        local any = continentID and DrawBoxes(art, continentID, width, height)
        art.real = false
        art.note:SetText(any and "" or "No map for this place.")
    end
    return height, art.real
end

function Art.Light(art, zoneID)
    local rect = zoneID and art.mapID and zoneID ~= art.mapID and Art.Rect(zoneID, art.mapID)
    if not rect then
        art.light:Hide()
        art.lightLabel:Hide()
        return
    end
    local width, height = art.width, art.height
    art.light:ClearAllPoints()
    art.light:SetPoint("TOPLEFT", art.frame, "TOPLEFT", rect[1] * width, -rect[3] * height)
    art.light:SetSize(math.max(2, (rect[2] - rect[1]) * width), math.max(2, (rect[4] - rect[3]) * height))
    art.light:Show()
    art.lightLabel:SetText(Art.Name(zoneID) or "")
    art.lightLabel:ClearAllPoints()
    art.lightLabel:SetPoint("BOTTOM", art.frame, "TOPLEFT", (rect[1] + rect[2]) / 2 * width, -rect[3] * height - 12)
    art.lightLabel:Show()
end

function Art.Mark(art, x, y, size, r, g, b, a, ring)
    art.used = art.used + 1
    local mark = art.marks[art.used]
    if not mark then
        mark = { ring = art.frame:CreateTexture(nil, "OVERLAY", nil, 1), dot = art.frame:CreateTexture(nil, "OVERLAY", nil, 2) }
        mark.ring:SetTexture(DOT)
        mark.dot:SetTexture(DOT)
        art.marks[art.used] = mark
    end
    local px, py = x * art.width, -y * art.height
    mark.dot:SetSize(size, size)
    mark.dot:ClearAllPoints()
    mark.dot:SetPoint("CENTER", art.frame, "TOPLEFT", px, py)
    mark.dot:SetVertexColor(r, g, b, a or 1)
    mark.dot:Show()
    if ring then
        mark.ring:SetSize(size * 2.4, size * 2.4)
        mark.ring:ClearAllPoints()
        mark.ring:SetPoint("CENTER", art.frame, "TOPLEFT", px, py)
        mark.ring:SetVertexColor(r, g, b, 0.3)
        mark.ring:Show()
    else
        mark.ring:Hide()
    end
end

function Art.ClearMarks(art)
    for index = 1, art.used do
        local mark = art.marks[index]
        mark.dot:Hide()
        mark.ring:Hide()
    end
    art.used = 0
end
