-- The game's damage meter in its corner above the bags: with any number of rows the last one keeps the same distance to them.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "meter " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL meter " .. tostring(text)) end end
local BAR, SPACE, HIGH = 22, 5, 190
EditModeManagerFrame = EditModeManagerFrame or CreateFrame("Frame", nil, UIParent)
EditModeManagerFrame:Hide()
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "meter" end
METER()
local window = DamageMeterSessionWindow1
DamageMeter = CreateFrame("Frame", nil, UIParent)
function DamageMeter:GetBarHeight() return BAR end
function DamageMeter:GetBarSpacing() return SPACE end
function DamageMeter:SetSessionWindowSessionID(one, kind, id) one:SetSession(kind, id) end
local layout = {point = "BOTTOMRIGHT", relativeTo = "UIParent", relativePoint = "BOTTOMRIGHT", offsetX = -19, offsetY = 42.8}
local function apply() -- as the game does when it loads a layout
    DamageMeter.systemInfo = {anchorInfo = layout}
    DamageMeter:ClearAllPoints()
    DamageMeter:SetPoint(layout.point, UIParent, layout.relativePoint, layout.offsetX, layout.offsetY)
end
apply()
DamageMeter:SetSize(295, HIGH)
window:ClearAllPoints() window.w, window.h = nil, nil
window:SetPoint("TOPLEFT", DamageMeter) window:SetPoint("BOTTOMRIGHT", DamageMeter)
window:Show()
local list = window.MinimizeContainer
list:Show() list.LocalPlayerEntry:Hide()
local rows = {}
for _, old in ipairs({list.ScrollBox.ScrollTarget:GetChildren()}) do old:Hide() end
local function fill(count) -- the game keeps rows it no longer needs, unseen
    for i = 1, math.max(count, #rows) do
        local row = rows[i]
        if not row then
            row = CreateFrame("Frame", nil, list.ScrollBox.ScrollTarget)
            row:SetSize(280, BAR)
            row:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -26 - (i - 1) * (BAR + SPACE))
            rows[i] = row
        end
        row:SetShown(i <= count)
    end
end
local bag = MainMenuBarBackpackButton
bag:ClearAllPoints() bag:SetSize(40, 40) bag:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -19, 4) bag:Show()
local up = bag.parent
while up and up ~= UIParent do up:Show() up = up.parent end
function window:ShowLocalPlayerEntry() local mine = list.LocalPlayerEntry mine:ClearAllPoints() mine:SetPoint("BOTTOMLEFT", list.ScrollBox, 0, -4) mine:Show() end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")
do
    local box, mine = list.ScrollBox, list.LocalPlayerEntry
    box.pts, box.w, box.h = {}, nil, nil
    box:SetSize(280, 6 * BAR + 5 * SPACE + 1) box:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -26)
    mine.pts = {} mine:SetSize(280, BAR)
    window:ShowLocalPlayerEntry(false)
    local _, y = rect(mine) local _, low, _, high = rect(box)
    is("your own row lies exactly on the sixth", y, low + high - 5 * (BAR + SPACE) - BAR)
    mine:Hide()
end
local function settle()
    for _ = 1, 6 do
        tick(0.2)
        for _, one in ipairs(allobjs) do
            local step = one.shown and one.scripts.OnUpdate
            if step and not one.parent and debug.getinfo(step).source:find("Windows.lua") then
                for _ = 1, 40 do if one.shown then step(one, 0.02) end end
            end
        end
    end
end
local function gap() -- from the last row to the bags
    local lowest = 1e9
    for _, row in ipairs(rows) do if row.shown then lowest = math.min(lowest, (select(2, rect(row)))) end end
    return math.floor(lowest - select(2, rect(bag)) - select(4, rect(bag)) + 0.5)
end
local high = {}
for _, count in ipairs({6, 5, 3, 1, 6}) do
    fill(count) settle()
    is(count .. " rows: the same distance to the bags", gap(), 12)
    high[count] = select(2, rect(rows[1]))
    local inset = window.inset and window.inset[4] or 0
    is(count .. " rows: the mouse reaches the bags", select(2, rect(window)) + inset >= 44, true)
