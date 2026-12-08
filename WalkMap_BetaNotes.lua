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
    version = "1.14.30",
    round = 1,
    items = {
        {"Replay your day in dungeons",
         "Run a dungeon, then play the day back. The dot stops at the entrance with the dungeon's name and time, and one float shows the XP, money and kills from inside. Die in there and run back? The ghost run is drawn, and it says Back in."},
        {"Found a problem?",
         "Send a Debug report (/walkmap debug) and the BugSack error if you have it. A short video helps for anything that looks wrong on the map."},
    },
}
