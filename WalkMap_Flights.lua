-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Flight times: how long each flight takes, learned from your own flights
-- (else ForeverDB.net players' measured times, else your guild's or group's)
-- and shared by all your characters (WalkMapSettings.flightTimes, keyed
-- "From node>To node" by the flight master's node names). The flight
-- master's map shows the time in the tooltip of each destination, and a
-- small bar shows the time left while you fly. A route you have not flown
-- shows "not flown yet"; the bar then counts up.
--
-- No event names the route you take, so: TakeTaxiNode (the click on a
-- destination) gives where you fly to, the node marked CURRENT where you
-- start; the flight is timed from the moment you are on the taxi until you
-- are not. GetTime keeps running through /reload, so a flight started
-- before a reload is still timed (WalkMapCharacterSettings.flightNow).
WalkMapFlights = WalkMapFlights or {}
local flights = WalkMapFlights

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.flightTimes == false)
end
local function store()
    if type(WalkMapSettings) ~= "table" then return nil end
    if type(WalkMapSettings.flightTimes) ~= "table" then WalkMapSettings.flightTimes = {} end
    return WalkMapSettings.flightTimes
end
local function charState()
    return type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings or nil
end

function flights.Key(from, to)
    if type(from) ~= "string" or type(to) ~= "string" or from == "" or to == "" then return nil end
    return from .. ">" .. to
end
-- Times guildmates and group members flew (WalkMapSettings.sharedFlightTimes);
-- your own always win.
local function sharedStore()
    if type(WalkMapSettings) ~= "table" then return nil end
    if type(WalkMapSettings.sharedFlightTimes) ~= "table" then WalkMapSettings.sharedFlightTimes = {} end
    return WalkMapSettings.sharedFlightTimes
end
-- ForeverDB.net players' measured times (WalkMap_ForeverDBData.lua), keyed by
-- taxi node ID. The flight map names nodes ("Stormwind, Elwynn"), so names are
-- matched to IDs through the game's taxi node lists, else by the place name
-- before the comma when only one node has it.
local idByName
local function nodeIDFor(name)
    local data = type(WalkMapForeverDB) == "table" and WalkMapForeverDB
    if type(name) ~= "string" or not data or type(data.flightNodes) ~= "table" then return nil end
    if not idByName then
        idByName = {}
        local function take(list)
            for _, node in ipairs(type(list) == "table" and list or {}) do
                if type(node) == "table" and type(node.name) == "string" and type(node.nodeID) == "number" then
                    idByName[node.name] = node.nodeID
                end
            end
        end
        if C_TaxiMap then
            for _, mapID in ipairs({1415, 1414, 2521}) do
                if C_TaxiMap.GetTaxiNodesForMap then
                    local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
                    if ok then take(list) end
                end
            end
        end
    end
    if not idByName[name] and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
        local okMap, mapID = pcall(GetTaxiMapID)
        local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, okMap and mapID or nil)
        if ok and type(list) == "table" then
            for _, node in ipairs(list) do
                if type(node) == "table" and type(node.name) == "string" and type(node.nodeID) == "number" then
                    idByName[node.name] = node.nodeID
                end
            end
        end
    end
    if idByName[name] then return idByName[name] end
    local place = name:match("^([^,]+)") or name
    local found
    for id, placeName in pairs(data.flightNodes) do
        if placeName == place then
            if found then return nil end
            found = id
        end
    end
    return found
end
function flights.ForeverTime(from, to)
    local data = type(WalkMapForeverDB) == "table" and WalkMapForeverDB
    if not data or type(data.flightTimes) ~= "table" then return nil end
    local a, b = nodeIDFor(from), nodeIDFor(to)
    local seconds = a and b and data.flightTimes[a .. ">" .. b]
    return type(seconds) == "number" and seconds or nil
end

