-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Other addons' markers: what addons put on the game's world map through
-- the shared HereBeDragons-Pins library (TomTom waypoints, for example) is
-- also drawn on WalkMap's large map. Read-only: WalkMap draws a copy of each
-- marker's icon and never moves or changes the other addon's frame.
--
-- Questie is left out: WalkMap draws quests itself, from QuestieDB. Questie
-- keeps its own copy of the library (not the shared one), so its icons are
-- not in the shared list; a Questie that one day uses the shared library is
-- skipped by name. Settings > Map > Other addons' markers turns this off.
WalkMapAddonPins = WalkMapAddonPins or {}
local addonPins = WalkMapAddonPins

local MAX_PINS = 200
local SHOW_CURRENT, SHOW_PARENT, SHOW_CONTINENT, SHOW_WORLD = -1, 1, 2, 3
local pool = {}
local shownMap, nextAt = nil, 0

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.addonPins == false)
end

local function library(name)
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then return nil end
    local getLibrary = type(LibStub) == "table" and LibStub.GetLibrary
    if type(getLibrary) ~= "function" then return nil end
    local ok, lib = pcall(getLibrary, LibStub, name, true)
    return ok and lib or nil
end

-- The addon behind a marker, by the reference it was added under.
local function refName(ref)
    if type(ref) == "string" then return ref end
    if type(ref) == "table" then
        if type(ref.name) == "string" then return ref.name end
        if type(ref.GetName) == "function" then
            local ok, name = pcall(ref.GetName, ref)
            if ok and type(name) == "string" then return name end
        end
    end
    return nil
end
local function isQuestie(ref)
    if ref ~= nil and ref == rawget(_G, "Questie") then return true end
    local name = refName(ref)
    return type(name) == "string" and name:find("Questie", 1, true) ~= nil
end

-- icon frame -> addon name ("" when unknown), skipping Questie's.
local function owners(pins)
    local list = {}
    for ref, icons in pairs(pins.worldmapPinRegistry or {}) do
        if type(icons) == "table" and not isQuestie(ref) then
            local name = refName(ref) or ""
            for icon in pairs(icons) do list[icon] = name end
        end
    end
    return list
end

local function mapType(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.mapType, info and info.parentMapID
end

-- Where a marker sits on mapID (0-1), or nil when it does not show there.
function addonPins.Place(data, mapID, hbd)
    if type(data) ~= "table" or type(data.x) ~= "number" or type(data.y) ~= "number" then return nil end
    local flag = type(data.worldMapShowFlag) == "number" and data.worldMapShowFlag or 0
    local kind = mapType(mapID)
    local types = Enum and Enum.UIMapType or {}
    if data.uiMapID ~= mapID then
        if flag == SHOW_CURRENT and data.uiMapID then return nil end
        if kind == types.World or kind == types.Cosmic then
            if flag < SHOW_WORLD then return nil end
        elseif kind == types.Continent then
            if flag < SHOW_CONTINENT then return nil end
        elseif data.uiMapID then
            -- A zone's marker on its parent map (a city's marker on its zone).
            local _, parent = mapType(data.uiMapID)
            if flag < SHOW_PARENT or parent ~= mapID then return nil end
        end
    end
    if not (hbd and hbd.GetZoneCoordinatesFromWorldInstance) then return nil end
    local ok, x, y = pcall(hbd.GetZoneCoordinatesFromWorldInstance, hbd, data.x, data.y, data.instanceID, mapID)
    if not ok or type(x) ~= "number" or type(y) ~= "number" then return nil end
    if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return x, y
end

-- The marker's look: its first texture (the icon frame itself may be one).
local function lookOf(icon)
    local candidates = {}
    if type(icon.GetObjectType) == "function" and icon:GetObjectType() == "Texture" then
        candidates[1] = icon
    elseif type(icon.GetRegions) == "function" then
        candidates = {icon:GetRegions()}
    end
    for _, region in ipairs(candidates) do
        if type(region.GetObjectType) == "function" and region:GetObjectType() == "Texture"
            and type(region.GetTexture) == "function" then
            local file = region:GetTexture()
            if file then
                local ulx, uly, llx, lly, urx, ury, lrx, lry = region:GetTexCoord()
                local r, g, b, a = 1, 1, 1, 1
                if type(region.GetVertexColor) == "function" then r, g, b, a = region:GetVertexColor() end
                return file, {ulx or 0, urx or 1, uly or 0, lly or 1}, {r or 1, g or 1, b or 1, a or 1}
            end
        end
    end
