-- Other screens than 2560x1440, and other sizes of the interface than the 0.8 of the setup: everything of ours stays on the screen,
-- and nothing lies on anything else, with everything switched on at once. CLASS=WARLOCK has both a resource and a pet. SHOTS=<folder>/ SCREEN=3440x1440@0.8 draws that one,
-- TELL=1 says for each screen how high the smallest texts are.
local OURS = {2560, 1440, 0.8}
local SCREENS = {{1366, 768}, {1920, 1080}, {1920, 1200}, {2560, 1440}, {2560, 1600}, {3440, 1440}, {3840, 2160}, {5120, 1440}}
local SCALES = {0.8, 0.64, 1}
-- Windows that are opened on top of the rest, and what comes up for a moment in front of it.
local ON_TOP = {bags = true, bank = true, tooltip = true, rolls = true}
local PLACES = {}
for i, place in ipairs(ns.PLACES) do PLACES[i] = place[1] end

local bad = 0
local function is(what, got, want)
    if got ~= want then
        bad = bad + 1
        print("FAIL", what, tostring(got) .. " ~= " .. tostring(want))
    end
end
geterrorhandler = function() return function(text) print("FAIL screens " .. tostring(text) .. (os.getenv("TRACE") and debug.traceback() or "")) end end

local function through(size, run)
    PW, PH, US = unpack(size)
    UH = 768 / US
    UW = UH * PW / PH
    UIParent.w, UIParent.h = UW, UH
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnEvent
        if call and o.heard and o.heard.UI_SCALE_CHANGED then
            call(o, "UI_SCALE_CHANGED")
        end
    end
    tick(0.1)
    run(("%dx%d at %s"):format(PW, PH, US))
end

UIWidgetTopCenterContainerFrame.widgetFrames = {}
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return {} end}
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
BARPARTS()
GAMEWINDOW()
CharacterFrame:Hide()
C_Timer.After = function(seconds, run) if seconds < 1 then run() end end

-- A layout with a place for everything the game has, filled by the setup.
do
    local all = {}
    for system = 0, 28 do
        for index = 0, 13 do
            all[#all + 1] = {system = system, systemIndex = index, anchorInfo = {relativeTo = "none"}, settings = system == 8 and {{setting = 0, value = 4}, {setting = 1, value = 0}} or system == 22 and {{setting = 12, value = 50}}
                or system == 0 and {{setting = 0, value = 0}, {setting = 1, value = 1}, {setting = 2, value = 12}, {setting = 3, value = 5}} or {}}
        end
    end
    EditModePresetLayoutManager.GetCopyOfPresetLayouts = function()
        local list = {}
        for i = 1, 3 do list[i] = {layoutName = "Game " .. i, layoutType = 0, systems = CopyTable(all)} end
        return list
    end
    W.layouts = {activeLayout = 1, layouts = {}}
end
SlideUISettings = {welcomed = true, modules = {}, lists = {buffs = {[2825] = true, [10060] = true}}}
for _, module in ipairs(ns.modules()) do
    SlideUISettings.modules[module.key] = module.key ~= "map" -- needs a window that only tests.lua builds
end
W.names = {player = "Tessa", target = "Tarkas", focus = "Wildorn"}
FrameSortApi = nil -- beside it there is no healer selection
fire("PLAYER_LOGIN")
-- Everything on at once, whether it is at first or not.
for _, key in ipairs({"health", "lowWarning", "energy", "healerheld", "setup", "kick", "peel", "defend", "flag", "say", "playerName"}) do
    ns.saved[key] = true
