-- The game's minimap arrows (tracked quest, corpse) are hidden by giving
-- them an empty texture; turning it off waits for a reload.
return {
    {"Game minimap arrows hidden at login, left alone when turned off", function(Mock)
        local env = Mock.new({playerMap = 1436})
        local set = {}
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {})
        for _, method in ipairs({"SetPOIArrowTexture", "SetStaticPOIArrowTexture", "SetCorpsePOIArrowTexture"}) do
            env.Minimap[method] = function(_, file) set[method] = file end
        end
        env.fire("PLAYER_LOGIN")
        env.fire("PLAYER_ENTERING_WORLD")
        Mock.ok(tostring(set.SetPOIArrowTexture):find("empty", 1, true), "quest arrow hidden")
        Mock.ok(tostring(set.SetCorpsePOIArrowTexture):find("empty", 1, true), "corpse arrow hidden")
        local off = Mock.new({playerMap = 1436})
        local touched = false
        off.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {hideGameArrows = false})
        off.Minimap.SetPOIArrowTexture = function() touched = true end
        off.fire("PLAYER_ENTERING_WORLD")
        Mock.ok(not touched, "turned off: the game's arrows stay")
    end},
    {"Hide the game's quest arrow: questPOI off, the earlier value back when turned off", function(Mock)
        local env = Mock.new({playerMap = 1436})
        env.__cvars.questPOI = "1"
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {useGameMapKeys = false})
        env.fire("PLAYER_ENTERING_WORLD")
        Mock.eq(env.__cvars.questPOI, "1", "game map and log in use: untouched")
        env.WalkMapCharacterSettings.hideQuestPOI = true
        env.WalkMapExtras.ApplyQuestPOI()
        Mock.eq(env.__cvars.questPOI, "0", "turned on: the game's objectives off")
        Mock.eq(env.WalkMapSettings.questPOIBefore, "1", "earlier value kept")
        env.WalkMapCharacterSettings.hideQuestPOI = false
        env.WalkMapExtras.ApplyQuestPOI()
        Mock.eq(env.__cvars.questPOI, "1", "turned off: back")
        Mock.eq(env.WalkMapSettings.questPOIBefore, nil, "nothing kept")
    end},
    {"WalkMap replacing map and quest log hides the arrow by default; a choice of one's own wins", function(Mock)
        local env = Mock.new({playerMap = 1436})
        env.__cvars.questPOI = "1"
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {useGameMapKeys = true, wheelOpensQuestLog = true})
        env.fire("PLAYER_ENTERING_WORLD")
        Mock.eq(env.__cvars.questPOI, "0", "replacing both: hidden")
        local mine = Mock.new({playerMap = 1436})
        mine.__cvars.questPOI = "1"
        mine.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"},
            {useGameMapKeys = true, wheelOpensQuestLog = true, hideQuestPOI = false, hideQuestPOIChosen = true})
        mine.fire("PLAYER_ENTERING_WORLD")
        Mock.eq(mine.__cvars.questPOI, "1", "chosen off: kept")
        local mapOnly = Mock.new({playerMap = 1436})
        mapOnly.__cvars.questPOI = "1"
        mapOnly.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {useGameMapKeys = true, wheelOpensQuestLog = false})
        mapOnly.fire("PLAYER_ENTERING_WORLD")
        Mock.eq(mapOnly.__cvars.questPOI, "1", "only the map replaced: untouched")
    end},
}
