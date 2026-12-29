
SA_LOCALEPATH = {
    enUS = "Interface\\Addons\\SoundAlerter\\Voice\\",
}

SA_COMPAT = {}

SA_COMPAT.Plain = function(value)
    if issecretvalue(value) then return nil end
    return value
end

SA_COMPAT.SafeUnitName = function(unit)
    return SA_COMPAT.Plain(UnitName(unit))
end

SA_COMPAT.SafeUnitClass = function(unit)
    local _, class = UnitClass(unit)
    return SA_COMPAT.Plain(class)
end

SA_COMPAT.GetSpellInfo = function(spellID)
    local info = C_Spell.GetSpellInfo(spellID)
    if not info then return nil end
    return info.name, nil, info.iconID, info.castTime, info.minRange, info.maxRange, info.spellID
end

SA_COMPAT.GetSpellSubtext = function(spellID)
    if C_Spell.GetSpellSubtext then
        return C_Spell.GetSpellSubtext(spellID)
    end
    return nil
end

SA_COMPAT.IsSpellPassive = function(spellID)
    if C_Spell.IsSpellPassive then
        return SA_COMPAT.Plain(C_Spell.IsSpellPassive(spellID))
    end
    return nil
end

SA_COMPAT.IsSpellKnown = function(spellID)
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        return SA_COMPAT.Plain(C_SpellBook.IsSpellKnown(spellID))
    end
    if IsSpellKnown then
        return SA_COMPAT.Plain(IsSpellKnown(spellID))
    end
    return nil
end

SA_COMPAT.GetSpellCosts = function(spellID)
    if not C_Spell.GetSpellPowerCost then return nil end
    local list = C_Spell.GetSpellPowerCost(spellID)
    if type(list) ~= "table" then return nil end
    local costs = {}
    for _, entry in ipairs(list) do
        local cost = SA_COMPAT.Plain(entry.cost)
        local name = SA_COMPAT.Plain(entry.name)
        if type(cost) == "number" and cost > 0 and type(name) == "string" then
            costs[#costs + 1] = { name = name, cost = cost }
        end
    end
    return costs
end

SA_COMPAT.GetSpellMaxCharges = function(spellID)
    if not C_Spell.GetSpellCharges then return nil end
    local info = C_Spell.GetSpellCharges(spellID)
    if type(info) ~= "table" then return nil end
    return SA_COMPAT.Plain(info.maxCharges)
end

SA_COMPAT.GetSpellLink = function(spellID)
    return C_Spell.GetSpellLink(spellID)
end

SA_COMPAT.GetNumRaidMembers = function()
    if not (IsInRaid and GetNumGroupMembers and IsInRaid()) then return 0 end
    return GetNumGroupMembers() or 0
end

SA_COMPAT.GetNumPartyMembers = function()
    if not GetNumGroupMembers or (IsInRaid and IsInRaid()) then return 0 end
    return math.max((GetNumGroupMembers() or 0) - 1, 0)
end

SA_COMPAT.GetZonePVPInfo = function()
    return C_PvP.GetZonePVPInfo()
end

SA_COMPAT.GetSpellDescription = function(spellID)
    return C_Spell.GetSpellDescription(spellID)
end

SA_COMPAT.UnitCastingInfo = function(unit)
    local name, text, texture, startTimeMS, endTimeMS, isTradeSkill, _, notInterruptible, spellID = UnitCastingInfo(unit)
    return name, nil, text, texture, startTimeMS, endTimeMS, isTradeSkill, notInterruptible, spellID
end

SA_COMPAT.UnitChannelInfo = function(unit)
    local name, text, texture, startTimeMS, endTimeMS, isTradeSkill, notInterruptible, spellID = UnitChannelInfo(unit)
    return name, nil, text, texture, startTimeMS, endTimeMS, isTradeSkill, notInterruptible, spellID
end

local function BuildAuraTuple(data)
    if not data then return nil end
    return data.name, nil, data.icon, data.applications, data.dispelName,
           data.duration, data.expirationTime, data.sourceUnit,
           data.isStealable, data.nameplateShowPersonal, data.spellId,
           data.canApplyAura, data.isBossAura, data.isFromPlayerOrPlayerPet,
           data.nameplateShowAll, data.timeMod
end

local function SafeGetAuraDataByIndex(unit, index, filter)
    local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
    if not ok then return nil end
    return data
end

SA_COMPAT.UnitAura = function(unit, indexOrName, filter)
    if type(indexOrName) == "number" then
        return BuildAuraTuple(SafeGetAuraDataByIndex(unit, indexOrName, filter))
    end
    if indexOrName == nil then return nil end

    filter = filter or "HELPFUL"
    for i = 1, 40 do
        local data = SafeGetAuraDataByIndex(unit, i, filter)
        if issecretvalue(data) then
            return nil
        elseif data == nil then
            break
        elseif SA_COMPAT.Plain(data.name) == indexOrName then
            return BuildAuraTuple(data)
        end
    end
    return nil
end

SA_COMPAT.AuraTiming = function(unit, index, filter)
    local data = SafeGetAuraDataByIndex(unit, index, filter)
    if issecretvalue(data) or data == nil then return false end
    return true, data.icon, SA_COMPAT.Plain(data.duration), SA_COMPAT.Plain(data.expirationTime)
end

SA_COMPAT.InventoryItem = function(slot)
    return SA_COMPAT.Plain(GetInventoryItemID("player", slot)), SA_COMPAT.Plain(GetInventoryItemTexture("player", slot))
end

SA_COMPAT.InventoryItemID = function(slot)
    return SA_COMPAT.Plain(GetInventoryItemID("player", slot))
end

SA_COMPAT.InventoryCooldown = function(slot)
    local start, duration, enable = GetInventoryItemCooldown("player", slot)
    return SA_COMPAT.Plain(start), SA_COMPAT.Plain(duration), SA_COMPAT.Plain(enable)
end

SA_COMPAT.ContainerSlots = function(bag)
    local count = C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)
    return SA_COMPAT.Plain(count) or 0
