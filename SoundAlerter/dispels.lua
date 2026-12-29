local Dispels = {}

local Model = SA_DispelModel
local Data = SA_DispelData
local Plain = SA_COMPAT.Plain
local math_floor, math_max = math.floor, math.max

local NAME = "Debuff removal"
local OWNER = "dispels"
local TINT = { 0.88, 0.545, 1 }
local WHITE = { 1, 1, 1 }
local PLAIN = {
    bare = true, plate = { 0.039, 0.047, 0.063, 0.6 }, line = { 0.29, 0.333, 0.408 }, key = { 0.95, 0.76, 0.31 },
    name = { 1, 1, 1 }, word = { 0.725, 0.765, 0.827 }, edge = { 0.29, 0.333, 0.408 }, second = { 0.29, 0.333, 0.408 },
}
local FONT = "Fonts\\ARIALN.TTF"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local SYMBOL = "Interface\\RaidFrame\\Raid-Icon-Debuff"
local CHIME_FILE = "cleansechime.mp3"
local FILTER = "HARMFUL|RAID"
local LEARN_FILTER = "HARMFUL"
local SIZE, HOME_X, HOME_Y = 36, -300, 60
local ICON_CROP = 0.08
local PAD, GAP, SPACE = 4, 5, 7
local TEXT_RATIO, CELL_RATIO, WORDS_RATIO = 2.6, 2.1, 0.95
local PER_PERSON = 2
local BAR_HEIGHT = 4
local POP_SCALE, POP_TIME = 1.35, 0.18
local SETTLE = 0.3
local DEMO = 6
local STYLE_ICON, STYLE_TINT = 2, 3
Dispels.keys = { "cleanse" }
Dispels.tab = { key = "cleanse", label = "Debuff removal", groups = { "Debuff removal", "Sounds" } }
local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE" }
Dispels.SAMPLES = {
    { kind = "Curse", who = "You", spell = "Curse of Tongues", icon = "Interface\\Icons\\Spell_Shadow_CurseOfTounges", left = "14", at = 1 },
    { kind = "Poison", who = "Party member", spell = "Venom Spit", icon = "Interface\\Icons\\Spell_Nature_CorrosiveBreath", left = "8", at = 2 },
}

Dispels.WATCHES = { { "both", "You and your party" }, { "you", "Only you" }, { "party", "Only your party" } }
Dispels.TYPES = { { "word", "Coloured edge and the word" }, { "symbol", "Coloured edge and symbol" }, { "edge", "Coloured edge only" } }
Dispels.TIMES = { { "number", "Seconds on the icon" }, { "sweep", "Dark sweep" }, { "bar", "Thin bar" }, { "off", "Off" } }

local WORDS, TINTS = {}, {}
for kind, color in pairs(Model.COLORS) do
    WORDS[kind] = ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, kind)
end

local function Fighting() return InCombatLockdown() and true or false end

local function tints()
    if not next(TINTS) then
        for kind, color in pairs(Model.COLORS) do TINTS[kind] = CreateColor(color[1], color[2], color[3], 1) end
    end
    return TINTS
end

local function crispText(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, size, "")
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetTextColor(color[1], color[2], color[3], 1)
    text:SetWordWrap(false)
    return text
end

local Card = {}
Card.__index = Card

function Dispels.Card(frame)
    local card = setmetatable({ frame = frame }, Card)
    card.area = frame:CreateTexture(nil, "BACKGROUND")
    card.area:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    card.skin = SA_BarTheme.Skin(frame, card.area)
    card.edge = frame:CreateTexture(nil, "BORDER")
    card.edge:SetTexture(FLAT)
    card.icon = frame:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    card.icon:SetPoint("TOPLEFT", card.edge, "TOPLEFT", 2, -2)
    card.icon:SetPoint("BOTTOMRIGHT", card.edge, "BOTTOMRIGHT", -2, 2)
    card.name = crispText(frame, 14, WHITE)
    card.word = crispText(frame, 12, WHITE)
    card.spell = crispText(frame, 12, WHITE)
    card.time = crispText(frame, 16, WHITE)
    card.time:SetPoint("CENTER", card.icon, "CENTER", 0, 0)
    card.symbol = frame:CreateTexture(nil, "OVERLAY")
    card.symbol:SetPoint("CENTER", card.edge, "TOPRIGHT", -2, -2)
    return card
end

