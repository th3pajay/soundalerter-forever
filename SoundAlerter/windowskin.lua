SA_WindowSkin = {}

local Skin = SA_WindowSkin

local FLAT = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local HEADER_TEXTURE = 131080

local COLOR = {
    window = { 0.059, 0.071, 0.094, 0.98 },
    panel = { 0.09, 0.11, 0.145, 1 },
    line = { 0.165, 0.196, 0.251, 1 },
    track = { 0.227, 0.263, 0.322 },
    accent = { 1, 0.49, 0.04 },
    text = { 0.906, 0.918, 0.941 },
    muted = { 0.588, 0.627, 0.698 },
}

local BACKDROP = {
    bgFile = FLAT,
    edgeFile = FLAT,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local function try(fn, ...)
    local ok = pcall(fn, ...)
    return ok
end

local undo = {}

local function keep(restore)
    undo[#undo + 1] = restore
end

local function keepAlpha(region)
    if not region.GetAlpha then return end
    local alpha = region:GetAlpha()
    keep(function() region:SetAlpha(alpha) end)
end

local function keepColor(label)
    if not label.GetTextColor then return end
    local r, g, b, a = label:GetTextColor()
    keep(function() label:SetTextColor(r, g, b, a) end)
end

local function keepFont(label)
    keepColor(label)
    if not label.GetFont then return end
    local inherited = label.GetFontObject and label:GetFontObject()
    local path, size, flags = label:GetFont()
    keep(function()
        if inherited then
            label:SetFontObject(inherited)
        elseif path then
            label:SetFont(path, size, flags)
        end
    end)
end

local function keepPoints(region)
    if not region.GetNumPoints then return end
    local points, height = {}, region:GetHeight()
    for index = 1, region:GetNumPoints() do points[index] = { region:GetPoint(index) } end
    keep(function()
        region:ClearAllPoints()
        region:SetHeight(height)
        for _, point in ipairs(points) do region:SetPoint(unpack(point, 1, 5)) end
    end)
end

local function keepBackdrop(frame)
    if not frame.GetBackdrop then return end
    local info = frame:GetBackdrop()
    local r, g, b, a = frame:GetBackdropColor()
    local lineR, lineG, lineB, lineA = frame:GetBackdropBorderColor()
    keep(function()
        frame:SetBackdrop(info)
        if info and r then frame:SetBackdropColor(r, g, b, a) end
        if info and lineR then frame:SetBackdropBorderColor(lineR, lineG, lineB, lineA) end
    end)
end

local function hide(region)
    keepAlpha(region)
    region:SetAlpha(0)
end

local function own(widget)
    local frame = widget.frame
    frame.saOurs = true
    if frame.saWatched or not frame.HookScript then return end
    frame.saWatched = true
    frame:HookScript("OnHide", function()
        if frame.IsShown and frame:IsShown() then return end
        Skin.Remove(widget)
    end)
end

local function flatBackdrop(frame, background, border)
    if not (frame and frame.SetBackdrop) then return end
    keepBackdrop(frame)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(background[1], background[2], background[3], background[4] or 1)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

local function hideTextures(object)
    if not object or not object.GetRegions then return end
    for _, region in ipairs({ object:GetRegions() }) do
        if region.IsObjectType and region:IsObjectType("Texture") then hide(region) end
    end
end

local function flattenButton(button)
    if not button then return end
    hideTextures(button)
    for _, name in ipairs({ "Left", "Middle", "Right", "Center" }) do
        local piece = button[name]
        if piece and piece.SetAlpha then hide(piece) end
    end
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        if button[getter] then
            local texture = button[getter](button)
            if texture and texture.SetAlpha then hide(texture) end
        end
    end
    if not button.saFill then
        local fill = button:CreateTexture(nil, "BACKGROUND")
        fill:SetTexture(FLAT)
        fill:SetVertexColor(COLOR.line[1], COLOR.line[2], COLOR.line[3], 1)
        fill:SetAllPoints(button)
        button.saFill = fill
        button:HookScript("OnEnter", function() fill:SetVertexColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.6) end)
        button:HookScript("OnLeave", function() fill:SetVertexColor(COLOR.line[1], COLOR.line[2], COLOR.line[3], 1) end)
    end
    local fill = button.saFill
    fill:SetAlpha(1)
    fill:Show()
    keep(function() fill:Hide() end)
    local label = button.GetFontString and button:GetFontString()
    if label then
        keepColor(label)
        label:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])
    end
