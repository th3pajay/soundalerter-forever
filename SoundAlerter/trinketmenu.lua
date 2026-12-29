local SoundAlerter = SoundAlerter
local AfterCombat = SA_AfterCombat
local TrinketMenu = {}

local Model = SA_TrinketModel
local COMPAT = SA_COMPAT
local Stock = SA_Stock
local Plain = COMPAT.Plain
local BarUtils = SoundAlerter.BarUtils
local Tracker = SoundAlerter.SpellTracker
local GetTime = GetTime
local ipairs, pairs = ipairs, pairs

local BAR_NAME = "SoundAlerterTrinketMenu"
local FLYOUT_NAME = "SoundAlerterTrinketFlyout"
local DIAMOND_NAME = "SoundAlerterTrinketDiamond"
local DOCK_PREFIX = "SoundAlerterTrinketDock"
local DOCK_NAMES = { gear = "Gear", consumables = "Consumables", kit = "PvP Kit" }
local KIT_DROP = 6
local BUTTON_NAMES = { [13] = "SA_TrinketButton1", [14] = "SA_TrinketButton2" }
local SET_NAME = "SA_TrinketSetButton"
local GEAR_NAME = "SA_TrinketGearButton"
local WEAPON_NAME = "SA_TrinketWeaponButton"
local BINDINGS = {
    weapon = SA_Actions.Binding("trinketweapon"),
    [13] = SA_Actions.Binding("trinkettop"),
    [14] = SA_Actions.Binding("trinketbottom"),
    set = SA_Actions.Binding("trinketset"),
    gear = SA_Actions.Binding("trinketgear"),
}
for _, category in ipairs(SA_ConsumableData.CATEGORIES) do BINDINGS[category.key] = SA_Actions.Binding("consume" .. category.key) end
local CONSUMABLE_PREFIX = "SA_TrinketConsumable"

local DEFAULT_X, DEFAULT_Y = -300, -120
local EMPTY_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local WEAPON_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local GLOW_SCALE = 1.72
local GLOW_ALPHA = 0.5
local Kinds = {}
local SWEEP_ALPHA = 0.62
local TRINKET_COLOR = { 0.66, 0.77, 0.9 }
local SET_COLOR = { 0.24, 0.84, 0.78 }
local GEAR_COLOR = { 0.74, 0.58, 0.96 }
local WEAPON_COLORS = { { 0.88, 0.66, 0.31 }, { 0.37, 0.83, 0.54 } }
local WEAPON_HUES = { { 0.95, 0.16, 0.12 }, { 0.12, 0.9, 0.3 } }
local HUE_ALPHA = 0.38
local WAIT_COLOR = { 1, 0.49, 0.04 }
local CONSUMABLE_COLOR = { 0.86, 0.69, 0.38 }
local MARK_COLOR = { 1, 0.82, 0 }
local LIST_EDGE = { 0.227, 0.263, 0.322 }
local SLOT_NAMES = { [13] = "Top trinket", [14] = "Bottom trinket" }
local SLOT_EDGES = { [13] = "TOP", [14] = "BOTTOM" }
local SLOT_MARK_COLOR = { 0.79, 0.88, 1 }
local SLOT_MARK_RATIO = 0.1
local SLOT_MARK_MIN = 3
local EMPTY_COLOR = { 0.29, 0.32, 0.38 }
local MUTED = { 0.588, 0.627, 0.698 }
local WHITE = { 1, 1, 1 }
local WARN_COLOR = { 1, 0.82, 0 }
local HOT_COLOR = { 1, 0.35, 0.3 }
local DPS_DIAMOND = { 0.86, 0.2, 0.18 }
local HOTKEY_COLOR = { 0.6, 0.64, 0.7 }
local SPARK_TEXTURE = "Interface\\AddOns\\SoundAlerter\\Textures\\cp_glow"
local SPARKS = { { 1, 1 }, { 0.75, 0.6 }, { 0.55, 0.35 } }
local SPARK_RATIO = 0.6
local SPARK_LAG = 0.05
local COMET_LAP = 1.6
local COMET_LAPS = 2
local COMET_ALPHA = 0.55
local COMET_FADE_IN = 0.25
local COMET_FADE_OUT = 0.35
local READY_SLACK = 0.25
local DIM_SHADE = 0.8
local HOVER_LIFT = 0.35
local PLATE_PAD = 4
local SNAP_GAP = PLATE_PAD * 2 + 2
local OPEN_TIME = 0.15
local INSTANT = 0.001
local UNFOLD_STAGGER = 0.03
local UNFOLD_SCALE = 0.4
local SPIN_DEGREES = 90
local SPIN_SCALE = 0.5
local RIPPLE_TIME = 0.7
local SQUEEZE_TIME = 0.2
local SQUEEZE_SCALE = 0.25
local POP_TIME = 0.12
local POP_SCALE = 1.15
local DIVIDER_ALPHA = 0.18
local THEME_DIVIDER_ALPHA = 0.45
local BANG_SIZE = 13
local FLASH_SIZE = 11
local FLASH_GAP = 3
local FLASH_IN = 0.15
local FLASH_HOLD = 0.7
local FLASH_OUT = 0.45
local WEAPON_SWAP_TEXT = { "DPS weapons", "Healing weapons" }
local CONSUMABLE_WHEEL = [[
    local count = self:GetAttribute("cons-count") or 0
    if count < 2 then return end
    local index = ((self:GetAttribute("cons-index") or 1) - 1 + (offset > 0 and -1 or 1)) % count + 1
    self:SetAttribute("cons-index", index)
    self:SetAttribute("*macrotext1", self:GetAttribute("cons-macro" .. index))
]]

local WEAPON_WHEEL = [[
    if not self:GetAttribute("weapon-free") then return end
    self:SetAttribute("weapon-worn", 3 - self:GetAttribute("weapon-worn"))
]]

local WEAPON_SNIPPET = [[
    if button == "RightButton" or button == "MiddleButton" then return end
    local nextPair
    if button == "DPS" then
        nextPair = 1
    elseif button == "Healing" then
        nextPair = 2
    elseif button == "Keybind" or (button == "LeftButton" and not IsShiftKeyDown()) then
        nextPair = 3 - self:GetAttribute("weapon-worn")
    else
        return false
    end
    local macro = self:GetAttribute("weapon-macro" .. nextPair)
    if not macro then return false end
    self:SetAttribute("weapon-worn", nextPair)
    self:SetAttribute("weapon-free", nil)
    self:SetAttribute("*macrotext*", macro)
]]
local RING_TEXTURE = "Interface\\AddOns\\SoundAlerter\\Textures\\cp_ring"
local NOTCH_SIZE = 8
local NUMBER_RATIO = 0.5
local NUMBER_COLOR = { 1, 0.231, 0.188 }
local NUMBER_PLATE_ALPHA = 0.55
local HOTKEY_SIZE = 9
local HOTKEY_DROP = -2
local LABEL_SIZE = 10
local CHARGE_SIZE = 9
local CHARGE_RISE = 3
local CHARGE_COLORS = { plenty = WHITE, low = WARN_COLOR, last = HOT_COLOR, spent = MUTED }
local BADGE_RATIO = 0.42
local PAUSE_HEIGHT = 2
local PAUSE_RISE = 3
local PAUSE_FROM = 0.01
local ACTION_PAD = 5
local ACTION_INSET = 2
local AUTOHIDE_DELAY = 1.5
local DIAMOND_SIZE = 12
local PULSE_TIME = 0.5
local TEST_TIME = 3
local LIVE_EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_COOLDOWN", "UPDATE_BINDINGS", "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }
local GEAR_EVENTS = { "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED" }

local LIVE_KEYS = {
    tooltips = true, cooldownNumbers = true, flyout = true,
    fade = true, fadeAlpha = true, fadeDelay = true, activeSet = true,
    theme = true, gearMain = true, gearAlt = true, readyGlow = true, weaponHue = true,
}

local function Lighten(color, amount)
    return { color[1] + (1 - color[1]) * amount, color[2] + (1 - color[2]) * amount, color[3] + (1 - color[3]) * amount }
end

local LIFT = {
    [TRINKET_COLOR] = Lighten(TRINKET_COLOR, HOVER_LIFT),
    [SET_COLOR] = Lighten(SET_COLOR, HOVER_LIFT),
    [GEAR_COLOR] = Lighten(GEAR_COLOR, HOVER_LIFT),
    [WEAPON_COLORS[1]] = Lighten(WEAPON_COLORS[1], HOVER_LIFT),
    [WEAPON_COLORS[2]] = Lighten(WEAPON_COLORS[2], HOVER_LIFT),
    [EMPTY_COLOR] = Lighten(EMPTY_COLOR, HOVER_LIFT),
    [CONSUMABLE_COLOR] = Lighten(CONSUMABLE_COLOR, HOVER_LIFT),
    [MARK_COLOR] = Lighten(MARK_COLOR, HOVER_LIFT),
}
local SPARK_COLOR = Lighten(TRINKET_COLOR, 0.55)
local RIPPLE_COLOR = Lighten(SET_COLOR, 0.55)
local LIST_FILL = { 0.059, 0.071, 0.094 }
local DIVIDER_COLOR = { 1, 1, 1 }
local PLAIN = {
    bare = true, plate = { 0.04, 0.05, 0.07, 0.72 }, line = { 0.227, 0.263, 0.322 }, list = { 0.059, 0.071, 0.094 },
    key = { 1, 1, 1 }, edge = { 0.66, 0.77, 0.9 }, second = { 0.86, 0.69, 0.38 },
}

local function Fighting()
    return InCombatLockdown() or Plain(UnitAffectingCombat("player")) == true
end

local function Casting()
    return Plain((COMPAT.UnitCastingInfo("player"))) ~= nil or Plain((COMPAT.UnitChannelInfo("player"))) ~= nil
end

local function ItemIcon(id)
    if not id then return nil end
    local _, icon = COMPAT.ItemBasics(id)
    return icon
end

function TrinketMenu:Run(key, fn)
    if not AfterCombat.Hold(key, fn) then
        fn()
        return true
    end
    if not self.noticed and self.addon then
        self.noticed = true
        self.addon:Print("Trinket Menu changes apply when combat ends.")
    end
    return false
end

function TrinketMenu:Equipped()
    local equipped = self.equipped
    equipped[13] = COMPAT.InventoryItemID(13)
    equipped[14] = COMPAT.InventoryItemID(14)
    return equipped
end

function TrinketMenu:ForgetBags()
    self.bagCache, self.bagWeapons, self.flyoutItems, self.weaponFlyout = nil, nil, nil, nil
    self.consumablesDirty = true
    for _, state in pairs(self.consumableStates) do state.fresh = false end
    self.controls:Stale()
end

function TrinketMenu:FlyoutItems()
    if not self.flyoutItems then self.flyoutItems = Model.Flyout(self:BagTrinkets()) end
    return self.flyoutItems
end

