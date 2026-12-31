local SoundAlerter = SoundAlerter
local Model = SA_MeterModel
local Plain = SA_COMPAT.Plain
local Kit = SoundAlerter.DamageMeterKit
local Window = SoundAlerter.DamageMeterWindow
local COLOR, Num, Live, Percent, Fill, ClassColor = Kit.COLOR, Kit.Num, Kit.Live, Kit.Percent, Kit.Fill, Kit.ClassColor

local dealt = { key = "dealt", label = "Dealt", views = { { "spells", "Abilities" }, { "targets", "Targets" }, { "hits", "Hits" } } }
local taken = { key = "taken", label = "Taken", views = { { "taken", "Taken" }, { "healing", "Healing" }, { "avoid", "Avoided" } } }
local group = { key = "group", label = "Group", party = true, views = { { "damage", "Damage" }, { "healing", "Healing" }, { "taken", "Taken" }, { "other", "Kicks" } } }

local STATS = { damage = { "Damage", "DamageDone" }, healing = { "Healing", "HealingDone" }, taken = { "Taken", "DamageTaken" } }
local UTILITY = { { "interrupts", "Interrupts", "kick", "kicks" }, { "dispels", "Dispels", "dispel", "dispels" }, { "deaths", "Deaths", "death", "deaths" } }
local KICK_NAMES = 3
local LIVE_KIND = { DamageDone = COLOR.dmg, HealingDone = COLOR.heal, DamageTaken = COLOR.taken }
local WHOLE_ONLY = {
    targets = "Targets are kept for the whole session, not per fight.",
    hits = "Hits, crits and kicks are kept for the whole session, not per fight.",
    avoid = "Avoided attacks are kept for the whole session, not per fight.",
    other = "Kicks, dispels and deaths per member are kept for the whole session, not per fight.",
}
local NO_DETAIL = "This fight was saved before abilities were kept per fight. Newer fights have them."

local function Pair(left, right)
    GameTooltip:AddDoubleLine(left, right, COLOR.gold[1], COLOR.gold[2], COLOR.gold[3], 1, 1, 1)
end

local function TipHead(name, icon)
    if icon then name = "|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t " .. name end
    GameTooltip:AddLine(name, 1, 1, 1)
end

local function TipShare(row, amount)
    if row.total and row.total > 0 then Pair("Share", Percent(amount / row.total)) end
end

local RECORD_MARK = { exact = " |cff1eff00exact|r", approx = " |cff9aa3b2≈|r" }

local function TipRecords(owner, field, name, total)
    local r = Model.Records(owner, field, name, total)
    if not r then return false end
    GameTooltip:AddLine("Records this session", 0.42, 0.45, 0.51)
    Pair(r.avgLabel, Num(r.avg))
    Pair(r.bestLabel, Num(r.best) .. (RECORD_MARK[r.mark] or ""))
    if r.where then GameTooltip:AddLine(r.where, 0.6, 0.64, 0.7) end
    return true
end

local function TipCasts(scope, name)
    local casts = scope and scope.casts[name]
    if casts and casts > 0 then
        Pair("Casts", tostring(casts))
        return casts
    end
    return nil
end

local function TipSpell(name)
    local id = Window.meter:SpellFor(name)
    if type(id) == "number" and SoundAlerter.AddSpellTooltip then SoundAlerter:AddSpellTooltip(GameTooltip, id) end
end

local function TipAbility(label, rate, field, map)
    return function(row, item)
        local scope, session, name, amount = Window.scope, Window.session, item[1], item[2]
        TipHead(name, Window.meter:IconFor(name))
        Pair(label, Num(amount))
        TipShare(row, amount)
        local casts = field ~= "taken" and TipCasts(scope, name)
        if rate and scope and scope.seconds > 0 then Pair(rate, string.format("%.1f", amount / scope.seconds)) end
        if not TipRecords(session, field, name, session and session[map][name]) and casts then Pair("Per cast", Num(amount / casts)) end
        TipSpell(name)
    end
