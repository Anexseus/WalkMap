-- WalkMap CPU check (/walkmap cpu): how much time WalkMap's own frames spend
-- in their OnUpdate and OnEvent scripts, by where the frame was made.
-- WalkMap's files make frames through WalkMapProfile.CreateFrame, which marks
-- the frame and wraps those two scripts; while no check runs the wrapper only
-- tests one flag. Protected (secure) frames are left alone.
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

local WRAPPED = {OnUpdate = true, OnEvent = true}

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
    local label = origin()
    local setScript, hookScript = frame.SetScript, frame.HookScript
    frame.SetScript = function(self, script, fn, ...)
        if WRAPPED[script] then fn = wrap(label .. " " .. script, fn) end
        return setScript(self, script, fn, ...)
    end
    if hookScript then
        frame.HookScript = function(self, script, fn, ...)
            if WRAPPED[script] then fn = wrap(label .. " " .. script, fn) end
            return hookScript(self, script, fn, ...)
        end
    end
    return frame
end

-- Measure for `seconds`, then print the busiest places.
function profile.Run(seconds, print)
    seconds = tonumber(seconds) or 15
    print = print or function(text) DEFAULT_CHAT_FRAME:AddMessage(text) end
    if measuring then print("A CPU check is already running.") return end
    totals, calls = {}, {}
    measuring = true
    print(("Measuring WalkMap's CPU for %d seconds - play as usual."):format(seconds))
    C_Timer.After(seconds, function()
        measuring = false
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
