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
    version = "1.14.28",
    round = 3,
    items = {
        {"Fix: \"WalkMap has been blocked\"",
         "With a controller, the game could block WalkMap: a popup, and then target changes, B and the action buttons stopped working until /reload. Beta 3 fixes what came in with 1.14.27, plus two older causes. Play as usual: open the map and the quest log, close them with B, open the game menu, walk around a town with many NPCs."},
        {"Found a problem?",
         "If the popup comes back, send a Debug report (/walkmap debug) right away, without /reload, and the BugSack error if you have it."},
    },
}
