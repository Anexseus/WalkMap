-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- NPCs WalkMap learns while you play, for places QuestieDB does not know
-- yet (Forever's new zones): when you open a vendor, trainer, bank, flight
-- master, auction house, stable or innkeeper, WalkMap keeps its name, title
-- and where you stand, for all your characters (WalkMapSettings.learnedNpcs,
-- by NPC ID), and mailboxes you use where QuestieDB has none
-- (WalkMapSettings.learnedMail). They join Places like QuestieDB's. An NPC QuestieDB knows
-- QuestieDB already shows in Places is never kept; once QuestieDB's data puts
-- an NPC in Places, the learned copy is dropped.
WalkMapLearn = WalkMapLearn or {}
local learn = WalkMapLearn

-- NPC flags as in QuestieDB, from what the NPC opened.
local VENDOR, FLIGHT, TRAINER, BANK, AUCTION, STABLE, REPAIR = 4, 8, 16, 256, 4096, 8192, 16384
local EVENTS = {
    MERCHANT_SHOW = VENDOR, TAXIMAP_OPENED = FLIGHT, TRAINER_SHOW = TRAINER,
    BANKFRAME_OPENED = BANK, AUCTION_HOUSE_SHOW = AUCTION, PET_STABLE_SHOW = STABLE,
    GOSSIP_SHOW = 0,
}

local function store()
    if type(WalkMapSettings) ~= "table" then return nil end
    if type(WalkMapSettings.learnedNpcs) ~= "table" then WalkMapSettings.learnedNpcs = {} end
    return WalkMapSettings.learnedNpcs
end
local function knows(id)
    return WalkMapLiveDB and WalkMapLiveDB.KnowsNpc and WalkMapLiveDB.KnowsNpc(id) or false
end
local function hasFlag(flags, mask) return math.floor((flags or 0) / mask) % 2 == 1 end

local function npcID()
    local guid = UnitGUID and UnitGUID("npc")
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" then return nil end
    return tonumber(id)
end

-- The NPC's title ("Innkeeper", "Trade Supplies") from its tooltip.
local scanTip
local function title()
    if not CreateFrame then return "" end
    if not scanTip then
        scanTip = WalkMapProfile.CreateFrame("GameTooltip", "WalkMapLearnTip", nil, "GameTooltipTemplate")
    end
    scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    pcall(scanTip.SetUnit, scanTip, "npc")
    local line = _G["WalkMapLearnTipTextLeft2"]
    local text = line and line.GetText and line:GetText() or nil
    scanTip:Hide()
    if type(text) ~= "string" or text == "" then return "" end
    local levelWord = type(LEVEL) == "string" and LEVEL or "Level"
    if text:find(levelWord, 1, true) then return "" end
    return (text:gsub("^<", ""):gsub(">$", ""))
end

local function where()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local position = C_Map.GetPlayerMapPosition(mapID, "player")
    local x, y
    if position and position.GetXY then x, y = position:GetXY() end
    if not (x and y) or x <= 0 or y <= 0 or x >= 1 or y >= 1 then return nil end
    -- Inside a building with its own small map (an inn, a barracks): the
    -- place goes on the zone map around it, where Places shows it.
    local types = Enum and Enum.UIMapType or {}
    for _ = 1, 3 do
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        if not info or not (info.mapType == types.Micro or info.mapType == types.Orphan) then break end
        local parent = info.parentMapID
        local ok, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, mapID, parent)
        if not (parent and parent > 0 and ok and left and right and top and bottom
            and right > left and bottom > top) then break end
        mapID, x, y = parent, left + x * (right - left), top + y * (bottom - top)
    end
    return mapID, math.floor(x * 10000 + 0.5) / 100, math.floor(y * 10000 + 0.5) / 100
end

local function factionCode()
    local group = UnitFactionGroup and UnitFactionGroup("npc")
    return group == "Alliance" and "A" or group == "Horde" and "H" or "AH"
end

