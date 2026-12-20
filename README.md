<table>
<tr>
<td width="240" valign="top"><img src="Media/soundalerter.png" alt="An elf scout listening, with her dog" width="240"/></td>
<td valign="top">

# SoundAlerter Forever

**Personal combat assistant.**
Voiced PvP alerts, bars and trackers for WoW Forever.

<a href="https://www.curseforge.com/wow/addons/soundalerter-forever"><img alt="CurseForge version" src="https://img.shields.io/curseforge/v/1754014?label=CurseForge&color=F16436&logo=curseforge&logoColor=white&style=flat-square"/></a>
<a href="https://github.com/th3pajay/soundalerter-forever/tree/develop"><img alt="Develop" src="https://img.shields.io/badge/develop-0.4.14-blue?logo=github&style=flat-square"/></a>
<a href="https://www.curseforge.com/wow/addons/soundalerter-forever"><img alt="Downloads" src="https://img.shields.io/curseforge/dt/1754014?label=downloads&color=F16436&logo=curseforge&logoColor=white&style=flat-square"/></a>
<a href="https://github.com/th3pajay/soundalerter-forever/commits/develop"><img alt="Last commit" src="https://img.shields.io/github/last-commit/th3pajay/soundalerter-forever/develop?label=updated&style=flat-square"/></a>
<img alt="WoW Forever" src="https://img.shields.io/badge/WoW-Forever%201.60-E6B422?style=flat-square"/>
<img alt="License" src="https://img.shields.io/badge/license-MIT-green?style=flat-square"/>

**Get it:** extract `SoundAlerter` to `World of Warcraft/Interface/AddOns/`, a setup wizard opens on first login (or type `/sa setup`): pick your style, check the sound, choose your helpers and warnings.

🟢 works · 🟡 partial · 🟣 experimental, off by default

</td>
</tr>
</table>

> [!IMPORTANT]
> Forever blocks the combat log for addons. Everything here runs on your **target, focus and enemies with a visible nameplate**. The client also hides some names, targets, auras and cast timing, so a few alerts can stay silent.

<p align="center">
<img src="Media/toast_sticky.gif?raw=true" width="256"/>
<img src="Media/resource_mgt.gif?raw=true" width="256"/>
<img src="Media/spell_tracker.gif?raw=true" width="256"/>
</p>

## Why SoundAlerter

Most PvP addons were built on the combat log, and WoW Forever gives addons none, so they stay quiet. SoundAlerter was made for Forever from the start: it reads what the client allows, and where the client hides something, it lets the game itself draw or voice it instead of guessing.

| Area | Instead of | What SoundAlerter adds |
| --- | --- | --- |
| Spell callouts | Voice alert addons built on the combat log | Works without the combat log, catches stealth from the aura, and the game speaks your picks in battlegrounds |
| Interrupts | Interrupt announcers built on the combat log | The spell you stopped, your lockout, and when your interrupt is ready again |
| Proximity | Enemy nameplates, or sighting addons | Name, distance, level, group size and auras in a toast, a Hit List of your own and a wanted list your faction votes on, and sightings shared across your faction |
| Flags and bases | The battleground score frame | Voiced, team-aware flag calls and Arathi Basin base alerts by name |
| Spell tracker | The game's Cooldown Manager, or aura display addons | Any spell on you or your target, on screen or on the nameplate, timers kept per target, misses dropped, a lethal skull |
| Resource bars | The game's player frame | Separate bars in 10 shapes, combo celebrations, swing spark, five-second rule, shift marks |
| Casting bars, cast feed | The game's cast bars | Interrupted stamp, a look for casts you can't kick, tooltips for hidden spells, recent casts |
| Diminishing returns | DR tracker addons, or counting in your head | One icon per crowd control category on target and focus, coloured by the next duration |
| Trinket menu | The equipment manager, or trinket swap addons | Trinket sets, a gear set button and a weapon swap that works in combat |
| Damage meter | Damage meter addons built on the combat log | Reads the game's own meter, keeps world, world PvP and dungeon runs apart, and compares each fight with your records |
| PulseDown | Cooldown pulse addons that check every cooldown many times a second | Pulses in combat with the game timing every cooldown, ten switchable kinds, every look on tabs |
| Statistics | The scoreboard and honor tab | Alert history, your last 50 battlegrounds, honor goals and what your realm faces |

