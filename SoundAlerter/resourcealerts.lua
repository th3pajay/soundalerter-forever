local SoundAlerter = SoundAlerter
local Model = SA_CustomModel
local Plain = SA_COMPAT.Plain

local FONT = "Fonts\\FRIZQT__.TTF"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local GLOW_SIZE = 120
local EDGES = {
    { key = "glowTop", a = "TOPLEFT", b = "TOPRIGHT", tall = true, orientation = "VERTICAL", inward = false },
    { key = "glowBottom", a = "BOTTOMLEFT", b = "BOTTOMRIGHT", tall = true, orientation = "VERTICAL", inward = true },
    { key = "glowLeft", a = "TOPLEFT", b = "BOTTOMLEFT", tall = false, orientation = "HORIZONTAL", inward = true },
    { key = "glowRight", a = "TOPRIGHT", b = "BOTTOMRIGHT", tall = false, orientation = "HORIZONTAL", inward = false },
}
local ANCHOR_TINT = { 1, 0.49, 0.04 }
local GAP = 6
local MAX_FLASHES = 4
local COMBO = 4
local HEALTH_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH" }
local POWER_EVENTS = { "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }
local GLOBAL_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UNIT_PET" }
local ROOTS = "roots"
local ITEMS = "items"
local WAKE_PAD = 0.05
local COMPAT = SA_COMPAT

local CustomAlerts = {}

local function After(seconds, fn)
    if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) end
end

local function Present(token)
    if Plain(UnitExists(token)) ~= true then return false end
    return Plain(UnitIsDeadOrGhost(token)) ~= true
end

local function Read(token, res, curve)
    if res == "health" then return pcall(UnitHealthPercent, token, true, curve) end
    return pcall(UnitPowerPercent, token, Model.POWER[res], false, curve)
end

local function ApplyGate(gate, token)
    local frame = gate.frame
    if not gate.curve then
        frame:SetAlpha(0)
        return
    end
    local ok, alpha = Read(token, gate.res, gate.curve)
    if ok and alpha ~= nil and pcall(frame.SetAlpha, frame, alpha) then return end
    frame:SetAlpha(0)
end

local function CurrentForm()
    if not (GetShapeshiftForm and GetShapeshiftFormInfo) then return 0 end
    local index = Plain(GetShapeshiftForm())
    if not index or index == 0 then return -1 end
    local _, _, _, spellID = GetShapeshiftFormInfo(index)
    return Plain(spellID) or -1
end

local function AuraUp(name)
    local byName = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not byName then return nil end
    local ok, data = pcall(byName, "player", name, "HELPFUL")
    if not ok or issecretvalue(data) then return nil end
    return data ~= nil
end

local function AurasHidden()
    if not (C_Secrets and C_Secrets.ShouldAurasBeSecret) then return false end
    local ok, hidden = pcall(C_Secrets.ShouldAurasBeSecret)
    return ok and Plain(hidden) ~= false
end

function CustomAlerts:NewElement()
    local root = CreateFrame("Frame", nil, self.layer)
    root:SetAllPoints(self.layer)
    root:Hide()
    local outer = CreateFrame("Frame", nil, root)
    outer:SetAllPoints(root)
    local inner = CreateFrame("Frame", nil, outer)
    inner:SetAllPoints(outer)
    local edges = {}
    for index, spec in ipairs(EDGES) do
        local edge = inner:CreateTexture(nil, "BACKGROUND")
        edge:SetTexture(FLAT)
        edge:SetBlendMode("ADD")
        edge:SetPoint(spec.a, self.layer, spec.a, 0, 0)
        edge:SetPoint(spec.b, self.layer, spec.b, 0, 0)
        if spec.tall then edge:SetHeight(GLOW_SIZE) else edge:SetWidth(GLOW_SIZE) end
        edge:Hide()
        edges[index] = edge
    end
    local icon = inner:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local badge = inner:CreateFontString(nil, "OVERLAY")
    badge:SetFont(FONT, 20, "OUTLINE")
    local pulse = badge:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.55)
    fade:SetDuration(0.7)
    local element = { root = root, outer = outer, inner = inner, edges = edges, icon = icon, badge = badge, pulse = pulse, gates = {} }
    root:SetScript("OnShow", function()
        if element.pulsing then pulse:Play() end
    end)
    root:SetScript("OnHide", function() pulse:Stop() end)
    return element
