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
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")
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
