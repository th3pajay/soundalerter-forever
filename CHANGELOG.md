# Changelog

## 0.4.17

## Back in Its Place

![Damage meter: the strip with damage, healing, damage taken, net gold and pulls, and the window with 14 pulls as blocks; pull 12 is picked, so the abilities and the comparison are about that boss fight](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/meter-tape.png)

### Added

- **Say my procs speaks for Clearcasting and Nature's Grace.** Both were listened for already, but had no voice.
- **Control voice in dungeons and battlegrounds.** The game hides there whether you are stunned, feared or rooted, so nothing was said in combat. Now you hear "controlled". It has its own switch under "Speak control effects on you".
- **Base alerts for Darkspear.** Camp, Ruins, Abandoned Tower and Shipwreck Cove are called by name, like the Arathi Basin bases. Not tested in a match yet: it works if the game words its messages the same way.

![New voices: Clearcasting and Nature's Grace, Controlled in dungeons and battlegrounds, and the four Darkspear bases Camp, Ruins, Abandoned Tower and Shipwreck Cove](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/new-voices.png)

### Changed

- **The damage meter window is new: every fight is a block on a tape.** Click a block and the whole window is about that fight. The first block shows the whole run or session.
  - Taller means more damage, the thin line is the length, a gold diamond is a boss and an x is a death. In combat the running fight is an outlined block at the end.
  - Four pages replace the old tabs: Dealt, Taken, Group and Earned. Dungeon entries and XP are on Earned. Posting to chat, saved sessions and the help are buttons at the top.
  - A picked fight is compared with your average fight, the whole session with your earlier ones. A plus or minus says how much.
  - Each fight now keeps its top five abilities. Fights saved before this update don't have them, and say so.
  - The graph that split each pull by group member is gone. On Group, hover a block to see who did what.
- **The damage meter strip has five numbers, and each one is a button.** Damage, healing, damage taken, net gold and fights. Clicking one opens the window on it. DPS moved to the window.
- **The dungeon and battleground debriefs look like the new meter.** Same flat dark window in your class colour, same buttons, bars and font.
  - Dungeon pulls are numbered blocks: a gold diamond is a boss, an x is a death. Beside your clear time it says how much faster or slower than your best you were.
  - The battleground score names both sides, and your top spells have wider bars.

![The dungeon debrief with numbered pull blocks, bosses and a new best time, and the battleground debrief with your team against the enemy team and the podium](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/debriefs.png)

- **SoundAlerter is now marked for WoW Forever only.** It was never tested on the other game versions it listed.
- **Every options page shows its full introduction.** It sits in the box beside the settings until you hover one. The line under the title is now one short sentence instead of a long one that was cut off.
- **Each page has one name everywhere.** Resource Management is now Resource Bars, and the DR tracker is Diminishing Returns in every list. Resource Bars opens on its first tab once.
- **Buttons, units and spelling match on all pages.** Samples start with "Try it", second clicks say "Click again to ..." and count for 5 seconds, and volume and opacity show as percent.
- **Diminishing Returns has a live preview.** It shows the green, yellow and red border and a resetting icon, and follows your size, spacing, numbers and tag settings.
- **Every settings page uses the same tabs.** General, Minimap Button, Footsteps, Diminishing Returns and Statistics had none, and Voice Alerts drew its own.
  - Diminishing Returns shows the categories for you, your target and your focus without opening a card.
  - Statistics has its All-time, Session, Battlegrounds and Honor views as tabs.
  - A tab no longer repeats its own name as the first heading.
- **Toasts are dragged into place.** Press Locked on Proximity Alerts or Battleground Alerts and drag the sample toasts. The position sliders are gone, and Reset position brings the default back.
  - Toasts in the lower half of the screen now stack upward. Your saved positions stay.
- **Delete buttons are red on every page.** That covers Custom Alerts, Profiles and voice presets.
- **The lowest Cast Feed animation quality is called Off.** It always turned the animations off, but was named Low.
- **One switch for all effects.** General has Effects: Low, Normal or High for Casting Bars, Resource Bars, Spell Tracker and Cast Feed. Undo brings your own mix back.
- **Add a tracked spell by name.** Type "Rip" or shift-click it in your spellbook, and press Enter to see which spell it found. Unknown spells and spells you already track are refused.
  - Shift-click also works in PulseDown's "Never pulse" box.
- **Long tracker timers show minutes.** A 30-minute buff shows "30m" instead of "1799". Seconds start below 90.
- **Diminishing Returns shows the level as text.** Each icon says 1/2, 1/4 or 0 (immune) in its corner, so you don't need to tell the border colours apart. "Level as text" turns it off.
- **Fewer overlapping voices when a group rides in.** You hear the first class, at most one more, and one "detected". A Rogue or Druid goes first. Every enemy still gets a toast.

![Toasts dragged into place, diminishing returns as 1/2, 1/4 and 0, a buff timer that says 30m instead of 1799, one switch for all effects, and adding a tracked spell by typing Rip](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/easier-setup.png)

### Fixed

Damage Meter
- **The strip and the window always show the same fight or session.** Before, the strip could show your session while the window showed your last fight.
- **In combat no old number stays beside the live ones.** Some of the cards kept the last fight's numbers, and a page opened for the first time in combat could stay empty.
- **The window opens while the strip is hidden.** With "Only in combat" on there was no way to open it. Use the button on the Damage Meter page or `/sa meter open`.
- **Your whole group is listed.** It stopped at five members. Now there is a second page.
- **The window can't open partly off the screen.**
- **Hits and avoided attacks have names.** They were a bar of greys without a key.

Saved data
- **Your history no longer seems to vanish when you add or remove another addon.** Meter history, learned cooldowns, footsteps and the chosen profile were saved under one of two character names, depending on your other addons. Now there is one name, and data under the old one is brought over.
  - Nothing is overwritten. If two of your characters share a first name, the old data stays in the file, because it can't be told whose it is.

Displays
- **Displays stay where you put them when the UI scale or window size changes.** Tracker icons, diminishing returns, notices and other displays could shift away from their place until a reload.
- **Resource bar warnings no longer freeze in combat.** When the game hides your health or power, the "full" glow and the red low border could stay stuck on the bar. Now they end, and come back once the value is readable.

Custom alerts
- **"Buff is missing" alerts are right in combat.** When the game hid your buffs, an alert could say Thorns is missing while it was up. Now the last known answer is kept until your buffs can be read again.
  - After a reload in combat there is no last answer, so the alert stays silent until then.
- **Alerts limited to you, your target, party or arena can't cause an error.** When the game hides who a unit is, the alert now simply doesn't match.

Enemy casts
- **"Casting on you" hears an instant right after an interrupt.** Before, an enemy's first instant within 12 seconds of being interrupted was skipped.

Statistics
- **This session survives a reload.** A reload or a short logout ended the session and made spells look as if they were falling. The same character now continues the session within 30 minutes.
- **Enemies you met once no longer count as met twice.** Their Threat was half of what it should be. Saved counts are corrected once, so the order of your list can change.
- **Match cards show how long you were controlled.** In dungeons and battlegrounds they said "no CC", because the game hides the kind. They now say "Controlled 12s x3 (any kind)", roots included. Matches already saved stay as they were.
- **Global statistics keep their data when a realm is renamed.** The Hit List already did. Spells heard before the game knew your faction are no longer lost either.

Global sightings
- **Sharing returns to the main channel by itself.** After a bad login you could be stuck on a backup channel for up to a day, apart from most other players. Now it tries the main channel again about every 10 minutes, out of combat.

Battlegrounds
- **A flag carrier of unknown class no longer gets a broken icon.** It happened on their second flag event within a minute, and chat called the class "UNKNOWN". Now the class is simply left out.
  - After clearing the saved player classes, new ones are saved again at once instead of after a reload.

Setup wizard
- **The Resource Bar switch turns on only the bars your class uses.** For druids, the rage bar moves to its own place if it still sits on the energy bar.
- **Switching a helper off and on brings your own choice back.** Before, every casting bar, resource bar or tracked spell came on.

Options
- **Long descriptions fit their box.** The box beside the settings now grows with its text.
- **"Clear trail" and "Reset metrics" ask for a second click.** Before, they acted at once.
- **A page no longer slides in again when it redraws.** Voice Alerts, Custom Alerts, Profiles and the setup wizard still did.
- **Battleground "Test toasts" shows the enemy and friendly look.** With team colours on, both had a grey border.

## 0.4.16

## Worth the Trip

![Flask & food: the missing-buff list on a ready check with a flask, an elixir with 4 minutes left, food and an empty main hand, what click, wheel and right-click do, the shopping list beside the bank and a vendor, and the moments the list shows](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/flask-food.png)

### Improved

Damage meter
- **The Gold tab can use auction prices.** With the Auctionator addon and one auction house scan, Top items ranks your loot by the better of vendor and auction price. Items no vendor buys are now listed when they have an auction price.
  - Item value shows what your loot is worth at auction next to the vendor value. Net and Gold per hour do not change, so an auction you sell never counts twice.
  - Grey, bind on pickup and quest items stay at vendor price, and so does anything Auctionator has not seen for three weeks.
  - "Auction prices" on the Damage Meter page switches it off.
- **See which zone pays best.** The Zones list on the Gold tab has a Per hour button. It ranks zones by loot coins and looted items for the time you spent there, once you have been there for 10 minutes.
  - Quest rewards, sales, mail, flights and time away are left out.
  - Zone time is counted from this version on.
- **A new Runs tab shows how many dungeon entries you have left this hour.** The game allows 5 per dungeon and hour. The tab lists each dungeon you entered, what is left and when the next entry frees up, and a chat line only you see says so when you enter a fresh one.
  - The game has no counter, so this is an estimate. "Add one" and "Remove last" correct it.
  - Going back into the same dungeon does not count again until it is reset.
  - The limit, sharing it between all dungeons and the chat line are settings on the Damage Meter page.
- **The Runs tab also shows XP per hour and the time to your next level.** It works for this session, today and the week, and shows quest XP, rested XP, how many more gains like the last one you need, and the XP of your latest dungeon runs.
  - The dungeon debrief shows the XP of the run.

Notices
- **New Flask & food tab: see which buffs you lack and use them with a click.** Out of combat, a small list shows each missing flask, elixir, food or weapon buff you carry an item for. It is off by default.
  - A buff about to end shows the time left and counts down. The number on the icon is how many you carry. Both can be changed.
  - One click uses one item. The wheel picks another item you carry, right-click lists them all.
  - It shows in dungeons, raids and on ready checks. A ready check also shows what is only in your bank and what you do not have.
  - It has its own look: dark oak with an amber line. Seven other looks are in its Theme list, your class colour among them.
  - You choose the kinds, how early it warns and where it shows, and whether the list runs down or across.
  - In battlegrounds the game can hide your buffs. Then nothing shows.
- **Flask & food also reminds you on the move and when a group calls.** The list shows for 30 seconds when a flight ends, you enter a new zone, resurrect, leave an inn or city, a dungeon queue pops, you get a summon or you join a group. A short line above it says why.
  - Then it rests for 10 minutes. A ready check always gets through.
  - If you are mounted or fighting, it waits up to 2 minutes.
  - Out in the world it has its own choice of buffs, starting with food and your main hand.
  - Landing in a city or walking into one does not count. It reminds you when you leave.
  - Each moment can be switched off. With Where on Everywhere the list is already up, so the travel and group moments are dimmed.
- **New shopping list.** A chat line only you see names what your bags lack when you enter a dungeon or raid. A small list beside the bank, auction house, vendor and mailbox windows says what to get, and at a vendor only what they sell. You set how many of each to carry.
- **New Debuff removal tab: see who has a debuff you can remove.** When you or a party member gets a curse, poison, disease or magic debuff your class can remove, a card shows its icon, the seconds left, the name and the type. It works in combat and is off by default.
  - It only shows. You pick the target and cast yourself.
  - A soft sound plays for the debuffs on its list. You can switch each one off, and new ones join when they are seen out of combat.
  - Cards run down or across, in any of the themes. The new default is Elixir violet.
  - Everyone keeps a fixed place, because the game hides from addons in combat who has a debuff.

![Debuff removal: a druid sees a curse on themselves and a poison on a party member, each in a fixed place, next to which class removes curse, poison, disease and magic](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/debuff-removal.png)

- **New key binding "Use next missing buff".** One press uses the top item on the list.

Trinket Menu
- **The Trinket Menu has themes.** The new default is Sapphire: a dark blue plate with a bright line along the top. Pick another under Theme on the Look tab, or Plain for the old look. Set, gear, weapon and waiting keep their colours.

![Themes: the Trinket Menu in Sapphire, Flask & food in Tavern and Debuff removal in Elixir violet, above all eight themes](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/bar-themes.png)

Developer Tools
- **Save your camera zoom and put it back with one click.** The transmogrifier resets your zoom and maximum camera distance. The top of the page now shows your zoom in yards, with Save and Restore for both.
  - One saved camera works for all your characters. In combat, Restore waits until you click it again afterwards.

### Fixed

Trinket Menu
- **The Consumables row counts correctly in combat.** With the weapon button off, a potion used in combat stayed on the old number until the fight was over. Now the count follows your bags at once.

PulseDown
- **A trinket pulses once when it is ready.** After you put on a trinket and waited out its 30 seconds, it could pulse twice.

Notices
- **Buff reminders are quieter.** While alerts are quiet, a missing buff still shows but no longer makes a sound.
  - A fishing pole no longer asks for a weapon buff. The poison, imbue and other weapon reminders now look only at real weapons.

Toasts and pop-ups
- **Flag and proximity toasts behave better when combat ends.** A flag toast from combat could not be clicked afterwards. Now it can.
  - Flag toasts could stay away after a reload in combat.
  - A flag toast under your mouse could turn invisible as the fight ended.
  - The match, dungeon and setup pills under the minimap no longer cover each other. A result shows first, a question comes back after it.
  - "Click again to confirm" no longer vanishes early when you asked something else just before.

Hit List, Statistics and Damage Meter
- **"Last seen" times read the same on every page.** 75 seconds could read "1 min ago" on one page, "just now" on another. Now it is "just now" under a minute, then minutes, hours and days.
- **No false "is nearby" alerts in battlegrounds and dungeons.** A Hit List report from the zone you came from could sound as if the player was next to you. Now it is only a chat line.
- **Statistics can show which spells rise and fall.** The numbers behind it were lost at every logout. They are kept from this version on, so the first trends need a few sessions.

Options window
- **Other addons keep their own window style.** After you closed our options, another addon's settings window could show our name, colours and scrollbar.

Performance
- **Less work while nothing changes.** Faded resource bars, hidden animated bars and footsteps rest until something happens. Outdated spell data is no longer kept in memory.

## 0.4.15

## This Side Up

### Improved

Trinket Menu
- **A horizontal bar now shows which trinket is the top one and which the bottom one.** The top trinket has a light blue bar along its top edge, the bottom trinket along its bottom edge. The marks stay correct with "Bottom trinket first" on.
  - The tooltip and the trinket list also say "Top trinket" or "Bottom trinket", on a vertical bar too.
  - "Mark top and bottom" under Look switches the marks off.

Speed meter
- **Blink, Charge and knockbacks no longer flash a huge number in combat.** A jump faster than three times your normal speed is left out of the measurement, so the meter no longer shows 600% and bumps twice.
- **The number in combat is steadier and more exact.** It measures the path you ran instead of a straight line, so circling and juking a target no longer read low.
  - Small wobbles no longer flip the number back and forth.
  - It stays bright when combat starts while you run, and a quick stop to cast no longer makes the next value read low.
  - Backpedalling just before a pull no longer spoils the in-combat value.
  - Equipping speed gear or entering a vehicle updates the number at once, and a reload while running no longer leaves the meter unsure whether you move.
- **Where nothing can be measured, the meter shows `--`.** Inside dungeons in combat and in battlegrounds the game hides both your speed and your position. The meter now shows a dimmed `--` there instead of an old `~132`, and stops trying until you change zone.
- **Choose when the meter shows.** A new Show setting: Always, Not at normal speed, On change then fade (it shows for 4 seconds after the number changes), In combat, or In PvP (battlegrounds and arenas). If you had Hide at base speed on, it becomes Not at normal speed.
- **An optional slow/boost arrow and a mode icon.** An up or down arrow beside the number helps when the colours are hard to tell apart, and a small icon shows whether you are on foot, swimming, mounted, flying or on a flight path. Both are off until you turn them on.
- **A crisper number, in the format you like.** The number and the % sign are now sharp at every size instead of slightly blurred. The new Number setting shows the percent (130%), the change from base (+30, -40, 0 at normal) or the number alone.
- **Hover the meter for details.** Out of combat, hovering it shows your run, swim and flight speeds and your top speed this session. Right-click it for Unlock, Open options and Reset top speed. In combat it lets every click through.
- **Optional exact speed where the game hides it.** Turn on Exact speed where hidden and, in dungeon combat and all through a battleground, the meter shows your speed in yards per second (7.0 yd/s is a normal run) instead of `--`. In open-world combat it keeps the measured percent.
- **A lock while you lose control.** While you are stunned, rooted, feared or otherwise lose control, the meter shows 0% with a lock instead of your last speed. On by default; the game does not say which control it is or how long it lasts.
- **The meter shows while you carry the flag.** In a battleground it stays on screen with a flag icon while you carry a flag, whatever the Show setting says. Needs Battleground Alerts on.
- **Changing Scale keeps the meter where you put it.** It used to drift across the screen as you moved the slider. It now grows and shrinks around its own centre, and a spot you saved at another scale stays where it was on screen.
- **An optional bold number.** Turn on Bold number under Look for a thicker number and % sign. It stays sharp at every size and keeps its shadow.
- **The options page has General, Look and Behaviour tabs.** Buttons under the preview show the meter normal, slowed, boosted, hidden in combat, controlled and with no reading.
  - The `/sa speed` troubleshooting command was removed.

Voice alerts
- **Battleground and arena voices now play only for enemies.** Targeting or focusing a friend no longer voices their shields and buffs. The voices switch the moment you target or focus an enemy, in combat too, and a unit the game won't identify stays quiet.
  - With friendly nameplates on, only enemy nameplates carry voices, so a friendly rogue or druid going stealth stays quiet.
  - Invisibility now counts as stealth there, next to Stealth, Prowl, Vanish and Shadowmeld.

### Fixed

Damage meter
- **New session now clears the meter.** In the open world, an earlier world PvP session used to show up again as soon as you reset. Now both are saved to the history and the meter starts empty. A session you picked from the list still resets on its own.

Voice alerts
- **Battleground stealth voices follow "Stealth from any enemy in range".** With it off, nameplates used to carry them anyway. Now they stay on your target and focus.
- **Battleground and arena voices play with Sound Effects off.** They now use the Master channel like every other SoundAlerter voice, so "Addon sounds only" no longer silences them.

## 0.4.14

## Loose Ends

### Improved

Damage meter
- **The Gold tab compares gold per hour with your week.** A chip on Gold per hour shows how this session or today does against the last seven days.
  - On the Gold tab, the session list shows each session's net gold instead of its fights.
  - The Other income tooltip shows how much of it came from vendor sales.
- **You can post what any tab shows.** The button posts the tab you are on and names the channel. It used to post a party ranking from every tab, healing from DEF and damage from most others.
  - The arrow next to it opens a menu: pick the list, 3, 5 or all rows, and Say, Party, Raid, Guild, a whisper to your target, or only you. It shows the exact lines first.
  - Each row is its own chat line. You can post once every 5 seconds, and not in combat.

Hit List
- **The Global list says when it holds only your own votes.** "Only your votes so far" shows under the list until another player's vote reaches you, so an empty board no longer looks broken.
- **Chat lines about spotted players now show coordinates.** When another player reports someone on your list or a wanted player, the spot follows the zone, as in "reported in Mount Hyjal 53.4, 12.7". Reports from your own zone show it too.
- **The Hit List tells players with the same main name apart.** Your own list, the global list, hunts, takedowns, deaths, last seen and the Hunters ranking now go by both names.
  - Adding someone from a toast, the map, the Enemy Finder or the key binding saves both names. If you type only the main name, the entry matches every player who has it, and its row says so.
  - Names already on your list without a second name stay that way. Right-click the player and pick "Keep only" to narrow the entry, or type both names in the add box. The entry's own right-click menu offers the same for up to five players seen with that name.
  - Your takedowns and rank carry over to both names.
  - Statistics count enemies by both names too, and so does the player count of Global statistics. An old record goes to the first enemy you meet with that main name and class.
  - Players on older versions do not see votes, kill reports or takedowns for players with two names until they update. Guild votes still reach them.
- **A hunt survives a reload or relog.** The strip comes back for that character and your waypoint stays where it is until the next report. It used to end without a word.

Global sightings
- **The same right-click menu everywhere.** Enemies on the zone card now have the menu of the map icons. Alerts, Hit List rows and the hunt strip add Set waypoint, Tell group, Find, Hide and Copy while that player has a recent sighting.
- **An icon for several enemies now names them.** Its tooltip lists up to five others on that spot with level and age, not just a number.

![Right-click an enemy on an alert, a map icon, the zone card, the Hit List or the hunt strip: all five open the same menu](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/enemy-menu.png)

Options
- **Resetting asks first.** "Reset to defaults" and "Reset position" need a second click. One click used to reset every tab of the page.
- **Lock or unlock every display at once.** The minimap menu and the key binding now also cover Trinket Menu, Notices, Diminishing Returns, PulseDown, Damage Meter, Speed Meter and Custom Alerts. A "Lock all displays" button shows at the top of the screen while any is unlocked.
  - Displays you have switched off are left alone.
- **`/sa help` is short.** It lists the everyday commands, and `/sa help more` the ones for troubleshooting. A mistyped command now says so; it used to open or close the options.
- **General now has an "Alert in every zone" switch.** It replaces the Enabled switch in the corner, which never turned the addon off, so the page could say Disabled while alerts played.
  - The volume and minimap settings no longer grey out while it is off.
- **The first login after an update sums up the release in a few lines.** It used to show only the release name. `/sa whatsnew` still has the full list.

Trinket Menu
- **Every button now works the same way.** Click uses or equips, the mouse wheel picks the next choice, and right-click lists all choices and keeps the list open.
  - On a trinket, the wheel's pick goes on 0.7 seconds after you stop scrolling. Scroll back to the one you wear to cancel.
  - On consumables, the wheel replaces right-click for switching to the next one you carry, also in combat.
  - Swapping top and bottom, and using the main-hand effect, moved from right-click to middle-click. The swap is also a button in the trinket list.
  - The lists of sets and weapons have save buttons. Shift-click still saves.
  - The weapon list shows your two saved pairs above the weapons in your bags.
  - "Lists on hover" in the options now covers all buttons, including sets.

![Trinket Menu controls: click uses or equips, the wheel picks the next choice, right-click lists all choices, for all five buttons](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/trinket-controls.png)

### Fixed

Trinket Menu
- **The gear set button showed the set you were not wearing.** Its icon and name are now the set you have on, and the set a click puts on sits in the small corner icon, like on the weapon button.
  - With a few pieces swapped out, such as a trinket, it still shows that set, greyed.

Hit List
- **Members of a guild on your list could stay unmarked on the map and in the Enemy Finder.** It happened when another player reported them before you met them. They are now marked as soon as you see them, and later reports alert you too.
- **Alerts from your party did not tag listed or wanted players you had not met yet.** The tag and the icon frame now show at once.
- **A wanted player from a guild on your list was treated only as wanted on the map.** Your own list now always comes first, so they alert you even with wanted alerts off. Their rank and wanted frame stay.
- **A hunted player who was on no list lost the hunted frame on alerts.** It now stays until you stop the hunt.
- **A vote you took back could stay on other players' lists for up to a week.** This happened when they were offline at that moment, or when you reloaded before it could be sent. It is now saved until it is sent, and repeated for a week so players who were offline hear it too.
- **Adding an enemy from an older map icon could move their last seen spot back in time.** A hunt could then send you to the old place. The newest spot now always stays, and the icon still fills in a missing level, race or class.
- **In battlegrounds, enemies you hunted or added had no class when the game hid it.** The hunt key, the add key and takedowns now take the class from the scoreboard, as proximity alerts do, while "Use battleground scoreboard for class" is on.
- **The add key also took players of your own faction.** They could never match, since the Hit List only checks enemies. It now takes only enemy players and says so otherwise.
- **Typing a player as "Main, Second" saved two entries.** Each then matched everyone with that name. It now saves one player, and asks for one at a time if you type several.
  - Pairs already split stay on your list. Remove the extra entry and type both names in the add box.

Global sightings
- **`/sa global mute` only worked with the exact capitals.** Names now match either way, also for players you muted before.
  - `/sa global unmute` with only the main name now lifts every player ignored under it, also those ignored automatically, and names them.
  - `/sa global` also counts Hit List messages.

Damage meter
- **Logging in counted your last fights again.** About 30 old fights came back as a new session, or were added to your dungeon run a second time. Each fight now counts once.
  - Sessions already saved twice stay in your history until newer ones replace them.
  - Party members' spells from before a login stay readable while the game still has the fight.
- **Switching the meter on could count fights from while it was off**, for example after a profile change. It now starts from that moment.
- **Pulling again within a few seconds lost damage.** The game goes on with the same fight, but the meter had already saved it, and the new hits and casts went to your next fight. A fight is now saved once it has been quiet for 6 seconds.
  - Shares, records and averages appear about 5 seconds later than before, then stay on the strip for 10 seconds.
  - Fight lengths are no longer about a second too long, so DPS is a little higher on short fights.
- **Gold kept old meter sessions open.** Selling, repairing or looting restarted the 30-minute idle clock, so the next day's fights could join an old dungeon run. Gold now goes into the session for where you are, and a stale session closes first, the same as for fights.
  - Gold from a new dungeon no longer goes into your previous run before the first pull.
  - Battleground gold counts only in Today and Week, and world gold no longer goes into a world PvP session.
  - Sessions already saved stay as they are.
- **Gold per hour counted idle time.** Time now counts toward the session it passed in. A gap of more than 30 minutes with no gold change counts as away, and the time up to a loading screen is kept.
- **Loot you sold was counted twice in the gold totals.** Its vendor value counted once as item value and again as income. Sales at a vendor now come off the item value, so the totals, shares and dungeon debrief count it once.

PvP Kit
- **The restock reminder repeated after a reload while you were queued.** It now comes only when you join a queue, and no longer misses one after you switch the reminder off and on.

Diminishing Returns
- **In battlegrounds, the Diminishing Returns row carried one enemy's crowd control over to the next.** The game hides player IDs there, so a first stun could show as a second, and the "immune" voice could play by mistake. The row now goes by the enemy's name, and starts empty on a new target when the name is hidden too.

Custom alerts
- **Custom alerts set to a zone did not notice you entering or leaving an inn or city.** A rule for the open world could stay on inside a city until something else changed. Rules are now checked again the moment the zone changes.

Voice alerts
- **A "down" voice could play while the buff was still up.** When the game hides an enemy's auras, as in battlegrounds and duels, a buff the addon could no longer read counted as ended. It now counts as ended only when the game says so.
  - The addon also stops looking up every spell on your list while auras are hidden, which saves work in big fights. /sa stats shows how many of these checks it skipped.

## 0.4.13

## The Italian Job

![Hit List: the Global tab with six ranked wanted players, and the page of the top one with score, last spot, kills today and the Upvote, Downvote and Hunt buttons](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/hit-list.png)

### New

Combo points
- **Sky bolt: lightning strikes every combo point you gain.** A new combo celebration.
  - A bolt comes down on each new point and flickers like real lightning: one strike on Low, a restrike on Normal, two on High.
  - At 5 a forked bolt hits all five at once, and small static crackles over the points while you hold.
  - Spending earths the charge: bolts shoot down out of the points and they go dark. Losing the points makes them fizzle out.
- **Weld chain: each new point is welded to the one before it.** A new combo celebration.
  - A spark hops from the last lit point to the new one and leaves a glowing weld that cools from white to gold.
  - At 5 the welds flare left to right, and a glint keeps running along the chain while you hold.
  - Spending reels the chain into its first point. Losing the points rusts the welds and they drop away.
- **Rain ripple: a raindrop lands on every combo point.** A new combo celebration.
  - The point dips as the drop lands and ripples spread over the water beneath it: one ring on Low, two on Normal, three on High.
  - At 5 all five ripple at once, and the odd raindrop keeps landing while you hold.
  - Spending pulls the points into a whirlpool. Losing them sinks them, with a few bubbles escaping.

![Sky bolt, Weld chain and Rain ripple, each at a new point, at the fifth point and when the points are spent](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/combo-celebrations.png)

Hit List
- **Hit List: your own list of enemies and your faction's wanted list, on one page under Alerts.**
  - Personal: the players and guilds you watch, moved here from Proximity Alerts. Your names and your on or off choice are kept.
  - Global: the players and guilds your faction voted onto the wanted list, ranked by votes. Pick one to see their level, race, class, last spot and who spotted them.
  - Hunters: who took down wanted players this week, this month and in all, the latest takedowns, a page for each hunter, hunter ranks and a Hall of Fame.
  - The dossier shows the continent from the game's own world map art, with the wanted player ringed and the other wanted players seen in the last day around them.
  - Enemy Finder: the Enemy Finder moved here from Developer Tools, with an Open button and how many enemies were spotted.
  - Settings: the global list Off, View or View and vote, alerts for wanted players, and switches for Hit List news in chat and Hit List lines in tooltips.
  - An In game card beside the page shows what you get: the red HIT LIST and orange WANTED toasts, their chat lines and the map colours, following your settings.
- **Vote players and guilds onto the wanted list.** It travels on Global sightings.
  - 3 upvotes and 3 downvotes a day. Votes last 7 days after you were last online and renew while you play. Your characters share those votes, and each vote counts once: it renews only on the character that cast it.
  - The top 50 with a score above 0 alert you like your own list: a sound and a "Wanted #3" line when they come near or are reported in your zone. A switch turns these alerts off, and Wanted alerts from: Everywhere adds a chat line for reports in other zones.
  - Your own list is never shared, and in View nothing is sent.
- **One Hit List menu everywhere: right-click any enemy.** On proximity toasts, world map and minimap icons, Enemy Finder rows and both Hit List tabs.
  - Every action is named and works both ways: Add to my Hit List / Remove from my Hit List, Add / Upvote on the global list / Remove my upvote, Downvote / Remove my downvote. Downvote shows once a name is on the global list.
  - The Global tab and the Enemy Finder details have the same actions as buttons.
  - Ctrl-click and Alt-click no longer add or vote, so nothing changes by accident. Toast menus open out of combat; in combat, use the key binding.
  - Wanted players show WANTED in orange on toasts, map icons and finder rows; your own show HIT LIST in red. Your own rows show their global rank on hover.
- **Hunt a player: a strip on screen and a waypoint follow them.** Right-click an enemy and pick Hunt, or use the Hunt button on the Global tab or the Hunt key binding.
  - The strip shows their name, where they were last reported, how far that is from you and how long ago. Every new report from your faction moves the waypoint.
  - Click the strip to set the waypoint again, right-click it for the Hit List menu, or click x to stop. Hunting someone on no list adds them to yours.
  - Move it from Settings -> Hunting, or with the lock bars key binding. Reset strip position puts it back.
  - Move my waypoint while hunting can be turned off, so your own waypoint stays where you put it.
- **Wanted players have their own icons.** A gold frame around the class crest for wanted players, a crown for the highest-ranked one, and a red frame that pulses for the player you hunt.
  - World map and minimap: wanted icons are larger, sit on top, never fade out early, and come first when enemies share a spot or the icon limit is reached. The world map adds their rank.
  - The world map corner card gets one line for the player you hunt, or else the highest-ranked wanted player seen: rank, name, zone and how long ago. Right-click it for the same menu as the icon.
  - The same frames show on proximity toasts, the hunt strip, Enemy Finder rows and the Hit List.
  - They show even when the other enemy icons are off. Needs Global sightings. Turn them off under Hit List -> Settings -> Global list -> Wanted players on the maps.

![A zone map where wanted players wear a gold frame with their rank, the top one a crown and the hunted player a pulsing red frame, with the corner card, the hunt strip and a Most wanted toast](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/hit-list-hunt.png)

- **Kill reports and a heat trail.** When a wanted player kills you in the open world, your faction hears about it (View and vote only).
  - The Global tab shows how many of your faction a wanted player killed today and where, and how often they killed you this week.
  - The dossier map draws their trail: every spot they were seen or reported in the last two days, fading with age.
  - A switch under Settings -> Hunting turns kill reports off both ways.
- **Nemesis and revenge.** The Personal tab names whoever killed you most in the open world this week, with a button to hunt them.
  - When the same player kills you twice in a day, a card offers to add them to your list, upvote them or hunt them. Never in combat, once per player a day, and it can be turned off.
  - The killer comes from the death recap. When the recap names no one, the enemy player targeting you when you died counts, marked "likely", and is never reported to your faction.
- **Takedowns and the Hunters ranking.** When a player on your Hit List dies in the open world within 3 seconds of your honorable kill count going up, it is your takedown. A corpse that was already there does not count.
  - Takedowns of wanted players and of members of wanted guilds are claimed for your faction (View and vote only); a second claim on the same death marks it confirmed. Group members who run SoundAlerter claim it too. A claim that cannot go out at once is tried again for 9 minutes.
  - The Hunters tab ranks hunters by takedowns for the week, the month and all time, with a Latest list of takedowns. Long lists scroll. Up to 20 takedowns a day count for each hunter; takedowns of players only on your own list show under Latest as not ranked.
  - Taking down the player you hunt ends the hunt. The Global tab adds how often a wanted player was taken down this week and by whom, and a wanted guild lists its wanted members.
- **Weekly and monthly champions.** The week starts again with the weekly reset and the month with the calendar month. Winners are named ten minutes later, so late takedowns still count.
  - Last week's top hunter becomes Hunter of the week and the top wanted player Most wanted; last month's top hunter becomes Champion of the month. One chat line marks each.
  - Winners are kept even if you skip whole weeks or months: they are added the next time you play.
  - The titles show in unit tooltips and on each hunter's page, which keeps every Champion of the month and the last 80 Hunters of the week. Most wanted shows on toasts, and other wanted players show their rank in your tooltip.
- **A page for each hunter.** Click a hunter on the Hunters tab for who they are (class, race, level, guild), their titles, their stats (confirmed, best day, favourite zone, most taken-down target) and their latest takedowns.
  - Hunters who share their takedowns share these details with them. Sharing is on; the Share my takedowns switch under Settings -> Hunting turns it off and sends nothing.
- **Hunter ranks and a Hall of Fame.** Takedowns in all raise a hunter through six ranks: Tracker (1), Stalker (5), Bounty Hunter (15), Manhunter (40), Headhunter (100) and Legend of the Hunt (250).
  - The rank shows in its colour in unit tooltips, as a crest on the Hunters lists, and on each hunter's page with a bar to the next rank.
  - The Hall of Fame button on the Hunters tab keeps the records (best day, week and month, most weeks won, most hunted player), every Champion of the month, the Hunters of the week, and the Legends and Headhunters with the day they got there.
  - The Hall of Fame is a moonlit druid grove: three rune stones around a moonwell name the Hunter of the week, the Champion of the month and the Most wanted. Click a hunter's stone to open their page. Until the first takedown the grove sleeps in grey.
  - Players keep the Hall of Fame for each other. When a week or month ends, SoundAlerter players compare winners: once 3 characters agree, that winner is marked agreed in everyone's hall. A larger group that recorded someone else can still correct it. New players receive the past champions from others.
  - Records, ranks and totals stay your own count. Your own result is kept when the others agreed on someone else. Off with Share my takedowns; in View you only receive.
  - The hall and the wanted list stay with you when the game changes your realm's name.
  - Every rank and title has its own crest, from the Tracker's paw to the golden World Tree of a Legend of the Hunt. They show on the Hunters lists, on each hunter's page, in unit tooltips and in the weekly and monthly chat lines.
  - On a hunter's page the bar to the next rank is a vine that grows leaves.
  - Fireflies, falling leaves and the glow on the stones move only while the Hall of Fame is open, and stand still with Animate the options window off.

![The Hall of Fame: three rune stones around a moonwell for the Hunter of the week, Champion of the month and Most wanted, and the six hunter ranks with their crests](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/hit-list-hall.png)

- **Three new key bindings:** add or remove your target on your Hit List (or the player under your mouse), hunt your target (or the top wanted player), and open the Hit List.
  - /sa hit opens the page, /sa hit Name adds, /sa hit up, down or clear Name votes. /sa watch still works.

### Improved

Combo points
- **Combo celebrations do less work.**
  - The three new styles run entirely on the game's own animation engine: no addon code runs while they play, even while you hold 5.
  - The Shockwave burst shake and the Lightning arcs and Merge into star flashes now run on the engine too.
  - Every style does less on each combo point change.

Hit List
- **Players on your Hit List now show who they are and where they were last seen.** Each row lists the second name, level, race, class, zone and map coordinates.
  - Add an enemy from the map, the Enemy Finder or a toast, and the row fills in at once from that sighting.
  - Nameplates you pass add the second name, and later reports keep the details current.
  - Details are saved, so they are still there after a reload or the next day.
  - Hover a row for the exact spot.

Global sightings
- **Enemy icons on the world map and minimap are redrawn.** Solid class-coloured discs with a dark symbol, and a thicker time ring, easier to read at their small size.
  - The stealth eye is larger and brighter.
  - They use about a third of the memory.

![Enemy icons for all nine classes, before and now](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/enemy-icons.png)

PvP Kit
- **The PvP Kit catalog has 18 more items and better sources.** New rows include Tidal Charm, Horned Viking Helmet, Ramstein's Lightning Bolts, Emblem of Slamming, Counterattack Lodestone, Escape Plan and the stun, silence and disarm weapons.
  - 25 items now say exactly where they or their schematic come from, with drop chances. M73 Frag Grenade, Slumber Sand, Cold Basilisk Eye and Riverglades Marsh Gas no longer say unknown.
  - The map also shows vendors, such as the two Merchant's Favor camps that sell the SAF-T, EZ-Thro and Poultryizer schematics.
  - Works on players no longer hides items for humanoids, such as the Gnomish Mind Control Cap. Scented Runewood Brooch is gone from the list, because it only charms furbolgs.

Proximity Alerts
- **The same enemy can now stay quiet for up to 60 minutes after an alert.** The old limit was 2 minutes.
  - Pick the time under Proximity Alerts -> Detection -> Same enemy alerts again after, in steps from 5 seconds to 60 minutes. Your saved time is kept.
  - Other enemies still alert at once, and Hit List alerts keep their own timing.
  - Alerts for an enemy targeting you go up to 60 minutes too, instead of 30 seconds: Alerts -> Enemy awareness -> Targeting alerts again after.

### Fixed

Options
- **Options pages slid in again every time they refreshed**, for example after each vote or list change. They now only slide in when you open them, and large panels no longer light up under the mouse.

Combo points
- **Turning combo points off and on again with the bars unlocked lost the 5-point effect.** It now comes back while you still hold 5.

Energy bar
- **The "on shift" energy estimate counted every Furor talent as one point.** With two points or more it stopped at 20%; it now reads your points from the talent tree and grows to 20% per point.
- **Pounce Bleed on the Spell Tracker sometimes did not show, and Faerie Fire could hide it.** Openers such as Pounce or Rake now start their timer at the cast, and a debuff read before combat stays until it runs out instead of vanishing when the target's debuffs change. Rip and Rake get the same fix.

Spell Tracker
- **Stun and other crowd control timers ignored diminishing returns.** Pounce after a rogue's Cheap Shot now shows half its length, the next stun a quarter, and an immune one starts no timer. The full length is back 18 seconds after the last one ends.
  - It counts your own crowd control, and anyone's on your target until you enter combat. The game hides other players' debuffs during combat and in battlegrounds, so a friend's stun there cannot be counted.
  - A shortened stun is no longer remembered as the spell's normal length.

![Four stuns in a row on one enemy: full length, half, a quarter, then immune with no timer](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/stun-timers.png)

Diminishing Returns
- **The Diminishing Returns rows went wrong in combat.** A crowd control effect that was still running could switch to its reset countdown early, and new ones did not show. Running effects now finish on time, and your own stuns, roots and fears on your target show as you cast them.
  - Crowd control on you now shows in combat too, and the reset starts at once when you trinket out of it.
  - The game hides other players' crowd control on enemies during combat, so only yours is counted there.

## 0.4.06

## Alert Recipes

### New

Bar textures
- **Magma: a crust of cooling rock on a clear bar**, for resource bars and casting bars.
  - Dark plates with glowing orange edges slide slowly along the bar.
  - The bar itself is see-through: you see the world through the cracks, and how far the crust reaches is the bar's value.
  - Works on vertical bars too.
- **Storm: rolling cloud, slanted rain and lightning**, for resource bars and casting bars.
  - Bolts flash at uneven gaps. On High a second, sideways arc flashes on its own rhythm; on Low the rain goes and the cloud and lightning stay.
  - Horizontal bars only, like Fire and Snow. Both textures keep their pace at any frame rate and through lag.

![Magma and Storm: a see-through resource bar with glowing rock plates reaching 88 %, a Fireball casting bar in crust, and a Storm mana bar and Lightning Bolt casting bar with cloud, rain and a bolt](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/bars-magma-storm.png)

Notices
- **New Enemy casts tab: a slim line when an enemy player on your target or focus starts a spell with a cast bar**, like Aimed Shot or Polymorph.
  - No box or border: the spell's icon, its name in white, the caster and the seconds left in small grey text, and a thin red line that drains until the spell goes off.
  - It fades in with a soft tick, the same for every spell. A cast that does not finish stays a moment, its name green for Interrupted or grey for Failed.
  - Options: arena enemies, creatures, dungeons and size. Off by default.
  - The game hides which spell an enemy casts, so SoundAlerter can show it but cannot read it: every cast-bar spell shows, heals included, no spell gets its own voice, and it cannot tell whether a cast is aimed at you. Instant spells never get a line, because the game sends nothing for them.
- **Enemy instants: the icon of a buff your enemy target or focus just gained flashes for 2 seconds**, like Divine Shield, Evasion or a trinket.
  - In a duel, also the debuffs the opponent just put on you, like Kidney Shot.
  - The game draws these icons itself, like the Cast Feed's aura display, so they show although the spell is hidden. SoundAlerter cannot see them, so there is no tick.
  - Instants that leave no buff or debuff, like Kick or Arcane Shot, never show. An option on the Enemy casts tab, off by default.
- **New Gear swaps tab: the new main-hand or set icon and its name flash mid-screen for about 2 seconds** when your weapons or gear set change.
  - Like a green Healing weapons, an amber DPS weapons, or the name of your main or alternate set. Silent, and needs no target.
  - Follows swaps made with the Trinket Menu's buttons, the game's equipment manager or by hand, and needs the Trinket Menu's weapon or gear button turned on. A set swap that also changes weapons shows once, as the set.
  - While it is on, the small word under the Trinket Menu's collapsed diamond stays quiet; with Notices off the word shows as before.
  - On by default once Notices is on, with Try it and its own size.

Custom alerts
- **New Item check: show a resource alert only while a potion, healthstone or any item is ready**, on its own Item card.
  - Pick Healing potion, Mana potion, Healthstone or an item by ID. Ready means at least one in your bags and its cooldown over; you can also show it only while not ready.
  - A status line says how many you carry and when it is ready again. If the game ever hides the cooldown, the alert stays hidden instead of guessing.
  - The new **+ Potion reminder** button makes one in a click: in combat, with health below 20 % and a healing potion ready, a potion icon and Use potion show in green, and go away as soon as you drink. It is visual only: the game hides your health from addons, so it cannot play a sound.
  - It costs nothing while nothing changes: bags are read only when they change, the cooldown only when it changes, and one timer waits for the cooldown's end.
- **New Hide after slider: a resource alert hides a set number of seconds after it starts**, on the Show card. 1 to 30 seconds, Off by default.
  - Like a Thorns reminder that shows for 5 seconds when the buff drops, then gets out of the way.
  - It starts again the next time the alert starts: rebuff and let it drop, or spend and build your combo points.
  - Your own combo points start it from the rule. Health, mana, rage and energy are hidden from addons, so for those the alert's combat, zone, form, buff or item condition starts it; without one the slider is greyed out and says why.
  - One timer waits for the earliest end, and nothing runs while no alert uses it.

![Custom alerts: a green Use potion badge with a potion icon at 16 % health in combat, the Item card with Healing potion picked, Is ready and a status line, and a Hide after timeline where a Thorns reminder shows for 5 seconds, hides while Thorns is still missing, and shows again after a rebuff and a new drop](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/custom-alerts-potion.png)

### Improved

Damage meter
- **Ability tooltips now show Records: average and best, per cast or per fight.** Hover an ability on DAM, a heal or damage taken on DEF, or a spell in a party member's detail.
  - Spells you cast: Average cast and Best cast, the biggest amount per cast in any one fight. Best cast is marked exact when that fight had a single cast, so a crit shows as itself, and ≈ when it is that fight's average.
  - Abilities with no casts, like Attack, Thorns or ticking damage, and party members: Average per fight and Best fight. Damage taken shows Worst fight. A line under it names the fight.
  - The game hides single hit amounts from addons, so a true highest crit cannot be read; these come from the totals after each fight. Sessions from before this update show no Records.

![Damage meter: the DAM list with Shred hovered, its tooltip with Average cast, Best cast marked exact and the fight it came from, and a Thorns tooltip with Average per fight and Best fight](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/meter-records.png)

- **The graph now has a legend: each member's name in class colour with their total.**
  - Pulls: run totals for the metric you picked, Damage, Healing or Taken. Members with nothing in that metric are left out.
  - Session › Party: each member's group damage, in place of the names that were packed into the note.
- **Compare has a Your share row in dungeon runs: your % of the party's damage, against your earlier runs there.**
  - If you healed more than you damaged, it becomes Heal share and is compared only with runs where you also healed.
  - Hidden when you ran alone. Runs from before this update fill in as you play; the last five saved runs count right away.

![Damage meter: the Pulls graph with class-coloured stacks and a legend line under it naming each member with their run total, next to Compare for The Deadmines with a Your share row at 34% against your average and best](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/meter-legend-share.png)

Options
- **Buttons that delete or reset something are now red**, so they stand out: Delete spell in the Spell Tracker, Reset session and Reset all-time in Statistics, Clear trail in Footsteps and Reset metrics in Battleground Alerts.
  - The first click arms them in a brighter red with a pulsing edge and asks again; the second click does it.

![Danger buttons: a plain Export button, a red Reset session button at rest, and the armed Click again to reset with a brighter red and pulsing edge](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/danger-buttons.png)

Spell Tracker
- **New What works tab: exactly what the tracker can follow and what the game keeps from it**, as works, does not work and not yet tested in game.
  - In short: buffs and debuffs on you and your target, and your own cooldowns. Never focus, party or arena enemies, enemy cooldowns or enemy casts.
  - The Track on picker now says only you and your target, and See debuffs land in combat says it covers only your own spells that the Cooldown Manager lists.

Watchlist
- **Watched players and guilds are now lists instead of text boxes.**
  - Each player row: the main name in class colour, the second name and the zone under it, when you last saw them, and an x to stop watching.
  - Type a player as Main Second in the box under the list and press Enter or Add. The line under the box shows how the name splits, and warns when that player is already watched.
  - Sort by last seen or A-Z.
- **Hover a row for its story**: when you last saw them, where they were reported this session, who spotted them and how many alerts they gave you.
  - Guild rows show the last member you saw. Last seen comes from Statistics and is hidden while Statistics is off.
  - Reset on the Proximity page no longer empties the lists.

![Watchlist: watched player rows in class colours with second name, zone, last seen and an x, sorted by last seen, the Add box showing how a name splits, and the hover card with last seen, this session's reports, who spotted them and alerts given](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/watchlist-rows.png)

### Fixed

Global sightings
- **Hovered zones on the world map card keep their count ring in place.** The ring grew as meant, but its position grew with it, so it landed out at sea or in another zone; it now grows over its own zone.

Watchlist
- **Players added with their second name, like Bloodfang Ashveil, now alert.** The game gives addons only the main name, so a two-part entry never matched.
  - Entries now match on the main name; the second name is kept for you to read.
  - Bloodfang and Bloodfang Ashveil count as the same player: adding one when the other is listed does nothing, and Ctrl-click removes either.

## 0.4.05

## PvP in sight

### New

PvP Kit
- New PvP Kit page in Tools: every Forever item that stuns, roots, sleeps, fears, silences or charms another player, read from the game's own data, with its duration, radius, cooldown, the Engineering rank you need to use it and its diminishing returns. Click a column header to sort by it: once ascending, again descending, a third time back to the default order. Filters keep one effect, items anyone can use, items that work on players, items with a known source, items with a farm map or items in your bags.
- Pick an item for its card: what it does, its cooldown, whether you can use it and how to get it, with how sure that source is. 31 throwables share one 60 second cooldown, so glue and then a grenade never works, and nets and glue have no diminishing returns, so they chain freely. The Rules tab lists both.
- Items that drop from mobs, or whose schematic does, get a farm map: the zone with numbered rings where the mobs roughly are, each mob's level and drop chance, and a Set waypoint button that places the game's own waypoint there. Nothing touches your map until you click it. The spots are rough estimates, and dungeon drops mark the entrance.
- These items' game tooltips get the shared cooldown, the diminishing returns and the source, wherever you see them. Switch the lines on with Tooltip lines on the Catalog tab; they are off by default.
- My kit lists what you carry. The PvP Kit page has no on/off switch: the catalog, cards, rules and maps are always there, and each live part has its own switch, all off by default. Remind me to restock names any throwable at or under your number in chat when you queue for a battleground. The kit strip belongs to the Trinket Menu: Show kit strip on its PvP Kit tab shows each carried item with its count and cooldown, with one lockout for all shared throwables, under the bar or on a bar of its own.

![PvP Kit: the catalog sorted by duration with nets and glue marked as having no diminishing returns, beside the Large Rope Net card with its two drop sources, a Westfall farm map with numbered rings and the Set waypoint button](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/pvp-kit.png)

Watchlist
- When Global sightings reports a player on your watchlist in another zone, chat now says who, which zone and who spotted them. There is still no voice or toast for those. It says it again when they change zone, and at most every 5 minutes while they stay put. Reports in your own zone still give the voice and the WATCHED toast.

Global sightings
- Sightings now carry the spot ten times finer: a tenth of a map square instead of a whole one, a few yards instead of about 40 in a typical zone. World map and minimap markers, waypoints, tooltips and the report and copy lines use the finer spot and show coordinates with one decimal, like 42.4, 67.7. The spot is still where the person who saw the enemy stood, so a far-away sighting is only as close as its distance band. Older versions still read the new sightings, at the whole square as before, and sightings from them show at the middle of the square, unless a newer version already placed that enemy more finely in the same square, so the marker does not jump back and forth.
- This shares your own spot to within a few yards instead of a rough map square, so you are asked again: a note under the minimap offers Keep or Turn off. Until you answer, only the whole square is sent. Closing the note counts as Keep, as before. New installs see the new wording in their first question and are not asked twice. The Global sightings description in the options says the same.

![Global sightings: a marker at the middle of a whole map square before, a marker inside its tenth of the square now with coordinates to one decimal, and the Keep or Turn off note](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/sightings-tenths.png)

Trinket Menu
- Trinkets with charges show how many are left on a small tab in the corner of their icon, in the bar and in the flyout: Minor and Major Recombobulator, Goblin Mortar, EZ-Thro Bronze Mortar, Emergency Field Cloak and the field transporters. The tab turns gold at 2 left and red on the last one, with a ! when the trinket disappears after it. A trinket that stays with none left shows a grey 0 and a dimmed icon.
- Cooldown numbers on the Trinket Menu are now large and red in the middle of each icon, half the icon's size, on a small dark plate, so they read at a glance. They no longer turn gold and red as they count down, and the corner is left to the charge tab.
- Open the bar in combat: a new choice under Collapse to a diamond. The bar unfolds when combat starts and folds back to the diamond after it, once the mouse is off it. Off by default.
- Consumables row: a new Consumables tab adds one button per kind of consumable after the bar, off by default: healing potions, mana potions, other potions, elixirs, flasks, food and drink, bandages, weapon oils, stones and poisons, and healthstones and mana gems. Click uses the item shown, with its count and cooldown. Right-click switches to the next one of that kind you carry, also in combat. Hover a button for its list: what you carry first, then the rest of that kind greyed; pick one to show it on the bar, and a pick made in combat waits until combat ends. Weapon oils, stones and poisons go on your main hand. Each button has its own key binding.
- Separate bars: the gear buttons, the consumables row and the PvP Kit strip can each stay on the main bar or move to a bar of their own, set on a new Layout tab and, for the kit, a new PvP Kit tab after Gear & weapons. Each bar of its own has its own direction and icon size, and two lists, out of combat and in combat: shown, with the main bar, or hidden. With the main bar means it opens and closes with the bar, also from the diamond, and hovering it keeps the bar open. Unlock to drag them; bars snap to each other's edges. Everything stays on one bar by default, and the PvP Kit strip still hangs under it.
- A thin divider now sits between every group on the bar: trinkets, the set and gear buttons, and the consumables.
- Pick which kinds of consumables get a button on the Consumables tab.
- New Weapon colour option on the Look tab: the weapon swap button gets a red tint while your DPS weapons are on and a green tint while your Healing weapons are on. Only the weapon button is tinted, never the trinkets. Off by default.

![Trinket Menu: one bar with dividers between trinkets, gear and consumables, charge tabs in white, gold, red and grey, big red cooldowns, the consumables flyout, and gear and consumables moved to bars of their own](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/trinket-menu.png)

Bar textures
- New Blood texture for resource bars and casting bars: a dark blood wash with two layers of bubbles rising through it at different speeds, and a slow double heartbeat that darkens and brightens the blood. On High, bubbles also pop at the top edge. On Low the blood stays and only the smaller bubbles go.
- New Snow texture for resource bars and casting bars: soft snow falling at three depths, the near flakes bigger and faster, drifting sideways with the same gusts as Leaves. On High a few glints twinkle in the snow. Like Fire and Leaves, both show on horizontal bars only, and they keep moving at the same pace at any frame rate and through lag.

### Fixed

Memory
- Long play sessions no longer slowly build up memory. Since 0.3.24 three small lists were never cleared: the watchlist's record of enemies already checked, the party sharing record of what was sent and received, and the record of enemies that targeted you. Each kept an entry for every enemy you met until you logged out. They are cleaned every 30 seconds again.

Buff reminders
- A reminder line now only fades in and fades out, and otherwise stays still. The pop when it appeared and the nudge every 10 seconds are gone. The name and its spell icon also no longer shift each second while the last minute counts down.
- After a fight, a reminder no longer flashes on for a buff you still have, like Thorns. Right after combat the game can still hide which spell an aura is, and that was read as the buff missing; now the check waits and tries again 2 seconds later. Lines that were showing before the fight also wait for the fresh check instead of flashing back first.

Dungeon debrief
- The top spells ring on the You tab is now coloured, one colour per spell matching the legend. Before, it stayed grey on Forever.
- On the Party tab, gold now marks the top value in each column. Before, each player's role column was gold, so every damage dealer's damage looked like a best.

Quick Start
- Choices in the Quick Start window now take effect at once. The zone switches, the target and focus or all enemies choice, the style cards and the alert types you hear used to wait for your next zone change or reload before the game-played voices and the procs voice followed them.

Resource bars
- The Poised rune now appears the moment your energy is full, instead of up to 3 seconds later. It is redrawn as a bold gold seal, a dark disc in a gold ring with an outlined P, sharp at its small size, and it fills up from the bottom in gold as the bar tops off. On Low it appears at once without the fill. It fades out when combat starts, and empties again the moment you spend energy.
- The health, mana, energy and rage bars now glide to each new value instead of jumping. Energy updates about ten times a second, so its fill used to step along in small jerks. Each update now only moves the fill and no longer resets the bar's scale and colour, so updates cost less.

## 0.4.04

## Cross the line

![Custom alerts: a low health badge with its icon above it and a glow on the left and right edges, beside the rule editor](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/custom-alerts.png)

### New

Custom alerts
- New resource alerts: a text badge, an edge glow or an icon on your screen when health, mana, rage, energy or combo points cross a line you set. Make one with + Resource alert on the Custom alerts page in Tools. Whose picks the unit: you, your target, your focus, your pet, or Party 1-4, where every member gets their own badge. On yourself you can watch all five values; on other units, health or mana.
- Each rule has one or two checks. When it is sets Below, Above or Between, with the numbers in percent; combo points count points instead and add Exactly. Fade in over makes the alert grow from nothing at your line to full strength that many percent further on, so it never flickers when a value hovers at the line; 0 switches it on at once. Second check (AND) adds another value that must hold at the same time, like health below 40% and energy above 50%. For OR, make two alerts.
- Only when narrows a rule further: in or out of combat, a zone (world, battlegrounds, arenas or dungeons), one of your own forms or stances or no form, and one of your buffs being up or missing, like low health while Barkskin is missing. The checks and every filter must all pass, your alert zones and the quiet and snooze rules from General apply on top, and a unit that is missing or dead shows nothing.
- Show picks any mix of a text badge, an edge glow and an icon. The badge text is the alert's name unless you write your own, %name puts in the party member's name, and the colour is yours. The edge glow has its own strength from 10 to 100%, and each screen edge, top, bottom, left and right, can be turned off, like a low health glow on the sides only. The icon is a potion or ability icon for resources and the spell's own icon for spell alerts.
- The game hides health, mana, rage and energy from addons, so for those the game itself draws the alert from your numbers: it shows for as long as the rule holds and cannot play a sound or post in chat, and the page greys both out and says why. Combo points are readable, so a combo rule can also play your sound and post a chat line, once each time it becomes true, like a finisher cue at exactly 5 points.
- Spell alerts can now show a badge, an edge glow or the spell icon as well, for 1 to 10 seconds, in a colour you pick.

![How a resource rule decides: two checks joined with AND, then the Only when filters, then the alert zone and quiet rules, then the badge, glow and icon; below, a hard switch against a fade in over 10%](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/custom-alerts-logic.png)

Damage Meter
- Dungeon debrief: when you leave a dungeon alive after killing at least one boss, a pill under the minimap button shows the dungeon's crest, your clear time and a gold pip per boss for two minutes; click it to open the debrief, in the same window as the battleground debrief. The top shows your clear time against your best run of that dungeon, NEW when you beat it, and your pulls, bosses, deaths and DPS. Dying and releasing does not count as leaving, and coming back within 15 minutes carries on the same run. Runs with no boss kill get no debrief. Needs the Damage Meter on.
- Run tab: every pull as a column, as tall as its damage, with bosses in gold, a red dot for each death and its length below. Each boss shows its kill time, wipes, deaths and DPS, with the change against your best kill of that boss, or first for a first kill; a boss's last pull counts as the kill and the ones before as wipes. Against your runs compares run time, DPS, damage and deaths with your best other run of the dungeon.

![Dungeon debrief: the pill under the minimap button with the crest, clear time and a gold pip per boss, and the Run tab with the clear time against your best, a column per pull with bosses in gold and deaths in red, and each boss against your best kill](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/dungeon-debrief.png)

- Party tab: everyone ranked tank, healer, then damage, with damage, healing, damage taken, kicks, dispels and deaths, each role's main number in gold and your row marked. Roles come from the group finder when the game gives them, and are otherwise guessed from healing and damage taken. Awards go to top damage, most kicks, top healing, most damage taken and most dispels. You tab: your top 5 spells as a ring with their share, the mobs you hit hardest and what hit you hardest, and your loot split into coins, quests, items and other, with the best items looted.

![Dungeon debrief: the Party tab ranked by role with each role's main number in gold and five awards, and the You tab with your top 5 spells as a ring, the mobs you hit hardest and what hit you hardest, and your loot split](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/dungeon-debrief-tabs.png)

- The Damage Meter page is split into General, Look and Debrief tabs. Debrief has a switch for the debrief, one for the pill, and one for each section, and changes show at once in an open debrief. /sa debrief opens the newer of your last battleground and your last dungeon run; /sa debrief run or /sa debrief bg picks one, and with the dungeon debrief off it says so.

Notices
- Drowning: a voice warns once per dive when your breath runs low, then a blue ring under the game's breath bar counts down the last seconds and fades when you surface. Warn at sets how many seconds are left when it warns (5-30, default 15). It ignores the quiet rules, Water Breathing and Aquatic Form never set it off, and the ring can be dragged and resized on the new Swimming tab of the Notices page.

![Drowning: a blue ring under the game's breath bar counting down, one dive from the voice warning to the fade at the surface, and the Swimming tab with Warn at, Try it and the ring preview](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/notices-drowning.png)

### Improved

Custom alerts
- The page is rebuilt and moves from Advanced to Custom alerts in Tools. The list holds spell and resource alerts side by side. Each rule reads as a sentence that updates while you edit, like "When your health is below 30%, in combat, show LOW HEALTH as a badge and an edge glow", with short notes on what the rule can and cannot do. A live preview shows the badge, glow and icon, and sliders let you try any value to see whether the rule would show. Test puts the visual on screen and plays the sound. An alert can be switched off without deleting it.
- Play a sound and Chat alert are now separate switches, so one alert can do both. Alerts that used the chat alert before keep posting in chat only.
- Every alert sits in one stack you can move: Move the alerts shows each badge and icon in its place so you can drag them, with sizes for badges and icons, a gentle pulse you can turn off, and Reset position. An alert's icon sits centred above its own text; Icon position moves it below, left or right instead.
- Export and import carry the new alerts, and older export strings still import.

Notices
- Buff reminders can show the buff's icon, small, to the left of its name. Turn on Spell icon in the Buff reminders tab, where the preview shows it too. Off by default.

Damage Meter
- PARTY: clicking a member now shows what their damage, healing and damage taken came from for the whole session, saved when each fight is recorded. Before, it asked the game for their last fight only, and once the game dropped that fight, or after a reload, it showed nothing. Sessions recorded before this update still show the last fight while the game keeps it.
- Recording a fight after combat reads one party member per frame, so it never causes a hitch. An open session keeps its last 80 fights instead of 200, which keeps saved data small; its totals still count every fight. /sa perf now shows how long recording takes and about how much the meter saves.
- GRAPH, Pulls: a boss pull shows the boss's portrait instead of the gold diamond. The portrait is taken from the boss frame when the encounter starts, or from your dead target after the kill when there is no boss frame, and lasts for your current play session; pulls from before a reload, or bosses that had neither, keep the gold diamond. /sa perf counts portraits drawn and shown.

Battleground Alerts
- The battleground pill and debrief switches move from Statistics to a new Debrief tab on the Battleground Alerts page, laid out like the dungeon one. It adds a switch for each debrief section, Match, Team podium, Your records and Top spells, and changes show at once in an open debrief. The tab still works with Battleground Alerts off; the pill needs Statistics on.

### Fixed

Damage Meter
- New session resets the session the window is showing. Before, a session picked in the session list stayed on screen after the second click, so the reset looked like it did nothing. The reset also chose the session by where you stood rather than what the window showed. The strip now shows the fresh totals at once instead of waiting for the next fight, and a member you had clicked in PARTY is cleared.

## 0.4.03

## Turn the tide

![Resource bars: the Tide texture, a tank of liquid that follows the value and sloshes as you move](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/tide-bar.gif)

### New

Notices
- New Defense pops: when an attack does nothing to you, a gold word pops above your character: Dodge, Parry, Miss, Block, Resist, Immune, Evade or Reflect. The same word again within 1.5 seconds counts up in place, like Dodge x3, and up to three words stack. A soft click plays with each one. Partly blocked or absorbed hits still count as hits and stay quiet. Turn it on in the Defense pops tab of Notices, where you can also try it and set the size. Off by default.
- New Buff reminders: out of combat, a cyan word shows over you when one of your own class buffs is missing, like Inner Fire, Thorns, an armor, a shield, an aspect, Battle Shout or a weapon poison. It stays until you rebuff, gives a small nudge every 10 seconds, and hides in combat. A class with a party buff also counts party members who lack it, like "Power Word: Fortitude: 2", and mana buffs only count mana users. The last minute of a long buff counts down, like "Inner Fire 0:45". A soft chime plays when a buff goes missing, and not again when the reminders come back after combat. Turn it on in the Buff reminders tab of Notices, with Try it and its own size. Off by default.

![Notices: defense pops and buff reminders](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/notices-pops.png)

Resource Bars
- New optional Tide texture: the bar is a tank of liquid whose height is the value, empty at 0% and a tenth high at 10%. The tank's right wall stands at the value too and both glide to every new value, and each change sends ripples out from the wall. The liquid sloshes as you move: it tips back when you start running, throws forward when you stop, rocks when you strafe or turn, and splashes when you land. The slosh looks the same at any frame rate. It works on every resource bar, including energy whose value the game keeps hidden from addons, and a bar that is still costs nothing. Pick it, or any other texture, in Resource Bars, Look.

### Improved

Casting Bars
- The spell name and the time no longer overlap. The name starts at the left edge and the time sits in a fixed column on the right, so the name never shifts while the time counts down. A name too long for the bar ends in "…". The uninterruptible lock has its own spot beside the time. A bar that fills to the left is mirrored. Vertical bars show the name and time in a label beside the bar, lined up with the end the bar fills toward.

![Casting bars: the name and the time never overlap](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/castbar-text.png)

Damage Meter
- GRAPH, Pulls: every pull is now a column of the same width, in order, so short trash pulls are as easy to read and hover as bosses. A thin strip under each column shows how long the pull lasted against the longest one.

Displays
- Every movable display now unlocks, drags and resets the same way: cast bars, cast feed rows, resource bars and combo points, Spell Tracker icons, PulseDown, the DR tracker, the Damage Meter strip, Trinket Menu, the speed meter and the Notices anchors. Unlocked, each shows a shaded plate with its name, drawn above the options window so you can drag it with options open. A drop snaps to whole pixels, dragging waits until combat ends, and a drag that is still going when combat starts stops and saves. Cast bars gain Reset position. While unlocked, parts you have switched off show too, so you can place them first. Locked displays keep their own tooltips and clicks.

Global sightings
- New Icon lifetime setting: choose how long an enemy stays on your world map, minimap and in the Enemy Finder after the last report: 2, 5, 10, 15 or 30 minutes. The default goes up from 10 to 15 minutes. Icons stay full strength for the first 2 minutes, then fade slowly until the time runs out. It only changes what you see, not what you share.
- Copy name in the actions menu is now Copy details. It puts one line in the chat box, ready for Ctrl+C, with the enemy's name, level, race, class and spot: "Bob Second 70 Orc Rogue - Nagrand (45, 62)". The Copy details button in the Enemy Finder copies the same line.

![Global sightings: icon lifetime and Copy details](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/sightings-lifetime.png)

Notices
- The Notices options now have three tabs: Notices, Defense pops and Buff reminders. The Locked pill in the header unlocks the gold defense anchor and the cyan buff anchor together, so you can drag both, and Reset position puts both back. A live preview on the two text tabs shows the words in their colour and size.

Speed Meter
- The number now gives a short bump when your speed changes by 5 points or more, like a form, a mount, a sprint or a slow. Small changes and the dimmed combat value never bump. The % sign is smaller, so the number reads first. Turn the bump off in Speed Meter, Look.

### Fixed

Displays
- After switching profile, dragging cast bars, resource bars and Spell Tracker icons followed the old profile's lock. Each display now reads the active profile every time.

Enemy Finder
- Each enemy's race now shows in the details and the row tooltip, and typing a race in the search finds them.

Notices
- The Play, Try it and Play all buttons no longer count as alerts in Statistics.

Spell Tracker
- Clearcasting (druid and mage) now stays right in combat and through druid form changes when combat data is on. The game lists it under the talent (Omen of Clarity, Arcane Concentration), so it was never matched and vanished on the next buff change.

## 0.4.02

## Trackable mischief

### New

Global sightings
- The class icons of global sightings on the minimap and the world map now take clicks. Left-click a minimap icon to open the world map on that zone, Shift-click to set a waypoint with the game's arrow on the enemy's last spot, Ctrl-click to watch or unwatch them, and right-click for the actions menu.
- The actions menu offers Watch, Set waypoint, Tell group, Find in Enemy Finder, Hide for 15 min and Copy name. Tell group posts one line to your battleground, raid or party chat with the enemy's level, class, spot and how long ago they were seen. An icon that stands for several enemies lists each of them, newest first, up to ten.
- Hide for 15 min silences one enemy completely: no icon, toast, voice or watchlist alert, even when they come close. It ends by itself, and Show hidden enemies in the same menu brings everyone back at once.
- The icon tooltip lists the clicks and says when the enemy is on your watchlist.

![Global sightings: clicks, the actions menu and Hide for 15 min](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/sightings-actions.png)

Damage meter graph
- The Session view has a Party button when you fought in a group: one DPS line per member in class colour, yours thicker, for you and the four biggest damage dealers. Hover a fight to read each member's DPS.
- The Pulls view stacks Damage, Healing or Damage taken per member, so a healer is no longer an empty slice.
- Hover a pull to see each member's total, per-second rate and share of the pull, plus deaths.

Damage meter
- A new GOLD tab shows where your gold came from: loot coins, quest rewards, other income, and the vendor value of the items you looted, split into grey, white, and green or better. Spent is one total, and Net is coins, quests and other income minus what you spent; item value sits beside it, since you may keep the items.
- The GOLD tab has Session, Today and Week buttons, gold per hour from the time you were logged in, your top items and quests, and the zones that paid best. Hover any row for the details.
- Click the session name at the top of the window to view another session: the one where you are, a dungeon run you just left, or a saved one. While you look at another session, fights do not replace it.
- DAM lists your kicks under the hit table, with the spells they stopped: "Kicks 4: Frostbolt 2, Greater Heal 1, other 1". They come from SoundAlerter's own interrupt detection, so they count solo and in world PvP, not only in groups. In combat the line updates the moment a kick lands, and in a group the game's own count is used when it is higher.
- The last 5 dungeon runs and the last 3 world and world PvP sessions keep their full detail when they end, so DAM, DEF, PARTY, GRAPH and GOLD still show them later.

![Damage Meter: the GOLD tab, kicks on DAM and full spell details on hover](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/meter-gold-kicks.png)

### Improved

Damage meter
- Hovering an ability on the DAM and DEF tabs, or in a member's spells on PARTY, now shows the same details as the Spell Finder below the meter numbers: spell ID, rank, cast time, range, icon ID, active or passive, known, cost, charges and the spell's description.
- Each fight keeps the five members who did the most damage, instead of the first five the game listed. World and PvP fights in a group now keep their members too, not only dungeon pulls.

Lethal skull
- Finishers such as Rip and Rupture are judged by the combo points you spent, from the matching tooltip line and from what each combo point count really dealt in past fights.
- Bleeds on players and bleeds on creatures are learned apart, so player damage reductions no longer make the skull show early in PvP.
- Remaining damage is counted tick by tick, so the skull no longer shows up to one tick late.
- A fight where you changed target while a bleed was still running no longer teaches a rate, because the bleed kept dealing damage out of sight. Learning starts from the tooltip rate, so one lucky fight cannot swing it, and the tooltip is read again after a fight or a gear change. Rates learned before this version start over once.

### Fixed

Voice alerts
- Many spells only alerted at one rank, often rank 1, so the rank players actually use stayed silent. Every rank is now listed for Drain Mana, Mana Burn, Greater Heal, Pyroblast, Aimed Shot, Tranquility, Mana Tide Totem, Starfire, Ancestral Spirit, Blessing of Sacrifice, Nature's Grasp, Entangling Roots (and its ending), Fear, Psychic Scream, Howl of Terror, Death Coil, Hammer of Justice, Scare Beast, Stealth, Vanish and Freezing Trap, plus Healing Wave rank 1.
- Divine Shield and Divine Protection ending now announce at rank 2, and Blessing of Protection ending at every rank, matching when they start.
- Starfall, Shadowfiend, Frozen Orb, Icy Veins and Combustion now also alert on Forever's own versions of the spells, and the newer Forever ranks of Holy Shield, Mana Tide Totem and Sniper Shot alert too.

![Voice alerts: every rank now speaks](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/voice-ranks.png)

Interrupt alerts
- The minimum cast time for interrupt alerts no longer hides the kick itself: a short cast you kick stays silent as before, but still counts on the Damage Meter.

Damage meter
- The Pulls view scaled to your own damage, so a party's stack could rise above the graph. It now scales to the whole stack.
- Boss names written over the Pulls view piled on top of each other. A boss pull now has a small gold diamond and a death a red dot; hover the pull for the names. Graph scales use round steps with short labels such as 10k, 20k, 30k.
- In a long dungeon run the last pulls of the Pulls view showed no column, only their boss mark, because the graph ran out of slices. Every pull now gets a column: pulls are split by member while there is room, and the rest show one solid column with the same total.
- Deaths could show as zero after you died, because they were read from an amount the game's death list does not reliably fill. Your deaths now come from the game's own death event, and each death in the list counts as one for party members.
- The druid portrait in the Damage Meter window showed a glowing white orb while you were in a form, because the game hands out that glow as the icon of the active form. It now shows the form's own icon, and your class crest outside a form.
- A member's spell details could come from the wrong fight after a relog or a meter reset, because the game numbers its fights again from the start. Details now show only while the game still holds that session's fights.

## 0.4.01

## Your damage, your records

### New

Damage Meter
- Damage Meter, a new page under Displays: a small strip with your DPS, damage and healing, read from the game's own damage meter. In combat it shows the game's numbers with a pulsing red dot, and the line under each number shows you against the top of your group. After the fight it holds for 10 seconds, counts up to the saved fight and compares it with your records, then shows your session. When nothing is happening it shrinks to your DPS; hover it to see the rest. Off by default.
- World, world PvP and dungeon runs are kept apart. A world session starts at login or after 30 minutes without a fight, a dungeon run lasts while you stay with 15 minutes of grace, and any fight with an enemy player counts as world PvP. It keeps 20 runs, 20 PvP sessions and 14 days of world play.
- Click the strip to open the window, Shift-drag it to move it even while locked, and right-click it to open the Damage Meter options. DAM lists your spells with their icons, share, casts and damage per cast, your targets and your hit table. DEF shows how many attacks you avoided, damage taken by spell, your healing and your deaths. Four cards on the left compare your last fight with your session.
- PARTY ranks your group by damage, healing or damage taken, with interrupts, dispels and deaths; click a member to see their spells in their last fight. Post top 5 sends the ranking to your group after combat.
- GRAPH draws every fight of the session with your running average and your best fight ringed in gold, a pull map for dungeon runs, and how your last fight compares with your average and record.
- The ? tab explains how everything is measured and shows what the meter is doing right now: reading in combat, saving a fight, or ready with the time of your last save.
- Hover a row after the fight for its details. The window is lit in your class colour, numbers count up and roll into place after each fight, and a new best sends a gold glint across the first card. Details wait until the fight ends, because the game hides the numbers from addons in combat.
### Changed

Proximity
- Enemies flying over you on a flight path no longer set off proximity alerts. They stay silent until they land, and then alert as usual; while they fly they are not counted in sightings. A new switch, Alert for enemies on flight paths (Proximity, Detection), makes them alert like anyone else.

Casting Bars
- The casting bars now show the spell's full cast time next to the countdown, for example 01.482 / 02.500, also for casts whose timing the game hides from addons. A pushed-back cast updates its total. Switch it off with Show total cast time (Casting Bars, On the bar).

Battlegrounds
- Flag toasts now know which side the carrier is on for every flag message, including "has taken the flag", "has dropped the flag" and captures, using the team the game tags each message with. Allies get the green toast and enemies the red one. A carrier the game gives no team for gets a grey toast and no "enemy" call instead of a red one, and the toast's flag icon shows the flag actually carried.

### Fixed

Casting Bars
- Long grass and Dead gnomes now show on the casting bars. Picking either one used to leave a plain filled bar.

## 0.4.00

## Cooldowns pulse back

### New

PulseDown
- PulseDown, a new page under Displays: when a spell, item, potion or pet ability comes off cooldown, its icon pulses on screen so you see what is ready again. It works in combat too, because the game itself times every cooldown, and it costs nothing while it waits. Off by default; switch it on, unlock it to drag the icon where you want it, and press Test to see it.
- Ten kinds of cooldowns, each with its own switch and all on: class abilities, spell charges, racial and general spells, pet abilities, profession cooldowns, trinkets, other equipped items, potions, healthstones and bandages, and other usable items. Potions and healthstones share one timer, so they pulse once. Cooldowns shorter than 2.5 seconds never pulse (adjustable), and a Never pulse list starts with your Hearthstone.
- Every look is yours to pick, on Animation and Border tabs with a live preview: 14 entrances, 6 effects while shown, 12 exits, 6 shapes, 10 border styles, 12 border animations, 4 colour modes, and the time for each step. When several cooldowns come back together they show one after another, the newest replaces the last, or three sit side by side.

![PulseDown: how it works, every look, ten kinds](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/pulsedown.png)

Statistics
- The Snapshot box now has its own tabs in the BG view. Now shows your last match and where you placed in your team for each stat, against your average. Form shows your streak, your last 10 results and your win rate over time. Maps compares your maps and the enemy classes you meet most. Bests lists your records; click one to open that match.
- The Honor view gets its own Snapshot tabs too. Today shows honor today against your usual day, the way to the cap and your next goal. Sources splits 30 days into battleground, kill and world PvP honor. Earners shows which battleground pays the most honor per hour. Calendar shows your last 14 days.
- Battleground debrief: clicking the result pill after a match opens a debrief you can drag anywhere (it remembers the spot for each character). Your team against the enemy on the map's own score, killing blows and damage; your team's podium on damage, or on healing if you healed more, with your place when you are not in the top three; your five personal records with NEW on any you beat, measured against your best before this match; and your top five damage spells with their icons. It has a soft shadow, a red or green band behind the result with your faction crest, shaded bars, medal-edged podium steps with class icons, a bar showing how close each record came to your best, and larger, sharper text. Closing it stops everything it was animating. It is on by default; switch it off under Statistics, Battlegrounds tab, and the pill opens the small result card again. `/sa debrief` opens your last match at any time.

Trinket Menu
- Two new keys under Key Bindings, SoundAlerter section: Switch to DPS weapons and Switch to healing weapons. Each always puts on that pair, also in combat, so you no longer have to know which pair you wear before you press the toggle.
- With the menu collapsed to a diamond, every weapon switch fades the pair's name in and out under the diamond: DPS in amber, Healing in green. While you wear your DPS weapons the diamond itself turns red; with your healing weapons, or with the weapon button off, it keeps its usual teal.

### Changed

Interrupts
- The interrupt-ready voice now learns your interrupt's cooldown from the game's own timer, instead of checking ten times a second while the cooldown runs.

Voice Alerts
- A preset you save now keeps your Chat Alerts settings too: what gets announced, the stealth filters, the Proximity and Battleground switches, the channels of every area and your message texts. Apply brings them back with your voice switches, Undo takes both back, and Update stores both. A preset saved before this keeps your chat as it is until you press Update on it. The built-in presets still change only the voice switches.

Trinket Menu
- Sharper text on the buttons and under the diamond: labels, hotkeys, cooldown numbers and the weapon name now use Arial Narrow at a whole number of screen pixels with a one-pixel shadow, instead of an outlined font that smeared between pixels. It follows your UI scale and resizes itself when you change it.

Proximity
- Turning Proximity Alerts on from its options page now switches on the zones you hear alerts in when no proximity zone is on yet, falling back to World PvP, the same as the key, the minimap click and the setup wizard. The key and minimap click used to switch on World PvP only; their chat line now names the zones that came on.

Battlegrounds
- Flag and base alerts now count in Statistics when their voice plays instead of when it is queued, so alerts the voice queue replaced or dropped as stale no longer add to your totals. Flag and base chat lines now show in your own chat when no chat channel is available, like every other alert line.

Performance
- /sa perf adds a PulseDown line: events and the time each takes, cooldown reads, reads skipped, timers armed, pulses and callbacks.
- Every texture is now stored compressed, the same pixels in about a fifth of the space: the Textures folder goes from 3.0 MB to 0.6 MB.

Under the hood
- Every feature now starts, follows a profile switch and saves its settings through one shared path, instead of each keeping its own copy of that code. Features behave the same way, and a new feature no longer has to be added by hand to six separate lists, which is how the Profiles overview fell out of date.
- A setting is checked against the addon's own defaults before it is saved, so a mistyped or outdated setting name is refused instead of quietly stored.
- Every settings change, from an options page, a key binding, the minimap menu, the setup wizard or a slash command, now goes through one path, so it has the same effect wherever you make it.
- Every voice alert now plays through one shared step for its zone and quiet rules, re-arm, statistics and playback, so alerts behave the same way. Proc voices and Notices now also report when voice playback is unavailable.

### Fixed

Casting bars
- The Pop entrance no longer dips and then snaps at the end: its two size steps now join smoothly.

Statistics
- In the BG and Honor views the Snapshot box no longer says tracking is off while it is on.

Profiles
- The overview on the Profiles page now lists every feature that has an on switch. PulseDown, DR tracker, Speed meter, Trinket Menu, Footsteps and Minimap tracking were missing.

Global sightings
- Joining the hidden sightings channel no longer triggers an "action blocked" error when a fight or a battleground starts: the join, and the switch to the next day's channel, now wait until you leave combat.

Spell Tracker
- Pounce Bleed now shows on its tracker icon in combat whichever rank of Pounce you cast, instead of only the rank the icon was set to.

## 0.3.25

## Stacking debuffs

### New

Resource Bar
- Five-second rule on the mana bar: after a spell that costs mana, a thin line runs across the bar for five seconds, the time until your spirit regen starts again. The next mana spell starts it over, except one made free by Clearcasting while combat data is on. On by default whenever the mana bar is shown; switch it off or preview it under the Mana bar settings.
- Shift marks for druids: small gold notches on the top and bottom edge of the mana bar, one pair for each shift your mana pays for, so two lit pairs means two shifts left. Shifts you cannot afford stay as faint notches and light up from the left as your mana returns. They breathe gently on Normal and glow on High, following the combo point animation quality. On by default with the mana bar; switch it off under the Mana bar settings.

![Mana bar timers and the Poised rune](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/mana-timers.png)

Spell Tracker
- See your debuffs land in combat. With the new Combat data switch, Spell Tracker uses the game's own Cooldown Manager to see whether your bleed or debuff landed on the target. A dodged or parried cast drops its timer, a debuff that runs out or is removed early ends its timer at once, and switching back to an earlier target shows its debuffs again straight away. You are asked once with a small card under the minimap; it is switched on at your next reload and the Cooldown Manager's own icons are hidden.
- Debuff stacks such as Lacerate show in the corner of the icon in combat.
- Lethal skull: a small skull in the top right corner of a target icon when your running bleeds and damage over time will finish the target. The game compares the damage with the target's health, so it also works when health is hidden. Turn it on per spell under Selected spell; size and look (Raid skull, Gravestone or Blood drop) are under Display, and the live preview shows all three inside its card. An optional pulse (off by default) gives the skull a short bounce every 1.6 seconds while it shows. It learns your real damage from the damage meter after each fight.

![Spell Tracker landing check, stacks and lethal skull](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/tracker-combat.png)

Options
- Long settings pages now have tabs: Resource Management (Bars, Combo points, Timers & marks, Look), Spell Tracker, Proximity, Trinket Menu, Flag alerts, Cast Feed and Casting Bars. Each page remembers the tab you last had open. Resource Management now keeps each bar's switch, colour and scale together, and the Poised rune, five-second rule, shift marks and swing spark are always in view on their own tab instead of under More options. Its preview now shows the rune, the sweep, the shift marks, the swing spark and an outline on each bar while unlocked.
- Lock position now sits at the top right of every page that has it, next to the on/off switch where there is one, with Reset position beside Reset to defaults. While unlocked, a strip across the top says so and has a Lock button. Your settings are unchanged.
- The options window has an x in its top right corner to close it, and you can now drag it by the bottom bar as well as the title. The bottom edge no longer resizes it; the bottom right corner and the right edge still do.

Voice Alerts
- Say my procs now also hears buff procs: Clearcasting (druid, mage and shaman), Nature's Grace and Shadow Trance, in and out of combat (in combat through the Combat data switch). /sa procs lists which still need a voice file.
- Your own presets can be updated in place: when your switches differ from the selected saved preset, an Update button (click twice to confirm) saves the current switches into that preset under the same name, instead of making a new one.

### Improved

Voice Alerts
- Spell alerts do less work on every aura change: each unit only looks up the spells it can trigger (yourself about a quarter as many as before, allies about a tenth), and spells whose voice and chat line are both off are skipped. Custom alerts are matched straight from the spell instead of checking every custom alert. Chat lines now show the spell's name when the game has no link for it.

![When enemy buff voices play, and fewer lookups per unit](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/buff-voices.png)

### Fixed

Zones
- With World PvP switched on (the default), spell and voice alerts now play in the open world. WoW Forever never says whether a zone is contested, so the switch never matched and only All zones let open-world alerts through.
- Statistics no longer file alerts from dungeons and cities under world PvP when the World PvP switch is on. Only the open world counts as world PvP now, whatever your zone switches say. Counts already saved stay as they are.

Resource Bar
- The Poised marker is redone as a gold rune P just right of the energy bar. It shows only out of combat, in Cat Form or on a rogue, with full energy, stamping down with a ring pulse. It implodes into its centre the moment combat starts or you leave Cat Form, and goes out at once when you spend energy. A stray energy update while you are already full no longer hides it. Its animation follows the combo point animation quality. The old marker never lit up and raised a Lua error in combat; both are gone.

Global sightings
- Answering the Global sightings card under the minimap (Keep or Turn off) raised a Lua error while the card closed. It now closes cleanly.

Voice Alerts
- "Enemy gains it" alerts such as Thorns no longer play when you target an enemy, or their nameplate appears, while they already have the buff. Only a buff gained while you can see them is called out, including one cast right after you target them, such as a paladin bubbling the moment you click them. Buffs and debuffs already on you after a reload stay quiet too, and custom aura alerts follow the same rule.

## 0.3.24

## Honor, grass and dead gnomes

### New

Honor
- The Honor view is rebuilt with a side rail: your Honor Points balance with how much room is left to the cap (it turns gold at 90%), your tiles, and your goals on the left; the charts on the right.
- The chart over time now follows your real Honor Points balance, so buying something shows as a red drop. Battleground honor is orange, world PvP honor blue, and the cap is drawn as a line once you get near it.
- Goals: add up to five items with their honor cost. Each shows how close your balance is, how much is left and about how many days it takes at your pace, plus a total for all of them. Goals use your real balance, so the Restart button is gone. An existing goal is kept. Long goal names are shortened without breaking a letter.

Casting bars
- Two new textures for casting bars only: Long grass, three layers of blades drifting past at different speeds with a gentle sway (a fourth on High quality), and Dead gnomes, little gnomes lying at random angles in three drifting layers.
- Each casting bar can now pick its own texture (Player, Target and Focus, under each bar's settings). Same as all bars keeps following the shared Bar texture.
- New Rounded corners option (Square, Small, Medium, Large): the bar, its fill, background, border and animated texture all get round corners. A bar too thin for the chosen size gets a smaller one.

![Casting bars: long grass, dead gnomes, rounded corners and a texture per bar](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/casting-bars.png)

1. Long grass on the player bar
2. Dead gnomes on the target bar
3. Rounded corners, from Square to Large
4. Each bar picks its own texture, or follows the shared one
5. The timer and stripe fixes

Voice Alert presets
- The presets are rebuilt as a row of pills, each with an icon and how many alerts it turns on. Pick one to see underneath what it does and what would change (how many alerts turn on and off), then press Apply. The preset that matches your switches exactly is lit green and marked ACTIVE, and it is the one selected when you open the page again, also after a reload.
- Three new presets: Defensives only (enemy defensives, so you know when to hold your burst), World PvP / stealth (stealth, trinkets, crowd control on you and big cooldowns) and Quiet (only crowd control on you, interrupts on you and trinkets).
- Save your own: type a name and press Save current to keep your switches as a preset, up to five. Pick a saved one and press Delete, then Confirm, to remove it.
- Undo now goes back up to five steps, and names the step it undoes.

New class voice alerts
- Eight new enemy buff alerts, each in its class list on the Voice Alerts page: Ghostly Strike (Rogue, on), and off until you switch them on: Bestial Wrath (Hunter), Ice Barrier (Mage), Power Word: Shield (Priest), Amplify Curse, Fel Domination and Soul Link (Warlock), and Holy Shield (Paladin). Every rank of each spell counts.
- Bestial Wrath sits on the hunter's pet, so it alerts when an enemy pet you have targeted or focused goes berserk. No other pet buff alerts.
- Power Word: Shield is cast often, so after one alert the same priest stays quiet for 15 seconds; other priests still alert.
- Arcane Wrath (Mage) joins the cast alerts, every rank. Like the other enemy cast alerts it plays only when the game shows which spell is being cast.

![Voice Alert presets and the eight new class alerts](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/voice-presets.png)

1. Preset pills with how many alerts each turns on; the active one is lit green
2. Preview what changes, then Apply
3. Save, delete and undo your own presets
4. The eight new class alerts

Proximity toasts
- Two new toast styles: Narrow stripe, a thin band with the enemy's icon, name and one line (class, distance, level, group) that glows at both ends in the class colour; and Stripe, slides in, the same band gliding in from the left and out to the right. Pick them under Toast style. A style change made in combat applies when combat ends, and toasts on screen are cleared when the style changes. Clicks, Ctrl-click to watch and the WATCHED tag work the same.
- New "Speak with toasts" option: turn it off and the toasts still show, without the class name and "detected". The Play button next to Show toast notifications now speaks the sample too while it is on, and Speak with toasts has its own Play. Both previews speak even during quiet times such as a flight path.

Stealth alerts
- New "Stealth from any enemy in range" option (Proximity Alerts, Stealth, on by default): Stealth, Prowl, Vanish and Shadowmeld still alert for every enemy nameplate near you, while other spell alerts follow Target & focus.

Diminishing Returns
- New row for yourself: crowd control on you is counted like on your target and focus, on its own row you can move.
- The options are rebuilt as one card per row (You, Target, Focus), like the chat alert cards: open a card to choose its own categories, whether it says "immune" (off for you by default), or copy its categories to the other rows. Your current categories and voice setting carry over to every row.

![Battleground voices for target and focus, stripe toasts, stealth from any enemy and DR on yourself](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/bg-toasts-dr.png)

1. Game voices follow your target and focus, so friends stay silent
2. Narrow stripe toasts
3. Stealth alerts from any enemy in range
4. Diminishing returns on yourself, one card per row

### Improved

Battleground view
- The match list is easier to read: rows are taller with a clearer line between them, and each match has a green or red edge for a win or a loss next to its W or L. The column names are short (KB, HK, DTH, DMG, HEAL, HONOR) so they are no longer cut off; hover one to see the full name. The team lists and your damage by spell inside an opened match get the same spacing and dividers.

Spell Tracker and options
- The Add a spell section of the options now stands out from the list of tracked spells: a warm card with an orange edge and a soft glow, headed "+ ADD A SPELL".
- Text boxes in the options (the spell ID box, names, notes) now have their own dark inset with an outline that turns orange while you type, so they no longer blend into the row when you hover it. Rows inside the Add a spell card hover with a warm tint instead of grey. The Voice Alerts checkboxes get the same dark inset and outline, so an unticked box stays visible when you hover its row.

Update notice
- The update notice now reads like the login line: "SoundAlerter has a newer release. Update it through CurseForge." The name shows once, in its own colour, without the extra "SoundAlerter:" prefix in front.

Less work
- Proximity alerts do less work where they are off: in a sanctuary, a zone you turned off, the first seconds after loading or while snoozed, an enemy is skipped before the addon looks at it, and the once-a-second recheck only runs when you limit the alert band. Party sightings now follow the same checks as your own, in the same order.
- The view only redraws when your honor changes, instead of checking every second while it is open.
- Changing one bar's texture rebuilds only that bar.
- Toasts no longer rebuild their backdrop each time one appears; each toast frame is styled once.

### Fixed

Voice Alerts in battlegrounds
- In battlegrounds the game's own buff voices also played for friendly players, because they listened to every nameplate around you. They now listen only to your target and focus, as the Who triggers alerts setting says. With All enemies in range they listen to the nameplates too.
- When the game hides whether a player is friendly or hostile, the addon treated them as an enemy, so a friend's buffs could play an alert. A hidden answer now counts as not hostile, and your target's and focus's side is worked out once when they change instead of on every buff.

Casting bars and Spell Tracker
- The timer next to a casting bar could grow huge and stay that way after a run of casts and interrupts, so every later cast showed an oversized number off the edge of the bar. The low-time pulse on the timer now always returns to normal size when a cast ends, is interrupted or a new one starts. The same fix applies to the timer on Spell Tracker icons.
- On a cast you can't interrupt, the grey bar's diagonal stripes no longer start squeezed together and spread out as the cast fills. The stripes keep the same size from the first moment to the end, in every fill direction.

Honor
- The kills and bonus split per match is fixed. On this server kill honor and bonus honor read the same in chat, so bonus honor was counted as kills. A line now counts as kill honor only when your honorable kill count goes up with it. Matches saved before the fix show as one plain bar.

Names in other alphabets
- Player names written in Cyrillic, Korean or Chinese could show as boxes on the proximity toasts, the battleground card, Statistics and the options pages, because the addon drew that text with a font that only has Latin letters. That text now uses a font with the game's own fallback for each alphabet, so those names show as written.

## 0.3.23

## Damn you BG bugs

Speed Meter
- The meter shows your real speed while you move: walking reads about 36%, backpedalling and slows show as they happen, and a flight path shows its own speed. Standing still it shows the speed you would move at, as before.
- In combat the game hides your speed, which left the meter blank. It now measures how fast you actually move, and while you stand still it keeps the last number it had, dimmed and marked with a ~ (for example ~132%).
- New "Tint mounted speed" option on the Speed Meter page (advanced) colours the number while mounted or flying too.
- The meter only works while you move or something changes your speed, so standing still costs nothing.

Battleground results
- After each battleground a small pill appears under the minimap button for 2 minutes (once you are out of combat), showing the result, the map and your best stat. Click it for your card: victory or defeat, length, honor, and your killing blows, honorable kills, deaths, damage, healing and objectives (flag captures and returns, bases) with your rank among all players, gold where you were best, plus badges such as "Most flag captures" and "Never died". The game only reveals the scoreboard numbers when the match ends, so the card appears then. Turn the pill off on the Statistics page.
- Statistics has a new BG view next to All-time and Session: your totals (matches, win rate, honorable kills, killing blows and deaths per match), a filter per battleground, and your last 50 matches. Open one to see its card, both teams side by side with a bar per player and a tab per stat, and your damage by spell for that match. Both teams are kept for your 10 newest matches.
- The Matches list is gone from the All-time and Session views of Statistics; your battlegrounds are in the BG view.
- Statistics has a new Honor view: today, this week, honor per match and per battleground hour, and your best match, then a chart of your running honor over 7 days, 30 days or since tracking began (a dot per battleground, world PvP honor in blue, your daily pace as a dashed line), and a bar per battleground for your last 30, split into honor from kills and bonus honor, filterable by map. Type an honor goal, an item's cost for example, to see your progress and about how many days it takes at your pace. World PvP honor counts from the honor chat lines; battleground honor comes from the scoreboard, so matches you already played show up too.

Battle voices (fixed again)
- Battle voices (the game's own voices for enemy buffs in battlegrounds and arenas) could stay silent for a whole match: the addon held back while any game lock for addons was on, and the game locks addons for the length of a PvP match. It now holds back only in combat, registers the voices the moment the game announces the match lock (the game still allows it then), and if the game ever refuses, it tries again once the lock lifts instead of every 2 seconds. A refusal costs one call, not one per spell and unit.
- `/sa probe` shows the battle voice state (ready, waiting for combat to end, or refused), when they were last registered and the match state at that moment, plus which game locks are on now. `/sa aurasound` shows the locks and the match state too.

Settings
- Selected choice chips, such as the channels under Sends to and the Preview as choice in Chat Alerts, no longer show as plain green blocks with no text until you click them.

Spell Tracker
- Tracked target debuffs such as Rip and Lacerate no longer vanish when you switch targets. Each enemy keeps its own timers: target another enemy and they hide, target the first one again and they come back with the time they really have left. A dead enemy's timers are not brought back. In dungeons the game hides which enemy is which, so there they still clear on a switch.
- Trackers now follow every rank of a spell: tracking Rake starts its timer from whichever Rake rank you cast, out of combat any rank on the target is read and its length learned, and learning a new rank no longer silences a tracker. Casting Pounce also starts a tracked Pounce Bleed (with its own length), and any spell starts a tracked bleed of the same name.
- Target auras are read at most once per frame instead of on every aura change, which saves work in busy fights.

## 0.3.22

## Battlegrounds find their voice

Casting bars
- Mouse over the target or focus casting bar during a cast to see the full spell tooltip: name, rank, cost, cast time and description. It works for enemy spells the game hides too, because the game draws the tooltip itself.
- The bar only catches the mouse while a cast is up, so clicks and camera drags pass through the rest of the time. Turn it off with "Spell tooltip on hover" on the Casting Bars page.

Voice alerts
- Every voice alert now starts about 0.15 seconds sooner: the silence before each recording was trimmed. The voices and their endings are unchanged, cut without re-encoding.
- Switching a spell on or off on the Voice Alerts page now reaches the game-played voices at once. Before, "Let the game play debuff alerts" only picked up the change on the next target or zone change.
- The Spell Alerts tab is rebuilt spells first: the class list and the spells are right at the top instead of below two screens of settings. Each spell is one row with its events as switches you click directly, a play button on hover and a box that switches them all; the expand badge is gone, and search no longer stops at 40 results. Arena extras, interrupts, loss of control and the game voice switches moved into "More options" drawers at the bottom, closed until you open them.
- A "Where and who" strip at the top sets the zones spell alerts play in (World PvP, Battlegrounds, Arenas) and who triggers them (target and focus, or all enemies in range), the same settings as in Quick Start. "Preview as" (World, Battleground, Arena) marks every event: played by SoundAlerter, played by the game, hidden by the game there, or not tested yet. In a battleground only "Enemy gains it" can play, through the game; arenas are still marked as not tested.
- Events have plain names: Enemy gains it, It ends, Starts casting, Uses it, Lands on you, Lands on a friend, Lands on an enemy, Your CC ends, Interrupts you. "Silence whole categories" is replaced by an on/off switch on each event chip above the list (on means it plays), and clicking the chip's name shows only the spells with that event. Event kinds that are off dim their switches on every spell. The "Silence all" preset is gone, since switching every event chip off does the same.

Global Sightings / Enemy Finder
- A single report now counts in full: no more "one report, not confirmed yet" note, and single reports are no longer dimmed on the map, the minimap or the zone card. "Hot" counts every recent sighting.
- The continent card shows only that continent: Kalimdor no longer lists Eastern Kingdoms zones, and its enemy, zone and watcher counts match. Azeroth still shows everything.
- New map and minimap markers: each enemy is a class crest in a dark disc, sharp at any zoom. A ring around it empties as the sighting ages, a small notch points where they were heading, an eye marks classes that can stealth, and enemies standing on the same spot share one crest with a count badge (the tooltip says how many more). Continent rings show the top three class crests around the count, with a red diamond when higher-level enemies are there.
- New installations see a small "Global sightings on" note under the minimap. Hover it for the details and Keep or Turn off; closing it keeps sharing on. Nothing is sent until you choose, and logging out without choosing keeps it on. Existing installs are not asked again.
- New Enemy Finder in Developer Tools: search every enemy spotted in the last 10 minutes by name (typos are fine), class, race or zone, and see where they are, where they came from, when they were seen, how many players reported them and how far away. It refreshes every 5 seconds while open. Click the Name, Zone, Level or Seen header to sort; click again to reverse, a third time to go back to best match.

Chat alerts
- Proximity chat lines say more: "Druid Leafy (60 Night Elf) near Stables 45,61", with the level, race, subzone and your map position. Enemies seen within 1.5 seconds of each other are sent as one line, for example "3 enemies near Stables 45,61: Druid, Rogue, Mage". Your own template can use the new #level#, #race# and #place# tags.
- Chat alerts are limited to about one line every 1.5 seconds (three at once), so a busy fight cannot flood your group or get you muted. Voices and toasts are never held back. /sa stats shows lines sent, merged, held back and blocked by the game.
- The "Chat alerts" item in the minimap menu and key binding showed the opposite of its real state. It is now ticked when chat alerts are on.
- The Chat Alerts tab of Voice Alerts is rebuilt around one card per area: spell alerts, proximity, battlegrounds and custom alerts. Each card shows whether it is on, where its lines go and a sample of the line, and opens to its channels, what it announces and its texts. One "Send chat alerts" switch at the top turns everything on or off. Each area picks its own channels (Say, Party, Raid, Battleground) and "Use for all areas" copies them to the others; the old default channel set and its "None" choice are gone, and your current channels are carried over to every area. The Proximity and Battleground pages keep their chat switch, and their "Open chat settings" opens their own card.
- "Preview as" (solo, party, battleground, arena) shows where each line really goes. It starts at where you are now. Channels that cannot work there are dimmed and explained: Say only works inside instances, Party needs a group, Raid a raid, Battleground a battleground or arena group, and in a battleground or arena the Battleground channel already reaches your party and raid, so they are not sent twice. When no channel is left the line is printed only in your own chat window, and the card says so. "Print sample lines in my chat" shows one sample per area.
- Spell announcements are grouped by situation, each group with its own switch and count: CC on you or a friend, your team's CC on an enemy, stealth, enemy cooldowns and interrupts. Each group holds its switches and the texts it uses. Every chat line can be edited, now including Divine Shield, "X down on Y", proximity and each battleground event, with clickable tags and a Default button, and the sample updates as you type. The "CC landed" text is shared by CC on an enemy and stealth, and both places say so.
- Silencing a sound category no longer silences its chat lines (interrupts, enemy buffs and cooldowns, cast start). Chat has its own switches and the "Send chat alerts" switch.
- Chat switch fixes: Fear on an enemy is announced for every rank, not just one. Sap on you or a friend has its own switch. "Polymorph" is split into "Polymorph on enemy" (now announced when it lands) and "Polymorph on you or a friend". The "Target and focus only" switch, which never did anything, is removed. The Notices switch is renamed "Print in my chat window", since nobody else sees it.

![Where each chat line goes, by area and by where you are](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/chat-hub.png)

Watchlist
- Watched players now get a red WATCHED tag and border on their proximity toast, and one voice instead of the watchlist voice followed by the class voice.
- Ctrl-click a proximity toast to watch that player, or Ctrl-click again to stop. It works in combat and does not change your target.
- Global sightings check your watchlist: a watched player reported in your zone gets the watchlist voice and a toast that says who spotted them. Enemy Finder shows watched enemies on a red row wherever they are, and Ctrl-click on a row watches or unwatches.

Battlegrounds
- Enemy buffs and cooldowns are voiced in battlegrounds and arenas. The game hides enemy spells there, so SoundAlerter could not hear them; now, when you enter, it hands the game every enemy buff and cooldown you have switched on (Divine Shield, Ice Block, Evasion, trinket and the rest) and the game plays your voice pack itself when an enemy on your target, your focus or one of the first 20 nameplates gains one. It is set up out of combat, before the gates open, and removed when you leave; a spell switched on or off during a fight takes effect after it. The game cannot tell friend from foe here, so an ally on your target or a friendly nameplate can trigger a voice too. These voices are not counted in Statistics, and the Visuals note says so. On by default; turn it off with "Let the game voice enemy buffs in BGs and arenas" under Voice Alerts, Engine and procs. Tested in a battleground, not yet in an arena.
- A teammate returning your flag no longer sounds like "Enemy... flag returned". The class voice now finds players by their full two-part name and from the battleground scoreboard, and when the class is still unknown, your own team's events skip the "enemy" voice.
- Proximity alerts and the watchlist now work in battlegrounds. The game hides enemy player IDs there, so these alerts were silent; enemies are now recognised by name instead. "Enemy targets you" still cannot work in battlegrounds, because the game also hides who an enemy is targeting. The class comes from the battleground scoreboard when the game hides it, an enemy whose class stays unknown is announced as "enemy", and a hidden level no longer stops the alert. These alerts are not shared with your group, since teammates in the same battleground see the enemy too.
- Arathi Basin base alerts: when a base is assaulted, taken or defended you hear the base name and then one word for what happened, said from your side: "Stables attacked", "Gold Mine lost", "Farm retaken" for the enemy, "Stables assaulted", "Gold Mine captured", "Farm defended" for your team. The toast reads the same ("STABLES ATTACKED", with the player below), and so does the default chat line. Each event has its own switch and preview on the Battleground Alerts page, and the team filter applies. Eleven new voices (the five base names and six outcome words) are included; the pause after the base name follows its length, from 0.65 s for Farm to a full second for Stables.
- Flag and base chat lines now go to the chat channels set on the Voice Alerts page (Party and Battleground by default) instead of Say, and they are no longer held back during combat. Each flag and base event has its own text: a return says "Grim returned the flag" instead of "Rogue has the flag!", and a lost base reads "Gold Mine lost". A flag text you changed before is kept as the pickup text.
- Battleground alert voices queue smarter: at most four wait their turn, anything older than five seconds is skipped, and a newer event for the same base replaces the older one.

![Who plays each alert in world PvP, battlegrounds and arenas](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/bg-voices.png)

![How Arathi Basin base alerts sound](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/base-voices.png)

Statistics
- The spell diagram on the Visuals tab is honest about battlegrounds: its battleground circle is dimmed and labelled "hidden by the game", and hovering the label explains that the game hides enemy spells from addons there and does not report the voices it plays, so neither can be counted. The Global tab says the same under its battleground ranking.
- New Classes view on the Visuals tab: switch between Spells and Classes above the diagram. Each crest is a class in the class colour with the number of enemy players you met only in arenas, only in battlegrounds, only in world PvP or in several of them. It works in battlegrounds too, since proximity alerts recognise enemies there by name. Hover a crest for the players, click a class in the legend to hide it. Below, one bar per zone shows the class mix of every enemy player you met there, counted once per player and zone from now on; the crests come from your 100 most seen enemies, which is all the statistics keep by name. The Snapshot panel is a little taller to fit it.

![The Visuals tab: battlegrounds marked hidden by the game, and the new Classes view](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/venn-classes.png)

## 0.3.14

## Dungeon interruptions

Interrupts
- Interrupt alerts now work in dungeons, where the game hides the enemy's name and spell. The alert names your target or focus instead.
- Your party gets "Interrupted target with [Feral Charge]."; the hidden spell is left out because the game does not allow it in sent messages.
- Your own chat window also gets a line with the interrupted spell's icon and link: "Interrupted target's [Flamestrike] with [Feral Charge]." Solo, you get only this line. Shift-click the link to share it in chat yourself.
- One interrupt no longer alerts twice when the enemy is both your target and under your mouse.
- Enemy cast bars with hidden timing no longer stay on screen after an interrupt; the bar closes as soon as the cast is gone.

Chat alerts
- "From enemy to friend" and "Sap on a friend" work again: when a party member is Sapped, Blinded, Polymorphed, Hexed or Feared, your group gets the line. They follow the "on you or a friend" switches.
- "From enemy to you" names the caster instead of starting with a blank: "An enemy cast [Blind] on me!". Both lines say "An enemy" when the caster is unknown.
- Both Sap texts now sit under the Sap switch that actually sends them.
- Turning chat alerts off now also silences custom alert and proximity chat lines, which used to send anyway.
- A backslash typed into a chat message is now removed in every alert, not only the interrupt lines.
- Removed the "Enemy debuff down (from you)" switch, which never did anything.

Statistics
- The overview is now a dashboard: six tiles (alerts this session and all-time, per session or your match record, top enemy, top alert, top place) and four cards (alert mix, top spells, top enemies, where).
- One switch shows the session or all-time, and is remembered. Session spells, enemies and places are now counted too.
- Matches show the last 5, and the full spell, enemy and class lists open on demand with their sort choices.
- No Refresh button: the page redraws itself when the numbers change. "Danger" is now "Threat", a sort choice with an explanation, no longer printed on every row.

Global statistics
- Spells now show from a single player's reports, so the tab fills even when you are the only reporter.
- Reports no longer carry decoy spells, so every listed spell was really seen. Decoys added little privacy, since Global sightings already shares far more under your name, and they showed up as fake entries, including arenas Forever does not have. Copies older than 0.3.14 still send them for a while.
- The empty tab says how many players are reporting.

Voice Alerts
- New Shaman alerts: Windfury Totem, Elemental Mastery, Nature's Swiftness and Rage of the Farseer.
- Windfury Totem calls once when enemies gain its buff, then waits 30 seconds, so a whole group standing at one totem does not repeat it.
- New enemy alerts: Voice of Truth (Paladin, immune to silence and interrupts, hold your kick), Feedback (Priest, stop casting at them), Rapid Fire and Feign Death (Hunter).
- New "On you" alerts: Confounding Flash (Priest), Concussion Blow (Warrior) and Intimidation (Hunter pet).
- All are on by default and sit under their class on the Spell Alerts page.
- Enemy Cannibalize, Last Stand and Earth Shield, and Freezing Trap ranks 1 and 2 on you, now alert. They were listed under the spell that starts them instead of the buff or debuff they leave.

Diminishing Returns
- The categories now come from Forever's own diminishing returns table, so the tracker shows the stage the game really uses.
- Kidney Shot has its own diminishing returns (shared only with Between the Eyes): after a Hammer of Justice it shows as a full stun, no longer as half.
- Cheap Shot and Pounce share the normal stun, so a stun before them now counts. The separate Opener category is gone.
- Banish counts as Incapacitate. Wyvern Sting now uses Forever's spell, so it is tracked.
- New categories: Charm (Mind Control), Proc stun (Impact, Mace stun, Blackout, Improved Concussive Shot) and Proc root (Entrapment, Counterattack, Frostbite, Improved Hamstring, Improved Wing Clip).
- Many more crowd control spells are tracked, among them Sleep, Shackle Undead, Turn Evil, Hex, Chastise and Confounding Flash.
- New voice: "immune" when crowd control lands on your target or focus and the next one of that kind would do nothing. A switch on the Diminishing Returns page turns it off.

Cast Feed
- Hovering an enemy's cast now shows the full spell tooltip (rank, cost, cast time, description) even when the game hides the spell, instead of only its name.

Smoother frames
- Proximity toasts in combat slide with the game's own animation.
- The Trinket Menu waits for its fade without running any code.
- The combo point fill slides at the same speed at any frame rate.
- The Statistics page builds only the lists you open and redraws at most once a second, only when something changed.

Login line
- The login line no longer repeats the addon name and now shows the version: "SoundAlerter 0.3.14 by th3pajay · type /sa for options".
- After an update, the first login says what changed instead, and /sa whatsnew lists the highlights. A new install points to Quick Start.
- "Show the login line" under General turns the everyday line off; update news still shows.

Minimap
- SoundAlerter now appears in the game's AddOns menu by the minimap, with its own speaker icon (also shown in the AddOns list). Clicking it does what your minimap button clicks do, and hovering shows the same tooltip.

Under the hood
- Interrupt matching and every chat alert's text now run through two shared modules, so all alerts follow the same rules and are easier to fix.

Casting bars
- Enemy and friendly casting bars now show the time left, even when the game hides the cast's timing. The game itself counts it down, in your chosen time format, so no hidden value is ever read.

Fixes
- Retargeting a dead enemy you had combo points on no longer replays the full combo point celebration or its sound; the points just show. A living enemy you retarget still celebrates.
- The options window keeps its size and position when you close and reopen it, and after a reload.
- Opening /sa is faster: the options pages are built once instead of on every open.

How it works

![How diminishing returns follow Forever's own table](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/dr-forever.png)

- The categories are generated from the game's own SpellCategories table for the current Forever build (432 spells on 70888) and rebuilt on every patch, so they match what the server applies.

![How the new voice alerts are heard on Forever](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/voice-alerts-forever.png)

- Forever hides the spell on every enemy cast, so the new alerts listen for the buff or debuff the spell leaves, which stays readable in world PvP. Every spell ID was checked against the live game data.

![How interrupts are announced in dungeons](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/dungeon-interrupts.png)

- Your interrupt and the enemy's hidden interruption arrive in the same frame, so they are matched without reading the enemy at all.

## 0.3.01

## Smooth rider

Global statistics
- New Global tab under Statistics: how many SoundAlerter players on your realm and faction saw each spell in arenas, battlegrounds and world PvP over the last 7 days. Scroll, sort by zone, filter by type, hover for details, click to open in Spell Finder.
- Export gives one short line (realm totals, no names). It is also kept in the saved file at logout for a companion program to publish. The addon itself sends nothing anywhere.
- Experimental, not live yet: a realm stats website for these exports is being built.
- Follows the Global sightings switch and its opt-out. Reports carry only spell and zone type, mixed with decoys; a spell shows once enough players saw it.

Global sightings
- Enemy markers on the world map are now their own setting, off by default ("Show enemies on the world map"). The zone and world panels stay on.
- Sightings, statistics, the update notice and party sharing now share one messaging system: one send limit per channel with sightings first, one list of blocked senders, and `/sa global mute` also covers update announcements.
- `/sa global` shows message counts per type.
- Long statistics reports now send in full.

Update notice
- Shows only after two different players have proven the same newer release, so one test copy can never announce an update, and it respects the channel's send limits.

Combo points
- Points ignite with a small spring when gained, drain when lost and spring in a wave at five, with rings on Normal and sparks on High, all on the game's own animation engine.
- New Fade out setting (Style's own, Sweep out or Collapse to centre) and an Empty colour.
- Combo settings are regrouped into Combo points and Combo animation; Lock position stays first.

Key bindings
- SoundAlerter has its own section in the game's Key Bindings list, with Trinket Menu, Windows, Alerts, and Layout and profiles headers. Nothing is bound by default.
- New: select the next or previous trinket set, open options, Spell Finder, Statistics or the setup wizard, snooze, switch proximity, battleground, chat alerts, notices or global sightings, play a test voice, lock bars and switch profile.
- Keys already set on the trinkets keep working and show on the Trinket Menu buttons. Lock bars and switch profile wait for combat to end; press again to cancel.
- The minimap button offers the same actions.

Fixes and polish
- Spell Tracker: Ready! no longer vanishes for a second after every ability in combat.
- Sliders: no orange flash while dragging, a ring shows the held handle, click the value to type an exact number, and the mouse wheel steps.
- The options page follows the window while you drag its edge.
- Energy bar out of Cat Form: shows a dimmed estimate of the energy a shift would give with Furor, instead of a full bar.
- Fixed a Lua error when changing the resource bar scale or lock with rage fade on.
- Removed the circling dot at High texture quality that looked like a second swing timer.
- Smoother Trinket Menu and toast fades.
- Sharper edges on every drawn shape, same look.

How it works

![How the sharper textures are drawn](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/sdf-edges.png)

- Each shape is a formula giving the exact distance to its edge (Inigo Quilez's signed distance fields), sampled 16 times per pixel. Worst edge error fell from 0.37 to 0.03. Done when textures are made, so it costs nothing in play.

![How Global statistics travel from the game to the Global tab](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/global-stats.png)

- Statistics count players, not alerts. Each report adds two weekly decoys picked with SHA-256 from a key that never leaves your computer; the tab subtracts the expected decoys and shows a spell only at three standard deviations above them and with two or more players.
- Players are stored as short SHA-256 fingerprints of their names, not the names.
- The export is a compact checksummed binary line, about 10 characters per spell.

![How the update notice proves a real release](https://raw.githubusercontent.com/th3pajay/soundalerter-forever/main/Media/changelog/update-notice.png)

- Each release reveals one more link of a SHA-256 hash chain: anyone can check it by hashing once, nobody can make the next one. A copy needs that proof from two different players.

## 0.3.00

## Really?.. Venn diagrams?

Highlights
- Global sightings is out of experimental and on by default, with your opt-out under Proximity Alerts. Minimap dots are now a separate choice, off by default.
- The match debrief now shows whether you won or lost, plus your damage and healing, and Statistics has a new Visuals tab.
- New swing timer: a low-profile spark on your resource bar, off by default.
- Say when interrupt is ready learns your real cooldown, and interrupts now cover Forever's spells and every rank.
- Buffs you cast in combat stop their timer when consumed early, and toasts show the enemy's second name.
- New optional weapon swap button on the Trinket Menu that works in combat, and new Fire and Leaves bar textures.
- SoundAlerter can now tell you when a newer version is out.

Update notice
- SoundAlerter now prints one chat line when a newer version is out. Addons cannot reach the internet, so it learns this from other players' copies, and each announcement carries a proof that only a real release can have, so nobody can fake it. The notice never contains a link: update through CurseForge. It starts with this version, so older copies stay quiet. Turn it off under General, Updates; `/sa updates` shows what it knows.

Statistics
- New Visuals tab next to Now, Trends and Rivals: a Venn diagram of your spells by where they were seen. The three circles are Arena, Battlegrounds and World PvP; a spell sits in the region for every zone it has fired in, so the centre holds the spells you meet everywhere.
- Spells are drawn as round icons, bigger for more alerts, with a ring in the colour of the spell type (crowd control, defensive, interrupt, removal, other). The heaviest ones sit nearest the middle of their region; whatever does not fit collapses into a +N bubble you can hover to list.
- The circle labels show how many spells each zone holds. The legend under the diagram shows and hides a spell type.
- Hover an icon for its name, type, ID, total alerts, the split between the three zones and the class that casts it most; the zones it belongs to light up. Click it to look it up in Spell Finder.
- The icons fly in when the tab opens and slide when the filter changes. Both follow the menu animations setting.
- The match debrief now shows the damage and healing you did in each arena and battleground match, with your three biggest damage spells and their share. The numbers come from the game's damage meter and are read after each fight, because the game hides them in combat. Your own damage meter is never reset.
- New `/sa meter` command: shows what the game's damage meter reports for you, to check that match results will work.
- Busiest hours on the Trends tab now has hour labels under the bars.
- The match debrief now says whether you won, lost or drew each arena and battleground match, with your record for the kept matches at the top. Match length now comes from the game when it reports one. Solo Shuffle shows no result.
- New `/sa perf` command: shows how much frame time and memory SoundAlerter uses, from the game's own addon profiler.

Voice Alerts
- Say when interrupt is ready now learns your interrupt's real cooldown per character, so talents and Forever's own values are respected instead of a fixed table. A single odd timing, such as a cooldown reset, does not change it. The fixed value is used until something has been learned.
- Interrupts now cover Forever's spells and every rank: all Earth Shock and Shield Bash ranks, Spell Lock, Feral Charge, Skull Bash, Rebuke and Silence. They count for your own interrupt messages and the ready voice, and an enemy using one on you now plays Lockout.
- The Lockout setting now applies to every interrupt used on you. Before, it only applied to Counterspell and Kick rank 1, and the others always played.
- Enemy Shield Bash (all ranks) and the other Spell Lock rank now play their voice alert.
- The Spell Lock ready voice now waits 30 seconds, not 24, matching the game's data.
- New Say my procs setting under More options, off by default: says the spell when one of your own lights up. The voice comes from the spell's name, so a matching mp3 in your voice folder just works, and `/sa procs` lists which of your procs have a voice.
- New alert for an enemy gaining Reckless Swings. It is off by default because it can fire every 15 seconds; turn it on under Warrior.

Spell tracker
- A buff you cast in combat now stops its timer when it is consumed or removed early, such as Nature's Grasp, and the icon goes back to idle. This works where the game shows aura changes; where it hides them, such as in a duel, the timer still runs its full length.

Resource bars
- New swing timer, off by default: Swing spark under Resource Management. A small spark runs along the top border of the bar your form uses and reaches the end as your next swing lands, with a brief flash you can turn off. Off-hand runs along the bottom border. It shows only while you are swinging and needs a resource bar shown. It covers melee and ranged, and runs on the game's animation engine so it costs almost no script time.
- The rage bar now empties when a druid leaves Bear Form instead of showing leftover rage that slowly drains, and starts from the real value when you shift back. The bar does no work while it is out of form.
- New Fade rage bar when empty setting: the rage bar fades out of view when you have no rage or are out of Bear Form, in Bear and Dire Bear Form as well, while the bars are locked.

Bar textures
- Two new animated bar textures for the resource bars and casting bars: Fire (three layers of flames that rise and flicker while drifting sideways, with a heat glow at High) and Leaves (autumn leaves blown sideways at three depths, with gusts, and larger leaves at High). Both cost about as much as Streaks.

Global sightings
- No longer experimental: Global sightings is now on by default, also in Quick Start. It shares the enemies you see and your rough map square with other SoundAlerter users of your faction on your realm, and shows theirs on your world map. To opt out, turn it off under Proximity Alerts, Global sightings. If you already use SoundAlerter, one chat message tells you this at your next login.
- Minimap dots are now a separate choice and off by default, so if you had them, turn on Show on the minimap to get them back. The world map overlay and panels stay on.
- Its settings now have their own Global sightings section on the Proximity Alerts page, apart from Party sharing. They are separate features with separate switches.
- It now waits 15 seconds after login or a loading screen before joining its channel, so your General and Trade channel numbers are left alone. If every channel is refused it retries every 5 minutes instead of every 10 seconds.
- On a busy channel, watcher counts can no longer crowd out enemy sightings.
- The world map card has a new look: a coloured verdict pill, three tiles (enemies with a trend, nearest, watching), a class bar with the three biggest classes, and compact rows with a level chip.
- Zoomed out to a continent or the world, the card now stays and shows the world: enemies with a trend, zones reporting, watchers, the class mix and the busiest zones. Hover a zone row to enlarge its ring on the map.
- Fixed the card jumping open and shut when the pointer sat on the lower part of the slim strip.
- The strip opens when you hover it, keeps its place for a moment after you leave, and stays open when you click its title. Opening and closing ease over 0.12 seconds with the menu animations setting.
- Zone panel and World panel settings under Global sightings: Strip, Always open or Off.
- Hover the Enemies tile to see how many enemies can stealth and how many are higher level than you.
- The card shows all rows by default; click the +N more or show less row to switch.
- Ages read now, <1m, 2m. The card no longer polls the pointer and only rewrites text that changed.

Proximity toasts
- Toasts now show the enemy's second name after the first, smaller and behind a thin divider. When both do not fit, the second name is cut first and hidden if too little room is left. Alerts shared by party members still show one name.
- Long names no longer run under the enemy's latest spell on the Intel card, and the Threat card gives the name row more room.
- On the Threat card, the enemy's latest spell moved down beside the aura icons, so a long threat reason no longer runs under it. A title too long for its line now ends in dots instead of wrapping into the row below.
- Showing a toast does less work: the buff and debuff scan stops once it has 3 icons.

Trinket Menu
- New optional weapon button, off by default, for swapping between damage and healing weapons mid-fight. Unlike the other swaps it works at once, also in combat. It changes the main hand and the off-hand, and has its own keybind under Key Bindings > AddOns > SoundAlerter.
- To set it up, turn on Weapon swap button in the new Weapons group. Wear your DPS weapons and shift-click the button, then wear your healing weapons and shift-click it again. The options page has Save buttons for each pair too. Pairs can only change out of combat.
- The button shows your worn weapon, a coloured border and label (amber DPS, green HEAL) and a corner badge with what a click equips. A red mark warns when the next weapon is not in your bags. Hover it out of combat to equip weapons from your bags, right-click to use the main-hand effect.

## 0.2.94

## Looks and glances

Trinket menu
- Ready glow: when a trinket comes off a cooldown longer than 30 seconds, a soft spark runs twice round its border. The 30 second lock after equipping a trinket never triggers it, and it stays off while the bar is faded or collapsed. On by default, switch under Look. The animation runs in the game client, with no addon code running per frame.
- Icons sit behind a thin black inset and dim while their trinket is on cooldown.
- Cooldown numbers turn gold under 10 seconds and red under 3.
- A dark backplate sits behind the bar.
- Button edges brighten on hover.
- The set button shows a split line between its two trinkets, and the set and gear labels sit on a dark pill. Keybind text is a softer grey.
- An empty trinket slot gets a grey edge and a dimmed icon.
- The bag flyout points at the trinket it belongs to.
- Collapsed to a diamond: opening the bar unfolds the buttons out of the diamond one after another, and the diamond spins back in when the bar closes. Both take 0.15 seconds and also work in combat.
- When a trinket comes ready while the bar is collapsed, one soft ring ripples out of the diamond instead.

Spell tracker
- Target nameplate: spells tracked on your target can sit in a row above its nameplate, with the same countdown, sweep, borders and effects as on screen. The one ending soonest is drawn larger in front. When the game shows its own aura icons on the plate, the row sits on top of them instead of over them. Off by default; turn it on under Target nameplate, and choose per spell under Selected spell (target spells go to the plate by default, your own spells always stay on screen).
- Options: icon size, spacing, distance from the plate, follow the plate's scale, show idle icons, most icons at once, and what to do when there is no plate (use the screen spot or hide).
- Works in combat. Only the addon's own icons are moved; the nameplate itself is never changed, and icons on a plate cannot be dragged.
- The nameplate settings travel in the Display block of a tracker export, and each spell's choice travels with the spell.

Diminishing returns (new, experimental)
- One row of icons for the target and one for the focus, one icon per crowd control category: stun, opener stun, incapacitate, fear and disorient, silence, root, horror, cyclone and banish. Each category can be switched off.
- Each icon shows the last spell that landed, with the category letters in the corner. The border shows how long the next one in that category lasts: green half, yellow a quarter, red immune.
- While the crowd control is up the icon counts it down; when it ends the icon dims and counts down the 18 second reset, then goes away.
- Crowd control from anyone counts, but only what lands on your target or focus can be seen. Effects in a duel are hidden by the game and skipped.
- Each row can be dragged anywhere: untick Lock position, drag, lock again. There is a button to put both rows back.
- Options: track target, track focus, icon size, spacing, countdown numbers, category tag, lock position, and a test button.
- Off by default; turn it on under Displays, Diminishing Returns. Only the addon's own icons are drawn.

Fixes
- Options: every page that has a lock now calls it "Lock position" and puts it first in General, with "Reset position" right under it. Casting Bars, Resource Bars and Spell Tracker used "Lock bars" or "Lock icons", and Resource Bars and Spell Tracker had no reset. New profiles start locked on those three pages too; your saved choice is kept. Casting Bars keeps "Apply pyramid layout" as its reset.
- Diminishing Returns: fixed a Lua error on some units. When the game hides what changed on a unit's auras, the tracker now re-reads that unit's auras instead of reading the hidden fields.
- Speed: when the game hides what changed on a unit's auras, the alert engine and the Diminishing Returns tracker now re-read that unit once per frame instead of once per event. Bursts of aura changes cost one pass. The speed meter also stops rebuilding its text when the number has not changed.
- Find Spell: inserting a spell into chat now finds the chat box you opened with Enter. Before, it could miss it and print the text in your own chat instead.
- Spell tracker: locking the icons now hides idle icons that have "Show when inactive" turned off. Before, they stayed faded on screen until another setting was changed.
- Spell tracker: the live preview lines no longer overlap when a line is long.

## 0.2.93

Voice alerts
- Templar's Bulwark: protection paladins can now have it purged or dispelled, so you hear it when an enemy gains it.
- Death Mark: you hear it when a subtlety rogue marks you, so you can decurse it or use a defensive before the stored damage lands 6 seconds later.
- Chain Lightning: a new cast alert now that it is a 2.5 second cast. Every rank is covered.
- Wild Growth now has a 3 second cast and plays the Big heals alert, so it follows your existing Big heals switch.
- Turn Undead is now called Turn Undead / Turn Evil, because the Turn Evil talent lets it hit demons, warlocks in Metamorphosis included. All three ranks are covered now, not only the highest. Your on or off choice is kept.
- Skysight now plays for the speed buff the spell actually leaves on the enemy, not only for the cast.

Spell tracker
- New "Add Death Mark on you" action under Add a spell. It adds a red debuff icon that counts down the 6 seconds and follows every rank of Death Mark. The action is hidden once Death Mark is tracked.

Resource bars
- Poised marker: a gold edge and a Poised tag on the energy bar while Poised is up, so you can see that your next energy ability costs less. It is on by default for rogues from level 18 and druids from level 32, and can be turned off under Energy bar. Other classes never see the option or run its code.

Proximity alerts
- When an enemy hunter places a trap or traps you, their toast's spell line reads "Traps down 30s", because all hunter traps now share one 30 second cooldown. It follows the latest spell line switch.

Statistics
- Each recorded match now notes the game build it was played on, and the export shows it. Matches recorded before this version show "unknown build". This keeps matches from before and after Blizzard's tuning passes apart.

## 0.2.92

Breaking changes
- The Combat timer is removed. Its page under Displays, its lock on the minimap button, its chip on the profile cards and the `/sa ctprobe` command are gone, and its saved settings are cleared from every profile once, on the first login with this version.

Profiles
- New Spell Tracker blocks section on the Profiles page, between New profile and More options. Your tracked spells are grouped into blocks by class, plus a Display block (timer, border, cooldown and ready text, animation quality) and a Layout block (icon sizes and positions), shown as one bar of clickable segments.
- Export: pick blocks from the profile chosen above and copy the text. Nothing else from the profile goes along.
- Import: paste a blocks text and it lists what would change in your active profile, spell by spell: new spells, changed spells and display settings, each with Take or Keep mine (Add or Skip for new ones) plus Take all and Keep all. Merge applies your choices; Replace picked blocks swaps whole classes and asks for a second click. Layout on its own only moves spells you already track.
- Imported texts are checked entry by entry; invalid spells or values are skipped and counted, at most 60 spells are read, and the tracker never grows past its 20 icons. A full profile export pasted here, or a blocks text pasted into Import text, is refused with a pointer to the right place.

Statistics
- New "Last 20 matches" card on the Statistics page. Each arena or battleground match is recorded from entering the instance until you leave it: how long it lasted, the alerts it fired, how many enemies set one off, your top three alerted spells and your time in crowd control. A match in progress shows at the top as Live.
- Time in CC counts stuns, fears, incapacitates and silences, not roots, disarms or school lockouts. Overlapping effects are counted once, and breaking free early stops the clock. When the game hides an effect's duration it is still counted, and the time is marked with a + as a lower bound.
- A `/reload` inside a match keeps the match going. Short visits with no alerts are not kept, and a match left open for hours, for example after a disconnect, ends at its last alert.
- Recent matches are added to the export text. Reset all-time also clears them, and switching profile closes the running match into the profile it started in.
- The match card follows the Statistics switch: with tracking off, nothing is recorded.

Voice Alerts
- Loss of control voice now plays on this client. It stayed silent before because the game names the affected unit before the effect, so the effect was never found. Only control effects on you are spoken; effects on your target, focus or other players are ignored, and the same rule applies to the match card's CC time.

Custom alerts
- The "Source of the spell" and "Spell destination" pickers on the custom alert page list their choices again (Any, Friendly, Hostile player and so on). Since 0.2.81 both lists were empty.

## 0.2.91

## Broom and sweeps

Global sightings
- The zone panel is now a slim strip on the right edge of the map: a verdict-coloured edge, the enemy count, the change against the 5 minutes before and a vertical class bar. It slides open into the full list while the mouse is over it and collapses when you move away, so it no longer covers the map. Click the open panel's title to switch between 3 and 8 rows; your choice is still saved.
- Continent and world view: the zone badges are replaced by one small ring per zone. Its 12 segments are split by class share, the enemy count sits in the middle, a red mark shows when higher-level enemies are present, and rings with 5 or more enemies pulse (Normal and High detail). Rings that would overlap merge into one with the combined class mix, and hovering it lists the zones inside.
- The zone panel reads the sightings once per refresh instead of twice.

Quick Start
- Quick Start is now a six-step setup wizard in place of the long checklist: Style (the Arena, Battleground and Everything presets, zones and who triggers alerts), What to hear (the seven alert types with master volume and a test sound), On-screen helpers (Casting Bars, Spell Tracker, Cast Feed, Resource Bar), Awareness (proximity toasts, battleground flag alerts, stealth alert, global sightings), Party sharing and a summary. A progress bar shows where you are; Back and Next move between steps, and every switch applies at once.
- On a new install the wizard opens by itself in its own window a few seconds after login. Skip setup, the close button or Escape ends it for good, and existing installs are never asked. Run it again any time from the Quick Start page, which is the same wizard filled with your current settings, or with `/sa setup`.
- Party sharing, global sightings and the Spell Tracker step only appear where they apply: sharing needs a client that supports it, and the tracker needs tracked spells. Proximity toasts turn on for the zones you picked.

Cast Feed
- Icons have rounded frames with a soft glow in the status colour, a clock sweep while the cast is in progress and a small badge once it ends: a check for a cast, a cross for an interrupt and a waiting mark for a cancelled one.
- Casts by your target, focus, party and nearby enemies carry a class-coloured dot, and the same spell cast again within 3 seconds stacks into one icon with a count such as x2.
- A faint baseline runs under the icons while a row has casts, and the time between casts reads short, such as 1.4s.
- Icons fade in, and fade out over the last stretch of the row instead of vanishing. A new Animation quality setting scales this: Low turns every icon animation off, Normal adds the fade-in, the sweep and the end fade, and High adds a settle on arrival, a pulse on success and a shake on interrupt. Baseline and Class marker have their own switches.

Trinket Menu
- New experimental Trinket Menu page under Displays, off by default. Your two trinkets sit on a small bar with rounded, softly glowing frames, a cooldown sweep and the seconds left in the corner. Click a trinket to use it, or bind keys under Key Bindings > AddOns > SoundAlerter.
- Hover a trinket to open the trinkets in your bags and click one to equip it into that slot. Right-click a trinket to swap top and bottom.
- A third button in its own colour holds three saved trinket sets: click to equip the selected set, right-click or scroll to pick another, Shift-click to save the pair you are wearing.
- Swaps and set changes made in combat wait and glow orange until combat ends, then run by themselves. Moving the bar and layout changes also wait for the end of combat, so the menu never touches protected frames in combat.
- A new gear set button, off by default, switches between two equipment sets you made in the character panel, for example damage and healing gear. Pick a main and an alternate set on the page, then click to swap to the one you are not wearing, or right-click for a list of all your sets. It has its own key binding.
- Gear swaps made in combat wait and glow orange like trinket swaps and equip in one go once combat ends. Click again in combat to cancel. The newest request wins, so a trinket swap replaces a waiting gear set and the other way round.
- Vertical or horizontal, bottom trinket first, icon size and spacing, fade when idle, and collapse into a small diamond that opens the bar on hover, also in combat.

Fixes
- Enemy toasts no longer raise a Lua error when the enemy's buffs are hidden by the game, for example in a duel. The buff icons still show; only the time left is left out.
- The arena drinking alert now finds the drink buff on this client. Its lookup also no longer errors when buff names are hidden.
- Changing the nameplate range setting in combat now waits until combat ends instead of being blocked by the game.
- Clicking an enemy toast that was shown during combat now just closes it, instead of trying a target change the game blocks.
- Enemy and flag toasts now show up after a reload during combat. Before, they stayed missing until the fight ended.
- Flag toast target macros now strip line breaks from names, like enemy toasts already did.
- Stealth keep watch now waits 4 seconds between repeat alerts for the same enemy (was 5), so a rogue who restealths quickly with Camouflage is still called. If you picked a different time on the Proximity Alerts page, it is kept.

## 0.2.90

## Hammers and nails - brace for live

Global sightings
- Shared sightings now also show on the minimap: a class-coloured dot for each enemy reported around you, fading with age and dimmer while only one player has reported it. Enemies just beyond the minimap's edge sit on the rim as smaller, fainter dots, so you can see which way they are. The dots turn with a rotating minimap, and hovering one shows the same details as on the world map. New "Show on the minimap" switch under Global sightings, on by default. World map detail sets how many dots: 15, 30 or 60.
- A confirmation now belongs to a place. If one player moves an enemy more than two map squares from where it was confirmed, or onto another map, it shows dimmed again until a second player or you see it there. Moving it a little at a time does not get around this.
- A report that gives a known enemy a different class or name is refused and counts against the sender. Your own sighting can still correct it.
- `/sa global mute <name>` is now saved and applies to all your characters, up to 200 (oldest dropped first). `/sa global` lists who you muted.
- When the list of automatically ignored senders is full, the oldest entry now makes room instead of new offenders getting through.
- When the game slows down addon messages, sightings wait a few seconds instead of counting it as a failure. After repeated real send failures they pause, say so once in chat, and try again every minute instead of staying off until you reload.

Party sharing
- After repeated send failures, sharing now pauses, says so once in chat, and tries again every minute instead of staying off until you reload. Messages the game slowed down no longer count as failures.
- An enemy a group member reports now plays a soft two-note tone instead of the class voice and "detected", so you can tell a teammate's sighting from your own. The toast still says who spotted them. The play button next to "Hear alerts from your group" plays the new tone.
- A watched player reported by a group member now only alerts when that name is on your own watchlist. Before, a teammate's watchlist could set off your watchlist sound.

Voice alerts
- The Spell Alerts list is now a compact grid of spell tiles: tick a tile to switch all its alerts, or click its number badge to open the single events with their sounds and play buttons. Hover a tile for the game's spell tooltip. A row of filters on top (All, Gained, Faded, Cast, On you and so on) shows only the spells with that event, and then a click, All on and All off work on that event alone. A tile with only some events on shows a green edge.
- "Interrupts on you" in the Other list now only covers you being interrupted. The "friend countered" voice, for Counterspell landing on a friend, was mixed into it under the same switch; it is now the On friend event on Mage > Counterspell, with its own switch. If you had switched it off, both start off.
- Eight new spells, each checked against the Forever spell database. When an enemy gains Divine Favor, Cheat Death or Fade, and Thorns or Aspect of the Wild (these two are off by default, enemies keep them up all the time); when Vampiric Embrace, Riposte's disarm or Garrote lands on you.

Casting bars
- New padlock on the bar while a cast cannot be interrupted, including enemy casts on your target and focus. The game itself decides whether the lock shows for enemies, since addons cannot read that flag, and it follows a cast that gains or loses its shield midway. On by default; "Show a lock on casts you cannot interrupt" under Casting Bars turns it off.

Chat alerts
- In a battleground, chat alerts are no longer posted twice when both Party and Battleground are ticked. Battleground chat already reaches your party, so Party and Raid are skipped there.

## 0.2.89

## Soundalerter Goes Global

Global sightings (Experimental, off by default, but hey World PVP here we come)
- New switch on Proximity Alerts, next to Party sharing, on a dark blue row to mark it as experimental. When it is on, the enemy players you see in the open world (nameplates, target, focus and your group's targets) are shared with every SoundAlerter user of your faction on your realm, and theirs are collected for you. It shares your rough location as a map square, never your exact position, and only outside instances, battlegrounds, arenas and cities.
- The world map shows them. Zoomed into a zone: one small dot per enemy at the map square where they were seen, in class colour, full strength for 2 minutes and fading out until they disappear at 10 minutes, plus a small zone panel. The panel leads with a verdict (Quiet, Active or Hot), the enemy count for the last 5 minutes with the change against the 5 minutes before, and one line of facts: the nearest enemy's distance and direction when you are in that zone, how many can stealth, how many are 3 or more levels above you, and how many SoundAlerter users are watching. Below are the class mix and the enemies, with enemies in the same or touching map squares shown as one group (hover for the members), levels coloured against yours, a skull for unknown, a heading arrow when they moved, "seen by" when two or more players reported them, and times like 45 s or 1 m 20 s. Click the panel title to switch between compact (3 rows) and expanded (8 rows, with distance and direction per row); your choice is saved. Dots on the map also get a small arrow showing which way the enemy was moving. Names in any alphabet now display correctly. Continent or world view: one badge per zone with its enemy count; busy zones glow. Hover a dot or badge for details. No sounds or toasts. `/sa global` reports the channel, messages and tracked enemies.
- Works with OpenMap's seamless map: the overlay switches to dots when you zoom in far enough to see zone detail and back to badges when you zoom out, dots show in every zone in view, and the panel follows the zone in the middle of the view.
- New World map detail setting (Low, Normal, High). Low redraws every 3 s, shows at most 50 enemies, fades in steps and hides markers while you zoom or pan; Normal redraws every second with up to 150; High shows all of them, pulses fresh sightings and adds detail to tooltips and badges. The overlay does no work while the map is closed, and while it is open it only redraws when a sighting is new, moved, comes back after fading, or the view changes, with a slow refresh for fading; unchanged markers are left alone.
- Protected against griefers: the hidden channel changes name every day (agreed by every client from the server date, with backup names if joining fails or someone takes it over), each player counts once in "seen by" however they word their messages, a sighting from a single other player shows dimmer and does not make a zone Hot until someone else or you see it too, and players who keep sending broken messages or flooding are ignored for the session. `/sa global mute <name>` and `unmute <name>` do it by hand, and `/sa global` lists who is ignored and why.
- Built to cost almost nothing: switched off it does no work at all; switched on it sends at most one message every 2 seconds on average, handles at most 8 incoming messages a second, keeps at most 500 enemies and forgets them after 10 minutes. The channel is hidden from your chat windows.

Footsteps
- Trail dots on the world map now draw above OpenMap's map art instead of underneath it.

Party sharing
- Your own shared alerts are now recognized when they come back to you. Characters here have a second name, and the sender shows as both names with a space, which was not matched before.

Statistics
- The Export box on the Statistics page no longer spills over the Reset buttons below it. It keeps its size, scrolls with the mouse wheel when the export is longer than the box and shows a scrollbar; select all and copy still copies the whole export.

Proximity Alerts
- The World PvP switch now applies in the open world. This client reports no PvP type for outdoor zones, so every zone was treated as a sanctuary and only the Sanctuary switch mattered. Outdoor zones now count as World PvP; cities and inns (while resting) and real sanctuaries still use the Sanctuary switch. If you only had Sanctuary on to get alerts outdoors, turn World PvP on.
