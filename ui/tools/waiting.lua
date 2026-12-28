-- The waiting room of a Solo Shuffle with everything at once: rounds, time, who is ready, what is missing, who heals. All of it in one
-- order, nothing close to anything else, no box inside a box. SHOTS=<folder>/ draws it.
SlideUISettings = {welcomed = true, modules = {}}
for _, m in ipairs(ns.modules()) do SlideUISettings.modules[m.key] = m.key == "match" or m.key == "sorting" or m.key == "fps" end
FrameSortApi = nil
W.inst, W.shuffle, W.specs, W.state = "arena", true, 3, Enum.PvPMatchState.StartUp
local function line(text)
    local f = CreateFrame("Frame", nil, UIParent)
    f.Text = ns.text(f, 12)
    f.Text:SetText(text)
    f.Text.shown = false
    return f
end
local said, team = line("2/6 Players Ready"), 3
GetNumGroupMembers = function() return team end
UIWidgetTopCenterContainerFrame.widgetFrames = {said, line("Round: 2/6")}
local SPECS = os.getenv("LONG") == "1" and {"Beast Mastery", "Marksmanship", "Assassination"} or {"Preservation", "Arms", "Unholy"}
UnitFrameUtil.GetArenaOpponentSpecDisplayInfo = function(i) return {specIcon = "spec" .. i, specName = SPECS[i]} end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")
SlideUIProfiles.shuffle = {true}

local bad = 0
local function is(what, got, want)
    if got ~= want then
        bad = bad + 1
        print("FAIL", "waiting room: " .. what, tostring(got) .. " ~= " .. tostring(want))
    end
end
local function send(file, ...)
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnEvent
        if call and debug.getinfo(call).source:find("/" .. file, 1, true) then pcall(call, o, ...) end
    end
end
local function start(left) send("Middle.lua", "START_TIMER", 0, left, 60) ns.updateMiddle() end
local function now(ready) said.Text:SetText(ready) ns.updateMiddle() end
send("Sorting.lua", "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
start(27)
tick(0.1)
local function find(want) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text == want and visible(o) then return o end end end
local function ready()
    local all = ""
    for _, o in ipairs(allobjs) do if o.draw and o.on ~= nil and visible(o) then all = all .. (o.on and "+" or ".") end end
    return all
end
local function edges(o) local _, y, _, h = rect(o) return y, y + h end
local function apart(above, below) return (edges(above)) - select(2, edges(below)) end

local round for _, o in ipairs(allobjs) do if o.state == "now" and o.number and visible(o) then round = o.line end end
local word, lever, title = find("Ready"), find("Pull the lever"), find("Select enemy healer")
local clock = find("0:27") or find("0:26")
is("everything is there", round and word and lever and title and clock and true, true)
local window = title.parent
is("two are ready, four are not", ready(), "++....")
is("the rounds stand by themselves", apart(round, clock) >= 40, true)
is("the window stands by itself", apart(lever, window) >= 40, true)
is("what belongs together is close, without touching", apart(clock, word) >= 4 and apart(clock, word) <= 20 and apart(word, lever) >= 4 and apart(word, lever) <= 20, true)
do -- in the middle, all of it
    local low, high = math.huge, -math.huge
    for _, o in ipairs(allobjs) do
        if (o == word or o.draw and o.on ~= nil) and visible(o) then
            local x, _, w = rect(o)
            low, high = math.min(low, x), math.max(high, x + w)
        end
    end
    is("ready is in the middle", math.abs((low + high) / 2 - 1707 / 2) <= 1, true)
end
local boxes = 0
for _, o in ipairs(allobjs) do
    local up = o.parent
    while up and up ~= window do up = up.parent end
    if up and o.kind ~= "tex" and o.kind ~= "text" and rawget(o, "fill") and rawget(o, "edge") and visible(o) then boxes = boxes + 1 end
end
is("no box inside the box", boxes, 0)
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. "waiting.svg", 1.5) else checkPicture("waiting") end

local pick for _, o in ipairs(allobjs) do if o.icon and o.icon.place and visible(o) and o.name.text == SPECS[2] then pick = o end end
local function lit(o) return o.name.c[1] end
local other for _, o in ipairs(allobjs) do if o.icon and o.icon.place and visible(o) and o ~= pick then other = o end end
local quiet = lit(other)
pick.scripts.OnEnter(pick) for _ = 1, 40 do pick.scripts.OnUpdate(pick, 0.05) end
is("the name is brighter than the others", lit(pick) > quiet, true)
is("and larger with the icon", pick.name.parent:GetScale() > 1.1 and other.name.parent:GetScale() == 1, true)
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. "waiting_mouse.svg", 1.5) end
pick.scripts.OnLeave(pick) for _ = 1, 40 do pick.scripts.OnUpdate(pick, 0.05) end
is("and like the others again", lit(pick) == quiet and pick.name.parent:GetScale(), 1)
local function mouse(what) pick.scripts[what](pick) for _ = 1, 40 do pick.scripts.OnUpdate(pick, 0.05) end return pick.icon:GetScale() end
is("it grows under the mouse", mouse("OnEnter") > 1, true)
is("gives way when pressed", mouse("OnMouseDown") < 1, true)
is("and is as before", mouse("OnMouseUp") > 1 and mouse("OnLeave"), 1)
W.specs = 2
send("Sorting.lua", "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
is("of two maybe nobody heals", find("No healer") ~= nil and apart(find(SPECS[1]), find("No healer")) >= 6, true)
checkPicture("waiting with two enemies")

start(8)
local big = find("8")
big.parent:SetScale(1.3)
is("the last seconds are clear of the rounds and of ready", apart(round, big) >= 10 and apart(big, word) >= 0, true)
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. "waiting_last.svg", 1.5) end

