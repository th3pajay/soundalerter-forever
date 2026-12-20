SA_ZoneKind = {}

local WORLD_TYPES = { contested = true, hostile = true, friendly = true }
local INSTANCE_TYPES = { party = true, raid = true, scenario = true }
local ALWAYS = { PLAYER_ENTERING_WORLD = true, ZONE_CHANGED_NEW_AREA = true }
local EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_UPDATE_RESTING" }

local current = {}
local listeners = {}
local told

function SA_ZoneKind.Of(instanceType, pvpType, resting)
    if instanceType == "arena" or pvpType == "arena" then return "arena" end
    if instanceType == "pvp" then return "battleground" end
    if INSTANCE_TYPES[instanceType] then return "instance" end
    if WORLD_TYPES[pvpType] then return "world" end
    if pvpType == "sanctuary" then return "sanctuary" end
    if (instanceType == nil or instanceType == "none") and not resting then return "world" end
    return "sanctuary"
end

local function Text(value)
    value = SA_COMPAT.Plain(value)
    if type(value) == "string" and value ~= "" then return value end
    return nil
end

local function Number(value)
    value = SA_COMPAT.Plain(value)
    if type(value) == "number" then return value end
    return nil
end

function SA_ZoneKind.Refresh()
    local Plain = SA_COMPAT.Plain
    local inInstance, instanceType = IsInInstance()
    current.inInstance = Plain(inInstance)
    current.instanceType = Plain(instanceType)
    current.pvpType = Plain(SA_COMPAT.GetZonePVPInfo())
    local name, _, _, _, _, _, _, mapID = GetInstanceInfo()
    current.name, current.mapID = Text(name), Number(mapID)
    local previous = current.kind
    current.kind = SA_ZoneKind.Of(current.instanceType, current.pvpType, Plain(IsResting()))
    return current.kind ~= previous
end

function SA_ZoneKind.Kind()
    if not current.kind then SA_ZoneKind.Refresh() end
    return current.kind
end

function SA_ZoneKind.InInstance()
    if not current.kind then SA_ZoneKind.Refresh() end
    return current.inInstance
end

function SA_ZoneKind.Instance()
    if not current.kind then SA_ZoneKind.Refresh() end
    return current.name, current.mapID
end

function SA_ZoneKind.Reported()
    return current.instanceType, current.pvpType
end

function SA_ZoneKind.OnChange(listener)
    listeners[#listeners + 1] = listener
end

function SA_ZoneKind.Changed(event)
    SA_ZoneKind.Refresh()
    if not ALWAYS[event] and current.kind == told then return end
    told = current.kind
    for index = 1, #listeners do listeners[index](current.kind) end
end

local frame = CreateFrame("Frame")
for index = 1, #EVENTS do frame:RegisterEvent(EVENTS[index]) end
frame:SetScript("OnEvent", function(_, event) SA_ZoneKind.Changed(event) end)
