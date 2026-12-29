-- Many chat tabs: they move together, then people have their first name only, then the rest waits behind three dots. No name is cut off.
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
local names = {"General", "Combat Log", "Gud Like", "Inquisidor Thar", "Thessa Bo", "Wielki Szutek"}
local function lay(count)
    dock.DOCKED_CHAT_FRAMES = {}
    local last, sum, wide = nil, 0, {}
    for i = 1, count do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        dock.DOCKED_CHAT_FRAMES[i], tab.Text.text = _G["ChatFrame" .. i], names[i]
        _G["ChatFrame" .. i].isDocked = true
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
is("more of them move together", table.concat(wide, " ") .. " " .. shown(4), "63 37 67 107 78 Inquisidor Thar")
names[4], names[6] = "Hakke Atshi", "Dredge-Everlook"
wide, sum = lay(6)
is("even more: first names", shown(4) .. " " .. shown(6) .. " " .. shown(2) .. " " .. shown(1), "Hakke Dredge Log General")
is("in one row", sum <= 390 + 14, true)
names[4] = "|Kq1|k"
lay(6)
is("a hidden name stays whole", shown(4), "|Kq1|k")
names[4], names[7], names[8] = "Inquisidorinquisidor Tharolin", "Anotherlongname One", "Onemoreofthemall Two"
wide = lay(8)
local function drive() -- one second
    for _, o in ipairs(allobjs) do
        for _ = 1, 20 do
            if o.scripts.OnUpdate and debug.getinfo(o.scripts.OnUpdate).source:find("Chat.lua") then o.scripts.OnUpdate(o, 0.05) end
        end
    end
end
local more, box
for _, o in ipairs(allobjs) do if o.box and o.call and o.kind == "Button" then more, box = o, o.box end end
local function where() -- what stands in the bar and what in the box, from the bottom up
    local bar, rest = {}, {}
    for i = 1, 8 do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        table.insert(tab.parent == box and rest or bar, {i, (select(2, rect(tab)))})
    end
    table.sort(rest, function(a, b) return a[2] < b[2] end)
    local function say(list) for k, one in ipairs(list) do list[k] = one[1] end return table.concat(list, " ") end
    return say(bar), say(rest)
end
is("too many: dots, and the rest in the box", more.shown and box ~= nil, true)
local bar, rest = where()
is("General is always in the bar, the combat log goes first", bar:sub(1, 1) .. rest:sub(-1), "12")
is("one row, whatever happens", (function() for i in bar:gmatch("%d") do if math.abs(select(2, rect(_G["ChatFrame" .. i .. "Tab"])) - select(2, rect(ChatFrame1Tab))) > 0.1 then return false end end return true end)(), true)
is("whole names in the box, first names in the bar", shown(2) .. ", " .. shown(tonumber(rest:sub(1, 1))):gsub("^%S+[ -]%S+$", "whole") .. ", " .. shown(tonumber(bar:sub(-1))):gsub("^%S+$", "first"), "Log, whole, first")
is("nothing beyond the edge of the text", (function()
    local x, _, w = rect(ChatFrame1)
    local left, _, long = rect(more)
    if left + long > x + w + 11 then return "the dots" end
    for i in bar:gmatch("%d") do
        left, _, long = rect(_G["ChatFrame" .. i .. "Tab"])
        if left < x - 11 or left + long > x + w + 11 then return i end
        if left + long > rect(more) + 0.1 then return i .. " on the dots" end
    end
    return true
end)(), true)
-- Somebody in the box writes: into the bar, and whoever was quiet longest goes.
local quiet = tonumber(rest:sub(1, 1))
is("the box is closed by itself", box.shown, false)
local over
more.IsMouseOver, box.IsMouseOver = function() return over == more end, function() return over == box end
over = more tick(0.3) is("it opens under the mouse", box.shown, true)
is("above the dots, off the text", select(2, rect(box)) >= select(2, rect(more)) + 28, true)
over = box tick(1) is("stays while the mouse is in it", box.shown, true)
over = nil for _ = 1, 4 do tick(0.1) end is("and goes with it", box.shown, false)
tick(1) FCF_StartAlertFlash(_G["ChatFrame" .. quiet]) tick(1)
bar, rest = where()
is("who writes comes into the bar", bar:find(quiet) ~= nil and rest:find(quiet) == nil, true)
for i = 3, 8 do FCF_StartAlertFlash(_G["ChatFrame" .. i]) end tick(1)
bar, rest = where()
drive()
is("what is unread in the box lights up the dots", visible(more.call), true)
local function lit(i) -- the gold stroke behind a tab
    for _, o in ipairs(allobjs) do
        if o.say and o.pull and o.parent ~= more and o.parent.parent.pts and o.parent.parent.pts.TOPLEFT and o.parent.parent.pts.TOPLEFT[1] == _G["ChatFrame" .. i .. "Tab"] then return o end
    end