end
fire("PLAYER_ENTERING_WORLD")
tick(1)
SlashCmdList.SLIDEUI("")
SlideUIWindow:Hide()
ns.takeLook()
ns.apply()
UIParent:SetAlpha(1) -- unseen until the first question is answered
-- What the game itself has there: its name, how large it is, what of it is seen (from the left, from below, wide, high) if that is
-- less, and where it is at all, else everywhere. Measured in the game's own code, at the size our layout gives it.
local INSTANCE, BATTLE = {world = true, dungeon = true, raid = true}, {arena = true, pvp = true}
local PARTS = {
    ["8:0"] = {"Chat", 389, 120}, ["13:0"] = {"Menu", 250, 30}, ["14:0"] = {"Bags", 156, 36}, ["23:0"] = {"Damage meter", 280, 157},
    ["0:12"] = {"Bar of the pet", 318, 30}, ["12:0"] = {"Quests", 260, 400, in_ = INSTANCE}, ["6:3"] = {"Their defensives on you", 110, 36},
    ["0:13"] = {"Bar of whom you control", 62, 30}, ["3:6"] = {"Boss frames", 149, 325, {30, 0, 144, 325}, in_ = INSTANCE},
    ["4:0"] = {"Boss energy", 250, 58, in_ = INSTANCE}, ["5:0"] = {"Large button", 256, 120, {102, 30, 52, 112}, in_ = {world = true, dungeon = true, raid = true, pvp = true}},
    ["7:0"] = {"Somebody who talks", 570, 155, in_ = INSTANCE}, ["9:0"] = {"Out of the vehicle", 32, 32}, ["18:0"] = {"Seats", 128, 128, in_ = {world = true, dungeon = true, raid = true, pvp = true}},
    ["22:1"] = {"What the boss does next", 256, 300, in_ = {dungeon = true, raid = true}}, ["24:0"] = {"Raid warning", 460, 90, in_ = {world = true, dungeon = true, raid = true, pvp = true}},
}
local places = {}
-- shape: how the action bars stand. The pet bar is shown above them.
local function readPlaces(shape)
    SlideUIProfiles.bars, SlideUIProfiles.edge, W.layouts = shape, shape == "classic" and 2 or nil, {activeLayout = 1, layouts = {}}
    ns.takeLook()
    wipe(places)
    for _, one in ipairs(W.layouts.layouts[1].systems) do
        local part = PARTS[one.system .. ":" .. one.systemIndex]
        local at = one.anchorInfo
        if part and at.relativeTo == "UIParent" then
            local wide = one.system == 8 and one.settings[1].value * 100 + one.settings[2].value or part[2]
            for _, setting in ipairs(part[1] == "What the boss does next" and one.settings or {}) do
                wide = setting.setting == 12 and 32 + 224 * (50 + setting.value) / 100 or wide -- the icon keeps its size
            end
            places[part[1]] = {at, wide, part[3], part[4], part.in_}
        end
        if one.system == 12 and one.systemIndex == 0 then
            ObjectiveTrackerFrame:SetSize(260, 400)
            ObjectiveTrackerFrame:ClearAllPoints()
            ObjectiveTrackerFrame:SetPoint(at.point, UIParent, at.relativePoint, at.offsetX, at.offsetY)
        end
        if one.system == 0 and one.systemIndex == 12 then
            PetActionBar:SetSize(318, 30)
            PetActionBar:ClearAllPoints()
            PetActionBar:SetPoint(at.point, UIParent, at.relativePoint, at.offsetX, at.offsetY)
            PetActionBar:Show()
        end
    end
    for _, part in pairs(PARTS) do
        is("our layout has a place for " .. part[1], places[part[1]] ~= nil, true)
    end
    -- With every bar the shape has.
    places["Action bars"] = shape == "mouse" and {{point = "BOTTOMLEFT", relativePoint = "BOTTOM", offsetX = -190, offsetY = 48}, 615, 150}
        or {{point = "BOTTOM", relativePoint = "BOTTOM", offsetX = 0, offsetY = 48.6}, 772, 113}
    places["Bars at the edge"] = nil
    for _, one in ipairs(shape == "classic" and W.layouts.layouts[1].systems or {}) do
        if one.system == 0 and one.systemIndex == 4 then -- the fifth bar is on its left
            local at = one.anchorInfo
            places["Bars at the edge"] = {{point = "RIGHT", relativePoint = "RIGHT", offsetX = -4, offsetY = at.point == "RIGHT" and at.offsetY or UH / 2 + at.offsetY - 224.8}, 74, 449.6}
        end
    end
    places["The eighth bar"] = shape == "classic" and {{point = "BOTTOMLEFT", relativePoint = "BOTTOM", offsetX = 394, offsetY = 8}, 76, 227} or nil
    ns.placeAll()
end
readPlaces("three")
-- The bars stand where the layout puts them, else the experience below them lies on the menu.
for _, one in ipairs(W.layouts.layouts[1].systems) do
    local at = one.anchorInfo
    if one.system == 0 and one.systemIndex == 1 and at.relativeTo == "UIParent" then
        for i = 1, 12 do
            local button = _G["ActionButton" .. i]
            button:ClearAllPoints()
            button:SetPoint("BOTTOM", at.offsetX + (i - 6.5) * 37.8, at.offsetY)
        end
    end
end
local function placeOf(name)
    local at, wide, high, seen = unpack(places[name])
    local function share(point)
        return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("TOP") and 1 or point:find("BOTTOM") and 0 or 0.5
    end
    local x, y = share(at.relativePoint)
    local across, up = share(at.point)
    x, y = x * UW + at.offsetX - across * wide, y * UH + at.offsetY - up * high
    if seen then
        return x + seen[1], y + seen[2], seen[3], seen[4]
    end
    return x, y, wide, high
end

local function onScreen(o)
    local x, y, w, h = rect(o)
    return x > -0.5 and y > -0.5 and x + w < UW + 0.5 and y + h < UH + 0.5
end
local function lies(a, b)
    return math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1]) > 1 and math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2]) > 1
end
-- At the largest size of the interface (the setup makes it smaller) only what always stands there has to fit.
local BRIEF = {["Bar of whom you control"] = true, ["Boss frames"] = true, ["Boss energy"] = true, ["Large button"] = true, ["Somebody who talks"] = true,
    ["Out of the vehicle"] = true, ["Seats"] = true, ["What the boss does next"] = true, ["Raid warning"] = true}