function Dispels.CardSize(side, wide)
    if wide then return math_floor(side * CELL_RATIO + 0.5) + PAD * 2, side + math_floor(side * WORDS_RATIO + 0.5) + PAD * 2 end
    return side + SPACE + math_floor(side * TEXT_RATIO + 0.5) + PAD * 2, side + PAD * 2
end

function Card:Layout(look)
    local side, wide, theme = look.side, look.wide, look.theme
    local width, height = Dispels.CardSize(side, wide)
    if self.theme ~= theme then
        self.theme = theme
        self.skin:Paint(theme, 1)
        self.name:SetTextColor(theme.name[1], theme.name[2], theme.name[3], 1)
        self.spell:SetTextColor(theme.word[1], theme.word[2], theme.word[3], 1)
    end
    self.symbol:SetAlpha(look.kind == "symbol" and 1 or 0)
    self.word:SetAlpha(look.kind == "word" and 1 or 0)
    self.spell:SetAlpha(look.kind == "word" and 0 or 1)
    if self.side == side and self.wide == wide then return end
    self.side, self.wide = side, wide
    self.area:SetSize(width, height)
    self.edge:SetSize(side, side)
    local mark = math_max(12, math_floor(side * 0.4 + 0.5))
    self.symbol:SetSize(mark, mark)
    self.name:SetFont(FONT, math_max(12, math_floor(side * 0.39 + 0.5)), "")
    self.time:SetFont(FONT, math_max(12, math_floor(side * 0.46 + 0.5)), "")
    self.edge:ClearAllPoints()
    self.name:ClearAllPoints()
    self.edge:SetPoint(wide and "TOP" or "TOPLEFT", self.area, wide and "TOP" or "TOPLEFT", wide and 0 or PAD, -PAD)
    local textWide = wide and width - 4 or width - side - PAD * 2 - SPACE
    local justify = wide and "CENTER" or "LEFT"
    if wide then
        self.name:SetPoint("TOP", self.edge, "BOTTOM", 0, -2)
    else
        self.name:SetPoint("BOTTOMLEFT", self.edge, "RIGHT", SPACE, 0)
    end
    self.name:SetWidth(textWide)
    self.name:SetJustifyH(justify)
    for _, text in ipairs({ self.word, self.spell }) do
        text:SetFont(FONT, math_max(11, math_floor(side * 0.33 + 0.5)), "")
        text:SetWidth(textWide)
        text:SetJustifyH(justify)
        text:ClearAllPoints()
        if wide then text:SetPoint("TOP", self.name, "BOTTOM", 0, -1) else text:SetPoint("TOPLEFT", self.edge, "RIGHT", SPACE, 0) end
    end
end

function Card:Sweep()
    if not self.sweep then
        self.sweep = CreateFrame("Cooldown", nil, self.frame, "CooldownFrameTemplate")
        self.sweep:SetAllPoints(self.icon)
        self.sweep:SetHideCountdownNumbers(true)
        self.sweep:EnableMouse(false)
    end
    return self.sweep
end

function Card:Bar()
    if not self.bar then
        self.bar = CreateFrame("StatusBar", nil, self.frame)
        self.bar:SetStatusBarTexture(FLAT)
        self.bar:SetPoint("BOTTOMLEFT", self.icon, "BOTTOMLEFT", 0, 0)
        self.bar:SetPoint("BOTTOMRIGHT", self.icon, "BOTTOMRIGHT", 0, 0)
        self.bar:SetHeight(BAR_HEIGHT)
        self.bar:EnableMouse(false)
        self.bar:SetStatusBarColor(1, 1, 1, 1)
    end
    return self.bar
end

function Card:Fill(sample, look)
    local color = Model.COLORS[sample.kind]
    self.edge:SetVertexColor(color[1], color[2], color[3], 1)
    self.icon:SetTexture(sample.icon)
    self.name:SetText(sample.who)
    self.word:SetText(WORDS[sample.kind])
    self.spell:SetText(sample.spell)
    self.time:SetText(look.time == "number" and sample.left or "")
    self.symbol:SetTexture(SYMBOL .. sample.kind)
    if look.time == "bar" then
        local bar = self:Bar()
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0.6)
    end
    if self.bar then self.bar:SetShown(look.time == "bar") end
end

local function tryCall(card, method, ...)
    local button = card.frame
    local ok, err = pcall(button[method], button, ...)
    if not ok then
        Dispels.refused = Dispels.refused or {}
        Dispels.refused[method] = tostring(err):sub(1, 120)
    end
    return ok
end