**Where the game still does better:** the Cooldown Manager shows exact remaining time in combat, and the game's own cast bars can show enemy cast times the client hides from addons.

## Hear it

| | Feature | What it does | |
| :---: | :--- | :--- | :---: |
| <img src="Media/icons/voice.svg" width="32"/> | **Spell callouts** | 230+ spells by class, one row each with its events as plain-named switches ("Enemy gains it", "Lands on you"), a play button on every sound, presets with undo, search, and an on/off switch per kind of event. A "Where and who" strip sets the zones and whether only your target and focus or all enemies in range trigger alerts, and "Preview as" marks which events play in the world, a battleground or an arena. Aura and CC alerts fall back to polling when the client hides the aura. Enemy Stealth, Prowl, Vanish and Shadowmeld are caught from the aura, so the call-out works even though the client hides the cast; **Proximity Alerts** can also repeat it as a stealthed enemy closes in. In battlegrounds and arenas, where the client hides enemy spells, the game itself plays your voice for enemy buffs and cooldowns on your target, focus and the first 20 nameplates (it cannot tell allies apart there) | 🟢 |
| <img src="Media/icons/control.svg" width="32"/> | **Control voice** | Speaks stun, fear, root, silence, disarm and incapacitate from the game's own data | 🟣 |
| <img src="Media/icons/interrupt.svg" width="32"/> | **Interrupts** | Calls the spell you stopped, and when you get locked out. Exact when the client names the interrupter, otherwise paired by timing. Can say when your interrupt is ready, using the cooldown it learned from your own casts | 🟢 |
| <img src="Media/icons/voice.svg" width="32"/> | **Proc voices** | Says the spell when one of your own lights up. The voice comes from the spell's name, so a matching mp3 in your voice folder just works, and `/sa procs` lists which of your procs have one | 🟣 |
| <img src="Media/icons/chat.svg" width="32"/> | **Chat alerts** | Say, party, raid or battleground chat, picked per area (spells, proximity, battlegrounds, custom alerts) on one card each in the Chat Alerts tab, with a live sample line, a "Preview as" switch that shows where lines really go solo, in a party, a battleground or an arena, spell announcements grouped by situation, editable text with clickable tags for every line, and a fallback to your own chat when no channel works | 🟢 |

## See it

