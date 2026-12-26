-- One module alone (ONLY=key, "none" for nothing at all): login, town, arena and fight, then every switch and slider on its page
-- once to the other side and back. What a module needs from another one shows here.
local failed = {}
geterrorhandler = function()
    return function(text)
        text = tostring(text):gsub("\n.*", "")
        if not failed[text] then
            failed[text] = true
            print("FAIL alone " .. os.getenv("ONLY") .. ": " .. text)
        end
    end
end
-- What tests.lua builds bit by bit.
Clamp = Clamp or function(value, low, high) return math.min(math.max(value, low), high) end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return {} end}
UIWidgetTopCenterContainerFrame.widgetFrames = {}
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
StatusTrackingBarInfo = StatusTrackingBarInfo or {BarsEnum = {Reputation = 1, Experience = 4}}
BARPARTS()
GAMEWINDOW()
local function run(call, ...)
    xpcall(call, geterrorhandler(), ...)
end
SlideUISettings = {modules = {}}
for _, module in ipairs(ns.modules()) do
    SlideUISettings.modules[module.key] = module.key == os.getenv("ONLY")
end
run(fire, "PLAYER_LOGIN")
run(fire, "PLAYER_ENTERING_WORLD")
local function play()
    for _ = 1, 3 do
        run(tick, 1)
        for i = 1, #allobjs do
            local frame = allobjs[i]
            local call = frame.shown and frame.scripts.OnUpdate
            if call and debug.getinfo(call).source:find("SlideUI") then
                run(call, frame, 0.1)
            end
        end
    end
end
for _, place in ipairs({{nil, false, 0}, {"arena", false, 2}, {"arena", true, 3}, {"pvp", true, 3}, {nil, false, 0}}) do
    W.inst, W.combat, W.state = place[1], place[2], place[3]
    run(ns.updateArena)
    run(fire, "PLAYER_ENTERING_WORLD")
    play()
end
run(ns.setPreview, true)
play()
run(ns.setPreview, false)
run(ns.setUnlocked, true)
play()
run(ns.setUnlocked, false)
for key, value in pairs(ns.DEFAULTS) do
    local other
    if type(value) == "boolean" then
        other = not value
    elseif type(value) == "number" then
        local range = ns.ranges[key]
        other = range and range[2] or value
    end
    if other ~= nil then
        ns.db[key] = other
        run(ns.apply)
        ns.db[key] = value
    end
end
run(ns.apply)
play()
if os.getenv("ONLY") == "everyday" then
    W.over = MicroMenuContainer
    play()
    if MicroMenuContainer.alpha == 0 then
        geterrorhandler()("the menu doesn't come with the mouse")
    end
    W.over = nil
end
