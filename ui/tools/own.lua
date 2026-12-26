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
-- With the companion there as well it goes, on every character once.
local gone = {}
C_AddOns.GetAddOnEnableState = function(name) return name == "SlideReplay" and not gone[name] and 2 or 0 end
C_AddOns.DisableAddOn = function(name) gone[name] = (gone[name] or 0) + 1 end
C_AddOns.SaveAddOns = function() end
SlideReplay.home, SlideReplayOptions, SlideUIOptions = "SlideReplay", {recording = true, phone = false}, nil
ns.startModules()
is("the companion goes", gone.SlideReplay, 1)
is("its switches stay as they were", SlideUIOptions.recording and not SlideUIOptions.phone, true)
gone = {}
ns.startModules()
is("whoever switches it on again keeps it", gone.SlideReplay, nil)
