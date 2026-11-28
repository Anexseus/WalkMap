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
    version = "1.14.24",
    items = {
        {"Flight times",
         "Fly somewhere. The bar at the top counts up the first time; after landing, the flight master's map shows that route's time when you point at it, and the bar counts down next time. Try a /reload mid-flight too."},
        {"Places: Herbs, Mining and Spirit Healers",
         "Places > Herbs / Mining: all nodes, or pick a skill range and single herbs or ores. Places > Other > Spirit Healers shows graveyards. With Find Herbs or Find Minerals on, those nodes leave the minimap but stay on the large map."},
        {"Other addons' markers",
         "With TomTom (or another addon that marks the world map), its markers should show on WalkMap's map with their own tooltip. No Questie icons should appear twice. Settings > Map > Other addons' markers turns it off."},
        {"Hide the game's quest arrow",
         "Settings > Minimap > Hide the game's quest arrow: the game's gold arrow at the minimap edge (to the quest it picked) and its blue areas there go away. Does WalkMap's large map still show its quest areas? Turning it off should bring the game's own back."},
    },
}
