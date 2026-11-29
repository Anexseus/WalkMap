-- Pointing at a quest area on the large map names its quests; markers come first.
local function start(Mock)
    local env = Mock.new({playerMap = 1436, quests = {
        {header = "Westfall"}, {id = 12, title = "The People's Militia", level = 12},
        {id = 13, title = "Westfall Stew", level = 13}}})
    env.__onMap[1436] = {12, 13}
    local create = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local f = create(kind, ...)
        if kind == "QuestPOIFrame" then
            f.DrawBlob = function(self, id) self.drawn = id end
            f.DrawNone = function(self) self.drawn = nil end
            -- Quest 12's area is the left half, quest 13's the top half.
            f.UpdateMouseOverTooltip = function(self, x, y)
                if self.drawn == 12 and x < 0.5 then return 12 end
                if self.drawn == 13 and y < 0.5 then return 13 end
            end
        end
        return f
    end
    env.loadAddon({welcomeSeen = true, newsSeen = "1.14.25"}, {areas = "all"})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.WalkMap_Toggle()
    env.tick(3, 30)
    return env
end
return {
    {"Quests whose area holds the point", function(Mock)
        local env = start(Mock)
        local at = env.WalkMapCore.viewport.walkmapAreaQuestsAt
        local both = at(0.25, 0.25)
        Mock.eq(#both, 2, "both areas: " .. table.concat(both, ","))
        local one = at(0.25, 0.75)
        Mock.eq(#one == 1 and one[1], 12, "left half only")
        Mock.eq(#at(0.75, 0.75), 0, "no area")
    end},
    {"The crosshair names the area; not while it is on a marker", function(Mock)
        local env = start(Mock)
        local cross = env.WalkMapCore.crosshair
        -- Only the area tooltip here: the cross's own marker hover is left out.
        cross:SetScript("OnUpdate", nil)
        cross.walkmapHoverPin = function() return nil end
        cross:Show()
        cross.ViewCenter = function() return 0.25, 0.75 end
        env.tick(0.5, 5)
        Mock.ok(env.GameTooltip:IsShown(), "tooltip shown")
        Mock.eq(env.GameTooltip:GetText(), "Quest area", "titled")
        local pin = env.CreateFrame("Frame")
        cross.walkmapHoverPin = function() return pin end
        env.GameTooltip:Hide()
        env.tick(0.5, 5)
        Mock.ok(not env.GameTooltip:IsShown(), "marker first: no area tooltip")
    end},
}
