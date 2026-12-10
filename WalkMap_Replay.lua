-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Replay your day: WalkMap notes where you go (a point every few seconds
-- while you move), where you die, and the money you get or spend at
-- vendors, the auction house, the mailbox, trainers and flight masters, from
-- loot and from quests, and a red dot for each monster you kill. Your route
-- while flying or as a ghost is drawn in its own colour. Zones >
-- Replay your day plays it back on the map: your route is drawn as you went,
-- a skull shows where you died and the money floats up where it happened.
-- Kept per character for 7 days; a day you keep stays until you let it go.
-- On unless turned off (Settings > Map > Replay your day): off, nothing is
-- noted and the menu entry is gone.
WalkMapReplay = WalkMapReplay or {}
local replay = WalkMapReplay

local DAYS = 7            -- days kept, besides the ones you keep
local MAX_POINTS = 20000  -- per day
local MAX_EVENTS = 5000   -- per day
local EVERY = 3           -- seconds between position checks
local MOVE = 40           -- smallest step noted (0.4 % of the map; map units are 0-10000)
local GAP = 180           -- seconds without a point: the route breaks there
local JUMP = 1500         -- a bigger jump on one map (hearth, portal) breaks it too
local MERGE = 5           -- money of one kind within this many seconds is added up
local SPEEDS = {30, 60, 120, 300, 600}

local function on()
    return not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.dayReplay == false)
end
replay.On = on

-- ------------------------------------------------------------ the days

local function now() return (time and time()) or (os and os.time and os.time()) or 0 end
local function dateOf(format, at)
    local fn = date or (os and os.date)
    if not fn then return nil end
    local ok, value = pcall(fn, format, at)
    return ok and value or nil
end
-- "2026-12-07" and the seconds since that day's midnight.
local function today()
    local at = now()
    local key = dateOf("%Y-%m-%d", at) or "day"
    local parts = dateOf("*t", at)
    local seconds = type(parts) == "table" and ((parts.hour or 0) * 3600 + (parts.min or 0) * 60 + (parts.sec or 0)) or 0
    return key, seconds
end
replay.Today = today

local function days()
    if type(WalkMapCharacterSettings) ~= "table" then return nil end
    if type(WalkMapCharacterSettings.replayDays) ~= "table" then WalkMapCharacterSettings.replayDays = {} end
    return WalkMapCharacterSettings.replayDays
end

-- A day: p = {t, map, x, y, t, map, x, y, ...} (flat, x/y 0-10000),
-- e = {{t, kind, map, x, y, copper}, ...}, d = yards walked or ridden,
-- m = {[point number] = how you travelled} for points not on foot,
-- g = {t, copper, level, ...} what you had (money and level) as it changed,
-- s = {{from, to}, ...} the times you were logged in,
-- keep = true when you keep it. Events also hold "xp" (amount) and "level"
-- (the new level).
local function day(key)
    local list = days()
    if not list then return nil end
    local entry = list[key]
    if type(entry) ~= "table" then
        entry = {p = {}, e = {}, d = 0}
        list[key] = entry
    end
    entry.p, entry.e, entry.d, entry.m = entry.p or {}, entry.e or {}, entry.d or 0, entry.m or {}
    entry.s = entry.s or {}
    entry.g = entry.g or {}
    return entry
end

-- Newest first.
function replay.Days()
    local keys = {}
    for key, entry in pairs(days() or {}) do
        if type(entry) == "table" and ((entry.p and #entry.p > 0) or (entry.e and #entry.e > 0)) then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys, function(a, b) return a > b end)
    return keys
end
function replay.Day(key) local list = days() return list and list[key] or nil end

-- The 7 newest days stay, and every day you keep; older ones go.
function replay.Prune()
    local list = days()
    if not list then return end
    local keys = {}
    for key in pairs(list) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return a > b end)
    local kept = 0
    for _, key in ipairs(keys) do
        local entry = list[key]
        if type(entry) ~= "table" then list[key] = nil
        elseif not entry.keep then
            kept = kept + 1
            if kept > DAYS then list[key] = nil end
        end
    end
end

function replay.Keep(key, keep)
    local entry = replay.Day(key)
    if entry then entry.keep = keep and true or nil end
end

-- ------------------------------------------------------------ noting

-- Zone maps only: for a moment (at login, on a boat) the game can name the
-- continent or the world, and playback jumped there and back.
local zoneLevel = {}
local function isZone(map)
    if zoneLevel[map] == nil then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        local zone = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
        zoneLevel[map] = not (info and type(info.mapType) == "number" and info.mapType < zone)
    end
    return zoneLevel[map]
end
replay.IsZone = isZone

local function position()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okMap, map = pcall(C_Map.GetBestMapForUnit, "player")
    if not okMap or type(map) ~= "number" or not isZone(map) then return nil end
    local okPos, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not okPos or not pos or not pos.GetXY then return nil end
    local x, y = pos:GetXY()
    if not (x and y) or (x <= 0 and y <= 0) or x >= 1 or y >= 1 then return nil end
    return map, math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5)
end

-- Yards between two points on one map (nil when the game cannot tell).
local function yards(map, x1, y1, x2, y2)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok1, _, a = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x1 / 10000, y1 / 10000))
    local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x2 / 10000, y2 / 10000))
    if not (ok1 and ok2 and a and b and a.GetXY and b.GetXY) then return nil end
    local ax, ay = a:GetXY()
    local bx, by = b:GetXY()
    if not (ax and ay and bx and by) then return nil end
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- On a flight path, a ghost, or neither.
-- How you travelled: on a flight path, carried by a boat or zeppelin, as a
-- ghost, in combat, swimming, mounted, or on foot (nil). Idea from
-- Travelogue: something carries you when you move clearly faster than your
-- own speed (GetUnitSpeed, hidden in combat).
local function flag(fn, ...)
    if not fn then return false end
    local ok, value = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(value)) then return false end
    return value and true or false
end
local function mode(observed)
    if flag(UnitOnTaxi, "player") then return "fly" end
    if flag(UnitIsGhost, "player") then return "ghost" end
    local combat = flag(UnitAffectingCombat, "player")
    if observed and not combat and GetUnitSpeed then
        local ok, own = pcall(GetUnitSpeed, "player")
        if ok and type(own) == "number" and not (issecretvalue and issecretvalue(own))
            and observed >= 5 and observed > own + 3 then
            return "boat"
        end
    end
    if combat then return "combat" end
    if flag(IsSwimming) then return "swim" end
    if flag(IsMounted) then return "mount" end
    return nil
end
replay.Mode = mode