end
is("five are lower than six, by one row", math.floor(high[6] - high[5] + 0.5), BAR + SPACE)
is("its size is never touched", DamageMeter.w .. " " .. DamageMeter.h, "295 " .. HIGH)
fill(3) W.over = window settle()
is("nothing moves under the mouse", select(2, rect(rows[1])), high[6])
W.over = nil settle()
is("afterwards it does", gap(), 12)
apply() settle()
is("the game applied the layout again", gap(), 12)
EditModeManagerFrame:Show() settle()
is("edit mode shows the place of the layout", select(2, rect(DamageMeter)), 42.8)
layout.offsetY = 47 apply() settle()
is("and what you do there stays", select(2, rect(DamageMeter)), 47)
layout.offsetY = 42.8 apply() EditModeManagerFrame:Hide() settle()
is("then it goes on", gap(), 12)
bag:Hide() settle()
is("no bags: down to where the bars end", math.floor(select(2, rect(rows[3])) + 0.5), 50)
bag:Show()
layout = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = 300, offsetY = -200} apply()
local before = select(2, rect(DamageMeter)) settle()
is("a place of your own stays", select(2, rect(DamageMeter)), before)
print("meter done")
-- The title says the word, not its first letter.
local dropdown = window.SessionDropdown
window:SetSession(0) is("Overall", dropdown.SessionName.text, "Overall")
is("wide enough for it", dropdown.w >= dropdown.SessionName:GetUnboundedStringWidth(), true)
window:SetSession(1) is("Current", dropdown.SessionName.text, "Current")
window:SetSession(nil, 7) is("a single fight has its number", dropdown.SessionName.text, "7")
-- Alone after a group: anew with the first fight, not before, and only once.
local function sources(...) local list = {} for i, me in ipairs({...}) do list[i] = {isLocalPlayer = me, totalAmount = 1} end W.meter = {[0] = list} end
local group = IsInGroup
local together = false
IsInGroup = function() return together end
local function starts(call) for i = 1, 5 do if debug.getupvalue(call, i) == "COUNTED" then return true end end end
local function fight() for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and starts(call) then call(o, "PLAYER_REGEN_DISABLED") end end return W.meterReset or 0 end
sources(true, false, false) together = true
is("in the group it goes on", fight(), 0)
together = false tick(1) is("the group's numbers stay after it", W.meterReset, nil)
is("until the first fight alone", fight(), 1)
sources(true, false) is("somebody passing by changes nothing", fight(), 1)
together = true fight() together = false sources(true)
is("nothing to clear, nothing cleared", fight(), 1)
ns.db.meterAlone = false together = true fight() together = false sources(true, false)
is("switched off", fight(), 1)
ns.db.meterAlone, IsInGroup = true, group
-- The fight you had chosen is gone: on to the newest. One that is still there stays.
W.fights = {{sessionID = 6}, {sessionID = 7}} window:SetSession(nil, 7) tick(0.3)
is("a chosen fight stays", window:GetSessionID(), 7)
W.fights, W.combat = {{sessionID = 1}}, true tick(0.3)
is("never in the middle of a fight", window:GetSessionID(), 7)
W.combat = nil tick(0.3)
is("deleted: the newest one", dropdown.SessionName.text, "Current")
-- Nothing counted at all: no title either. One old segment is enough to keep it, it has to be reachable.
local function shown() for _ = 1, 30 do tick(0.1) for _, one in ipairs(allobjs) do local step = one.shown and one.scripts.OnUpdate if step and debug.getinfo(step).source:find("Bars.lua") then step(one, 0.1) end end end return DamageMeter:GetAlpha() > 0 end
W.meter, W.fights = nil, {{sessionID = 3}}
is("one saved fight: the title stays", shown(), true)
W.fights = {}
is("nothing saved: it goes", shown(), false)
W.over = window is("with the mouse it is there", shown(), true)
W.over = nil is("and goes again", shown(), false)
EditModeManagerFrame:Show() is("edit mode shows it", shown(), true) EditModeManagerFrame:Hide()
W.combat = true is("a fight begins: it is there", shown(), true) W.combat = nil
-- Further windows: the setup takes them above the chat, one on the other, and only the setup.
local two, three = CreateFrame("Frame", "DamageMeterSessionWindow2", DamageMeter), CreateFrame("Frame", "DamageMeterSessionWindow3", DamageMeter)
function two:GetSessionID() end function three:GetSessionID() end
for i, one in ipairs({two, three}) do
    one:SetSize(295, 150) one:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40 * i, -300) one:Show()
    one.SetUserPlaced = function(self, on) self.kept = on end
end
local function at(one) local x, y = rect(one) return ("%.0f %.0f"):format(x, y) end
local before = at(two)
ns.seatOtherMeters() is("a second window stays where you put it", at(two) == before and two.kept, nil)
SlideUIProfiles.metersWait = {[UnitGUID("player")] = true}
ns.seatOtherMeters()
is("the setup takes it above the chat", at(two), ("16 %.0f"):format(ns.aboveChat()))
is("and the third above that", at(three), ("16 %.0f"):format(ns.aboveChat() + 158))
is("the game remembers it", two.kept and three.kept, true)
is("raid frames begin above both", ns.metersAbove(ns.aboveChat(), 300), ns.aboveChat() + 316)
local half, line = UIParent:GetWidth() / 2 - 450 - 110, UIParent:GetHeight() / 2 + 73
three:ClearAllPoints() three:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", half - 275, line)
is("the party makes room for what reaches into it", ns.metersBeside(half, line - 80, 160), 28)
is("not for what is below", ns.metersBeside(half, line + 200, 160), nil)
three:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", half - 310, line)
is("or beside it", ns.metersBeside(half, line - 80, 160), nil)
two:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 500) three:Hide()
before = at(two) ns.seatOtherMeters() is("once", at(two), before)
is("one that is elsewhere is in nobody's way", ns.metersAbove(ns.aboveChat(), 300), ns.aboveChat())
