local SoundAlerter = LibStub("AceAddon-3.0"):GetAddon("SoundAlerter")
if not SoundAlerter then
    return
end

local ToastMover = {}
SA_ToastMover = ToastMover

local Mover = {}
Mover.__index = Mover

local function BlockHeight(config, count)
    return config.height + (count - 1) * (config.height + config.spacing)
end

function ToastMover.Center(x, y, config, count, screen)
    local block = BlockHeight(config, count)
    local top = SA_Toast.GrowsUp(y, config.height, screen) and y + block - config.height or y
    return x, screen / 2 + top - block / 2
end

function ToastMover.First(x, y, config, count, screen)
    local block = BlockHeight(config, count)
    local top = y + block / 2 - screen / 2
    return x, y < 0 and top - block + config.height or top
end

function ToastMover.New(spec)
    local mover = setmetatable({ spec = spec, engine = spec.engine, samples = {} }, Mover)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(spec.engine.config.width, spec.engine.config.height)
    holder:Hide()
    mover.holder = holder
    mover.screen = SoundAlerter.BarUtils:Anchors()
    mover.screen.onRescale = function() mover:Arrange() end
    mover.anchor = mover.screen:Add(holder, {
        name = spec.name,
        tint = spec.tint,
        auto = true,
        store = {
            read = function()
                local x, y = mover.engine.config.position()
                return ToastMover.Center(x, y, mover.engine.config, spec.count(), UIParent:GetHeight())
            end,
            write = function(x, y)
                if x then x, y = ToastMover.First(x, y, mover.engine.config, spec.count(), UIParent:GetHeight()) end
                spec.save(x, y)
            end,
        },
        onMoved = function()
            mover:Arrange()
            mover.engine:UpdateLayout()
        end,
    })
    return mover
end

function Mover:Sample(index)
    local sample = self.samples[index]
    if not sample then
        sample = self.engine:BuildFrameChecked("Sample" .. index, false)
        sample:SetParent(self.holder)
        sample:SetFrameStrata("HIGH")
        sample:EnableMouse(false)
        sample:SetAlpha(1)
        self.samples[index] = sample
    end
    return sample
end

function Mover:Arrange()
    if self.anchor.moving or not self.holder:IsShown() then return end
    local config, count, holder = self.engine.config, self.spec.count(), self.holder
    local _, y = config.position()
    local up = SA_Toast.GrowsUp(y, config.height, UIParent:GetHeight())
    local edge, step = up and "BOTTOM" or "TOP", (config.height + config.spacing) * (up and 1 or -1)
    holder:SetSize(config.width, BlockHeight(config, count))
    self.anchor:Place()
    for index = 1, count do
        local sample = self:Sample(index)
        sample:SetSize(config.width, config.height)
        if config.styleFrame then config.styleFrame(sample) end
        sample:ClearAllPoints()
        sample:SetPoint(edge, holder, edge, 0, (index - 1) * step)
        self.spec.fill(sample, index)
        sample:Show()
    end
    for index = count + 1, #self.samples do self.samples[index]:Hide() end
end

function Mover:SetLocked(locked)
    self.holder:SetShown(not locked)
    self:Arrange()
    self.screen:SetLocked(locked)
end
