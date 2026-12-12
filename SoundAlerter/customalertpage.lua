local SoundAlerter = SoundAlerter
local AceGUI = LibStub("AceGUI-3.0")
local Kit = SoundAlerter.Page.Kit
local Model = SA_CustomModel
local List = SA_FinderList
local FX = SA_MenuFX

local COLOR, Paint, Text, Tint = Kit.COLOR, Kit.Paint, Kit.Text, Kit.Tint
local NewView, NewDivider, PlaceDivider, NewCard, PlaceCard = Kit.NewView, Kit.NewDivider, Kit.PlaceDivider, Kit.NewCard, Kit.PlaceCard

local WIDGET = "SoundAlerterCustomPage"
local HEADER_HEIGHT = 52
local RAIL_WIDTH = 230
local RAIL_GAP = 14
local RAIL_ROW = 32
local RAIL_TOP = 74
local RAIL_BUTTON = 26
local PREVIEW_HEIGHT = 84
local TRY_ROW = 26
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local DANGER = { 1, 0.36, 0.36 }
local KIND_LABEL = { spell = "Spell", resource = "Resource" }

local Custom = {}

local function SetIf(region, key, value)
    if region[key] ~= value then
        region[key] = value
        region:SetText(value)
    end
end

local function SetLabel(button, text)
    if button.shownText ~= text then
        button.shownText = text
        button.label:SetText(text)
    end
end

function Custom:Custom()
    return self.spec.custom()
end

function Custom:Alert()
    return self.key and self:Custom()[self.key] or nil
end

function Custom:Arm(key)
    if self.armed == key then
        self.armed = nil
        return true
    end
    self.armed = key
    self.armToken = (self.armToken or 0) + 1
    local token = self.armToken
    if C_Timer and C_Timer.After then
        C_Timer.After(4, function()
            if self.armToken == token and self.armed == key then
                self.armed = nil
                self:BindEditor()
            end
        end)
    end
    self:BindEditor()
    return false
end

function Custom:Changed(field)
    local alert = self:Alert()
    if alert then Model.Normalize(alert) end
    if Model.TouchesTracking(field) then self.spec.invalidate() end
    self.spec.rebuild()
end

function Custom:BindHideAfter(alert)
    local row, by = self.hideAfterRow, Model.TimedBy(alert)
    row.control:Set(alert.showFor or 0)
    row:SetActive(by ~= nil)
    if by == "rule" then
        row:SetHint("Hides it this many seconds after the rule becomes true. Off keeps it up while the rule holds.")
    elseif by == "condition" then
        row:SetHint("The timer starts when its combat, zone, form, buff or item condition becomes true. Crossing the line cannot start it: the game hides that value.")
    else
        row:SetHint("Add a combat, zone, form, buff or item condition to use it: the game hides this value, so only those can start the timer.", DANGER)
    end
end

function Custom:Write(field, value)
    local alert = self:Alert()
    if not alert then return end
    alert[field] = value
    self:Changed(field)
end

function Custom:WriteVisual(field, value)
    local alert = self:Alert()
    if not alert then return end
    alert.visual = alert.visual or {}
    alert.visual[field] = value and true or false
    self:Changed("visual")
end

function Custom:WriteCheck(index, field, value)
    local alert = self:Alert()
    if not alert or not Model.SetCheck(alert, index, field, value) then return end
    self:Changed("checks")
end

function Custom:WriteUnit(value)
    local alert = self:Alert()
    if not alert or not Model.SetUnit(alert, value) then return end
    self:Changed("unit")
end

function Custom:SetSecond(on)
    local alert = self:Alert()
    if not alert then return end
    if on then Model.AddCheck(alert) else Model.RemoveCheck(alert, 2) end
    self:Changed("checks")
end

function Custom:PickItem(pick)
    local alert = self:Alert()
    if not alert then return end
    if pick == "id" then
        if Model.ItemPick(alert.item) == "id" then return end
        alert.item = "id"
    else
        alert.item = pick
    end
    self:Changed("item")
    self:AfterEdit()
end

function Custom:CommitItemId(value)
    local alert = self:Alert()
    if not alert then return end
    local text = tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text ~= "" and not Model.IsSpellId(text) then
        self.spec.print("Item IDs are numbers only.")
        FX.Shake(self.itemIdRow.control.frame)
        return
    end
    alert.item = text == "" and "id" or text
    self:Changed("item")
end

function Custom:Rename(value)
    local ok, message, newKey = Model.Rename(self:Custom(), self.key, value)
    if not ok then
        if message then self.spec.print(message) end
        FX.Shake(self.nameRow.control.frame)
        return
    end
    self.key = newKey
    self.spec.rebuild()
    self:Resort()
end

function Custom:CommitSpellId(value)
    local alert = self:Alert()
    if not alert then return end
    local ok, message = Model.CommitSpellId(alert, value, self.spec.lookup)
    if not ok then
        if message then self.spec.print(message) end
        FX.Shake(self.spellRow.control.frame)
        return
    end
    self:Changed("spellid")
end

function Custom:ToggleEvent(event)
    local alert = self:Alert()
    if not alert then return end
    Model.SetEvent(alert, event, not (alert.eventtype and alert.eventtype[event]))
    self:Changed("eventtype")
    self:BindEditor()
    self:BindRail()
end

