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
    round = 5,
    items = {
        {"WalkMap learns places QuestieDB lacks",
         "In new zones like the Riverglades: talk to an innkeeper, vendor, trainer, banker or flight master, or open a mailbox, and it joins Places for all your characters. Flight paths the game knows show by themselves."},
        {"Shared with your guild and group",
         "What you learn reaches guildmates and group members with this beta, slowly (one place per 30 s), and theirs reach you. Settings > Map > Share places you learn turns it off."},
        {"Places > Vendors and Mailboxes",
         "Vendors all at once or by kind (food, armor, reagents, bags and more), and Places > Other > Mailboxes."},
        {"Found a problem?",
         "Send a Debug report (Settings, bottom left). It shows learned and shared places, and a Taint check."},
    },
}