-- Learned NPCs into WalkMapData.services (entry[8] = true marks them).
function learn.Merge()
    local saved = store()
    if not saved or type(WalkMapData) ~= "table" then return end
    WalkMapData.services = WalkMapData.services or {}
    for _, list in pairs(WalkMapData.services) do
        for i = #list, 1, -1 do
            if list[i][8] == true then table.remove(list, i) end
        end
    end
    local live = WalkMapLiveDB
    for id, npc in pairs(saved) do
        if knows(id) then
            saved[id] = nil
        elseif type(npc) == "table" and npc.map and npc.x and npc.y and live and live.RolesFor then
            local list = WalkMapData.services[npc.map] or {}
            WalkMapData.services[npc.map] = list
            for _, role in ipairs(live.RolesFor(npc.title, npc.flags)) do
                list[#list + 1] = {npc.x, npc.y, npc.name, npc.faction or "AH", role[1], role[2],
                    npc.title or "", true}
            end
        end
    end
    -- QuestieDB's zeppelin masters and dockmasters right at one of ForeverDB.net's docks: the dock replaces them.
    for mapID, list in pairs(WalkMapData.services) do
        for i = #list, 1, -1 do
            local entry = list[i]
            if entry[5] == "transport" and entry[8] ~= true and learn.NearStaticDock(mapID, entry[1], entry[2]) then
                table.remove(list, i)
            end
        end
    end
    -- Boats, zeppelins and the tram from ForeverDB.net (WalkMap_ForeverDBData.lua).
    for mapID, docks in pairs(learn.StaticDocks()) do
        local list = WalkMapData.services[mapID] or {}
        WalkMapData.services[mapID] = list
        for _, dock in ipairs(docks) do
            local ride = tonumber(dock[5]) or 0
            list[#list + 1] = {dock[1], dock[2], dock[3], dock[4] or "AH", "transport", "",
                ride >= 30 and (WalkMapL("About %d min on board"):format(math.max(1, math.floor(ride / 60 + 0.5)))) or "", true,
                dock[6] and {"map", dock[6]} or nil}
        end
    end
    -- Dungeon and raid entrances from ForeverDB.net.
    for mapID, entrances in pairs(learn.StaticEntrances()) do
        local list = WalkMapData.services[mapID] or {}
        WalkMapData.services[mapID] = list
        for _, entrance in ipairs(entrances) do
            list[#list + 1] = {entrance[1], entrance[2], entrance[3], "AH", "entrance", "", "", true,
                {"dungeon", entrance[4], entrance[3]}}
        end
    end
    -- Dungeon entrances and boats/zeppelins found by going through them.
    local portals = WalkMapSettings.learnedPortals
    if type(portals) == "table" then
        -- Boats and zeppelins learned before ForeverDB.net's docks came: replaced by them.
        for i = #portals, 1, -1 do
            if type(portals[i]) ~= "table" or portals[i].kind ~= "entrance" then table.remove(portals, i) end
        end
        for _, portal in ipairs(portals) do
            if type(portal) == "table" and portal.map and portal.x and portal.y and portal.name then
                local list = WalkMapData.services[portal.map] or {}
                WalkMapData.services[portal.map] = list
                if not (portal.kind ~= "entrance" and learn.NearStaticDock(portal.map, portal.x, portal.y))
                    and not (portal.kind == "entrance" and learn.NearStaticEntrance(portal.map, portal.x, portal.y)) then
                    list[#list + 1] = {portal.x, portal.y, portal.name, "AH",
                        portal.kind == "entrance" and "entrance" or "transport", "", "", true,
                        portal.kind == "entrance" and {"dungeon", nil, portal.name} or nil}
                end
            end
        end
    end
    -- Mailboxes used where QuestieDB has none near.
    local mail = WalkMapSettings.learnedMail
    if type(mail) == "table" then
        for i = #mail, 1, -1 do
            local box = mail[i]
            if type(box) ~= "table" or learn.MailboxKnown(box.map, box.x, box.y) then
                table.remove(mail, i)
            else
                local list = WalkMapData.services[box.map] or {}
                WalkMapData.services[box.map] = list
                list[#list + 1] = {box.x, box.y, "Mailbox", "AH", "mail", "", "", true}
            end
        end
    end
    if WalkMapExtras and WalkMapExtras.Invalidate then WalkMapExtras.Invalidate() end
end

-- ForeverDB.net's docks ({x, y, name, faction, ride seconds} per map), or none.
function learn.StaticDocks()
    return type(WalkMapForeverDB) == "table" and type(WalkMapForeverDB.docks) == "table" and WalkMapForeverDB.docks or {}
end
function learn.NearStaticDock(mapID, x, y)
    for _, dock in ipairs(learn.StaticDocks()[mapID] or {}) do
        if (dock[1] - x) ^ 2 + (dock[2] - y) ^ 2 < 25 then return true end
    end
    return false
end
function learn.StaticEntrances()
    return type(WalkMapForeverDB) == "table" and type(WalkMapForeverDB.entrances) == "table" and WalkMapForeverDB.entrances or {}
end
function learn.NearStaticEntrance(mapID, x, y)
    for _, entrance in ipairs(learn.StaticEntrances()[mapID] or {}) do
        if (entrance[1] - x) ^ 2 + (entrance[2] - y) ^ 2 < 25 then return true end
    end
    return false
end

-- A mailbox QuestieDB (not WalkMap) has within about 1.5% of the map.
function learn.MailboxKnown(mapID, x, y)
    for _, entry in ipairs((WalkMapData and WalkMapData.services or {})[mapID] or {}) do
        if entry[5] == "mail" and entry[8] ~= true and (entry[1] - x) ^ 2 + (entry[2] - y) ^ 2 < 2.25 then
            return true
        end
    end
    return false
end

function learn.MailboxUsed()
    if type(WalkMapSettings) ~= "table" then return end
    local mapID, x, y = where()
    if not mapID or learn.MailboxKnown(mapID, x, y) then return end
    WalkMapSettings.learnedMail = type(WalkMapSettings.learnedMail) == "table" and WalkMapSettings.learnedMail or {}
    for _, box in ipairs(WalkMapSettings.learnedMail) do
        if box.map == mapID and (box.x - x) ^ 2 + (box.y - y) ^ 2 < 1 then return end
    end
    table.insert(WalkMapSettings.learnedMail, {map = mapID, x = x, y = y})
    learn.Merge()
    if learn.Announce then learn.Announce("M", {map = mapID, x = x, y = y}) end
end

local function note(text)
    learn.last = text
    if WalkMapExtras and WalkMapExtras.DebugEvent then pcall(WalkMapExtras.DebugEvent, "Learn: " .. text) end
end

function learn.Seen(flag)
    local id = npcID()
    if not id then return end
    if knows(id) then note(tostring(UnitName and UnitName("npc")) .. " (" .. id .. "): QuestieDB has it") return end
    local saved = store()
    if not saved then return end
    local mapID, x, y = where()
    local npc = saved[id]
    if not npc then
        if not mapID then return end
        npc = {}
        saved[id] = npc
    end
    npc.name = UnitName and UnitName("npc") or npc.name
    local text = title()
    if text ~= "" then npc.title = text end
    if mapID then npc.map, npc.x, npc.y = mapID, x, y end
    npc.faction = factionCode()
    local flags = npc.flags or 0
    if flag > 0 and not hasFlag(flags, flag) then flags = flags + flag end
    if flag == VENDOR and CanMerchantRepair and CanMerchantRepair() and not hasFlag(flags, REPAIR) then
        flags = flags + REPAIR
    end
    npc.flags = flags
    -- A gossip NPC with no service and no useful title is not kept.
    local roles = WalkMapLiveDB and WalkMapLiveDB.RolesFor and WalkMapLiveDB.RolesFor(npc.title, flags) or {}
    if #roles == 0 then
        saved[id] = nil
        note(tostring(npc.name) .. " (" .. id .. "): no place kind (title \"" .. tostring(npc.title or "") .. "\", flags " .. flags .. ")")
        return
    end
    note(tostring(npc.name) .. " (" .. id .. "): learned as " .. roles[1][1] .. (npc.map and (" on map " .. npc.map) or ""))
    -- Seen yourself now, even if a guildmate shared it first.
    local changed = npc.shared or npc.sentFlags ~= flags or npc.sentMap ~= npc.map
    npc.shared = nil
    learn.Merge()
    if changed and learn.Announce then
        npc.sentFlags, npc.sentMap = flags, npc.map
        learn.Announce("N", npc, id)
    end
end

-- Quest NPCs you talk to: where they stand, by NPC ID
-- (WalkMapSettings.learnedSpots). Used only where QuestieDB has no real place
-- for a quest's finisher (none, or a stand-in on the giver's spot).
function learn.Spot(id)
    local spots = type(WalkMapSettings) == "table" and WalkMapSettings.learnedSpots
    local spot = type(spots) == "table" and spots[id]
    if type(spot) == "table" and spot.map and spot.x and spot.y then return spot end