local function secondsFormatter()
    local formatter = Dispels.formatter
    if formatter ~= nil then return formatter or nil end
    formatter = false
    local create = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if create then
        local ok, made = pcall(create)
        local modes = Enum and Enum.NumericRuleFormatRounding
        local rule = { threshold = 0, step = 1, rounding = modes and modes.Down or 2, format = "%d" }
        if ok and made and pcall(made.SetBreakpoints, made, { rule }) then formatter = made end
    end
    Dispels.formatter = formatter
    return formatter or nil
end

function Card:Hand()
    local button = self.frame
    button:SetIcon(self.icon)
    button:SetSpellName(self.spell)
    if not tryCall(self, "AddDispelTypeTexture", self.edge, { style = STYLE_TINT, customDispelColorMap = tints() }) then
        self.edge:SetVertexColor(TINT[1], TINT[2], TINT[3], 1)
        tryCall(self, "AddDispelTypeTexture", self.edge, {})
    end
    tryCall(self, "AddDispelTypeTexture", self.symbol, { style = STYLE_ICON })
    if not tryCall(self, "SetDispelTypeText", self.word, { customDispelTextMap = WORDS }) then
        tryCall(self, "SetDispelTypeText", self.word)
    end
    local pop = button:CreateAnimationGroup()
    local shrink = pop:CreateAnimation("Scale")
    shrink:SetOrigin("CENTER", 0, 0)
    shrink:SetScaleFrom(POP_SCALE, POP_SCALE)
    shrink:SetScaleTo(1, 1)
    shrink:SetDuration(POP_TIME)
    shrink:SetSmoothing("OUT")
    self.pop = pop
end

function Card:Bind(look)
    if self.timed ~= look.time then
        if self.timed == "number" then
            tryCall(self, "ClearDurationText")
            self.time:SetText("")
        elseif self.timed == "sweep" then
            tryCall(self, "ClearDurationCooldown")
            self.sweep:Hide()
        elseif self.timed == "bar" then
            tryCall(self, "ClearDurationBar")
            self.bar:Hide()
        end
        self.timed = look.time
        if look.time == "number" then
            local formatter = secondsFormatter()
            if not (formatter and tryCall(self, "SetDurationText", self.time, { textFormatter = formatter })) then
                tryCall(self, "SetDurationText", self.time)
            end
        elseif look.time == "sweep" then
            self:Sweep():Show()
            tryCall(self, "SetDurationCooldown", self.sweep)
        elseif look.time == "bar" then
            local directions = Enum and Enum.StatusBarTimerDirection
            self:Bar():Show()
            tryCall(self, "SetDurationBar", self.bar, { direction = directions and directions.RemainingTime or 1 })
        end
    end
    if self.popping ~= look.pop then
        self.popping = look.pop
        tryCall(self, look.pop and "AddAuraAssignedAnimation" or "RemoveAuraAssignedAnimation", self.pop)
    end
end

local function reach(card, look)
    local width, height = Dispels.CardSize(look.side, look.wide)
    card.frame:SetSize(look.wide and width or width + GAP, look.wide and height + GAP or height)
end

function Dispels:Attach(owner)
    self.addon, self.screen = owner.addon, owner.screen
    self.look = {}
end

function Dispels.Theme(key) return SA_BarTheme.Get(key, PLAIN) end

function Dispels.Read(look, settings)
    look.side = settings.cleanseSize or SIZE
    look.wide = settings.cleanseOrientation == "horizontal"
    look.theme = Dispels.Theme(settings.cleanseTheme)
    look.kind = settings.cleanseType or "word"
    look.time = settings.cleanseTime or "number"
    look.pop = settings.cleansePop ~= false
    return look
end

function Dispels:Kinds()
    local _, class = UnitClass("player")
    return Model.Removes(Plain(class) or "")
end

function Dispels:Known()
    local global = self.addon.db1.global
    global.cleanseKnown = global.cleanseKnown or {}
    return global.cleanseKnown
end

function Dispels:Place(frame, index)
    local width, height = Dispels.CardSize(self.look.side, self.look.wide)
    frame:ClearAllPoints()
    if self.look.wide then
        frame:SetPoint("TOPLEFT", self.holder, "TOPLEFT", (index - 1) * (width + GAP), 0)
    else
        frame:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, -(index - 1) * (height + GAP))
    end
end

function Dispels:Hold()
    if self.holder then return end
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(SIZE, SIZE)
    holder:SetFrameStrata("MEDIUM")
    holder:EnableMouse(false)
    self.holder = holder
    self.anchor = self.screen:Add(holder, {
        name = NAME, tint = TINT, x = HOME_X, y = HOME_Y,
        store = self.addon.BarUtils.Keys(function() return Dispels.db end, "cleanse"),
    })
