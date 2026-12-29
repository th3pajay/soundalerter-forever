SA_EnemyUnit = {}

local issecretvalue = _G.issecretvalue or function() return false end
local Plain = SA_COMPAT.Plain

local board = {}
SA_EnemyUnit.board = board

local cache = {}
local who = {}

local function ReadEnemy(unit)
    return Plain(UnitExists(unit)) == true and Plain(UnitIsPlayer(unit)) == true and Plain(UnitIsEnemy("player", unit)) == true
end

function SA_EnemyUnit.IsEnemyPlayer(unit)
    local cached = cache[unit]
    if cached ~= nil then return cached end
    return ReadEnemy(unit)
end

function SA_EnemyUnit.Refresh(unit)
    cache[unit] = ReadEnemy(unit)
end

function SA_EnemyUnit.IsEnemyPet(unit)
    return Plain(UnitIsEnemy("player", unit)) == true and Plain(UnitPlayerControlled(unit)) == true and Plain(UnitIsPlayer(unit)) == false
end

function SA_EnemyUnit.IsFoePlayer(unit)
    return Plain(UnitIsPlayer(unit)) == true and Plain(UnitCanAttack("player", unit)) == true
end

local function Text(value)
    value = Plain(value)
    if type(value) ~= "string" or value == "" then return nil end
    return value
end

local FULL_LIMIT = 512
local fulls, fullCount = {}, 0

function SA_EnemyUnit.Full(main, second)
    if not main or not second or second == "" then return main end
    local seconds = fulls[main]
    if not seconds then
        if fullCount >= FULL_LIMIT then fulls, fullCount = {}, 0 end
        seconds = {}
        fulls[main] = seconds
        fullCount = fullCount + 1
    end
    local full = seconds[second]
    if not full then
        full = main .. " " .. second
        seconds[second] = full
    end
    return full
end

function SA_EnemyUnit.Name(unit)
    local name, second = UnitName(unit)
    return SA_EnemyUnit.Full(Text(name), Text(second))
end

function SA_EnemyUnit.Read(unit)
    local name, second = UnitName(unit)
    name, second = Text(name), Text(second)
    local _, class = UnitClass(unit)
    class = Text(class)
    local fromBoard = false
    if not class and name and next(board) ~= nil then
        class = SA_Scoreboard.ClassFor(board, name, second)
        fromBoard = class ~= nil
    end
    local level = UnitLevel(unit)
    local levelHidden = issecretvalue(level)
    if levelHidden or type(level) ~= "number" then level = -1 end
    who.full = SA_EnemyUnit.Full(name, second)
    who.name, who.second, who.class, who.fromBoard, who.level, who.levelHidden = name, second, class, fromBoard, level, levelHidden
    return who
end

SA_EnemyRow = {}

do
    local Row = SA_EnemyRow
    local hexes = {}

    function Row.Safe(text)
        text = Plain(text)
        if text == nil then return "" end
        if type(text) ~= "string" then text = tostring(text) end
        if not text:find("|", 1, true) then return text end
        return (text:gsub("|", "||"))
    end

    function Row.ClassRGB(class)
        local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then return color.r, color.g, color.b end
        return nil
    end

    function Row.Hex(r, g, b)
        return string.format("|cff%02x%02x%02x", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
    end

    function Row.Colored(name, class)
        name = Row.Safe(name)
        local r, g, b = Row.ClassRGB(class)
        if not r then return name end
        local hex = hexes[class]
        if not hex then
            hex = Row.Hex(r, g, b)
            hexes[class] = hex
        end
        return hex .. name .. "|r"
    end

    function Row.Ago(seconds, live)
        seconds = math.max(0, math.floor(seconds))
        if seconds < 60 then return live and seconds .. " s ago" or "just now" end
        if seconds < 3600 then return math.floor(seconds / 60) .. " min ago" end
        if seconds < 86400 then return math.floor(seconds / 3600) .. " h ago" end
        return math.floor(seconds / 86400) .. " d ago"
    end
end
