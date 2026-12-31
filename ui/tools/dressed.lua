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

local function boxes(button) local n = 0 for _, o in ipairs(allobjs) do if o.atlas == "box" and o.parent == button and visible(o) and o.alpha ~= 0 then n = n + 1 end end return n end
local function menu(when)
    local left, gone = 0, 0
    for _, button in ipairs(MENUS) do
        left = left + boxes(button)
        gone = gone + (visible(button.normal) and button:GetNormalTexture() and button:GetHighlightTexture() and 0 or 1) + signs(button)
    end
    is("menu: no boxes behind the icons" .. when, left, 0)
    is("menu: the icons are those of the game" .. when, gone, 0)
end
menu("")
is("menu: the game's own code still runs", pcall(UpdateMicroButtons), true)
MENUS[1]:SetPushed()
menu(" with a window open")
MENUS[1]:SetNormal()
GameMenuFrame:Hide()
is("game menu: it opens", pcall(GameMenuFrame.Show, GameMenuFrame), true)
is("game menu: with its buttons", visible(GameMenuFrame.list[1]) and GameMenuFrame.list[1].pts.TOPLEFT ~= nil, true)
menu(" with the game menu open")
GameMenuFrame:Hide()

local pack = MainMenuBarBackpackButton
is("bags: the icon of the game", visible(pack.normal) and signs(pack), 0)
is("bags: the game's own code still runs", pcall(pack.UpdateTextures, pack), true)
is("bags: the others only without our window", visible(CharacterBag0Slot), not ONE)
if KeyRingButton then
    is("bags: so is the key ring", visible(KeyRingButton), not ONE)
    local function lines() local seen = 0 for _, line in ipairs(BagsBar.lines) do seen = seen + (visible(line) and line.alpha ~= 0 and 1 or 0) end return seen end
    is("bags: and the lines between them", lines(), ONE and 0 or 3)
    for _, line in ipairs(BagsBar.lines) do line:SetAlpha(1) end
    BagsBar:UpdateDividers()
    is("bags: also when the game draws them anew", lines(), ONE and 0 or 3)
end
is("bags: and they are the game's", pcall(CharacterBag0Slot.UpdateTextures, CharacterBag0Slot), true)
local free = 0
for bag = 0, NUM_BAG_SLOTS do local slots, kind = C_Container.GetContainerNumFreeSlots(bag) free = free + (kind == 0 and slots or 0) end
local function written(frame, what) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text ~= nil and tostring(o.text) == what and visible(o) then local at = o while at and at ~= frame do at = at.parent end if at then return true end end end return false end
is("bags: how many slots are free", written(MainMenuBarBackpackButton, tostring(free)), true)
do
    local real, slots = C_Container.GetContainerNumFreeSlots, C_Container.GetContainerNumSlots
    C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end
    local function left(many) C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and many or 0, 0 end pack.mark.parent.scripts.OnEvent(pack.mark.parent) return pack.mark:IsShown(), pack.mark.label.text end
    for many, wants in pairs({[6] = false, [5] = "5", [1] = "1", [0] = "!"}) do
        local there, label = left(many)
        is("bags: " .. many .. " free, the dot", there and tostring(label), wants)
    end
    C_Container.GetContainerNumFreeSlots, C_Container.GetContainerNumSlots = real, slots
    pack.mark.parent.scripts.OnEvent(pack.mark.parent)
end
for _, o in ipairs(allobjs) do
    if o.kind == "text" and o.text == free and visible(o) or o.kind == "text" and o.text == tostring(free) and visible(o) and o.parent.parent == pack then
        is("bags: the number is in front of the icon", o.parent:GetFrameLevel() > pack:GetFrameLevel(), true)
        local x, y, w, h = rect(o)
        local bx, by, bw, bh = rect(pack)
        is("bags: and inside it", x >= bx - 1 and y >= by - 1 and x + w <= bx + bw + 1 and y + h <= by + bh + 1, true)
    end
end

-- Quests.
is("quests: no golden banner", (TRACKED.Header.Background.file or false), false)
is("quests: the game's arrow is unseen", (TRACKED.Header.MinimizeButton.normal or {alpha = 0}).alpha, 0)
is("quests: ours is there", signs(TRACKED.Header.MinimizeButton) + signs(ObjectiveTrackerFrame.Header.MinimizeButton) > 0 or not visible(ObjectiveTrackerFrame), true)
local function icon(head)
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and o.parent == head and o.atlas and visible(o) then return o end
    end
end
-- One that comes later, a new kind without an icon, and what stands in the headline: icon, words, arrow, none on another.
local late, strange = TRACKER(CreateFrame("Frame", "AchievementObjectiveTracker", ObjectiveTrackerFrame)), TRACKER(CreateFrame("Frame", "SomethingNew", ObjectiveTrackerFrame))
late.gname, strange.gname = "AchievementObjectiveTracker", "SomethingNew"
ObjectiveTrackerFrame:AddModule(late) ObjectiveTrackerFrame:AddModule(strange)
is("quests: the icon of the game's menu", icon(late.Header) and icon(late.Header).atlas, "UI-HUD-MicroMenu-Achievements-Up")
is("quests: none where there is none", icon(strange.Header), nil)
is("quests: those words stay where they were", rect(strange.Header.Text) - rect(strange.Header), 7)
local ix, _, iw = rect(icon(late.Header))
is("quests: icon inside, words beside it", ix >= rect(late.Header) and ix + iw <= rect(late.Header.Text), true)
TRACKED:GetProgressBar(1)
is("quests: a new bar gets our rim", TRACKED.usedProgressBars[1].Bar.edge ~= nil, true)

-- Large buttons.
is("large buttons: no art around them", ExtraActionButton1.style.alpha + ZoneAbilityFrame.Style.alpha, 0)
is("large buttons: the way out of a vehicle is the game's", signs(MainMenuBarVehicleLeaveButton), 0)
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