end

function Dispels:Label(line)
    local who = line.unit == "player" and "You" or UnitName(line.unit)
    if who == nil then who = "" end
    for _, card in ipairs(line.cards) do pcall(card.name.SetText, card.name, who) end
end

function Dispels:Line(unit)
    local line = { unit = unit, cards = {}, frame = CreateFrame("Frame", nil, self.holder) }
    line.frame:SetSize(1, 1)
    line.frame:EnableMouse(false)
    line.feed = SA_AuraFeed.New(line.frame, "removable", {
        filter = FILTER, max = PER_PERSON, settle = SETTLE, axis = self.look.wide and "Vertical" or "Horizontal",
        build = function(button)
            button:EnableMouse(false)
            local card = Dispels.Card(button)
            line.cards[#line.cards + 1] = card
            card:Layout(Dispels.look)
            reach(card, Dispels.look)
            card:Hand()
            card:Bind(Dispels.look)
            Dispels:Label(line)
        end,
    })
    return line
end

function Dispels:Style()
    local look = self.look
    local changed = Dispels.Read(look, self.db)
    local key = table.concat({ changed.side, tostring(changed.wide), changed.kind, changed.time, tostring(changed.pop), self.db.cleanseTheme or "" }, " ")
    if self.styled == key then return false end
    self.styled = key
    local width, height = Dispels.CardSize(look.side, look.wide)
    local count = #Model.UNITS
    if look.wide then width = width * count + GAP * (count - 1) else height = height * count + GAP * (count - 1) end
    self.holder:SetSize(width, height)
    for index, line in ipairs(self.lines or {}) do
        self:Place(line.frame, index)
        line.feed:Turn(look.wide and "Vertical" or "Horizontal")
        for _, card in ipairs(line.cards) do
            card:Layout(look)
            reach(card, look)
            card:Bind(look)
        end
    end
    return true
end

function Dispels:Follow(fresh)
    if self.on and not self.lines then
        self.lines = {}
        for index, unit in ipairs(Model.UNITS) do
            self.lines[index] = self:Line(unit)
            self:Place(self.lines[index].frame, index)
        end
    end
    for _, line in ipairs(self.lines or {}) do
        local shown = self.on and not self.demo and Model.Watches(self.db.cleanseWatch, line.unit)
        line.feed:SetUnit(shown and line.unit or "none", fresh)
        self:Label(line)
    end
end

function Dispels:Sounds()
    local db = self.db
    if not (self.on and db.cleanseSound ~= false) then
        self.addon:WantCleanseSounds({}, nil, nil)
        return
    end
    local units = {}
    for _, unit in ipairs(Model.UNITS) do
        if Model.Watches(db.cleanseWatch, unit) then units[unit] = true end
    end
    local spells = Model.Plan(self:Kinds(), Data, self:Known())
    self.addon:WantCleanseSounds(units, Model.Heard(spells, db.cleanseMuted), self.addon.db1.profile.sapath .. CHIME_FILE)
end

function Dispels:Groups()
    local kinds = self:Kinds()
    if not kinds then return {} end
    local spells, kindOf = Model.Plan(kinds, Data, self:Known())
    return Model.Groups(spells, kindOf, self.db.cleanseMuted, C_Spell.GetSpellName)
end

function Dispels:Mute(group, muted)
    for _, spell in ipairs(group.spells) do self.db.cleanseMuted[spell] = muted and true or nil end
    self:Sounds()
end

function Dispels:Unmute()
    wipe(self.db.cleanseMuted)
    self:Sounds()
end

local function learned()
    Dispels.learning = false
    if Dispels.on then Dispels:Sounds() end
    if Dispels.onLearn then Dispels.onLearn() end
end

function Dispels:Learn(aura)
    if Plain(aura.isHarmful) ~= true then return end
    if not Model.Learn(self:Known(), Plain(aura.spellId), Plain(aura.dispelName)) or self.learning then return end
    self.learning = true
    C_Timer.After(1, learned)
end

local function learnAll(list)
    for index = 1, #list do Dispels:Learn(list[index]) end
end

local function scan(unit)
    local ids = C_UnitAuras.GetUnitAuraInstanceIDs(unit, LEARN_FILTER)
    for index = 1, ids and #ids or 0 do
        local aura = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, ids[index])
        if aura then Dispels:Learn(aura) end
    end