end
local first = tonumber(bar:sub(-1))
is("and the tab of who wrote", lit(first) ~= nil and visible(lit(first)), true)
is("not the open one", visible(lit(1)), false)
is("no wider than the name and its air", select(3, rect(lit(first))) <= _G["ChatFrame" .. first .. "Tab"].w + 1, true)
local wide = _G["ChatFrame" .. first .. "Tab"].w
for i = 3, 8 do FCF_StopAlertFlash(_G["ChatFrame" .. i]) end tick(1) drive()
is("until you have looked", more.call.shown, false) is("the tab as well", lit(first).shown, false)
is("news take no room", _G["ChatFrame" .. first .. "Tab"].w, wide)
is("the game's list is not needed", dock.overflowButton.shown, false)
names[4] = "Inquisidor Thar"
is("and back", (lay(4))[4], free[4]) is("no dots then", more.shown, false)
-- The one in front lies on the blue stroke: all of its name, and not that of the next one.
lay(3)
local function strokes()
    local out = {}
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and type(o.file) == "string" and o.file:find("stroke") and visible(o) then out[#out + 1] = o end
    end
    return out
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
is("the combat log is only called Log", (function() lay(2) return shown(2) end)(), "Log")

-- Another tab: the sheet behind the text stays, what stood there can be read at once.
do
    local mouse = ChatFrame1.IsMouseOver
    local over = true
    for i = 1, 8 do _G["ChatFrame" .. i].IsMouseOver = function() return over end end
    lay(3)
    local clock
    for _, o in ipairs(allobjs) do
        local f = o.scripts.OnUpdate
        for i = 1, f and debug.getinfo(f).source:find("Chat.lua") and 12 or 0 do
            if debug.getupvalue(f, i) == "rested" then clock = o end
        end
    end
    local function sheet(i) -- how much of it is seen
        for _, o in ipairs(allobjs) do
            local at = o.parent == _G["ChatFrame" .. i] and o.kind ~= "tex" and o.pts and o.pts.BOTTOMRIGHT
            for _, value in ipairs(at and {at[1], at[2], at[3], at[4], at[5]} or {}) do
                if value == -6 then return o.alpha end
            end
        end
    end
    local function front(i)
        for other = 1, 3 do _G["ChatFrame" .. other]:SetShown(other == i) end
        FCF_SelectDockFrame(_G["ChatFrame" .. i])
    end
    front(1)
    for _ = 1, 20 do clock.scripts.OnUpdate(clock, 0.05) end
    local whole = sheet(1)
    is("the sheet is there under the mouse", whole and whole > 0.5, true)
    front(3)
    is("another tab: it stays", sheet(3), whole)
    is("the one before has none", sheet(1), 0)
    front(2)
    is("to the log as well", sheet(2), whole)
    front(1)
    is("and back", sheet(1), whole)
    over = false
    for _ = 1, 200 do clock.scripts.OnUpdate(clock, 0.05) tick(0.05) end
    is("without the mouse it goes", sheet(1), 0)
    front(3)
    is("and another tab doesn't bring it", sheet(3), 0)
    over = true
    clock.scripts.OnUpdate(clock, 0.11)
    local steps, last = 0, sheet(3) -- the largest of them
    for _ = 1, 40 do
        clock.scripts.OnUpdate(clock, 0.01)
        steps, last = math.max(steps, sheet(3) - last), sheet(3)
    end
    is("it comes smoothly, with every picture", last > 0.8 and steps > 0 and steps < 0.05, true)
    for i = 1, 8 do _G["ChatFrame" .. i].IsMouseOver = mouse end
end

-- "Has come online" hangs on the friends button for the game, which is at the right end of the row with us.
do
    local toast, voice, other = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
    for _, one in ipairs({toast, voice, other}) do one:SetSize(250, 50) end
    ChatAlertFrame.alertFrameSubSystems = {{anchorFrame = QuickJoinToastButton}, {anchorFrame = toast}, {anchorFrame = voice}, {alertFramePool = {}}}
    toast:SetPoint("BOTTOMLEFT", QuickJoinToastButton, "TOPLEFT") voice:SetPoint("BOTTOMLEFT", toast, "TOPLEFT")
    ChatAlertFrame:UpdateAnchors()
    local x, y = rect(toast)
    local left, _, _, high = rect(ChatFrame1)
    is("a friend comes online: above the first tab", ("%.0f"):format(x - left), "0")
    local row, tall = select(2, rect(ChatFrame1Tab)), select(4, rect(ChatFrame1Tab))
    is("and not on it", y >= row + tall, true)
    is("the next popup stands on that one", voice.pts.BOTTOMLEFT[1], toast)
end
