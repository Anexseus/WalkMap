-- WalkMap_Learn.lua: NPCs QuestieDB lacks are learned in game and shown in Places.
local function start(Mock, account)
    local env = Mock.new({playerMap = 1436})
    env.UnitGUID = function(unit) return unit == "npc" and env.__npcGUID or nil end
    env.UnitName = function(unit) return unit == "npc" and env.__npcName or "Me" end
    env.UnitFactionGroup = function(unit) return unit == "npc" and "Alliance" or "Alliance" end
    env.loadAddon(account or {welcomeSeen = true, newsSeen = "1.14.24"}, {placeFilters = {inn = true, flight = true}})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(1, 5)
    env.WalkMapData.services = {}
    return env
end
local function talkTo(env, id, name, titleText, event)
    env.__npcGUID = "Creature-0-1-0-1-" .. id .. "-0000ABCD"
    env.__npcName = name
    env.WalkMapLearnTipTextLeft2 = nil
    local create = env.CreateFrame
    -- The scan tooltip's second line is the title.
    env.WalkMapLearnTipTextLeft2 = {GetText = function() return titleText end}
    env.fire(event)
end
local function serviceNames(env)
    local names = {}
    for _, entry in ipairs(env.WalkMapData.services[1436] or {}) do names[#names + 1] = entry[3] .. "=" .. entry[5] end
    table.sort(names)
    return table.concat(names, ", ")
end
return {
    {"An innkeeper and a flight master QuestieDB lacks are learned and shown", function(Mock)
        local env = start(Mock)
        talkTo(env, 90001, "Innkeeper Mira", "Innkeeper", "GOSSIP_SHOW")
        talkTo(env, 90002, "Kel Windrider", "Gryphon Master", "TAXIMAP_OPENED")
        talkTo(env, 90003, "Old Bob", "Level 20", "GOSSIP_SHOW")
        Mock.eq(serviceNames(env), "Innkeeper Mira=inn, Kel Windrider=flight", "learned services")
        local saved = env.WalkMapSettings.learnedNpcs
        Mock.ok(saved[90001] and saved[90001].map == 1436, "kept for the account, with its map")
        Mock.eq(saved[90003], nil, "a plain gossip NPC is not kept")
    end},
    {"Once QuestieDB has the NPC, the learned copy is dropped and not shown", function(Mock)
        local env = start(Mock, {welcomeSeen = true, newsSeen = "1.14.24", learnedNpcs = {
            [90001] = {name = "Innkeeper Mira", title = "Innkeeper", flags = 0, map = 1436, x = 50, y = 50, faction = "A"},
            [90002] = {name = "Kel Windrider", title = "", flags = 8, map = 1436, x = 60, y = 60, faction = "A"}}})
        env.WalkMapLiveDB.KnowsNpc = function(id) return id == 90001 end
        env.WalkMapLearn.Merge()
        Mock.eq(serviceNames(env), "Kel Windrider=flight", "only the one QuestieDB lacks")
        Mock.eq(env.WalkMapSettings.learnedNpcs[90001], nil, "dropped")
        talkTo(env, 90001, "Innkeeper Mira", "Innkeeper", "GOSSIP_SHOW")
        Mock.eq(env.WalkMapSettings.learnedNpcs[90001], nil, "not learned again")
    end},
    {"A mailbox you use is learned unless QuestieDB has one there", function(Mock)
        local env = start(Mock)
        env.WalkMapData.services = {[1436] = {{20, 20, "Mailbox", "AH", "mail", "", ""}}}
        env.fire("MAIL_SHOW")   -- the mock player stands at 50, 50 on 1436? see below
        local learned = env.WalkMapSettings.learnedMail or {}
        Mock.eq(#learned, 1, "a new mailbox")
        env.fire("MAIL_SHOW")
        Mock.eq(#(env.WalkMapSettings.learnedMail or {}), 1, "not twice")
        env.WalkMapData.services[1436][#env.WalkMapData.services[1436] + 1] =
            {learned[1].x, learned[1].y, "Mailbox", "AH", "mail", "", ""}
        env.WalkMapLearn.Merge()
        Mock.eq(#(env.WalkMapSettings.learnedMail or {}), 0, "QuestieDB has it now: forgotten")
    end},
    {"A find goes to the guild, slowly; a guildmate's find is taken in", function(Mock)
        local env = start(Mock)
        local sent = {}
        env.C_ChatInfo = {SendAddonMessage = function(prefix, text, channel) sent[#sent + 1] = channel .. ":" .. text end,
            RegisterAddonMessagePrefix = function() end}
        env.IsInGuild = function() return true end
        talkTo(env, 90001, "Innkeeper Mira", "Innkeeper", "GOSSIP_SHOW")
        talkTo(env, 90002, "Kel Windrider", "Gryphon Master", "TAXIMAP_OPENED")
        env.tick(1, 5)
        Mock.eq(#sent, 1, "one at once")
        Mock.ok(sent[1]:find("^GUILD:N1;90001;1436;"), "the inn, to the guild: " .. tostring(sent[1]))
        env.tick(20, 40)
        Mock.eq(#sent, 1, "the next waits 30 s")
        env.tick(15, 30)
        Mock.eq(#sent, 2, "then the flight master")
        -- A guildmate's innkeeper.
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "N1;90010;1436;30.00;40.00;0;A;Innkeeper Tova;Innkeeper", "GUILD", "Guildie-Realm")
        local saved = env.WalkMapSettings.learnedNpcs[90010]
        Mock.ok(saved and saved.shared, "taken in, marked as shared")
        Mock.ok(serviceNames(env):find("Innkeeper Tova=inn", 1, true), "on the map")
        -- Not from a whisper, and bad data is refused.
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "N1;90011;1436;30;40;0;A;Bob;Innkeeper", "WHISPER", "X")
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "N1;90012;1436;300;40;0;A;Bob;Innkeeper", "GUILD", "X")
        Mock.eq(env.WalkMapSettings.learnedNpcs[90011], nil, "no whispers")
        Mock.eq(env.WalkMapSettings.learnedNpcs[90012], nil, "no impossible places")
    end},
    {"Sharing off: nothing sent, nothing taken in", function(Mock)
        local env = start(Mock)
        env.WalkMapCharacterSettings.shareLearned = false
        local sent = 0
        env.C_ChatInfo = {SendAddonMessage = function() sent = sent + 1 end}
        env.IsInGuild = function() return true end
        talkTo(env, 90001, "Innkeeper Mira", "Innkeeper", "GOSSIP_SHOW")
        env.tick(5, 10)
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "N1;90010;1436;30;40;0;A;Innkeeper Tova;Innkeeper", "GUILD", "Guildie")
        Mock.eq(sent, 0, "nothing sent")
        Mock.eq(env.WalkMapSettings.learnedNpcs[90010], nil, "nothing taken in")
    end},
}