function TrinketMenu:BagTrinkets()
    if self.bagCache then return self.bagCache end
    local list, weapons, owned = {}, {}, {}
    local wantWeapons = self:WeaponShown()
    local counts = self.consumableCounts
    wipe(counts)
    local categoryOf = self.db.enabled and self.db.consumables and Model.Consumables().categoryOf
    local total, ids, bagOf, slotOf = Stock.Slots()
    for index = 1, total do
        local id = ids[index]
        if categoryOf and categoryOf[id] then
            counts[id] = Stock.Count(id) or 1
        else
            local equipLoc, icon = COMPAT.ItemBasics(id)
            local equipSlot = wantWeapons and Model.WEAPON_SLOTS[equipLoc]
            if equipLoc == "INVTYPE_TRINKET" then
                owned[id] = true
                list[#list + 1] = { id = id, bag = bagOf[index], slot = slotOf[index], icon = icon, name = COMPAT.ItemName(id) }
            elseif equipSlot then
                owned[id] = true
                weapons[#weapons + 1] = { id = id, bag = bagOf[index], slot = slotOf[index], icon = icon, name = COMPAT.ItemName(id), equipSlot = equipSlot }
            end
        end
    end
    self.bagCache, self.bagWeapons, self.owned = list, weapons, owned
    return list
end

function TrinketMenu:WeaponShown()
    return self.db.enabled and self.db.showWeapon and self.buttons ~= nil and self.buttons.weapon ~= nil
end

function TrinketMenu:WornWeapons()
    return COMPAT.InventoryItemID(Model.MAIN_HAND), COMPAT.InventoryItemID(Model.OFF_HAND)
end

function TrinketMenu:PairsSaved()
    local pairList = self.db.weapons
    return Model.PairFilled(pairList[1]) and Model.PairFilled(pairList[2])
end

local function Assign(button, key, value)
    if button:GetAttribute(key) ~= value then button:SetAttribute(key, value) end
end

function TrinketMenu:WearPair(index)
    local pair = self.db.weapons[index]
    if Fighting() or not Model.PairFilled(pair) then return end
    if self.swap:WaitingGear() then self.swap:Cancel() end
    COMPAT.EquipItem(pair[Model.MAIN_HAND], Model.MAIN_HAND)
    if pair[Model.OFF_HAND] then COMPAT.EquipItem(pair[Model.OFF_HAND], Model.OFF_HAND) end
end

function TrinketMenu:ArmWeapon()
    local button = self.buttons and self.buttons.weapon
    if not button or InCombatLockdown() then return end
    local shown, pairList = self:WeaponShown(), self.db.weapons
    if not shown and not self.weaponArmed then return end
    self.weaponArmed = shown
    local main, off = self:WornWeapons()
    local worn = Model.PairWorn(pairList, main, off)
    Assign(button, "weapon-macro1", shown and Model.WeaponMacro(pairList[1]) or nil)
    Assign(button, "weapon-macro2", shown and Model.WeaponMacro(pairList[2]) or nil)
    Assign(button, "weapon-worn", Model.ArmWorn(pairList, worn))
    Assign(button, "weapon-free", shown and not worn and self:PairsSaved() or nil)
    if shown then self.controls:Wheel(button) end
end

function TrinketMenu:SaveWeapon(index)
    if Fighting() then
        self.addon:Print("Weapon pairs can only change out of combat.")
        return false
    end
    local main, off = self:WornWeapons()
    if not main then
        self.addon:Print("Equip a main-hand weapon first, then save it.")
        return false
    end
    local pairList = self.db.weapons
    local target = index or Model.SaveTarget(pairList, main, off, self.weaponLast)
    pairList[target] = Model.PairFrom(main, off)
    self.weaponFlyout = nil
    self.controls:Stale()
    local otherPair = pairList[3 - target]
    self.addon:Print("Saved " .. (COMPAT.ItemName(main) or "your weapon") .. (off and (" + " .. (COMPAT.ItemName(off) or "your off-hand")) or "") .. " as " .. Model.WEAPON_NAMES[target] .. " weapons.")
    if not Model.PairFilled(otherPair) then
        self.addon:Print("Now equip your " .. Model.WEAPON_NAMES[3 - target] .. " weapons and shift-click the button again.")
    end
    self:ArmWeapon()
    self:Paint()
    return true
end

function TrinketMenu:WeaponClicked()
    local pairList = self.db.weapons
    local empty = not Model.PairFilled(pairList[1]) and 1 or not Model.PairFilled(pairList[2]) and 2
    if empty and (Model.PairWorn(pairList, self:WornWeapons()) == 3 - empty or not Model.PairFilled(pairList[3 - empty])) then
        self.addon:Print("Wear your " .. Model.WEAPON_NAMES[empty] .. " weapons and shift-click to save them.")
    end
    if self.swap:WaitingGear() then self.swap:Cancel() end
end

function TrinketMenu:Frame()
    return self.bar
end

function TrinketMenu:GearShown()
    if not self.db.showGear then return false end
    if self.gearUsable == nil then self.gearUsable = COMPAT.GearAvailable() end
    return self.gearUsable
end

function TrinketMenu:GearLive()
    return self.swap:WaitingGear() ~= nil or self:GearShown()
end

function TrinketMenu:ForgetGear()
    self.gearCache, self.gearByName = nil, nil
    self.controls:Stale()
end

function TrinketMenu:GearSets()
    if not self.gearCache then
        local list, byName = COMPAT.GearSets(), {}
        for _, set in ipairs(list) do byName[set.name] = set end
        self.gearCache, self.gearByName = list, byName
    end
    return self.gearCache, self.gearByName
end

function TrinketMenu:WearingGear()
    local _, byName = self:GearSets()
    local main, alt = Model.Named(self.db.gearMain), Model.Named(self.db.gearAlt)
    local set = main and byName[main]
    if set and set.equipped then return main end
    set = alt and byName[alt]
    if set and set.equipped then return alt end
    return nil
end

function TrinketMenu:GearTarget()
    local db = self.db
    return Model.GearTarget(db.gearMain, db.gearAlt, self:WearingGear(), self.swap:WaitingGear())
end

function TrinketMenu:GearQueued()
    return self.swap:GearQueued()
end

function TrinketMenu:ToggleGear()
    local target = self:GearTarget()
    if not target then
        self.addon:Print("Pick a main gear set in the Trinket Menu options first.")
        return false
    end
    return self.swap:WearGear(target)
end

local function PaintLater()
    TrinketMenu:Paint()
end

local function PaintQueued()
    TrinketMenu.paintQueued = false
    if TrinketMenu.consumablesDirty then TrinketMenu:ArmConsumables() end
    if TrinketMenu.weaponDirty then
        TrinketMenu.weaponDirty = false
        TrinketMenu:ArmWeapon()
    end
    TrinketMenu:Paint()
end

function TrinketMenu:QueuePaint()
    if self.paintQueued then return end
    self.paintQueued = true
    C_Timer.After(0, PaintQueued)
end

local function ApplyLayoutNow()
    TrinketMenu:ApplyLayout()
end

local function BuildNow()
    TrinketMenu:Build()
    TrinketMenu:Apply()
end

local SwapGame = {}

function SwapGame.ready() return TrinketMenu.bar ~= nil end
function SwapGame.fighting() return Fighting() end
function SwapGame.cursor() return CursorHasItem() end
function SwapGame.casting() return Casting() end
function SwapGame.now() return GetTime() end
function SwapGame.worn() return TrinketMenu:Equipped() end
function SwapGame.locked(id) return COMPAT.GearSetLocked(id) end
function SwapGame.equip(id, slot) COMPAT.EquipItem(id, slot) end
function SwapGame.useGear(id) COMPAT.UseGearSet(id) end
function SwapGame.after(delay, fn) C_Timer.After(delay, fn) end
function SwapGame.print(text) TrinketMenu.addon:Print(text) end
function SwapGame.changed() TrinketMenu:Paint() end

function SwapGame.owned()
    TrinketMenu:BagTrinkets()
    return TrinketMenu.owned
end

function SwapGame.gearSets(fresh)
    if fresh then TrinketMenu:ForgetGear() end
    local _, byName = TrinketMenu:GearSets()
    return byName
end

TrinketMenu.swap = SA_TrinketSwap.New(SwapGame)

function TrinketMenu:SaveSet(index)
    local equipped = self:Equipped()
    if not equipped[13] and not equipped[14] then return false end
    self.db.sets[index] = { [13] = equipped[13], [14] = equipped[14] }
    self.addon:Print("Trinket set " .. index .. " saved.")
    self.controls:Stale()
    self:Paint()
    return true
end

function TrinketMenu:ApplySet(index)
    if self.swap:WearSet(index, self.db.sets[index]) then return true end
    self.addon:Print("Trinket set " .. index .. " is empty. Shift-click the set button to save your trinkets to it.")
    return false
end

local function Shade(face)
    local dim = face.empty or face.faded or face.spent or face.cdStart ~= false
    if face.dim == dim then return end
    face.dim = dim
    face.texture:SetDesaturated(dim)
    local shade = dim and DIM_SHADE or 1
    face.texture:SetVertexColor(shade, shade, shade)
end

local function ShowPlate(face)
    local plate = face.numbersPlate
    if plate then plate:SetShown(face.cdStart ~= false and not face.numbersHidden) end
end

local function StopComet(face)
    local comet = face.comet
    if not comet or not comet:IsShown() then return end
    comet.fade:Stop()
    for _, spark in ipairs(comet.sparks) do spark.path:Stop() end
    comet:Hide()
end

local function ApplyCooldown(face, start, duration)
    start, duration = start or false, duration or false
    local lastStart, lastDuration = face.cdStart, face.cdDuration
    if lastStart == start and lastDuration == duration then return end
    face.cdStart, face.cdDuration = start, duration
    if start then
        face.cooldown:SetCooldown(start, duration)
        if face.numbers then face.numbers:SetCooldown(start, duration) end
        StopComet(face)
    else
        face.cooldown:Clear()
        if face.numbers then face.numbers:Clear() end
        if face.slot and lastStart then TrinketMenu:Ready(face, lastStart, lastDuration) end
    end
    ShowPlate(face)
    if face.slot then Shade(face) end
end

local function Pulse(texture, from)
    local pulse = texture:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local beat = pulse:CreateAnimation("Alpha")
    beat:SetFromAlpha(from)
    beat:SetToAlpha(1)
    beat:SetDuration(PULSE_TIME)
    return pulse
end

local function TogglePulse(pulse, on)
    if on then
        if not pulse:IsPlaying() then pulse:Play() end
    elseif pulse:IsPlaying() then
        pulse:Stop()
    end
end

local function Tint(face)
    local tint = face.waiting and WAIT_COLOR or face.hovered and LIFT[face.base] or face.base
    if face.tint == tint then return end
    face.tint = tint
    face:SetBackdropBorderColor(tint[1], tint[2], tint[3], 1)
    face.glow:SetVertexColor(tint[1], tint[2], tint[3], 1)
end

local function SetWaiting(face, waiting)
    if face.waiting == waiting then return end
    face.waiting = waiting
    Tint(face)
    TogglePulse(face.pulse, waiting)
end

local function SetBase(face, color)
    face.base = color
    Tint(face)
end

local function Hover(owner, on)
    local face = owner.face
    face.hovered = on
    Tint(face)
end

local function Snap(units, ppu)
    return math.floor(units * ppu + 0.5) / ppu
end

local function CrispFont(text, ppu)
    BarUtils:CrispFont(text, text.crisp.units, ppu)
end

local function PlaceText(text, ppu)
    local spec = text.crisp
    local x = spec.dx
    if spec.centered then x = x - text:GetStringWidth() / 2 end
    text:SetPoint(spec.point, spec.anchor, spec.anchorPoint, Snap(x, ppu), Snap(spec.dy, ppu))
end

function TrinketMenu:PixelScale()
    local ppu = self.ppu
    if not ppu then
        ppu = BarUtils:PixelsPerUnit(UIParent)
        self.ppu = ppu
    end
    return ppu
end

function TrinketMenu:Crisp(text, units, point, anchor, anchorPoint, dx, dy, centered)
    text.crisp = { units = units, point = point, anchor = anchor, anchorPoint = anchorPoint, dx = dx, dy = dy, centered = centered }
    text:SetShadowColor(0, 0, 0, 1)
    local ppu = self:PixelScale()
    CrispFont(text, ppu)
    PlaceText(text, ppu)
    local list = self.crispTexts
    list[#list + 1] = text
end

function TrinketMenu:RefreshCrisp()
    local ppu = BarUtils:PixelsPerUnit(UIParent)
    if ppu == self.ppu then return end
    self.ppu = ppu
    for _, text in ipairs(self.crispTexts) do
        CrispFont(text, ppu)
        PlaceText(text, ppu)
    end
    self:MarkSlots()
    for _, plate in ipairs(self.plates) do self:PaintPlate(plate) end
end

local function MarkEdge(face, edge, thick, pixel)
    local mark = face.mark
    if not mark then
        if thick == 0 then return end
        mark = { back = face.over:CreateTexture(nil, "BORDER"), bar = face.over:CreateTexture(nil, "ARTWORK") }
        mark.back:SetColorTexture(0, 0, 0, 0.75)
        mark.bar:SetColorTexture(SLOT_MARK_COLOR[1], SLOT_MARK_COLOR[2], SLOT_MARK_COLOR[3], 1)
        for _, texture in pairs(mark) do
            texture:SetPoint(edge .. "LEFT", face, edge .. "LEFT", 0, 0)
            texture:SetPoint(edge .. "RIGHT", face, edge .. "RIGHT", 0, 0)
        end
        face.mark = mark
    end
    if thick > 0 then
        mark.bar:SetHeight(thick)
        mark.back:SetHeight(thick + pixel)
    end
    mark.bar:SetShown(thick > 0)
    mark.back:SetShown(thick > 0)
end

local function Nudge(text, dy, ppu)
    if text.crisp.dy == dy then return end
    text.crisp.dy = dy
    PlaceText(text, ppu)
end

function TrinketMenu:MarkSlots()
    local bar, ppu = self.bar, self:PixelScale()
    local thick = 0
    if self.db.slotMarks and bar.orientation == "horizontal" then thick = Snap(math.max(SLOT_MARK_MIN, bar.size * SLOT_MARK_RATIO), ppu) end
    for _, slot in ipairs(Model.SLOTS) do MarkEdge(self.buttons[slot].face, SLOT_EDGES[slot], thick, 1 / ppu) end
    Nudge(self.buttons[13].face.hotkey, HOTKEY_DROP - thick, ppu)
    local bottom = self.buttons[14].face
    bottom.rise = thick
    if bottom.chargeTab then Nudge(bottom.chargeTab.text, CHARGE_RISE + thick, ppu) end
end

local function SetLabel(face, text)
    if face.labelText == text then return end
    face.labelText = text
    face.label:SetText(text)
    PlaceText(face.label, TrinketMenu:PixelScale())
    face.pill:SetShown(text ~= "")
end

local function ChargeTab(face)
    local tab = face.chargeTab
    if tab then return tab end
    tab = CreateFrame("Frame", nil, face.over, "BackdropTemplate")
    local edge = 1 / TrinketMenu:PixelScale()
    tab:SetBackdrop({ bgFile = FLAT_TEXTURE, edgeFile = FLAT_TEXTURE, edgeSize = edge, insets = { left = edge, right = edge, top = edge, bottom = edge } })
    tab:SetBackdropColor(0, 0, 0, 0.72)
    tab.text = tab:CreateFontString(nil, "OVERLAY")
    TrinketMenu:Crisp(tab.text, CHARGE_SIZE, "BOTTOMRIGHT", face, "BOTTOMRIGHT", -4, CHARGE_RISE + face.rise, false)
    tab:SetPoint("TOPLEFT", tab.text, "TOPLEFT", -3, 2)
    tab:SetPoint("BOTTOMRIGHT", tab.text, "BOTTOMRIGHT", 3, -2)
    face.chargeTab = tab
    return tab
end

local function SetCharges(face, text, tone)
    local spent = tone == "spent"
    if face.spent ~= spent then
        face.spent = spent
        Shade(face)
    end
    if face.chargeText == text and face.chargeTone == tone then return end
    face.chargeText, face.chargeTone = text, tone
    if not text then
        if face.chargeTab then face.chargeTab:Hide() end
        return
    end
    local tab, color = ChargeTab(face), CHARGE_COLORS[tone]
    tab.text:SetText(text)
    tab.text:SetTextColor(color[1], color[2], color[3], 1)
    tab:SetBackdropBorderColor(color[1], color[2], color[3], 1)
    tab:Show()
end

local function TooltipCharges(reader, ...)
    local lines = COMPAT.TooltipLines(reader, ...)
    if not lines then return nil end
    for _, line in ipairs(lines) do
        local count = Model.ChargeLine(COMPAT.Plain(line.leftText), ITEM_SPELL_CHARGES, ITEM_SPELL_CHARGES_NONE)
        if count then return count end
    end
    return nil
end

local function PaintCharges(face, id, reader, ...)
    if not (id and Model.CHARGED[id]) then
        face.chargeID = nil
        SetCharges(face, nil)
        return
    end
    local copies, uses = COMPAT.ItemCounts(id)
    local charges = uses
    if copies ~= 1 then charges = TooltipCharges(reader, ...) end
    if charges == nil and face.chargeID == id then return end
    face.chargeID = id
    SetCharges(face, Model.ChargeLook(id, charges))
end

local function OnCooldownDone(cooldown)
    local face = cooldown.face
    TrinketMenu:Ready(face, face.cdStart, face.cdDuration)
end

local function Split(face, on)
    if face.split == on then return end
    face.split = on
    if on then
        face.texture:SetPoint("BOTTOMRIGHT", face, "BOTTOM", 0, 3)
        face.texture:SetTexCoord(0.07, 0.5, 0.07, 0.93)
        if not face.half then
            face.half = face:CreateTexture(nil, "ARTWORK")
            face.half:SetPoint("TOPLEFT", face, "TOP", 0, -3)
            face.half:SetPoint("BOTTOMRIGHT", -3, 3)
            face.half:SetTexCoord(0.5, 0.93, 0.07, 0.93)
            face.divider = face:CreateTexture(nil, "OVERLAY")
            face.divider:SetColorTexture(0, 0, 0, 1)
            face.divider:SetWidth(1)
            face.divider:SetPoint("TOP", face, "TOP", 0, -3)
            face.divider:SetPoint("BOTTOM", face, "BOTTOM", 0, 3)
        end
    else
        face.texture:SetPoint("BOTTOMRIGHT", -3, 3)
        face.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    if face.half then
        face.half:SetShown(on)
        face.divider:SetShown(on)
    end
end

function TrinketMenu:Dress(button, color, split)
    local face = CreateFrame("Frame", nil, button, "BackdropTemplate")
    face:SetAllPoints(button)
    button.face = face
    self.faces[#self.faces + 1] = face
    face.color, face.base, face.tint = color, color, color
    BarUtils:CreateBackdrop(face, color[1], color[2], color[3], 1, nil, nil, nil, nil, nil, 8, 1)

    face.glow = face:CreateTexture(nil, "BACKGROUND")
    face.glow:SetTexture(GLOW_TEXTURE)
    face.glow:SetBlendMode("ADD")
    face.glow:SetPoint("CENTER")
    face.glow:SetAlpha(GLOW_ALPHA)
    face.glow:SetVertexColor(color[1], color[2], color[3], 1)
    face.pulse = Pulse(face.glow, GLOW_ALPHA)
    face.waiting, face.cdStart, face.cdDuration = false, 0, 0
    face.spent = false
    face.rise = 0
    face.hovered, face.empty, face.dim, face.slot, face.size, face.comet, face.readyFor, face.unfold = false, false, false, false, false, false, false, false
    face.faded, face.squeeze, face.badgeTint = false, false, false

    local inset = face:CreateTexture(nil, "BORDER")
    inset:SetColorTexture(0, 0, 0, 1)
    inset:SetPoint("TOPLEFT", 2, -2)
    inset:SetPoint("BOTTOMRIGHT", -2, 2)

    face.texture = face:CreateTexture(nil, "ARTWORK")
    face.texture:SetPoint("TOPLEFT", 3, -3)
    Split(face, split == true)

    face.cooldown = CreateFrame("Cooldown", nil, face, "CooldownFrameTemplate")
    face.cooldown.face = face
    face.cooldown:SetAllPoints(face.texture)
    face.cooldown:SetFrameLevel(face:GetFrameLevel() + 1)
    face.cooldown:SetDrawEdge(false)
    face.cooldown:SetDrawBling(false)
    face.cooldown:SetHideCountdownNumbers(true)
    face.cooldown:SetSwipeColor(0, 0, 0, SWEEP_ALPHA)
    face.cooldown.noCooldownCount = true

    if not split and Tracker then
        face.numbers = Tracker:CreateNumbersFrame(face)
        face.numbers:SetIgnoreParentAlpha(false)
        face.numbers.noCooldownCount = true
        local text = face.numbers.text
        if text then
            text:ClearAllPoints()
            self:Crisp(text, math.floor(self.db.iconSize * NUMBER_RATIO + 0.5), "CENTER", face, "CENTER", 0, 0, false)
            text:SetTextColor(NUMBER_COLOR[1], NUMBER_COLOR[2], NUMBER_COLOR[3], 1)
            local plate = face.numbers:CreateTexture(nil, "ARTWORK")
            plate:SetColorTexture(0, 0, 0, NUMBER_PLATE_ALPHA)
            plate:SetPoint("TOPLEFT", text, "TOPLEFT", -3, 1)
            plate:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 3, -1)
            plate:Hide()
            face.numbersPlate = plate
        end
    end

    local over = CreateFrame("Frame", nil, face)
    over:SetAllPoints(face)
    over:SetFrameLevel(face:GetFrameLevel() + 4)
    face.over = over

    face.hotkey = over:CreateFontString(nil, "OVERLAY")
    self:Crisp(face.hotkey, HOTKEY_SIZE, "TOPLEFT", face, "TOPLEFT", 3, HOTKEY_DROP, false)
    face.hotkey:SetTextColor(HOTKEY_COLOR[1], HOTKEY_COLOR[2], HOTKEY_COLOR[3], 1)

    face.badge = CreateFrame("Frame", nil, over, "BackdropTemplate")
    face.badge:SetPoint("CENTER", face, "TOPRIGHT", -2, -2)
    BarUtils:CreateBackdrop(face.badge, WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3], 1, nil, nil, nil, nil, nil, 6, 1)
    face.badge.icon = face.badge:CreateTexture(nil, "ARTWORK")
    face.badge.icon:SetPoint("TOPLEFT", 2, -2)
    face.badge.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    face.badge.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    face.badge:Hide()

    face.label = over:CreateFontString(nil, "OVERLAY")
    self:Crisp(face.label, LABEL_SIZE, "BOTTOMLEFT", face, "BOTTOM", 0, 3, true)
    face.pill = over:CreateTexture(nil, "ARTWORK")
    face.pill:SetColorTexture(0, 0, 0, 0.62)
    face.pill:SetPoint("TOPLEFT", face.label, "TOPLEFT", -2, 1)
    face.pill:SetPoint("BOTTOMRIGHT", face.label, "BOTTOMRIGHT", 2, -1)
    face.pill:Hide()
    face.labelText = ""
    return face
end

local function SizeComet(face)
    local comet, size = face.comet, face.size
    if not comet or not size then return end
    local side = size - 2
    local moves = { { side, 0 }, { 0, -side }, { -side, 0 }, { 0, side } }
    for _, spark in ipairs(comet.sparks) do
        local spot = size * SPARK_RATIO * spark.scale
        spark:SetSize(spot, spot)
        for step, move in ipairs(spark.moves) do
            local offset = moves[(step - 1) % 4 + 1]
            move:SetOffset(offset[1], offset[2])
        end
    end
end

local function Comet(face)
    if face.comet then return face.comet end
    local comet = CreateFrame("Frame", nil, face.over)
    comet:SetAllPoints(face)
    comet:Hide()
    local lap = COMET_LAP * COMET_LAPS
    local fade = comet:CreateAnimationGroup()
    local fadeIn = fade:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(COMET_FADE_IN)
    fadeIn:SetOrder(1)
    local fadeOut = fade:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetStartDelay(lap - COMET_FADE_IN - COMET_FADE_OUT + SPARK_LAG * #SPARKS)
    fadeOut:SetDuration(COMET_FADE_OUT)
    fadeOut:SetOrder(2)
    fade:SetScript("OnFinished", function() StopComet(face) end)
    comet.fade = fade
    comet.sparks = {}
    for index, spec in ipairs(SPARKS) do
        local spark = comet:CreateTexture(nil, "OVERLAY")
        spark:SetTexture(SPARK_TEXTURE)
        spark:SetBlendMode("ADD")
        spark:SetVertexColor(SPARK_COLOR[1], SPARK_COLOR[2], SPARK_COLOR[3], COMET_ALPHA * spec[2])
        spark:SetPoint("CENTER", comet, "TOPLEFT", 1, -1)
        spark.scale = spec[1]
        local path = spark:CreateAnimationGroup()
        spark.path, spark.moves = path, {}
        for step = 1, COMET_LAPS * 4 do
            local move = path:CreateAnimation("Translation")
            move:SetDuration(COMET_LAP / 4)
            move:SetOrder(step)
            if step == 1 then move:SetStartDelay((index - 1) * SPARK_LAG) end
            spark.moves[step] = move
        end
        comet.sparks[index] = spark
    end
    face.comet = comet
    SizeComet(face)
    return comet
end

local function PlayComet(face)
    StopComet(face)
    local comet = Comet(face)
    comet:Show()
    for _, spark in ipairs(comet.sparks) do spark.path:Play() end
    comet.fade:Play()
end

local function SizeFace(face, size)
    face.glow:SetSize(size * GLOW_SCALE, size * GLOW_SCALE)
    local badge = math.floor(size * BADGE_RATIO + 0.5)
    face.badge:SetSize(badge, badge)
    if face.size ~= size then
        face.size = size
        SizeComet(face)
        local text = face.numbers and face.numbers.text
        if text and text.crisp then
            local units = math.floor(size * NUMBER_RATIO + 0.5)
            if text.crisp.units ~= units then
                text.crisp.units = units
                CrispFont(text, TrinketMenu:PixelScale())
            end
        end
    end
end

local function Step(group, kind, order, duration)
    local step = group:CreateAnimation(kind)
    step:SetOrder(order)
    step:SetDuration(duration)
    if duration > INSTANT then step:SetSmoothing("OUT") end
    return step
end

local function Spin(texture)
    local group = texture:CreateAnimationGroup()
    Step(group, "Rotation", 1, INSTANT):SetDegrees(-SPIN_DEGREES)
    Step(group, "Rotation", 2, OPEN_TIME):SetDegrees(SPIN_DEGREES)
    local grow = Step(group, "Scale", 2, OPEN_TIME)
    grow:SetScaleFrom(SPIN_SCALE, SPIN_SCALE)
    grow:SetScaleTo(1, 1)
    return group
end

local function OnDiamondShow(diamond)
    for _, spin in ipairs(diamond.spins) do
        spin:Stop()
        spin:Play()
    end
end

local function Unfold(face)
    local group = face:CreateAnimationGroup()
    group.from = Step(group, "Translation", 1, INSTANT)
    local hide = Step(group, "Alpha", 1, INSTANT)
    hide:SetFromAlpha(0)
    hide:SetToAlpha(0)
    group.move = Step(group, "Translation", 2, OPEN_TIME)
    local show = Step(group, "Alpha", 2, OPEN_TIME)
    show:SetFromAlpha(0)
    show:SetToAlpha(1)
    local grow = Step(group, "Scale", 2, OPEN_TIME)
    grow:SetScaleFrom(UNFOLD_SCALE, UNFOLD_SCALE)
    grow:SetScaleTo(1, 1)
    group.delayed = { group.move, show, grow }
    face.unfold = group
    return group
end

local function Stretch(plate)
    local group = plate:CreateAnimationGroup()
    group.scale = Step(group, "Scale", 1, OPEN_TIME)
    group.scale:SetScaleTo(1, 1)
    group.fade = Step(group, "Alpha", 1, OPEN_TIME)
    group.fade:SetFromAlpha(0)
    group.fade:SetToAlpha(1)
    plate.stretch = group
    return group
end

function TrinketMenu:PlayUnfold()
    local layout = self.layout
    if not layout then return end
    local size, step, count = layout.size, layout.size + layout.spacing, 0
    for key, button in pairs(self.buttons) do
        local offset = layout.offsets[key]
        if offset then
            count = count + 1
            local group = button.face.unfold or Unfold(button.face)
            if group.layout ~= layout then
                group.layout = layout
                local x, y = offset[1], offset[2]
                local delay = (math.abs(x) + math.abs(y)) / step * UNFOLD_STAGGER
                group.from:SetOffset(-x, -y)
                group.move:SetOffset(x, y)
                for _, part in ipairs(group.delayed) do part:SetStartDelay(delay) end
            end
            group:Stop()
            group:Play()
        end
    end
    local plate = self.plate
    local stretch = plate.stretch or Stretch(plate)
    if stretch.layout ~= layout then
        stretch.layout = layout
        local corner = PLATE_PAD + size / 2
        local seed = size + PLATE_PAD * 2
        stretch.scale:SetOrigin("TOPLEFT", corner, -corner)
        stretch.scale:SetScaleFrom(seed / (layout.width + PLATE_PAD * 2), seed / (layout.height + PLATE_PAD * 2))
        local span = OPEN_TIME + (count - 1) * UNFOLD_STAGGER
        stretch.scale:SetDuration(span)
        stretch.fade:SetDuration(span)
    end
    stretch:Stop()
    stretch:Play()
end

local function OnBarShow(bar)
    if bar:GetAttribute("collapse") then TrinketMenu:PlayUnfold() end
end

function TrinketMenu:Ripple()
    local diamond = self.diamond
    local ripple = diamond.ripple
    if not ripple then
        local ring = diamond.skin:CreateTexture(nil, "OVERLAY")
        ring:SetTexture(RING_TEXTURE)
        ring:SetBlendMode("ADD")
        ring:SetSize(DIAMOND_SIZE * 1.5, DIAMOND_SIZE * 1.5)
        ring:SetPoint("CENTER")
        ring:SetVertexColor(RIPPLE_COLOR[1], RIPPLE_COLOR[2], RIPPLE_COLOR[3], 1)
        ring:SetAlpha(0)
        ripple = ring:CreateAnimationGroup()
        local grow = Step(ripple, "Scale", 1, RIPPLE_TIME)
        grow:SetScaleFrom(0.6, 0.6)
        grow:SetScaleTo(2.2, 2.2)
        local fade = Step(ripple, "Alpha", 1, RIPPLE_TIME)
        fade:SetFromAlpha(0.8)
        fade:SetToAlpha(0)
        diamond.ripple = ripple
    end
    ripple:Stop()
    ripple:Play()
end

local function Fade(group, order, duration, from, to)
    local step = Step(group, "Alpha", order, duration)
    step:SetFromAlpha(from)
    step:SetToAlpha(to)
end

local function FlashDone(group)
    group:GetParent():Hide()
end

local function SwapNotices()
    local notices = SoundAlerter.Notices
    if notices and notices.ShowsSwaps and notices:ShowsSwaps() then return notices end
    return nil
end

function TrinketMenu:FlashWeapon(index)
    local diamond = self.diamond
    local flash = diamond.flash
    if not flash then
        flash = diamond.skin:CreateFontString(nil, "OVERLAY")
        self:Crisp(flash, FLASH_SIZE, "TOPLEFT", diamond, "BOTTOM", 0, -FLASH_GAP, true)
        flash:SetAlpha(0)
        flash:Hide()
        local group = flash:CreateAnimationGroup()
        group:SetToFinalAlpha(true)
        Fade(group, 1, FLASH_IN, 0, 1)
        Fade(group, 2, FLASH_HOLD, 1, 1)
        Fade(group, 3, FLASH_OUT, 1, 0)
        group:SetScript("OnFinished", FlashDone)
        flash.fade = group
        diamond.flash = flash
    end
    if flash.index ~= index then
        flash.index = index
        local color = WEAPON_COLORS[index]
        flash:SetText(Model.WEAPON_NAMES[index])
        flash:SetTextColor(color[1], color[2], color[3], 1)
        PlaceText(flash, self:PixelScale())
    end
    flash.fade:Stop()
    flash:Show()
    flash.fade:Play()
end

function TrinketMenu:Ready(face, start, duration)
    if not start or face.readyFor == start or start + duration > GetTime() + READY_SLACK then return end
    face.readyFor = start
    local diamond = self.diamond
    local target = Model.ReadyTarget(self.db.readyGlow, duration, (self.alpha or 1) < 1, self.bar:IsShown(), diamond and diamond:IsShown(), face.waiting)
    if target == "bar" then
        PlayComet(face)
    elseif target == "diamond" then
        self:Ripple()
    end
end

function TrinketMenu:CreateTrinketButton(slot)
    local button = CreateFrame("Button", BUTTON_NAMES[slot], self.bar, "SecureActionButtonTemplate")
    button:SetAttribute("type1", "item")
    button:SetAttribute("item", tostring(slot))
    button:RegisterForClicks("AnyUp", "AnyDown")
    button.slot = slot
    local face = self:Dress(button, TRINKET_COLOR)
    face.slot = slot
    face.cooldown:SetScript("OnCooldownDone", OnCooldownDone)
    self.controls:Attach(button, Kinds.trinket)
    return button
end

function TrinketMenu:CreateSetButton()
    local button = CreateFrame("Button", SET_NAME, self.bar)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    self:Dress(button, SET_COLOR, true)
    self.controls:Attach(button, Kinds.set)
    return button
end

function TrinketMenu:CreateGearButton()
    local button = CreateFrame("Button", GEAR_NAME, self.bar)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    self:Dress(button, GEAR_COLOR)
    self.controls:Attach(button, Kinds.gear)
    return button
end

function TrinketMenu:CreateWeaponButton()
    local button = CreateFrame("Button", WEAPON_NAME, self.bar, "SecureActionButtonTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type*", "macro")
    button:SetAttribute("*type2", "")
    button:SetAttribute("*type3", "item")
    button:SetAttribute("*item3", tostring(Model.MAIN_HAND))
    button:SetAttribute("weapon-worn", 2)
    button:RegisterForClicks("AnyUp")
    local face = self:Dress(button, WEAPON_COLORS[1])
    face.slot = Model.MAIN_HAND
    face.cooldown:SetScript("OnCooldownDone", OnCooldownDone)
    face.bang = face.over:CreateFontString(nil, "OVERLAY")
    self:Crisp(face.bang, BANG_SIZE, "BOTTOMRIGHT", face, "BOTTOMRIGHT", -2, 1, false)
    face.bang:SetTextColor(HOT_COLOR[1], HOT_COLOR[2], HOT_COLOR[3], 1)
    face.bang:SetText("!")
    face.bang:Hide()
    self.controls:Attach(button, Kinds.weapon)
    SecureHandlerWrapScript(button, "OnClick", self.bar, WEAPON_SNIPPET)
    SecureHandlerWrapScript(button, "OnMouseWheel", self.bar, WEAPON_WHEEL)
    return button
end

function TrinketMenu:CreateList()
    local list = CreateFrame("Frame", FLYOUT_NAME, UIParent, "BackdropTemplate")
    list:SetFrameStrata("DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    BarUtils:CreateBackdrop(list, LIST_EDGE[1], LIST_EDGE[2], LIST_EDGE[3], 1, BarUtils.BACKDROP_TEXTURES.Solid, 0.059, 0.071, 0.094, 0.92, 8, 2)
    list.notch = list:CreateTexture(nil, "BACKGROUND", nil, -8)
    list.notch:SetColorTexture(LIST_EDGE[1], LIST_EDGE[2], LIST_EDGE[3], 1)
    list.notch:SetSize(NOTCH_SIZE, NOTCH_SIZE)
    list.notch:SetRotation(math.rad(45))
    list:Hide()
    self.list = list
    self:PaintList()
    return list
end

function TrinketMenu:FillTrinket(button, item)
    local face = button.face
    button.itemID, button.bag, button.bagSlot, button.gearName, button.equipSlot, button.missing = item.id, item.bag, item.slot, nil, item.equipSlot, false
    face.texture:SetTexture(item.icon or UNKNOWN_ICON)
    face.texture:SetDesaturated(false)
    SetLabel(face, "")
    button.plain = TRINKET_COLOR
end

function TrinketMenu:CoolTrinket(button)
    local face = button.face
    ApplyCooldown(face, Model.Cooldown(COMPAT.ItemCooldown(button.itemID)))
    PaintCharges(face, button.itemID, "GetBagItem", button.bag, button.bagSlot)
end

function TrinketMenu:FillGear(button, set)
    local face = button.face
    button.itemID, button.gearName = nil, set.name
    face.texture:SetTexture(set.icon or UNKNOWN_ICON)
    face.texture:SetDesaturated(set.missing > 0)
    SetLabel(face, Model.GearLabel(set.name))
    button.plain = TRINKET_COLOR
    ApplyCooldown(face, nil)
    PaintCharges(face, nil)
end

function TrinketMenu:ConsumablesShown()
    return self.db.enabled and self.db.consumables and self.buttons ~= nil
end

function TrinketMenu:ConsumableState(key)
    local states = self.consumableStates
    local state = states[key]
    if not state then
        state = { key = key, ids = Model.Consumables().byKey[key].ids, list = {}, flyout = {}, signature = false, shown = false, pending = false, fresh = false }
        states[key] = state
    end
    return state
end

function TrinketMenu:ConsumableCounts()
    self:BagTrinkets()
    return self.consumableCounts
end

function TrinketMenu:ArmConsumables()
    if not self:ConsumablesShown() or InCombatLockdown() then return end
    self.consumablesDirty = false
    local counts, active = self:ConsumableCounts(), self.db.consumableActive
    for _, key in ipairs(Model.Consumables().keys) do
        local state, button = self:ConsumableState(key), self.buttons[key]
        if button then
            local chosen = Model.ResolveActive(active[key] or 0, state.ids, counts)
            local list, count, start = Model.CycleList(state.ids, counts, chosen, state.list)
            local signature = table.concat(list, ",") .. ":" .. start .. ":" .. chosen
            if signature ~= state.signature then
                local before = button:GetAttribute("cons-count") or 0
                state.signature = signature
                button:SetAttribute("cons-count", count)
                for index = 1, count do button:SetAttribute("cons-macro" .. index, Model.ConsumableMacro(list[index], key)) end
                for index = count + 1, before do button:SetAttribute("cons-macro" .. index, nil) end
                button:SetAttribute("cons-index", start)
                state.shown = count > 0 and list[start] or chosen
                button:SetAttribute("*macrotext1", Model.ConsumableMacro(state.shown, key))
                self.controls:Wheel(button)
            end
        end
    end
end

local function Pop(face)
    local group = face.pop
    if not group then
        group = face:CreateAnimationGroup()
        local grow = Step(group, "Scale", 1, POP_TIME)
        grow:SetScaleFrom(POP_SCALE, POP_SCALE)
        grow:SetScaleTo(1, 1)
        face.pop = group
    end
    group:Stop()
    group:Play()
end

function TrinketMenu:PaintConsumable(key)
    local state, button = self:ConsumableState(key), self.buttons[key]
    if not button then return end
    local face, counts = button.face, self:ConsumableCounts()
    local shown = state.shown or Model.ResolveActive(self.db.consumableActive[key] or 0, state.ids, counts)
    if face.shownID ~= shown then
        face.shownID = shown
        local _, icon = COMPAT.ItemBasics(shown)
        face.texture:SetTexture(icon or Model.Consumables().byKey[key].icon or UNKNOWN_ICON)
    end
    local count = counts[shown] or 0
    SetCharges(face, tostring(count), count > 0 and "plenty" or "spent")
    local pending = state.pending
    face.badge:SetShown(pending ~= false)
    if pending then
        local _, icon = COMPAT.ItemBasics(pending)
        face.badge.icon:SetTexture(icon or UNKNOWN_ICON)
    end
    SetWaiting(face, pending ~= false)
end

function TrinketMenu:PaintConsumables()
    for _, key in ipairs(Model.Consumables().keys) do self:PaintConsumable(key) end
end

function TrinketMenu:PickConsumable(key, id)
    local state = self:ConsumableState(key)
    if Fighting() then
        state.pending = id
        self:PaintConsumable(key)
        return
    end
    state.pending = false
    self:SetSetting("consumableActive." .. key, id)
    self:ArmConsumables()
    self:PaintConsumable(key)
end

function TrinketMenu:SettlePending()
    if not self.consumableStates then return end
    for key, state in pairs(self.consumableStates) do
        if state.pending then
            local id = state.pending
            state.pending = false
            self:SetSetting("consumableActive." .. key, id)
        end
    end
end

local function TurnConsumable(button)
    local menu = TrinketMenu
    local state = menu:ConsumableState(button.consKey)
    state.pending = false
    local id = state.list[button:GetAttribute("cons-index") or 1]
    if not id or id == state.shown then return end
    state.shown = id
    menu.db.consumableActive[button.consKey] = id
    Pop(button.face)
    ApplyCooldown(button.face, Model.Cooldown(COMPAT.ItemCooldown(id)))
end

function TrinketMenu:ConsumableTip(button)
    if not self.db.tooltips then return end
    local key = button.consKey
    local state = self:ConsumableState(key)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if state.shown then
        GameTooltip:SetItemByID(state.shown)
    else
        GameTooltip:AddLine(Model.Consumables().byKey[key].name)
    end
    if state.pending then
        GameTooltip:AddLine("Switches to " .. (COMPAT.ItemName(state.pending) or "your pick") .. " when combat ends", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
    GameTooltip:AddLine(self.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    GameTooltip:Show()
end

function TrinketMenu:ConsumableChoices(key)
    local state = self:ConsumableState(key)
    if not state.fresh then
        Model.ConsumableFlyout(state.ids, self:ConsumableCounts(), state.flyout)
        state.fresh = true
    end
    return state.flyout
end

function TrinketMenu:CreateConsumableButton(key)
    local button = CreateFrame("Button", CONSUMABLE_PREFIX .. key:sub(1, 1):upper() .. key:sub(2), self.bar, "SecureActionButtonTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type1", "macro")
    button:RegisterForClicks("AnyUp")
    button.consKey = key
    local face = self:Dress(button, CONSUMABLE_COLOR)
    face.slot = key
    face.cooldown:SetScript("OnCooldownDone", OnCooldownDone)
    self.controls:Attach(button, Kinds.consumable)
    SecureHandlerWrapScript(button, "OnMouseWheel", self.bar, CONSUMABLE_WHEEL)
    return button
end

function TrinketMenu:FillConsumable(button, entry)
    local face = button.face
    button.itemID, button.bag, button.bagSlot, button.gearName, button.equipSlot, button.missing = entry.id, nil, nil, nil, nil, entry.missing
    local _, icon = COMPAT.ItemBasics(entry.id)
    face.texture:SetTexture(icon or UNKNOWN_ICON)
    face.texture:SetDesaturated(entry.missing)
    SetLabel(face, "")
    button.plain = CONSUMABLE_COLOR
    face.chargeID = nil
    SetCharges(face, entry.missing and nil or tostring(entry.count), "plenty")
    if entry.missing then ApplyCooldown(face, nil) end
end

function TrinketMenu:PaintSetFace(face, index)
    local set = self.db.sets[index]
    local filled = Model.SetFilled(set)
    face.texture:SetTexture(filled and (ItemIcon(set[13]) or EMPTY_ICON) or UNKNOWN_ICON)
    face.half:SetTexture(filled and (ItemIcon(set[14]) or EMPTY_ICON) or UNKNOWN_ICON)
    face.texture:SetDesaturated(not filled)
    face.half:SetDesaturated(not filled)
    SetLabel(face, Model.SetLabel(index))
end

function TrinketMenu:FillSet(button, entry)
    local face = button.face
    button.itemID, button.gearName, button.missing, button.plain = nil, nil, false, TRINKET_COLOR
    self:PaintSetFace(face, entry.index)
    ApplyCooldown(face, nil)
    PaintCharges(face, nil)
end

function TrinketMenu:FillWeapon(button, entry, locked)
    self:FillTrinket(button, entry)
    local face = button.face
    if entry.pair then
        face.texture:SetTexture(ItemIcon(entry.id) or WEAPON_ICON)
        SetLabel(face, Model.WeaponLabel(entry.pair, face.size or 0))
        button.plain = WEAPON_COLORS[entry.pair]
    end
    face.texture:SetDesaturated(locked)
    ApplyCooldown(face, nil)
    PaintCharges(face, nil)
end

function TrinketMenu:WeaponChoices()
    local list = self.weaponFlyout
    if not list then
        self:BagTrinkets()
        list = { Model.WeaponFlyout(self.bagWeapons, self.db.weapons) }
        self.weaponFlyout = list
    end
    return list[1], list[2], list[3]
end

function TrinketMenu:TrinketTip(button)
    if not self.db.tooltips then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetInventoryItem("player", button.slot)
    GameTooltip:AddLine(SLOT_NAMES[button.slot], SLOT_MARK_COLOR[1], SLOT_MARK_COLOR[2], SLOT_MARK_COLOR[3])
    local incoming = self.swap:Incoming(button.slot)
    if incoming and incoming ~= self:Equipped()[button.slot] then
        GameTooltip:AddLine("Equips " .. (COMPAT.ItemName(incoming) or "a trinket") .. " when combat ends", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
    local picked = self.controls:Picked(button)
    if picked then
        GameTooltip:AddLine((COMPAT.ItemName(picked) or "Your pick") .. " goes on when you stop scrolling", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3], true)
    end
    GameTooltip:AddLine(self.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    GameTooltip:Show()
end

local function WeaponPairLine(index, pair, worn)
    local label = Model.WEAPON_NAMES[index] .. ": "
    if not Model.PairFilled(pair) then return label .. "not saved" end
    local text = label .. (COMPAT.ItemName(pair[16]) or "a weapon")
    if pair[17] then text = text .. " + " .. (COMPAT.ItemName(pair[17]) or "an off-hand") end
    return worn == index and (text .. " (worn)") or text
end

function TrinketMenu:WeaponTip(button)
    if not self.db.tooltips then return end
    local pairList = self.db.weapons
    local main, off = self:WornWeapons()
    local worn = Model.PairWorn(pairList, main, off)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Weapons")
    GameTooltip:AddLine(WeaponPairLine(1, pairList[1], worn), 1, 1, 1)
    GameTooltip:AddLine(WeaponPairLine(2, pairList[2], worn), 1, 1, 1)
    GameTooltip:AddLine(self.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    if Fighting() then
        GameTooltip:AddLine("Pairs can only change out of combat", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3], true)
    end
    GameTooltip:Show()
end

function TrinketMenu:SetLines(index)
    local set = self.db.sets[index]
    GameTooltip:AddLine("Trinket set " .. index)
    if Model.SetFilled(set) then
        GameTooltip:AddLine("Top: " .. (set[13] and COMPAT.ItemName(set[13]) or "empty"), 1, 1, 1)
        GameTooltip:AddLine("Bottom: " .. (set[14] and COMPAT.ItemName(set[14]) or "empty"), 1, 1, 1)
    else
        GameTooltip:AddLine("Empty", MUTED[1], MUTED[2], MUTED[3])
    end
end

function TrinketMenu:SetTip(button)
    if not self.db.tooltips then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    self:SetLines(self.db.activeSet)
    local waitingSet = self.swap:WaitingSet()
    if waitingSet then
        GameTooltip:AddLine("Equips set " .. waitingSet .. " when combat ends", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
    GameTooltip:AddLine(self.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    GameTooltip:Show()
end

function TrinketMenu:SetQueued()
    return self.swap:WaitingSet() ~= nil
end

function TrinketMenu:GearSetLines(name)
    local _, byName = self:GearSets()
    local set = byName[name]
    GameTooltip:AddLine(name or "Gear set")
    if not set then
        GameTooltip:AddLine("Not found on this character", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
        return
    end
    if set.equipped then GameTooltip:AddLine("Worn now", GEAR_COLOR[1], GEAR_COLOR[2], GEAR_COLOR[3]) end
    if set.missing > 0 then
        GameTooltip:AddLine(set.missing .. " of its items are not in your bags", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
end

local function GearLine(label, name, set)
    if not name then return label .. ": none" end
    if not set then return label .. ": " .. name .. " (not found)" end
    return label .. ": " .. name .. (set.equipped and " (worn)" or "")
end

function TrinketMenu:GearTip(button)
    if not self.db.tooltips then return end
    local db = self.db
    local _, byName = self:GearSets()
    local main, alt = Model.Named(db.gearMain), Model.Named(db.gearAlt)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Gear sets")
    GameTooltip:AddLine(GearLine("Main", main, byName[main]), 1, 1, 1)
    GameTooltip:AddLine(GearLine("Alternate", alt, byName[alt]), 1, 1, 1)
    if not main then
        GameTooltip:AddLine("Pick the sets in the Trinket Menu options", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
    local picked = self.controls:Picked(button)
    if picked then GameTooltip:AddLine("Picked: " .. picked, 1, 1, 1) end
    if self:GearQueued() then
        GameTooltip:AddLine("Equips " .. self.swap:WaitingGear() .. " when combat ends", WAIT_COLOR[1], WAIT_COLOR[2], WAIT_COLOR[3])
    end
    GameTooltip:AddLine(self.controls:Hint(button), MUTED[1], MUTED[2], MUTED[3], true)
    GameTooltip:Show()
end

local DOCK_LOOP = [[
    local state = STATE
    for index = 1, BAR:GetAttribute("docks") or 0 do
        local dock = BAR:GetFrameRef("dock" .. index)
        local rule = dock:GetAttribute(state == "on" and "ic" or "ooc")
        BODY
    end
]]

local function DockLoop(bar, state, body)
    return (DOCK_LOOP:gsub("BAR", bar):gsub("STATE", state):gsub("BODY", body))
end

local function AutoHide(bar)
    return bar .. ":RegisterAutoHide(" .. AUTOHIDE_DELAY .. ")\n"
        .. DockLoop(bar, bar .. ':GetAttribute("state-combat")', 'if rule == "main" then ' .. bar .. ":AddToAutoHide(dock) end")
end

local DIAMOND_SNIPPET = [[
    local bar = self:GetFrameRef("bar")
    bar:Show()
    if bar:GetAttribute("combat-open") and bar:GetAttribute("state-combat") == "on" then return end
]] .. AutoHide("bar")

local BAR_SHOW_SNIPPET = [[
    if self:GetAttribute("collapse") then self:GetFrameRef("diamond"):Hide() end
]] .. DockLoop("self", 'self:GetAttribute("state-combat")', 'if rule == "main" then dock:Show() end')

local BAR_HIDE_SNIPPET = [[
    if self:GetAttribute("collapse") then self:GetFrameRef("diamond"):Show() end
]] .. DockLoop("self", 'self:GetAttribute("state-combat")', 'if rule == "main" then dock:Hide() end')

local BAR_COMBAT_SNIPPET = DockLoop("self", "newstate", 'if rule == "shown" or (rule == "main" and self:IsShown()) then dock:Show() else dock:Hide() end') .. [[
    if not self:GetAttribute("collapse") or not self:GetAttribute("combat-open") then return end
    if newstate == "on" then
        self:UnregisterAutoHide()
        self:Show()
        return
    end
]] .. AutoHide("self")

function TrinketMenu:CreateDiamond()
    if not (SecureHandlerSetFrameRef and RegisterAutoHide and UnregisterAutoHide) then return end
    local bar = self.bar
    local diamond = CreateFrame("Frame", DIAMOND_NAME, UIParent, "SecureHandlerEnterLeaveTemplate")
    diamond:SetSize(DIAMOND_SIZE * 2, DIAMOND_SIZE * 2)
    diamond:SetFrameStrata("MEDIUM")
    diamond:EnableMouse(true)

    local skin = CreateFrame("Frame", nil, diamond)
    skin:SetAllPoints(diamond)
    diamond.skin = skin
    local function layer(level, texture, size, color, rotate)
        local region = skin:CreateTexture(nil, level)
        region:SetTexture(texture)
        region:SetSize(size, size)
        region:SetPoint("CENTER")
        region:SetVertexColor(color[1], color[2], color[3], 1)
        if rotate then region:SetRotation(math.rad(45)) end
        return region
    end
    diamond.spins = {
        Spin(layer("BORDER", FLAT_TEXTURE, DIAMOND_SIZE + 2, { 0, 0, 0 }, true)),
        Spin(layer("ARTWORK", FLAT_TEXTURE, DIAMOND_SIZE, SET_COLOR, true)),
    }
    diamond.fill = diamond.spins[2]:GetParent()
    diamond.tint = SET_COLOR
    local glow = layer("BACKGROUND", GLOW_TEXTURE, DIAMOND_SIZE * 3, WAIT_COLOR)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    diamond.pulse = Pulse(glow, 0)
    diamond.ripple = false
    diamond:HookScript("OnShow", OnDiamondShow)

    diamond:SetFrameRef("bar", bar)
    diamond:SetAttribute("_onenter", DIAMOND_SNIPPET)
    bar:SetFrameRef("diamond", diamond)
    bar:SetAttribute("_onshow", BAR_SHOW_SNIPPET)
    bar:SetAttribute("_onhide", BAR_HIDE_SNIPPET)
    bar:SetAttribute("_onstate-combat", BAR_COMBAT_SNIPPET)
    diamond:Hide()
    self.diamond = diamond
end

function TrinketMenu:PaintPlate(plate)
    local theme = self.look
    local bare = theme.bare and 1 or 0
    plate:SetBackdropColor(PLAIN.plate[1], PLAIN.plate[2], PLAIN.plate[3], PLAIN.plate[4] * bare)
    plate:SetBackdropBorderColor(1, 1, 1, 0.06 * bare)
    plate.skin:SetShown(not theme.bare)
    if not theme.bare then plate.skin:Paint(theme, 1 / self:PixelScale()) end
    for _, line in ipairs(plate.holder.dividers or {}) do
        line:SetColorTexture(DIVIDER_COLOR[1], DIVIDER_COLOR[2], DIVIDER_COLOR[3], self.dividerAlpha)
    end
end

function TrinketMenu:PaintList()
    local list = self.list
    if not list then return end
    list:SetBackdropColor(LIST_FILL[1], LIST_FILL[2], LIST_FILL[3], 0.92)
    list:SetBackdropBorderColor(LIST_EDGE[1], LIST_EDGE[2], LIST_EDGE[3], 1)
    list.notch:SetColorTexture(LIST_EDGE[1], LIST_EDGE[2], LIST_EDGE[3], 1)
end

function TrinketMenu:ApplyTheme()
    local theme = SA_BarTheme.Get(self.db.theme, PLAIN)
    if self.look == theme then return end
    self.look = theme
    local Fill = SA_BarTheme.Fill
    Fill(TRINKET_COLOR, theme.edge)
    Fill(CONSUMABLE_COLOR, theme.second)
    Fill(LIFT[TRINKET_COLOR], Lighten(TRINKET_COLOR, HOVER_LIFT))
    Fill(LIFT[CONSUMABLE_COLOR], Lighten(CONSUMABLE_COLOR, HOVER_LIFT))
    Fill(SPARK_COLOR, Lighten(TRINKET_COLOR, 0.55))
    Fill(LIST_EDGE, theme.line)
    Fill(LIST_FILL, theme.list or theme.plate)
    Fill(DIVIDER_COLOR, theme.key)
    self.dividerAlpha = theme.bare and DIVIDER_ALPHA or THEME_DIVIDER_ALPHA
    if not self.bar then return end
    self.controls:Reset()
    self:PaintList()
    for _, plate in ipairs(self.plates) do self:PaintPlate(plate) end
    for _, face in ipairs(self.faces) do
        face.tint = false
        Tint(face)
        if face.comet then
            for index, spark in ipairs(face.comet.sparks) do
                spark:SetVertexColor(SPARK_COLOR[1], SPARK_COLOR[2], SPARK_COLOR[3], COMET_ALPHA * SPARKS[index][2])
            end
        end
    end
end

local function MakePlate(holder)
    local plate = CreateFrame("Frame", nil, holder, "BackdropTemplate")
    plate:SetPoint("TOPLEFT", -PLATE_PAD, PLATE_PAD)
    plate:SetPoint("BOTTOMRIGHT", PLATE_PAD, -PLATE_PAD)
    plate:SetFrameLevel(holder:GetFrameLevel())
    BarUtils:CreateBackdrop(plate, 1, 1, 1, 0.06, BarUtils.BACKDROP_TEXTURES.Solid, 0.04, 0.05, 0.07, 0.72, 8, 2)
    plate.stretch = false
    plate.holder, plate.skin = holder, SA_BarTheme.Skin(plate)
    TrinketMenu.plates[#TrinketMenu.plates + 1] = plate
    TrinketMenu:PaintPlate(plate)
    return plate
end

function TrinketMenu:Build()
    if self.bar then return end
    local template = SecureHandlerSetFrameRef and "SecureHandlerShowHideTemplate,SecureHandlerStateTemplate" or nil
    local bar = CreateFrame("Frame", BAR_NAME, UIParent, template)
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:SetClampRectInsets(-PLATE_PAD, PLATE_PAD, PLATE_PAD, -PLATE_PAD)
    bar:Hide()
    self.bar = bar
    self.crispTexts = {}

    self.plate = MakePlate(bar)
    self.holders[1] = bar
    bar.orientation, bar.size = self.db.orientation, self.db.iconSize
    bar:HookScript("OnShow", OnBarShow)

    self.buttons = {
        [13] = self:CreateTrinketButton(13),
        [14] = self:CreateTrinketButton(14),
        set = self:CreateSetButton(),
        gear = self:CreateGearButton(),
    }
    if template and SecureHandlerWrapScript then self.buttons.weapon = self:CreateWeaponButton() end
    self.spot = self.screen:Add(self.bar, { name = "Trinket Menu", store = BarUtils.Keys(function() return TrinketMenu.db end, ""), x = DEFAULT_X, y = DEFAULT_Y })
    if template then self:CreateDiamond() end

    self.driver = CreateFrame("Frame")
    self.combatDriven = false
end

function TrinketMenu:PlaceDividers(holder, list, size, horizontal)
    local lines = holder.dividers
    if not lines then
        lines = {}
        holder.dividers = lines
    end
    local pixel = 1 / self:PixelScale()
    for index, along in ipairs(list) do
        local line = lines[index]
        if not line then
            line = holder:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(DIVIDER_COLOR[1], DIVIDER_COLOR[2], DIVIDER_COLOR[3], self.dividerAlpha)
            lines[index] = line
        end
        line:ClearAllPoints()
        if horizontal then
            line:SetSize(pixel, size)
            line:SetPoint("TOPLEFT", holder, "TOPLEFT", along, 0)
        else
            line:SetSize(size, pixel)
            line:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -along)
        end
        line:Show()
    end
    for index = #list + 1, #lines do lines[index]:Hide() end
end

function TrinketMenu:LayoutHolder(holder, segments, orientation, size)
    local spacing = self.db.spacing
    local offsets, width, height, dividers = Model.Layout(orientation, size, spacing, segments)
    holder:SetSize(width, height)
    holder.orientation, holder.size = orientation, size
    self:PlaceDividers(holder, dividers, size, orientation == "horizontal")
    local placed = self.placed
    for _, keys in ipairs(segments) do
        for _, key in ipairs(keys) do
            local button, offset = self.buttons[key], offsets[key]
            if button.holder ~= holder then
                button:SetParent(holder)
                button.holder = holder
            end
            button:ClearAllPoints()
            button:SetSize(size, size)
            SizeFace(button.face, size)
            button:SetPoint("TOPLEFT", holder, "TOPLEFT", offset[1], offset[2])
            button:Show()
            placed[key] = true
        end
    end
    return offsets, width, height
end

function TrinketMenu:Dock(name)
    local dock = self.docks[name]
    if dock then return dock end
    dock = CreateFrame("Frame", DOCK_PREFIX .. DOCK_NAMES[name]:gsub("%W", ""), UIParent, "SecureHandlerShowHideTemplate")
    dock:SetFrameStrata("MEDIUM")
    dock:SetClampRectInsets(-PLATE_PAD, PLATE_PAD, PLATE_PAD, -PLATE_PAD)
    dock:SetSize(1, 1)
    dock:Hide()
    dock.plate = MakePlate(dock)
    dock.plate:SetShown(name ~= "kit")
    dock.group = name
    dock.used = false
    self.docks[name] = dock
    return dock
end

function TrinketMenu:UseDock(dock, used)
    if dock.used == used then return end
    dock.used = used
    if used then
        local name = dock.group
        local home = dbDefaults.profile.trinketMenu.groups[name]
        dock.spot = self.screen:Add(dock, { name = "Trinket Menu: " .. DOCK_NAMES[name], store = BarUtils.Keys(function() return TrinketMenu.db.groups[name] end, ""), x = home.PositionX, y = home.PositionY })
    else
        self.screen:Remove(dock.spot)
        dock.spot = nil
        dock:Hide()
    end
end

function TrinketMenu:ApplyDocks(own)
    local db, bar, holders = self.db, self.bar, self.holders
    local unlocked, split, used = not db.locked, false, 0
    for index = #holders, 2, -1 do holders[index] = nil end
    for _, name in ipairs(Model.GROUPS) do
        local group, keys = db.groups[name], own[name]
        local wanted = db.enabled and (keys ~= nil or (name == "kit" and db.kitStrip and Model.Own(db.groups, "kit")))
        local dock = wanted and self:Dock(name) or self.docks[name]
        if dock then self:UseDock(dock, wanted) end
        if wanted then
            used = used + 1
            holders[#holders + 1] = dock
            if keys then self:LayoutHolder(dock, { keys }, group.orientation, group.size) end
            dock:SetAttribute("ooc", unlocked and "shown" or group.ooc)
            dock:SetAttribute("ic", unlocked and "shown" or group.ic)
            dock:SetAlpha(self.alpha or 1)
            bar:SetFrameRef("dock" .. used, dock)
            dock.spot:Place()
            split = split or (not unlocked and group.ooc ~= group.ic)
        end
    end
    bar:SetAttribute("docks", used)
    return split
end

function TrinketMenu:ShowDocks()
    local open = self.bar:IsShown()
    for index = 2, #self.holders do
        local dock = self.holders[index]
        local rule = dock:GetAttribute("ooc")
        dock:SetShown(rule == "shown" or (rule == "main" and open))
    end
end

function TrinketMenu:KitShown()
    local db, bar = self.db, self.bar
    return db ~= nil and db.enabled == true and db.kitStrip == true and bar ~= nil, bar
end

function TrinketMenu:WatchKit(refresh)
    self.kitRefresh = refresh
end

function TrinketMenu:MountKit(strip, count, gap)
    local group = self.db.groups.kit
    local size, horizontal = group.size, group.orientation == "horizontal"
    local length = math.max(size, count * (size + gap) - gap)
    local width, height = size, length
    if horizontal then width, height = length, size end
    strip:SetSize(width, height)
    strip:ClearAllPoints()
    local dock = self.docks and self.docks.kit
    if dock and dock.used then
        if strip:GetParent() ~= dock then strip:SetParent(dock) end
        strip:SetPoint("TOPLEFT", dock, "TOPLEFT", 0, 0)
        dock.plate:SetShown(count > 0)
        if not InCombatLockdown() then dock:SetSize(width, height) end
    else
        if strip:GetParent() ~= self.bar then strip:SetParent(self.bar) end
        strip:SetPoint("TOPLEFT", self.bar, "BOTTOMLEFT", 0, -KIT_DROP)
    end
    return size, horizontal
end

function TrinketMenu:ApplyLayout()
    local db, bar, diamond = self.db, self.bar, self.diamond
    local size = db.iconSize
    if self:ConsumablesShown() then
        for _, key in ipairs(Model.Consumables().keys) do
            if not self.buttons[key] then self.buttons[key] = self:CreateConsumableButton(key) end
        end
    end
    local main, own = Model.Segments(db, self:GearShown(), self:WeaponShown())
    if not diamond then
        for _, name in ipairs(Model.GROUPS) do
            if own[name] then
                main[#main + 1] = own[name]
                own[name] = nil
            end
        end
    end
    wipe(self.placed)
    local offsets, width, height = self:LayoutHolder(bar, main, db.orientation, size)
    self:MarkSlots()
    self.layout = { offsets = offsets, width = width, height = height, size = size, spacing = db.spacing }
    local split = diamond ~= nil and self:ApplyDocks(own)
    for key, button in pairs(self.buttons) do
        if not self.placed[key] then button:Hide() end
    end
    self:ArmWeapon()
    self:ArmConsumables()
    self.spot:Place()
    self.screen:SetLocked(db.locked, db.enabled)

    local collapse = db.enabled and db.collapse and db.locked and diamond ~= nil
    if diamond then
        bar:SetAttribute("collapse", collapse)
        UnregisterAutoHide(bar)
        diamond:ClearAllPoints()
        diamond:SetPoint("CENTER", bar, "TOPLEFT", size / 2, -size / 2)
        local open = collapse and db.combatOpen
        self:DriveCombat(open, RegisterStateDriver ~= nil and (open or split))
    end
    if not db.enabled then
        bar:Hide()
        if diamond then diamond:Hide() end
    elseif collapse then
        bar:Hide()
        diamond:Show()
    else
        bar:Show()
        if diamond then diamond:Hide() end
    end
    self:ShowDocks()
    if self.kitRefresh then self.kitRefresh() end
end

function TrinketMenu:DriveCombat(open, needed)
    local bar = self.bar
    bar:SetAttribute("combat-open", open)
    if needed == self.combatDriven then return end
    self.combatDriven = needed
    if needed then
        RegisterStateDriver(bar, "combat", "[combat] on; off")
    elseif UnregisterStateDriver then
        UnregisterStateDriver(bar, "combat")
    end
end

local function Busy(menu)
    if menu.controls.shown then return true end
    local holders = menu.holders
    for index = 1, #holders do
        local holder = holders[index]
        if holder:IsShown() and holder:IsMouseOver() then return true end
    end
    return false
end

local function FadeStep(driver)
    local menu = TrinketMenu
    if Busy(menu) then
        driver:SetScript("OnUpdate", nil)
        menu:SetBarAlpha(1)
        menu:Rest()
        return
    end
    local db = menu.db
    local target = db.fadeAlpha
    local alpha = Model.IdleAlpha(true, GetTime() - menu.idleSince, db.fadeDelay, target)
    menu:SetBarAlpha(alpha)
    if alpha == target then driver:SetScript("OnUpdate", nil) end
end

local function IdleReached()
    local menu = TrinketMenu
    menu.idleTicket = nil
    if not menu.fadeOn then return end
    if Busy(menu) then
        menu:Rest()
        return
    end
    menu.idleSince = GetTime() - menu.db.fadeDelay
    menu.driver:SetScript("OnUpdate", FadeStep)
end

function TrinketMenu:CancelIdle()
    local ticket = self.idleTicket
    if ticket then
        ticket:Cancel()
        self.idleTicket = nil
    end
end

function TrinketMenu:SetBarAlpha(alpha)
    if self.alpha == alpha then return end
    self.alpha = alpha
    local holders = self.holders
    for index = 1, #holders do holders[index]:SetAlpha(alpha) end
end

function TrinketMenu:Wake()
    if not self.fadeOn then return end
    self:CancelIdle()
    self.driver:SetScript("OnUpdate", nil)
    self:SetBarAlpha(1)
end

function TrinketMenu:Rest()
    if not self.fadeOn then return end
    self:CancelIdle()
    self.idleSince = GetTime()
    self.idleTicket = C_Timer.NewTimer(self.db.fadeDelay, IdleReached)
end

function TrinketMenu:ApplyFade()
    local db = self.db
    self.fadeOn = db.enabled and db.fade and db.locked
    if self.fadeOn then
        self:Rest()
    else
        self:CancelIdle()
        self.driver:SetScript("OnUpdate", nil)
        self:SetBarAlpha(1)
    end
end

local function TintBadge(face, tint)
    if face.badgeTint == tint then return end
    face.badgeTint = tint
    face.badge:SetBackdropBorderColor(tint[1], tint[2], tint[3], 1)
end

function TrinketMenu:PaintTrinket(slot)
    local button = self.buttons[slot]
    local face = button.face
    local id, icon = COMPAT.InventoryItem(slot)
    face.texture:SetTexture(icon or EMPTY_ICON)
    local empty = icon == nil
    if face.empty ~= empty then
        face.empty = empty
        SetBase(face, empty and EMPTY_COLOR or TRINKET_COLOR)
        Shade(face)
    end
    local incoming = self.swap:Incoming(slot)
    local waiting = incoming ~= nil and incoming ~= id
    local picked = self.controls:Picked(button)
    local badge = picked or waiting and incoming
    face.badge:SetShown(badge and true or false)
    if badge then
        face.badge.icon:SetTexture(ItemIcon(badge) or UNKNOWN_ICON)
        TintBadge(face, picked and WHITE or WAIT_COLOR)
    end
    SetWaiting(face, waiting)
    return waiting
end

function TrinketMenu:PaintSet()
    local face = self.buttons.set.face
    self:PaintSetFace(face, self.db.activeSet)
    SetWaiting(face, self:SetQueued())
end

function TrinketMenu:Paint()
    if not self.bar then return end
    local anyWaiting = false
    for _, slot in ipairs(Model.SLOTS) do
        if self:PaintTrinket(slot) then anyWaiting = true end
    end
    self:PaintSet()

    if self:GearShown() then self:PaintGear() else self.gearLast = nil end
    if self:WeaponShown() then self:PaintWeapon() else self.weaponLast = nil end
    if self:ConsumablesShown() then self:PaintConsumables() end

    if self.diamond then
        local diamond = self.diamond
        TogglePulse(diamond.pulse, anyWaiting or self:GearQueued())
        local tint = self.weaponWorn == 1 and self:WeaponShown() and DPS_DIAMOND or SET_COLOR
        if diamond.tint ~= tint then
            diamond.tint = tint
            diamond.fill:SetVertexColor(tint[1], tint[2], tint[3], 1)
        end
    end
end

function TrinketMenu:PaintGear()
    local face = self.buttons.gear.face
    local sets, byName = self:GearSets()
    local db, waiting, wearing = self.db, self.swap:WaitingGear(), self:WearingGear()
    if wearing then
        local notices = self.gearLast and self.gearLast ~= wearing and SwapNotices()
        if notices then
            local worn = byName[wearing]
            notices:Swapped("gear", worn and worn.icon or UNKNOWN_ICON, wearing, SET_COLOR)
        end
        self.gearLast = wearing
    end
    local set = Model.GearWorn(sets, db.gearMain, db.gearAlt)
    face.texture:SetTexture(set and set.icon or UNKNOWN_ICON)
    face.texture:SetDesaturated(not (set and set.equipped))
    SetLabel(face, set and Model.GearLabel(set.name) or "?")

    local queued = self:GearQueued()
    local picked = self.controls:Picked(self.buttons.gear)
    local target = picked or waiting or Model.GearTarget(db.gearMain, db.gearAlt, wearing, waiting)
    local badged = picked ~= nil or (target ~= nil and not (set and set.equipped and set.name == target))
    face.badge:SetShown(badged)
    if badged then
        local incoming = byName[target]
        face.badge.icon:SetTexture(incoming and incoming.icon or UNKNOWN_ICON)
        TintBadge(face, picked and WHITE or queued and WAIT_COLOR or GEAR_COLOR)
    end
    SetWaiting(face, queued)
end

local function Squeeze(face)
    local group = face.squeeze
    if not group then
        group = face:CreateAnimationGroup()
        local narrow = Step(group, "Scale", 1, SQUEEZE_TIME)
        narrow:SetScaleFrom(SQUEEZE_SCALE, 1)
        narrow:SetScaleTo(1, 1)
        face.squeeze = group
    end
    group:Stop()
    group:Play()
end

function TrinketMenu:PaintWeapon()
    local face = self.buttons.weapon.face
    local pairList = self.db.weapons
    local main, off = self:WornWeapons()
    local _, icon = COMPAT.InventoryItem(Model.MAIN_HAND)
    self:BagTrinkets()
    local state, worn, nextIndex = Model.WeaponState(pairList, main, off, self.owned)
    self.weaponWorn = worn
    local saved = state ~= "unsaved"
    face.texture:SetTexture(saved and icon or WEAPON_ICON)
    face.empty, face.faded = not saved, state == "other" or state == "missing"
    face.bang:SetShown(state == "missing")
    if worn then
        SetBase(face, WEAPON_COLORS[worn])
        SetLabel(face, Model.WeaponLabel(worn, self.db.iconSize))
        if self.weaponLast and self.weaponLast ~= worn then
            local notices = SwapNotices()
            if notices and self.swap:WaitingGear() == nil then
                notices:Swapped("weapon", icon, WEAPON_SWAP_TEXT[worn], WEAPON_COLORS[worn])
            end
            local diamond = self.diamond
            if self.bar:IsShown() then
                Squeeze(face)
            elseif not notices and diamond and diamond:IsShown() then
                self:FlashWeapon(worn)
            end
        end
        self.weaponLast = worn
    else
        SetBase(face, EMPTY_COLOR)
        SetLabel(face, saved and "?" or "SET")
    end
    if state == "other" then
        nextIndex = 3 - (self.buttons.weapon:GetAttribute("weapon-worn") or 2)
        if not Model.PairFilled(pairList[nextIndex]) then nextIndex = nil end
    end
    local badge = nextIndex and ItemIcon(pairList[nextIndex][16])
    face.badge:SetShown(badge ~= nil)
    if nextIndex then
        TintBadge(face, WEAPON_COLORS[nextIndex])
        if badge then face.badge.icon:SetTexture(badge) end
    end
    Shade(face)
    self:PaintHue(face, self.db.weaponHue and worn or nil)
end

function TrinketMenu:PaintHue(face, worn)
    local hue = worn and WEAPON_HUES[worn]
    if face.hueColor == (hue or false) then return end
    face.hueColor = hue or false
    if not hue then
        if face.hue then face.hue:Hide() end
        return
    end
    if not face.hue then
        face.hue = face:CreateTexture(nil, "ARTWORK", nil, 2)
        face.hue:SetAllPoints(face.texture)
        face.hue:SetTexture(FLAT_TEXTURE)
    end
    face.hue:SetVertexColor(hue[1], hue[2], hue[3], HUE_ALPHA)
    face.hue:Show()
end

function TrinketMenu:PaintCooldowns()
    if not self.bar then return end
    for _, slot in ipairs(Model.SLOTS) do
        local start, duration = Model.Cooldown(COMPAT.InventoryCooldown(slot))
        local face = self.buttons[slot].face
        ApplyCooldown(face, start, duration)
        PaintCharges(face, COMPAT.InventoryItemID(slot), "GetInventoryItem", "player", slot)
    end
    if self:WeaponShown() then
        local start, duration = Model.Cooldown(COMPAT.InventoryCooldown(Model.MAIN_HAND))
        ApplyCooldown(self.buttons.weapon.face, start, duration)
    end
    if self:ConsumablesShown() then
        for _, key in ipairs(Model.Consumables().keys) do
            local state, button = self.consumableStates[key], self.buttons[key]
            if state and state.shown and button then ApplyCooldown(button.face, Model.Cooldown(COMPAT.ItemCooldown(state.shown))) end
        end
    end
    self.controls:Cool()
end

function TrinketMenu:PaintHotkeys()
    if not self.bar then return end
    for key, button in pairs(self.buttons) do
        local face = button.face
        local text = SA_Actions.ShortKey(GetBindingKey(BINDINGS[key]))
        if face.hotkeyText ~= text then
            face.hotkeyText = text
            face.hotkey:SetText(text)
        end
    end
end

local function HideNumbers(face, hide)
    if not face.numbers then return end
    face.numbers:SetHideCountdownNumbers(hide)
    face.numbersHidden = hide
    ShowPlate(face)
end

function TrinketMenu:PaintNumbers()
    local hide = not self.db.cooldownNumbers
    for key, button in pairs(self.buttons) do
        if key ~= "set" and key ~= "gear" then HideNumbers(button.face, hide) end
    end
    for _, button in ipairs(self.controls.tiles) do HideNumbers(button.face, hide) end
end

local SET_ENTRIES = {}
for index = 1, Model.SET_COUNT do SET_ENTRIES[index] = { index = index } end

local function ItemKey(entry)
    return entry.id
end

Kinds.trinket = {
    secure = true, pause = true, key = ItemKey,
    verb = "use", middleVerb = "swap top and bottom", tileVerb = "equip",
    title = function(button) return SLOT_NAMES[button.slot] end,
    choices = function() return TrinketMenu:FlyoutItems() end,
    home = function(button) return COMPAT.InventoryItemID(button.slot) end,
    current = function(button) return TrinketMenu.swap:Incoming(button.slot) or COMPAT.InventoryItemID(button.slot) end,
    choose = function(button, id)
        local swap, slot = TrinketMenu.swap, button.slot
        if id ~= COMPAT.InventoryItemID(slot) or swap:Incoming(slot) then swap:Pick(slot, id) end
    end,
    middle = function() TrinketMenu.swap:SwapSlots() end,
    actions = { { text = "Swap top and bottom", run = function() TrinketMenu.swap:SwapSlots() end } },
    fill = function(tile, entry)
        TrinketMenu:FillTrinket(tile, entry)
        TrinketMenu:CoolTrinket(tile)
    end,
    cool = function(tile) TrinketMenu:CoolTrinket(tile) end,
    paint = function(button) TrinketMenu:PaintTrinket(button.slot) end,
    tip = function(button) TrinketMenu:TrinketTip(button) end,
    describe = function(tile) GameTooltip:SetBagItem(tile.bag, tile.bagSlot) end,
}

local function SaveActiveSet()
    TrinketMenu:SaveSet(TrinketMenu.db.activeSet)
end

Kinds.set = {
    verb = "equip", tileVerb = "equip", split = true,
    key = function(entry) return entry.index end,
    choices = function() return SET_ENTRIES end,
    current = function() return TrinketMenu.db.activeSet end,
    keep = function(_, index) TrinketMenu.db.activeSet = index end,
    choose = function(_, index)
        TrinketMenu.db.activeSet = index
        TrinketMenu:ApplySet(index)
    end,
    click = function() TrinketMenu:ApplySet(TrinketMenu.db.activeSet) end,
    save = SaveActiveSet,
    actions = { { text = function() return "Save as set " .. TrinketMenu.db.activeSet end, run = SaveActiveSet } },
    fill = function(tile, entry) TrinketMenu:FillSet(tile, entry) end,
    paint = function() TrinketMenu:PaintSet() end,
    tip = function(button) TrinketMenu:SetTip(button) end,
    describe = function(tile) TrinketMenu:SetLines(tile.entry.index) end,
}

Kinds.gear = {
    verb = "switch main and alternate", pickVerb = "wear the picked set", tileVerb = "equip",
    key = function(entry) return entry.name end,
    choices = function() return (TrinketMenu:GearSets()) end,
    current = function()
        local waiting = TrinketMenu.swap:WaitingGear()
        if waiting then return waiting end
        for _, set in ipairs((TrinketMenu:GearSets())) do
            if set.equipped then return set.name end
        end
        return nil
    end,
    choose = function(_, name) TrinketMenu.swap:WearGear(name) end,
    click = function(_, name)
        if name then TrinketMenu.swap:WearGear(name) else TrinketMenu:ToggleGear() end
    end,
    none = function() TrinketMenu.addon:Print("You have no equipment sets yet. Make them in the character panel.") end,
    fill = function(tile, entry) TrinketMenu:FillGear(tile, entry) end,
    paint = function()
        if TrinketMenu:GearShown() then TrinketMenu:PaintGear() end
    end,
    tip = function(button) TrinketMenu:GearTip(button) end,
    describe = function(tile) TrinketMenu:GearSetLines(tile.gearName) end,
}

Kinds.weapon = {
    secure = true, combatLock = true,
    verb = "switch", middleVerb = "use the main-hand effect", tileVerb = "equip",
    key = function(entry) return entry.pair and -entry.pair or entry.id end,
    choices = function() return TrinketMenu:WeaponChoices() end,
    rolls = function() return TrinketMenu:PairsSaved() end,
    current = function()
        local worn = Model.PairWorn(TrinketMenu.db.weapons, TrinketMenu:WornWeapons())
        return worn and -worn or nil
    end,
    turned = function(button) Pop(button.face.badge) end,
    choose = function(_, _, entry)
        if entry.pair then TrinketMenu:WearPair(entry.pair) else COMPAT.EquipItem(entry.id, entry.equipSlot) end
    end,
    click = function() TrinketMenu:WeaponClicked() end,
    save = function() TrinketMenu:SaveWeapon() end,
    actions = {
        { text = "Save as " .. Model.WEAPON_NAMES[1], run = function() TrinketMenu:SaveWeapon(1) end },
        { text = "Save as " .. Model.WEAPON_NAMES[2], run = function() TrinketMenu:SaveWeapon(2) end },
    },
    refuse = function() TrinketMenu.addon:Print("In combat, click the weapon button itself to switch. This list works again after combat.") end,
    fill = function(tile, entry, locked) TrinketMenu:FillWeapon(tile, entry, locked) end,
    paint = function()
        if TrinketMenu:WeaponShown() then TrinketMenu:PaintWeapon() end
    end,
    tip = function(button) TrinketMenu:WeaponTip(button) end,
    describe = function(tile)
        local pair = tile.entry.pair
        if pair then
            GameTooltip:AddLine(WeaponPairLine(pair, TrinketMenu.db.weapons[pair], nil))
        else
            GameTooltip:SetBagItem(tile.bag, tile.bagSlot)
        end
    end,
}

local function CoolConsumable(tile)
    if not tile.missing then ApplyCooldown(tile.face, Model.Cooldown(COMPAT.ItemCooldown(tile.itemID))) end
end

Kinds.consumable = {
    secure = true, key = ItemKey, verb = "use", tileVerb = "show on the bar",
    choices = function(button) return TrinketMenu:ConsumableChoices(button.consKey) end,
    rolls = function(button) return (button:GetAttribute("cons-count") or 0) > 1 end,
    current = function(button)
        local state = TrinketMenu:ConsumableState(button.consKey)
        return state.pending or state.shown
    end,
    turned = TurnConsumable,
    choose = function(button, id) TrinketMenu:PickConsumable(button.consKey, id) end,
    fill = function(tile, entry)
        TrinketMenu:FillConsumable(tile, entry)
        CoolConsumable(tile)
    end,
    cool = CoolConsumable,
    paint = function(button) TrinketMenu:PaintConsumable(button.consKey) end,
    tip = function(button) TrinketMenu:ConsumableTip(button) end,
    describe = function(tile) GameTooltip:SetItemByID(tile.itemID) end,
}

local Host = {
    fighting = Fighting,
    now = GetTime,
    after = function(delay, fn) C_Timer.After(delay, fn) end,
}

function Host.hovers()
    return TrinketMenu.db.enabled and TrinketMenu.db.flyout
end

function Host.enter(button)
    Hover(button, true)
    TrinketMenu:Wake()
end

function Host.leave(button)
    Hover(button, false)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    TrinketMenu:Rest()
end

function Host.rest()
    TrinketMenu:Rest()
end

function Host.retip(button)
    if GameTooltip:IsOwned(button) then button.kind.tip(button) end
end

function Host.size(button)
    local holder = button.holder or TrinketMenu.bar
    return holder.size or TrinketMenu.db.iconSize, (holder.orientation or TrinketMenu.db.orientation) ~= "horizontal"
end

function Host.list()
    return TrinketMenu:CreateList()
end

function Host.pinned(list, on)
    local edge = on and WHITE or LIST_EDGE
    list:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
end

local function OnTileEnter(tile)
    local menu = TrinketMenu
    Host.enter(tile)
    if not menu.db.tooltips then return end
    local controls = menu.controls
    local kind = controls.owner.kind
    GameTooltip:SetOwner(tile, "ANCHOR_RIGHT")
    kind.describe(tile)
    local hint = "Click: " .. kind.tileVerb
    if controls.locked then
        hint = "Locked in combat. Click the weapon button itself to switch."
    elseif Fighting() then
        hint = hint .. " when combat ends"
    end
    GameTooltip:AddLine(hint, MUTED[1], MUTED[2], MUTED[3], true)
    GameTooltip:Show()
end

function Host.tile(list)
    local tile = CreateFrame("Button", nil, list)
    tile:RegisterForClicks("LeftButtonUp")
    TrinketMenu:Dress(tile, TRINKET_COLOR)
    if not TrinketMenu.db.cooldownNumbers then HideNumbers(tile.face, true) end
    tile:SetScript("OnEnter", OnTileEnter)
    tile:SetScript("OnLeave", Host.leave)
    return tile
end

function Host.resize(tile, size, split)
    tile:SetSize(size, size)
    SizeFace(tile.face, size)
    Split(tile.face, split)
end

function Host.mark(tile, on)
    SetBase(tile.face, on and MARK_COLOR or tile.plain)
end

local function OnActionEnter(action)
    action.text:SetTextColor(MARK_COLOR[1], MARK_COLOR[2], MARK_COLOR[3], 1)
    TrinketMenu:Wake()
end

local function OnActionLeave(action)
    action.text:SetTextColor(1, 1, 1, 1)
    TrinketMenu:Rest()
end

function Host.action(list)
    local action = CreateFrame("Button", nil, list)
    local fill = action:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(action)
    fill:SetColorTexture(1, 1, 1, 0.08)
    action.text = action:CreateFontString(nil, "OVERLAY")
    TrinketMenu:Crisp(action.text, LABEL_SIZE, "LEFT", action, "LEFT", ACTION_PAD, 0, false)
    action.text:SetTextColor(1, 1, 1, 1)
    action.label, action.wide = false, 0
    action:SetScript("OnEnter", OnActionEnter)
    action:SetScript("OnLeave", OnActionLeave)
    return action
end

function Host.title(list)
    local title = CreateFrame("Frame", nil, list)
    title.text = title:CreateFontString(nil, "OVERLAY")
    TrinketMenu:Crisp(title.text, LABEL_SIZE, "LEFT", title, "LEFT", ACTION_PAD, 0, false)
    title.text:SetTextColor(SLOT_MARK_COLOR[1], SLOT_MARK_COLOR[2], SLOT_MARK_COLOR[3], 1)
    title.label, title.wide = false, 0
    return title
end

function Host.actionText(action, text)
    if action.label ~= text then
        action.label = text
        action.text:SetText(text)
        action.wide = action.text:GetStringWidth() + ACTION_PAD * 2
        action:SetSize(action.wide, SA_TrinketControls.ACTION_HEIGHT - ACTION_INSET)
    end
    return action.wide
end

function Host.pause(button, on)
    local face = button.face
    local bar = face.pauseBar
    if not bar then
        if not on then return end
        bar = face.over:CreateTexture(nil, "OVERLAY")
        bar:SetColorTexture(1, 1, 1, 0.9)
        bar:SetHeight(PAUSE_HEIGHT)
        local group = bar:CreateAnimationGroup()
        local grow = group:CreateAnimation("Scale")
        grow:SetOrder(1)
        grow:SetDuration(SA_TrinketControls.PAUSE)
        grow:SetOrigin("LEFT", 0, 0)
        grow:SetScaleFrom(PAUSE_FROM, 1)
        grow:SetScaleTo(1, 1)
        bar.grow = group
        face.pauseBar = bar
    end
    bar.grow:Stop()
    bar:SetShown(on)
    if not on then return end
    bar:SetPoint("BOTTOMLEFT", face, "BOTTOMLEFT", 3, PAUSE_RISE + face.rise)
    bar:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -3, PAUSE_RISE + face.rise)
    bar.grow:Play()
end

TrinketMenu.controls = SA_TrinketControls.New(Host)

function TrinketMenu:OnEvent(event, arg)
    if event == "PLAYER_REGEN_ENABLED" then
        self.noticed = false
        AfterCombat.Flush()
        self.controls:Combat(false)
        if not self.bar then return end
        self:ArmWeapon()
        self:SettlePending()
        self:ArmConsumables()
        self:Paint()
        self.swap:CombatEnded()
        return
    end
    if not self.bar then return end
    if event == "PLAYER_REGEN_DISABLED" then
        self.controls:Combat(true)
        self:Paint()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        local trinket = arg == 13 or arg == 14
        local weapon = (arg == Model.MAIN_HAND or arg == Model.OFF_HAND) and self:WeaponShown()
        if not trinket and not weapon and not self:GearLive() then return end
        self:ForgetGear()
        if trinket or weapon then
            Stock.Recheck()
            self:ForgetBags()
            self:PaintCooldowns()
        end
        if weapon then self.weaponDirty = true end
        self:QueuePaint()
        self.swap:EquipmentChanged()
    elseif event == "EQUIPMENT_SETS_CHANGED" then
        if not self:GearLive() then return end
        self:ForgetGear()
        self:QueuePaint()
        self.controls:Refresh()
    elseif event == "EQUIPMENT_SWAP_FINISHED" then
        if not self:GearLive() then return end
        self:ForgetGear()
        self:Paint()
        self.swap:GearSwapFinished()
    elseif event == "BAG_UPDATE_COOLDOWN" then
        self:PaintCooldowns()
    elseif event == "UPDATE_BINDINGS" then
        self:PaintHotkeys()
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        self:RefreshCrisp()
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:RefreshCrisp()
        Stock.Recheck()
        self:ForgetBags()
        self:ForgetGear()
        self.gearUsable = nil
        self:ArmWeapon()
        self:Paint()
        self:PaintCooldowns()
        self:PaintHotkeys()
    end
end

function TrinketMenu:GetSettings()
    return self.db
end

local function onBags()
    if not TrinketMenu.bar then return end
    TrinketMenu:ForgetBags()
    TrinketMenu:ForgetGear()
    TrinketMenu.controls:Refresh()
    if TrinketMenu:WeaponShown() or TrinketMenu:ConsumablesShown() then TrinketMenu:QueuePaint() end
end

function TrinketMenu:Listen(on)
    on = on and true or false
    if self.listening == on then return end
    self.listening = on
    local events = self.events
    for _, event in ipairs(LIVE_EVENTS) do
        if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    if COMPAT.GearAvailable() then
        for _, event in ipairs(GEAR_EVENTS) do
            pcall(on and events.RegisterEvent or events.UnregisterEvent, events, event)
        end
    end
    Stock.Watch("trinketmenu", on and onBags or nil)
    if on then
        self:ForgetBags()
        self:ForgetGear()
    end
end

function TrinketMenu:Apply(changedKey)
    local live = changedKey ~= nil and (LIVE_KEYS[changedKey] == true or changedKey:find("consumableActive.", 1, true) == 1)
    local db = self.db
    self.gearUsable = nil
    self:Listen(db.enabled)
    self:ApplyTheme()
    if not self.bar then
        if db.enabled then self:Run("trinketCreate", BuildNow) end
        return
    end
    if not db.enabled then
        self.controls:Reset()
    elseif not db.flyout then
        self.controls:CloseHover()
    end
    if not db.readyGlow then
        for _, slot in ipairs(Model.SLOTS) do StopComet(self.buttons[slot].face) end
        if self.buttons.weapon then StopComet(self.buttons.weapon.face) end
    end
    if not live then
        self:ForgetBags()
        self:Run("trinketLayout", ApplyLayoutNow)
    end
    self:ApplyFade()
    self:PaintNumbers()
    self:Paint()
    self:PaintCooldowns()
    self:PaintHotkeys()
end

function TrinketMenu:RunTest()
    if not self.db.enabled then
        self.addon:Print("Turn the Trinket Menu on to see the test.")
        return
    end
    if not self.bar then return end
    local now = GetTime()
    for index, slot in ipairs(Model.SLOTS) do
        ApplyCooldown(self.buttons[slot].face, now, 6 + index * 4)
    end
    SetWaiting(self.buttons.set.face, true)
    SetWaiting(self.buttons.gear.face, true)
    if self.db.readyGlow then PlayComet(self.buttons[13].face) end
    if self:WeaponShown() then Squeeze(self.buttons.weapon.face) end
    C_Timer.After(TEST_TIME, PaintLater)
    self:Wake()
    self:Rest()
end

function TrinketMenu:Initialize()
    if self.initialized then return end
    self.equipped = {}
    self.consumableStates, self.consumableCounts = {}, {}
    self.idleSince = GetTime()
    self.screen = BarUtils:Anchors()
    self.screen:SetSnap(SNAP_GAP)
    self.holders, self.docks, self.placed = {}, {}, {}
    self.plates, self.faces = {}, {}

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", function(_, event, arg) TrinketMenu:OnEvent(event, arg) end)
    self.events = events

    self.initialized = true
end

SoundAlerter.TrinketMenu = TrinketMenu
local function SwitchProfile(module)
    module.weaponLast, module.gearLast = nil, nil
    module.swap:Cancel()
    if module.bar then module.controls:Reset() end
    for _, state in pairs(module.consumableStates) do state.pending, state.signature, state.shown = false, false, false end
    module:ForgetGear()
    module:Apply(nil)
end
SA_Modules.Register({ key = "TrinketMenu", module = TrinketMenu, db = "trinketMenu", whole = true, title = "Trinket Menu", nav = { section = "Displays", order = 28 }, options = "BuildTrinketMenuOptions", enabled = { "enabled" }, profile = SwitchProfile, check = Model.ValidSetting })
