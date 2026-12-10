# WalkMap changelog

## 1.14.32

New
- Controller: the window LT or RT moves to shows LT or RT under its bottom
  edge, like the game's own windows - drawn in each of WalkMap's looks
  (classic uses the game's own).

Changed
- Replay your day: the controller hint no longer says LT/RT (the new icons
  show it).

Fixed
- The controller's arrow went under WalkMap's Zones menu: WalkMap's menus
  and Settings now sit on the game's menu layer, under the arrow.
- Replay your day: a flight's long names ran over two lines in Latest.
  Flights show the towns (Stormwind > Booty Bay), and Latest lines never
  wrap.

## 1.14.31

New
- Replay your day: rares, rare elites and bosses you kill are noted by
  name. They are Moments, the dot stops at them with the name, and Latest
  lists them.
- Replay your day: a quest you hand in floats up where you handed it in,
  with its name, XP and money.
- Replay your day: blue and better items you get, zones you come to,
  places you discover, your hearthstone and flights (Booty Bay > Grom'gol)
  float up. Epics and discoveries are Moments.
- Replay your day: records over your saved days (most XP, longest, most
  kills) in the day list, and "Record" at the final result.
- Replay your day, Day card: the day's big numbers on a card, made for a
  screenshot (no names on it).
- Replay your day: zoomed in, the map follows the dot while it plays. It
  never zooms by itself.
- Replay your day: who killed you ("Died to ..."), and how long the ghost
  run took when you are alive again.
- Replay your day: kills are noted by name. The list shows your top
  enemies, and over the dot it says what you are hunting.
- Replay your day: Moments show how long each level took. The Day card
  adds XP from kills and from quests, XP per kill, kills without dying,
  your fastest level and the enemy you killed most.
- Replay your day, fishing: every catch is noted, floats up with the
  game's bobber sound and is counted. The list, the day list and the Day
  card show how many fish and which you caught most; over the dot it
  says Fishing.
- Replay your day: herbalism, mining and skinning - what you gather floats
  up with the game's own herb, pick and skinning sounds and is counted in
  the list, the day list and on the Day card.
- Replay your day: the game's own sounds for the auction house, repairs
  (repairs are noted as their own), a new spell, a discovery and an epic.
- Replay your day: the hearthstone says where it took you, and new
  spells, tamed pets, professions (every 25 points) and new reputation
  standings float up.

Changed
- Square game-terrain minimap: other addons' minimap buttons (BugSack and
  others) sit on the square's edge instead of the old circle, over
  WalkMap's metal frame.
- Replay your day with a controller: it starts on Play.

## 1.14.30

New
- Replay your day in dungeons, raids and battlegrounds: the game gives no
  place in there, so WalkMap notes going in and out with the name at the
  entrance. Played back, the dot stops there with the name and the time
  spent, one float shows the XP, money and kills from inside, and the bar
  shows the visit in purple. Die inside and run back: the ghost run is
  drawn and it says Back in. A /reload inside no longer loses what happens
  in there.
- Replay your day, Moments: a list of the day's level ups, deaths,
  dungeons and big sums; pick one to jump to just before it.
- Replay your day: XP and gold per hour played, for the day so far and
  the last hour.
- Replay your day: quests you hand in are listed by name under Latest,
  with their money.
- Replay your day: the day list is a week overview (time played, XP,
  money, kills, deaths) with your best day marked.
- Replay your day, Icons off: WalkMap's icons step aside while the day
  plays, for a clean map. Remembered.
- Day summary at login: one line in the chat about your last day played
  (Settings > Map, on by default). /walkmap day shows today's.

Changed
- Replay your day: no more gryphon or wyvern cries on flights, just wind
  and wing beats.
- Replay your day: the day is a drop-down button at the bottom left (next
  to Play, easy to reach with the D-pad); the < and > buttons are gone.
- Replay your day, Icons off: icons fade out instead of blinking.

## 1.14.29

New
- Replay your day (Zones > Replay your day): WalkMap notes where you go,
  the monsters you kill, where you die, the money you get or spend
  (vendors, auction house, mail, trainers, flights, loot, quests), your XP
  and time played, and plays it back on the map. The route is drawn as
  you went, coloured by how you travelled (on foot, mounted, swimming,
  flight path, boat, ghost, in combat), with an arrow where a hearthstone
  or portal carried you off. The dot stops for a moment at a level up, a
  death or a big sum, and hovering the route shows the time, how you
  travelled, your level and your money then. The map follows
  you into the next zone, a red dot marks each kill, a skull each death,
  and the money floats up where it happened with the coin sound. You hear
  it too: the game's own footsteps, hooves, splashes, waves and ghost
  sound, wind with wing beats and gryphon or wyvern calls on flights, a
  sword's swing for each elite you kill, a toll when you die and the
  game's fanfares at a level up or a quest (Sound button on the player,
  or Settings > Map > Sounds in Replay your day). A list next to the map
  counts time played, XP, gold, kills and deaths as it plays and ends with
  the final result. The timeline counts time played: a logout or a long
  AFK is a thin mark. With a controller LB/RB jump 5 minutes back or
  forward. Pick a day from the list; 7 days are kept per character, and
  any day you keep stays. Settings > Map > Replay your day turns it off.
- Flight times: WalkMap times your own flights again. Your own time comes
  first, then ForeverDB.net's, then one shared by guild, group or friends.
  Times for routes ForeverDB.net lacks (some Tanaris routes, for example)
  are shared with your guild, group and online friends.
- Window places per screen: the map's place and width, the tracker and the
  Settings window are kept for each screen size, so a PC, a handheld and a
  TV that share WalkMap's saved files each keep their own setup.

Changed
- Hidden quests follow Questie 12.18.0.

## 1.14.28

