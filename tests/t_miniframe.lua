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
    {"Square minimap: addon buttons (LibDBIcon) on the square's edge and over WalkMap's frame; back to the circle after", function(Mock)
        local env = Mock.new({playerMap = 1436, quests = {{header = "Westfall"}, {id = 101, title = "Westfall Stew", level = 13}}})
        -- The game's minimap is LOW.
        env.Minimap:SetFrameStrata("LOW")
        local refreshed = 0
        -- The game draws LibDBIcon's buttons together with the minimap (they
        -- ask for MEDIUM 8, yet a frame over the terrain covered them).
        local lib = {objects = {SomeAddon = {}}, Refresh = function() refreshed = refreshed + 1 end}
        env.LibStub = setmetatable({GetLibrary = function(_, name) return name == "LibDBIcon-1.0" and lib or nil end}, {})
        env.loadAddon({welcomeSeen = true}, {look = "leather", miniMap = true, miniTerrain = "game", nativeIcons = true})
        env.fire("PLAYER_LOGIN")
        env.fire("PLAYER_ENTERING_WORLD")
        env.tick(1, 10)
        Mock.ok(env.WalkMapMiniSource.LiveMiniStatus():find("square", 1, true), "square")
        Mock.eq(env.GetMinimapShape and env.GetMinimapShape(), "SQUARE", "the shape says square")
        Mock.ok(refreshed >= 1, "the buttons were moved")
        local frame = env.WalkMapMiniSource.walkmapLiveFrame
        local border = env.WalkMapMiniSource.walkmapLiveFrameBorder
        Mock.ok(border, "the metal frame is drawn")
        frame:Show()
        local minimap = env.Minimap
        env.tick(1, 5)
        Mock.eq(frame:GetFrameStrata(), "BACKGROUND", "the frame behind the minimap")
        Mock.eq(border:GetFrameStrata(), "BACKGROUND", "its metal too")
        Mock.eq(border:GetFrameLevel(), frame:GetFrameLevel() + 1, "the metal just over its holder")
        -- The band lies outside the terrain, which now covers the inside.
        local point, _, _, x, y = border:GetPoint()
        Mock.eq(point, "BOTTOMRIGHT", "outset anchor")
        Mock.eq(x, 6, "6 outside the terrain")
        Mock.eq(y, -6, "6 below the terrain")
        -- The game raises the minimap (a click on one of its buttons): still behind.
        minimap:SetFrameLevel(minimap:GetFrameLevel() + 6)
        env.tick(1, 5)
        Mock.eq(frame:GetFrameStrata(), "BACKGROUND", "still behind after a raise")
        -- Another addon moves the minimap to BACKGROUND: levels under it there.
        minimap:SetFrameStrata("BACKGROUND")
        minimap:SetFrameLevel(10)
        env.tick(1, 5)
        Mock.eq(frame:GetFrameStrata(), "BACKGROUND", "same strata as that minimap")
        Mock.ok(border:GetFrameLevel() < minimap:GetFrameLevel(), "but under it")
        Mock.ok(env.WalkMapMiniSource.LevelReport():find("frame BACKGROUND", 1, true), "levels in the debug report")
        env.WalkMapCharacterSettings.miniMap = false
        env.WalkMapExtras.Invalidate()
        env.tick(1, 10)
        Mock.eq(env.GetMinimapShape, nil, "the old answer back (none)")
    end},
}