end

local TIPS = {
    spell = TipAbility("Damage", "DPS", "damage", "spells"),
    taken = TipAbility("Taken", nil, "taken", "takenSpells"),
    heal = TipAbility("Healing", "HPS", "healing", "healSpells"),
    target = function(row, item)
        TipHead(item[1])
        Pair("Damage", Num(item[2]))
        TipShare(row, item[2])
        if Plain(IsInGroup and IsInGroup()) then GameTooltip:AddLine("Damage from the whole group", 0.6, 0.65, 0.72) end
    end,
    count = function(row, item)
        TipHead(item[1])
        Pair("Times", tostring(item[2]))
        TipShare(row, item[2])
    end,
    detail = function(row, item)
        TipHead(item[1], Window.meter:IconFor(item[1]))
        Pair(STATS[Window:Stat()][1], Num(item[2]))
        TipShare(row, item[2])
        local session, field = Window.session, Window:Stat()
        local member = session and Window.memberPick and session.members[Window.memberPick]
        local map = member and Model.MemberBreakdown(member, field, session)
        if map then TipRecords(member.me and session or member, field, item[1], map[item[1]]) end
        TipSpell(item[1])
    end,
    member = function(_, m)
        local r, g, b = ClassColor(m.class)
        GameTooltip:AddLine(m.name, r, g, b)
        Pair("Damage", Num(m.damage or 0))
        Pair("Healing", Num(m.healing or 0))
        Pair("Taken", Num(m.taken or 0))
        for _, util in ipairs(UTILITY) do
            local value = m[util[1]]
            if value and value > 0 then Pair(util[2], tostring(value)) end
        end
        if Window.memberPick ~= m.name then GameTooltip:AddLine("Click for their spells", 0.6, 0.65, 0.72) end
    end,
}
for kind, tip in pairs(TIPS) do Kit.TIPS[kind] = tip end

local rankedKicks, kickParts = {}, {}

