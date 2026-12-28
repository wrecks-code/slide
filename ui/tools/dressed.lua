-- The parts of the game that stay on the screen, in our look: its art is gone and stays gone, our signs are there, and what it
-- shows by itself keeps out of the way. BAGS=1: with our own window for the bags, where one button is left of the bar.
local bad = 0
local function is(what, got, want)
    if got ~= want then bad = bad + 1 end
    print((got == want and "ok\t" or "FAIL\t") .. (W.forever and "Forever " or "") .. "dressed " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL dressed " .. tostring(text)) end end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
local ONE = os.getenv("BAGS") ~= nil
local OWN = {everyday = true, minimap = true, chat = true, tooltip = true, bags = ONE}
SlideUISettings = {welcomed = true, modules = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = OWN[module.key] or false end

-- The two large buttons as the game stacks them, what it writes across the screen, and what stands below the minimap.
local both = CreateFrame("Frame", nil, UIParent)
ExtraAbilityContainer, ExtraActionBarFrame = both, CreateFrame("Frame", nil, both)
ExtraActionBarFrame:SetSize(256, 120) ExtraActionBarFrame:SetPoint("LEFT", both) ExtraActionBarFrame:Hide()
both:SetSize(256, 120) both:SetPoint("BOTTOM", 0, 200)
ZoneAbilityFrame:SetParent(both) ZoneAbilityFrame:SetSize(52, 52)
function both.Layout() ZoneAbilityFrame:ClearAllPoints() ZoneAbilityFrame:SetPoint("LEFT", ExtraActionBarFrame, "RIGHT", 0, 0) end
local zones, scale = 1, nil
ZoneAbilityFrame.SpellButtonContainer = CreateFrame("Frame", nil, ZoneAbilityFrame)
function ZoneAbilityFrame.SpellButtonContainer:EnumerateActive() local i = 0 return function() i = i + 1 if i <= zones then return ZoneAbilityFrame.button end end end
function ZoneAbilityFrame.SpellButtonContainer:SetScale(value) scale = value end
RaidWarningFrame = CreateFrame("Frame", nil, UIParent)
RaidWarningFrame.one, RaidWarningFrame.two = TEXTOF(RaidWarningFrame), TEXTOF(RaidWarningFrame)
RaidWarningFrame.one:SetWidth(800)

fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

-- What is left of the game's art on a frame and all below it.
local function art(frame)
    local n = 0
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and o.atlas == "art" then
            local at, seen = o, true
            while at and at ~= frame do
                seen = seen and at.shown ~= false and at.alpha ~= 0
                at = at.parent
            end
            n = n + (at == frame and seen and 1 or 0)
        end
    end
    return n
end
local function signs(frame)
    local n = 0
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and tostring(o.file):find("signs") and visible(o) then
            local at = o
            while at and at ~= frame do at = at.parent end
            n = n + (at == frame and 1 or 0)
        end
    end
    return n
end

local left, bare = 0, ""
for i, button in ipairs(MENUS) do
    left = left + art(button)
    bare = bare .. (signs(button) == 0 and i .. " " or "")
end
is("menu: no art of the game", left, 0)
is("menu: a sign on every button", bare, "")
local function blueLine(button) for _, o in ipairs(allobjs) do if o.kind == "tex" and o.h == 2 and visible(o) and o.parent and o.parent.parent == button then return true end end return false end
is("menu: no line below what is closed", blueLine(MENUS[1]), false)
MENUS[1]:SetPushed()
is("menu: a line below what is open", blueLine(MENUS[1]), true)
is("menu: the art stays away when the game draws it anew", art(MENUS[1]), 0)
MENUS[1]:SetNormal()
is("menu: and the line goes with it", blueLine(MENUS[1]), false)
local function dot(button) for _, o in ipairs(allobjs) do if o.kind == "tex" and o.file == ns.ROUND and visible(o) and o.parent.parent.parent == button then return true end end return false end
is("menu: nothing new", dot(MENUS[3]), false)
MENUS[3]:SetHasNotification(true)
is("menu: a dot for something new", dot(MENUS[3]), true)
MENUS[3]:SetHasNotification(false)
MicroButtonPulse(MENUS[3])
is("menu: and for talents to spend", dot(MENUS[3]), true)
MicroButtonPulseStop(MENUS[3])
is("menu: gone when seen", dot(MENUS[3]), false)

is("bags: no art on the pack", art(MainMenuBarBackpackButton), 0)
is("bags: our sign", signs(MainMenuBarBackpackButton) > 0, true)
is("bags: the others only without our window", visible(CharacterBag0Slot), not ONE)
if not ONE then is("bags: an arrow to fold them", signs(BagBarExpandToggle), 1) end
local free = 0
for bag = 0, NUM_BAG_SLOTS do local slots, kind = C_Container.GetContainerNumFreeSlots(bag) free = free + (kind == 0 and slots or 0) end
local function written(frame, what) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text ~= nil and tostring(o.text) == what and visible(o) then local at = o while at and at ~= frame do at = at.parent end if at then return true end end end return false end
is("bags: how many slots are free", written(MainMenuBarBackpackButton, tostring(free)), true)

-- Quests.
is("quests: no golden banner", (TRACKED.Header.Background.file or false), false)
is("quests: the game's arrow is unseen", (TRACKED.Header.MinimizeButton.normal or {alpha = 0}).alpha, 0)
is("quests: ours is there", signs(TRACKED.Header.MinimizeButton) + signs(ObjectiveTrackerFrame.Header.MinimizeButton) > 0 or not visible(ObjectiveTrackerFrame), true)
TRACKED:GetProgressBar(1)
is("quests: a new bar gets our rim", TRACKED.usedProgressBars[1].Bar.edge ~= nil, true)

-- Large buttons.
is("large buttons: no art around them", ExtraActionButton1.style.alpha + ZoneAbilityFrame.Style.alpha, 0)
is("large buttons: nothing else changes the way out", signs(MainMenuBarVehicleLeaveButton) + art(MainMenuBarVehicleLeaveButton), 0 + (visible(MainMenuBarVehicleLeaveButton) and 1 or 0))
is("large buttons: only the button takes the mouse", ExtraActionBarFrame.mouse, false)
ZoneAbilityFrame:Show()
both.Layout()
is("large buttons: one alone stays where it is", ZoneAbilityFrame.pts.LEFT ~= nil, true)
ExtraActionBarFrame:Show()
both.Layout()
local _, y1, _, h1 = rect(ZoneAbilityFrame)
local _, y2, _, h2 = rect(ExtraActionBarFrame)
is("large buttons: with two that of the zone goes above", math.floor(y1 + h1 / 2 - y2 - h2 / 2 + 0.5), 60)
ZoneAbilityFrame.UpdateDisplayedZoneAbilities()
is("large buttons: one zone button in full", scale, 1)
zones = 3
ZoneAbilityFrame.UpdateDisplayedZoneAbilities()
is("large buttons: three take no more room", scale and math.floor(scale * (3 * 56 - 4) + 0.5), 84)

is("raid warnings keep between the others", RaidWarningFrame.one.w .. " " .. RaidWarningFrame.two.w, "460 460")

-- Friends stand in the row of the tabs, at its other end, and none of the tabs reaches into them.
local friends = QuickJoinToastButton and QuickJoinToastButton.parent
if friends and visible(QuickJoinToastButton) then
    local x, y, w, h = rect(QuickJoinToastButton)
    local cx, cy, cw, ch = rect(ChatFrame1)
    is("friends: above the text, inside its width", x >= cx - 2 and x + w <= cx + cw + 12 and y >= cy + ch - 2, true)
end

-- Tooltips: see-through as you like.
ns.saved.tooltipGlass = 0.5
ns.fitGlass()
local seen
for _, o in ipairs(allobjs) do if o.fill and o.parent == GameTooltip then seen = o.fill.alpha end end
is("tooltip: as see-through as you want", seen, 0.5)
