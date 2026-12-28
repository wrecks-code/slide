-- The page of the action bar layout: there in every order of the bars, showing how they really stand. Another order is one click and
-- a reload away, and the first bar pulled elsewhere makes it an order of your own.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "order " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL order " .. tostring(text)) end end
local reloads = 0
GAMERELOAD = function() reloads = reloads + 1 end
W.cvars.uiScale, W.cvars.useUiScale = "0.8", "1"
UIParent.w, UIParent.h = 1706.67, 960
W.layouts = {activeLayout = 1, layouts = {}}
BARPARTS()
SlideUISettings = {welcomed = true, modules = {units = true, actionbars = true}, places = {}}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
SlideUIProfiles.bars, SlideUIProfiles.edge = "classic", 2
ns.takeLook()
if SlideUIStage then SlideUIStage:Hide() end
SetActionBarToggles(true, true, true, true)

local function inside(o, root) while o and o ~= root do o = o.parent end return o == root end
local function find(word, root)
    for _, o in ipairs(allobjs) do
        if o.label and o.label ~= o and o.label.text == word and o.scripts.OnClick and visible(o) and inside(o, root) then return o end
    end
end
local function press(word, root)
    local one = assert(find(word, root), "no button " .. word)
    if one.scripts.PreClick then one.scripts.PreClick(one, "LeftButton") end
    if one.scripts.OnClick then one.scripts.OnClick(one, "LeftButton") end
end
-- Which bar lies in which box of the picture, from above or from the left.
local function boxes()
    local all, list = {}, {}
    for _, o in ipairs(allobjs) do
        if o.title and o.empty and visible(o) and inside(o, SlideUIWindow) then all[#all + 1] = o end
    end
    for _, box in ipairs(all) do
        local x, y, w, h = rect(box)
        local names = {}
        for _, o in ipairs(allobjs) do
            local name = o.label and o.label ~= o and type(o.label.text) == "string" and o.label.text:match("^Bar (%d)")
            if name and visible(o) and o.scripts.OnDragStart then
                local a, b, c, d = rect(o)
                if a + c / 2 > x and a + c / 2 < x + w and b + d / 2 > y and b + d / 2 < y + h then names[#names + 1] = name end
            end
        end
        table.sort(names)
        list[#list + 1] = box.title.text .. ":" .. table.concat(names)
    end
    table.sort(list)
    return table.concat(list, " ")
end
local function line() -- of the list on the left: whether it has a switch, and how clearly its picture is seen
    for _, o in ipairs(allobjs) do
        if o.label and o.label ~= o and o.label.text == "Layout" and inside(o, SlideUIWindow) and visible(o) then
            local switch = false
            for _, one in ipairs(allobjs) do
                switch = switch or one.parent == o and one.kind == "Button" and visible(one)
            end
            return switch
        end
    end
end
local function open() ns.openPage("actionbars") ns.openPage("blocks") tick(0.1) end
local function picture(name)
    if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. name .. ".svg", 1.3) end
end
local function same(one, two) return math.abs(one - two) < 0.01 end

open()
is("Standard stands", ns.barShape(), "classic")
is("nothing to switch off", line(), false)
is("the page is not faint", same(find("Standard", SlideUIWindow).parent.parent.parent:GetAlpha(), 1), true)
is("it shows how they stand", boxes(), "On its own:45678 Row 1:3 Row 2:2 Row 3:1 Row 4:")
is("no settings that do nothing", find("Side by side", SlideUIWindow), nil)
is("there is no order of your own yet", find("My own", SlideUIWindow).alpha, 0.4)
picture("orderstandard")

press("Standard", SlideUIWindow)
is("the one that stands asks nothing", SlideUIStage and visible(SlideUIStage) or false, false)
press("12-button mouse", SlideUIWindow)
is("another one asks first", visible(SlideUIStage) and ns.barShape(), "classic")
press("Not now", SlideUIStage)
is("no changes nothing", ns.barShape() .. reloads, "classic0")
open() press("12-button mouse", SlideUIWindow)
press("Reload", SlideUIStage)
is("yes does", ns.barShape() .. tostring(ns.isOn("blocks")), "mousetrue")
is("without the window for a new setup", SlideUIProfiles.ready, "bars")
SlideUIStage:Hide() open()
is("the blocks of the mouse", boxes(), "Column 1:12 Column 2:3 Column 3:4 Column 4:5 On its own:678")
is("nothing to switch off here either", line(), false)
is("now with more to set", find("Side by side", SlideUIWindow) ~= nil, true)
picture("ordermouse")
ns.saved.blockMultiBar5 = 4 -- changed by hand, still for the mouse
press("Standard", SlideUIWindow) press("Reload", SlideUIStage) SlideUIStage:Hide() open()
is("back again", ns.barShape() .. tostring(ns.isOn("blocks")) .. boxes(), "classicfalseOn its own:45678 Row 1:3 Row 2:2 Row 3:1 Row 4:")

-- Pulled to the fourth row in Standard.
press(find("Bar 2", SlideUIWindow) and "Bar 2" or "Bar 2 (off)", SlideUIWindow) press("4", SlideUIWindow)
is("yours from the first change on", ns.barShape() .. tostring(ns.isOn("blocks")) .. ns.saved.blocksWay, "owntruerows")
is("and only that one has moved", boxes(), "On its own:45678 Row 1:3 Row 2: Row 3:1 Row 4:2")
is("it says that it needs a reload", ns.needsReload(), true)
picture("orderown")
press("12-button mouse", SlideUIWindow) press("Reload", SlideUIStage) SlideUIStage:Hide() open()
is("the mouse as you left it", ns.barShape() .. boxes(), "mouseColumn 1:12 Column 2:3 Column 3:4 Column 4:56 On its own:78")
press("My own", SlideUIWindow) press("Reload", SlideUIStage) SlideUIStage:Hide() open()
is("and your own as well", ns.barShape() .. boxes(), "ownOn its own:45678 Row 1:3 Row 2: Row 3:1 Row 4:2")

-- Without our layout it is a part like the others.
W.layouts = {activeLayout = 1, layouts = {}} ns.setOn("blocks", false) open()
is("without the layout there is a switch", line(), true)
is("and no order to choose", find("12-button mouse", SlideUIWindow).alpha, 0.4)
