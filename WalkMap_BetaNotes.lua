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
    round = 4,
    items = {
        {"Places > Other > Trade supplies",
         "Vendors of thread, cloth, dyes and other profession goods, on the map and minimap like other places."},
        {"Where an item comes from",
         "Point at an item objective: the tooltip says Dropped by a mob, Found in an object (a chest, a crate) or Sold by a vendor. Vendors that sell quest items now show on the map too."},
        {"Still to test from beta 3",
         "WalkMap + quest log hides the game's quest arrow by itself; continent maps show only turn-ins; Follow waits while the pointer is on the map."},
        {"Found a problem?",
         "Send a Debug report (Settings, bottom left). Its Taint check line tells us if WalkMap left anything in the game's code."},
    },
}
