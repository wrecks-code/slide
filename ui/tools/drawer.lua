-- The buttons addons hang on the minimap: they come out of the three dots below it, in a box, and never lie on the map, however many there are.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "drawer " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL drawer " .. tostring(text)) end end
C_AddOns.LoadAddOn = function() end
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "minimap" end
W.inst = nil
local function hang(from, to) for i = from, to do MAPBUTTON("LibDBIcon10_Addon" .. i, true) end end
hang(1, 2)
fire("PLAYER_LOGIN")
local events, more
for _, o in ipairs(allobjs) do
    if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("Minimap.lua") then events = o end
    if o.scripts.OnClick and o.count and o.art and debug.getinfo(o.scripts.OnClick).source:find("Minimap.lua") then more = o end
end
local function send(...) events.scripts.OnEvent(events, ...) end
send("PLAYER_ENTERING_WORLD") send("ADDON_LOADED", "x")
Minimap.IsMouseOver = function() return W.over ~= nil end
local drawer = LibDBIcon10_Addon1.parent
local function run(times) for _ = 1, times do tick(0.1) if drawer.shown then drawer.scripts.OnUpdate(drawer, 0.05) end end end
local tracking = MinimapCluster.Tracking
local function inside(one, all)
    local x, y, w, h = rect(one)
    local x2, y2, w2, h2 = rect(all)
    return x >= x2 - 0.01 and y >= y2 - 0.01 and x + w <= x2 + w2 + 0.01 and y + h <= y2 + h2 + 0.01
end
local function apart(a, b)
    local x, y, w, h = rect(a)
    local x2, y2, w2, h2 = rect(b)
    return x + w <= x2 + 0.01 or x2 + w2 <= x + 0.01 or y + h <= y2 + 0.01 or y2 + h2 <= y + 0.01
end
is("nothing by itself", drawer.shown, false)
for _, many in ipairs({2, 3, 8, 21, 30, 38, 60}) do
    for i = 1, many do
        if not _G["LibDBIcon10_Addon" .. i] then hang(i, i) end
    end
    send("ADDON_LOADED", "x")
    W.over = more run(30)
    is(many .. ": there", visible(LibDBIcon10_Addon1) and LibDBIcon10_Addon1.alpha, 1)
    local x, y, w, h = rect(drawer)
    local mapX, mapY, mapW = rect(Minimap)
    is(many .. ": right below the map, as wide as its edge", math.abs(y + h - mapY + 1) < 0.1 and math.abs(x - mapX + 2) < 0.1 and math.abs(w - mapW - 4) < 0.1, true)
    is(many .. ": above the quests", drawer:GetFrameStrata() .. more:GetFrameStrata(), "HIGHHIGH")
    local seen, wrong = {more, tracking}, {}
    for _, o in ipairs(allobjs) do if o.kind == "Button" and o.parent == more.parent and o ~= more and o ~= tracking and visible(o) then seen[#seen + 1] = o end end
    for _, o in ipairs(allobjs) do
        if o.kind == "Button" and o.parent == drawer and visible(o) then seen[#seen + 1] = o end
    end
    for i, one in ipairs(seen) do
        if one ~= tracking and one.parent ~= more.parent and not (inside(one, drawer) and apart(one, Minimap)) then wrong[#wrong + 1] = i .. " not in the box" end
        for j = i + 1, #seen do if not apart(one, seen[j]) then wrong[#wrong + 1] = i .. " on " .. j end end
    end
    is(many .. ": none on another", table.concat(wrong, ", ", 1, math.min(#wrong, 5)), "")
    is(many .. ": all of them", #seen >= many + 3, true)
    W.over = nil run(5) is(many .. ": gone with the mouse", drawer.shown, false)
    is(many .. ": the dots go back into the line", more:GetFrameStrata() .. more.art.pts.CENTER[3], "LOW0")
end
-- The calendar has the corner, below the difficulty and beside day and night.
local function calendars() local list = {} for _, o in ipairs(allobjs) do if o.kind == "Button" and visible(o) then W.calendar = nil local click = o.scripts.OnClick if click and o.parent == more.parent and o ~= more then click(o, "LeftButton") if W.calendar then list[#list + 1] = o end end end end return list end
local function around() local list = {} for _, o in ipairs(allobjs) do if (o.difficulty or o.light ~= nil) and visible(o) then list[#list + 1] = o end end return list end
W.over = more run(30)
local calendar = calendars()[1]
is("the calendar is there", #calendars(), 1)
is("in the top left corner", rect(calendar) - rect(Minimap) < 36 and select(2, rect(Minimap)) + 160 - select(2, rect(calendar)) < 32, true)
local lines = {}
local tip, own = GameTooltip.AddLine, GameTooltip.SetText
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
GameTooltip.SetText = function(_, text) lines = {text} end
local date = os.date("%A, ") .. tonumber(os.date("%d")) .. os.date(" %B")
calendar.scripts.OnEnter(calendar) is("it says the day", table.concat(lines, "; "), "Calendar; " .. date)
is("no number on it", visible(calendar.news), false)
W.invites = 2 send("CALENDAR_UPDATE_PENDING_INVITES")
calendar.scripts.OnEnter(calendar) is("and who waits", table.concat(lines, "; "), "Calendar; " .. date .. "; 2 invites wait for you")
is("with a number", visible(calendar.news) and tostring(calendar.count.text), "2")
is("and stays without the mouse", calendar.ignore, true)
W.invites = nil send("CALENDAR_UPDATE_PENDING_INVITES") is("until you have looked", calendar.ignore, false)
GameTooltip.AddLine, GameTooltip.SetText = tip, own
W.inst, W.hard = "raid", {17, "Looking For Raid", 25, 24} tick(0.5) W.over = nil run(5) W.over = more run(30)
is("in a raid the difficulty is above it", #around(), 1)
local wrong = {}
for _, one in ipairs(around()) do if not apart(one, calendar) then wrong[#wrong + 1] = "corner" end end
for _, o in ipairs(allobjs) do if o.kind == "Button" and o.parent == drawer and visible(o) and not (apart(o, calendar) and inside(o, drawer)) then wrong[#wrong + 1] = o.gname or "?" end end
is("and nothing lies on another", table.concat(wrong, ", ", 1, math.min(#wrong, 5)), "")
print("drawer done")
