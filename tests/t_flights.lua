-- WalkMap_Flights.lua: flight times learned from your own flights, shown on
-- the flight master's map and in a bar while flying.
local function start(Mock, account, char)
    local env = Mock.new({playerMap = 1436})
    local hooks = {}
    env.hooksecurefunc = function(a, b, c)
        if type(a) == "string" then hooks[a] = b else hooks[b] = c end
    end
    env.TakeTaxiNode = function() end
    env.TaxiNodeOnButtonEnter = function() end
    local nodes = {{"Sentinel Hill, Westfall", "CURRENT"}, {"Stormwind, Elwynn", "REACHABLE"},
        {"Lakeshire, Redridge", "REACHABLE"}}
    env.NumTaxiNodes = function() return #nodes end
    env.TaxiNodeName = function(i) return nodes[i] and nodes[i][1] end
    env.TaxiNodeGetType = function(i) return nodes[i] and nodes[i][2] end
    env.__taxi = false
    env.UnitOnTaxi = function() return env.__taxi end
    env.loadAddon(account or {welcomeSeen = true, newsSeen = "1.14.25"}, char or {})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(1, 5)
    -- Without ForeverDB.net's times unless a test puts them back.
    env.realForeverDB, env.WalkMapForeverDB = env.WalkMapForeverDB, nil
    return env, hooks
end
local function tooltipLine(env, index)
    return env.WalkMapFlights.TooltipLine(index)
end

local function withTimes(env, times)
    env.WalkMapForeverDB = {flightTimes = times or {["4>2"] = 82, ["4>5"] = 200},
        flightNodes = {[2] = "Stormwind", [4] = "Sentinel Hill", [5] = "Lakeshire"}}
