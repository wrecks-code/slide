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
    for _, o in ipairs(allobjs) do
        if o.kind == "Button" and o.parent == drawer and visible(o) then seen[#seen + 1] = o end
    end
    for i, one in ipairs(seen) do
        if one ~= more and not (inside(one, drawer) and apart(one, Minimap)) then wrong[#wrong + 1] = i .. " not in the box" end
        for j = i + 1, #seen do if not apart(one, seen[j]) then wrong[#wrong + 1] = i .. " on " .. j end end
    end
    is(many .. ": none on another", table.concat(wrong, ", ", 1, math.min(#wrong, 5)), "")
    is(many .. ": all of them", #seen >= many + 3, true)
    W.over = nil run(5) is(many .. ": gone with the mouse", drawer.shown, false)
    is(many .. ": the dots go back into the line", more:GetFrameStrata() .. more.art.pts.CENTER[3], "LOW0")
end
-- The calendar is the first in the box, tracking the second. An invite stands on the map, with the other things that wait.
local function calendars(parent) local list = {} for _, o in ipairs(allobjs) do if o.kind == "Button" and visible(o) then W.calendar = nil local click = o.scripts.OnClick if click and o.parent == parent then click(o, "LeftButton") if W.calendar then list[#list + 1] = o end end end end return list end
local view = more.parent.parent
W.over = more run(30)
local calendar = calendars(drawer)[1]
is("the calendar is there", #calendars(drawer), 1)
is("right beside the dots, then tracking", rect(calendar) - rect(more) < 32 and rect(calendar) < rect(tracking) and rect(tracking) - rect(calendar) < 32 and visible(tracking), true)
is("nothing on the map without an invite", #calendars(view), 0)
local lines = {}
local tip, own = GameTooltip.AddLine, GameTooltip.SetText
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
GameTooltip.SetText = function(_, text) lines = {text} end
local date = os.date("%A, ") .. tonumber(os.date("%d")) .. os.date(" %B")
calendar.scripts.OnEnter(calendar) is("it says the day", table.concat(lines, "; "), "Calendar; " .. date)
W.invites = 2 send("CALENDAR_UPDATE_PENDING_INVITES") W.over = nil run(5)
local invite = calendars(view)[1]
is("an invite is on the map, without the mouse", invite ~= nil, true)
invite.scripts.OnEnter(invite) is("and who waits", table.concat(lines, "; "), "Calendar; " .. date .. "; 2 invites wait for you")
is("with a number", visible(invite.news) and tostring(invite.count.text), "2")
-- All at once: one below the other down the right side, the difficulty in the other corner.
local crafts, errors = W.crafts, ns.errorSign
W.mail, W.crafts = true, {{numPersonalOrders = 1, professionName = "Tailoring"}}
W.inst, W.hard = "raid", {17, "Looking For Raid", 25, 24} tick(1) send("UPDATE_PENDING_MAIL")
local column, wrong = {}, {}
for _, o in ipairs(allobjs) do if visible(o) and o.parent == view and (o.ask or o.difficulty) then column[#column + 1] = o end end
is("mail, invite, orders" .. (FOREVER and "" or " and the difficulty"), #column, FOREVER and 3 or 4)
for i, one in ipairs(column) do
    if not inside(one, Minimap) then wrong[#wrong + 1] = i .. " over the edge" end
    if one.ask and math.abs(rect(one) - rect(invite)) > 0.1 then wrong[#wrong + 1] = i .. " not below the others" end
    for j = i + 1, #column do if not apart(one, column[j]) then wrong[#wrong + 1] = i .. " on " .. j end end
end
is("one below the other", table.concat(wrong, ", "), "")
W.mail, W.crafts, W.inst = nil, crafts, nil tick(0.5) send("UPDATE_PENDING_MAIL")
local _, high = rect(invite)
is("no gap where the mail was", select(2, rect(Minimap)) + 160 - high < 26, true)
W.invites = nil tick(0.5) is("until you have looked", visible(invite), false)
GameTooltip.AddLine, GameTooltip.SetText = tip, own
local menu = W.menu W.menu = nil
for _, o in ipairs(allobjs) do if o.scripts.OnMouseUp and debug.getinfo(o.scripts.OnMouseUp).source:find("Minimap.lua") then o.scripts.OnMouseUp(o, "MiddleButton") end end
is("the menu of the tracking has its button to hang on", W.menu ~= nil and visible(tracking), true) W.menu = menu
print("drawer done")
