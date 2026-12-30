-- The page of the first bar: its number and two arrows, beside the bar and clear of whatever stands there, also after the layout hid it.
-- SHOTS=<folder>/ draws it on page 1 and 2.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "bar page: " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL bar page " .. tostring(text)) end end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
-- In the game every frame hears of an event, not only the first.
local first = fire
fire = function(event, ...)
    if event:find("ACTIONBAR") then
        for i = 1, #allobjs do
            local frame = allobjs[i]
            local call = frame.scripts.OnEvent
            local file = call and debug.getinfo(call).source
            if file and (file:find("/ActionBars.lua") or file:find("/Bars.lua")) then call(frame, event, ...) end
        end
        return
    end
    return first(event, ...)
end
W.pageHidden = true -- as in our layout
BARPARTS() GAMEWINDOW()
for i = 1, 12 do -- as our layout has them
    local button = _G["ActionButton" .. i]
    button:SetSize(35, 35)
    button:ClearAllPoints()
    button:SetPoint("BOTTOM", (i - 6.5) * 37.8, 48.6)
    button.icon.isIcon, button.icon.shown = true, true
    W.slots[i] = W.slots[i] or {"spell", 187650}
end
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key ~= "map" and module.key ~= "meter" end
W.names = {player = "Tessa"}
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
tick(1)
for _, o in ipairs(allobjs) do if o.parent == UIParent and o.strata == "DIALOG" then o.shown = false end end

local page = MainActionBar.ActionBarPageNumber
local function apart(a, b) -- how far a ends left of b
    local x, _, w = rect(a)
    return rect(b) - x - w
end
local function round(number) return math.floor(number + 0.5) end
local function seen() return visible(page) and page.alpha ~= 0 end
is("nothing on page 1", seen(), false)
TURNPAGE(2)
is("there on page 2, though the layout hides it", seen(), true)
is("left of the first button", round(apart(page, ActionButton1)), 5)
do
    local _, low, _, high = rect(page)
    local _, from, _, tall = rect(ActionButton1)
    is("as high as the button", round(low) .. " " .. round(high), round(from) .. " " .. round(tall))
    local _, up = rect(page.UpButton)
    local _, down, _, upTo = rect(page.DownButton)
    local _, number, _, size = rect(page.Text)
    is("one arrow above the number, one below", up >= number + size - 3 and down + upTo <= number + 3, true)
end
is("the game's arrows are gone", page.UpButton:GetNormalTexture():GetAlpha() + page.DownButton:GetHighlightTexture():GetAlpha(), 0)
MainActionBar:UpdateSystemSettingHideBarScrolling()
is("still there after the layout came again", visible(page), true)
TURNPAGE(1)
is("gone again", seen(), false)

-- Another page: said by the number, and by more than its colour.
local function empty(i) return _G["ActionButton" .. i].alpha == 0 end
is("all buttons are seen", empty(1) or empty(12), false)
local after = C_Timer.After
C_Timer.After = function(seconds, run) if seconds == 0 then run() end end -- at once, not only when a burst of events is over
page.UpButton.scripts.OnClick(page.UpButton)
is("the arrow is the game's own", page.Text.text, "2")
is("gold on any page but the first", page.Text.c[1] == ns.COLORS.gold[1] and page.Text.c[3] == ns.COLORS.gold[3], true)
is("the slots there are empty", empty(1) and empty(12), true)
local lines = {}
local double = GameTooltip.AddDoubleLine
GameTooltip.AddDoubleLine = function(_, left, right) lines[#lines + 1] = left .. "=" .. right end
W.keys.NEXTACTIONPAGE, W.keys.ACTIONPAGE1 = "SHIFT-MOUSEWHEELDOWN", "SHIFT-1"
page.UpButton.scripts.OnEnter(page.UpButton)
is("under the mouse: what it does and its key, and the way back", table.concat(lines, ", "), "Next page=SHIFT-MOUSEWHEELDOWN, Back to page 1=SHIFT-1")
W.binding, lines = true, {}
page.UpButton.scripts.OnEnter(page.UpButton)
is("not while keys are bound: the game has its own there", #lines, 0)
W.binding = nil
GameTooltip.AddDoubleLine = double
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. (FOREVER and "barpage2_forever.svg" or "barpage2.svg"), 1.5) end
TURNPAGE(1)
is("back on page 1 every button is there at once", empty(1) or empty(12), false)
is("and the number is gone", seen(), false)
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. (FOREVER and "barpage1_forever.svg" or "barpage1.svg"), 1.5) end
for _, event in ipairs({"UPDATE_BONUS_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR"}) do -- another bar in its place, and back
    for i = 1, 12 do _G["ActionButton" .. i].action = 120 + i end
    fire(event)
    local gone = empty(1)
    for i = 1, 12 do _G["ActionButton" .. i].action = i end
    fire(event)
    is(event .. ": nothing stays empty", tostring(gone) .. " " .. tostring(empty(1)), "true false")
