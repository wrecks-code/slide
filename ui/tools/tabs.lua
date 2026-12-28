-- Many chat tabs: they move together, then people have their first name only, then there is another row. No name is cut off.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "tabs " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL tabs " .. tostring(text)) end end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.setOn("chat", true) ns.startModules() tick(1)
for i = 4, 8 do CHAT(i) end
local dock = GENERAL_CHAT_DOCK
dock:SetSize(405, 26) -- by the game wider than the text, whose room it is
ChatFrame1:SetSize(390, 150)
for i = 3, 8 do _G["ChatFrame" .. i].isTemporary = true end
dock.scrollFrame = CreateFrame("Frame", nil, dock)
ChatFrame1.isStaticDocked, ChatFrame2.isStaticDocked = true, true
local names = {"General", "Combat Log", "Gud Like", "Inquisidor Thar", "Bo", "Wielki Szutek"}
local function lay(count)
    dock.DOCKED_CHAT_FRAMES = {}
    local last, sum, wide = nil, 0, {}
    for i = 1, count do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        dock.DOCKED_CHAT_FRAMES[i], tab.Text.text = _G["ChatFrame" .. i], names[i]
        tab:ClearAllPoints()
        tab:SetPoint(last and "LEFT" or "BOTTOMLEFT", last or dock, last and "RIGHT" or "BOTTOMLEFT", last and 1 or 0, 0)
        tab.GetBottom, last = function(self) local _, y = rect(self) return y end, tab
    end
    FCF_OpenTemporaryWindow()
    for i = 1, count do
        wide[i] = _G["ChatFrame" .. i .. "Tab"].w
        sum = sum + wide[i]
    end
    return wide, sum
end
local function shown(i)
    tick(1)
    for _, o in ipairs(allobjs) do
        local head = o.kind == "text" and o.h == 14 and o.parent.parent
        if head and head.pts.TOPLEFT and head.pts.TOPLEFT[1] == _G["ChatFrame" .. i .. "Tab"] then
            return o.text
        end
    end
end
local free, sum = lay(4)
is("a few have all the room", shown(4) .. " " .. free[1], "Inquisidor Thar " .. free[1])
local wide
wide, sum = lay(5)
is("more of them move together", table.concat(wide, " ") .. " " .. shown(4), "63 89 67 107 31 Inquisidor Thar")
names[4], names[6] = "Hakke Atshi", "Dredge-Everlook"
wide, sum = lay(6)
is("even more: first names", shown(4) .. " " .. shown(6) .. " " .. shown(2) .. " " .. shown(1), "Hakke Dredge Log General")
is("in one row", sum <= 390 + 14, true)
names[4] = "|Kq1|k"
lay(6)
is("a hidden name stays whole", shown(4), "|Kq1|k")
names[4], names[7], names[8] = "Inquisidorinquisidor Tharolin", "Anotherlongname One", "Onemoreofthemall Two"
wide = lay(8)
local function up(i) return select(2, rect(_G["ChatFrame" .. i .. "Tab"])) end
is("too many: the rest stands in a row above", up(8) > up(1) and up(2) == up(1), true)
is("with whole names", shown(7) .. ", " .. shown(2), "Anotherlongname One, Combat Log")
is("none beyond the edge of the text", (function()
    local x, _, w = rect(ChatFrame1)
    for i = 1, 8 do
        local left, _, long = rect(_G["ChatFrame" .. i .. "Tab"])
        if left < x - 11 or left + long > x + w + 11 then return false end
    end
    return true
end)(), true)
is("the game's list is not needed", dock.overflowButton.shown, false)
names[4] = "Inquisidor Thar"
is("and back", (lay(4))[4], free[4])
-- The one in front lies on the blue stroke: all of its name, and not that of the next one.
lay(3)
local function strokes()
    local out = {}
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and type(o.file) == "string" and o.file:find("stroke") and visible(o) then out[#out + 1] = o end
    end
    return out
end
local function drive() -- one second
    for _, o in ipairs(allobjs) do
        for _ = 1, 20 do
            if o.scripts.OnUpdate and debug.getinfo(o.scripts.OnUpdate).source:find("Chat.lua") then o.scripts.OnUpdate(o, 0.05) end
        end
    end
end
local function name(i)
    for _, o in ipairs(allobjs) do
        local head = o.kind == "text" and o.h == 14 and o.parent.parent
        if head and head.pts.TOPLEFT and head.pts.TOPLEFT[1] == _G["ChatFrame" .. i .. "Tab"] then return o end
    end
end
local function onlyOn(i)
    tick(1) drive()
    local all = strokes()
    if #all ~= 1 then return #all .. " strokes" end
    local x, _, w = rect(all[1])
    for other = 1, 3 do
        local left, _, long = rect(name(other))
        if other == i and (x > left or x + w < left + long) then return "too short" end
        if other ~= i and x < left + long and x + w > left then return "on the name of " .. other end
    end
    return "good"
end
is("the stroke is on the first", onlyOn(1), "good")
