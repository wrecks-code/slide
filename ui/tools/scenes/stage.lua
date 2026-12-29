-- What a scene is made of. Scene(function() ... end) runs once after the reload that brought it.
--   at(seconds, fn)       later, counted from the start of the scene
--   note(what, ...)       a line for the result
--   is(what, got, want)   a check: ok or FAIL
--   shot()                a picture
--   server(command)       a command for the test server, as a game master: server("additem 2589 20")
--   fake(event, ...)      an event of the game as if it had happened, for everybody who listens: chat, loot, invitations
--   stand(name, value)    another answer of a function of the game for this scene: stand("IsResting", function() return true end)
-- "-- say: <line>" is typed into the chat, such as .additem 2589 20. "-- wait: <seconds>" until all that is through.
-- "-- after: <line>" is typed once the scene runs, for what only a player may do: /target, /cast, /startattack.
-- "-- after: click 1016 1040" is a click there, as on a screen of 2560 x 1440.
-- "-- covers: Map FlightData" at the top names the files of Slide it is for: scenes.sh plays it when one of them has changed.
-- "-- last: 8" how many seconds it takes, if that stands nowhere as at(8, ...).
-- "-- games: forever" if it is only for one of them.
-- "-- server: <command>" lines at the top of a scene are given to the server's console before the reload.
local function quiet() -- the game's own hints lie over what is to be seen
    MainMenuMicroButton_SetAlertsEnabled(false, "slidetest")
    HelpTip:SetHelpTipsEnabled("slidetest", false)
    SetCVar("showTutorials", 0) SetCVar("showNPETutorials", 0) SetCVar("hideHelptips", 1)
end
quiet()
-- Slide's setup switches off addons it doesn't know, and this is one.
local stay = CreateFrame("Frame")
stay:RegisterEvent("PLAYER_LOGOUT")
stay:SetScript("OnEvent", function() C_AddOns.EnableAddOn("ASlideProbe", UnitGUID("player")) end)
SceneLog = {}
local log = {notes = {}, errors = {}}
local function text(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local one = select(i, ...)
        parts[i] = issecretvalue and issecretvalue(one) and "(secret)" or tostring(one)
    end
    return table.concat(parts, " | ")
end
local old = geterrorhandler()
seterrorhandler(function(message)
    log.errors[#log.errors + 1] = tostring(message) .. "  <  " .. (debugstack(3) or ""):gsub("\n", " < "):sub(1, 300)
    return old(message)
end)
function note(what, ...) log.notes[#log.notes + 1] = what .. ": " .. text(...) end
function is(what, got, want) log.notes[#log.notes + 1] = (got == want and "ok   " or "FAIL ") .. what .. (got == want and "" or ": " .. text(got) .. " instead of " .. text(want)) end
function at(seconds, fn) log.last = math.max(log.last or 0, seconds) C_Timer.After(seconds, function() xpcall(fn, geterrorhandler()) end) end
function fake(event, ...)
    for _, frame in ipairs({GetFramesRegisteredForEvent(event)}) do
        local handler = not frame:IsForbidden() and frame:GetScript("OnEvent")
        if handler then xpcall(handler, geterrorhandler(), frame, event, ...) end
    end
    -- Many go through a table of the game instead: PARTY_INVITE_REQUEST is GameEvent.HandlePartyInviteRequest there.
    local own = GameEvent and GameEvent["Handle" .. event:lower():gsub("_?(%a+)", function(word) return word:sub(1, 1):upper() .. word:sub(2) end)]
    if own then xpcall(own, geterrorhandler(), nil, event, ...) end
end
function stand(name, value)
    local at = _G
    for part in name:gmatch("([^.]+)%.") do at = at[part] end
    at[name:match("[^.]+$")] = value
end
function server(command) C_ChatInfo.SendChatMessage("." .. command, "WHISPER", nil, UnitName("player")) end
function shot() Screenshot() end
function Scene(fn)
    local events = CreateFrame("Frame")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent", function(_, event)
        SceneLog = log
        if event == "PLAYER_ENTERING_WORLD" then
            events:UnregisterAllEvents()
            quiet()
            C_Timer.After(2, function()
                xpcall(fn, geterrorhandler())
                C_Timer.After((log.last or 0) + 1.5, function()
                    log.finished = true
                end)
            end)
        end
    end)
end