local function KicksText(kicks, game)
    local list, tracked = Model.Ranked(kicks, Model.SPELL_CAP, rankedKicks)
    local total = math.max(tracked, game or 0)
    if total == 0 then return "" end
    local rest = total
    for i = 1, #list do
        local name, n = list[i][1], list[i][2]
        if name ~= Model.KICK_HIDDEN and #kickParts < KICK_NAMES then
            kickParts[#kickParts + 1] = name .. " " .. n
            rest = rest - n
        end
    end
    if #kickParts == 0 then return "Kicks " .. total end
    if rest > 0 then kickParts[#kickParts + 1] = "other " .. rest end
    local text = "Kicks " .. total .. ": " .. table.concat(kickParts, ", ")
    for i = #kickParts, 1, -1 do kickParts[i] = nil end
    return text
end

local memberColor = { 1, 1, 1 }
local ranked, slotCounts = {}, {}

local function PerSecond(amount, seconds)
    return seconds > 0 and amount / seconds or 0
end

local function Slots(window, counts)
    for name in pairs(slotCounts) do slotCounts[name] = nil end
    for i = 1, Model.SLOTS do if counts[i] > 0 then slotCounts[Model.SLOT_NAMES[i]] = counts[i] end end
    return Model.Ranked(slotCounts, #window.rows, ranked)
end

function dealt.Stat() return "damage" end

function taken.Stat(view) return view == "avoid" and "taken" or view end

function group.Stat(view) return view == "other" and "damage" or view end

function dealt.Pick(window, view, item)
    if view ~= "spells" then return false end
    window.pick = window.pick ~= item[1] and item[1] or nil
    return true
end

function group.Pick(window, view, item)
    if view == "other" then return false end
    window.memberPick = window.memberPick ~= item.name and item.name or nil
    return true
end

function dealt.Kick(window, view)
    if view == "hits" then window.side.text:SetText(KicksText(window.meter:Counts().kicks)) end
end

function group.Shown(window, out, _, scope)
    if not (scope and window.memberPick and scope.members[window.memberPick]) then return end
    out.member, out.memberSpells, out.memberScope = window.memberPick, window.memberSpells, window.memberScope
end

local function Ability(window, item, scope, total)
    local casts = scope.casts[item[1]]
    window:Side(item[1], "click again to close")
    window:Line(1, "Damage", Num(item[2]))
    window:Line(2, "Share", total > 0 and Percent(item[2] / total) or "-")
    window:Line(3, "DPS", scope.seconds > 0 and string.format("%.1f", item[2] / scope.seconds) or "-")
    window:Line(4, "Casts", casts and tostring(casts) or "-")
    window:Line(5, "Per cast", casts and casts > 0 and Num(item[2] / casts) or "-")
end

function dealt.Saved(window, view, session, scope, store)
    local one = scope ~= session
    local label, name = window:ScopeText(scope)
    local average = one and PerSecond(scope.damage, scope.seconds) or Model.Average(session)
    local crit = not one and Model.CritRate(session.hits)
    window:Head(label, name, Num(average), "damage per second", Num(scope.damage) .. " damage", crit and Percent(crit) .. " crit" or Model.Clock(scope.seconds) .. " long")
    window:Count(average)
    if view == "targets" then
        local list, total = Model.Ranked(scope.targets, #window.rows, ranked)
        window:List("target", list, total, COLOR.dmg, one and WHOLE_ONLY.targets or "No targets recorded yet.")
    elseif view == "hits" then
        local list, total = Slots(window, scope.hits)
        window:List("count", list, total, COLOR.dmg, one and WHOLE_ONLY.hits or "Nothing counted yet.")
        if not one then
            window:Side("Kicks and records")
            local best = Model.BestDps(store, session.kind)
            window:Line(1, "Best fight DPS", best and Num(best) or "-")
            local kicks = KicksText(session.kicks, Model.OwnInterrupts(session))
            local solo = Plain(IsInGroup and IsInGroup()) and "\n\nIn a group the hits are only exact when you fight alone." or ""
            return window:SideText((kicks ~= "" and kicks or "No kicks yet.") .. solo, 1)
        end
    else
        local list, total = Model.Ranked(scope.spells, #window.rows, ranked)
        total = math.max(total, scope.damage)
        window:List("spell", list, total, COLOR.dmg, one and not scope.detail and NO_DETAIL or "No damage here.")
        for i = 1, #list do
            local item = list[i]
            if item[1] == window.pick then
                for k = 1, #list do window.rows[k]:SetAlpha(k == i and 1 or 0.6) end
                return Ability(window, item, scope, total)
            end
        end
        window.pick = nil
    end
    window:Compare(scope, session, store)
end

function taken.Saved(window, view, session, scope, store)
    local one = scope ~= session
    local healing = view == "healing"
    local label, name = window:ScopeText(scope)
    local amount = healing and scope.healing or scope.taken
    local rate = PerSecond(amount, scope.seconds)
    local avoided = not one and Model.AvoidRate(session.avoid)
    local third = healing and "" or avoided and Percent(avoided) .. " avoided" or ""
    window:Head(label, name, Num(rate), healing and "healing per second" or "taken per second", Num(amount) .. (healing and " healed" or " taken"), third)
    window:Count(rate)
    if view == "avoid" then
        local list, total = Slots(window, scope.avoid)
        window:List("count", list, total, COLOR.taken, one and WHOLE_ONLY.avoid or "Nothing counted yet.")
        for i = 1, #list do
            if Model.IS_AVOIDED[list[i][1]] then Kit.BarColor(window.rows[i], COLOR.good[1], COLOR.good[2], COLOR.good[3]) end
        end
    else
        local list, total = Model.Ranked(healing and scope.healSpells or scope.takenSpells, #window.rows, ranked)
        local empty = healing and "No healing here." or "Nothing hit you here."
        window:List(healing and "heal" or "taken", list, math.max(total, amount), healing and COLOR.heal or COLOR.taken, one and not scope.detail and amount > 0 and NO_DETAIL or empty)
    end
    window:Compare(scope, session, store)
end

local members, detail = {}, {}
local PAGE = { { "next", "Show the next members" } }

local function NextPage(window)
    window.page = window.page + 1
    window:Render()
end

local function UtilityText(m)
    local text
    for _, util in ipairs(UTILITY) do
        local n = m[util[1]] or 0
        if n > 0 then text = (text and text .. ", " or "") .. n .. " " .. (n == 1 and util[3] or util[4]) end
    end
    return text or "-"
end

local function Member(window, picked, scope, session, stat)
    local spells, from = window.meter:MemberSpells(picked, stat, scope)
    if scope ~= session and from == "session" then from = "pull" end
    window.memberSpells, window.memberScope = spells, from
    window:Side(picked.name, from == "session" and "this session" or from == "pull" and "this " .. string.lower(SoundAlerter.DamageMeterTape.Unit(session)) or spells and "their last fight" or "")
    if not spells then return window:SideText("Not saved for this one, and the game no longer keeps that fight.") end
    local list, total = Model.Ranked(spells, Window.SIDE_ROWS, detail)
    local top = list[1] and list[1][2] or 1
    for i, row in ipairs(window.side.rows) do
        local item = list[i]
        row.item, row.total = item, total
        row:SetShown(item ~= nil)
        if item then
            row.name:SetText(item[1])
            row.value:SetText(Num(item[2]))
            row.share:SetText(total > 0 and Percent(item[2] / total) or "")
            Fill(row, top > 0 and top or 1, item[2], false)
            Kit.SetIcon(row, window.meter:IconFor(item[1]))
        end
    end
end

function group.Saved(window, view, session, scope, store)
    local one, other = scope ~= session, view == "other"
    local stat = window:Stat()
    local label, name = window:ScopeText(scope)
    local list, total
    if other then list, total = Model.RankUtility(one and {} or scope.members, members), 0 else list, total = Model.RankMembers(scope.members, stat, Model.MEMBER_CAP, members) end
    local mine, rank
    for i = 1, #list do if list[i].me then mine, rank = list[i], i end end
    local word = string.lower(STATS[stat][1])
    if other then
        window:Head(label, name, mine and tostring(mine.interrupts or 0) or "-", "your kicks", mine and UtilityText(mine) or "")
    else
        window:Head(label, name, rank and rank .. " / " .. #list or "-", "your place by " .. word, mine and total > 0 and Percent(mine[stat] / total) .. " of the group" or "", mine and Num(mine[stat]) .. " " .. word or "")
    end
    local size = #window.rows
    if window.page * size >= #list then window.page = 0 end
    local first = window.page * size
    local top = list[1] and (list[1][stat] or 0) or 0
    local shown = 0
    for i = 1, size do
        local m = list[first + i]
        if not m then break end
        shown = i
        local r, g, b = ClassColor(m.class)
        local color = memberColor
        color[1], color[2], color[3] = r, g, b
        local value = other and UtilityText(m) or Num(m[stat])
        local row = window:Row(i, "member", m, first + i .. "  " .. m.name, value, not other and total > 0 and Percent(m[stat] / total) or "", top > 0 and top or 1, other and 0 or m[stat], color)
        Kit.SetClassIcon(row, m.class)
        row:SetAlpha(window.memberPick and not other and window.memberPick ~= m.name and 0.6 or 1)
    end
    window:EndRows(shown + 1, shown == 0 and (one and other and WHOLE_ONLY.other or "Nothing from the group here.") or nil)
    local picked = not other and window.memberPick and scope.members[window.memberPick]
    window.memberSpells, window.memberScope = nil, nil
    if picked then return Member(window, picked, scope, session, stat) end
    window.memberPick = nil
    if other or #list > size then
        window:Side("Group", #list > size and first + 1 .. " to " .. first + shown .. " of " .. #list or "")
        window:SideText(other and "Kicks, dispels and deaths of everyone in this session." or "Click a member for their spells.")
    else
        window:Compare(scope, session, store)
    end
    if #list > size then window:SideButtons(1, PAGE, nil, NextPage) end
end

local function LiveSpells(window, name)
    local source = window.meter:LiveOwn(name)
    local list = source and source.combatSpells
    local shown = 0
    if type(list) == "table" then
        for i = 1, #window.rows do
            local spell = list[i]
            if not spell then break end
            shown = i
            local row = window:LiveRow(i, "spell", C_Spell.GetSpellName(spell.spellID), Live(spell.totalAmount), source.maxAmount, spell.totalAmount, LIVE_KIND[name])
            Kit.LiveIcon(row, spell.spellID)
        end
    end
    window:EndRows(shown + 1)
end

local function Dirty(dirty, name)
    return not dirty or dirty[Enum.DamageMeterType[name]] or dirty.current
end

function dealt.Live(window, view, dirty, counts)
    local crit = Model.CritRate(counts.hits)
    local text = crit and Percent(crit) .. " crit" or ""
    if Dirty(dirty, "DamageDone") then
        window:LiveHead(window.meter:LiveOwnRow("DamageDone"), dirty, "damage", "total", text)
        if view == "spells" then LiveSpells(window, "DamageDone") end
    else
        window.head.third:SetText(text)
    end
    if view == "hits" then
        local list, total = Slots(window, counts.hits)
        window:List("count", list, total, COLOR.dmg, "Nothing counted yet.")
        if not dirty then
            window:Side("Kicks")
            window:SideText(KicksText(counts.kicks))
        end
    elseif view == "targets" and not dirty then
        window:EndRows(1, "Targets show after the fight.")
    end
end

function taken.Live(window, view, dirty, counts)
    local name = view == "healing" and "HealingDone" or "DamageTaken"
    local rate = view ~= "healing" and Model.AvoidRate(counts.avoid)
    local text = rate and Percent(rate) .. " avoided" or ""
    if Dirty(dirty, name) then
        window:LiveHead(window.meter:LiveOwnRow(name), dirty, view == "healing" and "healing" or "taken", "total", text)
        if view ~= "avoid" then LiveSpells(window, name) end
    else
        window.head.third:SetText(text)
    end
    if view == "avoid" then
        local list, total = Slots(window, counts.avoid)
        window:List("count", list, total, COLOR.taken, "Nothing counted yet.")
    end
end

function group.Live(window, view, dirty)
    if view == "other" then
        if not dirty then
            window:Head("Fighting now", "", "-", "your kicks")
            window:EndRows(1, "Kicks, dispels and deaths show after the fight.")
        end
        return
    end
    local name = STATS[window:Stat()][2]
    if not Dirty(dirty, name) then return end
    window:LiveHead(window.meter:LiveOwnRow(name), dirty, "you", "total")
    local session = window.meter:Live(name)
    local sources = session and session.combatSources
    local shown = 0
    if type(sources) == "table" then
        for i = 1, #window.rows do
            local source = sources[i]
            if not source then break end
            shown = i
            local class = Plain(source.classFilename)
            local color = memberColor
            color[1], color[2], color[3] = ClassColor(class)
            local row = window:LiveRow(i, "member", source.name, Live(source.totalAmount), session.maxAmount, source.totalAmount, color)
            Kit.SetClassIcon(row, class)
        end
    end
    window:EndRows(shown + 1)
end

Window.AddPage(dealt)
Window.AddPage(taken)
Window.AddPage(group)

SoundAlerter.DamageMeterPages = { KicksText = KicksText }
