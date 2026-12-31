local SoundAlerter = SoundAlerter

local Preview = { height = 56, tabs = { general = true, look = true } }
local PREVIEW_PAD = 16

local function Fit(state)
    local Strip = SoundAlerter.DamageMeterStrip
    local view, stage = state.view, state.stage
    local room, width = stage:GetWidth(), view.frame:GetWidth()
    if not room or room <= PREVIEW_PAD or not width or width <= 0 then return end
    view.frame:SetScale(math.min(1, (room - PREVIEW_PAD) / width))
    Strip.Fonts(view)
end
Preview.Fit = Fit

function Preview.build(stage)
    local Strip = SoundAlerter.DamageMeterStrip
    local view = Strip.Build(stage)
    view.frame:SetPoint("CENTER", stage, "CENTER", 0, 0)
    local state = { view = view, stage = stage }
    stage:HookScript("OnSizeChanged", function() Fit(state) end)
    return state
end

function Preview.update(state, settings)
    local Strip = SoundAlerter.DamageMeterStrip
    local view = state.view
    Strip.ShowTag(view, settings.showTag)
    Strip.SetKind(view, "run", "Deadmines")
    Strip.SetPlain(view, Strip.SAMPLE[1], Strip.SAMPLE[2], Strip.SAMPLE[3], Strip.SAMPLE_RATIOS)
    Strip.SetTotals(view, Strip.SAMPLE_NET, Strip.SAMPLE_PULLS)
    Fit(state)
end

local function meter()
    return SoundAlerter.DamageMeter
end

local function noAuctions(settings)
    return settings.auctionPrices and not SoundAlerter.DamageMeter.HasAuctions()
end

local DEBRIEF_NOTE = "When you leave a dungeon alive after killing at least one boss, a pill under the minimap opens a debrief of the run: clear time against your best, every pull and boss, your party and your own numbers. Dying and releasing does not count as leaving, and coming back within 15 minutes carries on the same run. It needs the Damage Meter switched on. Type /sa debrief to open the latest one, or /sa debrief run or bg."

local SECTIONS = {
    { "dbTimeline", "Pull timeline", "Every pull as a column, bosses in gold, a red dot for each death.", "Run tab" },
    { "dbBosses", "Boss splits", "Each boss with its kill time, wipes, deaths and the change against your best kill.", "Run tab" },
    { "dbHistory", "Against your runs", "Run time, DPS, damage and deaths against your other runs of this dungeon.", "Run tab" },
    { "dbParty", "Party table", "Everyone ranked by role, with damage, healing, damage taken, kicks, dispels and deaths.", "Party tab" },
    { "dbAwards", "Awards", "Top damage, most kicks, top healing, most damage taken and most dispels.", "Party tab" },
    { "dbSpells", "Your top spells", "Your five biggest spells as a ring with their share.", "You tab" },
    { "dbMobs", "Toughest mobs", "Who you hit hardest and what hit you hardest.", "You tab" },
    { "dbLoot", "Loot and gold", "Coins, quest rewards and item value, with the best items looted.", "You tab" },
}

local function debriefRows(rows)
    local Page = SoundAlerter.Page
    rows[#rows + 1] = Page.Block("Dungeon debrief", function() return DEBRIEF_NOTE end, false, "Debrief")
    rows[#rows + 1] = Page.Toggle("debrief", "Dungeon debrief", "Keep a debrief for each dungeon run with a boss kill. Off hides the pill and the debrief window.", false, "Debrief")
    rows[#rows + 1] = Page.When("debrief", Page.Toggle("debriefPill", "Pill when you leave", "Show the pill under the minimap for two minutes after you leave. Off still lets /sa debrief open it.", false, "Debrief"))
    for _, section in ipairs(SECTIONS) do
        rows[#rows + 1] = Page.When("debrief", Page.Toggle(section[1], section[2], section[3], false, section[4]))
    end
    return rows
end

function SoundAlerter:BuildDamageMeterOptions()
    local Page = SoundAlerter.Page
    return Page.Module({
        key = "DamageMeter",
        title = "Damage Meter",
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        desc = "Your damage, healing and damage taken, per fight and per session.",
        blurb = "A strip with your damage, healing, damage taken, gold and fights.",
        about = "A strip with your damage, healing, damage taken, gold and fights. Click a number to open the window on it: every fight is a block on a tape, and picking one makes the window about that fight. In combat the game shows the numbers but hides them from addons, so the lines compare you with the top of your group; after the fight they compare you with your own records. World, world PvP and dungeon runs are kept apart.",
        order = 2.96,
        module = meter,
        defaults = function() return dbDefaults.profile.damageMeter end,
        summary = function(settings)
            return Page.Summary(settings,
                settings.locked and "locked" or "unlocked, drag to move",
                settings.combatOnly and "shown in combat" or "always shown, shrinks to damage when idle")
        end,
        preview = Preview,
        tabs = {
            { key = "general", label = "General", groups = { "General" } },
            { key = "look", label = "Look", groups = { "Look" } },
            { key = "debrief", label = "Debrief", groups = { "Debrief", "Run tab", "Party tab", "You tab" } },
        },
        lock = {
            key = "locked",
            hint = "Unlocked: drag the strip. Example numbers show while unlocked. Locked: Shift-drag still moves it, and right-click opens this page.",
            screen = function()
                local active = meter()
                return active and active.screen
            end,
        },
        rows = debriefRows({
            Page.Toggle("combatOnly", "Only in combat", "Show the strip in combat and for 10 seconds after. Off keeps it on screen; when idle it shrinks to your damage until you hover it. While it is hidden, the button below opens the window.", false, "General"),
            Page.Action("Open the window", "Opens the damage meter window. /sa meter open does the same.", function() SoundAlerter:OpenDamageMeter() end, false, "General"),
            Page.Toggle("showTag", "Show where", "A small tag: World, World PvP or the dungeon's name.", false, "General"),
            Page.Toggle("auctionPrices", "Auction prices", "On the Earned page, rank loot by the better of vendor and auction price and use it for gold per hour by zone. Net and Gold per hour stay the same.", false, "General"),
            Page.Visible(noAuctions, Page.Block("Auction prices", function() return "Needs the Auctionator addon and one auction house scan. Without it loot counts at vendor price." end, false, "General")),
            Page.Toggle("runChat", "Dungeon entries in chat", "When you enter a fresh dungeon, a chat line says how many entries you have left this hour. Only you see it.", false, "General"),
            Page.Range("runLimit", "Entries per hour", "How many times the game lets you enter a dungeon in an hour. Blizzard set it to 5 on 20 November 2026.", 1, 20, 1, true, "General", ""),
            Page.Toggle("runShared", "All dungeons share the limit", "Blizzard wrote \"each dungeon\", so each one is counted on its own. Turn this on if the game stops you earlier than the counter says.", true, "General"),
            Page.Range("scale", "Strip scale", "Size of the strip.", 0.6, 2, 0.05, false, "Look", "x"),
            Page.Range("windowScale", "Window scale", "Size of the window that opens when you click the strip.", 0.6, 1.6, 0.05, false, "Look", "x"),
            Page.Range("refresh", "Refresh", "How often the numbers update in combat. Slower costs less.", 0.25, 2, 0.25, true, "General", " s"),
        }),
    })
end
