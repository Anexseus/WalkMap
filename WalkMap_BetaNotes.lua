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
    version = "1.14.29",
    round = 2,
    items = {
        {"Replay your day",
         "Zones > Replay your day plays your day back on the map: your route, kills (red dots), deaths (skulls) and the money you got or spent. The list next to the map counts time played, XP and gold. Play a bit first - only what you do with this version is noted. Try the speeds, the timeline, choosing a day and Keep this day, also with a controller."},
        {"Your own flight times",
         "Fly a few routes, also from Gadgetzan. The next time you open the flight master's map, the tooltip shows your own time. Guildmates and friends with this beta get your times for routes ForeverDB.net lacks."},
        {"Your own setup on each screen",
         "Beta 2: WalkMap keeps the map's place and width, the tracker and the Settings window for each screen size. Playing on more than one PC or a handheld with shared saved files? Place the map once on each, and it stays there. Closing the map now also closes Replay your day."},
        {"Found a problem?",
         "Send a Debug report (/walkmap debug) and the BugSack error if you have it. A short video helps for anything that looks wrong on the map."},
    },
}