| | Feature | What it does | |
| :---: | :--- | :--- | :---: |
| <img src="Media/icons/proximity.svg" width="32"/> | **Proximity toasts** | Pop-ups for enemies nearby with both of their names, a distance band, level, group size and 3 aura icons. Pick an **Intel card** or a **Threat card**, click to target. Shows the enemy's latest spell, even when the client hides it (see **Show hidden enemy spells**). An enemy whose name or class was unreadable when their plate appeared is checked again on their next cast. Enemies riding a flight path stay silent until they land (one switch makes them alert like anyone else). Quiet rules and `/sa snooze` keep it silent when you want | 🟢 |
| <img src="Media/icons/aware.svg" width="32"/> | **Awareness and Hit List** | Voice when an enemy targets you, starts a cast or uses an instant at you, and for players or guilds on your Hit List or your faction's wanted list. Right-click a toast, map icon or Enemy Finder row to add someone to your list or vote them onto the wanted list; your own get a red HIT LIST toast and wanted players an orange WANTED one, and global reports of them in your zone alert too, while reports of your own list from other zones get a chat line naming the zone (wanted players too, if you pick Everywhere). Wanted players wear a gold frame on the maps, toasts and lists, the highest-ranked one a crown, and the player you hunt a pulsing red frame. Hunt a player to get an on-screen strip and a waypoint that follow every report of them; when a wanted player kills you your faction hears about it, the Global tab shows their kills and a trail of their recent spots, and the Personal tab names your nemesis, with a revenge card after two deaths to the same player in a day. Take down a wanted player or a member of a wanted guild for a takedown on the weekly Hunters ranking, confirmed when a second hunter claims the same death; rank hunters by week, month and all time, open any hunter for their class, race, level, guild, titles and stats, and each week names a Hunter of the week and a Most wanted and each month a Champion of the month, shown in tooltips. Six hunter ranks, from Tracker to Legend of the Hunt, show in tooltips and on the lists, and a Hall of Fame keeps the records, every champion and the top ranks; players pass past champions on to each other, so new players receive them and the hall does not hang on any one player. Silent where the client hides targets or names. Optional party sharing, off by default, and a separate global sightings channel, on by default with an opt-out note under the minimap on a new install (nothing is sent until you choose), whose world map panels show the counts while class crest markers on the world map and minimap stay off unless you turn them on (wanted players show there by default). Click a marker to open the map, Shift-click for a waypoint, or right-click for the Hit List actions, to tell your group, find them in the Enemy Finder, copy the name or hide that enemy's markers and alerts for 15 minutes. The same switch shares which alert spells you saw and in which zone type, without counts, for the Global statistics tab | 🟡 |
| <img src="Media/icons/flag.svg" width="32"/> | **Flag tracking** | Team-aware pickup, drop and capture toasts in WSG and Eye of the Storm. Returns too, once switched on. Arathi Basin bases: assaulted, taken and defended, with the base name and whether it was your team | 🟡 |
| <img src="Media/icons/notice.svg" width="32"/> | **Notices** | Cues for duels, summons, resurrections, invites, queue pops, ready checks, low durability and drowning (a blue ring counts down your last seconds of breath under the game's breath bar, on the Swimming tab). Each is silent until its voice file exists (`/sa notices files`). Enemy casts (off by default): a slim line with the icon, name, caster and a thin draining red bar, no box, while an enemy player on your target or focus casts a spell with a cast bar. The game hides which spell it is, so every such cast shows and none gets its own voice. Enemy instants (off by default): a row above the line flashes the icons of buffs the enemy just gained, and in a duel the debuffs put on you, drawn by the game itself; instants that leave no aura never show. Gear swaps: a silent icon and name flash in the middle of the screen when your Trinket Menu weapon pair or main/alternate gear set changes | 🟣 |

## Watch it

| | Feature | What it does | |
| :---: | :--- | :--- | :---: |
| <img src="Media/icons/resource.svg" width="32"/> | **Resource bars** | Health, mana, energy, rage and combo points in 10 shapes with 8 celebration animations (each with its own spend and loss exit, or a shared Sweep out or Collapse to centre fade-out, and a Low / Normal / High quality setting; gained points ignite and lost points drain on the game's animation engine), with feral form support, a gold Poised marker on the energy bar for rogues and druids, and 11 textures, including Tide (optional: liquid as high as the value inside a right wall that glides with the value, sloshing as you run, stop, strafe, turn and land, the same at any frame rate; works on hidden energy values too), the Liquid look with its own bevelled border and animated Fire and Leaves. Animated textures also run on vertical bars, and a Low / Normal / High texture quality adds a moving glint along the border at High. The rage bar can fade when empty. An optional swing spark runs along the border of the bar your form uses and reaches the end as your next swing lands | 🟢 |
| <img src="Media/icons/casting.svg" width="32"/> | **Casting bars** | Player, target and focus bars with a segmented look, an unfurl on cast start, bloom rings on finish, a stamped INTERRUPTED, a steel look for uninterruptible casts, a red timer flip in the last 0.7 s, channel pulses and a shrink when a cast stops. The Solid, Fog and Default bar looks each have their own matching animations (edge line and wipe, storm cloud and brackets, classic spark). Low, Normal and High animation quality. Shows the full cast time next to the countdown (01.482 / 02.500), also when the game hides enemy timing, where the game itself draws the countdown | 🟡 |
| <img src="Media/icons/feed.svg" width="32"/> | **Cast feed** | One icon row per unit with a cast sweep, a status glow and badge, class dots, repeat counts and the time between casts, plus an optional row for nearby enemies. Casts the client hides still show their real name, drawn by the client without the addon reading it. Turn it on with **Show hidden enemy spells** on the General page. Most enemy instants send no cast event, so only an experimental option sees those: it flashes enemy buffs and, in duels, your new debuffs beside the target and focus rows | 🟡 |
| <img src="Media/icons/speed.svg" width="32"/> | **Speed meter** | Live movement speed as a percent of base run speed, green above 100% and red below; your real speed while moving (walking, slows, flight paths), measured from your movement in combat when the game hides it | 🟢 |
| <img src="Media/icons/trinket.svg" width="32"/> | **Trinket menu** | Your two trinkets on a small bar with their cooldowns and keybinds (Key Bindings, SoundAlerter section). Every button works the same way: click uses or equips, the mouse wheel picks the next choice, and hover or right-click lists all choices. Middle-click a trinket to swap top and bottom. Keep three saved sets on a set button, and switch between two equipment sets (for example damage and healing) on a gear button. These swaps wait until combat ends. An optional weapon button switches between your DPS and healing weapons at once, also in combat, with a key to toggle and one key each for DPS and healing; collapsed, the pair name fades in under the diamond on each switch, and the diamond turns red while you wear your DPS weapons. Its text uses Arial Narrow sized to whole screen pixels, so it stays sharp at any UI scale. A soft spark runs round a trinket once its cooldown is over. Vertical or horizontal, fade when idle, or collapse to a diamond that unfolds the bar on hover, spins back in and ripples when a trinket is ready | 🟣 |
| <img src="Media/icons/control.svg" width="32"/> | **Diminishing returns** | One icon per crowd control category in a row for the target and one for the focus: the last spell that landed with its category letters, a border showing how long the next one lasts (green half, yellow a quarter, red immune), the crowd control counting down and then the 18 second reset. Stun, opener stun, incapacitate, fear, silence, root, horror and cyclone, each switchable. Each row is draggable anywhere, any size. Out of combat it counts what lands on your target or focus from anyone; in combat, where the game hides enemy debuffs, it counts your own on your target, and everything that lands on you | 🟣 |
| <img src="Media/icons/pulse.svg" width="32"/> | **PulseDown** | One icon you can size and drag that pulses when a cooldown is ready again: spells, charges, racials, pet abilities, professions, trinkets, equipped items, potions, healthstones and other usable items, each kind switchable. The game times every cooldown, in combat too, so it costs nothing while it waits. 14 entrances, 6 effects while shown, 12 exits, 6 shapes, 10 border styles, 12 border animations and 4 colour modes, with a live preview; one after another, newest replaces, or three side by side. Off by default | 🟣 |
| <img src="Media/icons/meter.svg" width="32"/> | **Damage meter** | A small strip with your DPS, damage and healing, read from the game's own meter. In combat it shows the game's numbers with a red dot, and the line under each shows you against the top of your group. After the fight it counts up to the saved fight and compares it with your records, then shows your session; idle, it shrinks to your DPS until you hover it. Click it for a window: DAM (spells with icons and full spell details on hover, casts, targets, hit table, your kicks and what they stopped), DEF (avoidance, damage taken, healing, deaths), PARTY (your group ranked, member details), GRAPH (every fight with your average and best, or each group member's DPS line; dungeon pulls stacked by member for damage, healing or damage taken, with a hover for who did what; a comparison) GOLD (loot coins, quests, item value by quality, spent and net for the session, today or the week, with gold per hour, top items, quests and zones) and ? (how it is measured, and what it is doing right now). Any tab can be posted to say, party, raid, guild or a whisper, with a preview of the lines. Click the session name to view another session: a dungeon run you just left, or one of the last 5 runs and 3 world and PvP sessions, which keep full detail. World, world PvP and dungeon runs are kept apart; it keeps 20 runs, 20 PvP sessions and 14 days of world play. Details wait until the fight ends, because the game hides the numbers from addons in combat. When you leave a dungeon alive after killing at least one boss, a pill under the minimap button opens a dungeon debrief in the same window as the battleground one: your clear time against your best run, and tabs for Run (every pull as a column with bosses in gold and deaths in red, each boss with its kill time, wipes and change against your best kill, and this run against your other runs of the dungeon), Party (everyone ranked by role, and awards) and You (your top spells as a ring, the mobs you hit hardest and what hit you hardest, and loot and gold). Each section has its own switch on the Debrief tab of the Damage Meter page; `/sa debrief run` reopens the latest run. Off by default | 🟣 |
| <img src="Media/icons/foot.svg" width="32"/> | **Footsteps** | A dotted trail on the minimap and zone map of where you walked. Off by default, not recorded in instances or on flight paths | 🟡 |

## Tune it

| | Feature | What it does | |
| :---: | :--- | :--- | :---: |
| <img src="Media/icons/tracker.svg" width="32"/> | **Spell tracker** | Buff and debuff icons for you and your target, and your own cooldowns, that keep working in combat, with spiral and border timers, a pop-in, a border that shifts from green to red as time runs out, a red tint warning, a shrink when the aura ends and a shine when a cooldown is ready. Low, Normal and High animation quality. One click adds Death Mark on you as a debuff countdown, every rank included. Spells tracked on your target can sit in a row above its nameplate instead (off by default), stacked over the game's own aura icons, the one ending soonest drawn larger. The timer starts on cast, because a landed hit cannot be confirmed in combat. A buff you cast stops its timer when it is consumed early, where the game shows that. Focus, party and arena units, enemy cooldowns and enemy casts cannot be tracked; the What works tab lists every limit | 🟢 |
| <img src="Media/icons/minimap.svg" width="32"/> | **Minimap tracking** | Keeps target and focus on the minimap across loading screens | 🟢 |
| <img src="Media/icons/finder.svg" width="32"/> | **Spell Finder** | Search spell IDs, names and descriptions with fuzzy match, filters, keyboard control and full spell details in a draggable window, plus a Developer Tools page with a health verdict for the spell database | 🟢 |
| <img src="Media/icons/stats.svg" width="32"/> | **Statistics** | Session and all-time counts of which alerts fired, from whom, and where, with a Snapshot panel (Now, Trends, Rivals, Visuals, a Venn diagram of your spells by Arena, Battleground and World PvP with battlegrounds marked as hidden by the game, a Classes Venn of the enemy players you met in each zone with class bars per zone, and Global, ranked bars of how many SoundAlerter players on your realm and faction saw each spell in arenas, battlegrounds and world PvP over the last 7 days, sortable by zone, with a compact export for websites) that also shows party sharing. After each battleground a pill under the minimap button opens a debrief you can drag (your team against the enemy on the map score, kills and damage, your team's podium, your personal records with NEW on any you beat, and your top spells; `/sa debrief bg` reopens the last match, and with the debrief off the pill opens the small result card; the pill, the debrief and each of its sections have a switch on the Debrief tab of the Battleground Alerts page), and a BG view in Statistics keeps your last 50 battlegrounds with totals, both teams and your damage by spell, and an Honor view shows your Honor Points with the room left to the cap, your balance over time (purchases show as drops), honor per match split into kills and bonus, and up to five goals with how many days each takes at your pace. Enemy buffs the game voices in battlegrounds and arenas are not counted, because the game does not tell the addon when it plays them | 🟢 |
| 🧨 | **PvP Kit** | Every Forever item that stuns, roots, sleeps, fears, silences or charms another player, from the game's own data, in a table you sort by clicking a column: duration, radius, cooldown, the Engineering rank to use it and its diminishing returns. An item card says how to get it and how sure that source is, mob drops get a farm map with a Set waypoint button, the items' tooltips show the shared 60 second throwable cooldown and the diminishing returns, a kit strip under the Trinket Menu shows what you carry, and a chat line reminds you to restock when you queue | 🟢 |
| <img src="Media/icons/quick.svg" width="32"/> | **Quick Start** | A six-step setup wizard: style, what to hear with volume and a test sound, on-screen helpers, awareness, party sharing and a summary. Opens by itself once on a new install and any time from the Quick Start page or `/sa setup` | 🟢 |
| 🔔 | **Update notice** | One chat line when a newer version is out. Addons cannot reach the internet, so it learns this from other players' copies, and each announcement carries a proof that only a real release can have. It waits until two different players have proven the same release, so a single test copy cannot start it. It never contains a link: update through CurseForge. Can be turned off under General | 🟡 |
| 🎞️ | **Options window motion** | Pages slide in, rows tint on hover, switches glide, a changed setting flashes its row, buttons dip when pressed and a failed import shakes. One setting in General turns all of it off | 🟡 |
| 🗺️ | **Minimap button** | Every Shift, Ctrl and Alt click on the left, right and middle button can run an action: options, a quick switch menu, proximity, battleground, snooze, lock bars, chat alerts, notices, next profile, Spell Finder, statistics or a test voice. The icon and tooltip follow your settings, with 12 icons to choose per state | 🟡 |

## Commands

| Command | Action |
| :--- | :--- |
| `/sa` | Options window |
| `/sa setup` | Run the Quick Start setup wizard |
| `/sa help` | Everyday commands; `/sa help more` lists the rest |
| `/sa probe` | What the client lets the addon read right now |
| `/sa meter` | What the game's damage meter reports for you, used by the match debrief |
| `/sa perf` | Frame time and memory SoundAlerter uses |
| `/sa procs` | Procs seen since login and which have a voice |
| `/sa debrief [run\|bg]` | Your latest debrief: the newer of your last battleground and your last dungeon run, or the one you name |
| `/sa updates` | What the update notice knows |
| `/sa secrets` | Whether the hidden-spell display routes work on this client |
| `/sa stats [reset]` | Alert diagnostics: same spell alerted twice, aura resyncs, proximity checks skipped just after loading a zone |
| `/sa speed` | The raw speed values, whether the game hides them, your position and what the Speed Meter shows |
| `/sa fxstats [reset]` | How often the casting bars and spell tracker icons update at your animation quality |
| `/sa global` | Global sightings and global statistics status |
| `/sa snooze [min]` / `unsnooze` | Silence proximity alerts |
| `/sa hit [guild] <name>` | Open the Hit List, or add a player or guild to your own list (or right-click a toast, map icon or Enemy Finder row). `/sa hit up\|down\|clear <name>` votes |

Built on Ace3 with per-character profiles you can list, switch, copy, create, delete and reset from one page, plus Spell Tracker blocks that share or merge just your tracked spells, display settings or icon layout, and Custom alerts: your own sound, chat line or visual for any spell event, plus a text badge, edge glow or icon when health, mana, rage, energy or combo points cross the line you set, optionally only while a potion, healthstone or any item is ready (a one-click "Potion reminder" alert included). Protected frames are never touched in combat.

## Credits

Drawing a spell the client hides, by letting the client draw it on screen, was inspired by [Forever Simple GCD](https://www.curseforge.com/members/tarolg/projects) by tarolg (MIT). Thank you.

MIT · th3pajay / Starmistx