end
function learn.SpotSeen(id, mapID, x, y, shared)
    if type(WalkMapSettings) ~= "table" or not (id and mapID and x and y) then return false end
    WalkMapSettings.learnedSpots = type(WalkMapSettings.learnedSpots) == "table" and WalkMapSettings.learnedSpots or {}
    local spots = WalkMapSettings.learnedSpots
    local old = spots[id]
    if shared and old then return false end
    if old and old.map == mapID and (old.x - x) ^ 2 + (old.y - y) ^ 2 < 1 then return false end
    local count = 0
    for _ in pairs(spots) do count = count + 1 end
    if not old and count >= 400 then return false end
    spots[id] = {map = mapID, x = x, y = y, shared = shared or nil}
    if WalkMapLiveDB and WalkMapLiveDB.ForgetTurnIns then WalkMapLiveDB.ForgetTurnIns() end
    return true
end
function learn.QuestNpc()
    local id = npcID()
    if not (id and WalkMapLiveDB and WalkMapLiveDB.NeedsSpot and WalkMapLiveDB.NeedsSpot(id)) then return end
    local mapID, x, y = where()
    if id and mapID and learn.SpotSeen(id, mapID, x, y) then
        note(tostring(UnitName and UnitName("npc")) .. " (" .. id .. "): quest NPC spot " .. mapID .. " " .. x .. ", " .. y)
        if learn.Announce then learn.Announce("T", {map = mapID, x = x, y = y}, id) end
    end
