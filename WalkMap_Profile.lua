-- WalkMap CPU check (/walkmap cpu): how much time WalkMap's own frames spend
-- in their OnUpdate and OnEvent scripts, by where the frame was made.
-- WalkMap's files make frames through WalkMapProfile.CreateFrame, which only
-- remembers where each frame was made. A check wraps the scripts for its 15
-- seconds and puts them back. Protected (secure) frames are left alone.
WalkMapProfile = WalkMapProfile or {}
local profile = WalkMapProfile

local measuring = false
local totals, calls = {}, {}

local function now()
    return debugprofilestop and debugprofilestop() or (GetTime and GetTime() * 1000) or 0
end

local function wrap(label, fn)
    if type(fn) ~= "function" then return fn end
    return function(...)
        if not measuring then return fn(...) end
        local start = now()
        local a, b, c, d = fn(...)
        totals[label] = (totals[label] or 0) + (now() - start)
        calls[label] = (calls[label] or 0) + 1
        return a, b, c, d
    end
end

-- Time one part of a script under its own name (only while a check runs).
function profile.Measure(label, fn, ...)
    if not measuring then return fn(...) end
    local start = now()
    local a, b, c, d = fn(...)
    totals[label] = (totals[label] or 0) + (now() - start)
    calls[label] = (calls[label] or 0) + 1
    return a, b, c, d
end

local SCRIPTS = {"OnUpdate", "OnEvent"}
-- WalkMap's own frames and where they were made. The frames themselves are
-- left exactly as the game made them: no method on them is replaced. (1.14.27
-- replaced SetScript/HookScript on each frame; the game's controller code
-- calls HookScript on WalkMap's windows, so it ran WalkMap code in the middle
-- of its own and then refused SetPreferredGamepadInteractTarget.)
local frames = setmetatable({}, {__mode = "k"})

-- Where in WalkMap the frame was made ("WalkMap_Learn.lua:412").
local function origin()
    local stack = debugstack and debugstack(3, 1, 0) or ""
    local file, line = stack:match("([%w_]+%.lua)%D+(%d+)")
    return file and (file .. ":" .. line) or "WalkMap"
end

function profile.CreateFrame(kind, name, parent, template, id)
    local frame = CreateFrame(kind, name, parent, template, id)
    if not frame or (type(template) == "string" and template:find("Secure"))
        or (frame.IsProtected and frame:IsProtected()) then
        return frame
    end
    frames[frame] = origin()
    return frame
end

-- Only while a check runs: wrap the scripts WalkMap's frames have now, and
-- put the originals back afterwards (unless the script was changed since).
local wrapped = {}
local function wrapAll()
    wrapped = {}
    for frame, label in pairs(frames) do
        for _, script in ipairs(SCRIPTS) do
            local ok, fn = pcall(frame.GetScript, frame, script)
            if ok and type(fn) == "function" then
                local wrapper = wrap(label .. " " .. script, fn)
                if pcall(frame.SetScript, frame, script, wrapper) then
                    wrapped[#wrapped + 1] = {frame, script, fn, wrapper}
                end
            end
        end
    end
end
local function unwrapAll()
    for _, entry in ipairs(wrapped) do
        local frame, script, fn, wrapper = entry[1], entry[2], entry[3], entry[4]
        local ok, current = pcall(frame.GetScript, frame, script)
        if ok and current == wrapper then pcall(frame.SetScript, frame, script, fn) end
    end
    wrapped = {}
end

-- Measure for `seconds`, then print the busiest places.
function profile.Run(seconds, print)
    seconds = tonumber(seconds) or 15
    print = print or function(text) DEFAULT_CHAT_FRAME:AddMessage(text) end
    if measuring then print("A CPU check is already running.") return end
    totals, calls = {}, {}
    measuring = true
    wrapAll()
    print(("Measuring WalkMap's CPU for %d seconds - play as usual."):format(seconds))
    C_Timer.After(seconds, function()
        measuring = false
        unwrapAll()
        local list, sum = {}, 0
        for label, ms in pairs(totals) do
            list[#list + 1] = {label, ms}
            sum = sum + ms
        end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        print(("CPU: %.0f ms in %d s (%.1f ms a second), busiest first:"):format(sum, seconds, sum / seconds))
        for i = 1, math.min(10, #list) do
            local label, ms = list[i][1], list[i][2]
            print(("  %.0f ms  %s  (%d calls)"):format(ms, label, calls[label] or 0))
        end
        profile.last = list
    end)
end
