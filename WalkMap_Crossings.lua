-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Zone crossings: on a zone map, an arrow at each neighbouring zone, by its
-- name, pointing out of the zone. Click it (or A on it in map control) to
-- open that zone's map. Worked out from the game's own map data, once per
-- map: the zone map is sampled on a grid, each point asked which zone it
-- lies in (C_Map.GetMapInfoAtPosition on the continent), and the arrow goes
-- where the neighbour meets this zone. Settings > Map > Zone crossings.
WalkMapCrossings = WalkMapCrossings or {}
local crossings = WalkMapCrossings

local GRID = 28
local cache = {}
local pool = {}
local shownMap

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.zoneCrossings == false)
end

local function zoneType()
    return Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
end

-- {{mapID, name, x, y, angle}, ...} for a zone map (x, y 0-1 on it).
function crossings.For(mapID)
    if cache[mapID] ~= nil then return cache[mapID] or nil end
    cache[mapID] = false
    if not (C_Map and C_Map.GetMapInfo and C_Map.GetMapRectOnMap and C_Map.GetMapInfoAtPosition) then return nil end
    local info = C_Map.GetMapInfo(mapID)
    if not info or info.mapType ~= zoneType() then return nil end
    local continent = info.parentMapID
    local ok, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, mapID, continent)
    if not (continent and ok and left and right and top and bottom and right > left and bottom > top) then return nil end
    -- Which zone each grid point lies in.
    local cell = {}
    for gy = 1, GRID do
        cell[gy] = {}
        for gx = 1, GRID do
            local u, v = (gx - 0.5) / GRID, (gy - 0.5) / GRID
            local okAt, at = pcall(C_Map.GetMapInfoAtPosition, continent,
                left + u * (right - left), top + v * (bottom - top))
            local id = okAt and at and at.mapID or nil
            -- Only zones of the same continent count.
            if id and id ~= mapID then
                local other = C_Map.GetMapInfo(id)
                if not other or other.mapType ~= zoneType() or other.parentMapID ~= continent then id = nil end
            end
            cell[gy][gx] = id or 0
        end
    end
    -- A neighbour's cells that touch this zone's cells: where the arrow goes.
    local sums = {}
    for gy = 1, GRID do
        for gx = 1, GRID do
            local id = cell[gy][gx]
            if id ~= 0 and id ~= mapID then
                local touches = false
                for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                    local row = cell[gy + d[2]]
                    if row and row[gx + d[1]] == mapID then touches = true break end
                end
                if touches then
                    local sum = sums[id] or {0, 0, 0}
                    sums[id] = sum
                    sum[1], sum[2], sum[3] = sum[1] + (gx - 0.5) / GRID, sum[2] + (gy - 0.5) / GRID, sum[3] + 1
                end
            end
        end
    end
    local list = {}
    for id, sum in pairs(sums) do
        if sum[3] >= 2 then
            local other = C_Map.GetMapInfo(id)
            local x, y = sum[1] / sum[3], sum[2] / sum[3]
            -- Pointing away from the middle of the map, towards the neighbour.
            local angle = math.atan2 and math.atan2(-(y - 0.5), x - 0.5) or 0
            list[#list + 1] = {id, other and other.name or ("Map " .. id), x, y, angle}
        end
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    cache[mapID] = list
    return list
end

local function choose(pin)
    if not pin.target then return end
    if GameTooltip then GameTooltip:Hide() end
    if WalkMapExtras and WalkMapExtras.Follow and WalkMapExtras.Follow() and WalkMapExtras.StopFollow then
        WalkMapExtras.StopFollow()
    end
    if WalkMapMaps and WalkMapMaps.Choose then WalkMapMaps.Choose(pin.target) end
end

local function makePin(index, canvas)
    local pin = pool[index]
    if pin then return pin end
    pin = CreateFrame("Button", nil, canvas)
    pin:SetSize(22, 22)
    pin:SetFrameLevel((canvas:GetFrameLevel() or 1) + 3)
    pin.arrow = pin:CreateTexture(nil, "ARTWORK")
    pin.arrow:SetAllPoints(pin)
    pin.arrow:SetTexture("Interface\\Minimap\\MiniMap-QuestArrow")
    pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
    pin.label:SetTextColor(1, 0.86, 0.45)
    pin:RegisterForClicks("LeftButtonUp")
    pin:SetScript("OnClick", choose)
    pin.walkmapActivate = function() choose(pin) end
    pin:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.pinName or "")
        GameTooltip:AddLine(WalkMapL("Click to open this zone's map."), 0.7, 0.8, 1, true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pool[index] = pin
    return pin
end

local function place(pin, canvas)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", canvas, "TOPLEFT", pin.mapPercentX * canvas:GetWidth(),
        -pin.mapPercentY * canvas:GetHeight())
end

function crossings.Hide()
    shownMap = nil
    for _, pin in ipairs(pool) do pin:Hide() end
end

function crossings.Refresh(mapID)
    local canvas = WalkMapCore and WalkMapCore.canvas
    if not canvas or type(mapID) ~= "number" or not on() then crossings.Hide() return end
    if mapID == shownMap then return end
    local list = crossings.For(mapID) or {}
    shownMap = mapID
    for index, entry in ipairs(list) do
        local pin = makePin(index, canvas)
        pin.target, pin.pinName = entry[1], entry[2]
        pin.mapPercentX, pin.mapPercentY = entry[3], entry[4]
        pin.label:SetText(WalkMapL(entry[2]))
        if pin.arrow.SetRotation then pin.arrow:SetRotation(entry[5] - math.pi / 2) end
        place(pin, canvas)
        pin:Show()
    end
    for i = #list + 1, #pool do pool[i]:Hide() end
end

function crossings.Reposition()
    local canvas = WalkMapCore and WalkMapCore.canvas
    if not canvas then return end
    for _, pin in ipairs(pool) do
        if pin:IsShown() and pin.mapPercentX then place(pin, canvas) end
    end
end

function crossings.SettingChanged()
    shownMap = nil
    local current = WalkMapCore and WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()
    if current then crossings.Refresh(current) end
end

function crossings.Pins() return pool end