end

function CustomAlerts:Acquire()
    local element = table.remove(self.spare)
    if not element then element = self:NewElement() end
    self.active[#self.active + 1] = element
    return element
end

function CustomAlerts:ReleaseAll()
    local active = self.active
    for index = #active, 1, -1 do
        local element = active[index]
        element.root:Hide()
        element.rule, element.token = nil, nil
        for slot = #element.gates, 1, -1 do element.gates[slot] = nil end
        active[index] = nil
        self.spare[#self.spare + 1] = element
    end
end

function CustomAlerts:Curve(kind, points)
    local BarUtils = SoundAlerter.BarUtils
    local curve, fresh = BarUtils:Curve(kind, points)
    if not curve and fresh and self.addon and self.addon.Debug then self.addon:Debug("Custom", "curve %s could not be built; the alert stays hidden", BarUtils.CurveKey(kind, points)) end
    return curve or nil
end

function CustomAlerts:Style(element, rule, unitName, spellIcon)
    local db = self.db
    local size = db.badgeSize or 20
    local color = rule.color or ANCHOR_TINT
    local r, g, b = color.r or color[1], color.g or color[2], color.b or color[3]
    local visual = rule.visual or {}
    element.badge:SetFont(FONT, size, "OUTLINE")
    element.badge:SetTextColor(r, g, b, 1)
    element.badge:SetText(Model.BadgeText(rule, unitName))
    element.badge:SetShown(visual.badge and true or false)
    element.pulsing = visual.badge and db.pulse ~= false or false
    element.icon:SetTexture(Model.Icon(rule, spellIcon) or Model.ICONS.health)
    element.icon:SetSize(db.iconSize or 36, db.iconSize or 36)
    element.icon:SetShown(visual.icon and true or false)
    local strength = (rule.glowStrength or Model.GLOW_STRENGTH) / 100
    for index, spec in ipairs(EDGES) do
        local edge = element.edges[index]
        local on = visual.glow and rule[spec.key] ~= false
        if on then
            if CreateColor and edge.SetGradient then
                local solid, clear = CreateColor(r, g, b, strength), CreateColor(r, g, b, 0)
                if spec.inward then
                    edge:SetGradient(spec.orientation, solid, clear)
                else
                    edge:SetGradient(spec.orientation, clear, solid)
                end
            else
                edge:SetVertexColor(r, g, b, strength)
            end
        end
        edge:SetShown(on and true or false)
    end
end

local ICON_SIDES = { above = true, below = true, left = true, right = true }

function CustomAlerts:SlotStep(anyIcon)
    local db = self.db
    local size, iconSize = db.badgeSize or 20, db.iconSize or 36
    if not anyIcon then return size + GAP end
    local side = ICON_SIDES[db.iconSide] and db.iconSide or "above"
    if side == "left" or side == "right" then return math.max(size, iconSize) + GAP end
    return size + iconSize + 2 * GAP
end

function CustomAlerts:PlaceElement(element, slot, step, hasBadge)
    local db = self.db
    local size, iconSize = db.badgeSize or 20, db.iconSize or 36
    local side = ICON_SIDES[db.iconSide] and db.iconSide or "above"
    local holder = self.holder
    local y = -(slot - 1) * step
    element.badge:ClearAllPoints()
    element.badge:SetPoint("CENTER", holder, "CENTER", 0, y)
    element.icon:ClearAllPoints()
    if not hasBadge then
        element.icon:SetPoint("CENTER", holder, "CENTER", 0, y)
    elseif side == "left" then
        element.icon:SetPoint("RIGHT", element.badge, "LEFT", -GAP, 0)
    elseif side == "right" then
        element.icon:SetPoint("LEFT", element.badge, "RIGHT", GAP, 0)
    elseif side == "below" then
        element.icon:SetPoint("CENTER", holder, "CENTER", 0, y - (size / 2 + GAP + iconSize / 2))
    else
        element.icon:SetPoint("CENTER", holder, "CENTER", 0, y + size / 2 + GAP + iconSize / 2)
    end
end

function CustomAlerts:Rules()
    local profile = self.addon and self.addon.db1 and self.addon.db1.profile
    local custom = profile and profile.custom
    local rules = self.rules
    for index = #rules, 1, -1 do rules[index] = nil end
    if not custom then return rules end
    self.sorted = Model.Sorted(custom, self.sorted)
    for _, key in ipairs(self.sorted) do
        local alert = Model.Normalize(custom[key])
        if Model.IsResource(alert) and Model.IsEnabled(alert) then rules[#rules + 1] = alert end
    end
    return rules
end

function CustomAlerts:Track(token, res, gate)
    local byToken = self.byKey[token]
    if not byToken then
        byToken = {}
        self.byKey[token] = byToken
    end
    local list = byToken[res]
    if not list then
        list = {}
        byToken[res] = list
        local key = token .. "|" .. res
        self.keyInfo[key] = { token = token, res = res }
        local keys = self.keys[token]
        if not keys then
            keys = {}
            self.keys[token] = keys
        end
        keys[res] = key
    end
    list[#list + 1] = gate
end

function CustomAlerts:ClearTracking()
    for token in pairs(self.byKey) do self.byKey[token] = nil end
    for token in pairs(self.keys) do self.keys[token] = nil end
    for key in pairs(self.keyInfo) do self.keyInfo[key] = nil end
    for index = #self.sounders, 1, -1 do self.sounders[index] = nil end
    for key in pairs(self.sounderCurves) do self.sounderCurves[key] = nil end
    for key in pairs(self.auraNames) do self.auraNames[key] = nil end
    for key in pairs(self.itemKeys) do self.itemKeys[key] = nil end
    for index = #self.timed, 1, -1 do self.timed[index] = nil end
    for key in pairs(self.windows) do self.windows[key] = nil end
    self.comboTimed = false
    self.needs.target, self.needs.focus, self.needs.party, self.needs.form, self.needs.aura, self.needs.item = false, false, false, false, false, false
end

function CustomAlerts:ResolveItem(key)
    local id = tonumber(key)
    if id then return id, COMPAT.ItemCount(id) end
    local ids = Model.GroupIDs(key)
    if not ids then return nil, nil end
    local total, first = 0, nil
    for index = 1, #ids do
        local count = SA_Stock.Count(ids[index])
        if count == nil then return nil, nil end
        if count > 0 then
            total = total + count
            first = first or ids[index]
        end
    end
    return first, total
end

function CustomAlerts:ArmWake(key, at)
    local wake = self.wakes[key]
    if wake.at == at then return end
    if wake.timer then wake.timer:Cancel() end
    wake.timer, wake.at = nil, at
    if not at or not (C_Timer and C_Timer.NewTimer) then return end
    wake.timer = C_Timer.NewTimer(math.max(0, at - GetTime()) + WAKE_PAD, function()
        wake.timer, wake.at = nil, nil
        self:Request(key)
    end)
end

function CustomAlerts:RefreshItems()
    local items, keys, owned, counts = self.state.items, self.itemKeys, self.itemOwned, self.itemCounts
    if self.bagsDirty then
        self.bagsDirty = false
        for key in pairs(owned) do owned[key], counts[key] = nil, nil end
        for key in pairs(keys) do
            local id, count = self:ResolveItem(key)
            owned[key], counts[key] = id or false, count
        end
    end
    local now, wake, changed = GetTime(), nil, false
    for key in pairs(keys) do
        local id, count, ready = owned[key], counts[key], nil
        if count ~= nil then
            if id then
                local start, duration, enable = COMPAT.ItemCooldown(id)
                ready = Model.ItemReady(count, start, duration, enable, now)
                local ends = Model.ItemWake(start, duration, enable, now)
                if ends and (not wake or ends < wake) then wake = ends end
            else
                ready = Model.ItemReady(count)
            end
        end
        if items[key] ~= ready then
            items[key] = ready
            changed = true
        end
    end
    for key in pairs(items) do
        if not keys[key] then
            items[key] = nil
            changed = true
        end
    end
    self:ArmWake(ITEMS, wake)
    return changed
end

function CustomAlerts:ItemStatus(key)
    if not key or key == "" or key == "id" then return nil end
    local id, count = self:ResolveItem(key)
    if count == nil or count <= 0 or not id then return Model.ItemStatus(nil, count) end
    local now = GetTime()
    local start, duration, enable = COMPAT.ItemCooldown(id)
    return Model.ItemStatus(COMPAT.ItemName(id), count, Model.ItemReady(count, start, duration, enable, now), Model.ItemWake(start, duration, enable, now), enable, now)
end

function CustomAlerts:Rebuild()
    if not self.initialized then return end
    self:ReleaseAll()
    self:ClearTracking()
    local rules = self:Rules()
    local comboMax = Plain(UnitPowerMax("player", COMBO)) or Model.COMBO_MAX
    if comboMax <= 0 then comboMax = Model.COMBO_MAX end
    self.comboMax = comboMax
    local slot, anyIcon = 0, false
    for _, rule in ipairs(rules) do
        if rule.visual.icon then anyIcon = true end
    end
    local step = self:SlotStep(anyIcon)
    local needs = self.needs
    for _, rule in ipairs(rules) do
        local visual = rule.visual
        local shows = visual.badge or visual.glow or visual.icon
        if rule.unit == "target" then needs.target = true end
        if rule.unit == "focus" then needs.focus = true end
        if rule.unit == "party" then needs.party = true end
        if rule.form ~= 0 then needs.form = true end
        if rule.aura ~= "" then
            needs.aura = true
            self.auraNames[rule.aura] = true
        end
        if rule.item ~= "" then
            needs.item = true
            self.itemKeys[rule.item] = true
        end
        local seconds = shows and Model.ShowFor(rule)
        if seconds then
            local by = Model.TimedBy(rule)
            self.timed[#self.timed + 1] = rule
            self.windows[rule] = { pass = false, ends = 0, shown = false, seconds = seconds, rule = by == "rule" }
            if by == "rule" then
                self.sounderCurves[rule] = self:RuleCurves(rule, comboMax)
                self.comboTimed = true
            end
        end
        if shows then
            for _, token in ipairs(Model.TOKENS[rule.unit]) do
                local element = self:Acquire()
                element.rule, element.token = rule, token
                if visual.badge or visual.icon then slot = slot + 1 end
                for index, check in ipairs(rule.checks) do
                    local kind, points = Model.Points(check, comboMax)
                    local gate = { frame = index == 1 and element.outer or element.inner, res = check.res, curve = self:Curve(kind, points), element = element }
                    element.gates[index] = gate
                    self:Track(token, check.res, gate)
                end
                if #rule.checks < 2 then element.inner:SetAlpha(1) end
                self:Style(element, rule, rule.unit == "party" and Plain(UnitName(token)) or nil, self:ItemIcon(rule.item))
                self:PlaceElement(element, math.max(1, slot), step, visual.badge and true or false)
            end
        end
        if Model.CanSound(rule) and (Model.PlaysSound(rule) or rule.chatAlert) then
            self.sounders[#self.sounders + 1] = rule
            self.sounderCurves[rule] = self.sounderCurves[rule] or self:RuleCurves(rule, comboMax)
            needs.target = true
        end
    end
    self.slots, self.anyIcon = slot, anyIcon
    if #self.timed == 0 then self:ArmWake(ROOTS, nil) end
    self:RegisterNeeds()
    self.bagsDirty = true
    self:RefreshItems()
    self:RefreshState()
    self:RefreshRoots()
    self:UpdateAll()
    self:CheckSounders(true)
end

function CustomAlerts:ItemIcon(item)
    local id = tonumber(item)
    if not id then return nil end
    local _, icon = COMPAT.ItemBasics(id)
    return icon
end

function CustomAlerts:UnitFrame(token)
    local frame = self.unitFrames[token]
    if frame then return frame end
    frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, unit, extra) self:OnUnitEvent(token, event, unit, extra) end)
    self.unitFrames[token] = frame
    return frame
end

local function onBags()
    CustomAlerts.bagsDirty = true
    CustomAlerts:Request(ITEMS)
end

function CustomAlerts:RegisterNeeds()
    local frame = self.frame
    frame:UnregisterAllEvents()
    for _, unitFrame in pairs(self.unitFrames) do unitFrame:UnregisterAllEvents() end
    local any = #self.active > 0 or #self.sounders > 0
    SA_Stock.Watch("alerts", any and self.needs.item and onBags or nil)
    if not any then return end
    for _, event in ipairs(GLOBAL_EVENTS) do frame:RegisterEvent(event) end
    local needs = self.needs
    if needs.target then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if needs.focus then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if needs.party then frame:RegisterEvent("GROUP_ROSTER_UPDATE") end
    if needs.form then frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM") end
    if needs.item then frame:RegisterEvent("BAG_UPDATE_COOLDOWN") end
    local player = self:UnitFrame("player")
    player:RegisterUnitEvent("UNIT_FACTION", "player")
    if needs.aura then player:RegisterUnitEvent("UNIT_AURA", "player") end
    for token, byRes in pairs(self.byKey) do
        local unitFrame = self:UnitFrame(token)
        local health, power = false, false
        for res in pairs(byRes) do
            if res == "health" then health = true else power = true end
        end
        if health then
            for _, event in ipairs(HEALTH_EVENTS) do unitFrame:RegisterUnitEvent(event, token) end
        end
        if power then
            for _, event in ipairs(POWER_EVENTS) do unitFrame:RegisterUnitEvent(event, token) end
        end
    end
    if #self.sounders > 0 then
        for _, event in ipairs(POWER_EVENTS) do player:RegisterUnitEvent(event, "player") end
    end
end

function CustomAlerts:Request(key)
    if key then self.coalesce.Request(key) end
end

function CustomAlerts:OnUnitEvent(token, event, _, extra)
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local keys = self.keys[token]
        self:Request(keys and keys.health)
        return
    end
    if event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
        local keys = self.keys[token]
        local res = not issecretvalue(extra) and Model.POWER_EVENT[extra] or nil
        if keys then
            if res then
                self:Request(keys[res])
            elseif issecretvalue(extra) then
                for _, key in pairs(keys) do self:Request(key) end
            end
        end
        if token == "player" and res == "combo" then
            if #self.sounders > 0 then self:CheckSounders(false) end
            if self.comboTimed then self:Request(ROOTS) end
        end
        return
    end
    if event == "UNIT_AURA" or event == "UNIT_FACTION" then self:Request(ROOTS) end
end

function CustomAlerts:Flush(key)
    if key == ITEMS then
        if self:RefreshItems() then
            self:RefreshRoots()
            self:CheckSounders(false)
        end
        return
    end
    if key == ROOTS then
        self:RefreshState()
        self:RefreshRoots()
        self:CheckSounders(false)
        return
    end
    if self.unlocked then return end
    local info = self.keyInfo[key]
    if not info then return end
    local list = self.byKey[info.token] and self.byKey[info.token][info.res]
    if not list then return end
    local token = info.token
    for index = 1, #list do ApplyGate(list[index], token) end
end

function CustomAlerts:UpdateAll()
    if self.unlocked then
        for _, element in ipairs(self.active) do
            element.outer:SetAlpha(1)
            element.inner:SetAlpha(1)
        end
        return
    end
    for token, byRes in pairs(self.byKey) do
        for _, list in pairs(byRes) do
            for index = 1, #list do ApplyGate(list[index], token) end
        end
    end
end

function CustomAlerts:RefreshState()
    local state = self.state
    state.combat = InCombatLockdown() and true or false
    state.zone = SA_ZoneKind.Kind()
    state.form = self.needs.form and CurrentForm() or 0
    local auras, names = state.auras, self.auraNames
    for name in pairs(auras) do
        if not names[name] then auras[name] = nil end
    end
    if self.needs.aura then
        local hidden
        for name in pairs(names) do
            local up = AuraUp(name)
            if up == false then
                if hidden == nil then hidden = AurasHidden() end
                if hidden then
                    up = auras[name]
                    if up == nil then up = Model.HIDDEN end
                end
            end
            auras[name] = up
        end
    end
end

function CustomAlerts:GateOpen()
    local emitter = self.addon and self.addon.Emitter
    return not emitter or emitter:Open("resource")
end

function CustomAlerts:RuleCurves(rule, comboMax)
    local curves = {}
    for index, check in ipairs(rule.checks) do
        local kind, points = Model.Points(check, comboMax)
        curves[index] = { res = check.res, kind = kind, points = points }
    end
    return curves
end

function CustomAlerts:PlainPass(rule, count, max)
    local alpha = 1
    for _, curve in ipairs(self.sounderCurves[rule]) do
        if curve.res ~= "combo" then return false end
        alpha = alpha * Model.Evaluate(curve.kind, curve.points, Model.Fraction(curve.res, count, max))
    end
    return alpha >= 0.5
end

function CustomAlerts:RefreshWindows(open)
    local timed = self.timed
    if #timed == 0 then return end
    local state, windows, now, wake = self.state, self.windows, GetTime(), nil
    local count, max
    if self.comboTimed then count, max = Plain(UnitPower("player", COMBO)), self.comboMax or Model.COMBO_MAX end
    for _, rule in ipairs(timed) do
        local window = windows[rule]
        local pass = open and Model.FiltersPass(rule, state)
        if pass and window.rule then pass = count ~= nil and self:PlainPass(rule, count, max) end
        window.shown = Model.Window(window, pass, now, window.seconds)
        if window.shown and (not wake or window.ends < wake) then wake = window.ends end
    end
    self:ArmWake(ROOTS, wake)
end

function CustomAlerts:RefreshRoots()
    local unlocked = self.unlocked
    local gate = self:GateOpen()
    local open = unlocked or gate
    local state, windows = self.state, self.windows
    self:RefreshWindows(gate)
    for _, element in ipairs(self.active) do
        local rule = element.rule
        local window = windows[rule]
        local show = unlocked or (open and Model.FiltersPass(rule, state) and Present(element.token) and (not window or window.shown))
        element.root:SetShown(show and true or false)
    end
end

function CustomAlerts:RefreshNames()
    for _, element in ipairs(self.active) do
        if element.rule.unit == "party" then
            element.badge:SetText(Model.BadgeText(element.rule, Plain(UnitName(element.token)) or element.token))
        end
    end
end

function CustomAlerts:CheckSounders(silent)
    local sounders = self.sounders
    if #sounders == 0 then return end
    local count = Plain(UnitPower("player", COMBO))
    if count == nil then return end
    local max = self.comboMax or Model.COMBO_MAX
    local open = self:GateOpen()
    local state = self.state
    for _, rule in ipairs(sounders) do
        local alpha = 1
        for _, curve in ipairs(self.sounderCurves[rule]) do
            local value = curve.res == "combo" and count or nil
            if value == nil then
                alpha = 0
                break
            end
            alpha = alpha * Model.Evaluate(curve.kind, curve.points, Model.Fraction(curve.res, value, max))
        end
        local pass = open and alpha >= 0.5 and Model.FiltersPass(rule, state)
        if pass and not self.edge[rule] and not silent then self:Fire(rule) end
        self.edge[rule] = pass
    end
end

function CustomAlerts:Fire(rule)
    local emitter = self.addon and self.addon.Emitter
    if emitter and Model.PlaysSound(rule) and rule.soundfilepath ~= "" then
        local context = emitter:Context("resource")
        context.sound, context.custom = rule.soundfilepath, true
        emitter:Emit(context)
    end
    if rule.chatAlert and SA_AlertText.Ready(true, "custom") then
        SA_AlertText.Say(rule.chatalerttext, self.fields, "custom")
    end
end

function CustomAlerts:Flash(alert, spellID)
    if not self.initialized or not Model.IsEnabled(alert) then return end
    local visual = alert.visual
    if not (visual and (visual.badge or visual.glow or visual.icon)) then return end
    self.flashIndex = self.flashIndex % MAX_FLASHES + 1
    local index = self.flashIndex
    local flash = self.flashes[index]
    if not flash then
        flash = self:NewElement()
        self.flashes[index] = flash
    end
    local spellIcon
    if Model.IsResource(alert) then
        spellIcon = self:ItemIcon(alert.item)
    elseif spellID and C_Spell and C_Spell.GetSpellTexture then
        local ok, texture = pcall(C_Spell.GetSpellTexture, spellID)
        if ok then spellIcon = texture end
    end
    self:Style(flash, alert, nil, spellIcon)
    flash.pulsing = false
    local flashIcon = alert.visual.icon and true or false
    self:PlaceElement(flash, (self.slots or 0) + index, self:SlotStep(self.anyIcon or flashIcon), alert.visual.badge and true or false)
    flash.outer:SetAlpha(1)
    flash.inner:SetAlpha(1)
    flash.root:Show()
    flash.token = (flash.token or 0) + 1
    local token = flash.token
    After(alert.duration or Model.DURATION, function()
        if flash.token == token then flash.root:Hide() end
    end)
end

function CustomAlerts:OnEvent(event)
    if event == "BAG_UPDATE_COOLDOWN" then
        self:Request(ITEMS)
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and self.needs.item then self:Request(ITEMS) end
    if event == "PLAYER_TARGET_CHANGED" then
        local keys = self.keys.target
        if keys then for _, key in pairs(keys) do self:Request(key) end end
        local player = self.keys.player
        if player and player.combo then self:Request(player.combo) end
    elseif event == "PLAYER_FOCUS_CHANGED" then
        local keys = self.keys.focus
        if keys then for _, key in pairs(keys) do self:Request(key) end end
    elseif event == "GROUP_ROSTER_UPDATE" then
        self:RefreshNames()
        for index = 1, 4 do
            local keys = self.keys["party" .. index]
            if keys then for _, key in pairs(keys) do self:Request(key) end end
        end
    elseif event == "UNIT_PET" then
        local keys = self.keys.pet
        if keys then for _, key in pairs(keys) do self:Request(key) end end
    end
    self:Request(ROOTS)
end

function CustomAlerts:OnSnooze()
    self:Request(ROOTS)
    local untilTime = self.addon and self.addon.snoozeUntil
    if untilTime then
        After(math.max(0, untilTime - GetTime()) + 0.2, function() self:Request(ROOTS) end)
    end
end

function CustomAlerts:Apply()
    if not self.initialized or not self.db then return end
    local db = self.db
    self.unlocked = db.locked == false
    self.screen:SetLocked(db.locked ~= false)
    self.anchor:Place()
    self:Rebuild()
end

function CustomAlerts:ResetPosition()
    if self.screen then self.screen:Reset() end
end

function CustomAlerts:Stats()
    local tokens = 0
    for _ in pairs(self.byKey) do tokens = tokens + 1 end
    return #self.active, tokens, #self.sounders
end

function CustomAlerts:Initialize()
    if self.initialized then return end
    self.active, self.spare, self.rules, self.sounders, self.sounderCurves = {}, {}, {}, {}, {}
    self.byKey, self.keys, self.keyInfo, self.unitFrames = {}, {}, {}, {}
    self.state = { combat = false, zone = "world", form = 0, auras = {}, items = {} }
    self.needs, self.auraNames, self.edge, self.fields = {}, {}, setmetatable({}, { __mode = "k" }), {}
    self.itemKeys, self.itemOwned, self.itemCounts = {}, {}, {}
    self.timed, self.windows, self.wakes = {}, {}, { [ITEMS] = {}, [ROOTS] = {} }
    self.flashes, self.flashIndex = {}, 0
    local layer = CreateFrame("Frame", nil, UIParent)
    layer:SetAllPoints(UIParent)
    layer:SetFrameStrata("HIGH")
    layer:EnableMouse(false)
    self.layer = layer
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(200, 26)
    holder:SetFrameStrata("HIGH")
    self.holder = holder
    local BarUtils = self.addon.BarUtils
    self.screen = BarUtils:Anchors()
    self.anchor = self.screen:Add(holder, { name = "Custom Alerts", tint = ANCHOR_TINT, store = BarUtils.Keys(function() return self.db end, "anchor"), x = 0, y = 200 })
    self.coalesce = SA_Coalesce.New(function(flush) After(0, flush) end, function(key) self:Flush(key) end)
    SA_ZoneKind.OnChange(function() if #self.active > 0 or #self.sounders > 0 then self:Request(ROOTS) end end)
    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event) self:OnEvent(event) end)
    if hooksecurefunc and self.addon.Snooze then
        hooksecurefunc(self.addon, "Snooze", function() self:OnSnooze() end)
        hooksecurefunc(self.addon, "Unsnooze", function() self:OnSnooze() end)
    end
    self.initialized = true
end

SoundAlerter.CustomAlerts = CustomAlerts
SA_Modules.Register({ key = "CustomAlerts", module = CustomAlerts, db = "customAlerts", whole = true, title = "Custom Alerts", nav = { section = "Tools", order = 33 }, options = "BuildCustomAlertOptions" })
