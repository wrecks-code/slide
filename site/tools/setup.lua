-- Draws the window of the first login, by the simulator of the addon.
C_AddOns.GetAddOnEnableState = function() return 2 end
local names = {"Bagnon", "Bartender4", "BetterBlizzFrames", "BetterBlizzPlates", "Details", "sArena_Reloaded", "SlideUI"}
C_AddOns.GetNumAddOns = function() return #names end
C_AddOns.GetAddOnName = function(i) return names[i] end
GetPhysicalScreenSize = function() return 2560, 1440 end
W.names = {player = "Thornwick"}
UnitName = function() return "Thornwick" end
C_Timer.After = function() end
W.layouts = {activeLayout = 1, layouts = {}}
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
tick(1)
for _, o in ipairs(allobjs) do if o.parent == UIParent then o.shown = false end end
ns.welcome(function() end)
local stage
for _, o in ipairs(allobjs) do
    if o.asks then stage = o end
end
UIParent.shown = true -- hidden while the window asks, and nothing would be drawn
for _ = 1, 200 do
    for _, o in ipairs(allobjs) do
        if visible(o) and o.scripts.OnUpdate then pcall(o.scripts.OnUpdate, o, 0.05) end
    end
end
stage.shown = true
stage:SetAlpha(1)
svg(os.getenv("SHOTS") .. "setup.svg", 1.5)
