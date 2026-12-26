-- Reload in a fight: the lockdown is back right after the login, nothing may touch what is protected then.
geterrorhandler = function() return function(t) print("ERR", (tostring(t):gsub("\n.*",""))) end end
Clamp = Clamp or function(v,a,b) return math.min(math.max(v,a),b) end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID=function() return 1 end,GetAllWidgetsBySetID=function() return {} end}
UIWidgetTopCenterContainerFrame.widgetFrames = {}
MultiBarLeft = MultiBarLeft or CreateFrame("Frame",nil,UIParent)
BARPARTS() GAMEWINDOW()
SlideUISettings = {modules = {}}
for _, m in ipairs(ns.modules()) do SlideUISettings.modules[m.key] = m.key ~= "map" end
W.inst, W.state = os.getenv("PLACE"), 3
xpcall(fire, geterrorhandler(), "PLAYER_LOGIN") W.combat = true print("-- login done")
xpcall(fire, geterrorhandler(), "PLAYER_ENTERING_WORLD") print("-- world done")
xpcall(tick, geterrorhandler(), 1) print("-- tick done")
