-- WalkMap_Crossings.lua + WalkMap_Learn.lua: arrows only where someone walked across.
local function start(Mock)
    local env = Mock.new({playerMap = 1436})
    env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    local infos = {
        [1415] = {mapID = 1415, name = "Eastern Kingdoms", mapType = 2, parentMapID = 947},
        [1436] = {mapID = 1436, name = "Westfall", mapType = 3, parentMapID = 1415},
        [1431] = {mapID = 1431, name = "Duskwood", mapType = 3, parentMapID = 1415},
        [1429] = {mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415},
    }
    env.C_Map.GetMapInfo = function(id) return infos[id] end
    -- The learning tests start without ForeverDB.net's data.
    env.realForeverDB = env.WalkMapForeverDB
    env.WalkMapForeverDB = {crossings = {}, docks = {}}
    env.C_Map.GetMapRectOnMap = function(id, on)
        if id == 1436 and on == 1415 then return 0.2, 0.4, 0.6, 0.8 end
    end
    return env
end
local function walk(env, from, x1, y1, x2, y2, to, x3, y3)
    local samples = {}
    -- Two steps on the old map, then the first on the new one.
    env.WalkMapLearn.Crossed({map = from, x = x1, y = y1}, {map = from, x = x2, y = y2}, {map = to, x = x3, y = y3})