end

function Dispels:Listen(on)
    local frame = self.auras
    if not frame then
        if not on then return end
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, _, _, info)
            local added = info and Plain(info.addedAuras)
            if added then pcall(learnAll, added) end
        end)
        self.auras = frame
    end
    if on then
        pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", "player", "party1", "party2", "party3", "party4")
    else
        frame:UnregisterAllEvents()
    end
end

function Dispels:SettleFresh()
    self:Settle(true)
end

function Dispels:Settle(fresh)
    if SA_AfterCombat.Hold(OWNER, self.SettleFresh, self) then return end
    if self.on or self.unlocked or self.demo then self:Hold() end
    if not self.holder then return end
    if self:Style() then fresh = true end
    self.anchor:Place()
    self:Follow(fresh)
    self:DrawDemo()
end

function Dispels:Watcher()
    local frame = self.frame
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event) Dispels:OnEvent(event) end)
        self.frame = frame
    end
    return frame
end

function Dispels:OnEvent(event)
    if event == "PLAYER_REGEN_DISABLED" then
        self:Listen(false)
        self:EndDemo()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if self.on then
            self:Listen(true)
            for _, unit in ipairs(Model.UNITS) do pcall(scan, unit) end
        end
        return
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "UNIT_NAME_UPDATE" then
        for _, line in ipairs(self.lines or {}) do self:Label(line) end
        if event == "UNIT_NAME_UPDATE" then return end
    end
    self:Settle(true)
end

function Dispels:DrawDemo()
    local cards = self.demoCards
    if not self.demo then
        for _, card in ipairs(cards or {}) do card.frame:Hide() end
        return
    end
    if not cards then
        cards = {}
        self.demoCards = cards
        for index in ipairs(Dispels.SAMPLES) do cards[index] = Dispels.Card(CreateFrame("Frame", nil, self.holder)) end
    end
    for index, sample in ipairs(Dispels.SAMPLES) do
        local card = cards[index]
        card:Layout(self.look)
        reach(card, self.look)
        card:Fill(sample, self.look)
        self:Place(card.frame, sample.at)
        card.frame:Show()
    end
end

function Dispels:EndDemo()
    if not self.demo then return end
    self.demo = nil
    self:DrawDemo()
    if SA_AfterCombat.Hold(OWNER, self.SettleFresh, self) then return end
    self:Follow(true)
end

function Dispels:Try()
    if Fighting() then
        self.addon:Print("Debuff removal: try it again after combat.")
        return false
    end
    local token = {}
    self.demo = token
    self:Settle()
    if self.db.cleanseSound ~= false then self.addon:PlayVoice(self.addon.db1.profile.sapath .. CHIME_FILE, "Master") end
    C_Timer.After(DEMO, function()
        if Dispels.demo == token then Dispels:EndDemo() end
    end)
    return true
end

function Dispels:Status()
    local kinds = self:Kinds()
    if not kinds then return "Your class cannot remove curses, poisons, magic or diseases, so nothing shows." end
    if not SA_Secret.Usable("aura") then return "The game's own debuff icons are off or refused, so nothing can show. Check \"Show hidden enemy spells\" on the General page, then reload." end
    local names = {}
    for index, kind in ipairs(kinds) do names[index] = kind:lower() end
    local count, waiting, failed = self.addon:CleanseSoundSummary()
    local text = "Your class can remove: " .. table.concat(names, ", ") .. "."
    if self.on and self.db.cleanseSound ~= false then
        text = text .. "\nSounds ready: " .. count .. (waiting > 0 and ", " .. waiting .. " to go" or "") .. (failed > 0 and ", " .. failed .. " refused by the game" or "") .. "."
    end
    return text
end

function Dispels:Apply(db)
    self.db = db
    local kinds = self:Kinds()
    local on = db.enabled and db.cleanse and kinds and SA_Secret.Usable("aura") and true or false
    self.unlocked = db.enabled and db.locked == false and kinds ~= nil
    if on ~= (self.on or false) then
        self.on = on
        local frame = self:Watcher()
        frame:UnregisterAllEvents()
        self:Listen(on and not Fighting())
        if on then
            for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
            pcall(frame.RegisterUnitEvent, frame, "UNIT_NAME_UPDATE", "party1", "party2", "party3", "party4")
        end
    end
    if on or self.sounding then self:Sounds() end
    self.sounding = on
    if not (on or self.holder or self.unlocked) then return end
    self:Settle()
end

SA_Dispels = Dispels
