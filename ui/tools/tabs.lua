-- Many chat tabs: they share the room, and only long names get shorter.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "tabs " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL tabs " .. tostring(text)) end end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.setOn("chat", true) ns.startModules() tick(1)
for i = 4, 8 do CHAT(i) end
local dock = GENERAL_CHAT_DOCK
dock:SetSize(390, 26)
dock.scrollFrame = CreateFrame("Frame", nil, dock)
ChatFrame1.isStaticDocked, ChatFrame2.isStaticDocked = true, true
local names = {"General", "Combat Log", "Gud Like", "Inquisidor Tharolin", "Bo", "Wielki Szutek"}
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
local free = lay(4)
local wide, sum = lay(5)
is("all fit", sum <= 390 + 22, true)
is("short ones stay whole", wide[5] < 60 and wide[1] == free[1] and wide[2] == free[2], true)
is("long ones get shorter", wide[4] < free[4] and wide[4] > 84, true)
names[7], names[8] = "Another Long Name", "One More Of Them"
wide = lay(8)
local function up(i) return select(2, rect(_G["ChatFrame" .. i .. "Tab"])) end
is("too many: the rest stands in a row above", up(8) > up(1) and up(2) == up(1), true)
is("none beyond the edge", (function()
    local x, _, w = rect(dock)
    for i = 1, 8 do
        local left, _, long = rect(_G["ChatFrame" .. i .. "Tab"])
        if left < x - 11 or left + long > x + w + 11 then return false end
    end
    return true
end)(), true)
is("the game's list is not needed", dock.overflowButton.shown, false)
is("and back", (lay(4))[4], free[4])
