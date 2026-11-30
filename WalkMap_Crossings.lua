-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Zone crossings: on a zone map, an arrow where a path leads into a
-- neighbouring zone (its name when you hover it) - from ForeverDB.net's paths,
-- plus where someone has walked across that it lacks (WalkMap_Learn.lua learns it
-- from your own steps and from guild and group members), so the arrows sit on the
-- natural paths, not in every direction. Click it (or A on it in map control) to open that zone's map.
-- Drag it with the mouse to move it if it is a bit off; right-click hides it.
-- Settings > Map > Zone crossings.
WalkMapCrossings = WalkMapCrossings or {}
local crossings = WalkMapCrossings

local pool = {}
local shownMap

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.zoneCrossings == false)
end

-- ForeverDB.net's crossings (WalkMap_ForeverDBData.lua: where its walk graph of the
-- Forever client's terrain crosses into the next zone, roads first) come first; your
-- moves and hides of them are kept in WalkMapSettings.crossingEdits. Learned ones add
-- what it lacks.
local function edits()
    if type(WalkMapSettings) ~= "table" then return {} end
    WalkMapSettings.crossingEdits = type(WalkMapSettings.crossingEdits) == "table" and WalkMapSettings.crossingEdits or {}
    return WalkMapSettings.crossingEdits
end
local function staticOn(mapID)
    local all = type(WalkMapForeverDB) == "table" and type(WalkMapForeverDB.crossings) == "table"
        and WalkMapForeverDB.crossings
    local list = {}
    for _, row in ipairs(all and all[mapID] or {}) do
        local key = ("%d:%s:%s:%d"):format(mapID, row[1], row[2], row[3])
        local edit = edits()[key]
        local crossing = {map = mapID, x = row[1], y = row[2], to = row[3], angle = row[4], static = key}
        if type(edit) == "table" then
            crossing.hidden = edit.hidden
            if edit.x and edit.y then crossing.x, crossing.y = edit.x, edit.y end
        end
        list[#list + 1] = crossing
    end
    return list
end

-- {{mapID, name, x, y, angle, crossing}, ...} for a zone map (x, y 0-1 on it).
function crossings.For(mapID)
    local list = {}
    local function add(crossing)
        if crossing.map == mapID and crossing.to and crossing.x and crossing.y and crossing.angle
            and not crossing.hidden then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(crossing.to)
            list[#list + 1] = {crossing.to, info and info.name or ("Map " .. crossing.to),
                crossing.x / 100, crossing.y / 100, crossing.angle, crossing}
        end
    end
    for _, crossing in ipairs(staticOn(mapID)) do add(crossing) end
    local learned = type(WalkMapSettings) == "table" and WalkMapSettings.learnedCrossings
    local near = WalkMapLearn and WalkMapLearn.NearStaticCrossing
    for _, crossing in ipairs(type(learned) == "table" and learned or {}) do
        if not (near and near(crossing.map, crossing.ox or crossing.x, crossing.oy or crossing.y, crossing.to)) then
            add(crossing)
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

local place

-- The cursor as 0-1 on the map canvas, or nil when it is off the map.
function crossings.CursorOnCanvas()
    local canvas = WalkMapCore and WalkMapCore.canvas
    if not (canvas and GetCursorPosition and canvas.GetLeft) then return nil end
    local cx, cy = GetCursorPosition()
    local scale = canvas:GetEffectiveScale() or 1
    local left, top, width, height = canvas:GetLeft(), canvas:GetTop(), canvas:GetWidth(), canvas:GetHeight()
    if not (cx and left and top and width and height) or width <= 0 or height <= 0 then return nil end
    local x, y = (cx / scale - left) / width, (top - cy / scale) / height
    if x <= 0 or x >= 1 or y <= 0 or y >= 1 then return nil end
    return x, y
end

-- Moved by hand: kept where you put it (where it was learned stays, so
-- walking the same path again does not make a second arrow).
function crossings.MoveArrow(pin, x, y)
    local crossing = pin.crossing
    if not crossing then return end
    local nx, ny = math.floor(x * 10000 + 0.5) / 100, math.floor(y * 10000 + 0.5) / 100
    if crossing.static then
        local edit = edits()[crossing.static] or {}
        edit.x, edit.y = nx, ny
        edits()[crossing.static] = edit
    else
        crossing.ox, crossing.oy = crossing.ox or crossing.x, crossing.oy or crossing.y
    end
    crossing.x, crossing.y = nx, ny
    pin.mapPercentX, pin.mapPercentY = crossing.x / 100, crossing.y / 100
    local canvas = WalkMapCore and WalkMapCore.canvas
    if canvas then place(pin, canvas) end
end

-- Right-click: this arrow is wrong, hide it for good (and do not learn it again).
function crossings.HideArrow(pin)
    if not pin.crossing then return end
    pin.crossing.hidden = true
    if pin.crossing.static then
        local edit = edits()[pin.crossing.static] or {}
        edit.hidden = true
        edits()[pin.crossing.static] = edit
    end
    if GameTooltip then GameTooltip:Hide() end
    local mapID = shownMap
    shownMap = nil
    crossings.Refresh(mapID)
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
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin:SetScript("OnClick", function(self, button)
        if button == "RightButton" then crossings.HideArrow(self)
        elseif self.dragged then self.dragged = nil
        else choose(self) end
    end)
    -- Drag to move: our own drag, so it follows the cursor at once (the
    -- game's drag waits a moment). Saved where you let go; a drag is no click.
    pin:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not self.crossing or not GetCursorPosition then return end
        local startX, startY = GetCursorPosition()
        self.dragging, self.dragged = true, nil
        self:SetScript("OnUpdate", function(me)
            if not me.dragged then
                local cx, cy = GetCursorPosition()
                if (cx - startX) ^ 2 + (cy - startY) ^ 2 < 9 then return end
                me.dragged = true
                if GameTooltip then GameTooltip:Hide() end
            end
            local x, y = crossings.CursorOnCanvas()
            if x then me.mapPercentX, me.mapPercentY = x, y; place(me, canvas) end
        end)
    end)
    pin:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not self.dragging then return end
        self:SetScript("OnUpdate", nil)
        self.dragging = nil
        if not self.dragged then return end
        local x, y = crossings.CursorOnCanvas()
        if x then crossings.MoveArrow(self, x, y) end
    end)
    pin.walkmapActivate = function() choose(pin) end
    pin:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(WalkMapL(self.pinName or ""))
        GameTooltip:AddLine(WalkMapL("Click to open this zone's map."), 0.7, 0.8, 1, true)
        GameTooltip:AddLine(WalkMapL("Drag to move the arrow. Right-click to hide it."), 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pool[index] = pin
    return pin
end

place = function(pin, canvas)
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
        pin.target, pin.pinName, pin.crossing = entry[1], entry[2], entry[6]
        pin.mapPercentX, pin.mapPercentY = entry[3], entry[4]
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
