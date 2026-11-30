-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- What testers should look at in a beta. A beta build (its zip carries
-- "## X-Build: 1.14.20-beta4" in WalkMap.toc, written by the release
-- workflow) shows the page "What are we testing" once per version (any beta of it), the first
-- time the map is opened, instead of What's new. Full releases never show it.
--
-- Update for every beta: version = the version in WalkMap.toc, items = what
-- to try ({title, what to do and look for}). The release workflow refuses a
-- beta whose notes are for another version.
-- round: raise it (2, 3, ...) when a beta adds something new to test, so
-- the page shows again to testers who already saw it for this version.
WalkMapBetaNotes = {
    version = "1.14.26",
    round = 1,
    items = {
        {"A test: is this worth it?",
         "The game has no data for paths between zones, boat docks or many dungeon entrances, and QuestieDB lacks them for Forever. The only way to get them is for WalkMap to learn them as you play and share them with your guild and group. Tell us if it is useful."},
        {"Zone crossings",
         "Walk (not fly) into the next zone: an arrow appears on the map where the path is. Hover it for the name, click it to open that zone. Drag it to move it, right-click hides it."},
        {"Boats, zeppelins and dungeon entrances",
         "Turn on Places > Other > Boats and zeppelins and Dungeon entrances. Take a boat or zeppelin, or walk into a dungeon, and the spot is learned."},
        {"Found a problem?",
         "Send a Debug report (Settings, bottom left). The Learned NPCs line shows boats and entrances learned and the last loading screen."},
    },
}
