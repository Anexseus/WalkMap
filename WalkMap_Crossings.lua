-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Zone crossings: on a zone map, an arrow where a path leads into a
-- neighbouring zone, with its name - only where someone has actually walked
-- across (WalkMap_Learn.lua learns it from your own steps and from guild and
-- group members), so the arrows sit on the natural paths, not in every
-- direction. Click it (or A on it in map control) to open that zone's map.
-- Settings > Map > Zone crossings.
WalkMapCrossings = WalkMapCrossings or {}
local crossings = WalkMapCrossings

local pool = {}
local shownMap

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.zoneCrossings == false)
end

-- {{mapID, name, x, y, angle}, ...} for a zone map (x, y 0-1 on it).
function crossings.For(mapID)
    local list = {}
    local learned = type(WalkMapSettings) == "table" and WalkMapSettings.learnedCrossings
    for _, crossing in ipairs(type(learned) == "table" and learned or {}) do
        if crossing.map == mapID and crossing.to and crossing.x and crossing.y and crossing.angle then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(crossing.to)
            list[#list + 1] = {crossing.to, info and info.name or ("Map " .. crossing.to),
                crossing.x / 100, crossing.y / 100, crossing.angle}
        end
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    return list
end

-- A new crossing on this map: draw it again.
function crossings.Learned(mapID)
    if mapID == shownMap then shownMap = nil end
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
