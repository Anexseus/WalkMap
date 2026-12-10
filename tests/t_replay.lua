-- WalkMap_Replay.lua: your day noted and played back on the map.
local function start(Mock, character)
    local env = Mock.new({playerMap = 1436})
    env.__clock = {day = "2026-12-07", seconds = 10 * 3600}
    env.time = function() return 1000000 + env.__clock.seconds end
    env.date = function(format)
        if format == "*t" then
            local s = env.__clock.seconds
            return {hour = math.floor(s / 3600), min = math.floor(s / 60) % 60, sec = s % 60}
        end
        return env.__clock.day
    end
    env.__pos = {1436, 0.5, 0.5}
    env.__money = 10000
    env.GetMoney = function() return env.__money end
    env.loadAddon({welcomeSeen = true, newsSeen = "1.14.29"}, character or {})
    env.C_Map.GetBestMapForUnit = function() return env.__pos[1] end
    env.C_Map.GetPlayerMapPosition = function(id)
        if id ~= env.__pos[1] then return nil end
        return {GetXY = function() return env.__pos[2], env.__pos[3] end}
    end
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    return env
end
-- Move, let the clock run (seconds of the day and the game's timer).
local function go(env, map, x, y, seconds)
    env.__pos = {map, x, y}
    env.__clock.seconds = env.__clock.seconds + (seconds or 3)
    env.tick(seconds or 3, 1)
end
local function today(env) return env.WalkMapCharacterSettings.replayDays["2026-12-07"] end

return {
    {"Your route is noted as you move; standing still adds nothing", function(Mock)
        local env = start(Mock)
        local before = #today(env).p / 4
        go(env, 1436, 0.5, 0.5)
        go(env, 1436, 0.5005, 0.5)
        Mock.eq(#today(env).p / 4, before, "a tiny step is not noted")
        go(env, 1436, 0.52, 0.5)
        go(env, 1431, 0.1, 0.4)
        Mock.eq(#today(env).p / 4, before + 2, "a real step and the next zone")
        local p = today(env).p
        Mock.eq(p[#p - 2], 1431, "the zone")
        Mock.eq(p[#p - 1], 1000, "x in hundredths of a percent")
    end},
    {"Money from a vendor is added up; loot and quests count; other money does not", function(Mock)
        local env = start(Mock)
        env.fire("MERCHANT_SHOW")
        env.__money = env.__money + 150 env.fire("PLAYER_MONEY")
        env.__clock.seconds = env.__clock.seconds + 2
        env.__money = env.__money + 50 env.fire("PLAYER_MONEY")
        env.__money = env.__money - 300 env.fire("PLAYER_MONEY")
        env.fire("MERCHANT_CLOSED")
        env.tick(3, 3)
        env.__clock.seconds = env.__clock.seconds + 60
        env.fire("LOOT_OPENED")
        env.__money = env.__money + 23 env.fire("PLAYER_MONEY")
        env.fire("LOOT_CLOSED")
        env.tick(3, 3)
        env.fire("QUEST_TURNED_IN", 1, 100, 500)
        env.__money = env.__money + 500 env.fire("PLAYER_MONEY")
        env.tick(5, 5)
        env.__money = env.__money + 7 env.fire("PLAYER_MONEY")
        local e = {}
        for _, ev in ipairs(today(env).e) do if ev[2] ~= "turnin" then e[#e + 1] = ev end end
        Mock.eq(#e, 4, "vendor in, vendor out, loot, quest")
        Mock.eq(e[1][2] .. e[1][6], "vendor200", "two sales added up")
        Mock.eq(e[2][2] .. e[2][6], "vendor-300", "a purchase on its own")
        Mock.eq(e[3][2] .. e[3][6], "loot23", "loot")
        Mock.eq(e[4][2] .. e[4][6], "quest500", "quest reward")
        local s = env.WalkMapReplay.Summary("2026-12-07")
        Mock.eq(s.gained .. "/" .. s.spent, "723/300", "summary")
    end},
    {"A death is noted where it happened", function(Mock)
        local env = start(Mock)
        go(env, 1436, 0.3, 0.6)
        env.fire("PLAYER_DEAD")
        local e = today(env).e
        Mock.eq(e[#e][2], "death", "death")
        Mock.eq(e[#e][4] .. "," .. e[#e][5], "3000,6000", "where")
        Mock.eq(env.WalkMapReplay.Summary("2026-12-07").deaths, 1, "counted")
    end},
    {"Seven days are kept, plus the days you keep", function(Mock)
        local env = start(Mock)
        local list = env.WalkMapCharacterSettings.replayDays
        for d = 1, 9 do list[string.format("2026-11-%02d", d)] = {p = {1, 1436, 1, 1}, e = {}, d = 0} end
        env.WalkMapReplay.Keep("2026-11-01", true)
        env.WalkMapReplay.Prune()
        Mock.ok(list["2026-11-01"], "a kept day stays")
        Mock.ok(not list["2026-11-02"] and not list["2026-11-03"], "the oldest go")
        Mock.ok(list["2026-11-04"] and list["2026-12-07"], "the 7 newest stay")
    end},
    {"Turned off: nothing is noted and it cannot be opened", function(Mock)
        local env = start(Mock, {dayReplay = false})
        local before = #((today(env) or {p = {}}).p) / 4
        go(env, 1436, 0.6, 0.6)
        env.fire("PLAYER_DEAD")
        local entry = env.WalkMapCharacterSettings.replayDays and today(env)
        Mock.eq(entry and #entry.p / 4 or 0, before, "no route")
        Mock.eq(entry and #entry.e or 0, 0, "no death")
        Mock.eq(env.WalkMapReplay.Open(), false, "not opened")
        Mock.eq(env.WalkMapReplay.Status(), "off", "debug report")
    end},
    {"Playback draws the route, the skull and the money, and follows you into the next zone", function(Mock)
        local env = start(Mock)
        go(env, 1436, 0.40, 0.5, 30)
        go(env, 1436, 0.45, 0.5, 30)
        env.fire("MERCHANT_SHOW")
        env.__money = env.__money + 1234 env.fire("PLAYER_MONEY")
        env.fire("MERCHANT_CLOSED")
        go(env, 1436, 0.50, 0.5, 30)
        env.fire("PLAYER_DEAD")
        go(env, 1436, 0.55, 0.5, 30)
        go(env, 1431, 0.05, 0.4, 30)
        go(env, 1431, 0.10, 0.4, 30)
        Mock.eq(env.WalkMapReplay.Open(), true, "opened")
        Mock.ok(env.WalkMapReplay.IsOpen(), "panel shown")
        Mock.eq(env.WalkMapCore.CurrentMap(), 1436, "starts where the day starts")
        env.tick(1.2, 12) -- 60x: 72 s of the day
        local lines, skulls, floats, dot = env.WalkMapReplay.Drawn()
        Mock.ok(lines >= 1, "route drawn: " .. lines)
        Mock.ok(floats >= 1, "the vendor money floats up")
        Mock.ok(dot, "where you were")
        Mock.eq(skulls, 0, "not dead yet")
        env.tick(1, 10)
        local _, skulls2 = env.WalkMapReplay.Drawn()
        Mock.eq(skulls2, 1, "the skull")
        env.tick(3, 30)
        Mock.eq(env.WalkMapCore.CurrentMap(), 1431, "followed into Duskwood")
        Mock.eq(env.WalkMapReplay.State().playing, false, "stops at the end")
        env.WalkMapReplay.Close()
        Mock.ok(not env.WalkMapReplay.IsOpen(), "closed")
        Mock.eq(env.WalkMapMaps.Selected(), nil, "back to where you are")
    end},
    {"A day can be kept and let go; the coins read gold, silver and copper", function(Mock)
        local env = start(Mock)
        go(env, 1436, 0.4, 0.4)
        env.WalkMapReplay.Open()
        env.WalkMapReplay.Keep("2026-12-07", true)
        Mock.eq(today(env).keep, true, "kept")
        env.WalkMapReplay.Keep("2026-12-07", false)
        Mock.eq(today(env).keep, nil, "let go")
        local text = env.WalkMapReplay.Coins(12345)
        Mock.ok(text:find("^1|T.-Gold") and text:find("23|T.-Silver") and text:find("45|T.-Copper"), text)
    end},
    {"Trainers and flight masters count; flights and ghost runs get their own line", function(Mock)
        local env = start(Mock)
        env.fire("TRAINER_SHOW")
        env.__money = env.__money - 900 env.fire("PLAYER_MONEY")
        env.fire("TRAINER_CLOSED")
        env.tick(5, 5)
        env.__clock.seconds = env.__clock.seconds + 30
        env.fire("TAXIMAP_OPENED")
        env.fire("TAXIMAP_CLOSED")
        env.tick(1, 2)
        env.__money = env.__money - 120 env.fire("PLAYER_MONEY")
        local e = today(env).e
        Mock.eq(e[1][2] .. e[1][6], "trainer-900", "trainer")
        Mock.eq(e[2][2] .. e[2][6], "flight-120", "the flight, paid as the map closed")
        go(env, 1436, 0.40, 0.5, 10)
        env.UnitOnTaxi = function() return true end
        go(env, 1436, 0.45, 0.5, 10)
        go(env, 1436, 0.50, 0.5, 10)
        env.UnitOnTaxi = function() return false end
        env.UnitIsGhost = function() return true end
        go(env, 1436, 0.55, 0.5, 10)
        env.UnitIsGhost = function() return false end
        go(env, 1436, 0.60, 0.5, 10)
        local m, n = today(env).m, #today(env).p / 4
        Mock.eq(m[n - 3], "fly", "on the flight path")
        Mock.eq(m[n - 1], "ghost", "as a ghost")
        Mock.eq(m[n], nil, "alive again")
        env.WalkMapReplay.Open()
        env.WalkMapReplay.Seek(env.__clock.seconds)
        local seen = {}
        for _, line in ipairs(env.WalkMapReplay.Lines()) do
            if line:IsShown() then
                for name, style in pairs(env.WalkMapReplay.STYLES) do
                    if line.walkmapStyle == style then seen[name] = true end
                end
            end
        end
        Mock.ok(seen.walk and seen.fly and seen.ghost, "three kinds of line")
    end},
    {"A red dot for each monster you kill (not for players or others' kills)", function(Mock)
        local env = start(Mock)
        env.UnitGUID = function(unit) return unit == "player" and "Player-1-AAA" or unit == "pet" and "Pet-1-BBB" or nil end
        local function kill(source, target) env.fire("PARTY_KILL", source, target) end
        go(env, 1436, 0.4, 0.5, 30)
        kill("Player-1-AAA", "Creature-0-1-2-3-299-0001")
        kill("Pet-1-BBB", "Creature-0-1-2-3-299-0002")
        kill("Player-1-CCC", "Creature-0-1-2-3-299-0003")
        kill("Player-1-AAA", "Player-1-DDD")
        Mock.eq(env.WalkMapReplay.Summary("2026-12-07").kills, 2, "yours and your pet's")
        go(env, 1436, 0.45, 0.5, 30)
        env.WalkMapReplay.Open()
        env.WalkMapReplay.Seek(env.__clock.seconds)
        local _, _, _, _, marks = env.WalkMapReplay.Drawn()
        Mock.eq(marks, 2, "two red dots")
    end},
    {"Money rises one after another, with the coin sound at most every 1.5 s", function(Mock)
        local env = start(Mock)
        local sounds = 0
        env.PlaySound = function() sounds = sounds + 1 end
        go(env, 1436, 0.40, 0.5, 30)
        for _, kind in ipairs({"MERCHANT", "TRAINER", "MERCHANT"}) do
            env.fire(kind == "MERCHANT" and "MERCHANT_SHOW" or "TRAINER_SHOW")
            env.__money = env.__money + 100 env.fire("PLAYER_MONEY")
            env.fire(kind == "MERCHANT" and "MERCHANT_CLOSED" or "TRAINER_CLOSED")
            env.tick(5, 5)
            env.__clock.seconds = env.__clock.seconds + 6
        end
        go(env, 1436, 0.45, 0.5, 30)
        env.WalkMapReplay.Open()
        env.tick(0.1, 1)
        local function shown()
            local n = 0
            for _, f in ipairs(env.WalkMapReplay.Floats()) do if f:IsShown() then n = n + 1 end end
            return n
        end
        env.tick(0.6, 6) -- 60x: the three sales pass at once
        Mock.eq(shown(), 1, "one rises first")
        Mock.ok(env.WalkMapReplay.Waiting() >= 1, "the others wait")
        env.tick(1.6, 16)
        Mock.eq(shown(), 3, "then the next ones, one by one")
        Mock.eq(sounds, 2, "the coin sound, not three times in a row")
    end},
    {"The running list: time played, XP (across a level up), gold, and the final result", function(Mock)
        local env = start(Mock)
        local xp, max, lvl = 100, 1000, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return max end
        env.UnitLevel = function() return lvl end
        env.fire("PLAYER_ENTERING_WORLD")
        go(env, 1436, 0.40, 0.5, 3)
        xp = 400 env.fire("PLAYER_XP_UPDATE")
        go(env, 1436, 0.45, 0.5, 3)
        xp, max, lvl = 200, 1200, 21 env.fire("PLAYER_XP_UPDATE")
        env.fire("LOOT_OPENED")
        env.__money = env.__money + 250 env.fire("PLAYER_MONEY")
        env.fire("LOOT_CLOSED")
        for _ = 1, 20 do go(env, 1436, 0.45 + _ * 0.005, 0.5, 3) end
        local totals = env.WalkMapReplay.Totals("2026-12-07")
        Mock.eq(totals.xp, 300 + 600 + 200, "300, then 600 to level up and 200 into level 21")
        Mock.eq(totals.levels, 1, "one level up")
        Mock.eq(totals.gained, 250, "money is not mixed with XP")
        Mock.ok(totals.played >= 60 and totals.played <= 70, "time played: " .. totals.played)
        local e = today(env).e
        for _, entry in ipairs(e) do Mock.ok(entry[2] ~= "vendor", "no stray money") end
        env.WalkMapReplay.Open()
        local list = env.WalkMapReplay.List()
        Mock.eq(list.heading:GetText(), "So far", "running")
        env.tick(10, 100)
        Mock.eq(list.heading:GetText(), "Final result", "at the end")
        Mock.eq(list.rows[2][2]:GetText(), "1,100  (+1 level)", "XP")
        Mock.ok(list.rows[1][2]:GetText():find("^0:01:"), "time played " .. list.rows[1][2]:GetText())
        local log = {}
        for _, line in ipairs(list.log) do log[#log + 1] = line:GetText() end
        log = table.concat(log, "|")
        Mock.ok(log:find("Level up 21", 1, true) and log:find("Loot", 1, true), log)
        -- XP does not float up as money.
        for _, f in ipairs(env.WalkMapReplay.Floats()) do
            Mock.ok(not (f:GetText() or ""):find("1100"), "no XP float")
        end
    end},
    {"Click the day to choose another one from the list", function(Mock)
        local env = start(Mock)
        local list = env.WalkMapCharacterSettings.replayDays
        list["2026-12-05"] = {p = {36000, 1431, 5000, 5000, 36030, 1431, 5200, 5000}, e = {}, d = 0, s = {{36000, 37800}}, keep = true}
        go(env, 1436, 0.40, 0.5, 30)
        env.WalkMapReplay.Open()
        Mock.eq(env.WalkMapReplay.State().key, "2026-12-07", "today first")
        env.WalkMapReplay.ToggleDays()
        local panelDays = env.WalkMapReplay.List():GetParent().days
        Mock.ok(panelDays:IsShown(), "the list opens")
        local row = panelDays.rows[2]
        Mock.ok(row:IsShown() and row.key == "2026-12-05", "the older day")
        Mock.ok(row.label:GetText():find("5/12 2026", 1, true) and row.label:GetText():find("*", 1, true), row.label:GetText())
        Mock.ok(row.detail:GetText():find("^0:30   0 XP") and row.detail:GetText():find("kills", 1, true), "time played, XP, money, kills: " .. row.detail:GetText())
        row:GetScript("OnClick")(row)
        Mock.eq(env.WalkMapReplay.State().key, "2026-12-05", "chosen")
        Mock.ok(not panelDays:IsShown(), "the list closes")
        env.tick(0.2, 2)
        Mock.eq(env.WalkMapCore.CurrentMap(), 1431, "its map")
    end},
    {"Continent maps are not noted, and old continent points do not move the playback", function(Mock)
        local env = start(Mock)
        go(env, 1436, 0.40, 0.5, 30)
        go(env, 1415, 0.30, 0.6, 30)
        go(env, 1436, 0.45, 0.5, 30)
        local p = today(env).p
        for i = 2, #p, 4 do Mock.ok(p[i] ~= 1415, "no continent point") end
        -- An old day with a continent point in the middle.
        table.insert(p, #p - 3, 1415) table.insert(p, #p - 3, 3000) table.insert(p, #p - 3, 6000)
        table.insert(p, #p - 6, p[#p - 7] + 1)
        env.WalkMapReplay.Open()
        local maps = {}
        for _ = 1, 40 do env.tick(0.1, 1) maps[env.WalkMapCore.CurrentMap()] = true end
        Mock.ok(not maps[1415], "never the continent")
    end},
    {"Closing the map closes the player; it stays closed when the map opens again", function(Mock)
        local env = start(Mock)
        go(env, 1436, 0.40, 0.5, 30)
        env.WalkMapReplay.Open()
        Mock.ok(env.WalkMapReplay.IsOpen(), "open")
        local panel = env.WalkMapReplay.List():GetParent()
        -- What the game does when the parent (the map window) hides.
        panel:GetScript("OnHide")(panel)
        Mock.ok(not panel:IsShown(), "closed with the map")
        Mock.eq(env.WalkMapMaps.Selected(), nil, "map back on your zone")
    end},
    {"Mounted, swimming, in combat and on a boat get their own line; an arrow where you were carried off", function(Mock)
        local env = start(Mock)
        env.CreateVector2D = function(x, y) return {x = x, y = y} end
        -- 1000 yards across the map.
        env.C_Map.GetWorldPosFromMapPos = function(_, v)
            return 0, {GetXY = function() return v.x * 1000, v.y * 1000 end}
        end
        local speed = 7
        env.GetUnitSpeed = function() return speed end
        go(env, 1436, 0.40, 0.5, 10)
        env.IsMounted = function() return true end
        go(env, 1436, 0.45, 0.5, 10)
        env.IsMounted = function() return false end
        env.IsSwimming = function() return true end
        go(env, 1436, 0.46, 0.5, 10)
        env.IsSwimming = function() return false end
        env.UnitAffectingCombat = function() return true end
        go(env, 1436, 0.47, 0.5, 10)
        env.UnitAffectingCombat = function() return false end
        -- Standing still on a boat: 100 yards in 10 s, own speed 0.
        speed = 0
        go(env, 1436, 0.57, 0.5, 10)
        speed = 7
        go(env, 1436, 0.58, 0.5, 10)
        -- Hearthstone across the map.
        go(env, 1436, 0.10, 0.1, 10)
        go(env, 1436, 0.11, 0.1, 10)
        local m, n = today(env).m, #today(env).p / 4
        Mock.eq(m[n - 6], "mount", "mounted")
        Mock.eq(m[n - 5], "swim", "swimming")
        Mock.eq(m[n - 4], "combat", "in combat")
        Mock.eq(m[n - 3], "boat", "carried by a boat")
        Mock.eq(m[n - 2], nil, "on foot again")
        env.WalkMapReplay.Open()
        env.WalkMapReplay.Seek(env.__clock.seconds)
        Mock.eq(env.WalkMapReplay.Arrows(), 1, "one arrow for the hearthstone")
        local seen = {}
        for _, line in ipairs(env.WalkMapReplay.Lines()) do
            if line:IsShown() then
                for name, style in pairs(env.WalkMapReplay.STYLES) do if line.walkmapStyle == style then seen[name] = true end end
            end
        end
        Mock.ok(seen.walk and seen.mount and seen.swim and seen.combat and seen.boat, "five kinds of line")
    end},
    {"The dot stops while a level up swells; hovering the route tells time, travel, level and money", function(Mock)
        local env = start(Mock)
        local xp, lvl = 100, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 1000 end
        env.UnitLevel = function() return lvl end
        env.fire("PLAYER_ENTERING_WORLD")
        go(env, 1436, 0.40, 0.5, 30)
        go(env, 1436, 0.45, 0.5, 30)
        xp, lvl = 50, 21 env.fire("PLAYER_XP_UPDATE")
        env.__money = env.__money + 999 env.fire("PLAYER_MONEY")
        go(env, 1436, 0.50, 0.5, 30)
        go(env, 1436, 0.55, 0.5, 30)
        env.WalkMapReplay.Open()
        local levelAt
        for _, e in ipairs(today(env).e) do if e[2] == "level" then levelAt = e[1] end end
        env.tick(2, 20)
        Mock.eq(env.WalkMapReplay.State().t, levelAt, "stopped at the level up")
        local banner = env.WalkMapReplay.Banner()
        Mock.ok(banner and banner:IsShown() and banner.text:GetText():find("Level up 21", 1, true), "it swells")
        env.tick(2, 20)
        Mock.ok(env.WalkMapReplay.State().t > levelAt, "and walks on")
        env.WalkMapReplay.Seek(env.__clock.seconds)
        local c = env.WalkMapCore.canvas
        local info = env.WalkMapReplay.HoverAt(0.50 * c:GetWidth(), 0.5 * c:GetHeight())
        Mock.ok(info, "a point under the mouse")
        Mock.eq(info.level, 21, "level then")
        Mock.eq(info.money, 10999, "money then")
        Mock.eq(info.mode, "walk", "on foot")
        Mock.eq(env.WalkMapReplay.HoverAt(5, 5), nil, "nothing far from the route")
    end},
    {"Sounds: the game's steps on foot, a gallop of hooves when mounted, a sword for an elite (not for others), the fanfare at a level up; the Sound button mutes", function(Mock)
        local env = start(Mock)
        local files, kits = {}, {}
        env.PlaySoundFile = function(path) files[#files + 1] = path return true, #files end
        env.PlaySound = function(kit) kits[#kits + 1] = kit return true, 100 + #kits end
        env.UnitGUID = function(unit) return unit == "player" and "Player-1-AAA" or nil end
        local xp, lvl = 100, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 1000 end
        env.UnitLevel = function() return lvl end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 10 do go(env, 1436, 0.30 + i * 0.01, 0.5, 3) end
        -- Four ordinary kills and an elite (the target).
        env.UnitGUID = function(unit)
            if unit == "player" then return "Player-1-AAA" end
            if unit == "target" then return "Creature-0-1-2-3-299-0005" end
        end
        env.UnitClassification = function(unit) return unit == "target" and "elite" or "normal" end
        for i = 1, 5 do env.fire("PARTY_KILL", "Player-1-AAA", "Creature-0-1-2-3-299-000" .. i) end
        local elites = 0
        for _, e in ipairs(today(env).e) do if e[2] == "kill" and e[7] == "elite" then elites = elites + 1 end end
        Mock.eq(elites, 1, "the elite is noted as one")
        for i = 1, 10 do go(env, 1436, 0.40 + i * 0.01, 0.5, 3) end
        xp, lvl = 50, 21 env.fire("PLAYER_XP_UPDATE")
        for i = 1, 4 do go(env, 1436, 0.50 + i * 0.01, 0.5, 3) end
        -- The second half on a mount.
        local m = today(env).m
        local count = #today(env).p / 4
        for k = 12, count do m[k] = "mount" end
        local G = env.WalkMapReplay.GAME_FILES
        local function count(list)
            local n = 0
            for _, f in ipairs(files) do for _, id in ipairs(list) do if f == id then n = n + 1 end end end
            return n
        end
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1 -- 30x
        env.tick(3, 30)
        Mock.ok(count(G.Step) >= 2, "the game's footsteps on foot")
        Mock.eq(count(G.Swing), 1, "one sword swing: for the elite only")
        Mock.eq(count(G.Strike), 1, "and its strike")
        env.tick(6, 60)
        Mock.ok(count(G.Hoof) >= 3, "hooves in a gallop when mounted")
        local level = false
        for _, kit in ipairs(kits) do if kit == 888 then level = true end end
        Mock.ok(level, "the level up fanfare")
        -- Mute on the player.
        local panel = env.WalkMapReplay.List():GetParent()
        panel.sound:GetScript("OnClick")(panel.sound)
        Mock.eq(env.WalkMapCharacterSettings.replaySounds, false, "the setting follows the button")
        Mock.eq(panel.sound.label:GetText(), "Sound off", "the button says so")
        local before = #files + #kits
        env.WalkMapReplay.Seek((env.WalkMapReplay.State().t) - 60)
        env.WalkMapReplay.State().playing = true
        env.tick(3, 30)
        Mock.eq(#files + #kits, before, "quiet")
    end},
    {"Flying: wind and wing beats now and then, no cries; a missing game file falls back", function(Mock)
        local env = start(Mock)
        local files = {}
        env.PlaySoundFile = function(path)
            files[#files + 1] = path
            if path == 839242 then return false end -- no ocean wave in this client
            return true, #files
        end
        env.UnitFactionGroup = function() return "Horde" end
        for i = 1, 60 do go(env, 1436, 0.10 + i * 0.01, 0.5, 3) end
        local m = today(env).m
        for k = 1, #today(env).p / 4 do m[k] = k <= 52 and "fly" or "boat" end
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        env.tick(5, 50)
        local G = env.WalkMapReplay.GAME_FILES
        local seen = {}
        for _, f in ipairs(files) do
            for name, list in pairs(G) do for _, id in ipairs(list) do if f == id then seen[name] = true end end end
            if tostring(f):match("Wind%.ogg$") then seen.Wind = true end
            if tostring(f):match("Waves%.ogg$") then seen.OwnWaves = true end
        end
        Mock.ok(seen.Wind, "wind")
        Mock.ok(seen.Flap, "a wing beat")
        local cries = 0
        for _, f in ipairs(files) do for _, id in ipairs({551343, 551350, 564752, 564758}) do if f == id then cries = cries + 1 end end end
        Mock.eq(cries, 0, "no gryphon's or wyvern's cry")
        env.tick(1.5, 15)
        for _, f in ipairs(files) do if tostring(f):match("Waves%.ogg$") then seen.OwnWaves = true end end
        Mock.ok(seen.OwnWaves, "WalkMap's own waves when the game's file is missing")
    end},
    {"XP over a level up is right, also when the game lowers XP before it raises the level", function(Mock)
        local env = start(Mock)
        local xp, max, lvl = 900, 1000, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return max end
        env.UnitLevel = function() return lvl end
        env.fire("PLAYER_ENTERING_WORLD")
        go(env, 1436, 0.40, 0.5, 3)
        -- +250: 100 to level 21, 150 into it. The level shows up late.
        xp, max = 150, 1200 env.fire("PLAYER_XP_UPDATE")
        lvl = 21 env.fire("PLAYER_XP_UPDATE")
        xp = 200 env.fire("PLAYER_XP_UPDATE")
        local totals = env.WalkMapReplay.Totals("2026-12-07")
        Mock.eq(totals.xp, 300, "100 + 150 + 50, the level not counted twice")
        Mock.eq(totals.levels, 1, "one level up")
        -- The usual order: level and XP together.
        xp, max, lvl = 1100, 1200, 21 env.fire("PLAYER_XP_UPDATE")
        xp, max, lvl = 40, 1400, 22 env.fire("PLAYER_XP_UPDATE")
        totals = env.WalkMapReplay.Totals("2026-12-07")
        Mock.eq(totals.xp, 300 + 900 + 100 + 40, "and the next level up")
        Mock.eq(totals.levels, 2, "two level ups")
    end},
    {"Played fast, a route switching between mounted and in combat does not pile up hooves", function(Mock)
        local env = start(Mock)
        local files = {}
        env.PlaySoundFile = function(path) files[#files + 1] = path return true, #files end
        for i = 1, 80 do go(env, 1436, 0.10 + i * 0.005, 0.5, 3) end
        local m = today(env).m
        for k = 1, #today(env).p / 4 do m[k] = k % 2 == 0 and "mount" or "combat" end
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 5 -- 600x: a mode switch every tick
        env.tick(3, 180)
        local hooves = 0
        for _, f in ipairs(files) do for _, id in ipairs(env.WalkMapReplay.GAME_FILES.Hoof) do if f == id then hooves = hooves + 1 end end end
        -- 3 seconds: at most 3 hooves a beat, a beat every 0.48-0.62 s.
        Mock.ok(hooves <= 21, "a calm beat, not a pile (" .. hooves .. ")")
        Mock.eq(#files <= 30, true, "few sounds in all (" .. #files .. ")")
    end},
    {"LB/RB jump back and forward 5 minutes in the player; with a controller the bar says so", function(Mock)
        local env = start(Mock)
        for i = 1, 40 do go(env, 1436, 0.10 + i * 0.01, 0.5, 60) end
        env.WalkMapExtras.ControllerMode = function() return true end
        env.WalkMapReplay.Open()
        local hint = env.WalkMapReplay.List():GetParent().padHint:GetText()
        Mock.ok(hint:find("LB", 1, true) and hint:find("RB", 1, true) and hint:find("5 min", 1, true), "the hint: " .. hint)
        local state = env.WalkMapReplay.State()
        local start = state.t
        Mock.ok(env.WalkMapReplay.Step(1), "forward")
        Mock.eq(state.t, start + 300, "5 minutes on")
        Mock.ok(state.playing, "still playing")
        env.WalkMapReplay.Step(-1) env.WalkMapReplay.Step(-1)
        Mock.eq(state.t, start, "not before the day's start")
        env.WalkMapReplay.Close()
        Mock.eq(env.WalkMapReplay.Step(1), false, "nothing when the player is closed")
    end},
    {"LB/RB skip the time you were logged out", function(Mock)
        local env = start(Mock)
        for i = 1, 5 do go(env, 1436, 0.10 + i * 0.01, 0.5, 60) end
        local before = env.__clock.seconds
        env.__clock.seconds = env.__clock.seconds + 3600 -- an hour logged out
        for i = 1, 5 do go(env, 1436, 0.20 + i * 0.01, 0.5, 60) end
        env.WalkMapReplay.Open()
        local state = env.WalkMapReplay.State()
        env.WalkMapReplay.Seek(before)
        env.WalkMapReplay.Step(1)
        Mock.ok(state.t >= before + 3600, "on to where you played again")
        local back = state.t
        env.WalkMapReplay.Step(-1)
        Mock.ok(state.t <= before, "and back to before the gap")
    end},
    {"The timeline counts time played: hours logged out take no room, they are a mark", function(Mock)
        local env = start(Mock)
        for i = 1, 11 do go(env, 1436, 0.10 + i * 0.01, 0.5, 30) end -- 5 minutes
        local away = env.__clock.seconds
        env.__clock.seconds = env.__clock.seconds + 3 * 3600 -- three hours away
        for i = 1, 11 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end -- 5 more
        env.WalkMapReplay.Open()
        local share = env.WalkMapReplay.ShareOf(away)
        Mock.ok(share > 0.4 and share < 0.6, "the logout is in the middle, not at 3 % (" .. share .. ")")
        local back = env.WalkMapReplay.TimeAt(0.75)
        Mock.ok(back > away + 3 * 3600, "three quarters in is after you came back")
        local marks = 0
        for _, mark in ipairs(env.WalkMapReplay.List():GetParent().bar.breaks or {}) do if mark:IsShown() then marks = marks + 1 end end
        Mock.eq(marks, 1, "one mark for the logout")
    end},
    {"A dungeon: in and out noted with its name at the entrance, played back as one moment with what happened inside", function(Mock)
        local env = start(Mock)
        local xp = 1000
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 100000 end
        env.UnitLevel = function() return 20 end
        env.UnitGUID = function(unit) return unit == "player" and "Player-1-AAA" or nil end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 6 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        -- In: no place in there.
        local inside = true
        env.IsInInstance = function() if inside then return true, "party" end return false, "none" end
        env.GetInstanceInfo = function() return "The Deadmines", "party" end
        local get = env.C_Map.GetPlayerMapPosition
        env.C_Map.GetPlayerMapPosition = function(id) if inside then return nil end return get(id) end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 20 do
            env.__clock.seconds = env.__clock.seconds + 60
            env.fire("PARTY_KILL", "Player-1-AAA", "Creature-0-1-2-3-299-00" .. (10 + i))
            xp = xp + 300 env.fire("PLAYER_XP_UPDATE")
        end
        env.fire("PLAYER_ENTERING_WORLD") -- a /reload inside: not noted twice
        inside = false
        env.__clock.seconds = env.__clock.seconds + 30
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 6 do go(env, 1436, 0.37 + i * 0.01, 0.5, 30) end
        local enters, leaves, entrance = 0, 0, nil
        for _, e in ipairs(today(env).e) do
            if e[2] == "enter" then enters = enters + 1 entrance = e end
            if e[2] == "leave" then leaves = leaves + 1 end
        end
        Mock.eq(enters, 1, "in once")
        Mock.eq(leaves, 1, "out once")
        Mock.eq(entrance[7], "The Deadmines", "with the name")
        Mock.ok(math.abs(entrance[4] - 3600) < 50, "at the last place outside")
        local visit = env.WalkMapReplay.Visits()
        env.WalkMapReplay.Open()
        visit = env.WalkMapReplay.Visits()[1]
        Mock.eq(visit.kills, 20, "20 kills inside")
        Mock.eq(visit.xp, 6000, "6000 XP inside")
        local text = env.WalkMapReplay.VisitFloat(visit.enter)
        Mock.ok(text:find("20 kills", 1, true) and text:find("6,000", 1, true), "the float: " .. text)
        -- Played: the dot stops at the entrance with the banner, the kills are not stacked there.
        env.WalkMapReplay.State().speed = 3
        for _ = 1, 40 do
            env.tick(0.1, 1)
            local banner = env.WalkMapReplay.Banner()
            if banner and banner:IsShown() and banner.text:GetText():find("Deadmines", 1, true) then visit.seen = banner.text:GetText() end
        end
        Mock.ok(visit.seen and visit.seen:find("min", 1, true), "the banner names it with its time: " .. tostring(visit.seen))
        Mock.ok(env.WalkMapReplay.State().t > visit.finish, "played past the dungeon")
        local shown = select(5, env.WalkMapReplay.Drawn())
        Mock.eq(shown, 0, "no pile of red dots at the entrance")
        local bands = 0
        for _, band in ipairs(env.WalkMapReplay.List():GetParent().bar.visits or {}) do if band:IsShown() then bands = bands + 1 end end
        Mock.eq(bands, 1, "a purple stretch on the bar")
        Mock.eq(env.WalkMapReplay.Totals("2026-12-07").kills, 20, "the totals count them")
    end},
    {"Dying in a dungeon and running back: the ghost's way is drawn, and it is back in the same dungeon", function(Mock)
        local env = start(Mock)
        for i = 1, 6 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        local inside = true
        env.IsInInstance = function() if inside then return true, "party" end return false, "none" end
        env.GetInstanceInfo = function() return "The Deadmines", "party" end
        local get = env.C_Map.GetPlayerMapPosition
        env.C_Map.GetPlayerMapPosition = function(id) if inside then return nil end return get(id) end
        env.fire("PLAYER_ENTERING_WORLD")
        env.__clock.seconds = env.__clock.seconds + 600
        env.fire("PLAYER_DEAD")
        -- Released: at the graveyard, a ghost.
        inside = false
        env.UnitIsGhost = function() return true end
        env.__clock.seconds = env.__clock.seconds + 20
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 8 do go(env, 1436, 0.20 + i * 0.02, 0.6, 10) end
        inside = true
        env.UnitIsGhost = function() return false end
        env.fire("PLAYER_ENTERING_WORLD")
        env.__clock.seconds = env.__clock.seconds + 900
        inside = false
        env.fire("PLAYER_ENTERING_WORLD")
        go(env, 1436, 0.37, 0.5, 30)
        env.WalkMapReplay.Open()
        local visits = env.WalkMapReplay.Visits()
        Mock.eq(#visits, 2, "two visits")
        Mock.eq(visits[1].deaths, 1, "the death is in the first")
        Mock.ok(visits[2].back, "the second is back in")
        Mock.ok(env.WalkMapReplay.VisitFloat(visits[1].enter):find("Died", 1, true), "the first's float says you died")
        local ghost = 0
        for _, how in pairs(today(env).m) do if how == "ghost" then ghost = ghost + 1 end end
        Mock.ok(ghost >= 3, "the run back is noted as a ghost")
    end},
    {"Moments: level ups, deaths, dungeons and big sums; picking one jumps just before it", function(Mock)
        local env = start(Mock)
        local xp, lvl = 100, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 1000 end
        env.UnitLevel = function() return lvl end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 5 do go(env, 1436, 0.30 + i * 0.01, 0.5, 60) end
        xp, lvl = 50, 21 env.fire("PLAYER_XP_UPDATE")
        for i = 1, 5 do go(env, 1436, 0.40 + i * 0.01, 0.5, 60) end
        env.fire("PLAYER_DEAD")
        env.fire("MERCHANT_SHOW") env.__money = env.__money + 80000 env.fire("PLAYER_MONEY") env.fire("MERCHANT_CLOSED")
        env.fire("MERCHANT_SHOW") env.__money = env.__money + 300 env.fire("PLAYER_MONEY") env.fire("MERCHANT_CLOSED")
        for i = 1, 5 do go(env, 1436, 0.50 + i * 0.01, 0.5, 60) end
        local moments = env.WalkMapReplay.Moments("2026-12-07")
        Mock.eq(#moments, 3, "level up, death, the big sale (not the small one)")
        Mock.ok(moments[1][2]:find("Level up 21", 1, true), moments[1][2])
        env.WalkMapReplay.Open()
        local panel = env.WalkMapReplay.List():GetParent()
        panel.momentsButton:GetScript("OnClick")(panel.momentsButton)
        Mock.ok(panel.moments:IsShown(), "the list opens")
        local row = panel.moments.rows[2]
        row:GetScript("OnClick")(row)
        Mock.eq(env.WalkMapReplay.State().t, moments[2][1] - 3, "just before the death")
        Mock.ok(not panel.moments:IsShown(), "the list closes")
    end},
    {"Per hour, quest names under Latest, and the week in the day list with the best day", function(Mock)
        local env = start(Mock)
        local xp = 0
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 100000 end
        env.UnitLevel = function() return 20 end
        env.C_QuestLog.GetTitleForQuestID = function(id) return id == 42 and "The Defias Brotherhood" or nil end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 40 do
            go(env, 1436, 0.10 + i * 0.01, 0.5, 60)
            xp = xp + 100 env.fire("PLAYER_XP_UPDATE")
        end
        env.fire("QUEST_COMPLETE")
        env.fire("QUEST_TURNED_IN", 42, 500, 1500)
        env.__money = env.__money + 1500 env.fire("PLAYER_MONEY")
        go(env, 1436, 0.55, 0.5, 30)
        today(env).s = {{10 * 3600, env.__clock.seconds}} -- played all along
        env.WalkMapReplay.Open()
        local state = env.WalkMapReplay.State()
        local _, final = 0, 0
        env.WalkMapReplay.Seek(state.t + 10 ^ 6)
        local rate = env.WalkMapReplay.PerHour("2026-12-07", state.t)
        Mock.ok(rate and math.abs(rate.xp - 6000) < 400, "about 6000 XP an hour: " .. tostring(rate and rate.xp))
        local list = env.WalkMapReplay.List()
        local labels = {}
        for _, row in ipairs(list.rows) do labels[#labels + 1] = row[1]:GetText() or "" end
        Mock.ok(table.concat(labels, "|"):find("XP per hour", 1, true), "an XP per hour row")
        local found
        for _, line in ipairs(list.log) do if (line:GetText() or ""):find("The Defias Brotherhood", 1, true) then found = line:GetText() end end
        Mock.ok(found and found:find("+15", 1, true), "the quest by name with its money: " .. tostring(found))
        -- An older, better day.
        env.WalkMapCharacterSettings.replayDays["2026-12-05"] = {p = {}, e = {{36000, "xp", 1436, 0, 0, 99999}}, m = {}, s = {{36000, 37800}}, g = {}, d = 0}
        env.WalkMapReplay.ToggleDays()
        local days = list:GetParent().days
        local best
        for _, row in ipairs(days.rows) do if row:IsShown() and row.label:GetText():find("most XP", 1, true) then best = row.key end end
        Mock.eq(best, "2026-12-05", "the day with most XP is marked")
        local records = env.WalkMapReplay.Records()
        Mock.ok(records["2026-12-07"] and table.concat(records["2026-12-07"], ","):find("longest", 1, true), "today is the longest")
    end},
    {"Day summary at login and /walkmap day; off in the settings", function(Mock)
        local env = start(Mock)
        local said = {}
        env.WalkMapCore.Say = function(text) said[#said + 1] = text end
        env.WalkMapCharacterSettings.replayDays["2026-12-06"] = {p = {}, e = {{36000, "xp", 1436, 0, 0, 1200}, {36500, "kill", 1436, 0, 0}},
            m = {}, s = {{36000, 39600}}, g = {}, d = 0}
        Mock.ok(env.WalkMapReplay.LoginSummary(), "a line")
        Mock.ok(said[1]:find("Last time", 1, true) and said[1]:find("1:00:00", 1, true) and said[1]:find("1,200 XP", 1, true), said[1])
        today(env).s = {{10 * 3600, 10 * 3600 + 600}}
        env.WalkMapReplay.SayToday()
        Mock.ok(said[2]:find("Today", 1, true), said[2])
        env.WalkMapCharacterSettings.replaySummary = false
        Mock.eq(env.WalkMapReplay.LoginSummary(), false, "off")
    end},
    {"Clean map: WalkMap's icons step aside while the day plays, and come back", function(Mock)
        local env = start(Mock)
        for i = 1, 10 do go(env, 1436, 0.10 + i * 0.01, 0.5, 30) end
        local canvas = env.WalkMapCore.canvas
        local pin = env.CreateFrame("Frame", nil, canvas)
        pin:Show() pin:SetAlpha(1) pin:EnableMouse(true)
        canvas.GetChildren = function() return pin end
        env.WalkMapReplay.Open()
        local panel = env.WalkMapReplay.List():GetParent()
        panel.icons:GetScript("OnClick")(panel.icons)
        Mock.ok(env.WalkMapCharacterSettings.replayClean, "on")
        Mock.eq(pin:GetAlpha(), 0, "the pin fades out (not hidden: no blinking)")
        Mock.ok(not pin:IsMouseEnabled(), "and takes no mouse")
        pin:Hide() pin:Show() pin:SetAlpha(1) -- the map draws again, a quest area sets its alpha
        Mock.eq(pin:GetAlpha(), 0, "faded again at once: no blink")
        Mock.eq(panel.icons.label:GetText(), "Icons off", "the button says so")
        env.WalkMapReplay.Close()
        Mock.eq(pin:GetAlpha(), 1, "back when the player closes")
        Mock.ok(pin:IsMouseEnabled(), "with its mouse")
        env.WalkMapReplay.Open()
        env.tick(0.5, 5)
        Mock.eq(pin:GetAlpha(), 0, "and remembered next time")
    end},
    {"The map's focus icon moves to the player's bottom edge while it is open, and back", function(Mock)
        local env = start(Mock)
        for i = 1, 4 do go(env, 1436, 0.10 + i * 0.01, 0.5, 30) end
        local owner = env.WalkMapCore.frame
        local hint = owner.walkmapFocusHint
        if not hint then
            hint = env.CreateFrame("Frame", nil, owner)
            owner.walkmapFocusHint = hint
        end
        env.WalkMapReplay.Open()
        local panel = env.WalkMapReplay.List():GetParent()
        local point = {hint:GetPoint(1)}
        Mock.eq(point[2], panel, "on the player")
        env.WalkMapReplay.Close()
        point = {hint:GetPoint(1)}
        Mock.eq(point[2], owner, "back on the map")
    end},
    {"A rare (Ghostmaw) is noted by name: a moment, a stop with its name, and the sword", function(Mock)
        local env = start(Mock)
        local files = {}
        env.PlaySoundFile = function(path) files[#files + 1] = path return true, #files end
        env.UnitGUID = function(unit)
            if unit == "player" then return "Player-1-AAA" end
            if unit == "target" then return "Creature-0-1-2-3-3792-0001" end
        end
        env.UnitClassification = function(unit) return unit == "target" and "rareelite" or "normal" end
        env.UnitName = function(unit) return unit == "target" and "Ghostmaw" or "Me" end
        for i = 1, 5 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        env.fire("PARTY_KILL", "Player-1-AAA", "Creature-0-1-2-3-3792-0001")
        for i = 1, 5 do go(env, 1436, 0.40 + i * 0.01, 0.5, 30) end
        local kill
        for _, e in ipairs(today(env).e) do if e[2] == "kill" then kill = e end end
        Mock.eq(kill[7], "rareelite", "its kind")
        Mock.eq(kill[8], "Ghostmaw", "its name")
        local moments = env.WalkMapReplay.Moments("2026-12-07")
        Mock.ok(moments[1] and moments[1][2]:find("Ghostmaw", 1, true) and moments[1][2]:find("Rare elite", 1, true), "a moment: " .. tostring(moments[1] and moments[1][2]))
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        local seen
        for _ = 1, 120 do
            env.tick(0.1, 1)
            local banner = env.WalkMapReplay.Banner()
            if banner and banner:IsShown() and (banner.text:GetText() or ""):find("Ghostmaw", 1, true) then seen = true end
        end
        Mock.ok(seen, "the dot stops with its name")
        local swing = false
        for _, f in ipairs(files) do if f == 567940 then swing = true end end
        Mock.ok(swing, "the sword")
    end},
    {"A quest handed in floats up with its name, XP and money (the money not twice)", function(Mock)
        local env = start(Mock)
        env.C_QuestLog.GetTitleForQuestID = function(id) return id == 7 and "Bloodscalp Ears" or nil end
        for i = 1, 5 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        env.fire("QUEST_COMPLETE")
        env.fire("QUEST_TURNED_IN", 7, 2400, 1500)
        env.__money = env.__money + 1500 env.fire("PLAYER_MONEY")
        for i = 1, 5 do go(env, 1436, 0.40 + i * 0.01, 0.5, 30) end
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        local texts = {}
        for _ = 1, 120 do
            env.tick(0.1, 1)
            for _, f in ipairs(env.WalkMapReplay.Floats()) do
                local label = f.text or f.label or f
                if f.IsShown and f:IsShown() and label.GetText then texts[label:GetText() or ""] = true end
            end
        end
        local quest, alone = nil, false
        for text in pairs(texts) do
            if text:find("Bloodscalp Ears", 1, true) then quest = text end
            if not text:find("Bloodscalp", 1, true) and text:find("+15", 1, true) then alone = true end
        end
        Mock.ok(quest and quest:find("2,400 XP", 1, true) and quest:find("+15", 1, true), "one float: " .. tostring(quest))
        Mock.ok(not alone, "the money not floating on its own too")
    end},
    {"Zoomed in, the map follows the dot while it plays; it never zooms by itself", function(Mock)
        local env = start(Mock)
        for i = 1, 20 do go(env, 1436, 0.20 + i * 0.02, 0.5, 30) end
        env.WalkMapReplay.Open()
        local before = env.WalkMapCore.ZoomIndex()
        local calls = {}
        local real = env.WalkMapCore.FollowReplay
        env.WalkMapCore.FollowReplay = function(x, y) calls[#calls + 1] = x or false return real(x, y) end
        env.tick(1, 10)
        Mock.eq(env.WalkMapCore.ZoomIndex(), before, "no zoom by itself")
        Mock.ok(type(calls[#calls]) == "number" and calls[#calls] > 0.2 and calls[#calls] < 0.7, "follows the dot")
        env.WalkMapCore.Zoom(1)
        env.tick(1, 10)
        Mock.ok(real(0.5, 0.5), "zoomed in: the map moves to the dot")
        env.WalkMapReplay.State().playing = false
        env.tick(0.1, 1)
        Mock.eq(calls[#calls], false, "paused: the map is yours to move")
    end},
    {"Fine items, zones, discoveries, the hearthstone and flights: noted, floating up, epics and discoveries as Moments", function(Mock)
        local env = start(Mock)
        env.LOOT_ITEM_SELF = "You receive loot: %s."
        env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
        env.ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
        local zone = "Stranglethorn Vale"
        env.GetZoneText = function() return zone end
        for i = 1, 3 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:1:0|h[Sword of Tests]|h|r.")
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2:0|h[Linen Cloth]|h|rx2.")
        env.fire("CHAT_MSG_LOOT", "Someone receives loot: |cffa335ee|Hitem:3:0|h[Not Mine]|h|r.")
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:4:0|h[Epic Thing]|h|r.")
        go(env, 1436, 0.34, 0.5, 30)
        env.fire("UI_INFO_MESSAGE", 0, "Discovered Grom'gol Base Camp: 450 experience gained")
        env.fire("CHAT_MSG_SYSTEM", "Discovered Grom'gol Base Camp: 450 experience gained")
        env.fire("ZONE_CHANGED_NEW_AREA")
        zone = "Duskwood" env.fire("ZONE_CHANGED_NEW_AREA")
        env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8690)
        env.WalkMapReplay.Flight("Booty Bay", "Grom'gol")
        for i = 1, 3 do go(env, 1436, 0.40 + i * 0.01, 0.5, 30) end
        local kinds = {}
        for _, e in ipairs(today(env).e) do kinds[#kinds + 1] = e[2] .. (e[7] and (":" .. e[7]) or "") end
        local text = table.concat(kinds, "|")
        Mock.ok(text:find("item:Sword of Tests", 1, true) and text:find("item:Epic Thing", 1, true), "the fine items: " .. text)
        Mock.ok(not text:find("Linen", 1, true) and not text:find("Not Mine", 1, true), "not grey/white, not others'")
        local _, discovers = text:gsub("discover:", "")
        Mock.eq(discovers, 1, "a discovery once")
        Mock.ok(text:find("zone:Stranglethorn Vale|zone:Duskwood", 1, true), "zones, not twice in a row")
        Mock.ok(text:find("hearth", 1, true) and text:find("taxi:Booty Bay", 1, true), "hearthstone and flight")
        local moments = env.WalkMapReplay.Moments("2026-12-07")
        local m = {}
        for _, x in ipairs(moments) do m[#m + 1] = x[2] end
        local mt = table.concat(m, "|")
        Mock.ok(mt:find("Epic Thing", 1, true) and mt:find("Grom'gol Base Camp", 1, true) and not mt:find("Sword of Tests", 1, true), "Moments: " .. mt)
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        local floats = {}
        for _ = 1, 150 do
            env.tick(0.1, 1)
            for _, f in ipairs(env.WalkMapReplay.Floats()) do
                local label = f.text or f.label or f
                if f.IsShown and f:IsShown() and label.GetText then floats[#floats + 1] = label:GetText() or "" end
            end
        end
        local ft = table.concat(floats, "|")
        Mock.ok(ft:find("Booty Bay > Grom'gol", 1, true) and ft:find("Hearthstone", 1, true) and ft:find("Duskwood", 1, true), "floats: " .. ft:sub(1, 300))
    end},
    {"Latest: a flight shows the towns only, and its lines never run into each other", function(Mock)
        local env = start(Mock)
        for i = 1, 3 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        env.WalkMapReplay.Flight("Stormwind, Elwynn", "Booty Bay, Stranglethorn")
        for i = 1, 3 do go(env, 1436, 0.40 + i * 0.01, 0.5, 30) end
        local taxi
        for _, e in ipairs(today(env).e) do if e[2] == "taxi" then taxi = e end end
        Mock.ok(taxi, "the flight is noted")
        Mock.eq(taxi[7], "Stormwind, Elwynn", "the whole name is kept")
        local text = env.WalkMapReplay.SightText(taxi):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        Mock.eq(text, "Stormwind > Booty Bay", "the towns only")
        local plain = {[2] = "taxi", [7] = "Thelsamar", [8] = "Menethil Harbor"}
        Mock.eq(env.WalkMapReplay.SightText(plain):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "Thelsamar > Menethil Harbor", "names without a zone stay")
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        for _ = 1, 40 do env.tick(0.5, 1) end
        local _, _, _, list = env.WalkMapReplay.Panel()
        local shown = {}
        for _, line in ipairs(list.log) do
            Mock.eq(line:CanWordWrap(), false, "one line each")
            shown[#shown + 1] = line:GetText() or ""
        end
        Mock.ok(table.concat(shown, "|"):find("Stormwind > Booty Bay", 1, true), "in Latest: " .. table.concat(shown, "|"))
    end},
    {"The day card: the day's big numbers, no names; opens from the list and closes", function(Mock)
        local env = start(Mock)
        local xp = 0
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 100000 end
        env.UnitLevel = function() return 20 end
        env.UnitGUID = function(unit) return unit == "player" and "Player-1-AAA" or nil end
        env.fire("PLAYER_ENTERING_WORLD")
        for i = 1, 6 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) xp = xp + 500 env.fire("PLAYER_XP_UPDATE") end
        env.fire("PARTY_KILL", "Player-1-AAA", "Creature-0-1-2-3-299-0001")
        today(env).s = {{10 * 3600, 10 * 3600 + 5400}}
        env.WalkMapReplay.Open()
        local list = env.WalkMapReplay.List()
        list.cardButton:GetScript("OnClick")(list.cardButton)
        local card = _G and env.WalkMapReplay.card
        Mock.ok(card and card:IsShown(), "the card shows")
        Mock.eq(card.title:GetText(), "Today", "the day")
        local text = {}
        for _, row in ipairs(card.rows) do text[#text + 1] = (row[1]:GetText() or "") .. "=" .. (row[2]:GetText() or "") end
        local all = table.concat(text, "|")
        Mock.ok(all:find("Time played=1:30:00", 1, true) and all:find("XP gained=3,000", 1, true) and all:find("Kills=1", 1, true), all)
        Mock.ok(not all:find("Anexseus", 1, true), "no names")
        env.WalkMapReplay.ToggleCard()
        Mock.ok(not card:IsShown(), "closes")
    end},
    {"Who killed you, the ghost run, kills by name, top enemies, hunting, XP from kills and quests, kill streak, time per level", function(Mock)
        local env = start(Mock)
        local xp, lvl = 0, 20
        env.UnitXP = function() return xp end
        env.UnitXPMax = function() return 3000 end
        env.UnitLevel = function() return lvl end
        local target = "Creature-0-1-2-3-100-0001"
        env.UnitGUID = function(unit)
            if unit == "player" then return "Player-1-AAA" end
            if unit == "target" then return target end
        end
        env.UnitName = function(unit) if unit == "target" then return target:find("0099") and "Bloodscalp Berserker" or "Wolf" end return "Me" end
        env.UnitCanAttack = function() return true end
        env.UnitClassification = function() return "normal" end
        env.fire("PLAYER_ENTERING_WORLD")
        go(env, 1436, 0.30, 0.5, 30)
        for i = 1, 5 do
            target = "Creature-0-1-2-3-100-000" .. i
            env.fire("PLAYER_TARGET_CHANGED")
            env.__clock.seconds = env.__clock.seconds + 20
            env.fire("PARTY_KILL", "Player-1-AAA", target)
            xp = xp + 100 env.fire("PLAYER_XP_UPDATE")
            go(env, 1436, 0.30 + i * 0.01, 0.5, 1)
        end
        xp, lvl = 200, 21 env.fire("PLAYER_XP_UPDATE")
        target = "Creature-0-1-2-3-0099-0001" env.fire("PLAYER_TARGET_CHANGED")
        env.fire("PLAYER_DEAD")
        local ghost = true
        env.UnitIsDeadOrGhost = function() return ghost end
        env.fire("PLAYER_ALIVE")
        env.tick(134, 2)
        ghost = false
        env.fire("PLAYER_UNGHOST")
        env.fire("QUEST_TURNED_IN", 7, 900, 0)
        for i = 1, 3 do go(env, 1436, 0.40 + i * 0.01, 0.5, 60) end
        xp, lvl = 100, 22 env.fire("PLAYER_XP_UPDATE")
        today(env).s = {{10 * 3600, env.__clock.seconds}}
        local death, revive
        for _, e in ipairs(today(env).e) do
            if e[2] == "death" then death = e end
            if e[2] == "revive" then revive = e end
        end
        Mock.eq(death[8], "Bloodscalp Berserker", "who killed you")
        Mock.eq(revive and revive[8], 134, "the ghost run took 2:14")
        Mock.ok(env.WalkMapReplay.SightText(revive):find("2:14", 1, true), env.WalkMapReplay.SightText(revive))
        local fights = env.WalkMapReplay.Fights("2026-12-07")
        Mock.eq(fights.top[1][1] .. fights.top[1][2], "Wolf5", "top enemy by name")
        Mock.eq(fights.killXP, 500, "XP from kills")
        Mock.eq(fights.questXP, 900, "XP from quests")
        Mock.eq(fights.streak, 5, "kills without dying")
        Mock.eq(env.WalkMapReplay.Hunting("2026-12-07", death[1]), "Wolf", "hunting wolves")
        local moments = env.WalkMapReplay.Moments("2026-12-07")
        local mt = {}
        for _, m in ipairs(moments) do mt[#mt + 1] = m[2] end
        mt = table.concat(mt, "|")
        Mock.ok(mt:find("Died to Bloodscalp Berserker", 1, true), "Moments: " .. mt)
        Mock.ok(mt:find("Level up 22|r |cff9a9a9a(", 1, true), "the level's time: " .. mt)
    end},
    {"Hearthstone with where it goes, and small wins: a spell, a tamed pet, a profession, a standing", function(Mock)
        local env = start(Mock)
        env.GetBindLocation = function() return "Booty Bay" end
        env.SKILL_RANK_UP = "Your skill in %s has increased to %d."
        env.FACTION_STANDING_CHANGED = "You are now %s with %s."
        env.GetSpellInfo = function(id) return id == 133 and "Fireball" or nil end
        go(env, 1436, 0.30, 0.5, 30)
        env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8690)
        env.fire("LEARNED_SPELL_IN_TAB", 133)
        env.fire("CHAT_MSG_SKILL", "Your skill in Herbalism has increased to 74.")
        env.fire("CHAT_MSG_SKILL", "Your skill in Herbalism has increased to 75.")
        env.fire("CHAT_MSG_SYSTEM", "You are now Friendly with Booty Bay.")
        env.fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "You are now Friendly with Booty Bay.")
        env.UnitName = function(unit) return unit == "pet" and "Broken Tooth" or "Me" end
        env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 1515)
        env.tick(2, 4)
        local texts = {}
        for _, e in ipairs(today(env).e) do local t = env.WalkMapReplay.SightText(e) if t then texts[#texts + 1] = t end end
        local all = table.concat(texts, "|")
        Mock.ok(all:find("Hearthstone > Booty Bay", 1, true), all)
        Mock.ok(all:find("Learned: Fireball", 1, true) and all:find("Herbalism 75", 1, true) and not all:find("Herbalism 74", 1, true), all)
        local _, standings = all:gsub("Friendly: Booty Bay", "")
        Mock.eq(standings, 1, "the standing once")
        Mock.ok(all:find("Tamed: Broken Tooth", 1, true), "the pet")
    end},
    {"Money at the auction house plays the auction house's window sound", function(Mock)
        local env = start(Mock)
        local kits = {}
        env.PlaySound = function(kit) kits[#kits + 1] = kit return true, #kits end
        for i = 1, 3 do go(env, 1436, 0.30 + i * 0.01, 0.5, 30) end
        env.fire("AUCTION_HOUSE_SHOW") env.__money = env.__money - 5000 env.fire("PLAYER_MONEY") env.fire("AUCTION_HOUSE_CLOSED")
        for i = 1, 3 do go(env, 1436, 0.40 + i * 0.01, 0.5, 30) end
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        for _ = 1, 80 do env.tick(0.1, 1) end
        local auction = false
        for _, kit in ipairs(kits) do if kit == 5274 then auction = true end end
        Mock.ok(auction, "AuctionWindowOpen")
    end},
    {"Fishing: catches are noted with the bobber's sound, counted by fish; repairs, spells, discoveries and epics have their sounds", function(Mock)
        local env = start(Mock)
        env.LOOT_ITEM_SELF = "You receive loot: %s."
        env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
        env.ERR_ZONE_EXPLORED = "Discovered: %s"
        env.GetSpellInfo = function() return "Fireball" end
        local fishing = false
        env.IsFishingLoot = function() return fishing end
        local files, kits = {}, {}
        env.PlaySoundFile = function(path) files[#files + 1] = path return true, #files end
        env.PlaySound = function(kit) kits[#kits + 1] = kit return true, #kits end
        go(env, 1436, 0.30, 0.5, 30)
        local function catch(link)
            fishing = true
            env.fire("LOOT_OPENED")
            env.fire("CHAT_MSG_LOOT", "You receive loot: " .. link .. ".")
            env.fire("LOOT_CLOSED")
            fishing = false
            env.tick(3, 3)
        end
        catch("|cffffffff|Hitem:6291:0|h[Raw Brilliant Smallfish]|h|r")
        catch("|cffffffff|Hitem:6291:0|h[Raw Brilliant Smallfish]|h|r")
        catch("|cffffffff|Hitem:6303:0|h[Raw Slitherskin Mackerel]|h|r")
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589:0|h[Linen Cloth]|h|r.") -- not fishing
        env.fire("MERCHANT_SHOW") env.RepairAllItems() env.__money = env.__money - 300 env.fire("PLAYER_MONEY") env.fire("MERCHANT_CLOSED")
        env.fire("LEARNED_SPELL_IN_TAB", 133)
        env.fire("UI_INFO_MESSAGE", 0, "Discovered: Lake Nazferiti")
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:4:0|h[Epic Thing]|h|r.")
        for i = 1, 4 do go(env, 1436, 0.31 + i * 0.01, 0.5, 30) end
        local total, list = env.WalkMapReplay.Fish("2026-12-07")
        Mock.eq(total, 3, "three fish, not the cloth")
        Mock.eq(list[1][1] .. list[1][2], "Raw Brilliant Smallfish2", "most caught")
        local repair
        for _, e in ipairs(today(env).e) do if e[2] == "repair" then repair = e end end
        Mock.eq(repair and repair[6], -300, "the repair, as a repair")
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        for _ = 1, 120 do env.tick(0.1, 1) end
        local bobber = 0
        for _, f in ipairs(files) do if f == 569285 or f == 568970 or f == 569044 then bobber = bobber + 1 end end
        Mock.ok(bobber >= 1, "the bobber's sound")
        local seen = {}
        for _, kit in ipairs(kits) do seen[kit] = true end
        Mock.ok(seen[7994] and seen[829] and seen[844] and seen[31578], "repair, spellbook, discovery, epic sounds")
        local facts = env.WalkMapReplay.CardFacts("2026-12-07")
        local text = {}
        for _, f in ipairs(facts) do text[#text + 1] = f[1] .. "=" .. f[2] end
        Mock.ok(table.concat(text, "|"):find("Fish caught=3", 1, true), table.concat(text, "|"))
    end},
    {"Herbalism, mining and skinning: gathered by kind, each with its own sound, counted", function(Mock)
        local env = start(Mock)
        env.LOOT_ITEM_SELF = "You receive loot: %s."
        env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
        local names = {[2366] = "Herb Gathering", [2575] = "Mining", [8613] = "Skinning", [2368] = "Herb Gathering"}
        env.GetSpellInfo = function(id) return names[id] end
        local files = {}
        env.PlaySoundFile = function(path) files[#files + 1] = path return true, #files end
        go(env, 1436, 0.30, 0.5, 30)
        local function gather(spell, link)
            env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", spell)
            env.fire("LOOT_OPENED")
            env.fire("CHAT_MSG_LOOT", "You receive loot: " .. link)
            env.fire("LOOT_CLOSED")
            env.tick(3, 3)
        end
        gather(2368, "|cffffffff|Hitem:765:0|h[Silverleaf]|h|rx2.") -- another rank
        gather(2366, "|cffffffff|Hitem:2447:0|h[Peacebloom]|h|r.")
        gather(2575, "|cffffffff|Hitem:2770:0|h[Copper Ore]|h|rx3.")
        gather(8613, "|cffffffff|Hitem:2318:0|h[Light Leather]|h|r.")
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589:0|h[Linen Cloth]|h|r.") -- not gathered
        for i = 1, 4 do go(env, 1436, 0.31 + i * 0.01, 0.5, 30) end
        local totals, most = env.WalkMapReplay.Gathered("2026-12-07")
        Mock.eq(totals.herb, 3, "herbs")
        Mock.eq(totals.ore, 3, "ore")
        Mock.eq(totals.skin, 1, "skins")
        Mock.eq(most.herb[1], "Silverleaf", "the herb gathered most")
        env.WalkMapReplay.Open()
        env.WalkMapReplay.State().speed = 1
        for _ = 1, 120 do env.tick(0.1, 1) end
        local seen = {}
        for _, f in ipairs(files) do
            for name, list in pairs(env.WalkMapReplay.GAME_FILES) do
                for _, id in ipairs(list) do if f == id then seen[name] = true end end
            end
        end
        Mock.ok(seen.Herb and seen.Ore and seen.Skin, "a sound for each")
    end},
    {"A full day (records, fish, herbs, ore, skins, top enemies): the list grows, no error", function(Mock)
        local env = start(Mock)
        env.LOOT_ITEM_SELF = "You receive loot: %s."
        local names = {[2366] = "Herb Gathering", [2575] = "Mining", [8613] = "Skinning"}
        env.GetSpellInfo = function(id) return names[id] end
        local fishing = false
        env.IsFishingLoot = function() return fishing end
        env.UnitGUID = function(unit) if unit == "player" then return "Player-1-AAA" end if unit == "target" then return env.__target end end
        env.UnitName = function(unit) return unit == "target" and env.__targetName or "Me" end
        go(env, 1436, 0.30, 0.5, 30)
        for i = 1, 3 do
            env.__target, env.__targetName = "Creature-0-1-2-3-1-000" .. i, "Enemy " .. i
            env.fire("PLAYER_TARGET_CHANGED")
            env.fire("PARTY_KILL", "Player-1-AAA", env.__target)
        end
        for _, spell in ipairs({2366, 2575, 8613}) do
            env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "C", spell)
            env.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:1:0|h[Thing]|h|r.")
            env.tick(11, 2)
        end
        fishing = true env.fire("LOOT_OPENED") env.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2:0|h[Fish]|h|r.") env.fire("LOOT_CLOSED") fishing = false
        env.tick(3, 2)
        for i = 1, 30 do go(env, 1436, 0.31 + i * 0.005, 0.5, 30) end
        today(env).s = {{10 * 3600, env.__clock.seconds}}
        env.WalkMapCharacterSettings.replayDays["2026-12-05"] = {p = {}, e = {}, m = {}, s = {{36000, 36060}}, g = {}, d = 0}
        env.WalkMapReplay.Open()
        local ok, err = pcall(function()
            env.WalkMapReplay.Seek(10 ^ 7)
            env.tick(1, 5)
        end)
        Mock.ok(ok, "no error: " .. tostring(err))
        local list = env.WalkMapReplay.List()
        local count = 0
        for _, row in ipairs(list.rows) do if (row[1]:GetText() or "") ~= "" then count = count + 1 end end
        Mock.ok(count >= 15, "all rows shown: " .. count)
    end},
    {"Forever's item links (|cnIQ): fine items by quality; herbs and ore by the item's kind without the spell", function(Mock)
        local env = start(Mock)
        env.LOOT_ITEM_SELF = "You receive loot: %s."
        env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
        local kinds = {["item:2447:0"] = {7, 9}, ["item:2770:0"] = {7, 7}, ["item:2589:0"] = {7, 5}}
        env.C_Item = env.C_Item or {}
        env.C_Item.GetItemInfoInstant = function(item)
            local k = kinds[item]
            if k then return 1, "Tradeskill", "x", "", 0, k[1], k[2] end
            return 1, "Weapon", "x", "", 0, 2, 0
        end
        go(env, 1436, 0.30, 0.5, 30)
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ3:|Hitem:9:0|h[Blue Sword]|h|r.")
        env.tick(2, 2)
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2447:0|h[Peacebloom]|h|rx2.")
        env.tick(2, 2)
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2770:0|h[Copper Ore]|h|r.")
        env.tick(2, 2)
        env.fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2589:0|h[Linen Cloth]|h|r.")
        go(env, 1436, 0.31, 0.5, 30)
        local got = {}
        for _, e in ipairs(today(env).e) do
            if e[2] == "item" or e[2] == "gather" then got[#got + 1] = e[2] .. ":" .. tostring(e[7]) .. ":" .. tostring(e[8]) .. ":" .. tostring(e[9]) end
        end
        local text = table.concat(got, "|")
        Mock.ok(text:find("item:Blue Sword:3", 1, true), text)
        Mock.ok(text:find("gather:Peacebloom:2:herb", 1, true) and text:find("gather:Copper Ore:1:ore", 1, true), text)
        Mock.ok(not text:find("Linen", 1, true), "cloth is not gathered")
    end},
}
