-- WalkMap_Crossings.lua: arrows to neighbouring zones, clickable.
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
    env.C_Map.GetMapRectOnMap = function(id, on)
        if id == 1436 and on == 1415 then return 0.2, 0.4, 0.6, 0.8 end
    end
    -- Westfall is x 0.2-0.35 on the continent; Duskwood east of it, Elwynn north-east.
    env.C_Map.GetMapInfoAtPosition = function(_, x, y)
        if x < 0.35 then return infos[1436] end
        if y < 0.65 then return infos[1429] end
        return infos[1431]
    end
    return env
end
return {
    {"Neighbours are found where they meet the zone", function(Mock)
        local env = start(Mock)
        local list = env.WalkMapCrossings.For(1436)
        local names = {}
        for _, entry in ipairs(list) do names[#names + 1] = entry[2] end
        Mock.eq(table.concat(names, ", "), "Duskwood, Elwynn Forest", "both neighbours")
        local dusk = list[1]
        Mock.ok(dusk[3] > 0.7 and dusk[4] > 0.25, "Duskwood's arrow at the east edge: " .. dusk[3] .. ", " .. dusk[4])
    end},
    {"Clicking an arrow opens that zone; turned off: none", function(Mock)
        local env = start(Mock)
        local chosen
        env.WalkMapMaps.Choose = function(id) chosen = id return true end
        env.WalkMapCrossings.Refresh(1436)
        local first = env.WalkMapCrossings.Pins()[1]
        Mock.ok(first and first:IsShown(), "an arrow")
        first:GetScript("OnClick")(first, "LeftButton")
        Mock.eq(chosen, 1431, "Duskwood opened")
        env.WalkMapCharacterSettings.zoneCrossings = false
        env.WalkMapCrossings.SettingChanged()
        env.WalkMapCrossings.Refresh(1436)
        Mock.ok(not first:IsShown(), "hidden when off")
    end},
}
