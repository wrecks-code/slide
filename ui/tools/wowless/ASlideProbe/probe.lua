-- Hears every error of a run, ours and the game's, and walks through what a player would open.
ProbeLog = {errors = {}}
local log = ProbeLog -- what the last run left is loaded over it
local step, seen, later = "loading", {}, nil
local function hear(message, kind)
    message = tostring(message)
    local key = kind .. message
    if seen[key] then
        seen[key].count = seen[key].count + 1
        return
    end
    seen[key] = {kind = kind, message = message, step = step, count = 1, stack = debugstack(3) or ""}
    log.errors[#log.errors + 1] = seen[key]
end
local function handler(message)
    hear(message, "error")
    if later then
        pcall(later, message)
    end
end
local set = seterrorhandler
set(handler)
function seterrorhandler(fn) later = fn end

local function try(name, fn)
    step = name
    local ok, message = xpcall(fn, function(m) return tostring(m) .. "\n" .. (debugstack(2) or "") end)
    if not ok then
        hear(message, "step")
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LUA_WARNING", "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        ProbeLog = log
        return
    elseif event == "PLAYER_LOGIN" then
        step = "login"
        return
    elseif event ~= "PLAYER_ENTERING_WORLD" then
        hear(strjoin(" ", event, tostringall(...)), "blocked")
        return
    end
    step = "world"
    local list = {}
    local function add(name, fn)
        if not (ProbeSkip and ProbeSkip[name]) then
            list[#list + 1] = {name, fn}
        end
    end
    local slide = SlashCmdList.SLIDEUI
    if slide then
        for _, words in ipairs({"", "", "setup", "preview", "preview", "errors", "test", "dummy", "dummy off"}) do
            add("/slide " .. words, function() slide(words) end)
        end
    end
    add("character", function() ToggleCharacter("PaperDollFrame") end)
    add("bags", function() ToggleAllBags() end)
    add("bags again", function() ToggleAllBags() end)
    add("map", function() ToggleWorldMap() end)
    add("map again", function() ToggleWorldMap() end)
    add("edit mode", function() ShowUIPanel(EditModeManagerFrame) end)
    add("edit mode off", function() HideUIPanel(EditModeManagerFrame) end)
    local at = 0
    local function nextStep()
        at = at + 1
        if list[at] then
            try(list[at][1], list[at][2])
            if ProbeAfter then ProbeAfter(list[at][1]) end -- the real game takes a picture
            C_Timer.After(ProbePause or 0.5, nextStep)
        else
            step = "later"
            log.finished = true
        end
    end
    C_Timer.After(1, nextStep)
end)