end

local function tooltip(pin)
    if not GameTooltip then return end
    local icon = pin.source
    local enter = icon and type(icon.GetScript) == "function" and icon:GetScript("OnEnter")
    if enter then
        -- The addon's own tooltip, moved beside WalkMap's copy.
        pcall(enter, icon)
        if GameTooltip:IsShown() then
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", 4, 4)
            pin.borrowed = true
            return
        end
    end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(pin.addonName ~= "" and pin.addonName or WalkMapL("Map marker"))
    GameTooltip:AddLine(WalkMapL("From another addon"), 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function makePin(index, canvas)
    local pin = pool[index]
    if pin then return pin end
    pin = WalkMapProfile.CreateFrame("Frame", nil, canvas)
    pin:SetFrameLevel((canvas:GetFrameLevel() or 1) + 2)
    pin:EnableMouse(true)
    if pin.EnableGamePadButton then pin:EnableGamePadButton(false) end
    pin.texture = pin:CreateTexture(nil, "ARTWORK")
    pin.texture:SetAllPoints(pin)
    pin:SetScript("OnEnter", tooltip)
    pin:SetScript("OnLeave", function(self)
        local icon = self.source
        local leave = self.borrowed and icon and type(icon.GetScript) == "function" and icon:GetScript("OnLeave")
        self.borrowed = nil
        if leave then pcall(leave, icon) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    pool[index] = pin
    return pin
end

local function place(pin, canvas)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", canvas, "TOPLEFT", pin.mapPercentX * canvas:GetWidth(),
        -pin.mapPercentY * canvas:GetHeight())
end

function addonPins.Hide()
    shownMap, nextAt = nil, 0
    for _, pin in ipairs(pool) do pin:Hide() end
end

-- At most once a second on the same map (the map calls this often).
function addonPins.Refresh(mapID, force)
    local canvas = WalkMapCore and WalkMapCore.canvas
    if not canvas or type(mapID) ~= "number" or not on() then addonPins.Hide() return end
    local now = GetTime()
    if not force and mapID == shownMap and now < nextAt then return end
    nextAt = now + 1
    local pins, hbd = library("HereBeDragons-Pins-2.0"), library("HereBeDragons-2.0")
    if not (pins and hbd and type(pins.worldmapPins) == "table") then addonPins.Hide() return end
    shownMap = mapID
    local from, count = owners(pins), 0
    for icon, data in pairs(pins.worldmapPins) do
        if count >= MAX_PINS then break end
        local addon = from[icon]
        if addon and type(icon) == "table" then
            local x, y = addonPins.Place(data, mapID, hbd)
            local file, coords, color
            if x then file, coords, color = lookOf(icon) end
            if file then
                count = count + 1
                local pin = makePin(count, canvas)
                local width = type(icon.GetWidth) == "function" and icon:GetWidth() or 0
                local size = math.max(10, math.min(28, (width and width > 0) and width or 16))
                pin:SetSize(size, size)
                pin.texture:SetTexture(file)
                pin.texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                pin.texture:SetVertexColor(color[1], color[2], color[3], color[4])
                pin.source, pin.addonName, pin.pinName = icon, addon, addon
                pin.mapPercentX, pin.mapPercentY = x, y
                place(pin, canvas)
                pin:Show()
            end
        end
    end
    for i = count + 1, #pool do pool[i]:Hide() end
end

function addonPins.Reposition()
    local canvas = WalkMapCore and WalkMapCore.canvas
    if not canvas or not shownMap then return end
    for _, pin in ipairs(pool) do
        if pin:IsShown() and pin.mapPercentX then place(pin, canvas) end
    end
end

function addonPins.Pins() return pool end
