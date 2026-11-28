-- The game's minimap arrows (tracked quest, corpse) are hidden by giving
-- them an empty texture; turning it off waits for a reload.
return {
    {"Game minimap arrows hidden at login, left alone when turned off", function(Mock)
        local env = Mock.new({playerMap = 1436})
        local set = {}
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.22"}, {})
        for _, method in ipairs({"SetPOIArrowTexture", "SetStaticPOIArrowTexture", "SetCorpsePOIArrowTexture"}) do
            env.Minimap[method] = function(_, file) set[method] = file end
        end
        env.fire("PLAYER_LOGIN")
        env.fire("PLAYER_ENTERING_WORLD")
        Mock.ok(tostring(set.SetPOIArrowTexture):find("empty", 1, true), "quest arrow hidden")
        Mock.ok(tostring(set.SetCorpsePOIArrowTexture):find("empty", 1, true), "corpse arrow hidden")
        local off = Mock.new({playerMap = 1436})
        local touched = false
        off.loadAddon({welcomeSeen = true, newsSeen = "1.14.22"}, {hideGameArrows = false})
        off.Minimap.SetPOIArrowTexture = function() touched = true end
        off.fire("PLAYER_ENTERING_WORLD")
        Mock.ok(not touched, "turned off: the game's arrows stay")
    end},
}
