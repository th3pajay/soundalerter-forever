local Plain = SA_COMPAT.Plain
local string_match = string.match

local Realm = {}

function Realm.Key()
    local realm = Plain(GetRealmName and GetRealmName())
    local faction = Plain(UnitFactionGroup and UnitFactionGroup("player"))
    if not realm or not faction then return nil end
    return realm .. "|" .. faction
end

local function Blank(realm) return realm == "" or realm == "?" end

function Realm.Adopt(root, key, guid)
    if root[key] ~= nil then return nil end
    local realm, faction = string_match(key, "^(.*)|([^|]*)$")
    if not realm then return nil end
    local known, blank, blanks = nil, nil, 0
    for other, data in pairs(root) do
        local otherRealm, otherFaction = string_match(tostring(other), "^(.*)|([^|]*)$")
        if otherFaction == faction and type(data) == "table" then
            if guid and type(data.chars) == "table" and data.chars[guid] then
                known = other
            elseif Blank(realm) or Blank(otherRealm) then
                blank, blanks = other, blanks + 1
            end
        end
    end
    local from = known or (blanks == 1 and blank) or nil
    if not from then return nil end
    root[key], root[from] = root[from], nil
    return from
end

function Realm.Open(root, check)
    local key = Realm.Key()
    if not key then return nil end
    local guid = Plain(UnitGUID and UnitGUID("player"))
    local from = Realm.Adopt(root, key, guid)
    local data = check(root[key])
    root[key] = data
    if guid then
        if type(data.chars) ~= "table" then data.chars = {} end
        data.chars[guid] = true
    end
    return data, key, from
end

SA_RealmStore = Realm