end
return {
    {"ForeverDB.net's time in the tooltip, no source note", function(Mock)
        local env, hooks = start(Mock)
        withTimes(env)
        Mock.eq(tooltipLine(env, 2), "Flight time: 1:22", "their time, no note")
        Mock.eq(tooltipLine(env, 1), nil, "no time to where you stand")
        hooks.TakeTaxiNode(2)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(1, 5)
        local bar = env.WalkMapFlights.Bar()
        Mock.ok(bar:IsShown(), "the bar shows while flying")
        Mock.ok(bar.text:GetText():find("Stormwind", 1, true), "where to")
        env.tick(94, 470)
        env.__taxi = false
        env.tick(1, 5)
        Mock.ok(not bar:IsShown(), "gone after landing")
        Mock.eq(env.WalkMapSettings.flightTimes, nil, "nothing saved")
    end},
    {"A known route: the bar counts down", function(Mock)
        local env, hooks = start(Mock)
        withTimes(env)
        hooks.TakeTaxiNode(3)
        env.__taxi = true
        env.tick(50, 250)
        local text = env.WalkMapFlights.Bar().text:GetText()
        Mock.ok(text:find("Lakeshire  2:3", 1, true), "about 2:30 left: " .. text)
    end},
    {"A route with no time: no tooltip line, the bar counts up", function(Mock)
        local env, hooks = start(Mock)
        withTimes(env, {})
        Mock.eq(tooltipLine(env, 2), nil, "no line")
        hooks.TakeTaxiNode(2)
        env.__taxi = true
        env.tick(30, 150)
        Mock.ok(env.WalkMapFlights.Bar().text:GetText():find("Stormwind  0:", 1, true), "counts up")
    end},
    {"Settings > Map > Flight times off: no tooltip line and no bar", function(Mock)
        local env, hooks = start(Mock, nil, {flightTimes = false})
        withTimes(env)
        Mock.eq(tooltipLine(env, 2), nil, "no line")
        hooks.TakeTaxiNode(2)
        env.__taxi = true
        env.tick(2, 10)
        Mock.ok(not env.WalkMapFlights.Bar():IsShown(), "no bar")
    end},
    {"Old saved times are dropped; a guild member's time is taken in where there is none", function(Mock)
        local env = start(Mock, {welcomeSeen = true, newsSeen = "1.14.25",
            flightTimes = {["A>B"] = 100}, sharedFlightTimes = {["A>C"] = 90}})
        Mock.eq(env.WalkMapSettings.flightTimes, nil, "own dropped")
        Mock.eq(env.WalkMapSettings.sharedFlightTimes, nil, "shared dropped")
        withTimes(env, {["4>2"] = 82})
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;140;Sentinel Hill, Westfall;Lakeshire, Redridge", "GUILD", "Guildie")
        Mock.eq(tooltipLine(env, 3), "Flight time: 2:20", "taken in")
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;300;Sentinel Hill, Westfall;Stormwind, Elwynn", "GUILD", "Guildie")
        Mock.eq(tooltipLine(env, 2), "Flight time: 1:22", "ForeverDB's time stays")
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;99;A;B", "WHISPER", "Stranger")
        Mock.eq(env.WalkMapSettings.measuredFlights["A>B"], nil, "a whisper from a stranger is ignored")
    end},
    {"Your timed flight goes to the guild and to online friends; a friend's whisper is taken in", function(Mock)
        local env, hooks = start(Mock)
        withTimes(env, {["4>2"] = 82})
        local sent = {}
        env.C_ChatInfo = {SendAddonMessage = function(prefix, text, channel, target)
            sent[#sent + 1] = channel .. (target and ("/" .. target) or "") .. ":" .. text end,
            RegisterAddonMessagePrefix = function() end}
        env.IsInGuild = function() return true end
        env.C_FriendList = {GetNumFriends = function() return 2 end, GetFriendInfoByIndex = function(i)
            return ({{name = "Pal", connected = true}, {name = "Away", connected = false}})[i] end}
        hooks.TakeTaxiNode(3)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(150, 750)
        env.__taxi = false
        env.tick(1, 5)
        local all = table.concat(sent, "\n")
        Mock.ok(all:find("GUILD:F1;15%d;Sentinel Hill, Westfall;Lakeshire, Redridge"), "to the guild: " .. all)
        Mock.ok(all:find("WHISPER/Pal:F1;", 1, true), "to the online friend: " .. all)
        Mock.ok(not all:find("Away", 1, true), "not to an offline friend")
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;200;Stormwind, Elwynn;Lakeshire, Redridge", "WHISPER", "Pal")
        Mock.eq(env.WalkMapSettings.measuredFlights["Stormwind, Elwynn>Lakeshire, Redridge"][1], 200, "from a friend")
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;400;Sentinel Hill, Westfall;Lakeshire, Redridge", "GUILD", "Guildie")
        Mock.ok(env.WalkMapSettings.measuredFlights["Sentinel Hill, Westfall>Lakeshire, Redridge"][1] < 160, "your own time wins")
        -- A route ForeverDB has a time for is timed for you, but not sent.
        sent = {}
        hooks.TakeTaxiNode(2)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(60, 300)
        env.__taxi = false
        env.tick(40, 200)
        Mock.ok(not table.concat(sent, "\n"):find("Stormwind", 1, true), "not sent: " .. table.concat(sent, "\n"))
    end},
    {"By the game's taxi node IDs when it lists them", function(Mock)
        local env = start(Mock)
        withTimes(env, {["4>2"] = 77})
        env.WalkMapForeverDB.flightNodes = {}
        env.C_TaxiMap = {GetTaxiNodesForMap = function(mapID)
            if mapID ~= 1415 then return {} end
            return {{nodeID = 4, name = "Sentinel Hill, Westfall"}, {nodeID = 2, name = "Stormwind, Elwynn"}}
        end}
        Mock.eq(env.WalkMapFlights.Time("Sentinel Hill, Westfall", "Stormwind, Elwynn"), 77, "matched by ID")
        Mock.ok(env.realForeverDB.flightTimes["4>2"], "the real data has Sentinel Hill to Stormwind")
    end},
    {"Your own flight is timed and shown next time, before ForeverDB's", function(Mock)
        local env, hooks = start(Mock)
        withTimes(env, {["4>2"] = 82})
        Mock.eq(tooltipLine(env, 3), nil, "no time yet")
        hooks.TakeTaxiNode(3)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(150, 750)
        env.__taxi = false
        env.tick(1, 5)
        local line = tooltipLine(env, 3)
        Mock.ok(line and line:find("Flight time: 2:3", 1, true), "about 2:30 measured: " .. tostring(line))
        Mock.ok(env.WalkMapSettings.measuredFlights["Sentinel Hill, Westfall>Lakeshire, Redridge"], "kept for the account")
        -- A route ForeverDB knows: your own time comes first.
        hooks.TakeTaxiNode(2)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(60, 300)
        env.__taxi = false
        env.tick(1, 5)
        Mock.ok(env.WalkMapSettings.measuredFlights["Sentinel Hill, Westfall>Stormwind, Elwynn"], "timed too")
        Mock.ok(tooltipLine(env, 2):find("Flight time: 1:0", 1, true), "your own time first: " .. tooltipLine(env, 2))
    end},
}
