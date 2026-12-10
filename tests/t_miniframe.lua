-- The newer looks put a square metal frame around the game-terrain minimap.
-- It must not stay around the round game minimap.
local function start(Mock, mini)
    local env = Mock.new({playerMap = 1436, quests = {{header = "Westfall"}, {id = 101, title = "Westfall Stew", level = 13}}})
    env.loadAddon({welcomeSeen = true}, {look = "leather", miniMap = mini, miniTerrain = "game", nativeIcons = true})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(1, 10)
    return env
end

return {
    {"Round game minimap: no square frame after login", function(Mock)
        local env = start(Mock, false)
        Mock.eq(env.WalkMapUI.Look(), "leather", "a look with a metal frame")
        Mock.ok(env.WalkMapMiniSource.walkmapLiveFrame, "the frame exists")
        Mock.eq(env.WalkMapMiniSource.LiveFrameShown(), false, "not shown around the round minimap")
    end},
    {"Game terrain turned off: the square frame goes", function(Mock)
        -- The fake client does not pass parent visibility to children the
        -- way the game does, so it cannot show the frame itself; it can check
        -- that leaving game terrain hides it.
        local env = start(Mock, true)
        Mock.ok(env.WalkMapMiniSource.LiveMiniStatus():find("square", 1, true), "square game terrain applied")
        env.WalkMapMiniSource.walkmapLiveFrame:Show()
        env.WalkMapCharacterSettings.miniMap = false
        env.WalkMapExtras.Invalidate()
        env.tick(1, 10)
        Mock.eq(env.WalkMapMiniSource.LiveMiniStatus(), "not applied", "round game minimap again")
        Mock.eq(env.WalkMapMiniSource.LiveFrameShown(), false, "frame gone")
    end},
    {"Square minimap: addon buttons (LibDBIcon) go to the square's edge, and back to the circle after", function(Mock)
        local env = Mock.new({playerMap = 1436, quests = {{header = "Westfall"}, {id = 101, title = "Westfall Stew", level = 13}}})
        local refreshed = 0
        local button = {level = 3, strata = "MEDIUM"}
        function button:SetFrameLevel(v) self.level = v end
        function button:GetFrameLevel() return self.level end
        function button:SetFrameStrata(v) self.strata = v end
        function button:GetFrameStrata() return self.strata end
        local lib = {objects = {SomeAddon = button}, Refresh = function() refreshed = refreshed + 1 end}
        env.LibStub = setmetatable({GetLibrary = function(_, name) return name == "LibDBIcon-1.0" and lib or nil end}, {})
        env.loadAddon({welcomeSeen = true}, {look = "leather", miniMap = true, miniTerrain = "game", nativeIcons = true})
        env.fire("PLAYER_LOGIN")
        env.fire("PLAYER_ENTERING_WORLD")
        env.tick(1, 10)
        Mock.ok(env.WalkMapMiniSource.LiveMiniStatus():find("square", 1, true), "square")
        Mock.eq(env.GetMinimapShape and env.GetMinimapShape(), "SQUARE", "the shape says square")
        Mock.ok(refreshed >= 1, "the buttons were moved")
        Mock.ok(button.level > env.WalkMapMiniSource.walkmapLiveFrame:GetFrameLevel(), "above the square frame")
        -- An addon that makes its button later, and one that puts its own back.
        local late = {level = 2, strata = "MEDIUM"}
        for k, f in pairs(button) do if type(f) == "function" then late[k] = f end end
        lib.objects.LateAddon = late
        button.level = 4
        env.tick(2, 10)
        Mock.ok(late.level > env.WalkMapMiniSource.walkmapLiveFrame:GetFrameLevel(), "a later button goes above too")
        Mock.ok(button.level > env.WalkMapMiniSource.walkmapLiveFrame:GetFrameLevel(), "and stays above")
        env.WalkMapCharacterSettings.miniMap = false
        env.WalkMapExtras.Invalidate()
        env.tick(1, 10)
        Mock.eq(env.GetMinimapShape, nil, "the old answer back (none)")
        Mock.eq(button.level, 3, "and back to its own level")
        Mock.eq(late.level, 2, "the later one too")
    end},
}
