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
geterrorhandler = function() return function(text) print("FAIL screens " .. tostring(text)) end end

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
            all[#all + 1] = {system = system, systemIndex = index, anchorInfo = {relativeTo = "none"}, settings = {}}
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
local PARTS = {[8] = {"Chat", 389, 120}, [13] = {"Menu", 250, 30}, [14] = {"Bags", 30, 160}, [12] = {"Quests", 235, 300}, [23] = {"Damage meter", 280, 150}, [6] = {"Their defensives on you", 110, 36}}
local places = {}
for _, one in ipairs(W.layouts.layouts[1].systems) do
    local part = PARTS[one.system]
    if part and one.anchorInfo.relativeTo == "UIParent" and (one.system ~= 6 or one.systemIndex == 3) then
        places[part[1]] = {one.anchorInfo, part[2], part[3]}
    end
end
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
    local at, wide, high = unpack(places[name])
    local function share(point)
        return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("TOP") and 1 or point:find("BOTTOM") and 0 or 0.5
    end
    local x, y = share(at.relativePoint)
    local across, up = share(at.point)
    return x * UW + at.offsetX - across * wide, y * UH + at.offsetY - up * high, wide, high
end

local function onScreen(o)
    local x, y, w, h = rect(o)
    return x > -0.5 and y > -0.5 and x + w < UW + 0.5 and y + h < UH + 0.5
end
local function lies(a, b)
    return math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1]) > 1 and math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2]) > 1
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
local OPEN = {["raid Their defensives on you"] = true, ["versus Damage meter"] = true, ["focus Damage meter"] = true, ["target Quests"] = true, ["buffs Chat"] = true, ["pvp petheld raid"] = true}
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
    local chat, _, wide = placeOf("Chat")
    local bags, low, across = placeOf("Bags")
    is(name .. ", the bags stand above the chat", W.forever or bags >= chat and bags + across <= chat + wide and low >= 178, true)
    is(name .. ", the menu at the bottom edge", select(2, placeOf("Menu")) < 20, true)
end

-- What the game has and we stand on, with the reason. Everything else is a mistake, here and at 2560x1440.
local MAY = {
    ["raid Bags"] = true, ["say Bags"] = true, ["party Bags"] = true, -- the bag bar gives way: battle.lua, and below
    ["enemies Quests"] = true, ["versus Quests"] = true, -- the game has none in arenas, and we hide them in battlegrounds
    ["party Their defensives on you"] = true, -- icons for a moment, beside the third of the team
}
local function besideGame(name)
    ns.setUnlocked(true)
    for _, place in ipairs(PLACES) do
        local all, keys = shownAt(place)
        for _, key in ipairs(keys) do
            for part in pairs(places) do
                local pair = key .. " " .. part
                if key ~= "chat" and not MAY[pair] and not (OPEN[pair] and US == 1) and lies(all[key], {placeOf(part)}) then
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
    local bags
    for _, name in ipairs({"Chat", "Menu", "Bags", "Quests", "Damage meter", "Their defensives on you"}) do
        if places[name] then
            local x, y, w, h = placeOf(name)
            local box = CreateFrame("Frame", nil, UIParent)
            box:SetSize(w, h)
            box:SetPoint("BOTTOMLEFT", x, y)
            box:SetFrameStrata("BACKGROUND")
            bags = name == "Bags" and box or bags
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
        bags:SetShown(place ~= "pvp") -- it gives way there
        svg(file .. place .. ".svg", K)
    end
    ns.select(nil)
    ns.setUnlocked(false)
    SlashCmdList.SLIDEUI("")
    ns.openPage("look")
    svg(file .. "settings.svg", K)
    SlideUIWindow:Hide()
    W.names.party1, W.names.party2 = "Ann", "Bo"
    ns.setPreview(true)
    bags:Hide()
    svg(file .. "preview.svg", K)
    bags:Show()
    ns.setPreview(false)
    ns.ask({title = ns.NAME, line = "Welcome, Tessa", list = {{"Details", 1, on = true}}, listName = "Choose which addons stay on", action = {"Start"}, other = {"Not now"}})
    for _ = 1, 40 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    SlideUIStage:SetAlpha(1)
    SlideUIStage:SetScale(1) -- it hangs on nobody in the game, but on UIParent here
    svg(file .. "setup.svg", K)
    return
end

through(OURS, look)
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
for _, scale in ipairs(SCALES) do
    for _, size in ipairs(SCREENS) do
        through({size[1], size[2], scale}, function(name)
            look(name)
            windows(name)
            gameParts(name)
            besideGame(name)
            if os.getenv("TELL") then
                ns.setPreview(true)
                local all = smallest()
                print(("%s: %s, %s, %s"):format(name, all[1][2], all[2][2], all[3][2]))
                ns.setPreview(false)
            end
        end)
    end
end
through(OURS, function() end)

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
