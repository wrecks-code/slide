-- Draws the window of the first login for docs/setup.webp, with made-up names. tools/docs.sh runs it.
C_AddOns.GetAddOnEnableState = function() return 2 end
local names = {"Bagnon", "Bartender4", "BetterBlizzFrames", "BetterBlizzPlates", "Details", "sArena_Reloaded", "SlideUI"}
C_AddOns.GetNumAddOns = function() return #names end
C_AddOns.GetAddOnName = function(i) return names[i] end
GetPhysicalScreenSize = function() return 2560, 1440 end
W.names = {player = "Thornwick"}
UnitName = function() return "Thornwick" end
C_Timer.After = function() end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")
tick(1)
ns.welcome(function() end)
for _, o in ipairs(allobjs) do
    if o ~= SlideUIStage and (o.parent == UIParent or o.parent == SlideUIStage and o.strata == "TOOLTIP") then o.shown = false end
end
UIParent.shown = true
for _ = 1, 200 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
SlideUIStage:SetAlpha(1)
svg(os.getenv("SHOTS") .. "welcome.svg", 1.5)
local x, y, w, h = rect(SlideUIStage)
print(("%.2f %.2f %.2f %.2f"):format(x * 1.5, (960 - y - h) * 1.5, w * 1.5, h * 1.5))