end
return {
    {"Walking across learns an arrow on both maps, nothing else", function(Mock)
        local env = start(Mock)
        Mock.eq(#env.WalkMapCrossings.For(1436), 0, "nothing before walking")
        -- East out of Westfall into Duskwood at (98, 50).
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        local list = env.WalkMapCrossings.For(1436)
        Mock.eq(#list, 1, "one arrow on Westfall")
        Mock.eq(list[1][2], "Duskwood", "to Duskwood")
        Mock.ok(math.abs(list[1][3] - 0.98) < 0.001 and math.abs(list[1][5]) < 0.01, "at the east edge pointing east")
        local back = env.WalkMapCrossings.For(1431)
        Mock.eq(back[1] and back[1][2], "Westfall", "and back on Duskwood")
        Mock.ok(math.abs(math.abs(back[1][5]) - math.pi) < 0.01, "pointing west")
        -- The same path again: still one arrow.
        walk(env, 1436, 96, 51, 98, 51, 1431, 2, 41)
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "same path merged")
        Mock.eq(env.WalkMapSettings.learnedCrossings[1].count, 2, "counted")
        -- A continent or a non-zone map: no arrow.
        walk(env, 1436, 50, 2, 50, 1, 1415, 50, 50)
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "no arrow to the continent")
    end},
    {"Flying across learns nothing", function(Mock)
        local env = start(Mock)
        env.IsFlying = function() return true end
        local pos = {1436, 0.97, 0.5}
        env.C_Map.GetBestMapForUnit = function() return pos[1] end
        env.C_Map.GetPlayerMapPosition = function() return {x = pos[2], y = pos[3], GetXY = function(self) return self.x, self.y end} end
        do
            env.WalkMapLearn.SampleNow(); pos[2] = 0.98; env.WalkMapLearn.SampleNow()
            pos[1], pos[2] = 1431, 0.02; env.WalkMapLearn.SampleNow()
        end
        Mock.eq(#env.WalkMapCrossings.For(1436), 0, "no arrow from the air")
        -- The same steps on the ground do learn it.
        env.IsFlying = function() return false end
        pos[1], pos[2] = 1436, 0.97; env.WalkMapLearn.SampleNow(); pos[2] = 0.98; env.WalkMapLearn.SampleNow()
        pos[1], pos[2] = 1431, 0.02; env.WalkMapLearn.SampleNow()
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "arrow on foot")
    end},
    {"Clicking an arrow opens that zone; turned off: none", function(Mock)
        local env = start(Mock)
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        local chosen
        env.WalkMapMaps.Choose = function(id) chosen = id return true end
        env.WalkMapCrossings.Refresh(1436)
        local first = env.WalkMapCrossings.Pins()[1]
        Mock.ok(first and first:IsShown(), "an arrow")
        first:GetScript("OnClick")(first, "LeftButton")
        Mock.eq(chosen, 1431, "Duskwood opened")
        -- The mouse wheel turns it, 15 degrees a notch, and it stays turned.
        local before = env.WalkMapSettings.learnedCrossings[1].angle
        first:GetScript("OnMouseWheel")(first, 1)
        Mock.ok(math.abs(env.WalkMapSettings.learnedCrossings[1].angle - before - math.pi / 12) < 0.01, "turned")
        first.walkmapTurn(-1)
        Mock.ok(math.abs(env.WalkMapSettings.learnedCrossings[1].angle - before) < 0.01, "and back (LB/RB)")
        env.WalkMapCharacterSettings.zoneCrossings = false
        env.WalkMapCrossings.SettingChanged()
        env.WalkMapCrossings.Refresh(1436)
        Mock.ok(not first:IsShown(), "hidden when off")
    end},
    {"Dragging moves an arrow, walking again keeps one; Shift-click hides it", function(Mock)
        local env = start(Mock)
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        env.WalkMapCrossings.Refresh(1436)
        local pin = env.WalkMapCrossings.Pins()[1]
        env.WalkMapCrossings.MoveArrow(pin, 0.9, 0.6)
        local list = env.WalkMapCrossings.For(1436)
        Mock.ok(math.abs(list[1][3] - 0.9) < 0.001 and math.abs(list[1][4] - 0.6) < 0.001, "moved")
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "still one arrow after walking it again")
        Mock.ok(env.WalkMapLearn.Encode("C", env.WalkMapSettings.learnedCrossings[1]):find("98.00;50.00", 1, true),
            "shares where it was learned")
        -- Right-click is the map's (a level up); Shift-click hides.
        local up = 0
        env.WalkMapExtras.MapRightClick = function() up = up + 1 end
        pin:GetScript("OnClick")(pin, "RightButton")
        Mock.eq(up, 1, "right-click goes to the map")
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "not hidden by right-click")
        env.IsShiftKeyDown = function() return true end
        pin:GetScript("OnClick")(pin, "LeftButton")
        env.IsShiftKeyDown = function() return false end
        -- With a controller: X on the selected marker.
        walk(env, 1436, 96, 30, 98, 30, 1431, 2, 20)
        env.WalkMapCrossings.Refresh(1436)
        local other = env.WalkMapCrossings.Pins()[1]
        other:GetScript("OnMouseDown")(other, "WalkMapHide")
        Mock.eq(#env.WalkMapCrossings.For(1436), 0, "hidden with X")
        Mock.eq(#env.WalkMapCrossings.For(1436), 0, "hidden")
        Mock.ok(not pin:IsShown(), "arrow gone")
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        Mock.eq(#env.WalkMapCrossings.For(1436), 0, "stays hidden")
    end},
    {"Boat: nothing learned, even with no position at sea", function(Mock)
        local env = start(Mock)
        env.infosExtra = true
        local infos = {
            [1415] = {mapID = 1415, name = "Eastern Kingdoms", mapType = 2, parentMapID = 947},
            [1414] = {mapID = 1414, name = "Kalimdor", mapType = 2, parentMapID = 947},
            [1453] = {mapID = 1453, name = "Stormwind City", mapType = 3, parentMapID = 1415},
            [1439] = {mapID = 1439, name = "Darkshore", mapType = 3, parentMapID = 1414},
        }
        env.C_Map.GetMapInfo = function(id) return infos[id] end
        local pos = {1453, 0.2, 0.6}
        env.GetUnitSpeed = function() return pos.speed or 0 end
        env.C_Map.GetBestMapForUnit = function() return pos[1] end
        env.C_Map.GetPlayerMapPosition = function()
            if not pos[2] then return nil end
            return {x = pos[2], y = pos[3], GetXY = function(self) return self.x, self.y end}
        end
        local function at(map, x, y, speed) pos[1], pos[2], pos[3], pos.speed = map, x, y, speed
            env.__time = (env.__time or 0) + 0.5; env.WalkMapLearn.SampleNow() end
        at(1453, 0.20, 0.60, 7)      -- walking on the pier
        at(1453, 0.21, 0.60, 0)      -- standing on the boat
        at(1453, 0.22, 0.61, 0)      -- it sails
        at(1453, 0.25, 0.63, 0)
        pos[1], pos[2] = 1415, nil   -- at sea: no zone position
        env.WalkMapLearn.LeavingWorld()
        pos[1] = 1414
        env.__time = env.__time + 30
        env.WalkMapLearn.EnteringWorld(false, false)
        at(1439, 0.30, 0.40, 0)      -- docking in Auberdine
        at(1439, 0.31, 0.41, 0)
        at(1439, 0.31, 0.41, 7)      -- walking off
        local names = {}
        for _, p in ipairs(env.WalkMapSettings.learnedPortals or {}) do names[#names + 1] = p.map .. ":" .. p.name end
        table.sort(names)
        Mock.eq(table.concat(names, ", "), "", "docks come from ForeverDB.net")
    end},
    {"On by default; turned off: nothing learned or shown", function(Mock)
        local env = Mock.new({playerMap = 1436})
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {})
        env.fire("PLAYER_LOGIN")
        Mock.eq(env.WalkMapCharacterSettings.zoneCrossings, true, "on")
        env.WalkMapCharacterSettings.zoneCrossings = false
        env.WalkMapLearn.Crossed({map = 1436, x = 96, y = 50}, {map = 1436, x = 98, y = 50}, {map = 1431, x = 2, y = 40})
        Mock.eq(#(env.WalkMapSettings.learnedCrossings or {}), 0, "nothing learned")
    end},
    {"Share and receive switches", function(Mock)
        local env = start(Mock)
        local sent = {}
        env.C_ChatInfo = {SendAddonMessage = function(_, text) sent[#sent + 1] = text end}
        env.IsInGuild = function() return true end
        env.WalkMapCharacterSettings.crossingShare = false
        walk(env, 1436, 96, 50, 98, 50, 1431, 2, 40)
        env.tick(40, 80)
        local crossing = 0
        for _, text in ipairs(sent) do if text:find("^C1;") then crossing = crossing + 1 end end
        Mock.eq(crossing, 0, "not shared")
        env.WalkMapCharacterSettings.crossingReceive = false
        env.WalkMapLearn.Heard("C1;1436;50.00;2.00;1429;1.50", "GUILD", "Someone-Realm")
        Mock.eq(#env.WalkMapSettings.learnedCrossings, 2, "nothing taken in")
        env.WalkMapCharacterSettings.crossingReceive = true
        env.WalkMapLearn.Heard("C1;1436;50.00;2.00;1429;1.50", "GUILD", "Someone-Realm")
        Mock.eq(#env.WalkMapSettings.learnedCrossings, 3, "taken in")
        env.WalkMapCharacterSettings.crossingReceive = false
        Mock.eq(#env.WalkMapCrossings.For(1436), 1, "others' arrows hidden while not receiving")
    end},
    {"ForeverDB.net's docks, entrances and levels", function(Mock)
        local env = start(Mock)
        local real = env.realForeverDB
        Mock.ok(real.crossings == nil, "no arrows from ForeverDB")
        Mock.ok(real.docks[1453] and real.docks[1453][1][3] == "Boat to Auberdine", "Stormwind's boat")
        Mock.ok(real.entrances[1421] and real.entrances[1421][2][3] == "City of Dalaran", "Dalaran's entrance")
        env.WalkMapForeverDB = real
        local low, high = env.WalkMapMaps.LevelRange(2548)
        Mock.eq(low .. "-" .. high, "38-42", "Riverglades' levels")
        Mock.eq(select(1, env.WalkMapExtras.ZoneLevelRange("The Riverglades")), 38, "and by name")
        env.WalkMapForeverDB = {docks = {[1453] = {{21.8, 56.9, "Boat to Auberdine", "A", 51}}}}
        env.WalkMapSettings.learnedPortals = {{kind = "transport", map = 1453, x = 22, y = 57, name = "To Darkshore"}}
        env.WalkMapData = env.WalkMapData or {}
        env.WalkMapData.services = {[1453] = {{22.5, 57.5, "Dockmaster", "A", "transport", "", "", nil}}}
        env.WalkMapLearn.Merge()
        local found, other = 0, 0
        for _, entry in ipairs(env.WalkMapData.services[1453] or {}) do
            if entry[5] == "transport" then
                if entry[3] == "Boat to Auberdine" then found = found + 1 else other = other + 1 end
            end
        end
        Mock.eq(found, 1, "the dock")
        Mock.eq(other, 0, "no learned copy, no dockmaster beside it")
    end},
    {"A dock opens the map where it lands; an entrance opens the dungeon's map", function(Mock)
        local env = start(Mock)
        env.WalkMapForeverDB = {docks = {[1434] = {{25.7, 73.1, "Boat to Ratchet", "AH", 104, 1413}}},
            entrances = {[1436] = {{38.2, 77.5, "Deadmines", 36}, {50, 50, "Molten Core (raid)", 409}}}}
        env.WalkMapData = env.WalkMapData or {}
        env.WalkMapData.services = {}
        env.WalkMapLearn.Merge()
        local dock = env.WalkMapData.services[1434][1]
        Mock.eq(dock[9] and dock[9][2], 1413, "the Barrens")
        local entries = env.WalkMapData.services[1436]
        Mock.eq(entries[1][9][1] .. ":" .. tostring(entries[1][9][2]), "dungeon:36", "Deadmines")
        Mock.ok(env.WalkMapDungeons.MapFor(36), "WalkMap has its map")
        Mock.eq(env.WalkMapDungeons.MapFor(nil, "The Deadmines"), env.WalkMapDungeons.MapFor(36), "by name too")
        Mock.eq(env.WalkMapDungeons.MapFor(409, "Molten Core (raid)"), nil, "no map: nothing to open")
        local chosen
        env.WalkMapMaps.Choose = function(id) chosen = id return true end
        env.WalkMapExtras.OpenPinTarget({opensMap = 1413})
        Mock.eq(chosen, 1413, "opened")
    end},
    {"A crossing heard from the guild is kept and marked shared", function(Mock)
        local env = start(Mock)
        local ok = env.WalkMapLearn.Heard and env.WalkMapLearn.Heard("C1;1436;98.00;50.00;1431;0.00", "GUILD", "Someone-Realm")
        local list = env.WalkMapCrossings.For(1436)
        Mock.eq(list[1] and list[1][2], "Duskwood", "learned from the guild")
        Mock.ok(env.WalkMapSettings.learnedCrossings[1].shared, "marked shared")
    end},
}
