-- WalkMap_AddonPins.lua: markers other addons add through the shared
-- HereBeDragons-Pins library show on WalkMap's map; Questie's do not.
local function icon(env, file)
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(18, 18)
    local texture = frame:CreateTexture()
    texture:SetTexture(file)
    texture.GetObjectType = function() return "Texture" end
    frame.GetRegions = function() return texture end
    return frame
end
local function start(Mock, char)
    local env = Mock.new({playerMap = 1436})
    local libs = {}
    env.LibStub = {GetLibrary = function(_, name) return libs[name] end}
    -- World coordinates are the zone's 0-1 coordinates here, on map 1436 only.
    libs["HereBeDragons-2.0"] = {GetZoneCoordinatesFromWorldInstance = function(_, x, y, _, mapID)
        if mapID == 1436 then return x, y end
    end}
    local pins = {worldmapPins = {}, worldmapPinRegistry = {}}
    libs["HereBeDragons-Pins-2.0"] = pins
    local tomtom, questie = icon(env, "Interface\\TomTom\\Arrow"), icon(env, "Interface\\Questie\\Complete")
    tomtom:SetScript("OnEnter", function(self)
        env.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        env.GameTooltip:SetText("TomTom waypoint")
        env.GameTooltip:Show()
    end)
    pins.worldmapPinRegistry[{name = "TomTom"}] = {[tomtom] = true}
    pins.worldmapPinRegistry["Questie"] = {[questie] = true}
    pins.worldmapPins[tomtom] = {x = 0.4, y = 0.5, uiMapID = 1436, instanceID = 0, worldMapShowFlag = 0}
    pins.worldmapPins[questie] = {x = 0.6, y = 0.5, uiMapID = 1436, instanceID = 0, worldMapShowFlag = 0}
    env.loadAddon({welcomeSeen = true, newsSeen = "1.14.24"}, char or {})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(1, 5)
    return env, pins, tomtom
end
local function shown(env)
    local list = {}
    for _, pin in ipairs(env.WalkMapAddonPins.Pins()) do
        if pin:IsShown() then list[#list + 1] = pin end
    end
    return list
end

return {
    {"TomTom's marker shows on the map; Questie's is left out", function(Mock)
        local env = start(Mock)
        env.WalkMapAddonPins.Refresh(1436, true)
        local list = shown(env)
        Mock.eq(#list, 1, "one marker")
        Mock.eq(list[1].addonName, "TomTom", "from TomTom")
        Mock.eq(list[1].texture:GetTexture(), "Interface\\TomTom\\Arrow", "its own icon")
        Mock.eq(list[1].mapPercentX, 0.4, "where it is")
        list[1]:GetScript("OnEnter")(list[1])
        Mock.eq(env.GameTooltip:GetText(), "TomTom waypoint", "TomTom's own tooltip")
    end},
    {"Not on another map, and nothing when turned off", function(Mock)
        local env = start(Mock)
        env.WalkMapAddonPins.Refresh(1429, true)
        Mock.eq(#shown(env), 0, "another zone: none")
        local off = start(Mock, {addonPins = false})
        off.WalkMapAddonPins.Refresh(1436, true)
        Mock.eq(#shown(off), 0, "turned off: none")
    end},
    {"A zone's marker shows on a continent only when the addon asks for it", function(Mock)
        local env = start(Mock)
        local data = {x = 0.5, y = 0.5, uiMapID = 1429, worldMapShowFlag = 0}
        env.C_Map.GetMapInfo = function(id)
            return {mapID = id, mapType = id == 1415 and 2 or 3, parentMapID = id == 1429 and 1415 or 0}
        end
        local hbd = {GetZoneCoordinatesFromWorldInstance = function() return 0.3, 0.3 end}
        Mock.eq(env.WalkMapAddonPins.Place(data, 1415, hbd), nil, "flag 0: not on the continent")
        data.worldMapShowFlag = 2
        Mock.eq(env.WalkMapAddonPins.Place(data, 1415, hbd), 0.3, "continent flag: shown")
        data.worldMapShowFlag = -1
        Mock.eq(env.WalkMapAddonPins.Place(data, 1415, hbd), nil, "current map only")
    end},
}