function Custom:Resort()
    self.keys = Model.Sorted(self:Custom(), self.keys)
    local alert = self:Alert()
    if not alert and self.keys[1] then self.key = self.keys[1] end
    if #self.keys == 0 then self.key = nil end
    self.top = List.ClampTop(self.top, #self.keys, self.railRows)
    self:BindRail()
    self:BindEditor()
    self:BindHeader()
end

function Custom:Select(key)
    if key == self.key then return end
    self.key = key
    self.armed = nil
    local index
    for position, candidate in ipairs(self.keys) do
        if candidate == key then index = position end
    end
    if index then self.top = List.Reveal(self.top, index, self.railRows) end
    self:BindRail()
    self:BindEditor()
    FX.SlideIn(self.editor.frame, self.host)
end

function Custom:AddAlert(kind)
    local custom = self:Custom()
    local name = self.spec.newName(kind)
    local alert = Model.Add(custom, name, self.spec.everything(), kind)
    if not alert then
        if custom[name] then self:Select(name) end
        return
    end
    Model.Normalize(alert)
    self:Changed("kind")
    self.keys = Model.Sorted(custom, self.keys)
    self.key = nil
    self:Select(name)
    self:BindHeader()
end

function Custom:RemoveAlert()
    local custom = self:Custom()
    local key = self.key
    if not key or not self:Arm("remove") then return end
    Model.Remove(custom, key)
    self.spec.invalidate()
    self.spec.rebuild()
    local index = 1
    for position, candidate in ipairs(self.keys) do
        if candidate == key then index = position end
    end
    self.keys = Model.Sorted(custom, self.keys)
    self.key = self.keys[math.min(index, #self.keys)]
    self:Resort()
end

function Custom:Test()
    local alert = self:Alert()
    if not alert then return end
    local spec = self.spec
    spec.flash(alert)
    if Model.SoundActive(alert) and alert.soundfilepath ~= "" then spec.play(Model.SoundPath(alert, spec.soundFolder)) end
end

function Custom:BuildRail()
    local rail = CreateFrame("Frame", nil, self.body)
    rail:SetWidth(RAIL_WIDTH)
    rail:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, 0)
    rail:SetPoint("BOTTOMLEFT", self.body, "BOTTOMLEFT", 0, 0)
    rail:EnableMouseWheel(true)
    self.rail = rail
    local half = (RAIL_WIDTH - 4) / 2
    self.newSpell = Kit.MakeButton(rail, "+ Spell alert", function() self:AddAlert("spell") end)
    self.newSpell.frame:SetSize(half, 26)
    self.newSpell.frame:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
    self.newResource = Kit.MakeButton(rail, "+ Resource alert", function() self:AddAlert("resource") end)
    self.newResource.frame:SetSize(half, 26)
    self.newResource.frame:SetPoint("TOPLEFT", rail, "TOPLEFT", half + 4, 0)
    self.newPotion = Kit.MakeButton(rail, "+ " .. Model.POTION_NAME, function() self:AddAlert("potion") end)
    self.newPotion.frame:SetSize(RAIL_WIDTH, RAIL_BUTTON)
    self.newPotion.frame:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -(RAIL_BUTTON + 4))
    self.newPotion.frame:HookScript("OnEnter", function() Kit.ShowTip(self.newPotion.frame, Model.POTION_NAME, "A ready-made alert: in combat, when your health is below 20 % and a healing potion is ready, a potion icon and Use potion show in green. Edit it like any other alert.") end)
    self.newPotion.frame:HookScript("OnLeave", Kit.HideTip)
    self.railRows = 10
    self.rows = {}
    self.scrollbar = Kit.MakeScrollbar(rail, function(fraction)
        local count = #self.keys
        local range = count - self.railRows
        if range <= 0 then return end
        local top = List.ClampTop(1 + math.floor(fraction * range + 0.5), count, self.railRows)
        if top ~= self.top then
            self.top = top
            self:BindRail()
        end
    end, 0, RAIL_TOP)
    self.thumb = self.scrollbar.strip
    self.empty = Text(rail, 12, COLOR.muted)
    self.empty:SetPoint("TOPLEFT", rail, "TOPLEFT", 10, -(RAIL_TOP + 12))
    self.empty:SetWidth(RAIL_WIDTH - 20)
    if self.empty.SetWordWrap then self.empty:SetWordWrap(true) end
    self.empty:SetJustifyV("TOP")
    self.empty:SetText("No custom alerts yet. A spell alert plays your sound when a spell happens. A resource alert shows a badge, glow or icon when health, mana, rage, energy or combo points cross your line.")
    rail:SetScript("OnMouseWheel", function(_, delta)
        self.top = List.Wheel(self.top or 1, delta, #self.keys, self.railRows)
        self:BindRail()
    end)
    rail:SetScript("OnSizeChanged", function(_, _, height)
        self.railRows = math.max(1, math.floor((height - RAIL_TOP) / RAIL_ROW))
        self:BindRail()
    end)
end

function Custom:AcquireRow(index)
    local row = self.rows[index]
    if row then return row end
    local frame = CreateFrame("Button", nil, self.rail)
    frame:SetHeight(RAIL_ROW)
    frame:SetPoint("TOPLEFT", self.rail, "TOPLEFT", 0, -(RAIL_TOP + (index - 1) * RAIL_ROW))
    frame:SetPoint("TOPRIGHT", self.rail, "TOPRIGHT", -12, -(RAIL_TOP + (index - 1) * RAIL_ROW))
    local tint = Paint(frame, COLOR.line, 0.5)
    tint:SetAllPoints(frame)
    tint:Hide()
    local selected = Paint(frame, COLOR.line, 1)
    selected:SetAllPoints(frame)
    selected:Hide()
    local bar = Paint(frame, COLOR.accent, 1, "ARTWORK")
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bar:SetWidth(3)
    bar:Hide()
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", frame, "LEFT", 10, 0)
    local kind = Text(frame, 10.5, COLOR.muted, "RIGHT")
    kind:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    kind:SetWidth(52)
    local name = Text(frame, 12.5, COLOR.text)
    name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    name:SetPoint("RIGHT", kind, "LEFT", -6, 0)
    row = { frame = frame, selected = selected, bar = bar, icon = icon, name = name, kind = kind }
    frame:SetScript("OnClick", function()
        if row.key then self:Select(row.key) end
    end)
    SA_MenuFX.Hover(frame, tint)
    self.rows[index] = row
    return row
end

function Custom:BindRail()
    local custom = self:Custom()
    local count = #self.keys
    self.top = List.ClampTop(self.top, count, self.railRows)
    for kind, button in pairs({ spell = self.newSpell, resource = self.newResource }) do
        local exists = custom[self.spec.newName(kind)] ~= nil
        button.frame:SetAlpha(exists and 0.4 or 1)
        button.frame:EnableMouse(not exists)
    end
    self.empty:SetShown(count == 0)
    for slot = 1, self.railRows do
        local row = self:AcquireRow(slot)
        local key = self.keys[self.top + slot - 1]
        local alert = key and custom[key]
        if alert then
            row.key = key
            row.icon:SetTexture(Model.Icon(alert, self.spec.icon(tonumber(alert.spellid))) or QUESTION)
            SetIf(row.name, "cached", alert.name or key)
            SetIf(row.kind, "cached", Model.IsEnabled(alert) and KIND_LABEL[alert.kind or "spell"] or "Off")
            local on = key == self.key
            row.selected:SetShown(on)
            row.bar:SetShown(on)
            Tint(row.name, on and COLOR.accent or (Model.IsEnabled(alert) and COLOR.text or COLOR.muted))
            row.frame:Show()
        else
            row.key = nil
            row.frame:Hide()
        end
    end
    for slot = self.railRows + 1, #self.rows do
        self.rows[slot].key = nil
        self.rows[slot].frame:Hide()
    end
    local range = count - self.railRows
    self.scrollbar:Update(range > 0 and (self.top - 1) / range or 0, range > 0 and self.railRows / count or 1)
end

function Custom:AddRow(card, row)
    local page = self
    local entry = Kit.AddRow(card, row, function() page:AfterEdit() end)
    card.all = card.all or {}
    card.all[#card.all + 1] = entry
    return entry
end

function Custom:ShowRows(card, visible)
    local rows = card.rows
    for index = #rows, 1, -1 do rows[index] = nil end
    for _, entry in ipairs(card.all or {}) do
        local on = visible[entry] and true or false
        entry.frame:SetShown(on)
        if on then rows[#rows + 1] = entry end
    end
end

function Custom:AfterEdit()
    self:BindEditor()
    self:BindRail()
end

local function CheckRows(page, card, index)
    local rows = {}
    rows.res = page:AddRow(card, { kind = "select", label = index == 1 and "Watch" or "And watch", options = Model.RESOURCES,
        set = function(value) page:WriteCheck(index, "res", value) end })
    rows.op = page:AddRow(card, { kind = "select", label = "When it is", options = Model.COMBO_OPS,
        set = function(value) page:WriteCheck(index, "op", value) end })
    rows.aPct = page:AddRow(card, { kind = "range", label = "Value", min = 0, max = 100, step = 1, unit = " %",
        set = function(value) page:WriteCheck(index, "a", value) end })
    rows.aCount = page:AddRow(card, { kind = "range", label = "Points", min = 0, max = Model.COMBO_MAX, step = 1,
        set = function(value) page:WriteCheck(index, "a", value) end })
    rows.bPct = page:AddRow(card, { kind = "range", label = "Up to", min = 0, max = 100, step = 1, unit = " %",
        set = function(value) page:WriteCheck(index, "b", value) end })
    rows.bCount = page:AddRow(card, { kind = "range", label = "Up to", min = 0, max = Model.COMBO_MAX, step = 1,
        set = function(value) page:WriteCheck(index, "b", value) end })
    rows.ramp = page:AddRow(card, { kind = "range", label = "Fade in over", hint = "0 switches it on at once. 10 fades it in over 10 percent, so it never flickers at the line.", min = 0, max = Model.MAX_RAMP, step = 1, unit = " %",
        set = function(value) page:WriteCheck(index, "ramp", value) end })
    return rows
end

function Custom:BuildTryControls(card)
    self.try = {}
    for index = 1, Model.MAX_CHECKS do
        local slot = { value = { pct = 25, count = Model.COMBO_MAX } }
        slot.label = Text(card.frame, 11.5, COLOR.muted)
        slot.pct = Kit.MakeRange(card.frame, { min = 0, max = 100, step = 1, unit = " %" }, function(value)
            slot.value.pct = value
            self:BindPreview()
        end)
        slot.count = Kit.MakeRange(card.frame, { min = 0, max = Model.COMBO_MAX, step = 1 }, function(value)
            slot.value.count = value
            self:BindPreview()
        end)
        slot.pct:Set(slot.value.pct)
        slot.count:Set(slot.value.count)
        self.try[index] = slot
    end
end

function Custom:BuildPreview(card)
    local box = CreateFrame("Frame", nil, card.frame)
    local fill = Paint(box, COLOR.bg or { 0.04, 0.05, 0.07 }, 1)
    fill:SetAllPoints(box)
    Kit.Outline(box, COLOR.line)
    local edges = {}
    for index, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = box:CreateTexture(nil, "ARTWORK")
        edge:SetTexture(Kit.FLAT)
        edge:SetPoint(side == "RIGHT" and "TOPRIGHT" or "TOPLEFT", box, side == "RIGHT" and "TOPRIGHT" or "TOPLEFT", 0, 0)
        if side == "TOP" or side == "BOTTOM" then
            edge:ClearAllPoints()
            edge:SetPoint(side .. "LEFT", box, side .. "LEFT", 0, 0)
            edge:SetPoint(side .. "RIGHT", box, side .. "RIGHT", 0, 0)
            edge:SetHeight(6)
        else
            edge:SetPoint("BOTTOM" .. side, box, "BOTTOM" .. side, 0, 0)
            edge:SetWidth(6)
        end
        edges[index] = edge
    end
    local icon = box:CreateTexture(nil, "OVERLAY")
    icon:SetSize(30, 30)
    icon:SetPoint("BOTTOM", box, "BOTTOM", 0, 10)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local badge = box:CreateFontString(nil, "OVERLAY")
    badge:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
    badge:SetPoint("TOP", box, "TOP", 0, -12)
    local status = Text(card.frame, 11.5, COLOR.text)
    self.preview = { box = box, edges = edges, icon = icon, badge = badge, status = status }
end

function Custom:BuildEditor()
    local host = CreateFrame("Frame", nil, self.body)
    host:SetPoint("TOPLEFT", self.body, "TOPLEFT", RAIL_WIDTH + RAIL_GAP, 0)
    host:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", 0, 0)
    self.host = host
    local view = NewView(host)
    self.editor = view
    local child = view.child
    local spec = self.spec
    local page = self

    self.ruleCard = NewCard(child, "Rule")
    self.removeButton = Kit.MakeButton(self.ruleCard.frame, "Remove", function() page:RemoveAlert() end)
    self.removeButton.frame:SetPoint("TOPRIGHT", self.ruleCard.frame, "TOPRIGHT", -10, -5)
    self.nameRow = self:AddRow(self.ruleCard, { kind = "text", label = "Name", width = 210,
        set = function(value) page:Rename(value) end })
    self.enabledRow = self:AddRow(self.ruleCard, { kind = "toggle", label = "Enabled",
        set = function(value) page:Write("enabled", value) end })
    self.sentence = Text(self.ruleCard.frame, 13, COLOR.text)
    self.notes = Text(self.ruleCard.frame, 11.5, COLOR.muted)
    for _, region in ipairs({ self.sentence, self.notes }) do
        if region.SetWordWrap then region:SetWordWrap(true) end
        region:SetJustifyV("TOP")
    end
    self.ruleCard.content = function(card, width, y)
        local textWidth = width - 28
        self.sentence:ClearAllPoints()
        self.sentence:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 14, -(y + 8))
        self.sentence:SetWidth(textWidth)
        local sentenceHeight = self.sentence:GetStringHeight()
        self.notes:ClearAllPoints()
        self.notes:SetPoint("TOPLEFT", self.sentence, "BOTTOMLEFT", 0, -8)
        self.notes:SetWidth(textWidth)
        return y + 8 + sentenceHeight + 8 + self.notes:GetStringHeight() + 6
    end

    self.spellCard = NewCard(child, "Spell")
    self.spellRow = self:AddRow(self.spellCard, { kind = "text", label = "Spell ID", hint = "", width = 120, tip = "Visible in the spell tooltip when tooltip spell IDs are enabled. Numbers only.",
        set = function(value) page:CommitSpellId(value) end })
    self.exactRow = self:AddRow(self.spellCard, { kind = "toggle", label = "Use specific spell name", hint = "Use this when a spell has several ranks.",
        set = function(value) page:Write("acceptSpellName", value) end })
    self.nameMatchRow = self:AddRow(self.spellCard, { kind = "text", label = "Spell name to match", indent = 18, width = 190,
        set = function(value) page:Write("spellname", value) end })

    self.eventsCard = NewCard(child, "Events")
    self.chips = {}
    for _, event in ipairs(Model.EVENTS) do
        local key = event[1]
        if not Model.UNFIRED[key] then
            local chip = Kit.MakeChip(self.eventsCard.frame, event[2], function() page:ToggleEvent(key) end)
            chip.key = key
            chip.frame:HookScript("OnEnter", function() Kit.ShowTip(chip.frame, event[2], spec.eventTip(key)) end)
            chip.frame:HookScript("OnLeave", Kit.HideTip)
            self.chips[#self.chips + 1] = chip
        end
    end
    self.eventsNote = Text(self.eventsCard.frame, 11, COLOR.muted)
    self.eventsNote:SetText("It is best to keep the event conditions to the fewest you need.")
    self.eventsCard.content = function(card, width, y)
        local bottom = Kit.Flow(card.frame, self.chips, width - 24, 6, 12, y + 4, 28)
        self.eventsNote:ClearAllPoints()
        self.eventsNote:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 14, -(bottom + 2))
        return bottom + 22
    end

    self.triggerCard = NewCard(child, "Trigger")
    self.unitRow = self:AddRow(self.triggerCard, { kind = "select", label = "Whose", hint = "Party 1-4 gives each member their own badge.", options = Model.UNITS,
        set = function(value) page:WriteUnit(value) end })
    self.checkRows = { CheckRows(self, self.triggerCard, 1) }
    self.secondRow = self:AddRow(self.triggerCard, { kind = "toggle", label = "Second check (AND)", hint = "Both checks must hold at once.",
        set = function(value) page:SetSecond(value) end })
    self.checkRows[2] = CheckRows(self, self.triggerCard, 2)

    self.whenCard = NewCard(child, "Only when")
    self.combatRow = self:AddRow(self.whenCard, { kind = "select", label = "Combat", options = Model.COMBAT,
        set = function(value) page:Write("combat", value) end })
    self.zoneRow = self:AddRow(self.whenCard, { kind = "select", label = "Zone", options = Model.ZONES,
        set = function(value) page:Write("zone", value) end })
    self.formRow = self:AddRow(self.whenCard, { kind = "select", label = "Form or stance", hint = "Only your own forms are listed.", options = spec.forms(),
        set = function(value) page:Write("form", value) end })
    self.auraRow = self:AddRow(self.whenCard, { kind = "text", label = "Your buff", hint = "Exact buff name, for example Barkskin. Empty means no buff check.", width = 160,
        set = function(value) page:Write("aura", value) end })
    self.auraWantRow = self:AddRow(self.whenCard, { kind = "select", label = "That buff", options = Model.AURA_WANT, indent = 18,
        set = function(value) page:Write("auraWant", value) end })

    self.itemCard = NewCard(child, "Item")
    self.itemChips = {}
    for _, pick in ipairs(Model.ITEM_PICKS) do
        local key = pick[1]
        local chip = Kit.MakeChip(self.itemCard.frame, pick[2], function() page:PickItem(key) end)
        chip.key = key
        self.itemChips[#self.itemChips + 1] = chip
    end
    self.itemIdRow = self:AddRow(self.itemCard, { kind = "text", label = "Item ID", hint = "", width = 120, tip = "The number in the item's link or on a database site. Numbers only.",
        set = function(value) page:CommitItemId(value) end })
    self.itemWantRow = self:AddRow(self.itemCard, { kind = "select", label = "That item", options = Model.ITEM_WANT,
        set = function(value) page:Write("itemWant", value) end })
    self.itemStatus = Text(self.itemCard.frame, 11.5, COLOR.muted)
    if self.itemStatus.SetWordWrap then self.itemStatus:SetWordWrap(true) end
    self.itemStatus:SetJustifyV("TOP")
    self.itemCard.content = function(card, width, y)
        local bottom = Kit.Flow(card.frame, self.itemChips, width - 24, 6, 12, y + 4, 28)
        for _, row in ipairs(card.rows) do
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 8, -bottom)
            bottom = bottom + row.height
        end
        local text = self.itemStatus:GetText()
        if not self.itemStatus:IsShown() or not text or text == "" then return bottom end
        self.itemStatus:ClearAllPoints()
        self.itemStatus:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 14, -(bottom + 2))
        self.itemStatus:SetWidth(width - 28)
        return bottom + 6 + self.itemStatus:GetStringHeight()
    end

    self.showCard = NewCard(child, "Show")
    self.badgeRow = self:AddRow(self.showCard, { kind = "toggle", label = "Text badge", hint = "A word in the alert stack, pulsing gently.",
        set = function(value) page:WriteVisual("badge", value) end })
    self.glowRow = self:AddRow(self.showCard, { kind = "toggle", label = "Edge glow", hint = "Tints the edges of the screen in the alert colour.",
        set = function(value) page:WriteVisual("glow", value) end })
    self.glowStrengthRow = self:AddRow(self.showCard, { kind = "range", label = "Glow strength", indent = 18, min = 10, max = 100, step = 5, unit = " %",
        set = function(value) page:Write("glowStrength", value) end })
    self.edgeChips = {}
    for _, side in ipairs(Model.GLOW_SIDES) do
        local key = side[1]
        local chip = Kit.MakeChip(self.showCard.frame, side[2], function()
            local alert = page:Alert()
            if alert then page:Write(key, alert[key] == false) end
            page:AfterEdit()
        end)
        chip.key = key
        self.edgeChips[#self.edgeChips + 1] = chip
    end
    self.edgeLabel = Text(self.showCard.frame, 12.5, COLOR.text)
    self.edgeLabel:SetText("Glow edges")
    self.iconRow = self:AddRow(self.showCard, { kind = "toggle", label = "Icon", hint = "The spell icon, or a potion or ability icon for resources.",
        set = function(value) page:WriteVisual("icon", value) end })
    self.textRow = self:AddRow(self.showCard, { kind = "text", label = "Badge text", hint = "Empty uses the alert name. %name puts in the party member.", width = 170,
        set = function(value) page:Write("text", value) end })
    self.colorRow = self:AddRow(self.showCard, { kind = "color", label = "Colour",
        set = function(value) page:Write("color", value) end })
    self.durationRow = self:AddRow(self.showCard, { kind = "range", label = "Show for", min = 1, max = 10, step = 0.5, unit = " s",
        set = function(value) page:Write("duration", value) end })
    self.hideAfterRow = self:AddRow(self.showCard, { kind = "range", label = "Hide after", hint = "Off keeps it up while the rule holds.", min = 0, max = Model.SHOW_FOR_MAX, step = 1, unit = " s", zero = "Off",
        set = function(value) page:Write("showFor", value) end })
    self.testRow = self:AddRow(self.showCard, { kind = "button", label = "Try it on screen", hint = "Shows the visual for a few seconds and plays the sound.", button = "Test",
        onClick = function() page:Test() end })
    self:BuildPreview(self.showCard)
    self:BuildTryControls(self.showCard)
    self.showCard.content = function(card, width, y)
        local glow = self.edgesShown
        self.edgeLabel:SetShown(glow)
        for _, chip in ipairs(self.edgeChips) do chip.frame:SetShown(glow) end
        if glow then
            self.edgeLabel:ClearAllPoints()
            self.edgeLabel:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 30, -(y + 8))
            y = Kit.Flow(card.frame, self.edgeChips, width - 140, 6, 120, y + 4, 28)
        end
        local preview = self.preview
        preview.box:ClearAllPoints()
        preview.box:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 12, -(y + 8))
        preview.box:SetSize(width - 24, PREVIEW_HEIGHT)
        local bottom = y + 8 + PREVIEW_HEIGHT + 6
        preview.status:ClearAllPoints()
        preview.status:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 14, -bottom)
        preview.status:SetWidth(width - 28)
        bottom = bottom + 18
        for _, slot in ipairs(self.try) do
            local shown = slot.shown
            slot.label:SetShown(shown)
            slot.pct.frame:SetShown(shown and not slot.plain)
            slot.count.frame:SetShown(shown and slot.plain)
            if shown then
                slot.label:ClearAllPoints()
                slot.label:SetPoint("TOPLEFT", card.frame, "TOPLEFT", 14, -(bottom + 5))
                local control = slot.plain and slot.count or slot.pct
                control.frame:ClearAllPoints()
                control.frame:SetPoint("TOPRIGHT", card.frame, "TOPRIGHT", -12, -(bottom + 2))
                bottom = bottom + TRY_ROW
            end
        end
        return bottom + 4
    end

    self.soundCard = NewCard(child, "Sound and chat")
    self.playRow = self:AddRow(self.soundCard, { kind = "toggle", label = "Play a sound",
        hint = "Put your ogg, mp3 or wav in the CustomSounds folder of the addon.",
        set = function(value) page:Write("playSound", value) end })
    self.soundRow = self:AddRow(self.soundCard, { kind = "text", label = "Sound file", width = 170, indent = 18, tip = "Place your ogg, mp3 or wav custom sound in the CustomSounds folder in Interface/Addons/SoundAlerter/.",
        button = { label = "Play", onClick = function()
            local alert = page:Alert()
            if alert then spec.play(Model.SoundPath(alert, spec.soundFolder)) end
        end },
        set = function(value) page:Write("soundfilepath", value) end })
    self.chatRow = self:AddRow(self.soundCard, { kind = "toggle", label = "Chat alert", hint = "Also say it in chat. Channels: Voice Alerts, Chat Alerts tab, Custom alerts row.",
        set = function(value) page:Write("chatAlert", value) end })
    self.chatTextRow = self:AddRow(self.soundCard, { kind = "text", label = "Chat alert text", full = true, tip = "For example #enemy# casted #spell# on me! Use %t when you cast the spell on an enemy.",
        set = function(value) page:Write("chatalerttext", value) end })

    self.moreDivider = NewDivider(child, "MORE OPTIONS")
    self.sourceCard = NewCard(child, "Source")
    self.sourceUnit = self:AddRow(self.sourceCard, { kind = "select", label = "Source unit", hint = "Is the caster your target, focus or mouseover?", options = spec.units,
        set = function(value) page:Write("sourceuidfilter", value) end })
    self.sourceType = self:AddRow(self.sourceCard, { kind = "select", label = "Source of the spell", hint = "Leave on Any if a spell landed on you.", options = spec.types,
        set = function(value) page:Write("sourcetypefilter", value) end })
    self.sourceName = self:AddRow(self.sourceCard, { kind = "text", label = "Custom source name", hint = "A specific player or boss.", width = 170,
        set = function(value) page:Write("sourcecustomname", value) end })
    self.destCard = NewCard(child, "Destination")
    self.destUnit = self:AddRow(self.destCard, { kind = "select", label = "Destination unit", hint = "Was the spell aimed at your target, focus or mouseover?", options = spec.units,
        set = function(value) page:Write("destuidfilter", value) end })
    self.destType = self:AddRow(self.destCard, { kind = "select", label = "Spell destination", hint = "Who was afflicted. Leave on Any for casts and buffs.", options = spec.types,
        set = function(value) page:Write("desttypefilter", value) end })
    self.destName = self:AddRow(self.destCard, { kind = "text", label = "Custom destination name", hint = "A specific player or boss.", width = 170,
        set = function(value) page:Write("destcustomname", value) end })

    self.placeDivider = NewDivider(child, "EVERY ALERT")
    self.placeCard = NewCard(child, "Placement")
    self.moveRow = self:AddRow(self.placeCard, { kind = "toggle", label = "Move the alerts", hint = "Shows every badge and icon in its place so you can drag the stack. Turn it off when you are done.",
        set = function(value) spec.setDisplay("locked", not value) end })
    self.badgeSizeRow = self:AddRow(self.placeCard, { kind = "range", label = "Badge size", min = 12, max = 34, step = 1,
        set = function(value) spec.setDisplay("badgeSize", value) end })
    self.iconSizeRow = self:AddRow(self.placeCard, { kind = "range", label = "Icon size", min = 20, max = 64, step = 2,
        set = function(value) spec.setDisplay("iconSize", value) end })
    self.iconSideRow = self:AddRow(self.placeCard, { kind = "select", label = "Icon position", hint = "Where an alert's icon sits next to its text.", options = { { "above", "Above" }, { "below", "Below" }, { "left", "Left" }, { "right", "Right" } },
        set = function(value) spec.setDisplay("iconSide", value) end })
    self.pulseRow = self:AddRow(self.placeCard, { kind = "toggle", label = "Pulse badges", hint = "Badges breathe gently while they show.",
        set = function(value) spec.setDisplay("pulse", value) end })
    self.resetRow = self:AddRow(self.placeCard, { kind = "button", label = "Reset position", button = "Reset",
        onClick = function() spec.resetPosition() end })

    self.none = Text(host, 12.5, COLOR.muted, "CENTER")
    self.none:SetPoint("CENTER", host, "CENTER", 0, 20)
    self.none:SetText("Nothing selected. Create an alert on the left.")

    self.spellCards = { self.spellCard, self.eventsCard, self.showCard, self.soundCard }
    self.resourceCards = { self.triggerCard, self.whenCard, self.itemCard, self.showCard, self.soundCard }
    self.allCards = { self.ruleCard, self.spellCard, self.eventsCard, self.triggerCard, self.whenCard, self.itemCard, self.showCard, self.soundCard, self.sourceCard, self.destCard, self.placeCard }

    view.onWidth = function(width)
        self.width = width
        self:Layout()
    end
