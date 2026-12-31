
local BarUtils = {}

local TEXTURE_STATUSBAR = SoundAlerter.BarTexture.STATUSBAR_PATH
local TEXTURE_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"

BarUtils.BACKDROP_TEXTURES = {
	Solid = "Interface\\Tooltips\\UI-Tooltip-Background",
	DialogBox = "Interface\\DialogFrame\\UI-DialogBox-Background",
}

BarUtils.CRISP_FONT = "Fonts\\ARIALN.TTF"
BarUtils.CRISP_MIN_PX = 8

function BarUtils:CrispFont(text, units, ppu, font)
	local px = math.floor(units * ppu + 0.5)
	if px < self.CRISP_MIN_PX then px = self.CRISP_MIN_PX end
	text:SetFont(font or self.CRISP_FONT, px / ppu, "")
	text:SetShadowOffset(1 / ppu, -1 / ppu)
end

function BarUtils:PixelsPerUnit(frame)
	if not GetPhysicalScreenSize then return 1 end

	local _, physicalHeight = GetPhysicalScreenSize()
	local parentHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale()
	if not physicalHeight or parentHeight <= 0 then return 1 end

	return physicalHeight / parentHeight * (frame or UIParent):GetEffectiveScale()
end

function BarUtils:Snap(value, frame)
	if not GetPhysicalScreenSize then return value end

	local ppu = self:PixelsPerUnit(frame)
	return math.floor(value * ppu + 0.5) / ppu
end

function BarUtils.Keys(source, prefix)
	local keyX, keyY = prefix .. "PositionX", prefix .. "PositionY"
	return {
		read = function()
			local settings = source()
			if not settings then return nil end
			return settings[keyX], settings[keyY]
		end,
		write = function(x, y)
			local settings = source()
			if settings then settings[keyX], settings[keyY] = x, y end
		end,
	}
end

function BarUtils:Offset(frame)
	local x, y = frame:GetCenter()
	if not x or not y then return nil end
	local screenWidth, screenHeight = UIParent:GetSize()
	return x - screenWidth / 2, y - screenHeight / 2
end

function BarUtils:Place(frame, x, y, last)
	local screenWidth, screenHeight = UIParent:GetSize()
	local width, height = frame:GetSize()
	local ppu = self:PixelsPerUnit(frame)
	local px = math.floor((x + screenWidth / 2 - width / 2) * ppu + 0.5) / ppu + width / 2
	local py = math.floor((y + screenHeight / 2 - height / 2) * ppu + 0.5) / ppu + height / 2
	if last and last.px == px and last.py == py then return false end
	if last then last.px, last.py = px, py end
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px, py)
	return true
end

local ANCHOR_STRATA = "TOOLTIP"
local PLATE_ALPHA = 0.25
local PLATE_GREY = { 0.7, 0.7, 0.7 }

local Anchor = {}
Anchor.__index = Anchor
local Group = {}
Group.__index = Group

local waiter, dragging
local SNAP_NEAR = 8

local function Near(a, b, near)
	return math.abs(a - b) < near
end

function BarUtils.SnapRect(rect, others, gap, near)
	local left, bottom, width, height = rect[1], rect[2], rect[3], rect[4]
	local top = bottom + height
	for index = 1, #others do
		local other = others[index]
		local oLeft, oBottom, oWidth, oHeight = other[1], other[2], other[3], other[4]
		local oTop, oRight = oBottom + oHeight, oLeft + oWidth
		local rows = bottom < oTop + near and top > oBottom - near
		local cols = left < oRight + near and left + width > oLeft - near
		local alignTop = Near(top, oTop, near) and oTop - height or bottom
		local alignLeft = Near(left, oLeft, near) and oLeft or left
		if rows and Near(left, oRight + gap, near) then return oRight + gap, alignTop end
		if rows and Near(left + width + gap, oLeft, near) then return oLeft - width - gap, alignTop end
		if cols and Near(top + gap, oBottom, near) then return alignLeft, oBottom - gap - height end
		if cols and Near(bottom, oTop + gap, near) then return alignLeft, oTop + gap end
	end
	return nil
end

