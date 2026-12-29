SA_OptionsNav = {}

local Nav = SA_OptionsNav
local Rail = SA_OptionsRail

local APP = "SoundAlerter"
local MAX_DEPTH = 3

Nav.Sections = {
    { name = "Setup", order = 0, keys = { QuickStart = 1, General = 2 } },
    { name = "Alerts", order = 10, sorted = true, keys = { Spells = 11, ProximityAlerts = 12, BattlegroundAlerts = 13 } },
    { name = "Displays", order = 20, sorted = true, keys = {} },
    { name = "Tools", order = 30, sorted = true, keys = { FindSpell = 32 } },
    { name = "Profile", order = 40, keys = { profiles = 41 } },
}

function Nav.Heading(name, order)
    return {
        type = 'group',
        name = "|cff8a93a3" .. string.upper(name) .. "|r",
        disabled = true,
        order = order,
        args = {},
    }
end

function Nav.SortKey(node)
    local name = node and node.name
    if type(name) == "function" then
        local ok, value = pcall(name)
        name = ok and value or ""
    end
    name = tostring(name or "")
    name = string.gsub(name, "|c%x%x%x%x%x%x%x%x", "")
    name = string.gsub(name, "|r", "")
    name = string.gsub(name, "|T.-|t", "")
    return string.lower((string.gsub(name, "^%s+", "")))
end

local function sortedKeys(root, section)
    local list = {}
    for key in pairs(section.keys) do
        if root.args[key] then list[#list + 1] = { key = key, label = Nav.SortKey(root.args[key]) } end
    end
    table.sort(list, function(a, b)
        if a.label ~= b.label then return a.label < b.label end
        return a.key < b.key
    end)
    return list
end

function Nav.AddModules(entries)
    local byName = {}
    for _, section in ipairs(Nav.Sections) do byName[section.name] = section end
    for index = 1, #entries do
        local nav = entries[index].nav
        if nav then
            local section = byName[nav.section]
            if not section then error("unknown nav section '" .. tostring(nav.section) .. "' for " .. tostring(entries[index].key), 2) end
            section.keys[entries[index].key] = nav.order
        end
    end
end

function Nav.Layout(root)
    for _, section in ipairs(Nav.Sections) do
        root.args["navHeading" .. section.name] = Nav.Heading(section.name, section.order)
        if section.sorted then
            for index, entry in ipairs(sortedKeys(root, section)) do
                root.args[entry.key].order = section.order + index
            end
        else
            for key, order in pairs(section.keys) do
                if root.args[key] then root.args[key].order = order end
            end
        end
    end
    Nav.Finalize(root)
    return root
end

local function chainOf(root, path)
    local chain = { root }
    local node = root
    for _, key in ipairs(path) do
        node = node.args[key]
        chain[#chain + 1] = node
    end
    return chain
end

local function firstOf(chain, field)
    for index = #chain, 1, -1 do
        local value = chain[index][field]
        if value ~= nil then return value end
    end
end

function Nav.Info(root, path, option)
    local info = {
        [0] = APP,
        appName = APP,
        options = root,
        option = option,
        arg = option.arg,
        type = option.type,
        uiType = "dialog",
        uiName = "AceConfigDialog-3.0",
    }
    for index, key in ipairs(path) do info[index] = key end
    return info
end

local function extend(path, key)
    local copy = { unpack(path) }
    copy[#copy + 1] = key
    return copy
end

local function count(root, path, group)
    local chain = chainOf(root, path)
    local get = firstOf(chain, "get")
    local on, total = 0, 0
    for key, option in pairs(group.args) do
        if type(option) == "table" and option.type == 'toggle' then
            local read = option.get or get
            if type(read) == "function" then
                total = total + 1
                local ok, value = pcall(read, Nav.Info(root, extend(path, key), option))
                if ok and value then on = on + 1 end
            end
        end
    end
    return on, total
end

function Nav.Finalize(root)
    local function visit(node, path, depth)
        if depth > MAX_DEPTH or type(node.args) ~= "table" then return end
        for key, child in pairs(node.args) do
            if type(child) == "table" and child.type == 'group' then
                local childPath = extend(path, key)
                if Rail.Cards[child] then
                    Rail.Cards[child].tag = function()
                        local on, total = count(root, childPath, child)
                        if total == 0 then return "" end
                        return "  |cff8a93a3" .. on .. "/" .. total .. " on|r"
                    end
                end
                visit(child, childPath, depth + 1)
            end
        end
    end
    visit(root, {}, 1)
end

function Nav.RememberPage(dialog, store)
    local ok, status = pcall(dialog.GetStatusTable, dialog, APP)
    if ok and status and status.groups and status.groups.selected then
        store.lastPage = status.groups.selected
    end
end

local MIN_WIDTH, MIN_HEIGHT = 400, 300
local EDGE = 40

local function number(value)
    return type(value) == "number" and value == value and value or nil
end

function Nav.SaveWindow(status, store)
    if type(status) ~= "table" or type(store) ~= "table" then return false end
    local width, height = number(status.width), number(status.height)
    if not (width and height) then return false end
    store.width, store.height = width, height
    store.top, store.left = number(status.top), number(status.left)
    return true
end

function Nav.RestoreWindow(status, store, screenW, screenH)
    if type(status) ~= "table" or type(store) ~= "table" then return false end
    local width, height = number(store.width), number(store.height)
    if not (width and height) then return false end
    screenW, screenH = number(screenW), number(screenH)
    local maxW = screenW and math.max(MIN_WIDTH, screenW) or width
    local maxH = screenH and math.max(MIN_HEIGHT, screenH) or height
    width = math.min(math.max(width, MIN_WIDTH), maxW)
    height = math.min(math.max(height, MIN_HEIGHT), maxH)
    status.width, status.height = width, height
    local top, left = number(store.top), number(store.left)
    local onScreen = top and left and screenW and screenH
        and top >= EDGE and top <= screenH
        and left >= EDGE - width and left <= screenW - EDGE
    if onScreen then
        status.top, status.left = top, left
    else
        status.top, status.left = nil, nil
    end
    return true
end

function Nav.RestorePage(dialog, store)
    if not store.lastPage then return end
    local ok, status = pcall(dialog.GetStatusTable, dialog, APP)
    if ok and status then
        status.groups = status.groups or {}
        status.groups.selected = store.lastPage
    end
end
