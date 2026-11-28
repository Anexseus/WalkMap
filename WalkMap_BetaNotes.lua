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
    round = 2,
    items = {
        {"Hide the game's quest arrow",
         "Settings > Minimap > Hide the game's quest arrow: the game's gold arrow at the minimap edge (to the quest it picked) and its blue areas there go away. Turning it off brings them back."},
        {"Quest areas name their quest",
         "Point at a blue quest area on the large map, with the mouse or the crosshair: a tooltip names its quests. On a marker inside an area, the marker's own tooltip shows instead."},
        {"Icons from neighbouring zones",
         "Quest icons now also show where a zone's map covers its neighbour, like Alterac's mountain lions on the Hillsbrad map. Quests with many spawns spread their icons over the whole area."},
        {"Smaller things",
         "A zone clicked on a zoomed-in continent opens zoomed out. WalkMap's pin icon sits in the map's top-left corner. Friends' names no longer end in \"-\". Flight times, Places and other addons' markers from beta 1 are still to test."},
    },
}