end

local function skinTreeButtons(tree)
    for _, button in ipairs(tree.buttons or {}) do
        if button.text and button.text.SetTextColor then
            if button.selected then
                button.text:SetTextColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3])
            else
                button.text:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])
            end
        end
    end
end

local function plainTreeButtons(tree)
    for _, button in ipairs(tree.buttons or {}) do
        local font = button.GetNormalFontObject and button:GetNormalFontObject()
        if font and font.GetTextColor and button.text and button.text.SetTextColor then button.text:SetTextColor(font:GetTextColor()) end
    end
end

local function skinTree(tree)
    if tree.saSkinned then return end
    tree.saSkinned = true
    keep(function()
        tree.saSkinned = nil
        plainTreeButtons(tree)
    end)
    try(flatBackdrop, tree.treeframe, COLOR.panel, COLOR.line)
    try(flatBackdrop, tree.border, COLOR.window, COLOR.line)
    if tree.RefreshTree and hooksecurefunc and not tree.saWatched then
        tree.saWatched = true
        try(hooksecurefunc, tree, "RefreshTree", function()
            if tree.saSkinned then try(skinTreeButtons, tree) end
        end)
    end
    try(skinTreeButtons, tree)
end

local function metadata(field)
    local read = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if not read then return nil end
    local ok, value = pcall(read, "SoundAlerter", field)
    if ok and type(value) == "string" and value ~= "" then return value end
    return nil
end

Skin.BETA = "|cffFF7D0ABETA|r"
Skin.AUTHOR = "th3pajay"
Skin.AUTHOR_COLORED = "|cff00FF00th|r|cff00D4FF3|r|cff00FF00pajay|r"

function Skin.HeaderText(version, author)
    local parts = {}
    if version and version ~= "" then
        parts[#parts + 1] = "v" .. string.gsub(version, "^[vV]", "")
    end
    if author and author ~= "" then
        parts[#parts + 1] = author == Skin.AUTHOR and Skin.AUTHOR_COLORED or author
    end
    local text = table.concat(parts, " - ")
    if text == "" then return "" end
    return Skin.BETA .. " " .. text
end

local badgeText

function Skin.Badge(widget)
    if type(widget) ~= "table" or not widget.frame or not widget.frame.CreateFontString then return false end
    local frame = widget.frame
    local text = frame.saBadge
    if not text then
        text = frame:CreateFontString(nil, "OVERLAY")
        text:SetFont(FONT, 11, "")
        text:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -36, -11)
        text:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3])
        frame.saBadge = text
    end
    badgeText = badgeText or Skin.HeaderText(metadata("Version"), metadata("Author") or "th3pajay")
    if frame.saBadgeText ~= badgeText then
        frame.saBadgeText = badgeText
        text:SetText(badgeText)
    end
    text:Show()
    own(widget)
    return true
end

local function buildChrome(widget, frame, mover, status)
    local resize = mover:GetScript("OnMouseDown")
    local save = mover:GetScript("OnMouseUp")

    local function startMove(_, button)
        if frame.saChromeOn and button == "LeftButton" then frame:StartMoving() end
    end

    mover:SetScript("OnMouseDown", function(self, button)
        if frame.saChromeOn then
            startMove(self, button)
        elseif resize then
            resize(self, button)
        end
    end)
    status:SetScript("OnMouseDown", startMove)
    status:SetScript("OnMouseUp", function(self, button)
        if frame.saChromeOn and save then save(self, button) end
    end)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 20)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -6)
    close:SetFrameLevel(frame:GetFrameLevel() + 10)
    local mark = close:CreateFontString(nil, "OVERLAY")
    mark:SetFont(FONT, 16, "")
    mark:SetAllPoints(close)
    mark:SetText("x")
    mark:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3])
    close:SetScript("OnEnter", function() mark:SetTextColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3]) end)
    close:SetScript("OnLeave", function() mark:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3]) end)
    close:SetScript("OnClick", function()
        if PlaySound then PlaySound(799) end
        widget:Hide()
    end)
    frame.saClose = close
end

function Skin.Chrome(widget)
    if type(widget) ~= "table" or not widget.frame then return false end
    local frame = widget.frame
    if not frame.saClose then
        local mover = widget.sizer_s
        local status = widget.statustext and widget.statustext.GetParent and widget.statustext:GetParent()
        if not (mover and status and status ~= frame and mover.GetScript and status.SetScript and CreateFrame) then return false end
        buildChrome(widget, frame, mover, status)
    end
    frame.saChromeOn = true
    frame.saClose:Show()
    own(widget)
    return true
