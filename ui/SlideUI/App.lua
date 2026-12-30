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

-- At login. With the small addon there as well both share one set of switches and each saves it, so either can be deleted and the other
-- goes on as before. Up to 0.8.6 we switched the small one off, and without Slide UI nothing was recorded any more: that is undone once.
function ns.adoptReplay()
    local off
    for _, saved in pairs(SlideUIProfiles.list) do
        for key in pairs(saved.replaced or {}) do
            if key:find("^SlideReplay") then
                off, saved.replaced[key] = true, nil
            end
        end
    end
    if off and C_AddOns.DoesAddOnExist("SlideReplay") then
        C_AddOns.EnableAddOn("SlideReplay")
        C_AddOns.SaveAddOns()
    end
    if SlideReplay.home == ADDON then
        SLASH_SLIDEREPLAY1, SLASH_SLIDEREPLAY2, SLASH_SLIDEREPLAY3 = "/slidereplay", unpack(ns.FORMER.appCommands)
        SlashCmdList.SLIDEREPLAY = SlideUI_Open
        return
    end
    SlideUIOptions = SlideUIOptions or {}
    local later = (SlideReplayOptions.at or 0) > (SlideUIOptions.at or 0)
    for key, on in pairs(SlideReplayOptions) do
        if later or SlideUIOptions[key] == nil then
            SlideUIOptions[key] = on
        end
    end
    SlideReplayOptions = SlideUIOptions
    SlashCmdList.SLIDEREPLAY, SlideReplay_Open = SlideUI_Open, SlideUI_Open -- one place for the settings
end