end

function learn.Status()
    local saved, count, shared, known = store(), 0, 0, 0
    for id, npc in pairs(saved or {}) do
        count = count + 1
        if type(npc) == "table" and npc.shared then shared = shared + 1 end
        if knows(id) then known = known + 1 end
    end
    local boxes, sharedBoxes = 0, 0
    for _, box in ipairs(type(WalkMapSettings) == "table" and type(WalkMapSettings.learnedMail) == "table"
        and WalkMapSettings.learnedMail or {}) do
        boxes = boxes + 1
        if box.shared then sharedBoxes = sharedBoxes + 1 end
    end
    local portals = type(WalkMapSettings) == "table" and type(WalkMapSettings.learnedPortals) == "table"
        and #WalkMapSettings.learnedPortals or 0
    return ("%d NPC(s) (%d from others), %d mailbox(es) (%d from others)%s, %d boat/entrance spot(s); sharing %s, sent %d, heard %d; last: %s; last loading screen: %s"):format(
        count, shared, boxes, sharedBoxes, known > 0 and (", " .. known .. " now in QuestieDB") or "", portals,
        learn.SharingOn() and "on" or "off", learn.sent or 0, learn.heard or 0, learn.last or "nothing yet",
        learn.loading or "none")
end

-- ---------------------------------------------------- entrances and transport
-- A loading screen you did not cast your way through (no hearthstone, portal
-- or summon in the last 20 s, not dead, not flying): into a dungeon or raid,
-- where you stood is its entrance; to another continent, where you stood is
-- a boat or zeppelin, and so is where you came out.
local before, lastCast = nil, -1000
local function continentOf(mapID)
    local types = Enum and Enum.UIMapType or {}
    for _ = 1, 6 do
        local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        if not info then return nil end
        if info.mapType == types.Continent then return mapID end
        mapID = info.parentMapID
    end