end

local equipLocs, itemIcons = {}, {}

SA_COMPAT.ItemBasics = function(itemID)
    if not itemID then return nil end
    local knownIcon = itemIcons[itemID]
    if knownIcon then return equipLocs[itemID], knownIcon end
    local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info then return nil end
    local _, _, _, equipLoc, icon = info(itemID)
    equipLoc, icon = SA_COMPAT.Plain(equipLoc), SA_COMPAT.Plain(icon)
    if equipLoc and icon then equipLocs[itemID], itemIcons[itemID] = equipLoc, icon end
    return equipLoc, icon
end

SA_COMPAT.ItemName = function(itemID)
    if C_Item and C_Item.GetItemNameByID then
        return SA_COMPAT.Plain(C_Item.GetItemNameByID(itemID))
    end
    return SA_COMPAT.Plain((GetItemInfo(itemID)))
end

SA_COMPAT.ItemCooldown = function(itemID)
    local read = C_Container and C_Container.GetItemCooldown or C_Item and C_Item.GetItemCooldown
    if not read then return nil end
    local start, duration, enable = read(itemID)
    return SA_COMPAT.Plain(start), SA_COMPAT.Plain(duration), SA_COMPAT.Plain(enable)
end

SA_COMPAT.ItemCount = function(itemID, bank)
    local read = C_Item and C_Item.GetItemCount
    if not read then return nil end
    return SA_COMPAT.Plain(read(itemID, bank == true, false))
end

SA_COMPAT.ItemCounts = function(itemID)
    local read = C_Item and C_Item.GetItemCount
    if not read then return nil end
    return SA_COMPAT.Plain(read(itemID, false, false)), SA_COMPAT.Plain(read(itemID, false, true))
end

SA_COMPAT.TooltipLines = function(reader, ...)
    local read = C_TooltipInfo and C_TooltipInfo[reader]
    if not read then return nil end
    local ok, data = pcall(read, ...)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    return data.lines
end

SA_COMPAT.EquipItem = function(itemID, slot)
    local equip = C_Item and C_Item.EquipItemByName or EquipItemByName
    equip(itemID, slot)
end

SA_COMPAT.GearAvailable = function()
    local api = C_EquipmentSet
    if not (api and api.GetEquipmentSetIDs and api.GetEquipmentSetInfo and api.UseEquipmentSet) then return false end
    if not api.CanUseEquipmentSets then return true end
    local ok, can = pcall(api.CanUseEquipmentSets)
    return ok and SA_COMPAT.Plain(can) ~= false