end

function Skin.Apply(widget)
    if type(widget) ~= "table" or not widget.frame then return false end
    local frame = widget.frame

    if not widget.saSkinned then
        widget.saSkinned = true
        own(widget)
        try(flatBackdrop, frame, COLOR.window, COLOR.line)

        try(function()
            for _, region in ipairs({ frame:GetRegions() }) do
                if region.IsObjectType and region:IsObjectType("Texture") then
                    local texture = region:GetTexture()
                    if texture == HEADER_TEXTURE or (type(texture) == "string" and texture:find("UI%-DialogBox%-Header")) then
                        hide(region)
                    end
                end
            end
        end)

        try(function()
            if widget.titletext then
                keepPoints(widget.titletext)
                keepFont(widget.titletext)
                widget.titletext:ClearAllPoints()
                widget.titletext:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -9)
                widget.titletext:SetFont(FONT, 14, "")
                widget.titletext:SetTextColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3])
                local handle = widget.titletext:GetParent()
                if handle and handle ~= frame then
                    keepPoints(handle)
                    handle:ClearAllPoints()
                    handle:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
                    handle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
                    handle:SetHeight(27)
                end
            end
        end)

        try(function()
            for _, child in ipairs({ frame:GetChildren() }) do
                if child.IsObjectType and child:IsObjectType("Button") then
                    if child.GetText and child:GetText() == CLOSE then
                        try(flattenButton, child)
                    elseif child.SetBackdropColor then
                        try(flatBackdrop, child, COLOR.panel, COLOR.line)
                    end
                end
            end
        end)

        try(function()
            if widget.statustext then
                keepColor(widget.statustext)
                widget.statustext:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3])
            end
        end)
    end

    for _, child in ipairs(widget.children or {}) do
        if child.type == "TreeGroup" then skinTree(child) end
    end
    return true
end

local function flattenSlider(bar)
    for _, child in ipairs({ bar:GetChildren() }) do
        if child:IsShown() then
            child:Hide()
            keep(function() child:Show() end)
        end
    end
    local original = bar:GetThumbTexture()
    if original then
        local file, coords = original:GetTexture(), { original:GetTexCoord() }
        local width, height = original:GetSize()
        local r, g, b, a = original:GetVertexColor()
        keep(function()
            bar:SetThumbTexture(original)
            original:SetTexture(file)
            original:SetTexCoord(unpack(coords))
            original:SetSize(width, height)
            original:SetVertexColor(r, g, b, a)
        end)
    end
    hideTextures(bar)
    bar:SetThumbTexture(FLAT)
    local thumb = bar:GetThumbTexture()
    thumb:SetVertexColor(COLOR.track[1], COLOR.track[2], COLOR.track[3], 1)
    thumb:SetSize(6, 28)
    local back = bar.saBack
    if not back then
        back = bar:CreateTexture(nil, "BACKGROUND")
        back:SetTexture(FLAT)
        back:SetVertexColor(COLOR.line[1], COLOR.line[2], COLOR.line[3], 0.4)
        back:SetPoint("TOP", bar, "TOP", 0, 0)
        back:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
        back:SetWidth(2)
        bar.saBack = back
    end
    back:SetAlpha(1)
    back:Show()
    keep(function() back:Hide() end)
end

function Skin.Slider(ace)
    local bar = ace and ace.scrollbar
    if not bar or bar.saFlat then return end
    bar.saFlat = true
    keep(function()
        bar.saFlat = nil
        if ace.scrollframe then ace.scrollframe.saFitWidget = nil end
    end)
    try(flattenSlider, bar)
end

function Skin.Pages(container)
    for _, child in ipairs(container.children or {}) do
        local first = child.children and child.children[1]
        if child.type == "ScrollFrame" and first and first.page then Skin.Slider(child) end
        Skin.Pages(child)
    end
end

function Skin.Remove(widget)
    local frame = type(widget) == "table" and widget.frame
    if not frame or not frame.saOurs then return false end
    frame.saOurs = nil
    frame.saChromeOn = false
    widget.saSkinned = nil
    if frame.saClose then frame.saClose:Hide() end
    if frame.saBadge then frame.saBadge:Hide() end
    for index = #undo, 1, -1 do
        local restore = undo[index]
        undo[index] = nil
        try(restore)
    end
    return true
end
