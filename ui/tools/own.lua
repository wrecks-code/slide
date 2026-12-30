-- Without the small addon beside ours (OWN=1): the switches are off, then its work is done here.
local function is(name, a, b)
    print(a == b and "ok" or "FAIL", name, a == b and "" or tostring(a) .. " ~= " .. tostring(b))
end
geterrorhandler = function()
    return function(text) print("FAIL own", text) end
end
local app
for _, o in ipairs(allobjs) do
    local call = o.scripts.OnEvent
    if call and debug.getinfo(call).source:find("/Replay.lua") then
        app = o
    end
end
local function send(event, ...)
    app.scripts.OnEvent(app, event, ...)
end
send("ADDON_LOADED", "SlideUI")
SlideUISettings = {modules = {}}
for _, module in ipairs(ns.modules()) do
    if not module.get then
        SlideUISettings.modules[module.key] = false
    end
end
local shots = 0
Screenshot = function() shots = shots + 1 end
C_Timer.After = function(_, call) call() end
GetPhysicalScreenSize = GetPhysicalScreenSize or function() return 2560, 1440 end
send("PLAYER_LOGIN")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
is("our own file does the work", SlideReplay.home, "SlideUI")
is("off for people without the app", ns.usesApp(), false)
is("/kwc still leads somewhere", SlashCmdList.SLIDEREPLAY, SlideUI_Open)
do -- without the app its page isn't there, with it, or once it was switched on, it is
    local function named()
        local modules = {}
        for _, module in ipairs(ns.modules()) do modules[module.key] = true end
        return modules.recording == true and modules.phone == true
    end
    is("nothing speaks of the app", ns.hasApp() or named(), false)
    ns.setOn("phone", true)
    is("switched on by its command", ns.hasApp() and named(), true)
    ns.setOn("phone", false)
    SlideBuilds = {}
    is("the app brought its numbers", ns.hasApp() and named(), true)
    SlideBuilds = nil
    SlideUI_Open()
    local page = false
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and o.text == "Slide Replay app" then page = true end
    end
    is("no page for it in the settings", page, false)
    SlideUIWindow:Hide()
end
GetMaxBattlefieldID = function() return 1 end
local status
GetBattlefieldStatus = function() return status, nil, nil, nil, nil, "RATEDSHUFFLE" end
local function pop()
    status = "none"
    send("UPDATE_BATTLEFIELD_STATUS")
    status = "confirm"
    send("UPDATE_BATTLEFIELD_STATUS")
end
pop()
is("no picture then", shots, 0)
ns.setOn("phone", true)
pop()
is("a picture for the phone", shots, 1)
is("kept in our own settings", SlideUIOptions.phone, true)
-- With the small addon there as well both stay on and share their switches, so either can go.
local small, asked = 2, 0
C_AddOns.DoesAddOnExist = function(name) return name == "SlideReplay" end
C_AddOns.GetAddOnEnableState = function(name) return name == "SlideReplay" and small or 0 end
C_AddOns.DisableAddOn = function(name) if name == "SlideReplay" then small = 0 end end
C_AddOns.EnableAddOn = function(name, who) if name == "SlideReplay" and not who then small, asked = 2, asked + 1 end end
C_AddOns.SaveAddOns = function() end
SlideReplay.home, SlideReplayOptions, SlideUIOptions = "SlideReplay", {recording = true, phone = false}, nil
ns.startModules()
is("the small addon stays on", small, 2)
is("its switches stay as they were", SlideUIOptions.recording and not SlideUIOptions.phone, true)
ns.setOn("phone", true)
is("a switch here is one there", SlideReplayOptions.phone, true)
is("one place for the settings", SlashCmdList.SLIDEREPLAY == SlideUI_Open and SlideReplay_Open == SlideUI_Open, true)
SlideReplayOptions, SlideUIOptions = {recording = true, phone = true, at = 5}, {recording = false, at = 9}
ns.startModules()
is("back after a while: what was chosen last counts", SlideReplayOptions.recording or not SlideReplayOptions.phone, false)
SlideReplayOptions, SlideUIOptions = {recording = true, at = 9}, {recording = false, at = 5}
ns.startModules()
is("the other way round too", SlideUIOptions.recording, true)
small, asked, ns.saved.replaced = 0, 0, {["SlideReplay" .. UnitGUID("player")] = true, SlideReplayElse = true, Other = true}
ns.startModules()
is("switched off by 0.8.6: on again for every character", small .. " " .. asked, "2 1")
small = 0
ns.startModules()
is("but only once", small .. " " .. asked, "0 1")
is("the rest of the list stays", ns.saved.replaced.Other, true)