local function frame() -- as the game does it: first what fades, then the time
    tick(0.05)
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnUpdate
        if call and o.shown and debug.getinfo(call).source:find("/Theme.lua", 1, true) then pcall(call, o, 0.05) end
    end
    ns.updateMiddle()
end
-- The number for the last seconds: every frame until the gates open, and whether it touches anything that shows.
local function last(from)
    start(from)
    local spots, touched = {}, {}
    while from > 0.1 do
        frame()
        from = from - 0.05
        local number
        for _, o in ipairs(allobjs) do if o.kind == "text" and visible(o) and o.size == 40 and tonumber(o.text) then number = o end end
        local x, y, w, h = rect(number)
        spots[#spots + 1] = {left = from, x = x + w / 2, y = y + h / 2, high = h}
        for _, o in ipairs(allobjs) do
            if o ~= number and (o.kind == "text" and o.text or o.kind == "tex" and (o.file or o.solid)) and visible(o) and o:GetEffectiveAlpha() > 0.05 then
                local x1, y1, w1, h1 = rect(o)
                if w1 > 0 and h1 > 0 and w1 < 600 and x1 < x + w and x < x1 + w1 and y1 < y + h and y < y1 + h1 then
                    touched[#touched + 1] = ("%s at %.2f"):format(o.text or tostring(o.file), from)
                end
            end
        end
    end
    return spots, touched
end
local spots, touched = last(6.5)
is("\"Select enemy healer\" is open, so the number stays at the top", spots[#spots].y > 960 / 2 + 300 and visible(word), true)
is("and touches nothing there", table.concat(touched, ", "), "")
ns.healerWindow:Hide()
local keepDraw = ns.healerWindow.SetShown
ns.healerWindow.SetShown = function() end
spots, touched = last(6.5)
is("else it slides into the middle", ("%.0f %.0f"):format(spots[#spots].x - 1707 / 2, spots[#spots].y - 960 / 2), "0 72")
is("and touches nothing on its way", table.concat(touched, ", "), "")
do
    local moved, jump, high = 0, 0, 0
    for i = 2, #spots do
        local far = spots[i - 1].y - spots[i].y
        moved, jump, high = moved + (far > 0.01 and 1 or 0), math.max(jump, math.abs(far)), math.max(high, spots[i].high)
    end
    is("in half a second, without a jump", moved >= 8 and moved <= 12 and jump < 60, true)
    is("and is larger there", spots[#spots].high > 1.5 * spots[1].high, true)
end
do -- the gates open: the swords stand where the number was, and go by themselves
    local function swords()
        for _, o in ipairs(allobjs) do if o.colored and o.w == 40 and visible(o) then return o end end
    end
    local function numbers()
        for _, o in ipairs(allobjs) do if o.kind == "text" and o.size == 40 and visible(o) then return o.text end end
    end
    for _ = 1, 4 do frame() end
    local sign = swords()
    is("swords as the gates open", sign ~= nil and numbers() == nil, true)
    for _ = 1, 4 do frame() end
    local x, y, w, h = rect(sign)
    is("where the number was", ("%.0f %.0f"):format(x + w / 2 - 1707 / 2, y + h / 2 - 960 / 2), "0 72")
    if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. "waiting_go.svg", 1.5) end
    for _ = 1, 24 do frame() end
    is("and gone after a second", swords(), nil)
    start(6) frame() send("Middle.lua", "START_TIMER", 0, 0, 60) frame()
    is("a round that is called off has none", swords(), nil)
    start(0.4) frame() send("Middle.lua", "STOP_TIMER_OF_TYPE", 0) frame()
    is("the game may be a moment early", swords() ~= nil, true)
    for _ = 1, 30 do frame() end
    send("Middle.lua", "START_PLAYER_COUNTDOWN", "p", 0.2, 5) for _ = 1, 8 do frame() end
    is("a pull has none", swords(), nil)
end
if os.getenv("SHOTS") then start(3) frame() for _ = 1, 20 do frame() end svg(os.getenv("SHOTS") .. "waiting_middle.svg", 1.5) end
is("nothing else is left below it", visible(word) and word:GetEffectiveAlpha() > 0, false)
tick(1)
start(30)
for _ = 1, 10 do frame() end
is("the next round starts as before", find("Ready"):GetEffectiveAlpha(), 1)
ns.healerWindow.SetShown = keepDraw
W.cursor = {type = Enum.TooltipDataType.Object}
send("Middle.lua", "GLOBAL_MOUSE_DOWN")
now("3/6 Players Ready")
is("you pulled, so nothing asks you to", ready() == "+++..." and find("Pull the lever") == nil, true)
team = 2
ns.updateMiddle()
is("one line says what is missing", find("Your team: 2 of 3") ~= nil, true)
team = 3
now("6/6 Players Ready")
is("all ready, all ticks", ready() == "++++++" and find("Your team: 2 of 3") == nil, true)
now("1/4 Players Ready")
is("four in 2v2", ready(), "+...")
W.inst = nil
UIWidgetTopCenterContainerFrame.widgetFrames = {}
start(14.9)
is("a pull has only the time", find("0:15") ~= nil and ready() == "" and find("Ready") == nil, true)
print(bad == 0 and "ok waiting room" or "")
