-- With the settings open, whatever shows on the screen is outlined under the mouse, and a click opens its page and does nothing else.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "browse " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL browse " .. tostring(text)) end end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
BARPARTS()
GAMEWINDOW()
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key ~= "map" and module.key ~= "meter" end
W.names = {player = "Tessa", target = "Boar"}
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
tick(1)
for _, o in ipairs(allobjs) do if o.parent == UIParent and o.strata == "DIALOG" then o.shown = false end end
MainActionBar = MainActionBar or CreateFrame("Frame", "MainActionBar", UIParent)
MainActionBar:ClearAllPoints() MainActionBar:SetSize(200, 60) MainActionBar:SetPoint("BOTTOM", 0, 40) MainActionBar:Show() MainActionBar.IsVisible = nil
do local art = MainActionBar:CreateTexture() art:SetTexture("art") art:SetAllPoints() end

local second = MultiBarBottomLeft MultiBarBottomLeft = CreateFrame("Frame", nil, UIParent) MultiBarBottomLeft:SetSize(200, 30) MultiBarBottomLeft:SetPoint("BOTTOM", 0, 104) MultiBarBottomLeft.IsVisible = nil
SlideUI_Open()
local function lit(name) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text == name and visible(o) and o.parent.parent.parent and o.parent.parent.parent.say then return o.parent.parent.parent end end end
do
    local glow = lit("Action bars") and lit("Action bars").parent
    is("opening lights up what can be clicked", lit("Player") ~= nil, true)
    is("bars above each other are one", glow ~= nil and lit("Bar 1") == nil and lit("Bar 2") == nil, true)
    is("as large as both", glow and select(4, ns.rectOf(lit("Action bars"))), 94)
    is("it takes no clicks", lit("Player"):IsMouseEnabled(), false)
    local real, clock = GetTime, GetTime() + 1 GetTime = function() return clock end glow.scripts.OnUpdate(glow, 1) is("there", glow.alpha, 1)
    clock = clock + 2 glow.scripts.OnUpdate(glow, 2) GetTime = real is("then gone", glow.shown, false)
    ns.glowParts() is("again with the next opening", glow.shown, true)
    W.combat = true ns.browse(true) is("not in a fight", glow.shown, false) W.combat = false
    MultiBarBottomLeft:Hide() MultiBarBottomLeft = second
end
ns.openPage("about")
SlideUIWindow:ClearAllPoints() SlideUIWindow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 5000, 0) -- out of the way
local function move() for _, o in ipairs(allobjs) do if o.parent == SlideUIWindow and o.scripts.OnUpdate then o.scripts.OnUpdate(o, 0.02) end end end
local function pane() for _, o in ipairs(allobjs) do if o.cover and o.of and o.say and visible(o) and type(o.of) == "table" then return o end end end
local function over(frame, foci)
    W.mouse = {-500, -500} W.foci = {} move()
    local x, y, w, h = ns.rectOf(frame)
    W.mouse, W.foci = {x + w / 2, y + h / 2}, foci or {WorldFrame}
    move()
    return pane()