end

function Custom:Layout()
    local width = self.width
    if not width then return end
    local alert = self:Alert()
    local child = self.editor.child
    local resource = Model.IsResource(alert)
    local used = {}
    local order = { self.ruleCard }
    for _, card in ipairs(resource and self.resourceCards or self.spellCards) do order[#order + 1] = card end
    local y = 0
    for _, card in ipairs(order) do
        used[card] = true
        y = y + PlaceCard(card, child, 0, y, width) + 12
    end
    local more = not resource
    self.moreDivider.line:SetShown(more)
    self.moreDivider.label:SetShown(more)
    if more then
        y = PlaceDivider(self.moreDivider, child, width, y - 4)
        for _, card in ipairs({ self.sourceCard, self.destCard }) do
            used[card] = true
            y = y + PlaceCard(card, child, 0, y, width) + 12
        end
    end
    y = PlaceDivider(self.placeDivider, child, width, y - 4)
    used[self.placeCard] = true
    y = y + PlaceCard(self.placeCard, child, 0, y, width) + 12
    for _, card in ipairs(self.allCards) do card.frame:SetShown(used[card] and true or false) end
    self.editor:SetContentHeight(y + 8)
end

local function Visible(...)
    local set = {}
    for index = 1, select("#", ...) do
        local entry = select(index, ...)
        if entry then set[entry] = true end
    end
    return set
end

function Custom:BindChecks(alert)
    local visible = { [self.unitRow] = true, [self.secondRow] = true }
    self.unitRow.control:Set(alert.unit)
    self.secondRow.control:Set(#alert.checks > 1)
    self.secondRow:SetActive(true)
    for index = 1, Model.MAX_CHECKS do
        local rows, check = self.checkRows[index], alert.checks[index]
        if check then
            local plain = Model.PLAIN[check.res] and true or false
            rows.res.control:SetOptions(Model.ResourceOptions(alert.unit))
            rows.res.control:Set(check.res)
            rows.op.control:SetOptions(Model.OpOptions(check.res))
            rows.op.control:Set(check.op)
            local a = plain and rows.aCount or rows.aPct
            local b = plain and rows.bCount or rows.bPct
            a.control:Set(check.a)
            b.control:Set(check.b)
            a.labelText:SetText(check.op == "between" and "From" or (plain and "Points" or "Value"))
            visible[rows.res], visible[rows.op], visible[a] = true, true, true
            if check.op == "between" then visible[b] = true end
            if not plain and (check.op == "below" or check.op == "above") then
                rows.ramp.control:Set(check.ramp or 0)
                visible[rows.ramp] = true
            end
        end
    end
    self:ShowRows(self.triggerCard, visible)
end

function Custom:BindWhen(alert)
    self.combatRow.control:Set(alert.combat)
    self.zoneRow.control:Set(alert.zone)
    self.formRow.control:SetOptions(self.spec.forms())
    self.formRow.control:Set(alert.form)
    self.auraRow.control:Set(alert.aura)
    self.auraWantRow.control:Set(alert.auraWant)
    self:ShowRows(self.whenCard, Visible(self.combatRow, self.zoneRow, self.formRow, self.auraRow, alert.aura ~= "" and self.auraWantRow))
end

function Custom:BindItem(alert)
    local item = alert.item or ""
    local pick = Model.ItemPick(item)
    for _, chip in ipairs(self.itemChips) do chip:Set(chip.key == pick, true) end
    local byId = pick == "id"
    if byId then
        self.itemIdRow.control:Set(item == "id" and "" or item)
        local name = item ~= "id" and self.spec.itemName(tonumber(item)) or nil
        self.itemIdRow:SetHint(item == "id" and "Type the item's ID." or (name and ("Item: " .. name) or "Unknown item ID"), (item ~= "id" and not name) and DANGER or nil)
    end
    self.itemWantRow.control:Set(alert.itemWant or "ready")
    self:ShowRows(self.itemCard, Visible(byId and self.itemIdRow, item ~= "" and self.itemWantRow))
    local status = item ~= "" and item ~= "id" and self.spec.itemStatus(item) or nil
    self.itemStatus:SetText(status or "")
    self.itemStatus:SetShown(status ~= nil)
end

function Custom:BindShow(alert)
    local visual = alert.visual or {}
    self.badgeRow.control:Set(visual.badge and true or false)
    self.glowRow.control:Set(visual.glow and true or false)
    self.glowStrengthRow.control:Set(alert.glowStrength or Model.GLOW_STRENGTH)
    self.edgesShown = visual.glow and true or false
    for _, chip in ipairs(self.edgeChips) do chip:Set(alert[chip.key] ~= false, true) end
    self.iconRow.control:Set(visual.icon and true or false)
    self.textRow.control:Set(alert.text or "")
    self.colorRow.control:Set(alert.color)
    self.durationRow.control:Set(alert.duration or Model.DURATION)
    local resource = Model.IsResource(alert)
    if resource then self:BindHideAfter(alert) end
    self:ShowRows(self.showCard, Visible(self.badgeRow, self.glowRow, visual.glow and self.glowStrengthRow, self.iconRow, self.textRow, self.colorRow, not resource and self.durationRow, resource and self.hideAfterRow, self.testRow))
    for index, slot in ipairs(self.try) do
        local check = Model.IsResource(alert) and alert.checks[index]
        slot.shown = check and true or false
        if check then
            slot.plain = Model.PLAIN[check.res] and true or false
            slot.check = check
        end
    end
    self:BindPreview()
end

local WHOSE = { player = "Your", target = "Target", focus = "Focus", pet = "Pet", party = "Party member" }

function Custom:BindPreview()
    local alert = self:Alert()
    local preview = self.preview
    if not alert or not preview then return end
    local alpha = 1
    if Model.IsResource(alert) then
        for _, slot in ipairs(self.try) do
            local check = slot.shown and slot.check
            if check then
                local value = slot.plain and slot.value.count or slot.value.pct
                local kind, points = Model.Points(check)
                alpha = alpha * Model.Evaluate(kind, points, Model.Fraction(check.res, value))
                local resLabel = check.res == "combo" and "combo points" or check.res
                slot.label:SetText("Try " .. WHOSE[alert.unit]:lower() .. " " .. resLabel .. " at")
            end
        end
    end
    local color = alert.color or {}
    local r, g, b = color.r or 1, color.g or 0.5, color.b or 0.1
    local visual = alert.visual or {}
    preview.badge:SetText(Model.BadgeText(alert, "Velyn"))
    preview.badge:SetTextColor(r, g, b, 1)
    preview.badge:SetShown(visual.badge and true or false)
    preview.badge:SetAlpha(alpha)
    preview.icon:SetTexture(Model.Icon(alert, self.spec.icon(tonumber(alert.spellid))) or QUESTION)
    preview.icon:SetShown(visual.icon and true or false)
    preview.icon:SetAlpha(alpha)
    local strength = (alert.glowStrength or Model.GLOW_STRENGTH) / 100
    for index, edge in ipairs(preview.edges) do
        local side = Model.GLOW_SIDES[index]
        edge:SetVertexColor(r, g, b, strength * alpha)
        edge:SetShown(visual.glow and alert[side[1]] ~= false or false)
    end
    local status
    if not (visual.badge or visual.glow or visual.icon) then
        status = "Nothing to show: turn on a badge, the glow or an icon."
    elseif not Model.IsResource(alert) then
        status = "Shows for " .. (alert.duration or Model.DURATION) .. " seconds each time the event happens."
    elseif alpha >= 0.99 then
        status = "|cff3ddc97Showing|r at these values."
    elseif alpha <= 0.01 then
        status = "Hidden at these values."
    else
        status = string.format("|cff3ddc97Fading in|r: %d%% strength at these values.", math.floor(alpha * 100 + 0.5))
    end
    preview.status:SetText(status)
end

function Custom:BindSound(alert)
    local canSound = Model.CanSound(alert)
    self.playRow.control:Set(Model.PlaysSound(alert) and canSound)
    self.soundRow.control:Set(alert.soundfilepath or "")
    self.chatRow.control:Set(alert.chatAlert and canSound)
    self.chatTextRow.control:Set(alert.chatalerttext or "")
    self.playRow:SetActive(canSound)
    self.chatRow:SetActive(canSound)
    self.soundRow:SetActive(canSound and Model.PlaysSound(alert))
    self.chatTextRow:SetActive(canSound and alert.chatAlert and true or false)
    if canSound then
        self.playRow:SetHint(Model.IsResource(alert) and "Plays once each time the rule becomes true. Put the file in the CustomSounds folder." or "Put your ogg, mp3 or wav in the CustomSounds folder of the addon.")
    elseif alert.unit ~= "player" then
        self.playRow:SetHint("Only your own combo points can play a sound. Other units are hidden from addons.", DANGER)
    else
        self.playRow:SetHint("The game hides this value from addons, so it can only show a visual.", DANGER)
    end
end

function Custom:BindSpell(alert)
    self.spellRow.control:Set(alert.spellid or "")
    local hint, level = Model.SpellHint(alert)
    self.spellRow:SetHint(hint, level == "bad" and DANGER or nil)
    self.exactRow.control:Set(alert.acceptSpellName and true or false)
    self.nameMatchRow.control:Set(alert.spellname or "")
    self.nameMatchRow:SetActive(alert.acceptSpellName and true or false)
    for _, chip in ipairs(self.chips) do
        chip:Set(alert.eventtype and alert.eventtype[chip.key] and true or false, true)
    end
    self.sourceUnit.control:Set(alert.sourceuidfilter or "any")
    self.sourceType.control:Set(alert.sourcetypefilter)
    self.sourceName.control:Set(alert.sourcecustomname or "")
    self.sourceName:SetActive(Model.CustomNameActive(alert, "source"))
    self.destUnit.control:Set(alert.destuidfilter or "any")
    self.destType.control:Set(alert.desttypefilter)
    self.destName.control:Set(alert.destcustomname or "")
    self.destName:SetActive(Model.CustomNameActive(alert, "dest"))
end

function Custom:BindPlacement()
    local db = self.spec.displayDb() or {}
    self.moveRow.control:Set(db.locked == false)
    self.badgeSizeRow.control:Set(db.badgeSize or 20)
    self.iconSizeRow.control:Set(db.iconSize or 36)
    self.iconSideRow.control:Set(db.iconSide or "above")
    self.pulseRow.control:Set(db.pulse ~= false)
end

function Custom:BindEditor()
    local alert = self:Alert()
    self.editor.frame:SetShown(alert ~= nil)
    self.none:SetShown(alert == nil)
    if not alert then return end
    Model.Normalize(alert)
    self.nameRow.control:Set(alert.name or self.key)
    self.enabledRow.control:Set(Model.IsEnabled(alert))
    self.ruleCard.title:SetText(Model.IsResource(alert) and "Resource rule" or "Spell rule")
    local ctx = self.ctx
    ctx.formName = alert.form and alert.form > 0 and self.spec.formName(alert.form) or nil
    ctx.unitName = "Name"
    ctx.itemName = tonumber(alert.item) and self.spec.itemName(tonumber(alert.item)) or nil
    self.sentence:SetText(Model.Describe(alert, ctx))
    self.notes:SetText(table.concat(Model.Explain(alert), "\n"))
    if Model.IsResource(alert) then
        self:BindChecks(alert)
        self:BindWhen(alert)
        self:BindItem(alert)
    else
        self:BindSpell(alert)
    end
    self:BindShow(alert)
    self:BindSound(alert)
    self:BindPlacement()
    SetLabel(self.removeButton, self.armed == "remove" and "Really remove?" or "Remove")
    self:Layout()
end

function Custom:BindHeader()
    SetIf(self.sub, "cached", Model.HeaderText(#self.keys))
end

function Custom:BuildHeader()
    local frame = self.frame
    self.title = Text(frame, 20, COLOR.accent)
    self.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -2)
    self.title:SetText("Custom alerts")
    self.sub = Text(frame, 11.5, COLOR.muted)
    self.sub:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -4)
    self.sub:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
end

function Custom:Refresh()
    if not self.spec.db() then return end
    self.armed = nil
    local custom = self:Custom()
    for _, alert in pairs(custom) do Model.Normalize(alert) end
    self.keys = Model.Sorted(custom, self.keys)
    if not self:Alert() then self.key = self.keys[1] end
    self.top = List.ClampTop(self.top, #self.keys, self.railRows)
    self:BindRail()
    self:BindEditor()
    self:BindHeader()
    self:Layout()
end

local function BuildPage(spec)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    local page = { frame = frame, spec = spec, keys = {}, top = 1, ctx = {} }
    for name, method in pairs(Custom) do page[name] = method end
    page:BuildHeader()
    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -HEADER_HEIGHT)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    page.body = body
    page:BuildRail()
    page:BuildEditor()
    frame:SetScript("OnHide", function()
        page.armed = nil
        Kit.HideTip()
    end)
    return page
end

local cache = setmetatable({}, { __mode = "k" })

local function GetPage(spec)
    local page = cache[spec]
    if not page then
        page = BuildPage(spec)
        cache[spec] = page
    end
    return page
end

local WidgetMethods = {}

function WidgetMethods:OnAcquire()
    self.frame:SetHeight(Kit.PAGE_HEIGHT)
    self.frame:Show()
end

function WidgetMethods:OnRelease()
    local page = self.page
    if page then
        page.frame:Hide()
        page.frame:SetParent(UIParent)
    end
    self.page = nil
end

function WidgetMethods:SetText() end
function WidgetMethods:SetFontObject() end

function WidgetMethods:SetCustomData(spec)
    if type(spec) ~= "table" or not spec.db then return end
    local page = GetPage(spec)
    self.page = page
    page.frame:SetParent(self.frame)
    page.frame:ClearAllPoints()
    page.frame:SetAllPoints(self.frame)
    page.frame:Show()
    page:Refresh()
    FX.SlideIn(page.frame, self.frame)
    Kit.FitWidget(self)
end

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetHeight(Kit.PAGE_HEIGHT)
    local widget = { type = WIDGET, frame = frame }
    frame.obj = widget
    for name, method in pairs(WidgetMethods) do widget[name] = method end
    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(WIDGET, Constructor, 1)

SoundAlerter.CustomPage = { Get = GetPage }

do
local SOUND_FOLDER = "Interface\\Addons\\SoundAlerter\\CustomSounds\\"

local function Forms()
    local options = { { 0, "Any" }, { -1, "No form" } }
    if not (GetNumShapeshiftForms and GetShapeshiftFormInfo) then return options end
    local Plain = SA_COMPAT.Plain
    local count = Plain(GetNumShapeshiftForms()) or 0
    for index = 1, count do
        local _, _, _, spellID = GetShapeshiftFormInfo(index)
        spellID = Plain(spellID)
        if spellID then
            local name = SA_COMPAT.GetSpellInfo(spellID)
            options[#options + 1] = { spellID, name or ("Form " .. index) }
        end
    end
    return options
end

function SoundAlerter:BuildCustomAlertOptions()
    local spec = self.customSpec
    if not spec then
        local Model = SA_CustomModel
        local L = LibStub("AceLocale-3.0"):GetLocale("SoundAlerter")
        local icons = {}
        local function display() return SoundAlerter.CustomAlerts end
        spec = {
            db = function() return SoundAlerter.db1 and SoundAlerter.db1.profile end,
            custom = function()
                local profile = SoundAlerter.db1.profile
                profile.custom = profile.custom or {}
                return profile.custom
            end,
            newName = function(kind)
                if kind == "potion" then return Model.POTION_NAME end
                return kind == "resource" and "New resource alert" or L["New Alert"]
            end,
            itemName = function(id) return id and SA_COMPAT.ItemName(id) or nil end,
            itemStatus = function(key)
                local module = display()
                return module and module.ItemStatus and module:ItemStatus(key) or nil
            end,
            everything = function() return COMBATLOG_FILTER_EVERYTHING end,
            soundFolder = SOUND_FOLDER,
            lookup = function(id) return (SA_COMPAT.GetSpellInfo(id)) end,
            icon = function(id)
                if not id then return nil end
                local icon = icons[id]
                if not icon then
                    local _, _, texture = SA_COMPAT.GetSpellInfo(id)
                    icon = texture
                    icons[id] = icon
                end
                return icon
            end,
            forms = Forms,
            formName = function(spellID) return (SA_COMPAT.GetSpellInfo(spellID)) end,
            play = function(path) SoundAlerter:PlayVoice(path) end,
            flash = function(alert)
                local module = display()
                if module and module.Flash then module:Flash(alert, tonumber(alert.spellid)) end
            end,
            invalidate = function() SoundAlerter:InvalidateTrackedAuraIDs() end,
            rebuild = function()
                local module = display()
                if module and module.Rebuild then module:Rebuild() end
            end,
            displayDb = function()
                local module = display()
                return module and module.db
            end,
            setDisplay = function(path, value)
                local module = display()
                if module and module.SetSetting then module:SetSetting(path, value) end
            end,
            resetPosition = function()
                local module = display()
                if module and module.ResetPosition then module:ResetPosition() end
            end,
            print = function(text) SoundAlerter:Print(text) end,
            eventTip = function(key) return SoundAlerter.SA_EVENT[key] or key end,
            units = Model.Options(SoundAlerter.SA_UNIT, Model.UNIT_ORDER),
            types = Model.Options(SoundAlerter.SA_TYPE, SoundAlerter.SA_TYPE_ORDER),
        }
        self.customSpec = spec
    end
    return {
        type = 'group',
        name = "Custom alerts",
        icon = "Interface\\Icons\\INV_Misc_Wrench_01",
        desc = "Your own alerts: a sound, chat line or visual for any spell event, and a badge, edge glow or icon when health, mana, rage, energy or combo points cross your line.",
        order = 4,
        args = {
            page = {
                type = 'description',
                name = "Custom alerts could not draw its page.",
                dialogControl = "SoundAlerterCustomPage",
                arg = spec,
                order = 1,
            },
        },
    }
end
end
