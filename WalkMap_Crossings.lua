-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Zone crossings: on a zone map, an arrow where a path leads into a
-- neighbouring zone (its name when you hover it) - only where someone has
-- walked across (WalkMap_Learn.lua learns it from your own steps and, if you
-- like, from guild and group members), so the arrows sit on the natural paths.
-- On unless turned off (Settings > Map > Learn zone crossings). Click it (or A
-- on it in map control) to open that zone's map. Drag it with the mouse to move
-- it if it is a bit off, scroll over it to turn it; Shift-click hides it.
WalkMapCrossings = WalkMapCrossings or {}
local crossings = WalkMapCrossings

local pool = {}
local shownMap

local function on()
    return WalkMapLearn and WalkMapLearn.CrossingsOn and WalkMapLearn.CrossingsOn() or false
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
    local learned = type(WalkMapSettings) == "table" and WalkMapSettings.learnedCrossings
    local receive = not (WalkMapLearn and WalkMapLearn.CrossingsReceiveOn) or WalkMapLearn.CrossingsReceiveOn()
    for _, crossing in ipairs(type(learned) == "table" and learned or {}) do
        -- Ones from others only while you take them in.
        if receive or not crossing.shared then add(crossing) end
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
    crossing.ox, crossing.oy = crossing.ox or crossing.x, crossing.oy or crossing.y
    crossing.x, crossing.y = math.floor(x * 10000 + 0.5) / 100, math.floor(y * 10000 + 0.5) / 100
    pin.mapPercentX, pin.mapPercentY = crossing.x / 100, crossing.y / 100
    local canvas = WalkMapCore and WalkMapCore.canvas
    if canvas then place(pin, canvas) end
end

-- Turn an arrow that points a bit off: 15 degrees a step (mouse wheel over
-- it, or LB/RB on it in map control's marker mode). Kept with the arrow.
function crossings.TurnArrow(pin, steps)
    local crossing = pin and pin.crossing
    if not (crossing and crossing.angle and type(steps) == "number" and steps ~= 0) then return end
    local angle = crossing.angle + steps * math.pi / 12
    while angle > math.pi do angle = angle - 2 * math.pi end
    while angle <= -math.pi do angle = angle + 2 * math.pi end
    crossing.angle = math.floor(angle * 100 + 0.5) / 100
    if pin.arrow.SetRotation then pin.arrow:SetRotation(crossing.angle - math.pi / 2) end
end

-- Shift-click: this arrow is wrong, hide it for good (and do not learn it again).
function crossings.HideArrow(pin)
    if not pin.crossing then return end
    pin.crossing.hidden = true
    if GameTooltip then GameTooltip:Hide() end
    local mapID = shownMap
    shownMap = nil
    crossings.Refresh(mapID)
end

local function makePin(index, canvas)
    local pin = pool[index]
    if pin then return pin end
    pin = WalkMapProfile.CreateFrame("Button", nil, canvas)
    pin:SetSize(22, 22)
    pin:SetFrameLevel((canvas:GetFrameLevel() or 1) + 3)
    pin.arrow = pin:CreateTexture(nil, "ARTWORK")
    pin.arrow:SetAllPoints(pin)
    pin.arrow:SetTexture("Interface\\Minimap\\MiniMap-QuestArrow")
    if pin.EnableGamePadStick then pcall(pin.EnableGamePadStick, pin, false) end
    if pin.EnableGamePadButton then pcall(pin.EnableGamePadButton, pin, false) end
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if pin.EnableMouseWheel then pin:EnableMouseWheel(true) end
    pin:SetScript("OnMouseWheel", function(self, delta) crossings.TurnArrow(self, delta > 0 and 1 or -1) end)
    pin.walkmapTurn = function(steps) crossings.TurnArrow(pin, steps) end
    pin:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if WalkMapExtras and WalkMapExtras.MapRightClick then WalkMapExtras.MapRightClick() end
        elseif self.dragged then self.dragged = nil
        elseif IsShiftKeyDown and IsShiftKeyDown() then crossings.HideArrow(self)
        else choose(self) end
    end)
    -- Drag to move: our own drag, so it follows the cursor at once (the
    -- game's drag waits a moment). Saved where you let go; a drag is no click.
    pin:SetScript("OnMouseDown", function(self, button)
        -- X on a selected marker in map control (Y, then the D-pad) hides it.
        if button == "WalkMapHide" then crossings.HideArrow(self) return end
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
        GameTooltip:AddLine(WalkMapL("Drag to move the arrow, scroll to turn it, Shift-click to hide it."), 0.6, 0.6, 0.6, true)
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