end
local player = ns.elementFrame("player")
local one = over(player)
is("your own frame", one and one.page, "player")
is("it lies exactly over it", one and table.concat({ns.rectOf(one)}, " "), table.concat({ns.rectOf(player)}, " "))
is("above whatever takes clicks there", one and one.strata == "HIGH" and one:IsMouseEnabled(), true)
one.scripts.OnMouseDown(one, "LeftButton")
is("a click opens its page", ns.page, "units")
is("whose own things can be pulled now, without it", over(player), nil)
ns.openPage("about")
is("something of it that takes the mouse itself", (over(player, {(function() for _, o in ipairs({player.body:GetChildren()}) do return o end end)()}) or {}).page, "player")
local window = CreateFrame("Frame", nil, UIParent)
is("not what lies behind another window", over(player, {window}), nil)
is("a bar of the game", (over(MainActionBar) or {}).page, "actionbars")
local held = GetCursorInfo
GetCursorInfo = function() return "spell" end
is("not with a spell in your hand: the bar takes it", over(MainActionBar), nil)
GetCursorInfo = held
local down = IsMouseButtonDown
IsMouseButtonDown = function() return true end
is("not while a button is held", over(player), nil)
IsMouseButtonDown = down
one = over(player)
W.mouse = {-500, -500} move()
is("gone with the mouse", pane(), nil)
-- Where nothing is seen, nothing is there.
local empty, wrong = 0, {}
for key in pairs(ns.elements()) do
    local frame = ns.elementFrame(key)
    local drawn = false
    for _, o in ipairs(allobjs) do
        if (o.kind == "tex" or o.kind == "text") and visible(o) and (o.kind == "text" and (o.text or "") ~= "" or o.kind == "tex" and (o.file or o.atlas)) then
            local up = o while up and up ~= frame.body do up = up.parent end
            drawn = drawn or up ~= nil
        end
    end
    if frame:GetRect() and not drawn then
        empty = empty + 1
        local hit = over(frame)
        if hit and hit.page == key then wrong[#wrong + 1] = key end
    end
end
is("some show nothing right now", empty > 3, true)
is("and none of them answers", table.concat(wrong, " "), "")
over(player)
W.combat = true move()
is("not in a fight", pane(), nil)
is("nor afterwards by itself", over(player), nil)
W.combat = false
is("but then again", over(player) ~= nil, true)
SlideUIWindow:Hide()
is("closed with the settings", pane(), nil)
if FOREVER then
    local needs = ns.elementFrame("needs")
    W.known = {[1459] = true}
    tick(1) tick(1)
    local buff
    for _, o in ipairs(allobjs) do if o.from == "Which buffs" and visible(o) then buff = o end end
    is("a buff is missing", buff ~= nil, true)
    SlideUIWindow:Show() ns.openPage("about") tick(1)
    local hit = over(buff, {buff})
    is("the reminder", hit and hit.page, "needs")
    local cast = buff.scripts.OnClick
    hit.scripts.OnMouseDown(hit, "LeftButton")
    is("its page", ns.page, "needs")
    local list, places = false, {}
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and visible(o) then
            list = list or o.text == "1459"  or o.text == 1459
            if ns.PLACES then for _, place in ipairs(ns.PLACES) do if o.text == place[2] then places[place[2]] = true end end end
        end
    end
    is("with the list of your buffs open", list, true)
    is("and where it shows", (places.World and places.Dungeon and places.Raid and places.Battleground) == true, true)
    SlideUIWindow:Hide()
    local function shows() tick(1) tick(1) for _, o in ipairs(allobjs) do if o.from == "Which buffs" and visible(o) then return true end end return false end
    is("still asked for", shows(), true)
    local inside = IsInInstance
    C_UIWidgetManager = C_UIWidgetManager or setmetatable({}, {__index = function() return function() return {} end end})
    for _, place in ipairs({{"none", "needsWorld"}, {"party", "needsDungeon"}, {"raid", "needsRaid"}, {"pvp", "needsPvp"}}) do
        IsInInstance = function() return place[1] ~= "none", place[1] end
        ns.db[place[2]] = false
        is("switched off there: " .. place[1], shows(), false)
        ns.db[place[2]] = true
        is("and on again", shows(), true)
    end
    IsInInstance = inside
end

-- The line of the preview and the settings never lie on each other, wherever you pull either of them.
W.mouse, W.foci = nil, nil
local function apart(name)
    local x, y, w, h = ns.rectOf(SlideUIStrip) local l, b, wide, high = ns.rectOf(SlideUIWindow)
    is(name, x < l + wide and l < x + w and y < b + high and b < y + h, false)
end
local screens = {{1707, 960}, {1365, 768}, {1024, 768}, {2293, 960}, {1200, 1920}}
local was = {UIParent:GetSize()}
for _, size in ipairs(screens) do
    local name = size[1] .. "x" .. size[2] .. ": "
    UIParent:SetSize(size[1], size[2])
    ns.showPreview()
    local home = {ns.rectOf(SlideUIStrip)}
    SlideUIWindow:ClearAllPoints() SlideUIWindow:SetPoint("RIGHT", -10, 0)
    SlideUIWindow:Show()
    for _, place in ipairs(ns.PLACES) do ns.setEditPlace(place[1]) apart(name .. "settings on the right, " .. place[1]) end
    for _, at in ipairs({{"LEFT", 10}, {"CENTER", 0}, {"RIGHT", -10}}) do
        SlideUIWindow:ClearAllPoints() SlideUIWindow:SetPoint(at[1], at[2], 0)
        SlideUIWindow.scripts.OnDragStop(SlideUIWindow)
        apart(name .. "settings pulled to " .. at[1])
    end
    SlideUIWindow:Hide()
    is(name .. "back in its place without them", table.concat({ns.rectOf(SlideUIStrip)}, " "), table.concat(home, " "))
    ns.endPreview()
end
UIParent:SetSize(unpack(was))
