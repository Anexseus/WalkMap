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

return {
    {"A first flight is timed and saved for the account; the map then shows it", function(Mock)
        local env, hooks = start(Mock)
        Mock.eq(tooltipLine(env, 2), "Flight time: not flown yet", "unknown route")
        Mock.eq(tooltipLine(env, 1), nil, "no time to where you stand")
        hooks.TakeTaxiNode(2)
        env.tick(1, 5)
        env.__taxi = true
        env.tick(1, 5)
        local bar = env.WalkMapFlights.Bar()
        Mock.ok(bar:IsShown(), "the bar shows while flying")
        Mock.ok(bar.text:GetText():find("Stormwind", 1, true), "where to")
        Mock.ok(bar.text:GetText():find("first flight", 1, true), "counts up the first time")
        env.tick(94, 470)
        env.__taxi = false
        env.tick(1, 5)
        Mock.ok(not bar:IsShown(), "gone after landing")
        local saved = env.WalkMapSettings.flightTimes["Sentinel Hill, Westfall>Stormwind, Elwynn"]
        Mock.ok(saved and saved >= 94 and saved <= 96, "about 95 seconds saved: " .. tostring(saved))
        Mock.ok(tooltipLine(env, 2):find("Flight time: 1:3", 1, true), "the map shows it: " .. tooltipLine(env, 2))
    end},
    {"A known route: the bar counts down", function(Mock)
        local env, hooks = start(Mock, {welcomeSeen = true, newsSeen = "1.14.25",
            flightTimes = {["Sentinel Hill, Westfall>Lakeshire, Redridge"] = 200}})
        hooks.TakeTaxiNode(3)
        env.__taxi = true
        env.tick(50, 250)
        local text = env.WalkMapFlights.Bar().text:GetText()
        Mock.ok(text:find("Lakeshire  2:3", 1, true), "about 2:30 left: " .. text)
    end},
    {"A click that never takes off saves nothing", function(Mock)
        local env, hooks = start(Mock)
        hooks.TakeTaxiNode(2)
        env.tick(20, 100)
        env.__taxi = true
        env.tick(30, 150)
        env.__taxi = false
        env.tick(1, 5)
        Mock.eq(next(env.WalkMapSettings.flightTimes or {}), nil, "nothing saved")
    end},
    {"A /reload during a flight keeps timing it", function(Mock)
        local env = start(Mock, nil, {flightNow = {from = "Sentinel Hill, Westfall",
            to = "Stormwind, Elwynn", at = 0}})
        -- start() already ran PLAYER_ENTERING_WORLD while not on the taxi.
        Mock.eq(env.WalkMapCharacterSettings.flightNow, nil, "not flying: forgotten")
        local env2 = Mock.new({playerMap = 1436})
        env2.UnitOnTaxi = function() return env2.__taxi end
        env2.__taxi = true
        env2.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {flightNow = {from = "A", to = "B", at = 0}})
        env2.tick(40, 200)
        env2.fire("PLAYER_ENTERING_WORLD")
        env2.tick(20, 100)
        env2.__taxi = false
        env2.tick(1, 5)
        Mock.ok((env2.WalkMapSettings.flightTimes or {})["A>B"] >= 60, "timed from before the reload")
    end},
    {"Settings > Map > Flight times off: no tooltip line and no bar", function(Mock)
        local env, hooks = start(Mock, nil, {flightTimes = false})
        Mock.eq(tooltipLine(env, 2), nil, "no line")
        hooks.TakeTaxiNode(2)
        env.__taxi = true
        env.tick(2, 10)
        Mock.ok(not env.WalkMapFlights.Bar():IsShown(), "no bar")
    end},
    {"Flight times are shared: yours go to the guild, theirs fill routes you have not flown", function(Mock)
        local env, hooks = start(Mock)
        local sent = {}
        env.C_ChatInfo = {SendAddonMessage = function(_, text, channel) sent[#sent + 1] = channel .. ":" .. text end}
        env.IsInGuild = function() return true end
        env.fire("CHAT_MSG_ADDON", "WalkMapLearn", "F1;140;Sentinel Hill, Westfall;Lakeshire, Redridge", "GUILD", "Guildie")
        Mock.ok(tooltipLine(env, 3):find("Flight time: 2:20", 1, true), "their time: " .. tooltipLine(env, 3))
        Mock.ok(tooltipLine(env, 3):find("from your guild or group", 1, true), "marked as theirs")
        hooks.TakeTaxiNode(2)
        env.__taxi = true
        env.tick(60, 300)
        env.__taxi = false
        env.tick(2, 10)
        local found = false
        for _, line in ipairs(sent) do
            if line:find("^GUILD:F1;6%d;Sentinel Hill, Westfall;Stormwind, Elwynn") then found = true end
        end
        Mock.ok(found, "your own time went to the guild: " .. table.concat(sent, " | "))
    end},
    {"ForeverDB.net players' times fill routes you have not flown; yours win", function(Mock)
        local env = start(Mock)
        env.WalkMapForeverDB = env.realForeverDB
        Mock.ok(env.WalkMapForeverDB.flightTimes["4>2"], "Sentinel Hill to Stormwind is in the data")
        -- By the game's node IDs when it lists them.
        env.C_TaxiMap = {GetTaxiNodesForMap = function(mapID)
            if mapID ~= 1415 then return {} end
            return {{nodeID = 4, name = "Sentinel Hill, Westfall"}, {nodeID = 2, name = "Stormwind, Elwynn"}}
        end}
        local line = env.WalkMapFlights.TooltipLine(2)
        Mock.ok(line:find("ForeverDB.net players", 1, true), line)
        local seconds, _, source = env.WalkMapFlights.Time("Sentinel Hill, Westfall", "Stormwind, Elwynn")
        Mock.eq(seconds, env.WalkMapForeverDB.flightTimes["4>2"], "their time")
        Mock.eq(source, "foreverdb", "marked")
        env.WalkMapSettings.flightTimes = {["Sentinel Hill, Westfall>Stormwind, Elwynn"] = 99}
        Mock.eq(select(3, env.WalkMapFlights.Time("Sentinel Hill, Westfall", "Stormwind, Elwynn")), "own", "yours win")
    end},
}
