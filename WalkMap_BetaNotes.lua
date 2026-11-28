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
    round = 3,
    items = {
        {"Game's quest arrow with WalkMap + quest log",
         "With Settings > Controller & help > Map key and wheel open on WalkMap + quest log, the game's gold arrow and its blue areas on the minimap are hidden by themselves. Choose Hide the game's quest arrow yourself and your choice stays."},
        {"Continent and world maps",
         "Only where to hand quests in shows there now; quest locations and blue areas stay on the zone maps."},
        {"Follow stays put while you look",
         "Drag the map around with Follow on: it no longer jumps back to you while the pointer is on the map, only 15 s after you leave it."},
        {"Smaller things",
         "The Pad focus check box is gone from the title (Buttons > Pad focus brings it back). WalkMap has an icon in the addon list. The Debug report has a Taint check line - send it after any \"blocked\" error."},
    },
}
