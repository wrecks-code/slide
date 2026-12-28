-- Draws the window of the first login, by the simulator of the addon.
C_AddOns.GetAddOnEnableState = function() return 2 end
local names = {"Bagnon", "Bartender4", "BetterBlizzFrames", "BetterBlizzPlates", "Details", "sArena_Reloaded", "SlideUI"}
C_AddOns.GetNumAddOns = function() return #names end
C_AddOns.GetAddOnName = function(i) return names[i] end
GetPhysicalScreenSize = function() return 2560, 1440 end
W.names = {player = "Thornwick"}
UnitName = function() return "Thornwick" end
C_Timer.After = function() end
-- Real pictures on the bars and beside the names, from tools/spells.
W.pictures = true
local ids = {} for id in ("19434 257044 185358 56641 53351 212431 257620 260243 288613 186265 781 147362 187650 213691 19801 34477 264735 109304 5116 109248 186257 34026 466930 392060 1543 53480 136 982 217200 19574 3355 195645 19577 24394 120679"):gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
C_ActionBar.HasAction = function(i) return true end C_ActionBar.GetActionTexture = function(i) return ids[(i * 11) % #ids + 1] end
C_SpecializationInfo.GetSpecializationInfo = function() return 253, "", "", 19574, "DAMAGER" end
local SPECS = {[253] = 19574, [264] = 61295, [71] = 12294, [257] = 47788, [70] = 184575, [102] = 8921}
GetSpecializationInfoByID = function(i) return i, "", "", SPECS[i], "DAMAGER" end
local C = {HUNTER={.67,.83,.45},SHAMAN={0,.44,.87},WARRIOR={.78,.61,.43},PRIEST={1,1,1},PALADIN={.96,.55,.73},DRUID={1,.49,.04},WARLOCK={.53,.53,.93},MAGE={.25,.78,.92}}
C_ClassColor.GetClassColor = function(c) local r = C[c] or {.6,.6,.6} return {r=r[1],g=r[2],b=r[3],GetRGB=function() return r[1],r[2],r[3] end,WrapTextInColorCode=function(_,t) return t end} end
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
local x, y, wide, high = rect(stage)
print(("WINDOW %.1f %.1f %.1f %.1f"):format(x * 1.5, 1440 - (y + high) * 1.5, wide * 1.5, high * 1.5))
svg(os.getenv("SHOTS") .. "setup.svg", 1.5)
