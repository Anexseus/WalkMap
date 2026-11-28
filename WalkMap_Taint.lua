-- SPDX-License-Identifier: GPL-3.0-or-later
-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.
-- Taint check for the Debug report: which of the game's own values were last
-- written by WalkMap's code. A value an addon wrote is "tainted"; when the
-- game's secure code later reads it, the game can block an action and blame
-- the addon ("WalkMap has been blocked", SetPreferredGamepadInteractTarget).
-- This only reads, with the game's own issecurevariable, and runs when the
-- report is made: global names, and the fields of the game frames and tables
-- WalkMap works next to (map, quest log, minimap, gamepad, tooltips).
WalkMapTaint = WalkMapTaint or {}
local taint = WalkMapTaint

local ADDON = "WalkMap"
-- The game's frames and tables to look inside (fields one level deep).
local ROOTS = {
    "WorldMapFrame", "QuestMapFrame", "QuestLogFrame", "QuestFrame", "GossipFrame",
    "Minimap", "MinimapCluster", "GameTooltip", "ItemRefTooltip", "UIParent",
    "FrameControlsManager", "InputBindingManager", "SmartNavigationSecureHelper",
    "GamePadRadial", "GamepadRadial", "MainMenuBar", "MainActionBar", "ObjectiveTrackerFrame",
    "QuestWatchFrame", "ChatFrame1EditBox", "ChatFrameUtil", "TaxiFrame", "FlightMapFrame",
    "QuestLogMicroButton", "MainMenuMicroButton", "EventRegistry", "CVarCallbackRegistry",
}
local MAX = 40

-- Was this value last written by WalkMap? (issecurevariable gives the
-- addon's folder name as the taint.)
local function ours(by)
    return type(by) == "string" and by:find(ADDON, 1, true) == 1
end

-- {list of "name <- by", count}. Names of WalkMap's own globals are skipped.
function taint.Scan()
    local check = issecurevariable
    if type(check) ~= "function" then return nil, "issecurevariable unavailable" end
    local found, count = {}, 0
    local function add(text)
        count = count + 1
        if #found < MAX then found[#found + 1] = text end
    end
    pcall(function()
        for name in pairs(_G) do
            if type(name) == "string" and not name:find("^WalkMap") and not name:upper():find("WALKMAP", 1, true) then
                local ok, secure, by = pcall(check, name)
                if ok and not secure and ours(by) then add(name) end
            end
        end
    end)
    local canAccess = canaccesstable
    for _, rootName in ipairs(ROOTS) do
        local root = rawget(_G, rootName)
        if type(root) == "table" and (type(canAccess) ~= "function" or canAccess(root)) then
            pcall(function()
                for key in pairs(root) do
                    if type(key) == "string" and not key:find("^walkmap") then
                        local ok, secure, by = pcall(check, root, key)
                        if ok and not secure and ours(by) then add(rootName .. "." .. key) end
                    end
                end
            end)
        end
    end
    table.sort(found)
    return found, count
end

-- One line for the Debug report, plus the names found.
function taint.ReportLines()
    local found, count = taint.Scan()
    if not found then return {"Taint check: " .. tostring(count)} end
    if count == 0 then return {"Taint check: nothing of the game's own written by WalkMap"} end
    local lines = {("Taint check: %d value(s) of the game's own last written by WalkMap%s"):format(
        count, count > #found and (" (first " .. #found .. ")") or "")}
    for _, name in ipairs(found) do lines[#lines + 1] = "  " .. name end
    return lines
end