end
C_Timer.After = after
TURNPAGE(2)

-- Whatever stands beside the bar already.
local function box(name, x, y, w, h)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(w, h)
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    _G[name] = frame
    tick(0.6)
    return frame
end
for _, name in ipairs({"ChatFrame1", "MicroMenuContainer", "BagsBar"}) do -- the simulator has them in the middle of the screen
    if _G[name] then _G[name]:ClearAllPoints() _G[name]:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", 0, 0) end
end
local bar6, armor, chat, left = MultiBar6, DurabilityFrame, ChatFrame1, rect(ActionButton1)
local side = box("MultiBar6", left - 159, 48.6, 151, 113)
is("slim in the gap between two bars", round(apart(side, page)) .. " " .. round(apart(page, ActionButton1)), "0 0")
do
    local x, _, w = rect(page)
    for _, button in ipairs({page.UpButton, page.DownButton}) do
        local bx, _, bw = rect(button)
        is("its arrows too", bx >= x - 0.1 and bx + bw <= x + w + 0.1, true)
    end
    is("and its number", page.Text:GetStringWidth() <= w, true)
end
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. (FOREVER and "barpage3_forever.svg" or "barpage3.svg"), 1.5) end
side:Hide()
side = box("MultiBar6", left - 153, 48.6, 151, 113)
is("no gap: left of that bar", round(apart(page, side)), 5)
local doll = box("DurabilityFrame", left - 153 - 64, 20, 60, 75)
is("and of the armor", round(apart(page, doll)), 5)
doll:Hide()
local talk = box("ChatFrame1", left - 153 - 400, 58, 389, 120)
is("never on the chat: at the right end", round(apart(ActionButton12, page)), 5)
local keep = BagsBar
local bags = box("BagsBar", left + 460, 8, 156, 80)
is("no room at all: out of sight", visible(page), false)
bags:Hide() BagsBar = keep talk:Hide() side:Hide() tick(0.6)
is("back as they go", round(apart(page, ActionButton1)), 5)
do -- the figure for broken armor, on one line with the first bar
    local armor2, main = DurabilityFrame, {rect(MainActionBar)}
    local figure = CreateFrame("Frame", nil, UIParent) figure:SetSize(60, 75) figure:SetPoint("BOTTOMRIGHT", MainActionBar, "BOTTOMLEFT", -8, 0)
    figure.systemInfo = {anchorInfo = {point = "BOTTOMRIGHT", relativeTo = "MainActionBar", relativePoint = "BOTTOMLEFT", offsetX = -8, offsetY = 0}}
    DurabilityFrame = figure tick(0.6)
    is("beside the first bar", round(main[1] - rect(figure)), 68)
    local other = box("MultiBar6", main[1] - 159, 48.6, 151, 113)
    is("another bar there: left of that one", round(apart(figure, other)), 8)
    other:Hide() tick(0.6)
    is("back as it goes", round(main[1] - rect(figure)), 68)
    figure:Hide() DurabilityFrame = armor2
end
local above = box("MultiBar6", left - 159, 90, 151, 113)
is("what stands higher doesn't count", round(apart(page, ActionButton1)), 5)
above:Hide() MultiBar6, DurabilityFrame, ChatFrame1 = bar6, armor, chat
do
    local points = {}
    for i = 1, 12 do points[i] = {_G["ActionButton" .. i]:GetPoint()} end
    for i = 1, 12 do local button = _G["ActionButton" .. i] button:ClearAllPoints() button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 4 + (i - 1) * 37.8, 48.6) end
    tick(0.6)
    is("at the edge of the screen on the other side", round(-apart(ActionButton12, page)), -5)
    for i = 1, 12 do local button = _G["ActionButton" .. i] button:ClearAllPoints() button:SetPoint(unpack(points[i])) end
    tick(0.6)
end

-- It belongs to the bar: a bar that only shows under the mouse stays while the mouse is on the arrows.
do
    local fader
    for _, o in ipairs(allobjs) do local run = o.scripts.OnUpdate if run and debug.getinfo(run).source:find("Bars.lua") then fader = fader or o end end
    local function alpha() tick(0.1) for _ = 1, 40 do if fader.shown then fader.scripts.OnUpdate(fader, 0.05) end end return MainActionBar.alpha or 1 end
    ns.saved.fadeMainActionBar = 0
    is("a hidden bar", alpha(), 0)
    page.IsMouseOver = function() return true end
    is("comes with the mouse on its arrows", alpha(), 1)
    page.IsMouseOver = nil
    ns.saved.fadeMainActionBar = nil
    alpha()
end

ns.db.barPage = false
ns.apply()
is("switched off", visible(page), false)
MainActionBar:UpdateSystemSettingHideBarScrolling()
is("and stays off", visible(page), false)
ns.db.barPage = true
ns.apply()
is("on again", visible(page), true)
