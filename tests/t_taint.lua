-- WalkMap_Taint.lua: the Debug report lists the game's values WalkMap wrote.
return {
    {"Values last written by WalkMap are listed; others' and WalkMap's own are not", function(Mock)
        local env = Mock.new({playerMap = 1436})
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.22"}, {})
        local by = {GameTooltipText = "WalkMap", SomeOtherGlobal = "Questie", WalkMapThing = "WalkMap",
            SLASH_WALKMAP1 = "WalkMap"}
        env.WorldMapFrame = env.WorldMapFrame or {}
        env.WorldMapFrame.someField, env.WorldMapFrame.walkmapOwn = 1, 2
        env.GameTooltipText, env.SomeOtherGlobal = 1, 1
        env.issecurevariable = function(a, b)
            if b == nil then
                local who = by[a]
                return who == nil, who
            end
            if a == env.WorldMapFrame and (b == "someField" or b == "walkmapOwn") then return false, "WalkMap" end
            return true, nil
        end
        local lines = env.WalkMapTaint.ReportLines()
        Mock.eq(lines[1], "Taint check: 2 value(s) of the game's own last written by WalkMap", "count")
        local all = table.concat(lines, "|")
        Mock.ok(all:find("GameTooltipText", 1, true), "a global")
        Mock.ok(all:find("WorldMapFrame.someField", 1, true), "a field of a game frame")
        Mock.ok(not all:find("SomeOtherGlobal", 1, true), "another addon's")
        Mock.ok(not all:find("walkmapOwn", 1, true) and not all:find("SLASH_WALKMAP", 1, true), "WalkMap's own names")
        Mock.ok(env.WalkMapExtras.DebugReport():find("Taint check", 1, true), "in the Debug report")
    end},
    {"Nothing found, or no API", function(Mock)
        local env = Mock.new({playerMap = 1436})
        env.loadAddon({welcomeSeen = true, newsSeen = "1.14.22"}, {})
        env.issecurevariable = function() return true end
        Mock.eq(env.WalkMapTaint.ReportLines()[1], "Taint check: nothing of the game's own written by WalkMap", "clean")
        env.issecurevariable = nil
        Mock.eq(env.WalkMapTaint.ReportLines()[1], "Taint check: issecurevariable unavailable", "no API")
    end},
}