end

local function ReadGearSets(sets)
    local api = C_EquipmentSet
    for _, id in ipairs(api.GetEquipmentSetIDs() or {}) do
        id = SA_COMPAT.Plain(id)
        if id then
            local name, icon, _, equipped, total, worn, _, missing = api.GetEquipmentSetInfo(id)
            name = SA_COMPAT.Plain(name)
            if name and name ~= "" then
                sets[#sets + 1] = {
                    id = id, name = name, icon = SA_COMPAT.Plain(icon),
                    equipped = SA_COMPAT.Plain(equipped) == true,
                    total = tonumber(SA_COMPAT.Plain(total)) or 0,
                    worn = tonumber(SA_COMPAT.Plain(worn)) or 0,
                    missing = tonumber(SA_COMPAT.Plain(missing)) or 0,
                }
            end
        end
    end
end

local function ByGearName(a, b)
    return a.name < b.name
end

SA_COMPAT.GearSets = function()
    local sets = {}
    if not SA_COMPAT.GearAvailable() then return sets end
    if not pcall(ReadGearSets, sets) then return {} end
    table.sort(sets, ByGearName)
    return sets
end

SA_COMPAT.GearSetLocked = function(id)
    local check = C_EquipmentSet and C_EquipmentSet.EquipmentSetContainsLockedItems
    if not check then return false end
    local ok, locked = pcall(check, id)
    return ok and SA_COMPAT.Plain(locked) == true
end

SA_COMPAT.UseGearSet = function(id)
    local ok, done = pcall(C_EquipmentSet.UseEquipmentSet, id)
    return ok and SA_COMPAT.Plain(done) ~= false
end

local FONT_FILE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local FONT_ALPHABETS = {
    { "roman", false },
    { "korean", "Fonts\\2002.TTF" },
    { "simplifiedchinese", "Fonts\\ARKai_T.ttf" },
    { "traditionalchinese", "Fonts\\blei00d.TTF" },
    { "russian", "Fonts\\FRIZQT___CYR.TTF" },
}
local fontFamilies = {}
local fontFamilyCount = 0

SA_COMPAT.FontFamily = function(size, flags)
    flags = flags or ""
    local bySize = fontFamilies[flags]
    if not bySize then
        bySize = {}
        fontFamilies[flags] = bySize
    end
    local family = bySize[size]
    if family == nil then
        family = false
        if CreateFontFamily then
            fontFamilyCount = fontFamilyCount + 1
            local members = {}
            for index = 1, #FONT_ALPHABETS do
                local alphabet = FONT_ALPHABETS[index]
                members[index] = { alphabet = alphabet[1], file = alphabet[2] or FONT_FILE, height = size, flags = flags }
            end
            local ok, made = pcall(CreateFontFamily, "SoundAlerterFont" .. fontFamilyCount, members)
            family = ok and made or false
        end
        bySize[size] = family
    end
    return family or nil
end

SA_COMPAT.SetFont = function(region, size, flags)
    local family = SA_COMPAT.FontFamily(size, flags)
    if family then
        region:SetFontObject(family)
    else
        region:SetFont(FONT_FILE, size, flags or "")
    end
end

SA_COMPAT.QueueWatcher = function(wanted)
    local known = {}
    local function Fresh()
        local fresh, limit = 0, nil
        if GetMaxBattlefieldID and GetBattlefieldStatus then
            local ok, slots = pcall(GetMaxBattlefieldID)
            limit = ok and SA_COMPAT.Plain(slots)
        end
        if type(limit) ~= "number" then limit = 0 end
        for index = 1, limit do
            local ok, status = pcall(GetBattlefieldStatus, index)
            status = ok and SA_COMPAT.Plain(status) or "none"
            if status == wanted and known[index] ~= wanted then fresh = fresh + 1 end
            known[index] = status
        end
        for index = #known, limit + 1, -1 do known[index] = nil end
        return fresh
    end
    Fresh()
    return Fresh
end

SA_COMPAT.PlayFile = function(path)
    if not PlaySoundFile then return false end
    local ok, willPlay = pcall(PlaySoundFile, path, "Master")
    return ok and willPlay and true or false
end