Fixed
- With a controller: "WalkMap has been blocked from an action only
  available to the Blizzard UI", after which target changes, B and the
  action buttons stopped working until /reload. Two causes, found with the
  game's taint log: closing a WalkMap window with B did the closing inside
  the game's own B handling (now on the next frame, and the game is told
  first), and WalkMap listened to the game's quest log micro button being
  enabled (no longer). The main one came with 1.14.27: the new CPU check
  replaced two methods on WalkMap's windows that the game's controller code
  calls itself. The CPU check now leaves the windows alone.
- Debug report: notes when WalkMap closes the game's map for its own, and
  keeps more recent events.

## 1.14.27

Fixed
- Much less CPU: WalkMap's markers on the game's minimap were placed again
  every frame, even standing still. Now only when you move, the zoom changes
  or the data does (at most 20 times a second while moving).
- After logging in or /reload with the map open, the sticks could stay
  with the map until map control was entered and left once.

New
- /walkmap cpu: measures for 15 seconds what in WalkMap uses the CPU and
  lists the busiest parts in chat (for bug reports).

## 1.14.26

New
- Places > Other > Boats, zeppelins and portals: every boat, zeppelin,
  airship, the Deeprun Tram and the Darnassus portal, with how long the
  ride takes. Click one (A in map control) to open the map where it lands.
- Places > Other > Dungeon entrances: every dungeon and raid entrance,
  Forever's new dungeons included. Click one to open the dungeon's map.
  Entrances still missing are learned when you walk in, and shared.
- Zone arrows (Settings > Map > Learn zone crossings, on by default): where
  you walk, ride or swim (not fly) into the next zone, an arrow on the zone
  map; hover it for the name, click it to open that zone. Drag to move it,
  mouse wheel (LB/RB in map control) to turn it, Shift-click (X) to hide it.
  Shared with guild and group; sharing and taking in theirs can each be
  turned off.
