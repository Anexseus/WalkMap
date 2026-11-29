-- Places > Herbs / Mining: all nodes, or by skill range one by one.
local function start(Mock, filters)
    local env = Mock.new({playerMap = 1436})
    env.loadAddon({welcomeSeen = true, newsSeen = "1.14.24"}, {placeFilters = filters or {}})
    env.fire("PLAYER_LOGIN")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(1, 5)
    env.WalkMapData.resources = {[1436] = {
        {10, 10, "Peacebloom", "herb"}, {20, 20, "Silverleaf", "herb"}, {30, 30, "Liferoot", "herb"},
        {40, 40, "Copper Vein", "ore"}, {50, 50, "Ooze Covered Silver Vein", "ore"},
    }}
    return env
end
local function shownNames(env)
    env.WalkMapExtras.Invalidate()
    env.WalkMapExtras.Refresh(1436)
    local _, _, resources = env.WalkMapExtras.MiniMapPins()
    local names = {}
    for _, pin in ipairs(resources) do
        if pin:IsShown() then names[#names + 1] = pin.pinName end
    end
    table.sort(names)
    return table.concat(names, ", ")
end

return {
    {"Single herbs and ores show on their own; ooze-covered counts as its ore", function(Mock)
        local env = start(Mock, {["herb:Peacebloom"] = true, ["ore:Silver Vein"] = true})
        Mock.eq(shownNames(env), "Ooze Covered Silver Vein, Peacebloom", "only the chosen nodes")
        local all = start(Mock, {herb = true})
        Mock.eq(shownNames(all), "Liferoot, Peacebloom, Silverleaf", "all herbs")
    end},
    {"Menu: Herbs > Skill 1-74 lists the herbs, All in skill and Back", function(Mock)
        local env = start(Mock)
        env.WalkMap_Toggle()
        env.tick(0.5, 5)
        local buttons, _, menu, submenu = env.WalkMapExtras.ControllerControls()
        buttons[1]:GetScript("OnClick")(buttons[1])
        local herbsRow
        for _, row in ipairs(menu.rows) do
            if row:IsShown() and row.label:GetText() == "Herbs" then herbsRow = row end
        end
        Mock.ok(herbsRow, "Herbs in the Places menu")
        herbsRow:GetScript("OnClick")(herbsRow)
        local function rowNamed(text)
            for _, row in ipairs(submenu.rows) do
                if row:IsShown() and row.label:GetText() == text then return row end
            end
        end
        Mock.ok(rowNamed("All herbs"), "All herbs first")
        local range = rowNamed("Skill 1-74")
        Mock.ok(range, "skill ranges")
        range:GetScript("OnClick")(range)
        local silverleaf = rowNamed("Silverleaf")
        Mock.ok(silverleaf and rowNamed("Mageroyal") and not rowNamed("Liferoot"), "the herbs of that range")
        silverleaf:GetScript("OnClick")(silverleaf)
        local s = env.WalkMapCharacterSettings
        Mock.eq(s.placeFilters["herb:Silverleaf"], true, "one herb on")
        local allIn = rowNamed("All in skill 1-74")
        allIn:GetScript("OnClick")(allIn)
        Mock.eq(s.placeFilters["herb:Briarthorn"], true, "all in the range on")
        rowNamed("All in skill 1-74"):GetScript("OnClick")(rowNamed("All in skill 1-74"))
        Mock.eq(s.placeFilters["herb:Silverleaf"], nil, "and off again")
        local back = rowNamed("< Back")
        back:GetScript("OnClick")(back)
        Mock.ok(rowNamed("All herbs"), "back to the ranges")
        rowNamed("All herbs"):GetScript("OnClick")(rowNamed("All herbs"))
        Mock.eq(s.placeFilters.herb, true, "all herbs")
    end},
    {"Find Herbs on: herbs leave the minimap, stay on the large map; ores stay", function(Mock)
        local env = start(Mock, {herb = true, ore = true})
        Mock.ok(shownNames(env):find("Peacebloom", 1, true), "herbs on the large map")
        local _, _, resources = env.WalkMapExtras.MiniMapPins()
        Mock.eq(#env.WalkMapExtras.MiniResources(resources), #resources, "no scanning: all on the minimap")
        env.C_Minimap = env.C_Minimap or {}
        env.C_Minimap.GetNumTrackingTypes = function() return 2 end
        env.C_Minimap.GetTrackingInfo = function(index)
            if index == 1 then return {name = "Find Herbs", texture = 133939, active = true, spellID = 2383} end
            return {name = "Find Minerals", texture = 136025, active = false, spellID = 2580}
        end
        local kept = env.WalkMapExtras.MiniResources(resources)
        local kinds = {}
        for _, pin in ipairs(kept) do kinds[pin.walkmapResourceKind] = true end
        Mock.ok(kinds.ore and not kinds.herb, "only the ores stay on the minimap")
        Mock.ok(shownNames(env):find("Peacebloom", 1, true), "herbs still on the large map")
        env.C_Minimap.GetNumTrackingTypes = nil
        env.GetTrackingTexture = function() return "Interface\\Icons\\Spell_Nature_Earthquake" end
        kinds = {}
        for _, pin in ipairs(env.WalkMapExtras.MiniResources(resources)) do kinds[pin.walkmapResourceKind] = true end
        Mock.ok(kinds.herb and not kinds.ore, "older API: Find Minerals by its icon")
    end},
    {"Places > Other > Spirit Healers shows graveyards on the large map", function(Mock)
        local env = start(Mock, {grave = true})
        env.WalkMapData.graves = {[1436] = {{51.5, 49.2, "Spirit Healer"}}}
        env.WalkMapExtras.Invalidate()
        env.WalkMapExtras.Refresh(1436)
        local _, _, _, extra = env.WalkMapExtras.MiniMapPins()
        local shown = {}
        for _, pin in ipairs(extra) do if pin:IsShown() then shown[#shown + 1] = pin end end
        Mock.eq(#shown, 1, "one graveyard")
        Mock.eq(shown[1].pinName, "Spirit Healer", "its name")
        Mock.eq(shown[1].detail, "Graveyard", "tooltip line")
    end},
    {"Flight paths the game knows but QuestieDB lacks are added; known ones are not doubled", function(Mock)
        local env = start(Mock, {flight = true})
        env.WalkMapData.services = {[1436] = {{56.0, 52.0, "Thor", "A", "flight", "", "Gryphon Master"}}}
        local function at(x, y) return {GetXY = function() return x, y end} end
        env.Enum.FlightPathFaction = {Neutral = 0, Horde = 1, Alliance = 2}
        env.UnitFactionGroup = function() return "Alliance" end
        env.C_TaxiMap = {GetTaxiNodesForMap = function()
            return {
                {name = "Sentinel Hill", position = at(0.561, 0.521), faction = 2},
                {name = "Riverglades Landing", position = at(0.606, 0.816), faction = 0, isUndiscovered = true},
                {name = "Horde Outpost", position = at(0.2, 0.2), faction = 1},
            }
        end}
        env.WalkMapExtras.Invalidate()
        env.WalkMapExtras.Refresh(1436)
        local services = env.WalkMapExtras.MiniMapPins()
        local names = {}
        for _, pin in ipairs(services) do if pin:IsShown() then names[#names + 1] = pin.pinName end end
        table.sort(names)
        Mock.eq(table.concat(names, ", "), "Riverglades Landing, Thor", "QuestieDB's, plus the game's new one")
    end},
    {"Places > Vendors > All vendors shows every kind of vendor, not inns or mailboxes", function(Mock)
        local env = start(Mock, {vendors = true})
        env.WalkMapData.services = {[1436] = {
            {10, 10, "Brog", "A", "food", "", "Food & Drink"},
            {20, 20, "Plain Seller", "A", "othervendor", "", ""},
            {30, 30, "Innkeeper", "A", "inn", "", "Innkeeper"},
            {40, 40, "Mailbox", "AH", "mail", "", ""},
        }}
        env.WalkMapExtras.Invalidate()
        env.WalkMapExtras.Refresh(1436)
        local services = env.WalkMapExtras.MiniMapPins()
        local names = {}
        for _, pin in ipairs(services) do if pin:IsShown() then names[#names + 1] = pin.pinName end end
        table.sort(names)
        Mock.eq(table.concat(names, ", "), "Brog, Plain Seller", "vendors only")
    end},
    {"The game's flight paths are not drawn on continent and world maps", function(Mock)
        local env = start(Mock, {flight = true})
        env.WalkMapData.services = {}
        env.C_TaxiMap = {GetTaxiNodesForMap = function()
            return {{name = "Riverglades Landing", position = {GetXY = function() return 0.5, 0.5 end}, faction = 0}}
        end}
        env.WalkMapExtras.Invalidate()
        env.WalkMapExtras.Refresh(1415)
        local services = env.WalkMapExtras.MiniMapPins()
        local shown = 0
        for _, pin in ipairs(services) do if pin:IsShown() then shown = shown + 1 end end
        Mock.eq(shown, 0, "none on Eastern Kingdoms")
    end},
}