local function snapAnchor(anchor)
	local gap = anchor.group.snap
	local frame = anchor.frame
	local left, bottom, width, height = frame:GetRect()
	if not left then return end
	local others = {}
	for _, other in ipairs(anchor.group.list) do
		if other ~= anchor and other.frame:IsShown() then
			local oLeft, oBottom, oWidth, oHeight = other.frame:GetRect()
			if oLeft then others[#others + 1] = { oLeft, oBottom, oWidth, oHeight } end
		end
	end
	local x, y = BarUtils.SnapRect({ left, bottom, width, height }, others, gap, SNAP_NEAR)
	if not x then return nil end
	local screenWidth, screenHeight = UIParent:GetSize()
	return x + width / 2 - screenWidth / 2, y + height / 2 - screenHeight / 2
end

local function plateDragStop(plate)
	local anchor = plate.anchor
	if not anchor.moving then return end
	anchor.moving = false
	dragging = nil
	waiter:UnregisterEvent("PLAYER_REGEN_DISABLED")
	anchor.frame:StopMovingOrSizing()
	if anchor.group.snap then
		anchor:Save(snapAnchor(anchor))
	else
		anchor:Save()
	end
end

local function onCombat()
	if dragging then plateDragStop(dragging.plate) end
end

local function ensureWaiter()
	if waiter then return waiter end
	waiter = CreateFrame("Frame")
	waiter:SetScript("OnEvent", onCombat)
	return waiter
end

local function plateDragStart(plate)
	local anchor = plate.anchor
	if InCombatLockdown() or not anchor.group.unlocked or (anchor.held and anchor.held()) then return end
	anchor.moving = true
	dragging = anchor
	ensureWaiter():RegisterEvent("PLAYER_REGEN_DISABLED")
	anchor.frame:StartMoving()
end

local function showPlate(anchor, on)
	local plate = anchor.plate
	if not on then
		if plate then plate:Hide() end
		return
	end
	if not plate then
		plate = CreateFrame("Frame", nil, anchor.frame)
		plate:SetAllPoints(anchor.frame)
		plate:SetFrameStrata(ANCHOR_STRATA)
		plate:EnableMouse(true)
		plate:RegisterForDrag("LeftButton")
		plate:SetScript("OnDragStart", plateDragStart)
		plate:SetScript("OnDragStop", plateDragStop)
		plate.anchor = anchor
		local tint = anchor.tint or PLATE_GREY
		local fill = plate:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints(plate)
		fill:SetColorTexture(tint[1], tint[2], tint[3], PLATE_ALPHA)
		local label = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("BOTTOM", plate, "TOP", 0, 2)
		label:SetText(anchor.name)
		anchor.plate = plate
	end
	plate:Show()
end

function Anchor:Place()
	local frame = self.frame
	local x, y = self.store.read()
	if x == nil or y == nil then
		if self.auto then return end
		x, y = self.x, self.y
	end
	if InCombatLockdown() and frame:IsProtected() and SA_AfterCombat.Hold(self, self.Place, self) then return end
	BarUtils:Place(frame, x, y, self.last)
end

function Anchor:Save(x, y)
	if not x then x, y = BarUtils:Offset(self.frame) end
	if not x then return end
	self.store.write(x, y)
	self.last.px = nil
	self:Place()
	if self.onMoved then self.onMoved(self) end
end

function Anchor:Reset(quiet)
	if self.auto then
		self.store.write(nil, nil)
	else
		self.store.write(self.x, self.y)
	end
	self.last.px = nil
	self:Place()
	if self.onMoved and not quiet then self.onMoved(self) end
end

local groups = {}
local screenWatch, rescaling

local function rescale()
	rescaling = false
	for index = 1, #groups do
		local group = groups[index]
		if group.onRescale then
			group.onRescale()
		else
			local list = group.list
			for slot = 1, #list do
				local anchor = list[slot]
				if anchor.last.px and not anchor.moving then anchor:Place() end
			end
		end
	end
end

local function onScreenChanged()
	if rescaling then return end
	rescaling = true
	C_Timer.After(0, rescale)
end

function BarUtils:Anchors(onReset)
	if not screenWatch then
		screenWatch = CreateFrame("Frame")
		screenWatch:SetScript("OnEvent", onScreenChanged)
		screenWatch:RegisterEvent("UI_SCALE_CHANGED")
		screenWatch:RegisterEvent("DISPLAY_SIZE_CHANGED")
	end
	local group = setmetatable({ list = {}, unlocked = false, onReset = onReset }, Group)
	groups[#groups + 1] = group
	return group
end

function Group:Add(frame, spec)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	local anchor = setmetatable({
		frame = frame, group = self, name = spec.name, tint = spec.tint, store = spec.store,
		x = spec.x or 0, y = spec.y or 0, auto = spec.auto, held = spec.held, onMoved = spec.onMoved, last = {},
	}, Anchor)
	local list = self.list
	list[#list + 1] = anchor
	if self.unlocked then showPlate(anchor, true) end
	return anchor
end

function Group:Remove(anchor)
	local list = self.list
	for index = #list, 1, -1 do
		if list[index] == anchor then table.remove(list, index) end
	end
	SA_AfterCombat.Cancel(anchor)
	showPlate(anchor, false)
end

local unlockedGroups = 0

function Group:SetLocked(locked, shown)
	local unlocked = not locked and shown ~= false
	if self.unlocked == unlocked then return end
	self.unlocked = unlocked
	local list = self.list
	for index = 1, #list do showPlate(list[index], unlocked) end
	unlockedGroups = unlockedGroups + (unlocked and 1 or -1)
	if SoundAlerter.Actions then SoundAlerter.Actions.ShowLockButton(unlockedGroups > 0) end
end

function Group:SetSnap(gap)
	self.snap = gap
end

function Group:Place()
	local list = self.list
	for index = 1, #list do list[index]:Place() end
end

function Group:Reset()
	local list, quiet = self.list, self.onReset ~= nil
	for index = 1, #list do list[index]:Reset(quiet) end
	if quiet then self.onReset() end
end

function BarUtils:CreateContainerFrame(name, width, height, defaultY)
	local frame = CreateFrame("Frame", name, UIParent)
	frame:SetSize(width, height)
	frame:SetFrameStrata("MEDIUM")
	frame:SetFrameLevel(10)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, defaultY)
	return frame
end

function BarUtils:CreateStatusBarWidget(parent, width, height, minVal, maxVal)
	local bar = CreateFrame("StatusBar", nil, parent, "BackdropTemplate")
	bar:SetSize(width, height)
	bar:SetPoint("CENTER")
	bar:SetStatusBarTexture(TEXTURE_STATUSBAR)
	bar:GetStatusBarTexture():SetHorizTile(false)
	bar:SetMinMaxValues(minVal, maxVal)

	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetTexture(TEXTURE_STATUSBAR)
	bar.bg:SetVertexColor(0.1, 0.1, 0.1, 0.5)

	return bar
end

function BarUtils:CreateBackdrop(frame, r, g, b, a, bgFile, bgR, bgG, bgB, bgA, edgeSize, inset)
	if not frame then return end

	edgeSize = edgeSize or 12
	inset = inset or 2

	frame:SetBackdrop({
		bgFile = bgFile,
		edgeFile = TEXTURE_BORDER,
		tile = bgFile ~= nil,
		tileSize = bgFile and edgeSize or nil,
		edgeSize = edgeSize,
		insets = {left = inset, right = inset, top = inset, bottom = inset}
	})

	frame:SetBackdropBorderColor(r or 0.5, g or 0.5, b or 0.5, a or 1)

	if bgFile then
		frame:SetBackdropColor(bgR or 0, bgG or 0, bgB or 0, bgA or 0.8)
	end
end

function BarUtils:CreateFontString(parent, fontSize, outline)
	if not parent then return nil end

	local fontString = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	fontString:SetFont("Fonts\\FRIZQT__.TTF", fontSize or 14, outline or "OUTLINE")
	fontString:SetShadowOffset(1, -1)
	fontString:SetShadowColor(0, 0, 0, 1)

	return fontString
end

function BarUtils:ShouldUpdate(lastUpdate, throttle)
	local now = GetTime()

	if not lastUpdate then
		return true, now
	end

	if (now - lastUpdate) >= throttle then
		return true, now
	end

	return false, now
end

local curves = {}

function BarUtils.CurveKey(kind, points)
    local parts = { kind }
    for index, point in ipairs(points) do parts[index + 1] = string.format("%.6f:%.4f", point[1], point[2]) end
    return table.concat(parts, "|")
end

function BarUtils:Curve(kind, points)
    local key = BarUtils.CurveKey(kind, points)
    local cached = curves[key]
    if cached ~= nil then return cached, false end
    local curve = false
    local kinds = C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType
    if kinds and kinds[kind] ~= nil then
        local ok, made = pcall(C_CurveUtil.CreateCurve)
        if ok and made then
            local built = pcall(made.SetType, made, kinds[kind])
            for index = 1, #points do
                built = built and pcall(made.AddPoint, made, points[index][1], points[index][2])
            end
            if built then curve = made end
        end
    end
    curves[key] = curve
    return curve, true
end

SoundAlerter.BarUtils = BarUtils
