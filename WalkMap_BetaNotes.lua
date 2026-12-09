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
    round = 2,
    items = {
        {"Replay your day in dungeons",
         "Run a dungeon, then play the day back: the dot stops at the entrance with the name and time, and one float shows what happened inside. Die and run back? It says Back in."},
        {"Replay your day, beta 2",
         "Try Moments (jump to level ups, deaths, dungeons), Icons off for a clean map, XP and gold per hour, quest names under Latest and the week in the day list. At login you get a line about your last day (/walkmap day)."},
        {"Found a problem?",
         "Send a Debug report (/walkmap debug) and the BugSack error if you have it. A short video helps for anything that looks wrong on the map."},
    },
}
