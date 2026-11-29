-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- NPCs WalkMap learns while you play, for places QuestieDB does not know
-- yet (Forever's new zones): when you open a vendor, trainer, bank, flight
-- master, auction house, stable or innkeeper, WalkMap keeps its name, title
-- and where you stand, for all your characters (WalkMapSettings.learnedNpcs,
-- by NPC ID), and mailboxes you use where QuestieDB has none
-- (WalkMapSettings.learnedMail). They join Places like QuestieDB's. An NPC QuestieDB knows
-- is never kept or shown: once QuestieDB has it, the learned copy is dropped.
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
        scanTip = CreateFrame("GameTooltip", "WalkMapLearnTip", nil, "GameTooltipTemplate")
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
end

function learn.Seen(flag)
    local id = npcID()
    if not id or knows(id) then return end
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
    if #roles == 0 then saved[id] = nil return end
    learn.Merge()
end

function learn.Status()
    local saved, count, known = store(), 0, 0
    for id in pairs(saved or {}) do
        count = count + 1
        if knows(id) then known = known + 1 end
    end
    return ("%d learned NPC(s)%s"):format(count, known > 0 and (", " .. known .. " now in QuestieDB") or "")
end

if CreateFrame then
    local watcher = CreateFrame("Frame")
    for event in pairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, event) end
    pcall(watcher.RegisterEvent, watcher, "MAIL_SHOW")
    watcher:SetScript("OnEvent", function(_, event)
        if event == "MAIL_SHOW" then pcall(learn.MailboxUsed) return end
        pcall(learn.Seen, EVENTS[event] or 0)
    end)
end