- Flight times for every route, as ForeverDB.net players measured them
  (a flight path's speed is fixed). WalkMap no longer times or shares your
  own.
- Zone level ranges as Forever has them (for example Riverglades 38-42).
- Settings > Hidden markers: how many of each kind you hid, and a click
  shows that kind again (or everything at once).
- With the game's gamepad interface: while you control your character, a
  round focus icon (the game's own in Classic) at the bottom of the map.
- EasyDungeon counts as a dungeon map addon.
- Boats, zeppelins, portals, dungeon entrances, zone levels and flight
  times: Data from ForeverDB.net (https://foreverdb.net), GPL-3.0.

Changed
- Map control (X): the left stick moves the crosshair and the map, faster
  the further you push it, and the right stick zooms around the crosshair.
  The D-pad and LB/RB still work. With a marker selected (Y), A opens where
  a zone arrow, dock or entrance leads and X hides the marker.
- Right-click on a marker now does what it does on the map (a level up, or
  a waypoint on zone maps); Shift-click hides a marker.
- The coordinates sit a little higher in the footer.

Fixed
- Quest areas no longer jump to the wrong place for a moment when you zoom.

## 1.14.25

New
- Flight times are shared with guild and group members who use WalkMap,
  like learned places; your own times always win, and shared ones are
  marked in the flight map's tooltip.
- Quest NPCs QuestieDB has no real place for (none, or the quest giver's
  spot as a stand-in) are learned when you talk to them and shared, so
  the turn-in marker points to them.

Fixed
- Wheeler's Fleeing Steeds and similar: no turn-in marker at the quest
  giver when the one to hand in to stands elsewhere; the tracker says whom
  to hand in to ("Ready to turn in: Lost Horse").

## 1.14.24

New
- Flight times: the flight master's map shows how long each flight takes,
  and a bar shows the time left while you fly. Learned from your own
  flights and shared by all your characters (Settings > Map).
- Places > Herbs and Places > Mining: all nodes, or by skill range and
  single herbs or ores. More ore types are recognised.
- Places > Other > Spirit Healers: graveyards on the map.
- WalkMap learns NPCs that QuestieDB does not have yet (Forever's new
  zones): open a vendor, trainer, innkeeper, bank, auction house, stable
  or flight master once, and it joins Places for all your characters. As
  soon as QuestieDB has the NPC, WalkMap uses QuestieDB's and forgets its own.
- NPCs QuestieDB lists with no faction (many of Forever's new ones, like
  the Riverglades innkeeper) now show in Places and as quest givers, for
  both factions.
- Places WalkMap learns are shared with guild and group members who use
  WalkMap, and theirs with you (Settings > Map > Share places you learn,
  on by default). Slow on purpose: one place every 30 seconds at most.
- Places > Flight masters also shows flight paths the game knows but
  QuestieDB does not have yet, like the new one in the Riverglades.
- Places > Vendors: all vendors at once, or by kind - general goods, food
  and drink, weapons, armor, trade supplies, reagents, bags, poisons,
  repair and other vendors. Weapon, trade supply and repair vendors moved
  here from Other.
- Places > Other > Mailboxes, from QuestieDB, plus mailboxes you use where
  QuestieDB has none.
- Other addons' markers (TomTom and others using HereBeDragons) show on
  WalkMap's map with their own tooltip; Questie's are left out
  (Settings > Map).
- Hide the game's quest arrow (Settings > Minimap): turns off the game's
  own quest objectives on the minimap, the arrow to the quest it picked and
  its blue areas there. On by itself while WalkMap replaces both the map
  and the quest log (the game's focus can't be chosen then), until you
  choose yourself.
- WalkMap has an icon: a map pin with a play button (WalkMap, like
  Walkman). It sits in the map window's top-left corner, in the colours of
  the chosen look.
- Debug report: a taint check lists any of the game's own values last
  written by WalkMap, the usual cause of "WalkMap has been blocked".
- Pointing at a blue quest area on the large map (mouse or crosshair)
  names the quests it belongs to. Markers inside an area come first.

Changed
- An item objective's tooltip says where the item comes from: dropped by
  a mob, found in an object (a chest, a crate) or sold by a vendor.
- Quest icons from a neighbouring zone show on this zone's map where its
  map shows that zone too (Alterac's mountain lions on Hillsbrad's map),
  and objectives with many spawns keep icons spread over the whole area.
- The Pad focus check box is no longer in the map's title by default.
  Pad focus is set by Settings > Controller & help > How you play, or the
  key binding "Toggle WalkMap Pad focus"; Buttons > Pad focus shows the
  check box again, now right of WalkMap's icon.
- Follow, paused by moving the map, no longer snaps back to you while the
  pointer is still on the map; it comes back 15 s after you leave it.
- Continent and world maps show only where to hand quests in; quest
  locations and quest areas stay on the zone maps.
- A zone opened by clicking it on a zoomed-in world or continent map opens
  zoomed out.
- With Find Herbs or Find Minerals on, WalkMap's nodes of that kind leave
  the minimap and stay on the large map.
- In combat, the hint on the footer bar starts right of the buttons that
  still work.
- Hidden-quest list updated from Questie 12.16.0.

Fixed
- Friends and guild names no longer end in "-" in the invite list and
  tooltips when the game gives no realm name.

## 1.14.23

Changed
- "Use recommended settings" is gone. A character new to WalkMap starts
  with the authors' setup instead (game-terrain minimap, tracker for all
  zones with the game's tracker hidden, right-click goes a map level up,
  focus waypoint, bag sorting and more). Existing characters keep their
  settings.
- The setup guide asks about fading the map while moving and telling the
  group about finished objectives (both on by default).

## 1.14.22

New
- Setup guide for new players instead of the long welcome page: how you
  play, how quests show (with pictures of QuestieDB icons, the game's quest
  areas, or both), a few more choices, and the look last (it reloads).
  Recommended settings are applied first, so they never override a choice
  made in the guide. /walkmap setup and Settings > Profiles > Setup guide
  open it again.

Changed
- In combat with the gamepad interface, a dark bar covers the map's footer
  with the combat hint, instead of the hint running over the buttons.
- The footer's Buttons button grows to fit longer translations.
- Reload now (reload window) runs the game's /reload, so a reload is
  never blocked as an addon action.
- Settings are tidier: Quest giver level is one row on Quests on the map
  (Automatic, 1-10 ... 51-60) instead of a page of its own. Look is now
  called Appearance, Profiles comes after Controller & help, and
  Controllers is now Tested controllers, last after Community.
- The settings window can be moved by dragging its top; it opens there
  again (for the account). Right-click the top to put it back in the middle.
- Debug report button at the bottom left of the settings window.
  /walkmap debug opens the report window, also in combat and above the
  settings window (/walkmap debug chat still writes it in chat).

## 1.14.21

Fixed
- Settings > Community (and What's new): the Discord link box covered the
  text next to it and was filled gold. It now sits under the description,
  in the settings' own font, and a click still selects the link for Ctrl+C.

## 1.14.20

New
- German and French: WalkMap's windows, settings, menus, tooltips and chat
  messages follow the game's language. Settings > Appearance > Language picks
  another one (Auto, English, Deutsch, Français). Changing it redraws the
  open map and its buttons at once. German texts revised after a review.
- Low-level quests (Settings > Quests on the map, and on What's new): Off,
  Quest chains or All. Quest chains shows gray quests at quest givers when
  their chain goes on to your level; the tooltip says how far
  ("chain to level 32"). Chains come from QuestieDB and quest prerequisites.
- Community page in Settings and on What's new: WalkMap's Discord for bug
  reports and suggestions, with the invite in a box that selects itself
  for Ctrl+C.
- Betas show "What are we testing" instead of What's new: once per
  version, and again when a beta brings something new to test. A call for
  bug reports, now pointing to the Discord too. /walkmap testing shows it
  again. Full releases never show it.

Fixed
- Button hints (and Pad focus) turned off by hand came back on after a
  restart: when the game switched its interface at login, "How you play"
  followed it and set them again. Now your own choice stays; choosing
  "How you play" yourself still sets them.
- French: "Largeur" values agree (Normale, Étroite).

## 1.14.19

New
- Dungeon maps in the zone menu, a section of its own: every dungeon map
  WalkMap has (the classic dungeons and the painted maps of Forever's new
  dungeons) can be opened from anywhere. A dungeon with more floors lists
  them at the top of the menu.
- Level ranges for Forever's new zones: Zephras Isle 1-12, Riverglades
  35-45, Shen'dralas 35-45, Mount Hyjal 55-60.

- What's new page (shown once): dungeon maps, Game map in dungeons for
  dungeon map addons, and WalkMap's wheel in combat (from 1.14.18).

Changed
- WalkMap's copy of Questie's quest blacklist (used without Questie) is
  updated to Questie 12.12.0.

## 1.14.18

New
- WalkMap's wheel in combat (Settings > Controller & help, on by
  default): in a fight, the button for the game's wheel opens WalkMap's
  copy of the wheel's main page - the same entries in the same places, in
  the game's own art - and its Quest & Maps opens and closes WalkMap,
  which the game's wheel cannot do in combat. Point with the right stick
  and let go, or point and press A; B closes it. Chat and Game Menu are
  greyed out there (only the game's own wheel can open those; Escape still
  opens the game menu). Out of combat the game's
  wheel opens as always.
- Game map in dungeons (Settings > Controller & help) is always shown
  now: Auto (with DungeonJournal or Forever Dungeon Scout), Always (for
  any other dungeon map addon) or Off. Also used by the combat wheel.

## 1.14.17

New
- Settings > Controllers: recommended controllers and how to set them up
  in Steam Input (Steam Controller back buttons and touchpad radial menu,
  8BitDo Pro 3 in D-input mode, the Xbox Series Share button). Other
  controllers are most likely fine too; these are the ones we tested.

Fixed
- The wheel's Quest & Maps in combat (when it opens WalkMap): the game
  does not let addons open or close the map from the wheel in a fight, so
  it only opened the game's map. Now its map entry is greyed out during
  combat, and choosing it says in chat how to open and close WalkMap in
  combat: a key bound to WalkMap, or a macro with /click
  WalkMapKeyboardToggle (and, when it is off, to turn on Close map when
  combat starts). After the fight it works as before.
- Settings with a controller: scrolling down a long page (such as Map)
  no longer gets stuck before the bottom when the next settings are
  taller.

## 1.14.16

Hotfix for 1.14.15.

New
- Forever's new dungeons get maps too: The Hall of Thanes, Ruins of
  Lordaeron, Excavation Site: Wetlands and City of Dalaran (two floors)
  show the painted maps by Santiago Reyes, used with his permission. His
  credit and support link are on the map while one is shown. Support his
  maps: https://www.patreon.com/c/SantiagoReyesMaps
- Dungeon map from other addons (Settings, shown when DungeonJournal or
  Forever Dungeon Scout is installed; on): inside a dungeon the map key
  and the wheel's Quest & Maps open the game's map, so you see their
  dungeon map with its bosses. Your WalkMap key still opens WalkMap, and
  outside dungeons nothing changes.

## 1.14.15

Hotfix for 1.14.14.

Fixed
- Dungeons WalkMap has no map of (Forever's newer ones, such as
  Excavation Site: Wetlands) no longer show a black map: the map stays on
  the zone you came from, and the status line names the dungeon.

## 1.14.14

Changed
- New players get "Close map when combat starts" on. Everyone who had
  WalkMap before keeps their setting.

Fixed
- In combat, the wheel's Quest & Maps with WalkMap open closes WalkMap.
  Before, the game's own map opened behind it. The game does not let
  addons close its map in combat, so it shows; B closes it.

New
- Dungeon maps: inside the classic dungeons (Ragefire Chasm to
  Stratholme, 19 in all) the map shows the dungeon instead of the zone
  outside. Floors are picked in the zone menu. The game has no maps of
  these dungeons, so WalkMap ships Blizzard's own (see
  THIRD_PARTY_NOTICES). There is no arrow inside: the game gives no
  position there.

Changed
- Inside a dungeon or raid the map's status line says where you are
  ("In The Deadmines - no position inside") instead of "Position
  unavailable.", and the Debug report shows the instance and the game's
  map for it.

## 1.14.13

Hotfix for 1.14.12.

Changed
- Same layer / Other layer is no longer shown. From game build 71037
  (20 Nov 2026) every creature carries its own number where the layer
  used to be, so addons can no longer tell layers apart (LayerSwap and
  TitanLayer dropped it too). WalkMap now shows no layer rather than a
  wrong one. Dots, zones, invites and group progress are not affected.

## 1.14.12

Hotfix for 1.14.11.

New
- Quest givers with only PvP quests get an orange "!" (on the map and
  both minimaps), and their tooltip marks those quests (PvP), as dungeon
  and raid givers have a red one.

Fixed
- Quest objective tooltips name the mob that drops an item, and its
  level, also when QuestieDB has no drop rate for it ("Dropped by
  Slark", "Level 15-16"). Before, both were left out then.

## 1.14.11

Hotfix for 1.14.10.

Changed
- What's new shows once for players who have not seen it since friends
  and guild came to the map (1.14.8), with the switches for friends,
  guild, sharing where you are and group progress on the page.

Fixed
- Quest log: button labels (Show on map, Full text, the zone filter ...)
  and long zone headers shrink to stay inside on setups that draw the
  font larger, like a handheld at 720p.
- Select keeps the map released: talking to an NPC (or any game window
  opening and closing) no longer selects the map again. Only Select does.
- Quest log: zone headings are light parchment on a faint band, so they
  stand apart from quest titles; "(collapsed in game)" is gone (the
  game's own quest log does not matter to WalkMap's).
- Quest log: "Show on map" is now "On map", so it fits its button on
  every screen.
- Quest tracker: an objective line next to the XP leaves room for the XP
  as wide as it is drawn, so they no longer overlap with larger fonts.

## 1.14.10

Hotfix for 1.14.9.

Fixed
- Settings, the welcome page and What's new: rows take the height their
  text needs, so text no longer runs into the next row on setups that
  draw the font larger. Fewer rows then fit, and the page scrolls.

Changed
- What's new shows once for 1.14.10, with the switches for seeing
  friends and guild on the map, sharing where you are, and group
  progress right on the page.

## 1.14.9

New
- Group progress: in a party, the tracker shows under each quest you
  share how far the others are with it ("Anna  3/8, 0/1", or "ready").
  Needs WalkMap for them too. Settings, Quest tracker, Group progress
  turns it off (then nothing is sent or shown).
- Invite from the friends button: click it (A with the controller) for a
  list of the friends and guild members in the zone you are looking at,
  and pick one to invite them to your group. People already in your group
  are left out.
- Friends and guild members who share where they are now also show on
  the minimap (WalkMap's own and the game's), as a dot in their class
  colour with the same tooltip as on the large map. Settings, Minimap,
  Friends and guild turns it off.
- The friends button can be hidden from the footer's Buttons menu
  (Friends and guild), per character like the other buttons.
- Same layer or not: with Share where you are on, WalkMap learns your layer
  from any creature you target, mouse over or see a nameplate of (read the
  same way as LayerETA does, so it matches the layer LayerSwap hosts use),
  and sends it along. A friend's or guild member's dot (and the friends button
  list) then says "Same layer" or "Other layer" - only when both of you
  are known, in the same zone. OpenMap users and unknown layers show
  nothing about layers. The Debug report shows your own layer.

Changed
- Settings, the welcome page and What's new show a scroll bar with arrows
  on pages that have more rows than fit, so it is clear they scroll. Mouse
  wheel, the arrows or a click on the bar scroll; with a controller Up on
  the first row or Down on the last row scrolls, as before.
  The bar matches the window look: the game's own knob and arrows in
  Classic, and gold, brass or bronze in Stone, Wood and Leather.
  The "x more below (scroll)" line is gone: the bar says it.

Fixed
- No dot for yourself: your own shared place coming back from the guild
  was shown as someone else when the name came back with a second name
  or a sibling realm's name.
- The friends button's list now includes those who share where they are
  in the zone (they have a dot), not only those the game's lists place
  there.

## 1.14.8

New
- Friends and guild on the map: online friends (and Battle.net friends in
  this game, of your faction) and guild members by zone. A new button left
  of the quest log button shows who is in the zone you are looking at
  (mouse over it, or move to it with the controller); on the continent and
  world maps each zone with people gets a badge. Someone who is both a
  friend and in your guild shows once, as Friend. Settings > Map > Friends
  on the map and Guild on the map (on by default).
- Share where you are (off by default): your guild and your friends who use
  WalkMap or OpenMap see a class-coloured dot where you stand, and you see
  theirs. It uses OpenMap's messages, so WalkMap and OpenMap players see
  each other. Never shared from dungeons, raids or battlegrounds.
- Unexplored areas: the parts of a zone you have not explored yet show
  dimmed in red on the large map, so you can see where to go to reveal
  them. Settings > Map > Unexplored areas (off by default). The map data
  comes from OpenMap (MIT).
- Places > Rare mobs: rare mobs and rare elites from QuestieDB, with their
  level. Off unless chosen.
- What's new shows once for this update, where friends, guild, sharing and
  unexplored areas can be turned on right away. The welcome page for new
  players offers friends, guild and sharing too.

Map control (X with a controller)
- The crosshair shows the tooltip of whatever it is over, as the mouse
  does: quest markers, givers, places, rare mobs, friends, the waypoint.
- A on a quest or objective marker focuses that quest, as a click does
  (again to step through its quests or turn focus off).
- A on your waypoint's star clears it. A anywhere else still sets (or
  moves) the waypoint.
- Y steps only through the markers around the crosshair, nearest first
  (up to 12). Move the crosshair to browse another spot.

Fixed
- Select keeps the map released: taking the map back with Select no longer
  leaves the game's red "No interface frame to focus!" message.
- In a group, the controller no longer jumps to the game's group window
  (the raid/party manager on the left) while the map is open - not with
  Select, and not when the group changes. Close the map to use the group
  window. (During combat the game decides.)
- In a group, after the map was released with Select, closed and reopened,
  Select takes the map again. Before, with the group window folded in, the
  game used that Select to open the group window instead.
- Should the group window get the controller anyway, it opens in front of
  the map instead of behind it.

## 1.14.7

New
- Quest tracker in Edit Mode. Open the game's Edit Mode and the tracker
  gets a blue outline: drag it to move it, drag its corner to set width
  and height. The tracker then lists the quests that fit and counts the
  rest at the bottom ("+3 more quests"). Right-click the outline to go
  back to automatic height.
- The game's gamepad and mouse and keyboard interfaces each keep their own
  tracker place and size, so it can reach the bottom of the screen in one
  and stop above the action bars in the other. Both start from where the
  tracker was before.
- Focus waypoint: while a quest is focused, a purple diamond on the
  minimap shows where to go - its nearest unfinished objective, or where
  to turn it in once it is ready. It is separate from your own waypoint
  (the star), stays on the minimap's edge when out of range, and is gone
  when you stop focusing. Settings > Minimap > Focus waypoint (on by
  default).
- WalkMap follows the game's interface. Switch between the mouse and
  keyboard and the gamepad interface, and after the game reloads, the map
  and How you play match the new one (Both with the gamepad UI, Mouse and
  keyboard without it; Controller stays Controller). Should the game not
  reload by itself, WalkMap offers a Reload button.
- What's new shows again for this update, with a Try it button for
  Select keeps the map released (for controller players) and where to
  report bugs: the comments on WalkMap's CurseForge page.

Changed
- With the game's mouse and keyboard interface (its gamepad UI off), the
  map is no longer locked in combat. You can open, close, move and resize
  it and use the footer and Settings during a fight. Settings that touch
  the game's minimap, key bindings or its own quest tracker still wait
  until combat ends. With the gamepad UI on, nothing changes.
- The quest tracker no longer runs past the bottom of the screen, also
  without a set height.
- A width dragged in Edit Mode shows as Custom under Settings > Quest
  tracker > Width; cycling the row goes back to narrow, normal and wide.
- Hide game quest tracker: if the game shows its own tracker during a
  fight, it now stays invisible until WalkMap can hide it after combat
  (as Questie 12.10 does).
- Share in the quest log waits until combat is over, since the game
  blocks sharing during a fight.
- Works with Questie 12.10 and QuestieDB 1.1.2, whose new Forever data
  also makes WalkMap's quest XP more accurate.

## 1.14.6

New
- Settings > Controller & help > Select keeps the map released (off by
  default). Leave the map with Select and it stays released, also when you
  close and open it again, so you keep control of your character. Press
  Select to take the map back; from then on it takes focus on open again.
  Also offered on the welcome page when you play with a controller.

## 1.14.5

Fixed
- With the Stone, Wood or Leather look, the round game minimap could get
  a square frame around it after login, until a minimap setting was
  changed. The frame now only shows around the square game-terrain
  minimap.

## 1.14.4

New
- How you play: mouse and keyboard, controller, or both. On the welcome
  page and under Settings > Controller & help.
  - Mouse and keyboard: Pad focus and button hints off.
  - Controller: Pad focus and button hints on, and the close X in the
    map's corner is hidden.
  - Both: Pad focus and button hints on, and the close X stays.
  It replaces the welcome page's "Controller focus when the map opens".
- Long settings pages scroll, with the mouse wheel or, on the controller,
  Up/Down at the first or last row.
- New players start in the Leather and bronze look. If you have used
  WalkMap before, your look does not change.

Changed
- The settings window is tidier: nine categories instead of eleven (Quests
  on the map, Giver level, Map, Minimap, Look, Quest tracker, Profiles,
  Controller & help, Bags & vendors). Your settings are kept.
- Related settings now share one row you click through:
  - Quest areas: all quests / focused quest / off.
  - Quest icons: all quests / focused quest / off.
  - Fade while moving: off / 20% / 35% / 50% / 70% visible.
  - WalkMap minimap: off / zone artwork / game terrain.
  - Window look: Classic / Stone and gold / Wood and parchment / Leather
    and bronze.
  - Map key and wheel open: game map / WalkMap / WalkMap + quest log.
  - Auto-sell junk: off / on / on, quietly.
- Restore hidden markers restores hidden quest givers too.
- The minimap marker settings show only for the minimap you use, and Keep
  player arrow visible only while the map fades.
- Use recommended settings (welcome page) and the Look page have a real
  button, styled like the game's other buttons.
- Use recommended settings matches the authors' current setup: it also
  turns on Right-click goes a map level up, uses the game-terrain minimap
  with normal marker sizes and automatic giver level, and follows How you
  play. Quests, givers and markers you hid yourself are not touched.

Fixed
- After abandoning a quest with the controller, B on the quest's buttons
  did not go back to the quest list. It now does.

## 1.14.3

- Changed: a quest you untrack (Untrack in the quest log, or right-click in
  the tracker) is also hidden on the map and the minimaps: no quest marker,
  area, objective icons or turn-in "?". Track brings it back. The focused
  quest is always shown.

## 1.14.2

- New: account settings, under Settings > Profiles.
  - Save as account settings stores all of this character's WalkMap
    settings for your account.
  - Load account settings uses them on another character (click twice; the
    interface reloads).
  - New characters use account settings: a character's first login with
    WalkMap starts from them.
  - Quest focus, waypoint, hidden markers and quests removed from the
    tracker stay with each character.
- Fixed (workaround for a game bug): with a controller, taking an item from
  the mailbox or buying a quest item could raise a Lua error in the game's
  own code (SoftCursor.lua:174 "attempt to perform arithmetic on local
  'inX'") and leave the controller without UI control until /reload.
  WalkMap now keeps the game's quest log from reacting to quest log updates
  while the game's map is closed. It works as normal when the map is open.

## 1.14.1

- Fixed: Untrack in WalkMap's quest log did nothing for WalkMap's quest
  tracker. It now removes the quest from the tracker, and Track brings it
  back.
- New: right-click a quest in the tracker to remove it from the tracker.
- The focused quest is always listed, and a removed quest is forgotten when
  it leaves the quest log.

## 1.14

- New: click a quest's marker on the map - its "?" or one of its objective
  icons - to focus that quest. Click the marker again to show all quests.
  A marker shared by several quests steps through them.
- New: middle-click the map or a marker to set a waypoint there. Alt-click
  now also works on a marker. Right-click and Alt-click on the map work as
  before.
- Changed: when you close the map and open it again, it shows the zone you
  are in instead of the last map you looked at.
- New setting, Map & minimap > Right-click goes a map level up: right-click
  a zone map to open the continent instead of setting a waypoint. Off by
  default.

## 1.13.4

- New: link quests in chat. With the chat line open, Shift-click a quest in
  WalkMap's quest log or in the quest tracker to put it in at the cursor.
  The quest log also has a Link button, so it works with a controller. If
  the chat line is closed, WalkMap keeps the quest for 30 seconds and puts
  it in when you open the chat line.
- Fixed: a block from the game while WalkMap replaced the game's map or
  quest log could switch WalkMap's controller navigation to the fallback
  mode for the rest of the session. It now keeps the native mode.

## 1.13.3

- Fixed: the minimap tooltips from 1.13.2 did not appear. They now use
  WalkMap's own tooltip window instead of the game's shared one, which the
  game closes by itself over the minimap.

## 1.13.2

- New: tooltips on the minimap. Move the mouse over one of WalkMap's
  markers on the minimap to see what it is: a quest giver and the quests
  offered, a trainer or vendor, an objective and its quest, or a quest
  that is ready to turn in. Works on all three minimap views.

## 1.13.1

- Changed: a quest giver that only offers dungeon or raid quests now has
  its red "!" on the minimap too, not just on the large map.

## 1.13

- New (controller): in the quest log, D-pad Left and Right on a quest turn
  the page and keep the same row, looping from the last page to the first
  and back. With more than one page, Right no longer moves to the action
  buttons; A does that.
- New (controller): in map control the crosshair can reach the whole map
  at any zoom. Where the map cannot scroll (zoomed all the way out, or at
  an edge), the D-pad moves the crosshair instead. Zone names, A to open a
  zone, waypoints and Y's nearest marker all follow the crosshair.
- Changed (controller): in map control the D-pad no longer jumps a step at
  a time. A tap nudges the crosshair a tiny bit, for picking exact
  coordinates; holding a direction moves it smoothly, slowly at first and
  then faster.
- Under the hood: removed code that was no longer used.

## 1.12.2

- Fixed: a quest that is ready to turn in could be missing its "?" on the
  minimap (game minimap view) while the large map showed it. WalkMap left
  it to the game for quests the game tracks, and the game usually draws
  none. The "?" is now always drawn; in the few places where the game
  draws its own, you may see two.
- New: the quest tracker can show 10 or 15 quests (Settings > Quest tracker >
  Quests shown: 5, 8, 10, 12, 15 or 20).
- Fixed: quests that QuestieDB has no objective locations for (quests new
  to Forever, such as Brewer's Trade) showed nothing on the map for where
  to go. The game's own quest marker is now shown for such a quest, also
  when Quest icons are off.
- Fixed: such a quest could show a marker where it is handed in, as if
  that were its goal. That stand-in is now only used for quests without
  any objectives (deliveries, the sleeping bag chain).

## 1.12.1

- Fixed: in the quest log with controller focus on, clicking a quest with
  the mouse and then moving the mouse down selected whichever quest the
  mouse passed last, so the action buttons applied to the wrong quest.
  Hovering now only previews; the clicked quest stays selected.

## 1.12

- New: objects that start quests now get a "!" on the map and minimap,
  like NPC quest givers: wanted posters, notes, crates and the Burned-Out
  Remains that begin the sleeping bag quest chain. The same level, class,
  race and prerequisite rules apply as for NPCs.
- New: turn-in places from QuestieDB. A quest that is ready to hand in but
  that the game puts no "?" on (quests handed in at an object, such as the
  steps of the sleeping bag chain) now gets its "?" on the map and minimap
  where QuestieDB says it is handed in; the tooltip names the place.
- New: quests with nothing to kill, collect or reach (deliveries, the
  sleeping bag chain) now count as quests of the zone where they are handed
  in: the tracker lists them there and Show on map opens that zone.
- Hidden-quest list updated from Questie 12.9.0: 8 more quests are hidden
  (six that only exist in Season of Discovery, and the two "A Sealed
  Crate" quests on maps).

## 1.11

- New: click into the map. On the world map, click a continent to open it;
  on a continent, click a zone. What a click opens is outlined on the map,
  and the name under the mouse shows it with the zone's level range, e.g.
  "Duskwood (18-30)", coloured for your level. Dragging to pan still pans.
  With controller focus on the map, the outline and name follow the mouse
  for a few seconds after it moves.
- New: one map level back up. A button with a gold arrow and the name of
  the map above ("Eastern Kingdoms"), in the map's top-left corner, opens
  the continent from a zone and the world from a continent; right-click on
  a continent or the world map does the same. The button can be hidden
  under Buttons. On zone maps right-click still sets a waypoint; on a
  continent use Alt-click for a waypoint.
- Controller: in map control, A on the world or a continent opens the
  continent or zone under the crosshair, which outlines it and shows its
  name and levels; on zone maps A still sets a waypoint. To go back up,
  zoom all the way out and press LB once more.
- Fixed: the quest tracker could list quests from a neighbouring zone as
  quests for this zone (for example Duskwood quests while in Westfall).
  The game's map counts everything inside the map's rectangle, and
  Westfall's map reaches into western Duskwood. Quests filed under another
  zone in the quest log now stay with that zone, unless WalkMap's quest data
  places their objectives only here. The same applies to the "quests on
  this map" list in the Quests menu.
- New: nearby quests in the tracker. Those neighbouring-zone quests that
  reach into the map you are on get their own "Nearby: Duskwood" group
  with distance. Settings > Quest tracker > Quest tracker now cycles
  Off / This zone / This zone + nearby / All zones; "This zone" users are
  moved to "This zone + nearby" once.
- Fixed: the debug report named an old version; it now shows the installed
  one.
- Under the hood: WalkMap.lua is split up (map levels, fade, commands and
  the Buttons menu are their own files), tests that run outside the game
  live in tests/, and tools/Release/check.py checks a release before it is
  packed.

## 1.10

- Fixed: after the map changed layer (around NPC or game windows), Settings
  and WalkMap's menus could end up below the map's frame.
- Game windows opened while the map is up (talents, spellbook, character,
  collections and other game panels) now appear on top of the map. Opening
  the map again brings it back in front.
- Fixed: with Stone, Wood or Leather, the frames around the minimap and the
  quest tracker showed on top of game windows such as Talents.

## 1.09

- New: window looks. Settings > Appearance offers Classic (the game's window art
  and red buttons, as before), Stone and gold, Wood and parchment, and
  Leather and bronze. "Apply now" reloads the interface to use the choice.
  The looks cover the map window, its buttons, menus and close buttons, the
  quest log, Settings, the zone tracker (material backing, a title band and a
  metal frame, all following the tracker's Background setting; Settings >
  Look > Frame around the quest tracker turns the frame and band off) and the frames of both WalkMap minimaps; the map and
  its icons are unchanged.
- With one of the new looks, the button under the controller or mouse gets a
  gold glow.
- Moving the map: drag the zone title (a click still opens the zone picker)
  or, with one of the new looks, the metal border around the map.
- New "Buttons" menu in the map footer, next to Settings: tick off the map
  buttons you do not need (Pad focus, zone title, DB, close button, Places,
  Clear view, WalkMap mini, Follow, quest log book, Quests, M+/M- and
  the coordinates) for a cleaner map. "Show all" and "Hide all" at the end.
  Settings and the Buttons menu itself always stay. Remembered per character.
  With the controller, the map starts on the first button that is shown.
- The footer's Player button is gone: Follow now does its job. While Follow
  is paused or another zone is shown, Follow brings the map back to you (its
  label then reads "Paused"); turning Follow on also returns to your zone.
  Quests moved to Player's place on the right, and the coordinates are
  centred again.
- The welcome page asks for a window look.
- New Settings page "Look"; the artwork is WalkMap's own (Skins/, drawn by
  tools/Skins/gen_skins.py).

## 1.08

- Fixed: a turn-in could show as two "?" on the game's minimap (one from the
  game, one from WalkMap, in slightly different colours). For quests in the
  game's own tracking list, the game already draws the "?", so WalkMap no
  longer adds its own there. Other turn-ins keep WalkMap's "?".
- "Hide game quest tracker" now also stops the game from adding new quests to
  its own tracking list (the game's "autoQuestWatch" setting). Your earlier
  setting comes back when you turn the option off.
- Fixed: pressing A on a quest in the quest log sometimes did not move to
  the buttons below (Focus, Track, Show on map...). It happened on the one
  row where the hidden mouse pointer was resting.
- The minimaps also show only one "?" when the game lists the same quest twice
  at almost the same spot.

## 1.07

- Quest XP: the zone tracker, the quest log list and quest giver tooltips
  show how much experience each quest gives at your level ("460 XP"), using
  QuestieDB's quest XP data and Questie's level scaling. Hidden at max level;
  temporary XP buffs are not counted. Settings > Quest tracker > Quest XP
  turns it off.
- Settings is a little taller, so a page can hold eight settings.
- The What's new page now lists only the changes in the latest update, and
  shows once more for this one.
- Hidden-quest list updated from Questie 12.7.0: 25 more quests are hidden
  (5 quests that are not in the game, a promotion quest only available in
  Asia, "An Unfortunate End", and 18 Season of Discovery "Duskwood Mission"
  quests). 2518 quests in total; none were removed.

## 1.06

- Fixed: after visiting a mailbox, WalkMap stayed in the "NPC window open"
  layer for the rest of the session, so the controller's action bars, target
  buttons and D-pad labels covered the map and quest log. While you really
  talk to an NPC, the map now also stays above those buttons.

## 1.05

- Controller button hints: while the controller has focus on WalkMap, a
  line at the top of the map says what A, B, X and Y do right now (map,
  quest log or menus). Map control keeps its own line. Turn it off under
  Settings > Controller & help > Button hints.
- What's new: after an update, the first time you open the map shows a short
  page with the highlights (once per version, never in combat). New players
  get the welcome page instead. /walkmap news shows it again.
- "Use WalkMap instead of game map" (map key, quest log key and the gamepad
  wheel's Quest & Maps open WalkMap) is now on by default for new installs.
  If you already have WalkMap, your current choice is kept.
- Fixed: while you talk to an NPC, the map and quest log no longer end up
  behind the controller's action bars, target buttons and D-pad labels.
- The QuestieDB status row moved out of Settings > Controller & help to make
  room; hover the DB badge on the map or type /walkmap db.

## 1.04

- Quest givers: the tooltip shows each offered quest's level, coloured
  against your level, and marks dungeon and raid quests. A giver whose
  quests are all dungeon or raid quests has a red "!". Quest tags the game
  has not loaded yet are requested and filled in a moment later.
- Tooltips no longer say "Possible quests (QuestieDB)" or "Possible herb/ore
  location": QuestieDB is accurate enough that the hedge only added noise.
- Fixed: settings changes and hidden markers now reach the minimaps right
  away (an older duplicate function made them wait for the next 2-5 second
  refresh).

## 1.03

- Zone tracker: distance to each quest in your zone ("230 yd", updated every
  second) and nearest quests first; tags such as Elite, Group 3 or Dungeon
  after the title.
- Quest colours in the tracker, quest log and Quests menu use the game's
  own difficulty level for each quest.
- Quest log tags (Elite, Group 3, Dungeon...) come from the game's quest tag
  and suggested group size.
- Places: flight masters whose flight path you have not discovered yet are
  greyed out with a red tint, and their tooltip says so.
- New: Settings > Map & minimap > Waypoint to turn-ins (off by default). When
  a quest becomes ready to turn in, the waypoint is set where the game says
  to hand it in.
- Clean-up: one shared place for quest facts (WalkMap_QuestInfo.lua); removed
  a call to a function Forever does not have; debug report has a new
  "Quest info" line.

## 1.02

- Welcome page: "Use recommended settings" now looks like a button - a
  framed gold row with an "Apply >" badge, which turns green and reads
  "Applied" while the recommended settings are in use. Its description is
  shorter so it no longer runs into the row below.
- Hidden-quest list updated from Questie 12.6.5: 8 more quests are hidden
  (6 quests Questie now treats as removed, 2 legacy-reward quests hidden on
  the map). 2493 quests in total.
- Quest log: "Show on map" now works for more quests. When QuestieDB has no
  objective locations (talk-to and delivery quests), it uses the game's own
  map for the quest, the game's next waypoint (often the turn-in), or the
  zone the quest is filed under in the quest log.
- Quest log: "Show on map" also makes that quest's markers pulse with a gold
  ring on the large map (QuestieDB icons and the game's quest and turn-in
  markers) until you close the quest log or choose another quest.

## 1.01

- Waypoints anywhere: right-click any empty spot on the map (Alt-click still
  works). In map control (X), A sets a waypoint at the crosshair when no
  marker is selected; Player/Center in the footer still centres the map.
  Right-clicking a marker still hides it.
- Escape closes an open WalkMap menu, then Settings, then the map. It is
  only taken while the map is open and never during combat.
- NPC windows (gossip, quests, vendors, trainers, flight masters, bank, mail,
  auction house, tabard, stable, trade) now appear above the map.
- Welcome page: "Use recommended settings" applies the authors' setup
  (WalkMap replaces the game map, quest log and tracker, with the gamepad
  wheel opening the map only; controller focus; quest icons; Follow;
  fading at 35% with the arrow kept; square game-terrain minimap with
  markers on the game minimap; group messages for finished objectives).
  It shows "On" while in use and leaves places, giver level, sizes and
  positions alone.
- The welcome page now asks separately about game quest areas, the player
  marker halo and auto-selling grey items.
- Debug report: new "Window layer" line.

## 1.0 — first public release

WalkMap's first release, after a long series of private test builds (their
detailed notes are in docs/CHANGELOG-test-builds.md).

- Zone map with zone, continent, world and dungeon browsing, zoom, pan,
  Follow, Clear view and saved size and position.
- QuestieDB quest icons with progress, monster levels, drop rates, elite and
  rare marks, patrol routes and next quest in the chain; quest givers filtered
  for faction, class, race, level, professions and quest history, plus
  Questie's list of hidden quests.
- Places: trainers, vendors, inns, flight masters, banks, auction houses,
  stable masters, herbs and ore.
- Quest focus, WalkMap's own quest log, and a zone quest tracker that can
  replace Forever's tracker.
- Waypoints, corpse marker, party members and an optional message to your
  group when you finish objectives.
- WalkMap minimap (zone artwork or square game terrain) and markers on the
  game's own minimap.
- Controller support through Forever's native navigation, direct map
  control (X), marker browsing (Y) and the gamepad wheel's Quest & Maps.
- Combat: the map, zone picker, Places, Clear view, Follow and quest log work
  with the mouse; your WalkMap key opens and closes it; optional close when
  combat starts.
- Welcome page with the most important settings on first login.
- Bag sorting and optional grey-item auto-sell (from SortPants).
- New in 1.0 compared with the last test build: /walkmap guide and
  /walkmap welcome commands, a rewritten README, and a refreshed in-game
  guide.
- License: GPL-3.0-or-later.