-- Your own time first, then ForeverDB.net players' (many flights measured),
-- then one from your guild or group. Second value: "own", "foreverdb" or "shared".
function flights.Time(from, to)
    local key, times = flights.Key(from, to), store()
    local seconds = key and times and times[key]
    if type(seconds) == "number" then return seconds, false, "own" end
    seconds = key and flights.ForeverTime(from, to)
    if seconds then return seconds, true, "foreverdb" end
    local shared = key and sharedStore()
    seconds = shared and shared[key]
    if type(seconds) == "number" then return seconds, true, "shared" end
    return nil
end
-- A time heard from a guildmate or group member.
function flights.Heard(from, to, seconds)
    local key = flights.Key(from, to)
    if not key or type(seconds) ~= "number" or seconds < 10 or seconds > 1800 then return false end
    local mine = store()
    if mine and mine[key] then return false end
    local shared = sharedStore()
    if not shared or shared[key] == math.floor(seconds + 0.5) then return false end
    shared[key] = math.floor(seconds + 0.5)
    return true
end
-- Your own times, for sharing after logging in.
function flights.Own()
    return store() or {}
end
function flights.Format(seconds)
    seconds = math.max(0, math.floor((seconds or 0) + 0.5))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
-- "Sentinel Hill, Westfall" -> "Sentinel Hill".
local function shortName(name)
    return type(name) == "string" and (name:match("^([^,]+)") or name) or ""
end

local function nodeName(index)
    if not (TaxiNodeName and index) then return nil end
    local ok, name = pcall(TaxiNodeName, index)
    return ok and type(name) == "string" and name ~= "" and name or nil
end
-- The node the flight master's map marks as where you stand.
function flights.CurrentNode()
    if not (NumTaxiNodes and TaxiNodeGetType) then return nil end
    local okCount, count = pcall(NumTaxiNodes)
    if not okCount or type(count) ~= "number" then return nil end
    for index = 1, count do
        local ok, kind = pcall(TaxiNodeGetType, index)
        if ok and kind == "CURRENT" then return nodeName(index) end
    end
end

-- ------------------------------------------------------------ timing
local pending, flying
local bar

local function isOnTaxi()
    return UnitOnTaxi and UnitOnTaxi("player") and true or false
end

local function updateBar()
    if not bar then return end
    if not (flying and on()) then bar:Hide() return end
    local elapsed = GetTime() - flying.at
    local total = flights.Time(flying.from, flying.to)
    local where = shortName(flying.to)
    if total and total > 0 then
        local left = math.max(0, total - elapsed)
        bar.fill:SetWidth(math.max(1, (bar:GetWidth() - 4) * math.min(1, elapsed / total)))
        bar.fill:Show()
        bar.text:SetText(where .. "  " .. flights.Format(left))
    else
        bar.fill:Hide()
        bar.text:SetText(where .. "  " .. flights.Format(elapsed)
            .. "  |cffa0a0a0(" .. WalkMapL("first flight") .. ")|r")
    end
    bar:Show()
end

local function makeBar()
    if bar or not CreateFrame then return end
    bar = CreateFrame("Frame", "WalkMapFlightBar", UIParent)
    bar:SetSize(260, 22)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -110)
    bar:SetFrameStrata("MEDIUM")
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetColorTexture(0, 0, 0, 0.6)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -2)
    bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 2, 2)
    bar.fill:SetWidth(1)
    bar.fill:SetColorTexture(0.85, 0.65, 0.15, 0.8)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    bar:Hide()
end
flights.Bar = function() makeBar() return bar end

local function finish(landed)
    local state = charState()
    if state then state.flightNow = nil end
    if landed and flying then
        local seconds = GetTime() - flying.at
        local key, times = flights.Key(flying.from, flying.to), store()
        -- Shorter than 10 seconds: not a real flight (a failed start).
        if key and times and seconds >= 10 then
            times[key] = math.floor(seconds + 0.5)
            if WalkMapLearn and WalkMapLearn.Announce then
                pcall(WalkMapLearn.Announce, "F", {from = flying.from, to = flying.to, seconds = times[key]})
            end
        end
    end
    flying = nil
    if bar then bar:Hide() end