end
local function mapName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or nil
end
function learn.Portal(kind, mapID, x, y, name, shared)
    if type(WalkMapSettings) ~= "table" or not (mapID and x and y and type(name) == "string" and name ~= "") then
        return false
    end
    -- Boats, zeppelins, the tram and portals all come from ForeverDB.net now; none are learned.
    if kind == "transport" then return false end
    if kind == "entrance" and learn.NearStaticEntrance(mapID, x, y) then return false end
    WalkMapSettings.learnedPortals = type(WalkMapSettings.learnedPortals) == "table" and WalkMapSettings.learnedPortals or {}
    local list = WalkMapSettings.learnedPortals
    for _, portal in ipairs(list) do
        if portal.kind == kind and portal.map == mapID and portal.name == name
            and (portal.x - x) ^ 2 + (portal.y - y) ^ 2 < 9 then return false end
    end
    if #list >= 200 then return false end
    list[#list + 1] = {kind = kind, map = mapID, x = x, y = y, name = name, shared = shared or nil}
    learn.Merge()
    if not shared and learn.Announce then learn.Announce("P", list[#list]) end
    note(kind .. " " .. name .. " on map " .. mapID)
    return true
end
-- On a boat or zeppelin you stand still while the world moves: speed 0 but
-- a new position. The ride's first such moment is where you boarded, and
-- where it stops (or you walk off) is where you arrived.
local samples, arriving, sampleWait = {}, nil, 0
local function riding(a, b)
    return a and b and a.map == b.map and a.speed == 0 and b.speed == 0
        and ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) > 0.0004
end
local function sample()
    if IsInInstance and IsInInstance() then return end
    local mapID, x, y = where()
    if not mapID then return end
    local speed = GetUnitSpeed and GetUnitSpeed("player") or 1
    local now = {map = mapID, x = x, y = y, speed = speed, t = GetTime and GetTime() or 0,
        flying = (IsFlying and IsFlying()) or (UnitOnTaxi and UnitOnTaxi("player")) or nil}
    local last = samples[#samples]
    -- Not in the air (flight path or a flying mount): only ground paths count.
    if last and last.map ~= mapID and now.t - last.t < 2 and not now.flying and not last.flying then
        pcall(learn.Crossed, samples[#samples - 1], last, now)
    end
    samples[#samples + 1] = now
    if #samples > 240 then table.remove(samples, 1) end
    if arriving then
        local last = samples[#samples - 1]
        if riding(last, now) then arriving.still = 0
        else arriving.still = (arriving.still or 0) + 1 end
        if speed > 0 or arriving.still >= 6 or now.t - arriving.t > 300 then
            learn.Portal("transport", mapID, x, y, arriving.name)
            local dock = arriving.dock
            if dock and dock.map then learn.Portal("transport", dock.map, dock.x, dock.y, "To " .. (mapName(mapID) or "?")) end
            arriving = nil
        end
    end
end
learn.SampleNow = sample
function learn.Tick(elapsed)
    sampleWait = sampleWait - (elapsed or 0)
    if sampleWait > 0 then return end
    sampleWait = 0.5
    pcall(sample)
end
-- Zone crossings: where you walk (or ride, or swim) from one zone into the
-- next on the same continent, by your own feet - the natural paths. Kept on
-- both maps (WalkMapSettings.learnedCrossings): on the zone you left, an
-- arrow pointing the way you went; on the zone you entered, one pointing back.
local function zoneOf(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local zone = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    return info and info.mapType == zone and info or nil
end
function learn.Crossing(fromMap, x, y, toMap, angle, shared)
    if type(WalkMapSettings) ~= "table" or not (fromMap and x and y and toMap and angle) then return false end
    WalkMapSettings.learnedCrossings = type(WalkMapSettings.learnedCrossings) == "table"
        and WalkMapSettings.learnedCrossings or {}
    local list = WalkMapSettings.learnedCrossings
    for _, crossing in ipairs(list) do
        -- Matched on where it was learned, even if you have moved its arrow since.
        local cx, cy = crossing.ox or crossing.x, crossing.oy or crossing.y
        if crossing.map == fromMap and crossing.to == toMap and (cx - x) ^ 2 + (cy - y) ^ 2 < 16 then
            if not shared then crossing.count = (crossing.count or 1) + 1; crossing.shared = nil end
            return false
        end
    end
    if #list >= 400 then return false end
    list[#list + 1] = {map = fromMap, x = x, y = y, to = toMap, angle = angle, shared = shared or nil}
    if WalkMapCrossings and WalkMapCrossings.Learned then WalkMapCrossings.Learned(fromMap) end
    if not shared and learn.Announce then learn.Announce("C", list[#list]) end
    return true
end
function learn.Crossed(before2, before, now)
    if not learn.CrossingsOn() then return end
    local a, b = zoneOf(before.map), zoneOf(now.map)
    if not (a and b) or a.parentMapID ~= b.parentMapID then return end
    -- The way you went, on the map you left (map y grows downwards).
    local dx, dy = 0, 0
    if before2 and before2.map == before.map then dx, dy = before.x - before2.x, before.y - before2.y end
    if dx == 0 and dy == 0 then return end
    local out = math.atan2(-dy, dx)
    local back = out + math.pi
    if back > math.pi then back = back - 2 * math.pi end
    learn.Crossing(before.map, before.x, before.y, now.map, out)
    learn.Crossing(now.map, now.x, now.y, before.map, back)
    note("crossing " .. before.map .. " -> " .. now.map)
end

local function boarded()
    local index = #samples
    if index < 2 or not riding(samples[index - 1], samples[index]) then return samples[index] end
    while index > 2 and riding(samples[index - 2], samples[index - 1]) do index = index - 1 end
    return samples[index - 1]
end

-- At sea the boat is often off every zone map (no position), so the last
-- place you had one stands in: the ride's start if you were riding.
function learn.LeavingWorld()
    local inside = IsInInstance and IsInInstance()
    if inside then before = nil return end
    local mapID, x, y = where()
    local dock = boarded()
    if mapID then before = {map = mapID, x = x, y = y, boarded = dock}
    elseif dock then before = {map = dock.map, x = dock.x, y = dock.y, boarded = dock}
    else before = nil end
    learn.loading = before and ("left map " .. before.map) or "left with no position"
end
local function currentContinent()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    return mapID and continentOf(mapID), mapID
end
function learn.EnteringWorld(isLogin, isReload)
    local from = before
    before = nil
    if isLogin or isReload or not from or not GetTime then return end
    if GetTime() - lastCast < 20 then learn.loading = "after a cast (hearthstone/portal)" return end
    if (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
    local inside, kind = false, nil
    if IsInInstance then inside, kind = IsInInstance() end
    if inside then
        if kind == "party" or kind == "raid" then
            local name = GetInstanceInfo and GetInstanceInfo()
            learn.Portal("entrance", from.map, from.x, from.y, name)
        end
        return
    end
    local a, b = continentOf(from.map), currentContinent()
    learn.loading = ("from map %s (continent %s) to continent %s"):format(tostring(from.map), tostring(a), tostring(b))
    if a and b and a ~= b then
        local dock = from.boarded or from
        local mapID = where()
        if mapID and dock.map then
            learn.Portal("transport", dock.map, dock.x, dock.y, "To " .. (mapName(mapID) or "?"))
            dock = nil
        end
        -- Where you get off is learned when the ride stops (and, if you were
        -- still at sea, where you got on is named after it then).
        arriving = {name = "To " .. (mapName(from.map) or "?"), t = GetTime(), still = 0, dock = dock}
    end
    samples = {}
end
-- Only long casts count (a hearthstone, a teleport or a portal takes 10 s),
-- not a buff cast just before walking into a dungeon.
local longCast
function learn.CastStart(spellID)
    longCast = nil
    if not (UnitCastingInfo and spellID) then return end
    local _, _, _, startMs, endMs = UnitCastingInfo("player")
    if startMs and endMs and endMs - startMs >= 5000 then longCast = spellID end
end
function learn.Cast(spellID)
    if spellID == nil or spellID == longCast then lastCast = GetTime and GetTime() or 0 end
    longCast = nil
end

-- ------------------------------------------------------------------ sharing
-- What one WalkMap user learns reaches guildmates and group members with
-- WalkMap: hidden addon messages, prefix "WalkMapLearn", one place each,
-- at most one every 30 seconds (your own position goes every 10 s), and
-- after logging in at most 20 of your earlier finds, starting after 2 min. Only NPC ID, name, title, map, position,
-- flags and faction are sent - nothing about who found it. Taken in only
-- from guild, party and raid; QuestieDB's own data and your own findings
-- always win, and a shared copy is forgotten once QuestieDB has it.
-- Settings > Map > Share places you learn (on by default) turns both off.
local PREFIX = "WalkMapLearn"
local GAP, MAX_HEARD, MAX_PER_SENDER = 30, 600, 200
learn.sent, learn.heard = 0, 0
function learn.SharingOn()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.shareLearned == false)
end
-- Zone crossings have their own switches (Settings > Map), all on unless
-- turned off; sharing and receiving only while learning is on.
local function charSetting(key, default)
    local value = type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings[key]
    if value == nil then return default end
    return value == true
end
function learn.CrossingsOn() return charSetting("zoneCrossings", true) end
function learn.CrossingsShareOn() return learn.CrossingsOn() and charSetting("crossingShare", true) end
function learn.CrossingsReceiveOn() return learn.CrossingsOn() and charSetting("crossingReceive", true) end
-- May this message go out? Zone crossings ("C1") follow their own switch.
function learn.MaySend(text)
    if type(text) == "string" and text:sub(1, 3) == "C1;" then return learn.CrossingsShareOn() end
    return learn.SharingOn()
end
local function secret(value) return issecretvalue and issecretvalue(value) or false end
local function clean(text) return (tostring(text or ""):gsub("[|;]", ""):sub(1, 60)) end

local function channels()
    local list = {}
    if IsInGuild and IsInGuild() then list[#list + 1] = "GUILD" end
    if IsInRaid and IsInRaid() then list[#list + 1] = "RAID"
    elseif IsInGroup and IsInGroup() then list[#list + 1] = "PARTY" end
    return list
end
-- Online friends on your friends list (flight times also go to them).
local function onlineFriends()
    local list = {}
    if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then return list end
    local ok, count = pcall(C_FriendList.GetNumFriends)
    for i = 1, (ok and not secret(count) and tonumber(count)) or 0 do
        local okInfo, f = pcall(C_FriendList.GetFriendInfoByIndex, i)
        if okInfo and type(f) == "table" and not secret(f.connected) and f.connected
            and type(f.name) == "string" and not secret(f.name) and #list < 20 then
            list[#list + 1] = f.name
        end
    end
    return list
end
local function isFriend(name)
    if type(name) ~= "string" then return false end
    local short = name:match("^([^%-]+)") or name
    for _, friend in ipairs(onlineFriends()) do
        if friend == name or (friend:match("^([^%-]+)") or friend) == short then return true end
    end
    return false
end

local queue, wait = {}, 0
local sender = CreateFrame and WalkMapProfile.CreateFrame("Frame") or nil
local function pump(_, elapsed)
    wait = wait - (elapsed or 0)
    if wait > 0 then return end
    local text = table.remove(queue, 1)
    if not text then sender:SetScript("OnUpdate", nil) return end
    wait = GAP
    if not learn.MaySend(text) then return end
    for _, channel in ipairs(channels()) do
        if C_ChatInfo and C_ChatInfo.SendAddonMessage then
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel)
            learn.sent = learn.sent + 1
        end
    end
    -- Flight times also go to online friends.
    if text:sub(1, 3) == "F1;" and C_ChatInfo and C_ChatInfo.SendAddonMessage then
        for _, friend in ipairs(onlineFriends()) do
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "WHISPER", friend)
            learn.sent = learn.sent + 1
        end
    end
end
local function enqueue(text)
    if not learn.MaySend(text) or #queue >= 60 then return end
    for _, waiting in ipairs(queue) do if waiting == text then return end end
    queue[#queue + 1] = text
    if sender then sender:SetScript("OnUpdate", pump) end
end

-- "N1;id;map;x;y;flags;faction;name;title" or "M1;map;x;y".
function learn.Encode(kind, entry, id)
    if kind == "N" then
        return ("N1;%d;%d;%.2f;%.2f;%d;%s;%s;%s"):format(id, entry.map, entry.x, entry.y,
            entry.flags or 0, entry.faction or "AH", clean(entry.name), clean(entry.title))
    end
    if kind == "F" then
        return ("F1;%d;%s;%s"):format(entry.seconds or 0, clean(entry.from), clean(entry.to))
    end
    if kind == "P" then
        return ("P1;%s;%d;%.2f;%.2f;%s"):format(entry.kind, entry.map, entry.x, entry.y, clean(entry.name))
    end
    if kind == "C" then
        return ("C1;%d;%.2f;%.2f;%d;%.2f"):format(entry.map, entry.ox or entry.x, entry.oy or entry.y, entry.to, entry.angle)
    end
    if kind == "T" then
        return ("T1;%d;%d;%.2f;%.2f"):format(id, entry.map, entry.x, entry.y)
    end
    return ("M1;%d;%.2f;%.2f"):format(entry.map, entry.x, entry.y)
end
function learn.Announce(kind, entry, id)
    if type(entry) ~= "table" or (kind ~= "F" and not entry.map) then return end
    enqueue(learn.Encode(kind, entry, id))
end

local fromSender = {}
local function validPlace(map, x, y)
    if not (map and x and y) or x <= 0 or x >= 100 or y <= 0 or y >= 100 then return false end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info ~= nil
end
function learn.Heard(text, channel, from)
    if secret(text) or secret(from) or type(text) ~= "string" then return end
    if text:sub(1, 3) == "C1;" then
        if not learn.CrossingsReceiveOn() then return end
    elseif not learn.SharingOn() then return end
    if channel == "WHISPER" then
        -- Only flight times, and only from someone on your friends list.
        if text:sub(1, 3) ~= "F1;" or not isFriend(from) then return end
    elseif channel ~= "GUILD" and channel ~= "PARTY" and channel ~= "RAID" then return end
    local me = UnitName and UnitName("player")
    if type(from) ~= "string" or (me and (from == me or from:match("^([^%-]+)") == me)) then return end
    fromSender[from] = (fromSender[from] or 0) + 1
    if fromSender[from] > MAX_PER_SENDER or learn.heard >= MAX_HEARD then return end
    local parts = {}
    for part in (text .. ";"):gmatch("([^;]*);") do parts[#parts + 1] = part end
    if parts[1] == "N1" then
        local id, map, x, y, flags = tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4]),
            tonumber(parts[5]), tonumber(parts[6])
        local faction, name, title = parts[7], parts[8], parts[9] or ""
        if not (id and flags and flags >= 0 and flags < 65536 and validPlace(map, x, y)) then return end
        if faction ~= "A" and faction ~= "H" and faction ~= "AH" then return end
        if type(name) ~= "string" or name == "" or #name > 60 then return end
        local saved = store()
        if not saved or saved[id] or knows(id) then return end
        saved[id] = {name = name, title = title, map = map, x = x, y = y, flags = flags,
            faction = faction, shared = true}
        learn.heard = learn.heard + 1
        learn.Merge()
    elseif parts[1] == "F1" then
        local seconds, from, to = tonumber(parts[2]), parts[3], parts[4]
        if seconds and type(from) == "string" and type(to) == "string" and from ~= "" and to ~= ""
            and not from:find(">", 1, true) and not to:find(">", 1, true)
            and WalkMapFlights and WalkMapFlights.Heard and WalkMapFlights.Heard(from, to, seconds) then
            learn.heard = learn.heard + 1
        end
    elseif parts[1] == "P1" then
        local kind, map, x, y, name = parts[2], tonumber(parts[3]), tonumber(parts[4]), tonumber(parts[5]), parts[6]
        if (kind == "entrance" or kind == "transport") and validPlace(map, x, y)
            and type(name) == "string" and name ~= "" and #name <= 60
            and learn.Portal(kind, map, x, y, name, true) then
            learn.heard = learn.heard + 1
        end
    elseif parts[1] == "C1" then
        local map, x, y, to, angle = tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4]),
            tonumber(parts[5]), tonumber(parts[6])
        if validPlace(map, x, y) and to and zoneOf(to) and angle and math.abs(angle) <= 4
            and learn.Crossing(map, x, y, to, angle, true) then
            learn.heard = learn.heard + 1
        end
    elseif parts[1] == "T1" then
        local id, map, x, y = tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4]), tonumber(parts[5])
        if id and validPlace(map, x, y) and learn.SpotSeen(id, map, x, y, true) then
            learn.heard = learn.heard + 1
        end
    elseif parts[1] == "M1" then
        local map, x, y = tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4])
        if not validPlace(map, x, y) or learn.MailboxKnown(map, x, y) then return end
        WalkMapSettings.learnedMail = type(WalkMapSettings.learnedMail) == "table" and WalkMapSettings.learnedMail or {}
        for _, box in ipairs(WalkMapSettings.learnedMail) do
            if box.map == map and (box.x - x) ^ 2 + (box.y - y) ^ 2 < 1 then return end
        end
        table.insert(WalkMapSettings.learnedMail, {map = map, x = x, y = y, shared = true})
        learn.heard = learn.heard + 1
        learn.Merge()
    end
end

-- A flight you just timed goes out at once (guild, group and online friends).
function learn.ShareFlight(from, to, seconds)
    if type(seconds) ~= "number" then return end
    enqueue(learn.Encode("F", {from = from, to = to, seconds = math.floor(seconds + 0.5)}))
end

-- After logging in, what you found yourself (not what others shared) goes
-- out once more, slowly, for guildmates who were offline when you found it.
function learn.ShareOwn()
    local count = 0
    for id, npc in pairs(store() or {}) do
        if type(npc) == "table" and not npc.shared and npc.map and count < 20 then
            enqueue(learn.Encode("N", npc, id)); count = count + 1
        end
    end
    for _, box in ipairs(type(WalkMapSettings.learnedMail) == "table" and WalkMapSettings.learnedMail or {}) do
        if not box.shared and count < 20 then enqueue(learn.Encode("M", box)); count = count + 1 end
    end
    for _, portal in ipairs(type(WalkMapSettings.learnedPortals) == "table" and WalkMapSettings.learnedPortals or {}) do
        if not portal.shared and count < 30 then enqueue(learn.Encode("P", portal)); count = count + 1 end
    end
    local crossings = 0
    for _, crossing in ipairs(type(WalkMapSettings.learnedCrossings) == "table" and WalkMapSettings.learnedCrossings or {}) do
        if not crossing.shared and crossings < 30 then
            enqueue(learn.Encode("C", crossing)); crossings = crossings + 1
        end
    end
    -- Your own flight times, up to 20 more.
    local flown = 0
    for key, seconds in pairs(WalkMapFlights and WalkMapFlights.Own and WalkMapFlights.Own() or {}) do
        local from, to = tostring(key):match("^(.-)>(.+)$")
        if from and to and type(seconds) == "number" and flown < 20 then
            enqueue(learn.Encode("F", {from = from, to = to, seconds = seconds}))
            flown = flown + 1
        end
    end
end

if CreateFrame then
    local watcher = WalkMapProfile.CreateFrame("Frame")
    for event in pairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, event) end
    pcall(watcher.RegisterEvent, watcher, "MAIL_SHOW")
    for _, event in ipairs({"PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_SUCCEEDED", "CONFIRM_SUMMON"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    for _, event in ipairs({"QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_DETAIL", "QUEST_GREETING"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    pcall(watcher.RegisterEvent, watcher, "CHAT_MSG_ADDON")
    pcall(watcher.RegisterEvent, watcher, "PLAYER_LOGIN")
    watcher:SetScript("OnUpdate", function(_, elapsed) learn.Tick(elapsed) end)
    watcher:SetScript("OnEvent", function(_, event, prefix, text, channel, from)
        if event == "CHAT_MSG_ADDON" then
            if prefix == PREFIX then pcall(learn.Heard, text, channel, from) end
            return
        end
        if event == "PLAYER_LOGIN" then
            if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
                pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
            end
            if C_Timer and C_Timer.After then C_Timer.After(120, function() pcall(learn.ShareOwn) end) end
            return
        end
        if event == "PLAYER_LEAVING_WORLD" then pcall(learn.LeavingWorld) return end
        if event == "PLAYER_ENTERING_WORLD" then pcall(learn.EnteringWorld, prefix, text) return end
        if event == "UNIT_SPELLCAST_START" then
            if prefix == "player" then pcall(learn.CastStart, channel) end
            return
        end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if prefix == "player" then learn.Cast(channel) end
            return
        end
        if event == "CONFIRM_SUMMON" then learn.Cast() return end
        if event == "MAIL_SHOW" then pcall(learn.MailboxUsed) return end
        if event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" or event == "QUEST_DETAIL"
            or event == "QUEST_GREETING" or event == "GOSSIP_SHOW" then
            -- Only quest NPCs QuestieDB has no real place for.
            pcall(learn.QuestNpc)
            if event ~= "GOSSIP_SHOW" then return end
        end
        pcall(learn.Seen, EVENTS[event] or 0)
    end)
end
