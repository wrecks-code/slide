-- The switches for the app Slide Replay. Replay.lua does the work, the same file as in the small addon of that name, for people
-- without Slide UI. Here both are off until somebody has the app.
local ADDON, ns = ...

function ns.usesApp()
    return ns.isOn("recording") or ns.isOn("phone")
end

-- Nobody without the app hears of it. It brings one of these two addons along.
function ns.hasApp()
    return SlideBuilds ~= nil or C_AddOns.DoesAddOnExist("SlideReplay") or ns.usesApp()
end

local function entry(key, name, text)
    ns.module({key = key, name = name, text = text, wanted = ns.hasApp,
        get = function() return SlideReplay.IsOn(key) end,
        set = function(on) SlideReplay.SetOn(key, on) end})
end
entry("recording", "Recording", "Records the combat log, ratings and scores in arenas and battlegrounds.")
entry("phone", "Phone alert", "Slide Companion on your phone rings when a PvP queue is ready.")

-- At login, before the small addon goes: its switches move in here, and as long as both are there they share them.
function ns.adoptReplay()
    if SlideReplay.home == ADDON then
        SLASH_SLIDEREPLAY1, SLASH_SLIDEREPLAY2, SLASH_SLIDEREPLAY3 = "/slidereplay", unpack(ns.FORMER.appCommands)
        SlashCmdList.SLIDEREPLAY = SlideUI_Open
        return
    end
    SlideUIOptions = SlideUIOptions or {}
    for key, on in pairs(SlideReplayOptions) do
        if SlideUIOptions[key] == nil then
            SlideUIOptions[key] = on
        end
    end
    SlideReplayOptions = SlideUIOptions
end