local last -- {key, t, map, x, y}
function replay.Note()
    if not on() then return false end
    local map, x, y = position()
    if not map then return false end
    local key, t = today()
    local entry = day(key)
    if not entry then return false end
    local observed, distance
    if last and last[1] == key and last[3] == map then
        local dx, dy = x - last[4], y - last[5]
        if dx * dx + dy * dy < MOVE * MOVE then return false end
        if t - last[2] <= GAP and dx * dx + dy * dy <= JUMP * JUMP then
            distance = yards(map, last[4], last[5], x, y)
            if distance and t > last[2] then observed = distance / (t - last[2]) end
        end
    end
    if #entry.p >= MAX_POINTS * 4 then return false end
    local how = mode(observed)
    -- Distance walked or ridden: not on a flight path or a boat.
    if distance and distance < 2000 and how ~= "fly" and how ~= "boat" then entry.d = entry.d + distance end
    local p = entry.p
    p[#p + 1], p[#p + 2], p[#p + 3], p[#p + 4] = t, map, x, y
    if how then entry.m[#p / 4] = how end
    last = {key, t, map, x, y}
    return true
end

-- Money: where it came from, by what is open (or just closed).
local open, until_ = {}, {}
local function clock() return GetTime and GetTime() or 0 end
local function source()
    local at = clock()
    for _, kind in ipairs({"repair", "vendor", "auction", "mail", "trainer", "flight", "quest", "loot"}) do
        if open[kind] or (until_[kind] and until_[kind] >= at) then return kind end
    end
    return nil
end
replay.Source = source

local function event(kind, copper, extra)
    if not on() then return end
    local map, x, y = position()
    local key, t = today()
    local entry = day(key)
    if not entry or #entry.e >= MAX_EVENTS then return end
    if not map and last and last[1] == key then map, x, y = last[3], last[4], last[5] end
    -- No place (in a dungeon) and nothing this session (a /reload in
    -- there): the day's last step outside.
    if not map and #entry.p >= 4 then
        local p = entry.p
        map, x, y = p[#p - 2], p[#p - 1], p[#p]
    end
    if not map then return end
    local list = entry.e
    local previous = list[#list]
    if copper and previous and previous[2] == kind and t - previous[1] <= MERGE
        and (previous[6] > 0) == (copper > 0) then
        previous[6] = previous[6] + copper
        return
    end
    list[#list + 1] = {t, kind, map, x, y, copper, extra}
end

-- What you have now (money and level), for the route's tooltip.
local function snapshot()
    if not on() then return end
    local copper = GetMoney and GetMoney()
    local lvl = UnitLevel and UnitLevel("player")
    if type(copper) ~= "number" or type(lvl) ~= "number" then return end
    local key, t = today()
    local entry = day(key)
    if not entry or #entry.g >= 9000 then return end
    local g = entry.g
    if g[#g - 1] == copper and g[#g] == lvl then return end
    g[#g + 1], g[#g + 2], g[#g + 3] = t, copper, lvl
end
replay.Snapshot = snapshot

local money
local function moneyChanged()
    local current = GetMoney and GetMoney()
    if type(current) ~= "number" then return end
    local before = money
    money = current
    snapshot()
    if not before or current == before then return end
    local kind = source()
    if kind then event(kind, current - before) end
end
replay.MoneyChanged = moneyChanged

local OPENS = {MERCHANT_SHOW = "vendor", AUCTION_HOUSE_SHOW = "auction", MAIL_SHOW = "mail",
    LOOT_OPENED = "loot", QUEST_COMPLETE = "quest", TRAINER_SHOW = "trainer", TAXIMAP_OPENED = "flight"}
local CLOSES = {MERCHANT_CLOSED = "vendor", AUCTION_HOUSE_CLOSED = "auction", MAIL_CLOSED = "mail",
    LOOT_CLOSED = "loot", QUEST_FINISHED = "quest", TRAINER_CLOSED = "trainer", TAXIMAP_CLOSED = "flight"}
-- How long after closing money still counts (a flight is paid as the map closes).
local GRACE = {flight = 3}
-- Repairing all at a vendor: the money it costs is a repair.
if hooksecurefunc and RepairAllItems then
    pcall(hooksecurefunc, "RepairAllItems", function() until_.repair = clock() + 2 end)
end
-- Fishing: the loot window of a catch (IsFishingLoot), and a moment after it
-- for the loot lines in the chat.
local fishingUntil = 0
-- Gathering: herbs, ore (mining) and skins, from the gathering spell you
-- cast, for the loot that follows.
local gathering = {kind = nil, untilAt = 0}
local GATHER_SPELLS = {herb = 2366, ore = 2575, skin = 8613}
local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and type(name) == "string" then return name end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok and type(name) == "string" then return name end
    end
end
-- Which gathering a spell is (by its name, so every rank counts).
function replay.GatherKind(spellID)
    if type(spellID) ~= "number" then return nil end
    for kind, id in pairs(GATHER_SPELLS) do if spellID == id then return kind end end
    local name = spellName(spellID)
    if not name or (issecretvalue and issecretvalue(name)) then return nil end
    for kind, id in pairs(GATHER_SPELLS) do if spellName(id) == name then return kind end end
    return nil
end

local watcher = WalkMapProfile.CreateFrame("Frame")
local wait = 0
-- Time played: stretches of the day you were logged in.
function replay.Played()
    if not on() then return end
    local key, t = today()
    local entry = day(key)
    if not entry then return end
    local s = entry.s
    local stretch = s[#s]
    if stretch and stretch[2] <= t and t - stretch[2] <= 3 * EVERY + 1 then stretch[2] = t
    else s[#s + 1] = {t, t} end
end

watcher:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - (elapsed or 0)
    if wait > 0 then return end
    wait = EVERY
    replay.Played()
    replay.Note()
end)

-- XP: what you gained since the last update (across a level up too).
local xp, xpMax, level
local function readXP()
    if not (UnitXP and UnitXPMax and UnitLevel) then return nil end
    return UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
end
function replay.XPChanged()
    local current, max, lvl = readXP()
    if type(current) ~= "number" or type(lvl) ~= "number" then return end
    if xp and level then
        local gained
        -- A level up. The game can lower your XP before it raises your
        -- level: XP going down is the level up too (XP is never lost), and
        -- the late level is then not counted again.
        if lvl > level or (lvl == level and current < xp) then
            gained = math.max(0, (xpMax or 0) - xp) + current
            if lvl == level then lvl = level + 1 end
            event("level", lvl)
            snapshot()
        else
            gained = current - xp
        end
        if gained and gained > 0 then event("xp", gained) end
    end
    xp, xpMax, level = current, max, lvl
end
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_MONEY",
    "QUEST_TURNED_IN", "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "MAIL_SHOW", "MAIL_CLOSED", "LOOT_OPENED", "LOOT_CLOSED", "QUEST_COMPLETE", "QUEST_FINISHED",
    "TRAINER_SHOW", "TRAINER_CLOSED", "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "PARTY_KILL", "PLAYER_XP_UPDATE",
    "CHAT_MSG_LOOT", "ZONE_CHANGED_NEW_AREA", "UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM", "UNIT_SPELLCAST_SUCCEEDED",
    "PLAYER_UNGHOST", "PLAYER_ALIVE", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "UNIT_TARGET",
    "LEARNED_SPELL_IN_TAB", "CHAT_MSG_SKILL", "CHAT_MSG_COMBAT_FACTION_CHANGE"}) do
    pcall(watcher.RegisterEvent, watcher, event)
end
-- A monster you (or your pet) dealt the killing blow to. The game's own
-- PARTY_KILL event: the combat log event is protected in this client.
local function secret(value) return issecretvalue and issecretvalue(value) or false end
-- An elite (rare elite, boss) you can still see: your target, focus, mouseover
-- or your pet's target. Its classification ("elite", "rare", "rareelite",
-- "worldboss") and its name, or nil.
local SPECIAL = {elite = true, rare = true, rareelite = true, worldboss = true}
local function eliteOf(guid)
    if not (UnitGUID and UnitClassification) then return nil end
    for _, unit in ipairs({"target", "focus", "mouseover", "pettarget"}) do
        local ok, same = pcall(function() return UnitGUID(unit) == guid end)
        if ok and same then
            local done, class = pcall(UnitClassification, unit)
            if done and not secret(class) and SPECIAL[class] then
                local named, name = pcall(UnitName, unit)
                if not named or type(name) ~= "string" or secret(name) then name = nil end
                return class, name
            end
            return nil
        end
    end
    return nil
end
-- Older days noted only "elite".
local function isElite(e) return SPECIAL[e[7] or ""] and e[7] ~= "rare" or false end
local function isRare(e) return e[7] == "rare" or e[7] == "rareelite" or e[7] == "worldboss" end
replay.IsElite, replay.IsRare = isElite, isRare
-- Names of monsters around you (target, mouseover, nameplates, your pet's
-- target), so a kill can be noted by name, and the enemy you fought last.
local nameOf, nameCount = {}, 0
local lastEnemy -- {name, at}
local function rememberUnit(unit)
    if not (UnitGUID and UnitName) then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or secret(guid) or not guid:find("^Creature") then return end
    local okName, name = pcall(UnitName, unit)
    if not okName or type(name) ~= "string" or secret(name) then return end
    if not nameOf[guid] then
        nameCount = nameCount + 1
        if nameCount > 400 then nameOf, nameCount = {}, 1 end
    end
    nameOf[guid] = name
    if UnitCanAttack then
        local okAttack, hostile = pcall(UnitCanAttack, "player", unit)
        if okAttack and hostile == true and (unit == "target" or unit == "pettarget") then lastEnemy = {name, clock()} end
    end
end
replay.RememberUnit = rememberUnit
local function killer()
    rememberUnit("target")
    if lastEnemy and clock() - lastEnemy[2] < 30 then return lastEnemy[1] end
    return nil
end

local function killed(source, target)
    if not UnitGUID or type(source) ~= "string" or type(target) ~= "string" then return end
    if secret(source) or secret(target) then return end
    if source ~= UnitGUID("player") and source ~= UnitGUID("pet") then return end
    if target:find("^Creature") or target:find("^Vehicle") then
        local class, name = eliteOf(target)
        name = name or nameOf[target]
        event("kill", nil, class)
        if name then
            local entry = day((today()))
            local list = entry and entry.e
            if list and list[#list] and list[#list][2] == "kill" then list[#list][8] = name end
        end
    end
end

-- Dungeons, raids, battlegrounds: the game gives no place in there, so
-- WalkMap notes going in and coming out, with the name, at the last place
-- outside. A /reload inside does not note it twice.
local function lastVisit(entry)
    for i = #entry.e, 1, -1 do
        local kind = entry.e[i][2]
        if kind == "enter" or kind == "leave" then return entry.e[i] end
    end
end
function replay.Instance()
    if not on() or not IsInInstance then return end
    local ok, inside, kind = pcall(IsInInstance)
    if not ok then return end
    local entry = day((today()))
    if not entry then return end
    local visit = lastVisit(entry)
    local name
    if inside and kind ~= "none" and GetInstanceInfo then
        local done, instanceName = pcall(GetInstanceInfo)
        if done and type(instanceName) == "string" and not secret(instanceName) then name = instanceName end
    end
    if inside and kind ~= "none" then
        if visit and visit[2] == "enter" and visit[7] == name then return end
        if visit and visit[2] == "enter" then event("leave", nil, visit[7]) end
        event("enter", nil, name or "?")
    elseif visit and visit[2] == "enter" then
        event("leave", nil, visit[7])
    end
end

-- The quest you hand in, by name: from the game's quest data, or the
-- title of the reward window that was open.
local rewardTitle
local function questTitle(questID)
    local title
    if questID and C_QuestLog then
        if C_QuestLog.GetTitleForQuestID then
            local ok, value = pcall(C_QuestLog.GetTitleForQuestID, questID)
            if ok then title = value end
        end
        if not title and C_QuestLog.GetQuestInfo then
            local ok, value = pcall(C_QuestLog.GetQuestInfo, questID)
            if ok then title = value end
        end
    end
    if type(title) ~= "string" or secret(title) or title == "" then title = rewardTitle end
    return title
end
replay.QuestTitle = questTitle

-- ---------- More of the day: fine items you got, zones you came to, places
-- you discovered, your hearthstone and your flights.
local function pattern(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
    text = text:gsub("%%%d?%%?%$?s", "(.+)"):gsub("%%%d?%%?%$?d", "(%%d+)")
    return "^" .. text .. "$"
end
local QUALITY_BY_COLOR = {["ff0070dd"] = 3, ["ffa335ee"] = 4, ["ffff8000"] = 5, ["ffe6cc80"] = 6}
replay.ITEM_COLORS = {[3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80"}
function replay.Looted(text)
    if type(text) ~= "string" or secret(text) then return end
    local mine = false
    for _, key in ipairs({"LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
        "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE"}) do
        local p = pattern(_G[key])
        if p and text:match(p) then mine = true break end
    end
    if not mine then return end
    -- The item's link: |cnIQ<quality>:|Hitem:...|h[Name]|h|r in Forever, or
    -- the older |cff<colour>|Hitem:...|h[Name]|h|r.
    local itemString, name = text:match("|H(item:[^|]*)|h%[(.-)%]|h")
    if not name then return end
    local count = tonumber(text:match("|h|r%s*x(%d+)")) or tonumber(text:match("x(%d+)%.?%s*$")) or 1
    local quality = tonumber(text:match("|cnIQ(%d+):"))
    if not quality then
        local color = text:match("|c(%x%x%x%x%x%x%x%x)|Hitem")
        quality = color and QUALITY_BY_COLOR[color:lower()]
    end
    local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local classID, subclassID
    if info then
        local ok, _, _, _, _, _, class, subclass = pcall(info, itemString)
        if ok then classID, subclassID = class, subclass end
    end
    if not quality and GetItemInfo then
        local ok, _, _, value = pcall(GetItemInfo, itemString)
        if ok and type(value) == "number" then quality = value end
    end
    -- Without the gathering spell seen (its id or name can differ): an herb
    -- or ore by the item's kind (Trade Goods: Herb, Metal & Stone).
    if not (gathering.kind and gathering.untilAt > clock()) and classID == 7 then
        if subclassID == 9 then gathering.kind, gathering.untilAt = "herb", clock() + 1
        elseif subclassID == 7 then gathering.kind, gathering.untilAt = "ore", clock() + 1 end
    end
    -- Gathered: an herb, ore or a skin.
    if gathering.kind and gathering.untilAt > clock() then
        event("gather", nil, name)
        local entry = day((today()))
        if entry then entry.e[#entry.e][8] = count entry.e[#entry.e][9] = gathering.kind end
    -- A catch: every fish counts, whatever its quality.
    elseif fishingUntil > clock() then
        event("fish", nil, name)
        local entry = day((today()))
        if entry then entry.e[#entry.e][8] = count end
    end
    if quality and quality >= 3 then event("item", nil, name) local entry = day((today())) entry.e[#entry.e][8] = quality end
end
function replay.Zone()
    if IsInInstance then
        local ok, inside = pcall(IsInInstance)
        if ok and inside then return end
    end
    local name = GetZoneText and GetZoneText()
    if type(name) ~= "string" or name == "" or secret(name) then return end
    local entry = day((today()))
    for i = #entry.e, 1, -1 do
        if entry.e[i][2] == "zone" then
            if entry.e[i][7] == name then return end
            break
        end
    end
    event("zone", nil, name)
end
function replay.Discovered(text)
    if type(text) ~= "string" or secret(text) then return end
    for _, key in ipairs({"ERR_ZONE_EXPLORED_XP", "ERR_ZONE_EXPLORED"}) do
        local p = pattern(_G[key])
        local place = p and text:match(p)
        if place then
            -- The same message can come as an info and as a system line.
            local entry = day((today()))
            local last = entry and entry.e[#entry.e]
            if last and last[2] == "discover" and last[7] == place and clock() - (replay.lastDiscover or -100) < 5 then return end
            replay.lastDiscover = clock()
            event("discover", nil, place)
            return
        end
    end
end
-- Taken from WalkMap_Flights.lua's click on a flight path.
function replay.Flight(from, to)
    if not on() or type(from) ~= "string" or type(to) ~= "string" then return end
    event("taxi", nil, from)
    local entry = day((today()))
    entry.e[#entry.e][8] = to
end
local HEARTHSTONE, TAME_BEAST = 8690, 1515
-- Small wins: a new spell, a pet tamed, a profession every 25 points, a new
-- standing with a faction.
function replay.Skill(text)
    if type(text) ~= "string" or secret(text) then return end
    local p = pattern(_G.SKILL_RANK_UP)
    local skill, rank = nil, nil
    if p then skill, rank = text:match(p) end
    rank = tonumber(rank)
    if skill and rank and rank % 25 == 0 then
        event("skill", nil, skill)
        local entry = day((today()))
        entry.e[#entry.e][8] = rank
    end
end
function replay.Standing(text)
    if type(text) ~= "string" or secret(text) then return end
    local p = pattern(_G.FACTION_STANDING_CHANGED)
    local standing, faction = nil, nil
    if p then standing, faction = text:match(p) end
    if not (standing and faction) then return end
    local entry = day((today()))
    local last = entry and entry.e[#entry.e]
    if last and last[2] == "standing" and last[7] == faction and last[8] == standing then return end
    event("standing", nil, faction)
    entry.e[#entry.e][8] = standing
end
function replay.Learned(spellID)
    if secret(spellID) then return end
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, value = pcall(C_Spell.GetSpellName, spellID)
        if ok then name = value end
    end
    if not name and GetSpellInfo then
        local ok, value = pcall(GetSpellInfo, spellID)
        if ok then name = value end
    end
    if type(name) == "string" and not secret(name) then event("spell", nil, name) end
end
local function tamed()
    local ok, name = pcall(UnitName, "pet")
    if ok and type(name) == "string" and not secret(name) then event("tame", nil, name) end
end

watcher:SetScript("OnEvent", function(_, name, ...)
    if name == "CHAT_MSG_LOOT" then if on() then replay.Looted((...)) end return end
    if name == "PLAYER_TARGET_CHANGED" then rememberUnit("target") return end
    if name == "UPDATE_MOUSEOVER_UNIT" then rememberUnit("mouseover") return end
    if name == "NAME_PLATE_UNIT_ADDED" then local unit = ... if type(unit) == "string" then rememberUnit(unit) end return end
    if name == "UNIT_TARGET" then if (...) == "pet" then rememberUnit("pettarget") end return end
    if name == "LEARNED_SPELL_IN_TAB" then if on() then replay.Learned((...)) end return end
    if name == "CHAT_MSG_SKILL" then if on() then replay.Skill((...)) end return end
    if name == "CHAT_MSG_COMBAT_FACTION_CHANGE" then if on() then replay.Standing((...)) end return end
    if name == "ZONE_CHANGED_NEW_AREA" then if on() then replay.Zone() end return end
    if name == "UI_INFO_MESSAGE" then
        local _, text = ...
        if on() then replay.Discovered(text) end
        return
    end
    if name == "CHAT_MSG_SYSTEM" then
        if on() then replay.Discovered((...)) replay.Standing((...)) end
        return
    end
    if name == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if on() and unit == "player" and not secret(spellID) then
            if spellID == HEARTHSTONE then
                event("hearth")
                local bind = GetBindLocation and GetBindLocation()
                local entry = day((today()))
                if type(bind) == "string" and not secret(bind) then entry.e[#entry.e][7] = bind end
            elseif replay.GatherKind(spellID) then
                gathering.kind, gathering.untilAt = replay.GatherKind(spellID), clock() + 10
            elseif spellID == TAME_BEAST then
                if C_Timer and C_Timer.After then C_Timer.After(1.5, tamed) else tamed() end
            end
        end
        return
    end
    if name == "PARTY_KILL" then
        if on() then killed(...) end
        return
    end
    if name == "PLAYER_XP_UPDATE" then
        if on() then replay.XPChanged() end
        return
    end
    if name == "PLAYER_LOGIN" or name == "PLAYER_ENTERING_WORLD" then
        if GetMoney then money = GetMoney() end
        xp, xpMax, level = readXP()
        replay.Played()
        snapshot()
        if name == "PLAYER_LOGIN" then replay.Prune() end
        if on() then replay.Note() end
        if name == "PLAYER_ENTERING_WORLD" then
            replay.Instance()
            -- The first login: a line about your last day played.
            local initial = ...
            if initial == true and on() and replay.LoginSummary then
                if C_Timer and C_Timer.After then C_Timer.After(8, replay.LoginSummary) else replay.LoginSummary() end
            end
        end
    elseif name == "PLAYER_DEAD" then
        replay.Note()
        event("death")
        local by = killer()
        local entry = day((today()))
        local last = entry and entry.e[#entry.e]
        if by and last and last[2] == "death" then last[8] = by end
        replay.diedAt = clock()
    elseif name == "PLAYER_UNGHOST" or name == "PLAYER_ALIVE" then
        -- Alive again (PLAYER_ALIVE also comes on release, as a ghost).
        local ghost = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
        if replay.diedAt and not ghost then
            local seconds = math.floor(clock() - replay.diedAt + 0.5)
            replay.diedAt = nil
            replay.Note()
            event("revive")
            local entry = day((today()))
            local last = entry and entry.e[#entry.e]
            if last and last[2] == "revive" then last[8] = seconds end
        end
    elseif name == "PLAYER_MONEY" then
        moneyChanged()
    elseif name == "QUEST_TURNED_IN" then
        until_.quest = clock() + 3
        local questID, xpReward = ...
        if not secret(questID) then
            event("turnin", nil, questTitle(questID) or "?")
            local entry = day((today()))
            local last = entry and entry.e[#entry.e]
            if last and last[2] == "turnin" and type(xpReward) == "number" and not secret(xpReward) and xpReward > 0 then
                last[8] = xpReward
            end
        end
        rewardTitle = nil
    elseif OPENS[name] then
        open[OPENS[name]] = true
        if name == "LOOT_OPENED" and IsFishingLoot then
            local ok, fishing = pcall(IsFishingLoot)
            if ok and fishing == true then fishingUntil = clock() + 30 end
        end
        if name == "QUEST_COMPLETE" and GetTitleText then
            local ok, title = pcall(GetTitleText)
            if ok and type(title) == "string" and not secret(title) then rewardTitle = title end
        end
    elseif CLOSES[name] then
        if name == "LOOT_CLOSED" and fishingUntil > clock() then fishingUntil = clock() + 2 end
        if name == "LOOT_CLOSED" and gathering.untilAt > clock() then gathering.untilAt = clock() + 2 end
        open[CLOSES[name]] = nil
        -- Money from the last loot or quest can arrive just after it closes.
        until_[CLOSES[name]] = clock() + (GRACE[CLOSES[name]] or 1.5)
    end
end)

-- Distance walked or ridden, deaths, money in and out.
function replay.Summary(key)
    local entry = replay.Day(key)
    local summary = {yards = 0, deaths = 0, kills = 0, gained = 0, spent = 0}
    if not entry then return summary end
    summary.yards = math.floor((entry.d or 0) + 0.5)
    for _, e in ipairs(entry.e or {}) do
        if e[2] == "death" then summary.deaths = summary.deaths + 1
        elseif e[2] == "kill" then summary.kills = summary.kills + 1
        elseif e[2] ~= "xp" and e[2] ~= "level" and type(e[6]) == "number" then
            if e[6] > 0 then summary.gained = summary.gained + e[6] else summary.spent = summary.spent - e[6] end
        end
    end
    return summary
end

-- Everything up to a time of the day (all of it without one): time played,
-- XP, money in and out, kills, deaths, level ups.
function replay.Totals(key, upTo)
    local entry = replay.Day(key)
    local totals = {played = 0, xp = 0, gained = 0, spent = 0, kills = 0, deaths = 0, levels = 0}
    if not entry then return totals end
    upTo = upTo or math.huge
    for _, stretch in ipairs(entry.s or {}) do
        totals.played = totals.played + math.max(0, math.min(stretch[2], upTo) - stretch[1])
    end
    for _, e in ipairs(entry.e or {}) do
        if e[1] > upTo then break end
        local kind, amount = e[2], e[6]
        if kind == "xp" then totals.xp = totals.xp + (amount or 0)
        elseif kind == "level" then totals.levels = totals.levels + 1
        elseif kind == "kill" then totals.kills = totals.kills + 1
        elseif kind == "death" then totals.deaths = totals.deaths + 1
        elseif type(amount) == "number" then
            if amount > 0 then totals.gained = totals.gained + amount else totals.spent = totals.spent - amount end
        end
    end
    return totals
end

function replay.Status()
    if not on() then return "off" end
    local list = replay.Days()
    local kept = 0
    for _, key in ipairs(list) do if replay.Day(key).keep then kept = kept + 1 end end
    local key = today()
    local entry = replay.Day(key)
    return string.format("on; %d day(s), %d kept; today %d point(s), %d event(s)", #list, kept,
        entry and math.floor(#(entry.p or {}) / 4) or 0, entry and #(entry.e or {}) or 0)
end

-- ------------------------------------------------------------ playback

local panel, lines, skulls, floats, dot, kills = nil, {}, {}, {}, nil, {}
local arrows, arrowCount = {}, 0
-- Money waits its turn: one rises at a time, a little after the last one.
local waiting, nextFloat = {}, 0
local momentSound, visitFloat
local FLOAT_GAP, SOUND_GAP, MAX_WAITING = 0.7, 1.5, 8
local state = {key = nil, t = 0, playing = false, speed = 2, drawnMap = nil, drawn = 0, shown = 0,
    width = 0, events = 0, dotMap = nil}

local function canvas() return WalkMapCore and WalkMapCore.canvas end
-- Skulls, the dot and the money sit above the map's markers.
local layer
local function top()
    if not layer then
        local c = canvas()
        layer = WalkMapProfile.CreateFrame("Frame", nil, c)
        layer:SetAllPoints(c)
        layer:SetFrameLevel((c:GetFrameLevel() or 1) + 9)
        if layer.EnableMouse then layer:EnableMouse(false) end
    end
    return layer
end
local function fmtTime(t)
    t = math.max(0, math.floor(t or 0))
    return string.format("%02d:%02d", math.floor(t / 3600), math.floor(t / 60) % 60)
end
-- "1 [gold] 23 [silver] 45 [copper]" with the icons at a fixed size (the
-- game's GetCoinTextureString drew them too small to see on the map).
local function coins(copper)
    copper = math.abs(math.floor(copper or 0))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t" end
    if s > 0 then parts[#parts + 1] = s .. "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t" end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t" end
    return table.concat(parts, " ")
end
replay.Coins = coins

local function points() local entry = replay.Day(state.key) return entry and entry.p or {} end
local function eventsOf() local entry = replay.Day(state.key) return entry and entry.e or {} end

-- Visits to dungeons (raids, battlegrounds) on the day played: from going
-- in to coming out (or the day's last event), with what happened inside.
local visitCache = {}
local function visits()
    local e = eventsOf()
    if visitCache.key == state.key and visitCache.n == #e then return visitCache.list end
    local list, open = {}, nil
    for _, ev in ipairs(e) do
        if ev[2] == "enter" then
            -- Back in after dying in there (the run back as a ghost).
            local before = list[#list]
            local back = before and before.name == ev[7] and before.deaths > 0 and ev[1] - before.finish < 1800
            open = {start = ev[1], finish = ev[1], name = ev[7], enter = ev, back = back or nil,
                xp = 0, money = 0, kills = 0, elites = 0, deaths = 0, levels = 0}
            list[#list + 1] = open
        elseif open then
            open.finish = ev[1]
            if ev[2] == "leave" then open = nil
            elseif ev[2] == "xp" then open.xp = open.xp + (ev[6] or 0)
            elseif ev[2] == "level" then open.levels = open.levels + 1
            elseif ev[2] == "death" then open.deaths = open.deaths + 1
            elseif ev[2] == "kill" then
                open.kills = open.kills + 1
                if isElite(ev) or isRare(ev) then open.elites = open.elites + 1 end
            elseif type(ev[6]) == "number" then open.money = open.money + ev[6] end
        end
    end
    visitCache = {key = state.key, n = #e, list = list}
    return list
end
replay.Visits = visits
-- Inside a visit (after going in, up to coming out): not drawn one by one.
local function insideVisit(t)
    for _, v in ipairs(visits()) do
        if t > v.start and t <= v.finish then return v end
    end
    return nil
end
replay.InsideVisit = insideVisit

-- Each handed-in quest's money (the "quest" money event a few seconds
-- from it): shown with the quest's name, not on its own.
local pairCache = {}
local function questPairs()
    local events = eventsOf()
    if pairCache.key == state.key and pairCache.n == #events then return pairCache.money, pairCache.used end
    local money, used = {}, {}
    for i, e in ipairs(events) do
        if e[2] == "turnin" then
            for j = math.max(1, i - 4), math.min(#events, i + 4) do
                local m = events[j]
                if m[2] == "quest" and not used[m] and math.abs(m[1] - e[1]) <= 5 and type(m[6]) == "number" then
                    money[e], used[m] = m[6], true
                    break
                end
            end
        end
    end
    pairCache = {key = state.key, n = #events, money = money, used = used}
    return money, used
end

local function hideDrawing()
    for _, line in ipairs(lines) do line:Hide() end
    for _, skull in ipairs(skulls) do skull:Hide() end
    for _, mark in ipairs(kills) do mark:Hide() end
    for _, arrow in ipairs(arrows) do for _, part in ipairs(arrow) do part:Hide() end end
    arrowCount = 0
    for _, float in ipairs(floats) do float:Hide() float.left = nil end
    waiting, nextFloat = {}, 0
    if dot then dot:Hide() if dot.hunting then dot.hunting:Hide() end end
    state.drawnMap, state.drawn, state.shown = nil, 0, 0
end

-- On foot gold, mounted orange, swimming teal, on a flight path sky blue,
-- on a boat violet-blue, as a ghost pale, in combat red.
local STYLES = {walk = {1, 0.82, 0.25, 0.85, 3}, mount = {1, 0.5, 0.15, 0.9, 3},
    swim = {0.25, 0.85, 0.85, 0.9, 3}, fly = {0.35, 0.75, 1, 0.9, 2}, boat = {0.55, 0.45, 1, 0.9, 2},
    ghost = {0.85, 0.9, 1, 0.55, 2}, combat = {0.95, 0.2, 0.2, 0.9, 3}}
replay.STYLE_ORDER = {"walk", "mount", "swim", "fly", "boat", "ghost", "combat"}
replay.STYLES = STYLES
local function lineAt(index, how)
    local c = canvas()
    local line = lines[index]
    if not line then
        line = c.CreateLine and c:CreateLine(nil, "OVERLAY") or c:CreateTexture(nil, "OVERLAY")
        lines[index] = line
    end
    local style = STYLES[how] or STYLES.walk
    if line.walkmapStyle ~= style then
        line.walkmapStyle = style
        if line.SetThickness then line:SetThickness(style[5]) end
        line:SetColorTexture(style[1], style[2], style[3], style[4])
    end
    return line
end

local function place(region, c, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", c, "TOPLEFT", x / 10000 * c:GetWidth(), -y / 10000 * c:GetHeight())
end

-- An arrow from where a run ended towards where it took up again (a
-- hearthstone, portal or loading screen on the same map): the shaft and the
-- two sides of the head, as in Deedlog (MIT, PBast6).
local function arrowAt(index)
    local arrow = arrows[index]
    if arrow then return arrow end
    arrow = {}
    local c = canvas()
    for part = 1, 3 do
        local line = c.CreateLine and c:CreateLine(nil, "OVERLAY") or c:CreateTexture(nil, "OVERLAY")
        if line.SetThickness then line:SetThickness(2) end
        line:SetColorTexture(1, 1, 1, 0.85)
        arrow[part] = line
    end
    arrows[index] = arrow
    return arrow
end
local function join(line, c, x1, y1, x2, y2)
    if not line.SetStartPoint then return end
    line:SetStartPoint("TOPLEFT", c, x1, -y1)
    line:SetEndPoint("TOPLEFT", c, x2, -y2)
    line:Show()
end
local function drawArrow(c, x1, y1, x2, y2)
    local w, h = c:GetWidth(), c:GetHeight()
    local ax, ay, bx, by = x1 / 10000 * w, y1 / 10000 * h, x2 / 10000 * w, y2 / 10000 * h
    local dx, dy = bx - ax, by - ay
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 4 then return end
    local size = math.min(36, length)
    local ux, uy = dx / length, dy / length
    local tipX, tipY = ax + ux * size, ay + uy * size
    arrowCount = arrowCount + 1
    local arrow = arrowAt(arrowCount)
    join(arrow[1], c, ax, ay, tipX, tipY)
    -- The head: two short lines back from the tip, 30 degrees off the shaft.
    for side = 2, 3 do
        local turn = side == 2 and 0.52 or -0.52
        local cx, cy = math.cos(turn), math.sin(turn)
        local hx, hy = -(ux * cx - uy * cy), -(ux * cy + uy * cx)
        join(arrow[side], c, tipX, tipY, tipX + hx * 9, tipY + hy * 9)
    end
end
function replay.Arrows() return arrowCount end

-- The route on the shown map up to the playback time, drawn as it goes.
local function drawRoute(map)
    local c = canvas()
    if not c then return end
    local width = c:GetWidth() or 0
    if state.drawnMap ~= map or state.width ~= width then
        hideDrawing()
        state.drawnMap, state.width = map, width
    end
    local p = points()
    local entry = replay.Day(state.key)
    local modes = entry and entry.m or {}
    local i = state.drawn
    local used = state.shown
    while i + 4 <= #p and p[i + 1] <= state.t do
        local j = i + 4
        if i >= 4 and p[i - 2] == map and p[j - 2] == map and p[j - 3] - p[i - 3] <= GAP
            and (p[j - 1] - p[i - 1]) ^ 2 + (p[j] - p[i]) ^ 2 <= JUMP * JUMP then
            used = used + 1
            local line = lineAt(used, modes[j / 4] or modes[i / 4])
            if line.SetStartPoint then
                line:SetStartPoint("TOPLEFT", c, p[i - 1] / 10000 * c:GetWidth(), -p[i] / 10000 * c:GetHeight())
                line:SetEndPoint("TOPLEFT", c, p[j - 1] / 10000 * c:GetWidth(), -p[j] / 10000 * c:GetHeight())
            else
                line:SetSize(4, 4)
                place(line, c, p[j - 1], p[j])
            end
            line:Show()
        elseif i >= 4 and p[i - 2] == map and p[j - 2] == map
            and (p[j - 1] - p[i - 1]) ^ 2 + (p[j] - p[i]) ^ 2 > JUMP * JUMP then
            -- Carried off on this map: an arrow shows where the route goes on.
            drawArrow(c, p[i - 1], p[i], p[j - 1], p[j])
        end
        i = j
    end
    state.drawn, state.shown = i, used
end


local function skullAt(index)
    local skull = skulls[index]
    if not skull then
        skull = top():CreateTexture(nil, "OVERLAY")
        skull:SetSize(18, 18)
        skull:SetTexture(WalkMapCorpse and WalkMapCorpse.ART or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
        skulls[index] = skull
    end
    return skull
end

local function killAt(index)
    local mark = kills[index]
    if not mark then
        mark = top():CreateTexture(nil, "ARTWORK")
        mark:SetSize(7, 7)
        mark:SetTexture("Interface\\Minimap\\PartyRaidBlips")
        mark:SetTexCoord(0.875, 1, 0, 0.25)
        mark:SetVertexColor(1, 0.15, 0.1)
        kills[index] = mark
    end
    return mark
end

local function floatAt()
    for _, float in ipairs(floats) do if not float.left then return float end end
    local float = top():CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    floats[#floats + 1] = float
    return float
end

-- Skulls up to the playback time; money floats up as playback passes it.
local function thousands(n)
    local text = tostring(math.floor(n or 0))
    while true do
        local changed
        text, changed = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        if changed == 0 then return text end
    end
end

local function played(seconds)
    seconds = math.floor(seconds or 0)
    return string.format("%d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
end

-- Flight masters are named with their zone ("Booty Bay, Stranglethorn"):
-- the town is enough, and the whole name ran over two lines in Latest.
local function town(name)
    name = tostring(name or "?")
    return name:match("^([^,]+),") or name
end

-- What an item, a zone, a discovery, the hearthstone or a flight says as it
-- floats up (and in Latest and Moments).
local function sightText(e)
    local kind = e[2]
    if kind == "item" then
        local color = replay.ITEM_COLORS[e[8] or 3] or "ff0070dd"
        return "|c" .. color .. "[" .. tostring(e[7] or "?") .. "]|r"
    elseif kind == "zone" then return "|cffe8e0c0" .. tostring(e[7] or "?") .. "|r"
    elseif kind == "discover" then return "|cfffff2a0" .. WalkMapL("Discovered") .. ": " .. tostring(e[7] or "?") .. "|r"
    elseif kind == "hearth" then
        return "|cff80d0ff" .. WalkMapL("Hearthstone") .. (e[7] and (" > " .. tostring(e[7])) or "") .. "|r"
    elseif kind == "death" then
        return "|cffff5050" .. (e[8] and (WalkMapL("Died to") .. " " .. tostring(e[8])) or WalkMapL("Died")) .. "|r"
    elseif kind == "revive" then
        local seconds = e[8] or 0
        return "|cffd0d0d0" .. WalkMapL("Alive again") .. " (" .. WalkMapL("ghost run") .. " "
            .. string.format("%d:%02d", math.floor(seconds / 60), seconds % 60) .. ")|r"
    elseif kind == "gather" then
        local color = e[9] == "ore" and "ffd0b080" or e[9] == "skin" and "ffc89060" or "ff80e080"
        return "|c" .. color .. tostring(e[7] or "?") .. ((e[8] or 1) > 1 and (" x" .. e[8]) or "") .. "|r"
    elseif kind == "fish" then
        return "|cff70c8ff" .. tostring(e[7] or "?") .. ((e[8] or 1) > 1 and (" x" .. e[8]) or "") .. "|r"
    elseif kind == "spell" then return "|cff9fd0ff" .. WalkMapL("Learned") .. ": " .. tostring(e[7] or "?") .. "|r"
    elseif kind == "tame" then return "|cffa8e070" .. WalkMapL("Tamed") .. ": " .. tostring(e[7] or "?") .. "|r"
    elseif kind == "skill" then return "|cff9fd0ff" .. tostring(e[7] or "?") .. " " .. tostring(e[8] or "") .. "|r"
    elseif kind == "standing" then return "|cff60d0a0" .. tostring(e[8] or "?") .. ": " .. tostring(e[7] or "?") .. "|r"
    elseif kind == "taxi" then return "|cff80d0ff" .. town(e[7]) .. " > " .. town(e[8]) .. "|r" end
    return nil
end
replay.SightText = sightText

local function drawEvents(map, passedFrom)
    local c = canvas()
    local count, killCount = 0, 0
    local questMoney, used = questPairs()
    for _, e in ipairs(eventsOf()) do
        if e[1] <= state.t and e[3] == map and not insideVisit(e[1]) then
            if passedFrom and e[1] > passedFrom and momentSound then momentSound(e) end
            if e[2] == "enter" and passedFrom and e[1] > passedFrom and visitFloat then
                local text = visitFloat(e)
                if text then waiting[#waiting + 1] = {text, e[4], e[5], "quiet"} end
            end
            if e[2] == "kill" then
                killCount = killCount + 1
                local mark = killAt(killCount)
                place(mark, c, e[4], e[5])
                mark:Show()
            elseif e[2] == "death" then
                count = count + 1
                local skull = skullAt(count)
                place(skull, c, e[4], e[5])
                skull:Show()
            elseif passedFrom and e[1] > passedFrom and sightText(e) then
                waiting[#waiting + 1] = {sightText(e), e[4], e[5], "quiet"}
                while #waiting > MAX_WAITING do table.remove(waiting, 1) end
            elseif e[2] == "turnin" and passedFrom and e[1] > passedFrom then
                -- A quest handed in: its name, XP and money in one float.
                local text = "|cffffd100" .. tostring(e[7] or "?") .. "|r"
                if type(e[8]) == "number" then text = text .. "  |cff8080ff+" .. thousands(e[8]) .. " XP|r" end
                local copper = questMoney[e]
                if copper and copper ~= 0 then
                    text = text .. "  " .. (copper > 0 and "|cff40ff40+" or "|cffff5050-") .. coins(copper) .. "|r"
                end
                waiting[#waiting + 1] = {text, e[4], e[5], "quiet"}
                while #waiting > MAX_WAITING do table.remove(waiting, 1) end
            elseif passedFrom and e[1] > passedFrom and e[2] ~= "xp" and e[2] ~= "level"
                and not used[e] and type(e[6]) == "number" and e[6] ~= 0 then
                waiting[#waiting + 1] = {(e[6] > 0 and "|cff40ff40+" or "|cffff5050-") .. coins(e[6]) .. "|r",
                    e[4], e[5]}
                -- Played back fast, only the newest few wait.
                while #waiting > MAX_WAITING do table.remove(waiting, 1) end
            end
        end
    end
    for i = count + 1, #skulls do skulls[i]:Hide() end
    for i = killCount + 1, #kills do kills[i]:Hide() end
end

-- ---------- Sounds. Footsteps, hooves, splashes, the ghost's sound, waves,
-- wing beats and an elite's sword are the game's own
-- files, played by file id (nothing of Blizzard's is shipped). Wind and the
-- death toll are WalkMap's own (Media\Sound, made by
-- tools/Sound/make_sounds.py); splash, ghost and waves stand in when the
-- game's file is missing. Coins, level up and quest complete are the
-- game's sound kits. All on the game's sound effects volume.
local SOUND_DIR = "Interface\\AddOns\\WalkMap\\Media\\Sound\\"
local GAME_SOUNDS = {
    Coin = function() return SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120 end,
    LevelUp = function() return SOUNDKIT and SOUNDKIT.LEVELUP or 888 end,
    Quest = function() return SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878 end,
    Auction = function() return SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN or 5274 end,
    Spellbook = function() return SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN or 829 end,
    Discover = function() return SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_OPEN or 844 end,
    Repair = function() return SOUNDKIT and SOUNDKIT.ITEM_REPAIR or 7994 end,
    Epic = function() return SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST or 31578 end,
}
local GAME_FILES = {
    Step = {540202, 540230, 540118, 540124, 540138},       -- mFootMediumLargeGrass A-E
    Hoof = {552087, 552085, 552062, 552071, 552079},       -- mFootStepsHorseGrass 01-05
    Splash = {540252, 540251, 540254, 540250, own = "Splash"}, -- FootstepsMediumWater
    Ghost = {538967, own = "Ghost"},                      -- GhostState
    Waves = {839242, own = "Waves"},                      -- fx_OceanWave_01
    Flap = {547602, 547598, 547603},
    Bobber = {569285, 568970, 569044},                    -- FishingBobber_ver2 1-3
    Herb = {569824, 569825, 569797, 569818},              -- HerbalismSearch A-D
    Ore = {569801, 569811, 569792, 569794, 569821},       -- MiningHit A-E
    Skin = {567454, 567494, 567417},                      -- Skinning A-C
    Swing = {567940},                                     -- mWooshLargeCrit
    Strike = {567894},                                    -- m2hSwordHitFleshCrit                      -- HugeWingFlap 1-3
}
replay.GAME_FILES = GAME_FILES
local soundAt, soundLog, longHandles, lastPick = {}, {}, {}, {}
local function soundsOn()
    return on() and not (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.replaySounds == false)
end
replay.SoundsOn = soundsOn
function replay.SetSounds(value)
    if type(WalkMapCharacterSettings) == "table" then WalkMapCharacterSettings.replaySounds = value and true or false end
    if not value then for i = #longHandles, 1, -1 do
        if StopSound then pcall(StopSound, longHandles[i], 300) end
        longHandles[i] = nil
    end end
end
local function playFile(file)
    if not PlaySoundFile then return false end
    local path = type(file) == "number" and file or SOUND_DIR .. file .. ".ogg"
    local ok, willPlay, handle = pcall(PlaySoundFile, path, "SFX")
    return ok and willPlay ~= false, handle
end
-- One of the game's files for this sound, never the same twice in a row;
-- WalkMap's own when the game has none.
local function playGame(name)
    local list = GAME_FILES[name]
    local index = math.random(#list)
    if #list > 1 and index == lastPick[name] then index = index % #list + 1 end
    lastPick[name] = index
    local played, handle = playFile(list[index])
    if not played and list.own then played, handle = playFile(list.own) end
    return played, handle
end
-- Play one sound, at most every `gap` seconds; `long` ones stop on pause.
local function sound(name, gap, long)
    if not soundsOn() then return false end
    local at = clock()
    if gap and soundAt[name] and at - soundAt[name] < gap then return false end
    soundAt[name] = at
    soundLog[#soundLog + 1] = name
    if #soundLog > 50 then table.remove(soundLog, 1) end
    local handle, ok, _
    if GAME_SOUNDS[name] then
        if PlaySound then ok, _, handle = pcall(PlaySound, GAME_SOUNDS[name](), "SFX") end
    elseif GAME_FILES[name] then
        _, handle = playGame(name)
    else
        _, handle = playFile(name)
    end
    if long and handle then
        longHandles[#longHandles + 1] = handle
        if #longHandles > 4 then table.remove(longHandles, 1) end
    end
    return true
end
replay.Sound = sound
replay.SoundLog = function() return soundLog end
local function stopLong()
    for i = #longHandles, 1, -1 do
        if StopSound then pcall(StopSound, longHandles[i], 400) end
        longHandles[i] = nil
    end
end
replay.StopSounds = stopLong

-- The shop's coin sound, at most every SOUND_GAP seconds.
local function coinSound() sound("Coin", SOUND_GAP) end
replay.CoinSound = coinSound

-- Moments passed in playback: a sword's swing and strike for an elite (no
-- sound for ordinary kills), the toll at a death, the game's fanfares at a
-- level up and a quest.
local later = {}
local function soundLater(seconds, name) later[#later + 1] = {clock() + seconds, name} end
replay.Later = function() return later end
momentSound = function(e)
    local kind = e[2]
    if kind == "kill" then
        if (isElite(e) or isRare(e)) and sound("Swing", 0.5) then soundLater(0.14, "Strike") end
    elseif kind == "death" then sound("Death", 1)
    elseif kind == "level" then sound("LevelUp", 1)
    elseif kind == "quest" or kind == "turnin" then sound("Quest", 1)
    elseif kind == "auction" then sound("Auction", 2)
    elseif kind == "repair" then sound("Repair", 2)
    elseif kind == "spell" then sound("Spellbook", 1)
    elseif kind == "discover" then sound("Discover", 1)
    elseif kind == "fish" then sound("Bobber", 0.4)
    elseif kind == "gather" then sound(e[9] == "ore" and "Ore" or e[9] == "skin" and "Skin" or "Herb", 0.4)
    elseif kind == "item" and (e[8] or 0) >= 4 then sound("Epic", 1) end
end

local function moveFloats(elapsed)
    local c = canvas()
    nextFloat = nextFloat - elapsed
    if nextFloat <= 0 and waiting[1] then
        local entry = table.remove(waiting, 1)
        local float = floatAt()
        float:SetText(entry[1])
        float.x, float.y, float.left, float.rise = entry[2], entry[3], 2.5, 0
        place(float, c, entry[2], entry[3])
        float:SetAlpha(1)
        float:Show()
        nextFloat = FLOAT_GAP
        -- The coin sound for money only.
        if entry[4] ~= "quiet" then coinSound() end
    end
    for _, float in ipairs(floats) do
        if float.left then
            float.left = float.left - elapsed
            float.rise = float.rise + elapsed * 18
            if float.left <= 0 then float.left = nil float:Hide()
            else
                float:ClearAllPoints()
                float:SetPoint("CENTER", c, "TOPLEFT", float.x / 10000 * c:GetWidth(),
                    -float.y / 10000 * c:GetHeight() + float.rise)
                float:SetAlpha(math.min(1, float.left / 0.8))
            end
        end
    end
end

-- Where you were at the playback time.
local function spot()
    local p = points()
    local best
    for i = 1, #p, 4 do
        if p[i] > state.t then break end
        -- Days noted before this fix can hold a continent point: skip it.
        if isZone(p[i + 1]) then best = i end
    end
    if not best then return nil end
    return p[best + 1], p[best + 2], p[best + 3], best
end

local function showDot(map, x, y)
    local c = canvas()
    if not dot then
        dot = top():CreateTexture(nil, "OVERLAY")
        dot:SetSize(14, 14)
        dot:SetTexture("Interface\\Minimap\\PartyRaidBlips")
        dot:SetTexCoord(0.875, 1, 0, 0.25)
        dot:SetVertexColor(1, 0.9, 0.3)
    end
    if not dot.hunting then
        -- What you are hunting, over the dot ("Hunting: Wolf").
        dot.hunting = top():CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dot.hunting:SetPoint("BOTTOM", dot, "TOP", 0, 2)
    end
    if map and map == (WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()) then
        place(dot, c, x, y)
        dot:Show()
        local prey, fishing = nil, false
        if state.key then prey, fishing = replay.Hunting(state.key, state.t) end
        dot.hunting:SetText(fishing and ("|cff70c8ff" .. WalkMapL("Fishing") .. "|r")
            or prey and ("|cffffb080" .. WalkMapL("Hunting") .. ": " .. prey .. "|r") or "")
        dot.hunting:Show()
    else
        dot:Hide()
        dot.hunting:Hide()
    end
end

local function firstLast()
    local p, e = points(), eventsOf()
    local first, final = p[1], p[#p > 0 and #p - 3 or 1]
    if e[1] then first = math.min(first or e[1][1], e[1][1]) final = math.max(final or 0, e[#e][1]) end
    return first or 0, final or first or 0
end

local updatePanel
-- One step: draw what happened up to state.t on the map it happened on.
local function render(passedFrom)
    local c = canvas()
    if not (c and state.key) then return end
    local map, x, y = spot()
    -- Follow the route to the zone it is in.
    if map and map ~= state.dotMap then
        state.dotMap = map
        if map ~= (WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()) and WalkMapMaps and WalkMapMaps.Choose then
            if WalkMapExtras and WalkMapExtras.Follow and WalkMapExtras.Follow() and WalkMapExtras.StopFollow then
                WalkMapExtras.StopFollow()
            end
            WalkMapMaps.Choose(map)
            if WalkMapCore.ResetZoom then WalkMapCore.ResetZoom() end
        end
    end
    local shown = WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()
    if not shown then return end
    drawRoute(shown)
    drawEvents(shown, passedFrom)
    showDot(map, x, y)
    if updatePanel then updatePanel() end
end

local KINDS_MONEY = {repair = true, vendor = true, auction = true, mail = true, trainer = true, flight = true, loot = true, quest = true}
-- ---------- Big moments: the dot stops while they swell (idea from Deedlog)
local BIG_MONEY = 50000 -- 5 gold
local HOLD = 1.6
local banner
local function isBig(e)
    if insideVisit(e[1]) then return false end
    if e[2] == "level" or e[2] == "death" or e[2] == "enter" then return true end
    if e[2] == "kill" and isRare(e) then return true end
    return KINDS_MONEY and KINDS_MONEY[e[2]] and type(e[6]) == "number" and math.abs(e[6]) >= BIG_MONEY or false
end
local function visitOf(e)
    for _, v in ipairs(visits()) do if v.enter == e then return v end end
end
local function rareText(e)
    local what = e[7] == "worldboss" and "Boss" or (e[7] == "rareelite" and "Rare elite" or "Rare")
    return "|cffc0c0ff" .. WalkMapL(what) .. ":|r " .. tostring(e[8] or WalkMapL("killed"))
end
local function bannerText(e)
    if e[2] == "kill" then return rareText(e) end
    if e[2] == "enter" then
        local v = visitOf(e)
        local minutes = v and math.floor((v.finish - v.start) / 60 + 0.5) or 0
        local name = tostring(e[7] or "?")
        if v and v.back then name = WalkMapL("Back in") .. " " .. name end
        return "|cffc8a0ff" .. name .. " - " .. minutes .. " min|r"
    end
    if e[2] == "level" then return "|cffffd100" .. WalkMapL("Level up") .. " " .. tostring(e[6]) .. "!|r" end
    if e[2] == "death" then return sightText(e) end
    return (e[6] > 0 and "|cff40ff40+" or "|cffff5050-") .. coins(e[6]) .. "|r"
end
-- What happened in a dungeon, floating up over its entrance.
visitFloat = function(e)
    local v = visitOf(e)
    if not v then return nil end
    local parts = {}
    if v.xp > 0 then parts[#parts + 1] = "|cff8080ff+" .. thousands(v.xp) .. " " .. WalkMapL("XP") .. "|r" end
    if v.money ~= 0 then parts[#parts + 1] = (v.money > 0 and "|cff40ff40+" or "|cffff5050-") .. coins(v.money) .. "|r" end
    if v.kills > 0 then
        local text = v.kills .. " " .. WalkMapL("kills")
        if v.elites > 0 then text = text .. " (" .. v.elites .. " " .. WalkMapL("elites") .. ")" end
        parts[#parts + 1] = "|cffff6060" .. text .. "|r"
    end
    if v.levels > 0 then parts[#parts + 1] = "|cffffd100" .. WalkMapL("Level up") .. "!|r" end
    if v.deaths == 1 then parts[#parts + 1] = "|cffff5050" .. WalkMapL("Died") .. "|r"
    elseif v.deaths > 1 then parts[#parts + 1] = "|cffff5050" .. v.deaths .. " " .. WalkMapL("deaths") .. "|r" end
    if #parts == 0 then return nil end
    return table.concat(parts, "  ")
end
replay.VisitFloat = visitFloat

local function showBanner(e)
    local c = canvas()
    if not banner then
        banner = WalkMapProfile.CreateFrame("Frame", nil, top())
        banner:SetSize(10, 10)
        banner:SetFrameLevel(top():GetFrameLevel() + 5)
        banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        banner.text:SetPoint("BOTTOM", banner, "CENTER", 0, 10)
        if banner.text.SetShadowOffset then banner.text:SetShadowOffset(2, -2) end
    end
    banner.text:SetText(bannerText(e))
    banner:ClearAllPoints()
    banner:SetPoint("CENTER", c, "TOPLEFT", e[4] / 10000 * c:GetWidth(), -e[5] / 10000 * c:GetHeight())
    banner.left = HOLD
    banner:SetAlpha(0)
    banner:Show()
end
-- Swell in, stay, fade out.
local function swell(elapsed)
    if not (banner and banner.left) then return false end
    banner.left = banner.left - elapsed
    if banner.left <= 0 then banner.left = nil banner:Hide() return false end
    local passed = HOLD - banner.left
    local grow = math.min(1, passed / 0.25)
    banner:SetScale(0.6 + 0.6 * grow - 0.2 * math.max(0, math.min(1, (passed - 0.25) / 0.2)))
    banner:SetAlpha(math.min(grow, banner.left / 0.4, 1))
    return true
end
replay.Banner = function() return banner end

local updateList
-- Hovering the route: when you were there, how you travelled, your level
-- and your money then (idea from Travelogue).
local MODE_NAMES = {walk = "On foot", mount = "Mounted", swim = "Swimming", fly = "Flight path",
    boat = "Boat", ghost = "Ghost", combat = "In combat"}
replay.MODE_NAMES = MODE_NAMES
local hoverWait, hovering = 0, false
local function hideHover()
    if hovering and GameTooltip and GameTooltip:GetOwner() == top() then GameTooltip:Hide() end
    hovering = false
end
function replay.HoverAt(cx, cy)
    local c = canvas()
    local shown = WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()
    if not (c and shown and state.key) then return nil end
    local w, h = c:GetWidth(), c:GetHeight()
    local p = points()
    local best, bestD = nil, 12 * 12
    for i = 1, #p, 4 do
        if p[i] > state.t then break end
        if p[i + 1] == shown then
            local dx, dy = p[i + 2] / 10000 * w - cx, p[i + 3] / 10000 * h - cy
            local d = dx * dx + dy * dy
            if d <= bestD then best, bestD = i, d end
        end
    end
    if not best then return nil end
    local entry = replay.Day(state.key)
    local how = entry and entry.m and entry.m[(best + 3) / 4] or "walk"
    local copper, lvl
    local g = entry and entry.g or {}
    for k = 1, #g, 3 do
        if g[k] > p[best] then break end
        copper, lvl = g[k + 1], g[k + 2]
    end
    return {t = p[best], mode = how, money = copper, level = lvl}
end
replay.HideHover = function() hideHover() end
function replay.Hover(elapsed)
    hoverWait = hoverWait - elapsed
    if hoverWait > 0 then return end
    hoverWait = 0.1
    local c = canvas()
    if not (c and GameTooltip and GetCursorPosition and c.IsMouseOver and c:IsMouseOver()) then
        hideHover()
        return
    end
    local x, y = GetCursorPosition()
    local scale = c:GetEffectiveScale() or 1
    local left, topY = c:GetLeft(), c:GetTop()
    if not (x and y and left and topY) then hideHover() return end
    local info = replay.HoverAt(x / scale - left, topY - y / scale)
    if not info then hideHover() return end
    -- Leave the map markers' own tooltips alone.
    local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
    if owner and owner ~= top() then return end
    GameTooltip:SetOwner(top(), "ANCHOR_CURSOR")
    GameTooltip:SetText(fmtTime(info.t))
    local style = STYLES[info.mode] or STYLES.walk
    GameTooltip:AddLine(WalkMapL(MODE_NAMES[info.mode] or "On foot"), style[1], style[2], style[3])
    if info.level then GameTooltip:AddLine(WalkMapL("Level") .. " " .. info.level, 1, 1, 1) end
    if info.money then GameTooltip:AddLine(coins(info.money), 1, 1, 1) end
    GameTooltip:Show()
    hovering = true
end

function replay.Seek(t)
    if banner then banner.left = nil banner:Hide() end
    state.t = t
    hideDrawing()
    render(nil)
    if updateList then updateList(true) end
end

-- How you travel, heard while the dot moves: steps, a gallop, splashes,
-- wind with wing beats, waves or the
-- ghost's sound. In real time, whatever the speed, so 600x is not a buzz.
local TRAVEL_SOUNDS = {
    walk = {"Step", 0.6}, combat = {"Step", 0.48}, mount = {"Gallop", 0.62},
    swim = {"Splash", 0.95}, fly = {"Wind", 2.3, true}, boat = {"Waves", 2.7, true},
    ghost = {"Ghost", 20, true},
}
replay.TRAVEL_SOUNDS = TRAVEL_SOUNDS
local GALLOP = {0, 0.1, 0.2} -- three hooves: the beat of a canter
local travel = {left = 0, moved = -100}
local function travelSound(elapsed)
    local at = clock()
    -- Hooves still to come in this beat, a sword's strike after its swing.
    for i = #later, 1, -1 do
        if later[i][1] <= at then
            local name = later[i][2]
            table.remove(later, i)
            sound(name)
        end
    end
    local map, x, y, index = spot()
    if map and (map ~= travel.map or x ~= travel.x or y ~= travel.y) then
        if travel.map then travel.moved = at end
        travel.map, travel.x, travel.y = map, x, y
    end
    if not index or at - travel.moved > 0.6 then travel.left = 0 return end
    local entry = replay.Day(state.key)
    local how = entry and entry.m and entry.m[(index + 3) / 4] or "walk"
    local kind = TRAVEL_SOUNDS[how] or TRAVEL_SOUNDS.walk
    -- A new way of travel. Played fast, the route can switch back and forth
    -- (mounted, in combat, mounted) many times a second: the beat goes on
    -- as it was, so a switch never starts an extra sound.
    if how ~= travel.how then
        if how == "fly" and travel.how ~= "fly" then travel.flap = 0.8 end
        local before = TRAVEL_SOUNDS[travel.how]
        travel.how = how
        travel.left = math.min(travel.left, kind[2])
        -- A long sound (wind, waves, the ghost's) stops and the next starts now.
        if kind[3] or (before and before[3]) then travel.left = 0 stopLong() end
    end
    -- Flying: a wing beat now and then (no gryphon's cry: it got annoying).
    if how == "fly" then
        travel.flap = travel.flap - elapsed
        if travel.flap <= 0 then sound("Flap") travel.flap = 2 + math.random() * 2 end
    end
    travel.left = travel.left - elapsed
    if travel.left > 0 then return end
    travel.left = kind[2]
    if kind[1] == "Gallop" then
        if not soundsOn() then return end
        -- The last beat's hooves still to come: no new beat on top of them.
        for _, entry in ipairs(later) do if entry[2] == "Hoof" then return end end
        for i = 2, #GALLOP do soundLater(GALLOP[i], "Hoof") end
        sound("Hoof")
        return
    end
    sound(kind[1], nil, kind[3])
end
replay.Travel = function() return travel end

-- Clean map: WalkMap's icons (quests, pins, the player's arrow) step aside
-- while the day plays; the route, the dot and the floats stay.
local cleaned, cleanAt = {}, 0
local function cleanOn()
    return type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.replayClean == true
end
replay.CleanOn = cleanOn
-- Faded out, not hidden: the map shows its icons again as it draws, and a
-- hidden icon shown again would blink. Faded icons take no mouse.
local muted = {}
local function muteMouse(frame, depth)
    if depth > 4 then return end
    if frame.IsMouseEnabled and frame.EnableMouse then
        local ok, enabled = pcall(frame.IsMouseEnabled, frame)
        if ok and enabled then
            if muted[frame] == nil then muted[frame] = true end
            pcall(frame.EnableMouse, frame, false)
        elseif muted[frame] == nil then
            muted[frame] = false
        end
    end
    if frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do muteMouse(child, depth + 1) end
    end
end
-- The map sets some icons' alpha itself as it draws (quest areas: 1): a
-- hook on each faded icon fades it again at once, so nothing blinks, and
-- keeps the alpha the map wanted for when the icons come back.
local cleaning, hooked, inHook = false, {}, false
local function onSetAlpha(self, alpha)
    if not cleaning or inHook or cleaned[self] == nil then return end
    if (alpha or 0) > 0 then
        cleaned[self] = alpha
        inHook = true
        self:SetAlpha(0)
        inHook = false
    end
end
local function applyClean()
    local c = canvas()
    if not (c and c.GetChildren) then return end
    cleaning = true
    for _, child in ipairs({c:GetChildren()}) do
        if child ~= layer and child.SetAlpha then
            if cleaned[child] == nil then cleaned[child] = child.GetAlpha and child:GetAlpha() or 1 end
            if not hooked[child] and hooksecurefunc then
                hooked[child] = true
                pcall(hooksecurefunc, child, "SetAlpha", onSetAlpha)
            end
            if (child:GetAlpha() or 1) > 0 then
                inHook = true
                child:SetAlpha(0)
                inHook = false
            end
            muteMouse(child, 1)
        end
    end
end
local function restoreClean()
    cleaning = false
    for child, alpha in pairs(cleaned) do child:SetAlpha(alpha or 1) end
    for frame, was in pairs(muted) do if was then pcall(frame.EnableMouse, frame, true) end end
    cleaned, muted = {}, {}
end
replay.Cleaned = function() return cleaned end
function replay.SetClean(value)
    if type(WalkMapCharacterSettings) == "table" then WalkMapCharacterSettings.replayClean = value and true or false end
    if value and panel and panel:IsShown() then applyClean() else restoreClean() end
end

local function tick(_, elapsed)
    if not (panel and panel:IsShown()) then return end
    if cleanOn() then
        local at = clock()
        if at - cleanAt > 0.3 then cleanAt = at applyClean() end
    end
    moveFloats(elapsed or 0)
    replay.Hover(elapsed or 0)
    local holding = swell(elapsed or 0)
    local shown = WalkMapCore.CurrentMap and WalkMapCore.CurrentMap()
    local c = canvas()
    if shown ~= state.drawnMap or (c and c:GetWidth() ~= state.width) then
        hideDrawing()
        render(nil)
    end
    -- Zoomed in, the map follows the dot while it plays (it never zooms).
    local follow = WalkMapCore and WalkMapCore.FollowReplay
    if follow then
        local map, x, y = spot()
        if state.playing and map and map == shown then follow(x / 10000, y / 10000)
        else follow(nil) end
    end
    if not state.playing or holding then return end
    local before = state.t
    local _, final = firstLast()
    local after = before + (elapsed or 0) * SPEEDS[state.speed]
    -- A long pause (logged out, AFK): jump to where it goes on.
    local p = points()
    for i = 1, #p, 4 do
        if p[i] > before then
            if p[i] - before > 60 and p[i] > after then after = p[i] - 1 end
            break
        end
    end
    if after >= final then after, state.playing = final, false end
    -- A big moment on the way: stop there while it swells.
    for _, e in ipairs(eventsOf()) do
        if e[1] > after then break end
        if e[1] > before and isBig(e) then
            after = e[1]
            if state.playing then showBanner(e) end
            break
        end
    end
    state.t = after
    render(before)
    travelSound(elapsed or 0)
    if not state.playing then stopLong() if updateList then updateList(true) end end
end

local function makeButton(parent, width, text, onClick)
    local button = WalkMapProfile.CreateFrame("Button", nil, parent)
    button:SetSize(width, 22)
    if WalkMapExtras and WalkMapExtras.StyleButton then WalkMapExtras.StyleButton(button) end
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetPoint("CENTER")
    button.label:SetText(WalkMapL(text))
    button:SetScript("OnClick", onClick)
    return button
end

local function setLabel(button, text) button.label:SetText(WalkMapL(text)) end

local function dayName(key)
    local y, m, d = tostring(key):match("^(%d+)-(%d+)-(%d+)$")
    if not y then return tostring(key) end
    local todayKey = today()
    if key == todayKey then return WalkMapL("Today") end
    return string.format("%d/%d %s", tonumber(d), tonumber(m), y)
end

local function hide(frame)
    -- The game's controller manager is told first (see WalkMap_ControllerNative).
    local native = WalkMapNativeController
    if not (native and native.SetVisible and native.SetVisible(frame, false)) then frame:Hide() end
end

local function chooseDay(key)
    if panel and panel.days and panel.days:IsShown() then hide(panel.days) end
    state.key, state.playing, state.dotMap = key, false, nil
    local first = firstLast()
    replay.Seek(first)
end

-- Records over the saved days (the last 7 and the kept ones): the day with
-- the most XP, the longest played, the most kills. Only with two days or
-- more, and only a day that beat every other.
local RECORDS = {{"xp", "most XP"}, {"played", "longest"}, {"kills", "most kills"}}
function replay.Records()
    local list = replay.Days()
    local records = {}
    if #list < 2 then return records end
    for _, record in ipairs(RECORDS) do
        local field = record[1]
        local best, value, tie = nil, 0, false
        for _, key in ipairs(list) do
            local v = replay.Totals(key)[field] or 0
            if v > value then best, value, tie = key, v, false
            elseif v == value and v > 0 then tie = true end
        end
        if best and not tie then
            records[best] = records[best] or {}
            table.insert(records[best], record[2])
        end
    end
    return records
end

-- The list of days, an overview of the week: newest first, a star on the
-- days you keep, time played, XP, money, kills and deaths, and your best
-- day (most XP) marked.
function replay.ToggleDays()
    local days = panel and panel.days
    if not days then return end
    if days:IsShown() then hide(days) return end
    if panel.moments and panel.moments:IsShown() then hide(panel.moments) end
    local list = replay.Days()
    local records = replay.Records()
    for i, key in ipairs(list) do
        local row = days.rows[i]
        if not row then
            row = WalkMapProfile.CreateFrame("Button", nil, days)
            row:SetSize(424, 20)
            row:SetPoint("TOPLEFT", days, "TOPLEFT", 8, -6 - (i - 1) * 20)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.detail:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.glow = row:CreateTexture(nil, "BACKGROUND")
            row.glow:SetAllPoints(row)
            row.glow:SetColorTexture(1, 0.82, 0.25, 0.15)
            row.glow:Hide()
            row:SetScript("OnEnter", function(self) self.glow:Show() end)
            row:SetScript("OnLeave", function(self) self.glow:Hide() end)
            row:SetScript("OnClick", function(self)
                hide(days)
                chooseDay(self.key)
                updatePanel()
            end)
            days.rows[i] = row
        end
        local entry = replay.Day(key)
        row.key = key
        row.label:SetText((key == state.key and "|cffffd100" or "") .. dayName(key)
            .. (entry and entry.keep and "  |cffffd100*|r" or "") .. (key == state.key and "|r" or ""))
        local totals = replay.Totals(key)
        local net = totals.gained - totals.spent
        local parts = {string.format("%d:%02d", math.floor(totals.played / 3600), math.floor(totals.played / 60) % 60),
            thousands(totals.xp) .. " XP",
            (net >= 0 and "|cff40ff40+" or "|cffff5050-") .. coins(net) .. "|r",
            "|cffff6060" .. totals.kills .. "|r " .. WalkMapL("kills")}
        if totals.deaths > 0 then parts[#parts + 1] = "|cffff5050" .. totals.deaths .. "|r " .. WalkMapL(totals.deaths == 1 and "death" or "deaths") end
        local fish = replay.Fish(key)
        if fish > 0 then parts[#parts + 1] = "|cff70c8ff" .. fish .. "|r " .. WalkMapL("fish") end
        local gathered = replay.Gathered(key)
        local gatheredAll = (gathered.herb or 0) + (gathered.ore or 0) + (gathered.skin or 0)
        if gatheredAll > 0 then parts[#parts + 1] = "|cff80e080" .. gatheredAll .. "|r " .. WalkMapL("gathered") end
        row.detail:SetText(table.concat(parts, "   "))
        if records[key] then
            local names = {}
            for _, name in ipairs(records[key]) do names[#names + 1] = WalkMapL(name) end
            row.label:SetText(row.label:GetText() .. "  |cff40ff40" .. table.concat(names, ", ") .. "|r")
        end
        row:Show()
    end
    for i = #list + 1, #days.rows do days.rows[i]:Hide() end
    days:SetHeight(#list * 20 + 12)
    days:Show()
end

-- The day's big moments: level ups, deaths, dungeons and big sums. Pick
-- How long (played) a level up took: from the level up before it on the
-- same day, or nil.
function replay.LevelTime(key, levelEvent)
    local entry = replay.Day(key)
    if not entry then return nil end
    local before
    for _, e in ipairs(entry.e) do
        if e == levelEvent then break end
        if e[2] == "level" then before = e end
    end
    if not before then return nil end
    local took = replay.Totals(key, levelEvent[1]).played - replay.Totals(key, before[1]).played
    return took > 0 and took or nil
end

-- The day's fights: XP from kills (XP within 2 seconds after a kill) and
-- from quests, XP per kill, the longest run of kills without dying, and
-- the enemies you killed most (by name).
function replay.Fights(key, upTo)
    local entry = replay.Day(key)
    local facts = {killXP = 0, questXP = 0, kills = 0, streak = 0, top = {}}
    if not entry then return facts end
    local run, lastKill, counts = 0, nil, {}
    for _, e in ipairs(entry.e) do
        if upTo and e[1] > upTo then break end
        local kind = e[2]
        if kind == "kill" then
            facts.kills = facts.kills + 1
            run = run + 1
            if run > facts.streak then facts.streak = run end
            lastKill = e[1]
            if e[8] then counts[e[8]] = (counts[e[8]] or 0) + 1 end
        elseif kind == "death" then
            run = 0
        elseif kind == "xp" and lastKill and e[1] - lastKill <= 2 then
            facts.killXP = facts.killXP + (e[6] or 0)
            lastKill = nil
        elseif kind == "turnin" and type(e[8]) == "number" then
            facts.questXP = facts.questXP + e[8]
        end
    end
    for name, n in pairs(counts) do facts.top[#facts.top + 1] = {name, n} end
    table.sort(facts.top, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
    while #facts.top > 3 do table.remove(facts.top) end
    facts.perKill = facts.kills > 0 and math.floor(facts.killXP / facts.kills + 0.5) or 0
    return facts
end

-- Fish you caught: how many, and which (most first).
function replay.Fish(key, upTo)
    local entry = replay.Day(key)
    local total, counts, list = 0, {}, {}
    for _, e in ipairs(entry and entry.e or {}) do
        if upTo and e[1] > upTo then break end
        if e[2] == "fish" then
            local n = e[8] or 1
            total = total + n
            counts[e[7] or "?"] = (counts[e[7] or "?"] or 0) + n
        end
    end
    for name, n in pairs(counts) do list[#list + 1] = {name, n} end
    table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
    return total, list
end

-- Herbs, ore and skins gathered: how many of each kind, and which most.
local GATHER_LABELS = {herb = "Herbs gathered", ore = "Ore mined", skin = "Skins"}
replay.GATHER_LABELS = GATHER_LABELS
function replay.Gathered(key, upTo)
    local entry = replay.Day(key)
    local totals, counts = {}, {}
    for _, e in ipairs(entry and entry.e or {}) do
        if upTo and e[1] > upTo then break end
        if e[2] == "gather" and e[9] then
            local n = e[8] or 1
            totals[e[9]] = (totals[e[9]] or 0) + n
            counts[e[9]] = counts[e[9]] or {}
            counts[e[9]][e[7] or "?"] = (counts[e[9]][e[7] or "?"] or 0) + n
        end
    end
    local most = {}
    for kind, names in pairs(counts) do
        local best, n = nil, 0
        for name, c in pairs(names) do if c > n or (c == n and best and name < best) then best, n = name, c end end
        most[kind] = {best, n}
    end
    return totals, most
end

-- What you are hunting now: the same enemy killed 3 times or more in the
-- last 2 minutes of the day.
function replay.Hunting(key, t)
    local entry = replay.Day(key)
    if not entry then return nil end
    local counts, best, most = {}, nil, 2
    local fish = 0
    for i = #entry.e, 1, -1 do
        local e = entry.e[i]
        if e[1] <= t then
            if t - e[1] > 120 then break end
            if e[2] == "fish" then fish = fish + 1 end
        end
    end
    if fish >= 2 then return nil, true end
    for i = #entry.e, 1, -1 do
        local e = entry.e[i]
        if e[1] <= t then
            if t - e[1] > 120 then break end
            if e[2] == "kill" and e[8] then
                counts[e[8]] = (counts[e[8]] or 0) + 1
                if counts[e[8]] > most then best, most = e[8], counts[e[8]] end
            end
        end
    end
    return best
end

-- one to jump to just before it.
function replay.Moments(key)
    local entry = replay.Day(key or state.key)
    local list = {}
    for _, e in ipairs(entry and entry.e or {}) do
        local kind, amount, text = e[2], e[6], nil
        if kind == "level" then
            text = "|cffffd100" .. WalkMapL("Level up") .. " " .. tostring(amount or "") .. "|r"
            local took = replay.LevelTime(key or state.key, e)
            if took then text = text .. " |cff9a9a9a(" .. played(took) .. ")|r" end
        elseif kind == "death" then text = sightText(e)
        elseif kind == "enter" then text = "|cffc8a0ff" .. WalkMapL("In") .. " " .. tostring(e[7] or "?") .. "|r"
        elseif kind == "kill" and isRare(e) and not insideVisit(e[1]) then
            text = rareText(e)
        elseif (kind == "item" and (e[8] or 0) >= 4) or kind == "discover" or kind == "tame" or kind == "standing" then
            text = sightText(e)
        elseif kind ~= "xp" and type(amount) == "number" and math.abs(amount) >= BIG_MONEY then
            text = (amount > 0 and "|cff40ff40+" or "|cffff5050-") .. coins(amount) .. "|r"
        end
        if text then list[#list + 1] = {e[1], text} end
    end
    return list
end
local MAX_MOMENTS = 24
function replay.ToggleMoments()
    local box = panel and panel.moments
    if not box then return end
    if box:IsShown() then hide(box) return end
    if panel.days and panel.days:IsShown() then hide(panel.days) end
    local list = replay.Moments()
    local count = math.min(#list, MAX_MOMENTS)
    for i = 1, math.max(count, 1) do
        local row = box.rows[i]
        if not row then
            row = WalkMapProfile.CreateFrame("Button", nil, box)
            row:SetSize(264, 20)
            row:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -6 - (i - 1) * 20)
            row.time = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.time:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", row, "LEFT", 52, 0)
            row.glow = row:CreateTexture(nil, "BACKGROUND")
            row.glow:SetAllPoints(row)
            row.glow:SetColorTexture(1, 0.82, 0.25, 0.15)
            row.glow:Hide()
            row:SetScript("OnEnter", function(self) self.glow:Show() end)
            row:SetScript("OnLeave", function(self) self.glow:Hide() end)
            row:SetScript("OnClick", function(self)
                hide(box)
                if self.at then replay.JumpTo(self.at) end
            end)
            box.rows[i] = row
        end
        local moment = list[i]
        row.at = moment and moment[1] or nil
        row.time:SetText(moment and fmtTime(moment[1]) or "")
        row.label:SetText(moment and moment[2] or ("|cff9a9a9a" .. WalkMapL("No big moments this day.") .. "|r"))
        row:Show()
    end
    for i = math.max(count, 1) + 1, #box.rows do box.rows[i]:Hide() end
    box:SetHeight(math.max(count, 1) * 20 + 12)
    box:Show()
end
-- Jump to just before a time, playing on if it was playing.
function replay.JumpTo(t)
    if not (panel and state.key) then return false end
    local first = firstLast()
    local playing = state.playing
    replay.Seek(math.max(first, t - 3))
    state.playing = playing
    updatePanel()
    return true
end

-- The timeline counts the time you played: a logout or a long AFK (no
-- step for over a minute) takes no room on the bar, it is a thin mark.
local PAUSE = 60
local stretchCache = {}
local function stretches()
    local key = state.key
    local p, e = points(), eventsOf()
    if stretchCache.key == key and stretchCache.np == #p and stretchCache.ne == #e then return stretchCache end
    local times = {}
    for i = 1, #p, 4 do if isZone(p[i + 1]) then times[#times + 1] = p[i] end end
    for _, ev in ipairs(e) do times[#times + 1] = ev[1] end
    table.sort(times)
    local list, total = {}, 0
    for _, t in ipairs(times) do
        local last = list[#list]
        if last and t - last[2] <= PAUSE then last[2] = t
        else
            if last then total = total + last[2] - last[1] end
            list[#list + 1] = {t, t}
        end
    end
    if list[#list] then total = total + list[#list][2] - list[#list][1] end
    stretchCache = {key = key, np = #p, ne = #e, list = list, total = total}
    return stretchCache
end
-- Where on the bar (0-1) the time t is, and the time at a place on the bar.
function replay.ShareOf(t)
    local c = stretches()
    if c.total <= 0 then return 0 end
    local before = 0
    for _, st in ipairs(c.list) do
        if t <= st[1] then break end
        before = before + math.min(t, st[2]) - st[1]
    end
    return math.max(0, math.min(1, before / c.total))
end
function replay.TimeAt(share)
    local c = stretches()
    if not c.list[1] then return (firstLast()) end
    local left = math.max(0, math.min(1, share)) * c.total
    for _, st in ipairs(c.list) do
        local length = st[2] - st[1]
        if left <= length then return st[1] + left end
        left = left - length
    end
    return c.list[#c.list][2]
end
-- Thin marks where you were away.
local function markBreaks(bar)
    local c = stretches()
    bar.breaks = bar.breaks or {}
    local width = bar:GetWidth() or 0
    local shown = 0
    for i = 2, #c.list do
        if shown >= 24 then break end
        shown = shown + 1
        local mark = bar.breaks[shown]
        if not mark then
            mark = bar:CreateTexture(nil, "OVERLAY")
            mark:SetColorTexture(0, 0, 0, 0.9)
            mark:SetWidth(2)
            bar.breaks[shown] = mark
        end
        mark:ClearAllPoints()
        mark:SetPoint("TOP", bar, "TOPLEFT", width * replay.ShareOf(c.list[i][1]), 0)
        mark:SetPoint("BOTTOM", bar, "BOTTOMLEFT", width * replay.ShareOf(c.list[i][1]), 0)
        mark:Show()
    end
    for i = shown + 1, #bar.breaks do bar.breaks[i]:Hide() end
    -- Dungeon visits: a purple stretch of the bar.
    bar.visits = bar.visits or {}
    local count = 0
    for _, v in ipairs(visits()) do
        if count >= 12 then break end
        count = count + 1
        local band = bar.visits[count]
        if not band then
            band = bar:CreateTexture(nil, "ARTWORK", nil, 2)
            band:SetColorTexture(0.62, 0.42, 1, 0.55)
            bar.visits[count] = band
        end
        local from, to = replay.ShareOf(v.start), replay.ShareOf(v.finish)
        band:ClearAllPoints()
        band:SetPoint("TOPLEFT", bar, "TOPLEFT", width * from, 0)
        band:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", width * from, 0)
        band:SetWidth(math.max(2, width * (to - from)))
        band:Show()
    end
    for i = count + 1, #bar.visits do bar.visits[i]:Hide() end
end

-- The map's focus icon (WalkMap_ControllerNative.lua) sits half past the
-- map window's bottom edge; with the player open below the map it would
-- cross the player's border, so it moves to the player's bottom edge.
local function moveFocusHint(below)
    local owner = WalkMapCore and WalkMapCore.frame
    local hint = owner and owner.walkmapFocusHint
    if not hint then return end
    local classicLook = WalkMapUI and WalkMapUI.Look and WalkMapUI.Look() == "classic"
    local anchor = below or owner
    hint:ClearAllPoints()
    hint:SetPoint("CENTER", anchor, "BOTTOM", 0, classicLook and 2 or -1)
    hint:SetFrameLevel((anchor:GetFrameLevel() or 1) + 60)
end
replay.MoveFocusHint = moveFocusHint


-- ---------- The day card: one day's big numbers on a card in the middle of
-- the screen, for a screenshot to share. No names on it.
function replay.CardFacts(key)
    local entry = replay.Day(key)
    if not entry then return nil end
    local t = replay.Totals(key)
    local quests, dungeons, rares, zones, seen = 0, 0, 0, 0, {}
    for _, e in ipairs(entry.e) do
        if e[2] == "turnin" then quests = quests + 1
        elseif e[2] == "enter" then dungeons = dungeons + 1
        elseif e[2] == "kill" and (isRare(e) or isElite(e)) then rares = rares + 1
        elseif e[2] == "zone" and e[7] and not seen[e[7]] then seen[e[7]] = true zones = zones + 1 end
    end
    local net = t.gained - t.spent
    local facts = {
        {"Time played", played(t.played)},
        {"XP gained", thousands(t.xp)},
        {"Gold", (net >= 0 and "|cff40ff40+" or "|cffff5050-") .. coins(net) .. "|r"},
        {"Kills", tostring(t.kills)},
    }
    if t.levels > 0 then table.insert(facts, 3, {"Level ups", tostring(t.levels)}) end
    if rares > 0 then facts[#facts + 1] = {"Elites and rares", tostring(rares)} end
    if quests > 0 then facts[#facts + 1] = {"Quests", tostring(quests)} end
    if dungeons > 0 then facts[#facts + 1] = {"Dungeons", tostring(dungeons)} end
    if zones > 0 then facts[#facts + 1] = {"Zones", tostring(zones)} end
    local fights = replay.Fights(key)
    if fights.killXP > 0 then facts[#facts + 1] = {"XP from kills", thousands(fights.killXP)} end
    if fights.questXP > 0 then facts[#facts + 1] = {"XP from quests", thousands(fights.questXP)} end
    if fights.perKill > 0 then facts[#facts + 1] = {"XP per kill", thousands(fights.perKill)} end
    if fights.streak > 1 then facts[#facts + 1] = {"Kills without dying", tostring(fights.streak)} end
    local fastest
    for _, e in ipairs(entry.e) do
        if e[2] == "level" then
            local took = replay.LevelTime(key, e)
            if took and (not fastest or took < fastest[2]) then fastest = {e[6], took} end
        end
    end
    if fastest then facts[#facts + 1] = {"Fastest level", tostring(fastest[1] or "") .. "  " .. played(fastest[2])} end
    if fights.top[1] then facts[#facts + 1] = {"Most killed", fights.top[1][1] .. " x" .. fights.top[1][2]} end
    local gathered, mostGathered = replay.Gathered(key)
    for _, kind in ipairs({"herb", "ore", "skin"}) do
        if gathered[kind] then
            facts[#facts + 1] = {GATHER_LABELS[kind], tostring(gathered[kind]) .. "  (" .. mostGathered[kind][1] .. " x" .. mostGathered[kind][2] .. ")"}
        end
    end
    local fish, catches = replay.Fish(key)
    if fish > 0 then
        facts[#facts + 1] = {"Fish caught", tostring(fish)}
        facts[#facts + 1] = {"Most caught", catches[1][1] .. " x" .. catches[1][2]}
    end
    facts[#facts + 1] = {"Distance", thousands(entry.d or 0) .. " yd"}
    facts[#facts + 1] = {"Deaths", tostring(t.deaths)}
    return facts
end
local function createCard()
    local card = WalkMapProfile.CreateFrame("Frame", "WalkMapDayCard", UIParent)
    card:SetSize(420, 120)
    card:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    card:SetFrameStrata("DIALOG")
    card:EnableMouse(true)
    if card.SetClampedToScreen then card:SetClampedToScreen(true) end
    if WalkMapUI and WalkMapUI.Menu then pcall(WalkMapUI.Menu, card) end
    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    card.title:SetPoint("TOP", card, "TOP", 0, -16)
    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    card.sub:SetPoint("TOP", card.title, "BOTTOM", 0, -4)
    card.sub:SetText(WalkMapL("Replay your day") .. "  -  WalkMap")
    card.rows = {}
    card.close = makeButton(card, 22, "X", function() replay.ToggleCard() end)
    card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
    card.walkmapNativeFirstButton = card.close
    card:Hide()
    if WalkMapNativeController and WalkMapNativeController.WatchPanel then
        pcall(WalkMapNativeController.WatchPanel, card, nil)
    end
    return card
end
function replay.ToggleCard()
    if replay.card and replay.card:IsShown() then
        hide(replay.card)
        return false
    end
    local facts = state.key and replay.CardFacts(state.key)
    if not facts then return false end
    replay.card = replay.card or createCard()
    local card = replay.card
    card.title:SetText(dayName(state.key))
    for i, fact in ipairs(facts) do
        local row = card.rows[i]
        if not row then
            row = {card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"),
                card:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")}
            row[1]:SetPoint("TOPLEFT", card, "TOPLEFT", 28, -64 - (i - 1) * 24)
            row[2]:SetPoint("TOPRIGHT", card, "TOPRIGHT", -28, -64 - (i - 1) * 24)
            row[2]:SetJustifyH("RIGHT")
            card.rows[i] = row
        end
        row[1]:SetText(WalkMapL(fact[1]))
        row[2]:SetText(fact[2])
        row[1]:Show() row[2]:Show()
    end
    for i = #facts + 1, #card.rows do card.rows[i][1]:Hide() card.rows[i][2]:Hide() end
    card:SetHeight(64 + #facts * 24 + 18)
    card:Show()
    return true
end

local function createPanel()
    local core = WalkMapCore
    -- Outside the map window, so nothing covers the map: the bar below it,
    -- the running list to its right (kept on screen).
    local parent = core and (core.frame or core.viewport)
    if not parent then return nil end
    local frame = WalkMapProfile.CreateFrame("Frame", nil, parent)
    frame:SetHeight(76)
    frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -2)
    frame:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -2)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:SetFrameLevel((parent:GetFrameLevel() or 1) + 40)
    frame:EnableMouse(true)
    if WalkMapUI and WalkMapUI.Menu then pcall(WalkMapUI.Menu, frame) end


    -- The list of saved days, above the panel.
    local days = WalkMapProfile.CreateFrame("Frame", nil, frame)
    days:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -2)
    if days.SetClampedToScreen then days:SetClampedToScreen(true) end
    days:SetWidth(440)
    days:SetFrameLevel(frame:GetFrameLevel() + 5)
    days:EnableMouse(true)
    if WalkMapUI and WalkMapUI.Menu then pcall(WalkMapUI.Menu, days) end
    days.rows = {}
    days:Hide()
    frame.days = days
    frame.summary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.summary:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
    frame.summary:SetJustifyH("LEFT")
    if frame.summary.SetWordWrap then frame.summary:SetWordWrap(true) end

    frame.close = makeButton(frame, 22, "X", function() replay.Close() end)
    frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -6)
    -- Icons on the map, on or off while it plays (clean map).
    frame.icons = makeButton(frame, 74, "Icons on", function()
        replay.SetClean(not cleanOn())
        updatePanel()
    end)
    frame.icons:SetPoint("RIGHT", frame.close, "LEFT", -6, 0)
    frame.momentsButton = makeButton(frame, 74, "Moments", function() replay.ToggleMoments() end)
    frame.momentsButton:SetPoint("RIGHT", frame.icons, "LEFT", -6, 0)
    frame.summary:SetPoint("RIGHT", frame.momentsButton, "LEFT", -10, 0)
    -- The list of big moments, below the panel on the right.
    local moments = WalkMapProfile.CreateFrame("Frame", nil, frame)
    moments:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, -2)
    if moments.SetClampedToScreen then moments:SetClampedToScreen(true) end
    moments:SetWidth(280)
    moments:SetFrameLevel(frame:GetFrameLevel() + 5)
    moments:EnableMouse(true)
    if WalkMapUI and WalkMapUI.Menu then pcall(WalkMapUI.Menu, moments) end
    moments.rows = {}
    moments:Hide()
    frame.moments = moments

    -- The day: a drop-down of the saved days (the first button, so the
    -- D-pad reaches it from Play).
    frame.dayPick = makeButton(frame, 112, "", function() replay.ToggleDays() end)
    frame.dayPick:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
    frame.dayPick:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(WalkMapL("Choose a day."))
            GameTooltip:Show()
        end
    end)
    frame.dayPick:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    frame.dayButton = frame.dayPick
    frame.play = makeButton(frame, 64, "Play", function()
        local _, final = firstLast()
        if not state.playing and state.t >= final then replay.Seek((firstLast())) end
        state.playing = not state.playing
        if not state.playing then stopLong() end
        updatePanel()
    end)
    frame.play:SetPoint("LEFT", frame.dayPick, "RIGHT", 6, 0)
    frame.speed = makeButton(frame, 50, "60x", function()
        state.speed = state.speed % #SPEEDS + 1
        updatePanel()
    end)
    frame.speed:SetPoint("LEFT", frame.play, "RIGHT", 6, 0)
    frame.keep = makeButton(frame, 92, "Keep this day", function()
        local entry = replay.Day(state.key)
        if entry then replay.Keep(state.key, not entry.keep) end
        updatePanel()
    end)
    frame.keep:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    -- Sound on or off, right here (the same as the setting).
    frame.sound = makeButton(frame, 74, "Sound on", function()
        replay.SetSounds(not soundsOn())
        updatePanel()
    end)
    frame.sound:SetPoint("RIGHT", frame.keep, "LEFT", -6, 0)

    -- The timeline: click or drag to jump.
    local bar = WalkMapProfile.CreateFrame("Button", nil, frame)
    bar:SetHeight(14)
    bar:SetPoint("LEFT", frame.speed, "RIGHT", 12, 0)
    bar:SetPoint("RIGHT", frame.sound, "LEFT", -60, 0)
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints(bar)
    bar.back:SetColorTexture(0, 0, 0, 0.55)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.fill:SetColorTexture(1, 0.82, 0.25, 0.8)
    local function seekToCursor()
        if not (GetCursorPosition and bar.GetLeft) then return end
        local cx = GetCursorPosition()
        local scale = bar:GetEffectiveScale() or 1
        local left, width = bar:GetLeft(), bar:GetWidth()
        if not (cx and left and width) or width <= 0 then return end
        local share = math.max(0, math.min(1, (cx / scale - left) / width))
        replay.Seek(replay.TimeAt(share))
    end
    bar:SetScript("OnMouseDown", function(self)
        seekToCursor()
        self:SetScript("OnUpdate", seekToCursor)
    end)
    bar:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    frame.bar = bar
    frame.clock = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.clock:SetPoint("LEFT", bar, "RIGHT", 8, 0)
    -- With a controller: what LB/RB do, just above the timeline.
    frame.padHint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    -- One line over the middle of the timeline, never wrapped: it has a row
    -- of its own (the panel grows for it, see layout below).
    -- Over the whole row of buttons (the timeline alone can be too short).
    frame.padHint:SetPoint("BOTTOMLEFT", frame.dayPick, "TOPLEFT", 0, 5)
    frame.padHint:SetPoint("BOTTOMRIGHT", frame.keep, "TOPRIGHT", 0, 5)
    frame.padHint:SetJustifyH("CENTER")
    if frame.padHint.SetWordWrap then frame.padHint:SetWordWrap(false) end

    -- The running list (top right): totals so far, then the final result.
    local list = WalkMapProfile.CreateFrame("Frame", nil, frame)
    list:SetSize(256, 408)
    list:SetPoint("TOPLEFT", parent, "TOPRIGHT", 2, 0)
    if list.SetClampedToScreen then list:SetClampedToScreen(true) end
    list:SetFrameLevel(frame:GetFrameLevel())
    list:EnableMouse(true)
    if WalkMapUI and WalkMapUI.Menu then pcall(WalkMapUI.Menu, list) end
    list.heading = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    list.heading:SetPoint("TOPLEFT", list, "TOPLEFT", 12, -10)
    list.rows = {}
    -- Rows as many as the day needs (made when first needed); Latest and
    -- its lines follow the last row, and the list grows to fit.
    function list.Row(i)
        if not list.rows[i] then
            local label = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetPoint("TOPLEFT", list, "TOPLEFT", 12, -12 - i * 16)
            label:SetJustifyH("LEFT")
            local value = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            value:SetPoint("TOPRIGHT", list, "TOPRIGHT", -12, -12 - i * 16)
            value:SetJustifyH("RIGHT")
            list.rows[i] = {label, value}
        end
        return list.rows[i]
    end
    for i = 1, 14 do list.Row(i) end
    list.recent = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    list.log = {}
    for i = 1, 6 do
        local line = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line:SetPoint("RIGHT", list, "RIGHT", -10, 0)
        line:SetJustifyH("LEFT")
        -- One line each (15 apart): a long one is cut short with "...", it
        -- never runs into the next.
        line:SetWordWrap(false)
        list.log[i] = line
    end
    function list.Layout(count)
        count = math.max(count, 7)
        list.recent:ClearAllPoints()
        list.recent:SetPoint("TOPLEFT", list, "TOPLEFT", 12, -12 - (count + 1) * 16 - 4)
        for i, line in ipairs(list.log) do
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", list, "TOPLEFT", 12, -12 - (count + 2) * 16 - (i - 1) * 15 - 4)
            line:SetPoint("RIGHT", list, "RIGHT", -10, 0)
        end
        list:SetHeight(12 + (count + 2) * 16 + 6 * 15 + 4 + 44)
    end
    list.Layout(10)
    -- The day card: the day's big numbers, made for a screenshot.
    list.cardButton = makeButton(list, 120, "Day card", function() replay.ToggleCard() end)
    list.cardButton:SetPoint("BOTTOM", list, "BOTTOM", 0, 10)
    list.walkmapNativeFirstButton = list.cardButton
    frame.list = list

    -- With a controller: the bar and the day list join the game's window
    -- navigation like WalkMap's quest log (D-pad between buttons, A to press).
    if WalkMapNativeController and WalkMapNativeController.WatchPanel then
        -- The list first: the game focuses the window it hears about last,
        -- and that must be the player, on Play. (Never by asking the game to
        -- focus a window: an addon's call there taints the game's focus state
        -- and the next focus change is blocked, SetPreferredGamepadInteractTarget.)
        pcall(WalkMapNativeController.WatchPanel, list, nil)
        pcall(WalkMapNativeController.WatchPanel, frame, nil)
        pcall(WalkMapNativeController.WatchPanel, days, frame.dayPick)
        pcall(WalkMapNativeController.WatchPanel, moments, frame.momentsButton)
        frame.walkmapNativeFirstButton = frame.play
    end

    frame:SetScript("OnUpdate", tick)
    -- The map closed (or the panel did): back to where you are next time.
    frame:SetScript("OnShow", function(self) moveFocusHint(self) end)
    frame:SetScript("OnHide", function(self)
        moveFocusHint(nil)
        if WalkMapCore and WalkMapCore.FollowReplay then WalkMapCore.FollowReplay(nil) end
        state.playing = false
        restoreClean()
        if self.moments and self.moments:IsShown() then self.moments:Hide() end
        if replay.card and replay.card:IsShown() then replay.card:Hide() end
        stopLong()
        hideDrawing()
        local big = replay.Banner and replay.Banner()
        if big then big.left = nil big:Hide() end
        if replay.HideHover then replay.HideHover() end
        if state.key then
            state.key, state.dotMap = nil, nil
            if WalkMapMaps and WalkMapMaps.Choose then WalkMapMaps.Choose(nil) end
        end
        -- The map closed: the player stays closed when the map opens again
        -- (it is already out of sight, so this hides nothing on screen).
        if self:IsShown() then self:Hide() end
    end)
    frame:Hide()
    return frame
end

-- XP and gold (net) per hour played up to a time, and in the last hour.
function replay.PerHour(key, upTo)
    local totals = replay.Totals(key, upTo)
    if totals.played < 600 then return nil end
    local hours = totals.played / 3600
    local before = replay.Totals(key, (upTo or math.huge) - 3600)
    local lastPlayed = totals.played - before.played
    local lastHours = math.max(lastPlayed, 1) / 3600
    local net = totals.gained - totals.spent
    local lastNet = net - (before.gained - before.spent)
    return {
        xp = math.floor(totals.xp / hours + 0.5),
        net = math.floor(net / hours + 0.5),
        lastPlayed = lastPlayed,
        lastXP = math.floor((totals.xp - before.xp) / lastHours + 0.5),
        lastNet = math.floor(lastNet / lastHours + 0.5),
    }
end

-- One line about a day: time played, XP, money, level ups, kills, deaths.
function replay.SummaryLine(key)
    local t = replay.Totals(key)
    if t.played < 60 then return nil end
    local parts = {played(t.played) .. " " .. WalkMapL("played")}
    if t.xp > 0 then parts[#parts + 1] = "+" .. thousands(t.xp) .. " XP" end
    local net = t.gained - t.spent
    if net ~= 0 then parts[#parts + 1] = (net > 0 and "+" or "-") .. coins(net) end
    if t.levels > 0 then parts[#parts + 1] = t.levels .. " " .. WalkMapL(t.levels == 1 and "level up" or "level ups") end
    if t.kills > 0 then parts[#parts + 1] = t.kills .. " " .. WalkMapL("kills") end
    if t.deaths > 0 then parts[#parts + 1] = t.deaths .. " " .. WalkMapL(t.deaths == 1 and "death" or "deaths") end
    return table.concat(parts, ", ")
end
local function say(text)
    if WalkMapCore and WalkMapCore.Say then WalkMapCore.Say(text) elseif print then print(text) end
end
-- At login (Settings > Map > Day summary at login): today so far, or the
-- last day you played.
function replay.LoginSummary()
    if not on() or (type(WalkMapCharacterSettings) == "table" and WalkMapCharacterSettings.replaySummary == false) then return false end
    local key = today()
    local line = replay.SummaryLine(key)
    local totals = replay.Totals(key)
    if line and totals.played >= 300 then say(WalkMapL("Today so far") .. ": " .. line) return true end
    for _, other in ipairs(replay.Days()) do
        if other ~= key then
            line = replay.SummaryLine(other)
            if line then say(WalkMapL("Last time") .. " (" .. dayName(other) .. "): " .. line) return true end
        end
    end
    return false
end
-- /walkmap day
function replay.SayToday()
    local line = replay.SummaryLine((today()))
    say(line and (WalkMapL("Today") .. ": " .. line) or WalkMapL("Nothing noted today yet."))
end

local KINDS = {repair = "Repair", vendor = "Vendor", auction = "Auction house", mail = "Mail", trainer = "Trainer",
    flight = "Flight", loot = "Loot", quest = "Quest"}

-- The running list: what happened up to the playback time.
local listAt = -100
updateList = function(force)
    local list = panel and panel.list
    if not (list and state.key) then return end
    local at = clock()
    if not force and at - listAt < 0.2 then return end
    listAt = at
    local _, final = firstLast()
    local done = state.t >= final and not state.playing
    local totals = replay.Totals(state.key, state.t)
    list.heading:SetText(WalkMapL(done and "Final result" or "So far"))
    -- At the end of a record day: which records it holds (a row of its own).
    local records = done and replay.Records()[state.key]
    local net = totals.gained - totals.spent
    local rows = {
        {"Time played", played(totals.played)},
        {"XP gained", thousands(totals.xp) .. (totals.levels > 0 and ("  (+" .. totals.levels .. " "
            .. WalkMapL(totals.levels == 1 and "level" or "levels") .. ")") or "")},
        {"Gold gained", "|cff40ff40+" .. coins(totals.gained) .. "|r"},
        {"Gold spent", "|cffff5050-" .. coins(totals.spent) .. "|r"},
        {"Net", (net >= 0 and "|cff40ff40+" or "|cffff5050-") .. coins(net) .. "|r"},
        {"Kills", tostring(totals.kills)},
        {"Deaths", tostring(totals.deaths)},
    }
    -- Per hour played: the day so far, and the last hour.
    local rate = replay.PerHour(state.key, state.t)
    local function money(c) return (c >= 0 and "|cff40ff40+" or "|cffff5050-") .. coins(c) .. "|r" end
    if rate then
        rows[#rows + 1] = {"XP per hour", thousands(rate.xp)}
        rows[#rows + 1] = {"Gold per hour", money(rate.net)}
        rows[#rows + 1] = {"Last hour", rate.lastPlayed >= 300
            and (thousands(rate.lastXP) .. " XP  " .. money(rate.lastNet)) or "|cff9a9a9a-|r"}
    end
    local fish = replay.Fish(state.key, state.t)
    if fish > 0 then rows[#rows + 1] = {"Fish caught", tostring(fish)} end
    local gathered = replay.Gathered(state.key, state.t)
    for _, kind in ipairs({"herb", "ore", "skin"}) do
        if gathered[kind] then rows[#rows + 1] = {GATHER_LABELS[kind], tostring(gathered[kind])} end
    end
    if records then
        local names = {}
        for _, name in ipairs(records) do names[#names + 1] = WalkMapL(name) end
        rows[#rows + 1] = {"|cffffd100" .. WalkMapL("Record") .. ":|r " .. table.concat(names, ", "), ""}
    end
    -- The enemies you killed most so far.
    local fights = replay.Fights(state.key, state.t)
    if fights.top[1] then
        rows[#rows + 1] = {"|cffffd100" .. WalkMapL("Top enemies") .. "|r", ""}
        for _, enemy in ipairs(fights.top) do rows[#rows + 1] = {"  " .. enemy[1], "x" .. enemy[2]} end
    end
    for i = #rows + 1, #list.rows do list.rows[i][1]:SetText("") list.rows[i][2]:SetText("") end
    for i, row in ipairs(rows) do
        local line = list.Row(i)
        line[1]:SetText(WalkMapL(row[1]))
        line[2]:SetText(row[2])
    end
    if list.shownRows ~= #rows then list.shownRows = #rows list.Layout(#rows) end
    -- The latest money, level ups and deaths.
    list.recent:SetText(WalkMapL("Latest"))
    local latest = {}
    local events = eventsOf()
    -- A quest's money goes on the line with its name.
    local questMoney, used = questPairs()
    for _, e in ipairs(events) do
        if e[1] > state.t then break end
        local kind, amount, text = e[2], e[6], nil
        if used[e] then
            text = nil
        elseif kind == "turnin" then
            text = "|cffffd100" .. tostring(e[7] or "?") .. "|r"
            if questMoney[e] then text = text .. " |cff40ff40+" .. coins(questMoney[e]) .. "|r" end
        elseif KINDS[kind] and type(amount) == "number" then
            text = WalkMapL(KINDS[kind]) .. " " .. (amount >= 0 and "|cff40ff40+" or "|cffff5050-") .. coins(amount) .. "|r"
        elseif kind == "level" then
            text = "|cffffd100" .. WalkMapL("Level up") .. " " .. tostring(amount or "") .. "|r"
        elseif kind == "death" then
            text = sightText(e)
        elseif kind == "kill" and isRare(e) then
            text = rareText(e)
        elseif kind == "item" or kind == "discover" or kind == "taxi" or kind == "hearth" or kind == "revive"
            or kind == "spell" or kind == "tame" or kind == "skill" or kind == "standing" or kind == "fish"
            or kind == "gather" then
            text = sightText(e)
        elseif kind == "enter" then
            text = "|cffc8a0ff" .. WalkMapL("In") .. " " .. tostring(e[7] or "?") .. "|r"
        elseif kind == "leave" then
            text = "|cffc8a0ff" .. WalkMapL("Out of") .. " " .. tostring(e[7] or "?") .. "|r"
        end
        if text then
            latest[#latest + 1] = "|cff9a9a9a" .. fmtTime(e[1]) .. "|r  " .. text
            if #latest > #list.log then table.remove(latest, 1) end
        end
    end
    for i, line in ipairs(list.log) do line:SetText(latest[i] or "") end
end
replay.UpdateList = updateList

updatePanel = function()
    if not panel then return end
    updateList()
    local entry = replay.Day(state.key)
    panel.dayPick.label:SetText(dayName(state.key) .. "  |TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-4|t")
    local s = replay.Summary(state.key)
    -- Distance, and what the route's colours mean.
    local legend = {}
    for _, name in ipairs(replay.STYLE_ORDER) do
        local style = STYLES[name]
        legend[#legend + 1] = string.format("|cff%02x%02x%02x%s|r", math.floor(style[1] * 255), math.floor(style[2] * 255), math.floor(style[3] * 255),
            WalkMapL(replay.MODE_NAMES and replay.MODE_NAMES[name] or name))
    end
    panel.summary:SetText(string.format("%s %s yd     ", WalkMapL("Distance"), thousands(s.yards))
        .. table.concat(legend, "  "))
    setLabel(panel.play, state.playing and "Pause" or "Play")
    panel.speed.label:SetText(SPEEDS[state.speed] .. "x")
    setLabel(panel.keep, entry and entry.keep and "Kept" or "Keep this day")
    setLabel(panel.sound, soundsOn() and "Sound on" or "Sound off")
    setLabel(panel.icons, cleanOn() and "Icons off" or "Icons on")
    local pad = WalkMapExtras and WalkMapExtras.ControllerMode and WalkMapExtras.ControllerMode()
    panel.padHint:SetText(pad and ("|cffffd100LB|r " .. WalkMapL("5 min back") .. "     " .. WalkMapL("5 min forward") .. " |cffffd100RB|r"
        .. "     |cffffd100LT|r/|cffffd100RT|r " .. WalkMapL("other window")) or "")
    -- Rows that never overlap, however narrow the map: the summary and the
    -- legend (as many lines as they wrap to), the controller hint, the buttons.
    local top = math.max(22, (panel.summary.GetStringHeight and panel.summary:GetStringHeight()) or 12)
    local height = 10 + top + 4 + (pad and 16 or 0) + 4 + 22 + 10
    if math.abs((panel:GetHeight() or 0) - height) > 0.5 then panel:SetHeight(height) end
    panel.icons.label:SetTextColor(1, 1, 1, cleanOn() and 0.5 or 1)
    panel.sound.label:SetTextColor(1, 1, 1, soundsOn() and 1 or 0.5)
    local first, final = firstLast()
    local share = final > first and replay.ShareOf(state.t) or 0
    markBreaks(panel.bar)
    local width = panel.bar:GetWidth() or 0
    panel.bar.fill:SetWidth(math.max(1, width * math.max(0, math.min(1, share))))
    panel.clock:SetText(fmtTime(state.t))
end

-- Zones > Replay your day: open the map with the newest day.
function replay.Open(key)
    if not on() then return false end
    local list = replay.Days()
    key = key or list[1]
    if not key then
        if WalkMapCore and WalkMapCore.Say then WalkMapCore.Say(WalkMapL("Nothing to replay yet: WalkMap notes your day as you play.")) end
        return false
    end
    if WalkMapCore and WalkMapCore.frame and not WalkMapCore.frame:IsShown() and WalkMap_Toggle then
        pcall(WalkMap_Toggle)
    end
    panel = panel or createPanel()
    if not panel then return false end
    panel:Show()
    chooseDay(key)
    state.playing = true
    updatePanel()
    return true
end

function replay.Close()
    if panel and panel:IsShown() then hide(panel) return end
    state.playing, state.key, state.dotMap = false, nil, nil
end

function replay.IsOpen() return panel ~= nil and panel:IsShown() end
function replay.Panel() return panel, panel and panel.days, panel and panel.moments, panel and panel.list, replay.card end

-- LB/RB on a controller: back or forward 5 minutes of the day, playing on
-- if it was playing.
local STEP = 300
function replay.Step(direction)
    if not (panel and panel:IsShown() and state.key) then return false end
    local first, final = firstLast()
    local playing = state.playing
    local target = state.t + direction * STEP
    -- Logged out (or AFK) in between: nothing happened there, so a jump
    -- into such a gap goes on to where you played again.
    local p, inside, nearest = points(), false, nil
    local from, to = math.min(state.t, target), math.max(state.t, target)
    for i = 1, #p, 4 do
        local t = p[i]
        if t > from and t < to then inside = true break end
        if direction > 0 and t >= to then nearest = nearest or t end
        if direction < 0 and t <= from then nearest = t end
    end
    if not inside and nearest then
        if direction > 0 and nearest > target then target = nearest end
        if direction < 0 and nearest < target then target = nearest end
    end
    replay.Seek(math.max(first, math.min(final, target)))
    state.playing = playing and state.t < final
    updatePanel()
    return true
end
function replay.State() return state end
function replay.Drawn()
    local used, skullsShown, floatsShown, killsShown = 0, 0, 0, 0
    for _, mark in ipairs(kills) do if mark:IsShown() then killsShown = killsShown + 1 end end
    for _, line in ipairs(lines) do if line:IsShown() then used = used + 1 end end
    for _, skull in ipairs(skulls) do if skull:IsShown() then skullsShown = skullsShown + 1 end end
    for _, float in ipairs(floats) do if float:IsShown() then floatsShown = floatsShown + 1 end end
    return used, skullsShown, floatsShown, dot and dot:IsShown() or false, killsShown
end
function replay.Floats() return floats end
function replay.Waiting() return #waiting end
function replay.List() return panel and panel.list end
function replay.Lines() return lines end

function replay.SettingChanged()
    if not on() then replay.Close() last = nil end
end
