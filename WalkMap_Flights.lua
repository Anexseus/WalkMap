-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Flight times: how long each flight takes, from ForeverDB.net players'
-- measured times (WalkMap_ForeverDBData.lua) and your own: WalkMap times every
-- flight you take and keeps it for the whole account
-- (WalkMapSettings.measuredFlights). Your own time comes first, then
-- ForeverDB's, then one shared by guild, group or friends. Times for routes
-- ForeverDB lacks (some Tanaris routes, for example) are shared with guild,
-- group and online friends (WalkMap_Learn "F1"). The flight master's
-- map shows the time in the tooltip of each destination, and a small bar
-- shows the time left while you fly; on a route with no time the bar counts up.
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
-- Times WalkMap used to learn and share before 1.14.26: no longer kept.
if type(WalkMapSettings) == "table" then
    WalkMapSettings.flightTimes, WalkMapSettings.sharedFlightTimes = nil, nil
end
local function charState()
    return type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings or nil
end

function flights.Key(from, to)
    if type(from) ~= "string" or type(to) ~= "string" or from == "" or to == "" then return nil end
    return from .. ">" .. to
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

-- Your own timed flights, for routes ForeverDB has no time for:
-- measuredFlights["From, Zone>To, Zone"] = {seconds, flights} (average of the
-- last few; a flight path's speed is fixed, so they agree within seconds).
local function measured()
    if type(WalkMapSettings) ~= "table" then return nil end
    if type(WalkMapSettings.measuredFlights) ~= "table" then WalkMapSettings.measuredFlights = {} end
    return WalkMapSettings.measuredFlights
end
-- shared: true = only a time from someone else, false = only your own.
function flights.MeasuredTime(from, to, shared)
    local key, list = flights.Key(from, to), measured()
    local entry = key and list and list[key]
    if type(entry) ~= "table" or type(entry[1]) ~= "number" then return nil end
    if shared ~= nil and (entry[3] and true or false) ~= shared then return nil end
    return entry[1]
end
local function remember(from, to, seconds)
    local key, list = flights.Key(from, to), measured()
    if not (key and list and on()) then return end
    if type(seconds) ~= "number" or seconds < 10 or seconds > 1800 then return end
    local entry = type(list[key]) == "table" and not list[key][3] and list[key] or nil
    local n = entry and math.min(tonumber(entry[2]) or 1, 4) or 0
    local old = entry and tonumber(entry[1]) or seconds
    list[key] = {math.floor((old * n + seconds) / (n + 1) + 0.5), n + 1}
    -- Others use ForeverDB's time where it has one, so only the rest goes out.
    if not flights.ForeverTime(from, to) and WalkMapLearn and WalkMapLearn.ShareFlight then
        pcall(WalkMapLearn.ShareFlight, from, to, list[key][1])
    end
end

function flights.Time(from, to)
    if not flights.Key(from, to) then return nil end
    return flights.MeasuredTime(from, to, false) or flights.ForeverTime(from, to)
        or flights.MeasuredTime(from, to, true)
end
-- A time from a guild member, group member or friend (WalkMap_Learn "F1"):
-- taken for a route that has no ForeverDB time and none of your own.
-- Entries from others are marked shared ({seconds, flights, true}).
function flights.Heard(from, to, seconds)
    seconds = tonumber(seconds)
    local key, list = flights.Key(from, to), measured()
    if not (key and list and seconds) or seconds < 10 or seconds > 1800 then return false end
    if flights.ForeverTime(from, to) then return false end
    local entry = list[key]
    if type(entry) == "table" and not entry[3] then return false end
    if type(entry) == "table" then
        local n = math.min(tonumber(entry[2]) or 1, 4)
        list[key] = {math.floor(((tonumber(entry[1]) or seconds) * n + seconds) / (n + 1) + 0.5), n + 1, true}
        return false
    end
    list[key] = {math.floor(seconds + 0.5), 1, true}
    return true
end
-- Your own timed flights, to share after login (up to 20 go out).
function flights.Own()
    local own = {}
    for key, entry in pairs(measured() or {}) do
        local from, to = tostring(key):match("^(.-)>(.+)$")
        if type(entry) == "table" and not entry[3] and type(entry[1]) == "number"
            and from and not flights.ForeverTime(from, to) then own[key] = entry[1] end
    end
    return own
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
        bar.text:SetText(where .. "  " .. flights.Format(elapsed))
    end
    bar:Show()
end

local function makeBar()
    if bar or not CreateFrame then return end
    bar = WalkMapProfile.CreateFrame("Frame", "WalkMapFlightBar", UIParent)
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
    if landed and flying and flying.timed ~= false and GetTime then
        remember(flying.from, flying.to, GetTime() - flying.at)
    end
    local state = charState()
    if state then state.flightNow = nil end
    flying = nil
    if bar then bar:Hide() end
end

local watcher = CreateFrame and WalkMapProfile.CreateFrame("Frame") or nil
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
    if WalkMapReplay and WalkMapReplay.Flight then pcall(WalkMapReplay.Flight, from, to) end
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
        flying = {from = saved.from, to = saved.to, at = saved.at, timed = false}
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
    local seconds = flights.Time(from, to)
    if seconds then return WalkMapL("Flight time") .. ": " .. flights.Format(seconds) end
    return nil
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
