local SoundAlerter = SoundAlerter
local AceGUI = LibStub("AceGUI-3.0")

local Host = {}

local REDRAW_SECONDS = 0.25

local function Attach(page, holder)
    local frame = page.frame
    frame:SetParent(holder)
    frame:ClearAllPoints()
    frame:SetAllPoints(holder)
    frame:Show()
    return frame
end

local function Detach(page)
    page.frame:Hide()
    page.frame:SetParent(UIParent)
end

local function Always() return true end

local function Cached(build)
    local cache = setmetatable({}, { __mode = "k" })
    return function(spec)
        local page = cache[spec]
        if not page then
            page = build(spec)
            cache[spec] = page
        end
        return page
    end, function(spec) return cache[spec] end
end

function Host.HasDb(spec) return type(spec) == "table" and spec.db ~= nil end

function Host.Register(name, page)
    local get, peek = page.Get, nil
    if not get then get, peek = Cached(page.Build) end
    local ready, attach, detach = page.Ready or Always, page.Attach or Attach, page.Detach or Detach
    local releasedAt = setmetatable({}, { __mode = "k" })
    local methods = {}

    function methods:OnAcquire()
        self.frame:SetHeight(SoundAlerter.Page.Kit.PAGE_HEIGHT)
        self.frame:Show()
    end

    function methods:OnRelease()
        local shown = self.page
        self.page = nil
        if not shown then return end
        releasedAt[shown] = GetTime()
        if page.Released then page.Released(shown) end
        detach(shown, self.frame)
    end

    function methods:SetText() end
    function methods:SetFontObject() end

    function methods:SetCustomData(spec)
        if not ready(spec) then return end
        local shown = get(spec)
        self.page = shown
        local region = attach(shown, self.frame)
        if page.Shown then page.Shown(shown) end
        local last = releasedAt[shown]
        if not last or GetTime() - last > REDRAW_SECONDS then SA_MenuFX.SlideIn(region, self.frame) end
        SoundAlerter.Page.Kit.FitWidget(self)
    end

    AceGUI:RegisterWidgetType(name, function()
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetHeight(SoundAlerter.Page.Kit.PAGE_HEIGHT)
        local widget = { type = name, frame = frame }
        frame.obj = widget
        for key, method in pairs(methods) do widget[key] = method end
        return AceGUI:RegisterAsWidget(widget)
    end, 1)

    return get, peek
end

SA_PageHost = Host