end

local watcher = CreateFrame and CreateFrame("Frame") or nil
local nextCheck = 0
local function poll()
    local now = GetTime()
    if now < nextCheck then return end
    nextCheck = now + 0.2
    local taxi = isOnTaxi()
    if pending and not flying then
        if taxi then
            flying = {from = pending.from, to = pending.to, at = now}
            pending = nil
            local state = charState()
            if state then state.flightNow = {from = flying.from, to = flying.to, at = now} end
        elseif now - pending.clicked > 15 then
            pending = nil
        end
    elseif flying and not taxi then
        finish(true)
    end
    updateBar()
    if not pending and not flying and watcher then watcher:SetScript("OnUpdate", nil) end
end
local function watch()
    if watcher then
        nextCheck = 0
        watcher:SetScript("OnUpdate", poll)
    end
end

-- The click on a destination (the flight master's map is open).
function flights.OnTakeTaxi(index)
    local from, to = flights.CurrentNode(), nodeName(index)
    if not (from and to) then return end
    pending = {from = from, to = to, clicked = GetTime()}
    makeBar()
    watch()
end

function flights.Flying() return flying end

-- After a login or /reload while flying.
local function resume()
    local state = charState()
    local saved = state and state.flightNow
    if type(saved) ~= "table" then return end
    if isOnTaxi() and type(saved.at) == "number" and saved.at <= GetTime() then
        flying = {from = saved.from, to = saved.to, at = saved.at}
        makeBar()
        watch()
    else
        state.flightNow = nil
    end
end

-- ------------------------------------------------------- flight map tooltip
function flights.TooltipLine(index)
    if not on() then return nil end
    local from, to = flights.CurrentNode(), nodeName(index)
    if not from or not to or from == to then return nil end
    local seconds, _, source = flights.Time(from, to)
    if seconds then
        local note = source == "foreverdb" and WalkMapL("ForeverDB.net players")
            or source == "shared" and WalkMapL("from your guild or group") or nil
        return WalkMapL("Flight time") .. ": " .. flights.Format(seconds)
            .. (note and ("  |cffa0a0a0(" .. note .. ")|r") or "")
    end
    return WalkMapL("Flight time") .. ": " .. WalkMapL("not flown yet")
end
local function addTooltip(index)
    local line = flights.TooltipLine(index)
    if line and GameTooltip and GameTooltip:IsShown() then
        GameTooltip:AddLine(line, 0.6, 0.85, 1)
        GameTooltip:Show()
    end
end

local hookedPin
local function hookFlightMap()
    -- The newer flight map (Blizzard_FlightMap), when this build uses it.
    local mixin = FlightMap_FlightPointPinMixin
    if hookedPin or type(mixin) ~= "table" or type(mixin.OnMouseEnter) ~= "function" then return end
    hookedPin = true
    hooksecurefunc(mixin, "OnMouseEnter", function(pin)
        local data = pin and pin.taxiNodeData
        if data and data.slotIndex then addTooltip(data.slotIndex) end
    end)
end

if hooksecurefunc then
    if type(TakeTaxiNode) == "function" then
        hooksecurefunc("TakeTaxiNode", function(index) pcall(flights.OnTakeTaxi, index) end)
    end
    -- The classic flight map (TaxiFrame): each destination button's OnEnter.
    if type(TaxiNodeOnButtonEnter) == "function" then
        hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
            if button and button.GetID then pcall(addTooltip, button:GetID()) end
        end)
    end
    pcall(hookFlightMap)
end

if watcher then
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:RegisterEvent("ADDON_LOADED")
    watcher:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" then
            if name == "Blizzard_FlightMap" then pcall(hookFlightMap) end
        elseif not flying then
            resume()
        end
    end)
end

-- Settings > Map > Flight times turned off or on.
function flights.SettingChanged()
    updateBar()
end