-- The number of the page of the first bar, placed by itself among real bars and the chat: with a bar on both sides, and with none.
local function pageThere(name, shape)
    local keep, made = {}, {}
    local function box(key, x, y, wide, high)
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetSize(wide, high)
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
        keep[key], _G[key], made[#made + 1] = _G[key] or false, frame, frame
    end
    for i = 1, 12 do
        local button = _G["ActionButton" .. i]
        keep[i] = {{button:GetSize()}, {button:GetPoint()}}
        button:SetSize(35, 35)
        button:ClearAllPoints()
        if shape == "mouse" then
            button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOM", -189.8 + (i - 1) % 4 * 37.8, i > 4 and 122.2 or 160)
        else
            button:SetPoint("BOTTOM", UIParent, "BOTTOM", (i - 6.5) * 37.8, 48.6)
        end
    end
    MainActionBar:ClearAllPoints()
    MainActionBar:SetPoint("TOPLEFT", ActionButton1)
    MainActionBar:SetSize(shape == "mouse" and 148.4 or 450.8, shape == "mouse" and 72.8 or 35)
    for key, part in pairs({ChatFrame1 = "Chat", MicroMenuContainer = "Menu", BagsBar = "Bags", DamageMeter = "Damage meter"}) do box(key, placeOf(part)) end
    local page = MainActionBar.ActionBarPageNumber
    for _, both in ipairs({false, true}) do
        if both and shape ~= "mouse" then
            box("MultiBarLeft", UW / 2 - 384, 48.6, 150, 111)
            box("MultiBarRight", UW / 2 + 234, 48.6, 150, 111)
        end
        if both and shape == "classic" then box("MultiBar7", placeOf("The eighth bar")) end
        tick(0.6)
        local what = name .. (both and ", bars on both sides" or "")
        local seen = visible(page) -- with the largest size there may be no room for it
        is(what .. ": the page is there", seen and onScreen(page) or not seen and both and US == 1, true)
        local at = seen and {rect(page)} or {0, 0, 0, 0}
        for _, one in ipairs(made) do is(what .. ": the page on another part", lies(at, {rect(one)}), false) end
        for part in pairs(places) do
            is(what .. ": the page on the game's " .. part, part ~= "Action bars" and not (BRIEF[part] and US == 1) and lies(at, {placeOf(part)}), false)
        end
        for i = 1, 12 do is(what .. ": the page on a button", lies(at, {rect(_G["ActionButton" .. i])}), false) end
    end
    for _, frame in ipairs(made) do frame:Hide() end
    for key, was in pairs(keep) do
        if type(key) == "string" then _G[key] = was or nil else
            local button = _G["ActionButton" .. key]
            button:ClearAllPoints()
            button:SetSize(unpack(was[1]))
            button:SetPoint(unpack(was[2]))
        end
    end
    tick(0.6)
end
local function shownAt(place)
    ns.setEditPlace(place)
    local all, keys = {}, {}
    for _, o in ipairs(allobjs) do
        if o.fit and o.key and o.handle and visible(o.handle) and not ON_TOP[o.key] then
            keys[#keys + 1], all[o.key] = o.key, {rect(o)}
            if o.key == "cast" then
                all.cast[4] = all.cast[4] + 18 -- breath and Feign Death stand on it
            end
        end
    end
    -- Your own frame and the others are there in battlegrounds too, edit mode only shows them once.
    if place == "pvp" then
        for _, key in ipairs({"player", "target", "focus"}) do
            local frame = ns.elementFrame(key)
            if frame and not all[key] then
                keys[#keys + 1], all[key] = key, {rect(frame)}
            end
        end
    end
    table.sort(keys)
    return all, keys
end
-- Open: only with the interface at its largest, where 768 units aren't high enough for everything.
local OPEN = {["arena control healer"] = true, ["arena guard healer"] = true, ["arena healer healerheld"] = true, ["arena healer kick"] = true, ["arena healer pet"] = true, ["arena healer petheld"] = true,
    ["cast Bar of the pet"] = true, ["buffs Bar of the pet"] = true, ["dungeon focus running"] = true, ["pvp focus running"] = true, ["raid focus running"] = true, ["world focus running"] = true,
    ["Action bars Chat"] = true, ["Action bars Damage meter"] = true, ["Action bars Quests"] = true,
    ["focus Quests"] = true, ["raid petheld raid"] = true, ["Damage meter Quests"] = true, ["raid Their defensives on you"] = true, ["versus Damage meter"] = true, ["focus Damage meter"] = true, ["target Quests"] = true, ["buffs Chat"] = true, ["pvp petheld raid"] = true}
-- What may lie on each other, as it never shows at the same time. Everything else is a mistake, on every screen.
local NOT_TOGETHER = {
    ["world countdown nearby"] = true, -- the warning steps below a running countdown: tests.lua
    ["pvp bases countdown"] = true, ["pvp countdown flag"] = true, -- before the gates open and after that
    ["pvp bases flag"] = true, -- the carriers begin below the bases that are there: battle.lua
}

local function look(name)
    ns.setUnlocked(true)
    for _, place in ipairs(PLACES) do
        local all, keys = shownAt(place)
        for i, key in ipairs(keys) do
            local x, y, w, h = unpack(all[key])
            is(name .. ", " .. place .. ": " .. key .. " is on the screen", x > -0.5 and y > -0.5 and x + w < UW + 0.5 and y + h < UH + 0.5, true)
            for j = i + 1, #keys do
                local pair = place .. " " .. key .. " " .. keys[j]
                if lies(all[key], all[keys[j]]) and not NOT_TOGETHER[pair] and not (OPEN[pair] and US == 1) then
                    is(name .. ", " .. pair, "on each other", "apart")
                end
            end
        end
        for _, key in ipairs(keys) do
            ns.select(key)
            is(name .. ", panel of " .. key .. " on the screen", onScreen(SlideUIEditOne) and onScreen(SlideUIEdit), true)
        end
        ns.select(nil)
    end
    ns.setUnlocked(false)
end

local function windows(name)
    SlashCmdList.SLIDEUI("")
    ns.openPage("look")
    is(name .. ", the settings are on the screen", onScreen(SlideUIWindow), true)
    SlideUIWindow:Hide()
    local many = {}
    for i = 1, 60 do many[i] = {"Addon " .. i, 1, on = true} end
    -- With air on every side: as big as the screen isn't enough, and neither is the size without the place.
    local function fits(what)
        local own = SlideUIStage:GetScale()
        local _, _, _, x, y = SlideUIStage:GetPoint(1)
        local side = UW * US / 2 - (math.abs(x) + SlideUIStage:GetWidth() / 2) * own
        local over = UH * US / 2 - (math.abs(y) + SlideUIStage:GetHeight() / 2) * own
        is(name .. ", " .. what .. " has air around it", math.min(side, over) >= 20 * US, true)
    end
    for _, open in ipairs({false, true}) do
        ns.ask({title = ns.NAME, line = "Welcome, Tessa", list = many, listName = "Choose which addons stay on", action = {"Start"}, other = {"Not now"}})
        SlideUIStage.lay(open)
        fits("a long list")
        SlideUIStage:Hide()
        for _, shape in ipairs({"classic", "modern", "own"}) do
            local before = ns.barShape
            ns.barShape = function() return shape end
            ns.welcome(function() end)
            ns.barShape = before
            SlideUIStage.lay(open)
            fits("the first window (" .. shape .. ")")
            for step = 1, #SlideUIStage.asks.choices do
                SlideUIStage.turn(step)
                fits("question " .. step .. " (" .. shape .. ")")
            end
            SlideUIStage:Hide()
            UIParent:Show()
        end
    end
end

local function gameParts(name)
    for part in pairs(places) do
        local x, y, w, h = placeOf(part)
        is(name .. ", " .. part .. " on the screen", x >= 0 and y >= -1 and x + w <= UW and y + h <= UH, true)
    end
    local bags, low, across = placeOf("Bags")
    is(name .. ", the bags in the lower right corner", UW - bags - across < 20 and low < 5, true)
    is(name .. ", the menu at the bottom edge", select(2, placeOf("Menu")) < 20, true)
end

-- What of the game may be under something of ours, with the reason. Everything else is a mistake, here and at 2560x1440.
local MAY = {
    ["combat Somebody who talks"] = true, ["countdown Somebody who talks"] = true, -- both for a moment, and ours in front
    ["needs Somebody who talks"] = true, -- ours goes as long as somebody talks: Needs.lua
    -- As long as those of the game show, the list of bosses goes and the queue below it steps aside: tools/dungeon.lua.
    ["dungeon Boss frames"] = true, ["dungeon Seats"] = true, ["queue Boss frames"] = "dungeon", ["queue Seats"] = "dungeon",
    -- Those two measure what is really there, not how large it could be (below: "loot").
    ["rolls Action bars"] = true, ["rolls The eighth bar"] = true, ["tooltip Damage meter"] = true, ["tooltip The eighth bar"] = true, ["rolls Damage meter"] = true, ["rolls Quests"] = true,
}
local function may(pair, place)
    return MAY[pair] == true or MAY[pair] == place
end
-- The parts of the game among themselves, wherever they are at the same time.
local function gameAlone(name)
    local list = {}
    for part in pairs(places) do list[#list + 1] = part end
    table.sort(list)
    for i, one in ipairs(list) do
        for k = i + 1, #list do
            local other = list[k]
            local here, there, together = places[one][5], places[other][5], false
            for _, place in ipairs(PLACES) do
                together = together or (not here or here[place]) and (not there or there[place])
            end
            if together and not ((BRIEF[one] or BRIEF[other] or OPEN[one .. " " .. other]) and US == 1) and lies({placeOf(one)}, {placeOf(other)}) then
                is(name .. ": the game's " .. one .. " on its " .. other, "on each other", "apart")
            end
        end
    end
end
local function besideGame(name)
    ns.setUnlocked(true)
    for _, place in ipairs(PLACES) do
        local all, keys = shownAt(place)
        for _, key in ipairs(keys) do
            for part, about in pairs(places) do
                local pair = key .. " " .. part
                if key ~= "chat" and (not about[5] or about[5][place]) and not MAY[pair] and not ((BRIEF[part] or OPEN[pair]) and US == 1) and lies(all[key], {placeOf(part)}) then
                    is(name .. ", " .. place .. ": " .. key .. " on the game's " .. part, "on each other", "apart")
                end
            end
        end
    end
    ns.setUnlocked(false)
end

local function faint(o)
    local alpha = 1
    while o and o ~= UIParent do
        alpha, o = alpha * (o.alpha ~= W.SECRET and o.alpha or 1), o.parent
    end
    return alpha <= 0.05
end
-- Not only the frames, but what is really drawn: each picture and each word of the preview against those of every other element, and
-- against what the game has there. A name that runs out of its frame is found here, or an icon beside one.
local function ownerOf(o)
    while o and o ~= UIParent do
        if o.belongs then return o.belongs end
        o = o.parent
    end
end
local function drawn()
    local parts = {}
    for key in pairs(ns.elements()) do
        local frame = ns.elementFrame(key)
        if frame then frame.belongs = (not ON_TOP[key] or key == "rolls" or key == "tooltip") and ns.isSample(key) and key or nil end
    end
    for _, o in ipairs(allobjs) do
        if (o.kind == "tex" or o.kind == "text") and visible(o) and (o.solid or not o.cleared) and not faint(o) then
            local key = ownerOf(o)
            if key and not (o.kind == "text" and (o.text or "") == "") then
                local x, y, w, h = rect(o)
                if o.kind == "text" then y, h = y + h * 0.2, h * 0.6 end -- the line without its air
                if o.atlas and o.atlas:find("Proc") then x, y, w, h = x + w * 0.13, y + h * 0.13, w * 0.74, h * 0.74 end -- the glow in its picture
                if w > 1 and h > 1 then
                    parts[key] = parts[key] or {}
                    table.insert(parts[key], {x, y, w, h, o})
                end
            end
        end
    end
    return parts
end
local function said(one)
    local o = one[5]
    return ("%s %d,%d %dx%d"):format(tostring(o.text or o.file or o.atlas or o.id):gsub("^.*[\\/]", ""), one[1], one[2], one[3], one[4])
end
local function besideDrawn(name)
    ns.showPreview()
    SlideUIStrip.belongs = "strip" -- the line that says it is one
    tick(1) -- what edit mode showed before is gone
    local stops = {}
    for _, place in ipairs(PLACES) do
        for _, many in ipairs((place == "raid" or place == "pvp") and {10, 25, 40} or {0}) do stops[#stops + 1] = {place, many} end
    end
    for _, stop in ipairs(stops) do
        local place, many = unpack(stop)
        if many > 0 then ns.raidSize(many) end
        ns.setEditPlace(place)
        tick(0.6)
        local parts, keys = drawn(), {}
        if place == "world" then -- the queue buttons (Join.lua), all of them, alone or below two queues and ratings on two lines
            local x, y = ns.clockPlace()
            parts.join = {{x - 4, y - 82, 326, 70, {text = "buttons"}}}
            parts.joinlow = {{x - 4, y - 182, 326, 70, {text = "low buttons"}}}
        end
        for key in pairs(parts) do keys[#keys + 1] = key end
        table.sort(keys)
        for i, key in ipairs(keys) do
            for part, about in pairs(places) do
                local box = {placeOf(part)}
                for _, one in ipairs(key ~= "chat" and key ~= "strip" and (not about[5] or about[5][place]) and key ~= "joinlow" and not may(key .. " " .. part, place) and parts[key] or {}) do
                    if lies(one, box) then
                        is(name .. ", preview " .. place .. ": " .. key .. " (" .. said(one) .. ") on the game's " .. part, "on each other", "apart")
                        break
                    end
                end
            end
            for j = i + 1, #keys do
                local hit
                local both = key == "join" and (keys[j] == "queue" or keys[j] == "joinlow")
                for _, one in ipairs(both and {} or parts[key]) do
                    for _, other in ipairs(parts[keys[j]]) do
                        hit = hit or lies(one, other) and said(one) .. " / " .. said(other)
                    end
                end
                if hit then
                    is(name .. ", preview " .. place .. ": " .. key .. " and " .. keys[j] .. " (" .. hit .. ")", "on each other", "apart")
                end
            end
        end
    end
    ns.endPreview()
end

-- The target's target is no element of its own: it stands beside or above your target, never on what is there. The pictures of the
-- quests hang out of their list.
local units
for i = 1, 60 do
    local name, value = debug.getupvalue(ns.frameGroups.units.update, i)
    units = name == "blocks" and value or units
end
local function theirTarget(name)
    ns.frameGroups.units.update()
    local line = {rect(SlideUITargetTarget)}
    is(name .. ", the target's target is on the screen", line[1] >= 0 and line[1] + line[3] <= UW, true)
    is(name .. ", the target's target has room for a name", line[3] >= 59, true)
    for what, frame in pairs({target = units.target.bar, ["cast bar"] = units.target.cast, buffs = units.target.auras, ["focus"] = units.focus.bar, ["buffs of the focus"] = units.focus.auras}) do
        local box = {rect(frame)}
        if what:find("buffs") then box[3], box[4] = 180, 20 end
        is(name .. ", the target's target on the " .. what, lies(line, box), false)
    end
    for part, about in pairs(places) do
        local x, y, w, h = placeOf(part)
        local out = part == "Quests" and 9 or 0
        if not ((BRIEF[part] or OPEN["target " .. part]) and US == 1) then
            is(name .. ", the target's target on the game's " .. part, lies(line, {x - out, y, w + out, h}), false)
        end
    end
    ns.setUnlocked(true)
    for _, place in ipairs({"world", "dungeon", "raid", "pvp"}) do
        local all, keys = shownAt(place)
        for _, key in ipairs(keys) do
            if key ~= "target" and US ~= 1 then
                is(name .. ", " .. place .. ": the target's target on " .. key, lies(line, all[key]), false)
            end
        end
    end
    ns.setUnlocked(false)
end

-- In the preview whatever shows says its name under the mouse and leads to its page, and nothing does that where nothing is seen.
local function answers()
    ns.setPreview(true)
    for _, place in ipairs(PLACES) do
        ns.setEditPlace(place)
        tick(0.6)
        local seen = {}
        for key in pairs(ns.elements()) do
            local frame = ns.elementFrame(key)
            if frame then frame.belongs = key end
        end
        for _, o in ipairs(allobjs) do
            if (o.kind == "tex" or o.kind == "text") and visible(o) and (o.solid or not o.cleared) and not faint(o) then
                local key, up = ownerOf(o), o.parent
                while key and up and up ~= UIParent do
                    if up == ns.elementFrame(key).handle or up == ns.elementFrame(key).tag then key = nil break end
                    up = up.parent
                end
                if key and not (o.kind == "text" and (o.text or "") == "") then seen[key] = true end
            end
        end
        for key in pairs(ns.elements()) do
            local frame = ns.elementFrame(key)
            local live = frame:IsMouseEnabled() and visible(frame)
            if live ~= (seen[key] == true) then
                is("preview " .. place .. ": " .. key .. (live and " answers to the mouse and shows nothing" or " shows and does not answer to the mouse"), false, true)
            end
        end
    end
    ns.setPreview(false)
end

local function smallest()
    local sizes = {}
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and (o.text or "") ~= "" and visible(o) and not faint(o) then
            local high = (o.size or 12) * o:GetParent():GetEffectiveScale() * PH / 768
            sizes[#sizes + 1] = {high, ("%.1f %q"):format(high, tostring(o.text):sub(1, 24))}
        end
    end
    table.sort(sizes, function(a, b) return a[1] < b[1] end)
    return sizes
end

local shots, wanted = os.getenv("SHOTS"), os.getenv("SCREEN")
if shots then
    local K = US * PH / 768
    for name in pairs(places) do
        do
            local x, y, w, h = placeOf(name)
            local box = CreateFrame("Frame", nil, UIParent)
            box:SetSize(w, h)
            box:SetPoint("BOTTOMLEFT", x, y)
            box:SetFrameStrata("BACKGROUND")
            local back = box:CreateTexture()
            back:SetColorTexture(0.2, 0.2, 0.2, 0.6)
            back:SetAllPoints()
            local word = ns.text(box, 12)
            word:SetPoint("BOTTOMLEFT", 2, 2)
            word:SetText(name)
        end
    end
    local file = shots .. wanted:gsub("[^%w]", "_") .. "_"
    ns.setUnlocked(true)
    for _, place in ipairs(PLACES) do
        ns.setEditPlace(place)
        ns.select(place == "arena" and "enemies" or nil)
        svg(file .. place .. ".svg", K)
    end
    ns.select(nil)
    ns.setUnlocked(false)
    SlashCmdList.SLIDEUI("")
    ns.openPage("look")
    svg(file .. "settings.svg", K)
    SlideUIWindow:Hide()
    W.names.party1, W.names.party2 = "Ann", "Bo"
    ns.setEditPlace("world")
    ns.showPreview()
    for _, place in ipairs(PLACES) do
        ns.setEditPlace(place)
        tick(1)
        svg(file .. "preview_" .. place .. ".svg", K)
    end
    ns.endPreview()
    ns.ask({title = ns.NAME, line = "Welcome, Tessa", list = {{"Details", 1, on = true}}, listName = "Choose which addons stay on", action = {"Start"}, other = {"Not now"}})
    for _ = 1, 40 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    SlideUIStage:SetAlpha(1)
    SlideUIStage:SetScale(1) -- it hangs on nobody in the game, but on UIParent here
    svg(file .. "setup.svg", K)
    return
end

through(OURS, look)
through(OURS, answers)
through(OURS, function()
    local loot, tip, button = ns.elementFrame("rolls"), ns.elementFrame("tooltip"), ActionButton12
    local function clear()
        ns.apply()
        local x, y = rect(loot)
        local bx, by, bw, bh = rect(button)
        local tx, ty, tw, th = rect(tip)
        return not lies({x, y, 280, 270}, {bx, by, bw, bh}) and not lies({x, y, 280, 270}, {tx, ty, tw, th}), x
    end
    ns.setPreview(true)
    local free, first = clear()
    is("loot: beside the bars", free and first < UW / 2 + 260, true)
    local points = {button:GetPoint(1)}
    for _, at in ipairs({260, 320, 400}) do
        button:ClearAllPoints()
        button:SetPoint("BOTTOM", UIParent, "BOTTOM", at, 48)
        is("loot: never on a bar that reaches " .. at, (clear()), true)
    end
    button:ClearAllPoints()
    button:SetPoint(unpack(points))
    -- At login only some of the bars are there. What was placed by them has to follow.
    local bottom = ns.barsBottom
    ns.barsBottom = function() return bottom() + 77 end
    tip.place()
    ns.barsBottom = bottom
    ns.apply()
    local _, there = rect(tip)
    tip.place()
    local _, wanted = rect(tip)
    is("the made-up tooltip follows the bars", there, wanted)
    ns.setPreview(false)
end)
if W.forever then -- with a tracked faction there are two lines below the bars
    W.faction = {factionID = 5, name = "Ironforge", reaction = 5, currentStanding = 10, currentReactionThreshold = 0, nextReactionThreshold = 100}
    through(OURS, look)
end
do -- did it look at all of it?
    ns.setUnlocked(true)
    local WANTED = W.forever and {
        world = {"health", "cast", "control", "guard", "buffs", "pet", "petheld", "experience", "needs", "nearby"},
        dungeon = {"party"}, raid = {"raid"},
        pvp = {"score", "bases", "versus", "flag", "raid", "say", "player", "target", "experience"},
    } or {dungeon = {"party"}, raid = {"raid"}, arena = {"health", "low", "resource", "cast", "procs", "control", "healerheld", "guard", "running", "buffs", "pet", "petheld", "denied", "setup", "party", "enemies", "shuffle"}}
    for place, keys in pairs(WANTED) do
        local all = shownAt(place)
        for _, key in ipairs(keys) do
            is("looked at " .. key .. " in " .. place, all[key] ~= nil, true)
        end
    end
    ns.setUnlocked(false)
end
-- The lines around icon and bar of your target never run into each other: at least two pixels of the screen lie between them.
local function gaps(name)
    local pixel = US * PH / 768 -- on the screen for each point of the interface
    for _, scale in ipairs({1, 0.8, 1.3}) do
        for _, key in ipairs({"player", "target", "focus", "party", "enemies"}) do ns.saved[key .. "Scale"] = scale end
        ns.setPreview(true) ns.apply()
        for _, key in ipairs({"units", "party", "enemies"}) do
            local group, blocks = ns.frameGroups[key], {}
            for _, block in pairs(group and (group.blocks or units) or {}) do if type(block) == "table" and block.targets then blocks[#blocks + 1] = block end end
            for _, block in ipairs(blocks) do
                local one, _, wide = rect(block.targets[1])
                local two, _, small = rect(block.targets[2])
                local free = math.max(one - two - small, two - one - wide) * pixel
                if free < 1.99 then is(name .. ", " .. key .. " at " .. scale .. ": pixels between icon and bar", free, "2 or more") end
                gapsSeen = (gapsSeen or 0) + 1
            end
        end
        ns.setPreview(false)
    end
    for _, key in ipairs({"player", "target", "focus", "party", "enemies"}) do ns.saved[key .. "Scale"] = 1 end
    ns.apply()
end
-- PART: 1 to 3 for one of the sizes of the interface, 4 and 5 for what is drawn in the preview. Without it everything, one after another.
local PART = tonumber(os.getenv("PART"))
for _, scale in ipairs(not PART and SCALES or {SCALES[PART]}) do
    for _, size in ipairs(SCREENS) do
        through({size[1], size[2], scale}, function(name)
            readPlaces("three")
            if size[2] > 768 or scale > 0.7 then gaps(name) end
            look(name)
            windows(name)
            gameParts(name)
            besideGame(name)
            gameAlone(name)
            pageThere(name, "three")
            theirTarget(name)
            readPlaces("classic")
            pageThere(name .. " with bars at the edge", "classic")
            theirTarget(name .. " with bars at the edge")
            if tostring(name):find("^2560x1440 at 0.8") then -- there is room for both: it stays beside your target
                local x = placeOf("Quests")
                local left, low, wide, high = rect(SlideUITargetTarget)
                local _, bar, _, tall = rect(units.target.bar)
                is(name .. ", the target's target beside your target", math.abs(low + high / 2 - bar - tall / 2) < 0.1 and left + wide <= x - 13 and wide > 70, true)
            end
            readPlaces("three")
            if os.getenv("TELL") then
                ns.setPreview(true)
                local all = smallest()
                print(("%s: %s, %s, %s"):format(name, all[1][2], all[2][2], all[3][2]))
                ns.setPreview(false)
            end
        end)
    end
end
local SOME = {OURS, {1366, 768, 0.8}, {2560, 1600, 0.8}, {5120, 1440, 0.8}}
for _, size in ipairs((PART or 4) == 4 and SOME or {}) do
    through(size, function(name)
        readPlaces("three")
        besideDrawn(name)
    end)
end
for _, size in ipairs((PART or 5) == 5 and SOME or {}) do
    through(size, function(name)
        readPlaces("mouse")
        for _, check in ipairs({look, besideGame, gameAlone, besideDrawn}) do check(name .. " with a mouse") end
        pageThere(name .. " with a mouse", "mouse")
    end)
end
for _, size in ipairs((PART or 6) == 6 and SOME or {}) do
    through(size, function(name)
        readPlaces("classic")
        for _, check in ipairs({look, besideGame, gameAlone, besideDrawn}) do check(name .. " with every bar") end
    end)
end
through(OURS, function() readPlaces("three") end)

-- From one order of the bars to another, there and back, and once you have been in edit mode, where the game writes every place down as
-- counted from the upper left: the quests never lie on the bars at the edge, and are back at their place without them.
for _, size in ipairs((PART or 9) == 9 and {OURS, {2560, 1600, 0.8}} or {}) do
    through(size, function(name)
        local function system(number, index)
            for _, one in ipairs(W.layouts.layouts[1].systems) do
                if one.system == number and one.systemIndex == index then return one end
            end
        end
        local function shares(point)
            return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("TOP") and 0 or point:find("BOTTOM") and 1 or 0.5
        end
        local function corner(one, wide, high) -- of the upper left one, from that of the screen
            local at = one.anchorInfo
            local x, y = shares(at.relativePoint)
            local across, down = shares(at.point)
            return at.offsetX + x * UW - across * wide, at.offsetY - y * UH + down * high
        end
        local function asTheGameWrites()
            for _, one in ipairs(W.layouts.layouts[1].systems) do
                if (one.system == 12 or one.system == 22 and one.systemIndex == 1) and one.anchorInfo.relativeTo == "UIParent" then
                    local x, y = corner(one, one.system == 12 and 260 or 256, one.system == 12 and 400 or 300)
                    one.anchorInfo = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = x, offsetY = y}
                end
            end
        end
        local BARS = {three = 0, mouse = 0, modern = 1, sides = 2, classic = 2} -- at the edge
        local function free(what, shape)
            local x = corner(system(12, 0), 260, 400)
            local bars = UW - 4 - BARS[shape] * 37.8
            is(name .. ", " .. what .. ": the quests beside the bars", x + 260 <= (BARS[shape] > 0 and bars or UW) - 2, true)
            return UW - x
        end
        local function level(what, shape) -- the first picture of the list as high as the first button beside it
            local _, top = corner(system(12, 0), 260, 400)
            local first = BARS[shape] > 0 and select(2, corner(system(0, 4), 36, 449.6))
            is(name .. ", " .. what .. ": the quests begin as high as the bars", math.abs(top - (first and first + 6 or -211)) < 0.1, true)
        end
        for from in pairs(BARS) do
            for to in pairs(BARS) do
                for _, edited in ipairs({false, true}) do
                    readPlaces("three")
                    SlideUIProfiles.barsKept = nil
                    ns.setBarShape(from)
                    if edited then asTheGameWrites() end
                    local what = from .. " to " .. to .. (edited and " after edit mode" or "")
                    local before = free(what .. " at first", from)
                    ns.setBarShape(to)
                    if edited then asTheGameWrites() end
                    local there = free(what, to)
                    is(name .. ", " .. what .. ": at their place", math.abs(there - (BARS[to] == 0 and 277.4 or 260 + 10 + BARS[to] * 37.8)) < 0.1, true)
                    level(what, to)
                    ns.setBarShape(from)
                    is(name .. ", " .. what .. " and back", math.abs(free(what .. " and back", from) - before) < 0.1, true)
                end
            end
        end
        -- Somewhere else by hand: it stays there, and only goes aside where the bars would be on it.
        for _, one in ipairs({{UW - 700, -300, UW - 700}, {UW - 300, -300, UW - 345.6}, {UW - 300, -UH + 220, UW - 300}}) do
            readPlaces("three")
            SlideUIProfiles.barsKept = nil
            system(12, 0).anchorInfo = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = one[1], offsetY = one[2]}
            ns.setBarShape("classic")
            local x, y = corner(system(12, 0), 260, 400)
            is(name .. ", moved by hand: " .. one[1] .. " " .. one[2], math.abs(x - one[3]) < 0.1 and math.abs(y - one[2]) < 0.1, true)
            ns.setBarShape("three")
            is(name .. ", and as it was", math.abs(corner(system(12, 0), 260, 400) - one[1]) < 0.1, true)
        end
        -- Whoever has the bars there already: once, at the next login.
        readPlaces("classic")
        for _, taken in ipairs({0, 45.8, 65.8}) do
            system(12, 0).anchorInfo = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = UW - 277.4 - taken, offsetY = -211}
            SlideUIProfiles.questsLevel = nil
            ns.nameLayout()
            free("at the next login from " .. taken, "classic")
            level("at the next login from " .. taken, "classic")
        end
        SlideUIProfiles.barsKept = nil
        readPlaces("three")
    end)
end

-- The interface size you choose in the game after the setup is yours: another character or specialization doesn't take it back.
do
    local height = UIParent.GetHeight
    UIParent.GetHeight = function() return 768 / tonumber(W.cvars.uiScale) end
    SlideUIProfiles.before, W.cvars.uiScale, W.cvars.useUiScale = nil, "0.71", "0"
    ns.takeLook()
    is("the setup sets the size", W.cvars.uiScale .. " " .. W.cvars.useUiScale, "0.8 1")
    W.cvars.uiScale = "0.71"
    is("a reload that lost it", ns.hasLook(), false)
    ns.takeLook()
    is("sets it once more", W.cvars.uiScale, "0.8")
    W.cvars.uiScale = "1"
    W.layouts.activeLayout = 1
    is("another specialization has another layout", ns.hasLook(), false)
    ns.takeLook()
    is("it gets ours, and your size stays", tostring(ns.hasLook()) .. " " .. W.cvars.uiScale, "true 1")
    UIParent.GetHeight = height
end

-- Small letters start larger on a low screen, once, and never where somebody has chosen a size.
do
    local function letters(high, own)
        PH, W.layouts = high, {activeLayout = 1, layouts = {}}
        ns.saved.partyText, ns.saved.enemiesText, ns.saved.countdownText = 1, own or 1, 1
        ns.takeLook()
        return ("%.2f %.2f %.2f"):format(ns.saved.partyText, ns.saved.enemiesText, ns.saved.countdownText)
    end
    is("letters at 768", letters(768), "1.25 1.25 1.00")
    is("letters at 900", letters(900), "1.05 1.05 1.00")
    is("letters at 1080", letters(1080), "1.00 1.00 1.00")
    is("letters at 1440", letters(1440), "1.00 1.00 1.00")
    is("your own size stays", letters(768, 1.1), "1.25 1.10 1.00")
    ns.saved.partyText = 1
    ns.takeLook()
    is("nothing for whoever has the layout already", ns.saved.partyText, 1)
end
print(bad == 0 and "ok screens" or "")
