-- Another character with the same settings: old addons on, another layout. Then the next ones by themselves.
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "setup " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL setup " .. tostring(text)) end end
local me, spec, reloads = "Player-1-A", 1, 0
UnitGUID = function() return me end
C_SpecializationInfo.GetSpecialization = function() return spec end
GAMERELOAD = function() reloads = reloads + 1 end
local on, all = {}, {}
C_AddOns.GetAddOnEnableState = function(name, who)
    if who then return on[who] and on[who][name] and 2 or 0 end
    for _, list in pairs(on) do if list[name] then return 1 end end
    return 0
end
C_AddOns.DisableAddOn = function(name, who)
    for id, list in pairs(on) do if not who or id == who then list[name] = nil end end
end
C_AddOns.EnableAddOn = function(name, who)
    for id, list in pairs(on) do if not who or id == who then list[name] = true end end
end
C_AddOns.GetNumAddOns = function() return 7 end
C_AddOns.GetAddOnName = function(i) return ({"ArenaCoach", "BetterBlizzFrames", "Details", "Details_Streamer", "SlideUI", "SharedMediaAdditionalFonts", "Zygor"})[i] end
W.deps.Zygor, W.deps.ArenaCoach = {"SharedMediaAdditionalFonts"}, {"Zygor"}
local function character(id)
    me = id
    on[id] = on[id] or {BetterBlizzFrames = true, Details = true, Zygor = true, SharedMediaAdditionalFonts = true, ArenaCoach = true, SlideUI = true, Details_Streamer = true}
    W.layouts.activeLayout = 1
end
local function active()
    local i = W.layouts.activeLayout
    return i > 3 and W.layouts.layouts[i - 3].layoutName or "the game's"
end
UIParent.GetHeight = function() return 768 / tonumber(W.cvars.uiScale or 0.64) end
W.cvars.uiScale, W.cvars.useUiScale = "0.64", "0"
W.layouts = {activeLayout = 1, layouts = {{layoutName = "Mine", layoutType = 1, systems = {}}, {layoutName = "Only here", layoutType = 2, systems = {}}}}
SlideUISettings = {welcomed = true, modules = {units = true, actionbars = true, meter = true}}
for _, module in ipairs(ns.modules()) do module.start = nil end
local function respec()
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnEvent
        if call and debug.getinfo(call).source:find("/Suite.lua") then call(o, "PLAYER_SPECIALIZATION_CHANGED", "player") end
    end
end
-- One window by itself as a picture, two seconds after it came up.
local function picture(frame, name)
    for _ = 1, 40 do if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, 0.05) end end
    local hidden, alpha, scale = {}, frame.alpha, frame.scale
    for _, o in ipairs(allobjs) do
        if o ~= frame and o.shown ~= false and (o.parent == UIParent or o == SlideUIStage or o.strata == "TOOLTIP" and o.parent == SlideUIStage) then o.shown = false hidden[#hidden + 1] = o end
    end
    frame:SetAlpha(1)
    if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. name .. ".svg", 1.3) else checkPicture(name) end
    frame.alpha = alpha
    for _, o in ipairs(hidden) do o.shown = true end
end
character("Player-1-B") character("Player-1-C") character("Player-1-A")
fire("PLAYER_LOGIN")
is("asks", (finds("Quick start") or finds("Start")) ~= nil and finds("3 addons") ~= nil, true) -- the plugin counts with its addon, Zygor and what nothing of ours replaces stay by themselves
is("nothing before the answer", on[me].Details and active() == "the game's", true)
is("the name instead of a title", SlideUIStage.brand.shown and not SlideUIStage.title.shown and not SlideUIStage.stroke.shown, true)
picture(SlideUIStage, "setup")
if os.getenv("SHOTS") then
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show)
    picture(SlideUIStage, "setuplist")
end
if not os.getenv("SHOTS") then SlideUIStage.show.scripts.OnClick(SlideUIStage.show) end
is("what we replace says so", finds("Slide UI replaces these. Tick one to keep it, then that part of Slide UI goes off") ~= nil and finds("Damage meter") ~= nil, true)
click("Details")
is("it can stay, and says what goes off", finds("instead of Damage meter") ~= nil and finds("2 addons") ~= nil, true)
click("Details")
click("Zygor")
is("counts along", finds("4 addons") ~= nil, true)
click("Zygor")
is("and back", finds("3 addons") ~= nil, true)
click("ArenaCoach")
click("For all my characters") -- off
click(finds("Quick start") and "Quick start" or "Start")
SlideUIStage:Hide()
is("addons off", not on[me].BetterBlizzFrames and not on[me].Details and not on[me].Details_Streamer and not on[me].ArenaCoach, true)
is("the chosen one stays, with what it needs", on[me].Zygor and on[me].SharedMediaAdditionalFonts and on[me].SlideUI, true)
is("not on other characters", on["Player-1-B"].Details, true)
is("its layout is used", active(), "Slide UI")
is("before those of one character", W.layouts.layouts[2].layoutName .. W.layouts.layouts[3].layoutName, "Slide UIOnly here")
local bar, chat = unpack(W.layouts.layouts[2].systems)
is("bar in its place", bar.anchorInfo.relativeTo .. bar.anchorInfo.offsetX .. " " .. bar.settings[2].value, "UIParent0 3")
is("unknown settings stay", bar.settings[3].value, 7)
is("place without a number", chat.anchorInfo.relativePoint, "BOTTOMLEFT")
is("no longer the game's place", bar.isInDefaultPosition == false and bar.anchorInfo2 == nil, true)
is("scale", W.cvars.uiScale .. W.cvars.useUiScale, "0.81")
is("one reload", reloads, 1)
ns.setUp()
SlideUIStage.scripts.OnEvent(SlideUIStage, "PLAYER_REGEN_DISABLED")
W.combat = true
is("no question in a fight", ns.ask({}), nil)
W.combat = false
is("asks once", finds("Not now"), nil)
on[me].Zygor, on["Player-1-C"].Zygor, on["Player-1-C"].SlideUI = nil, nil, nil
SlideUI_Open() ns.openPage("about")
W.combat = true click("Start") is("not in a fight", SlideUIWindow.shown and not SlideUIStage.shown, true)
W.combat = false click("Start") is("the settings make room", SlideUIWindow.shown, false)
SlideUIStage.show.scripts.OnClick(SlideUIStage.show)
is("again whenever you ask", (finds("Quick start") or finds("Start")) ~= nil and finds("Zygor") ~= nil, true)
is("what is off can be chosen too", finds("ArenaCoach") ~= nil, true)
is("what we replace too", finds("Details") ~= nil and finds("instead of Damage meter") == nil, true)
is("none goes off, so nothing about it", finds("switched off"), nil)
click(finds("Quick start") and "Quick start" or "Start")
SlideUIStage:Hide()
is("a chosen one comes on", on[me].Zygor, true)
is("and on all characters", on["Player-1-C"].Zygor, true)
is("this one too", on["Player-1-C"].SlideUI, true)
ns.setUp() -- as after the reload
for _, o in ipairs(allobjs) do if o.text and o.text:find("^All set") then picture(o.parent, "ready") end end
do
    local up, begun, show = SlideUICard, 0, ns.showPreview
    ns.showPreview = function() begun = begun + 1 end
    for _ = 1, 400 do up.scripts.OnUpdate(up, 0.05) end
    is("the card stays until it is used", up.shown and up:GetAlpha(), 1)
    click("Preview")
    is("one click to the made-up fight, and the card is gone", begun == 1 and not up.shown, true)
    up:Show()
    up.scripts.OnEvent(up, "PLAYER_REGEN_DISABLED")
    is("never in the way of a real one", up.shown, false)
    is("Esc closes it", tContains(UISpecialFrames, "SlideUICard"), true)
    ns.showPreview = show
end
reloads = 1
spec, W.layouts.activeLayout = 2, 1
respec()
is("another specialization by itself", active() .. reloads, "Slide UI1")
W.layouts.activeLayout = 4
respec()
is("your own choice stays", active(), "Mine")
character("Player-1-B")
SlideUIProfiles.ready = nil
ns.setUp()
click(finds("Quick start") and "Quick start" or "Start")
SlideUIStage:Hide()
is("the bars it needs", tostring(W.toggles[1]) .. tostring(W.toggles[2]) .. tostring(W.toggles[5]) .. tostring(W.toggles[6]), "truetruefalsetrue")
is("all characters", on["Player-1-C"].Details, nil)
is("only once in the list", #W.layouts.layouts, 3)
reloads = 0
character("Player-1-C")
W.toggles = {true, false, false, false, false, true, false}
on[me].ArenaCoach, on["Player-1-B"].ArenaCoach = nil, nil
local function cards() local n = 0 for _, o in ipairs(allobjs) do if o.text == "/slide" then n = n + 1 end end return n end
SlideUIProfiles.ready = nil
local seen = cards()
ns.setUp()
is("for the others only what is left", finds("Settings") ~= nil and finds("Choose which addons stay on") == nil and finds("For all my characters") == nil, true)
if os.getenv("O") then for _, o in ipairs(allobjs) do if o.parent == UIParent and o ~= SlideUIStage then o.shown = false end end for _, o in ipairs(allobjs) do if o.scripts.OnUpdate and debug.getinfo(o.scripts.OnUpdate).source:find("Theme.lua") then o.scripts.OnUpdate(o, 1) end end svg(os.getenv("O") .. "next.svg", 1.5) end
is("one click on every character", (finds("Quick start") or finds("Start")) ~= nil and active() == "the game's" and not W.toggles[2], true)
is("not told before it is true", cards() - seen, 0)
click(finds("Quick start") and "Quick start" or "Start")
SlideUIStage:Hide()
is("all there before the reload", active() .. tostring(W.toggles[2]) .. tostring(W.toggles[4]) .. reloads, "Slide UItruefalse1")
W.layouts.activeLayout = 1
ns.setUp()
is("the game was too slow: once more", finds("Almost there") ~= nil and cards() - seen, 0)
click("Reload")
SlideUIStage:Hide()
ns.setUp()
is("now it is told", active() .. (cards() - seen), "Slide UI1")
ns.setUp()
is("once", cards() - seen, 1)
SlideUIProfiles.setUp[me] = {yes = true, fits = true, asked = {}, looks = {[ns.lookSlot()] = true}}
W.layouts.activeLayout = 1
ns.setUp()
is("set up without a click before: asked after all", (finds("Quick start") or finds("Start")) ~= nil, true)
click(finds("Quick start") and "Quick start" or "Start")
SlideUIStage:Hide()
ns.setUp()
W.layouts.activeLayout = 4
ns.setUp()
is("a layout you choose later stays", (finds("Quick start") or finds("Start")) == nil and active(), "Mine")
W.layouts.activeLayout = 5
ns.leaveLook()
is("back to the layout from before", active() .. W.cvars.uiScale, "the game's0.64")
SlideUIProfiles.setUp = nil
ns.setUp()
click("Not now")
ns.setUp()
spec = 3
ns.setUp()
is("left alone", finds("Not now") == nil and active(), "the game's")
W.layouts = {activeLayout = 4, layouts = {{layoutName = "Kill Window", layoutType = 1, systems = {}}}}
ns.setUp()
is("its old name goes", active(), "Slide UI")
W.layouts = {activeLayout = 1, layouts = {}}
for i = 1, 10 do W.layouts.layouts[i] = {layoutName = "L" .. i, layoutType = i > 5 and 2 or 1, systems = {}} end
ns.takeLook()
is("never one too many", #W.layouts.layouts, 10)
-- SkillCapped hides the whole interface to greet a new character.
do
    local hidden, own = CreateFrame("Frame"), UIParent.GetParent
    hidden:Hide()
    SkillCappedTutorial = CreateFrame("Frame")
    SkillCappedTutorial:Show()
    UIParent:SetParent(hidden)
    UIParent.GetParent = function() return UIParent.parent end
    Minimap:Hide()
    W.combat = true
    ns.makeRoom()
    is("SkillCapped: not in fights", UIParent.parent == hidden, true)
    W.combat = false
    ns.makeRoom()
    is("SkillCapped makes room", UIParent.parent == nil and Minimap.shown and not SkillCappedTutorial.shown, true)
    UIParent.GetParent, SkillCappedTutorial = own, nil
end
-- A brand new character has every addon on, although the choice was made for all.
do
    SlideUIStage:Hide()
    SlideUIProfiles.ready, SlideUIProfiles.setUp = nil, nil
    SlideUIProfiles.everywhere = {BetterBlizzFrames = true, Details = true, Details_Streamer = true, SharedMediaAdditionalFonts = true, ArenaCoach = true}
    W.layouts = {activeLayout = 1, layouts = {}}
    character("Player-1-N")
    on[me].Zygor = nil
    ns.setUp()
    is("new: the short window", finds("Settings") ~= nil and finds("Choose which addons stay on") == nil, true)
    click(finds("Quick start") and "Quick start" or "Start")
    SlideUIStage:Hide()
    is("new: the same goes off", on[me].Details or on[me].BetterBlizzFrames or on[me].ArenaCoach, nil)
    SlideUIProfiles.ready = nil
    SlideUIProfiles.everywhere.Details = nil
    character("Player-1-O")
    ns.setUp()
    is("new: an unknown one is asked about", finds("Choose which addons stay on") ~= nil, true)
    SlideUIStage:Hide()
end
-- The very first login: an intro runs, the question waits for its end and then stands alone.
do
    local stopped = 0
    CinematicFrame, StopCinematic = CreateFrame("Frame"), function() stopped = stopped + 1 end
    CinematicFrame.isRealCinematic = true
    CinematicFrame:Show()
    W.alone = false
    character("Player-1-P")
    ns.startModules()
    is("film: not asked yet", SlideUIStage.shown, false)
    is("film: nothing else is seen", UIParent.alpha, 0)
    for _ = 1, 25 do tick(0.1) end
    is("film: skipped", stopped > 0 and not SlideUIStage.shown, true)
    CinematicFrame:Hide()
    tick(0.1)
    is("film over: asked, alone", SlideUIStage.shown and W.alone and UIParent.alpha, 1)
    CinematicFrame:Show()
    tick(0.1)
    is("a late film: away", SlideUIStage.shown, false)
    CinematicFrame:Hide()
    tick(0.1)
    is("and back", SlideUIStage.shown and W.alone, true)
    SlideUIStage.scripts.OnKeyDown(SlideUIStage, "ESCAPE")
    is("Esc brings everything back", not SlideUIStage.shown and not W.alone, true)
    tick(0.1)
    is("and does not ask again at once", SlideUIStage.shown, false)
    ns.setUp()
    click("Not now")
    is("Not now too", not SlideUIStage.shown and not W.alone, true)
    CinematicFrame, StopCinematic = nil, nil
end
-- Just installed: whatever closes the question without an answer only puts it off. An answer counts for good.
do
    local function login()
        SlideUIStage:Hide()
        ns.startModules()
        return SlideUIStage.shown and finds("Only some parts") ~= nil
    end
    local function fight(on)
        if on then SlideUIStage.scripts.OnEvent(SlideUIStage, "PLAYER_REGEN_DISABLED") end
        W.combat = on
        if not on then SlideUIStage.scripts.OnEvent(SlideUIStage, "PLAYER_REGEN_ENABLED") end
    end
    local function fresh(who)
        SlideUIStage:Hide()
        SlideUIProfiles.ready, SlideUIProfiles.setUp, SlideUIProfiles.everywhere = nil, nil, nil
        ns.saved.welcomed, ns.saved.modules = nil, {}
        W.layouts = {activeLayout = 1, layouts = {}}
        character(who)
    end
    fresh("Player-1-S")
    is("fresh: asked", login(), true)
    SlideUIStage.scripts.OnKeyDown(SlideUIStage, "ESCAPE")
    is("fresh: Esc closes it", SlideUIStage.shown, false)
    is("fresh: Esc, and asked again at the next login", login(), true)
    fight(true)
    is("fresh: away for a fight", SlideUIStage.shown, false)
    is("fresh: with the interface back", W.alone, false)
    fight(false)
    is("fresh: back after the fight", SlideUIStage.shown and W.alone and finds("Only some parts") ~= nil, true)
    fight(true)
    W.combat = false
    is("fresh: a fight, and asked again at the next login", login(), true)
    click("Only some parts")
    is("fresh: chosen myself, the settings", SlideUIWindow.shown and not SlideUIStage.shown, true)
    SlideUIWindow:Hide()
    is("fresh: answered, so never again", login(), false)
    fight(true) fight(false)
    is("fresh: nor after a fight", finds("Only some parts"), nil)
    -- Set up, then asked for again by hand and closed: that is no answer, so nothing is forgotten.
    fresh("Player-1-R")
    login() click(finds("Quick start") and "Quick start" or "Start") SlideUIStage:Hide()
    SlideUIProfiles.ready = nil
    is("set up: quiet at the next login", login() or SlideUIStage.shown, false)
    local note = SlideUIProfiles.setUp["Player-1-R"]
    ns.setUp(true)
    is("by hand: asked again", SlideUIStage.shown, true)
    SlideUIStage.scripts.OnKeyDown(SlideUIStage, "ESCAPE")
    is("by hand and closed: still set up", SlideUIProfiles.setUp["Player-1-R"] == note and note.yes, true)
    ns.setUp()
    is("and quiet at the next login", SlideUIStage.shown, false)
    ns.setUp(true) click("Not now")
    is("Not now neither", SlideUIProfiles.setUp["Player-1-R"] == note and not note.no, true)
    SlideUIProfiles.setUp["Player-1-R"] = {asked = {}, looks = {}}
    ns.setUp()
    is("a note lost before comes back", SlideUIStage.shown == false and SlideUIProfiles.setUp["Player-1-R"].yes, true)
    -- Seen for the first time, but the layout is there already and an addon that stays is on: Not now counts all the same.
    character("Player-1-Q")
    SlideUIProfiles.barsBefore["Player-1-Q"] = nil
    ns.setUp()
    if SlideUIStage.shown then
        click("Not now")
        ns.setUp()
        is("Not now is an answer for good", SlideUIStage.shown, false)
    else
        is("Not now is an answer for good: asked at all", false, true)
    end
    fresh("Player-1-T")
    login()
    if not ns.forever then
        local function kinds()
            local on = {}
            for _, kind in ipairs({"setup", "defend", "kick", "peel", "tranq", "cleanse"}) do on[#on + 1] = ns.db[kind] and kind or nil end
            return table.concat(on, " ")
        end
        click(finds("Quick start") and "Quick start" or "Start")
        is("alerts: the important ones are on for somebody new", ns.isOn("procs") and ns.isOn("calls") and kinds(), "setup defend")
        fresh("Player-1-T") ns.saved.kick, ns.saved.tranq, ns.saved.defend = true, true, false login() click(finds("Quick start") and "Quick start" or "Start")
        is("alerts: what you set yourself stays", kinds(), "setup kick tranq")
        ns.saved.kick, ns.saved.defend = false, true
        ns.saved.peel, ns.saved.tranq, ns.saved.cleanse = false, false, false
        fresh("Player-1-T") login()
    end
    click(finds("Quick start") and "Quick start" or "Start")
    fight(true) fight(false)
    is("fresh: set up, no fight brings it back", SlideUIStage.shown, false)
    is("fresh: set up, everything is on", ns.isOn("units") and ns.isOn("actionbars") and not login(), true)
end
-- Bars and fading are chosen in the first window, in pictures that move under the mouse.
do
    local function stand(index)
        local values
        for _, layout in ipairs(W.layouts.layouts) do
            if layout.layoutName == "Slide UI" then
                for _, system in ipairs(layout.systems) do
                    if system.system == 0 and system.systemIndex == index then
                        values = {}
                        for _, setting in ipairs(system.settings) do values[setting.setting] = setting.value end
                        return values[1] .. "x" .. values[2] / values[1], system.anchorInfo
                    end
                end
            end
        end
    end
    local function toggles() local t = "" for i = 1, 4 do t = t .. (W.toggles[i] and "1" or "0") end return t end
    local function new(before)
        SlideUIStage:Hide()
        SlideUIProfiles.ready, SlideUIProfiles.setUp, SlideUIProfiles.everywhere, SlideUIProfiles.bars, SlideUIProfiles.barsKept, SlideUIProfiles.barsBefore = nil, nil, nil, nil, nil, nil
        ns.saved.welcomed, ns.saved.modules, ns.saved.fadeWhen, ns.saved.fadeMultiBarLeft = nil, {}, ns.DEFAULTS.fadeWhen, 1
        ns.saved.setup, ns.saved.defend, ns.saved.kick, ns.saved.peel, ns.saved.tranq, ns.saved.cleanse = true, true, false, false, false, false
        W.layouts, W.toggles = {activeLayout = 1, layouts = {}}, before
        character("Player-1-V")
        ns.welcome(function() end)
    end
    local function chosen(row) for i, tile in ipairs(SlideUIStage.choices[row].tiles) do if tile.shown and tile.tick.shown then return tile.label.text end end end
    -- From the first page through all the questions and back.
    local function walk()
        new({true, false, false, false, false, true, false})
        local many, seen = #SlideUIStage.asks.choices, {}
        is("steps: first only two buttons, no question", finds("Quick start") ~= nil and finds("Customize") ~= nil and finds("Standard") == nil and finds("Next") == nil and finds("Back"), nil)
        click("Customize")
        for i = 1, many do
            seen[i] = SlideUIStage.title.text
            is("steps: " .. seen[i] .. " says what it does", #SlideUIStage.line.text > 10 and finds("Back") ~= nil and finds("Quick start") == nil and finds("For all my characters"), nil)
            is("steps: goes on, the last one starts", (finds("Next") ~= nil) == (i < many) and (finds("Start") ~= nil) == (i == many), true)
            if i < many then click("Next") end
        end
        is("steps: one after the other", table.concat(seen, ", "), "Action bars, How much you see" .. (ns.forever and "" or ", Combat alerts"))
        for _ = 1, many do click("Back") end
        is("steps: and back to the first page", finds("Quick start") ~= nil and SlideUIStage.brand.shown and finds("Back"), nil)
        click("Customize") click("12-button mouse")
        is("steps: the small picture follows", SlideUIStage.now().bars, "mouse")
        for _ = 2, many do click("Next") end
        click("Start") SlideUIStage:Hide()
        is("steps: chosen on the way, kept at the end", ns.barShape(), "mouse")
    end
    local function again() SlideUIStage:Hide() ns.setUp(true) end
    local press = click
    -- Each question has its own page, so first there.
    local function click(word)
        for i, choice in ipairs(SlideUIStage.asks.choices) do
            for _, one in ipairs(choice.list or {}) do
                if one[1] == word then
                    SlideUIStage.turn(i)
                    return press(word)
                end
            end
        end
        press(word)
    end
    local function go() SlideUIStage.turn(0) press("Quick start") SlideUIStage:Hide() end
    -- Rows alone are only there for whoever has them from before.
    local function rowsOnly() SlideUIStage:Hide() ns.setBarShape("three") again() go() end
    local rows = {}
    new({true, false, false, false, false, true, false})
    local function bare(yes) W.bare = yes end
    local barBare = ns.barBare
    walk()
    new({true, false, false, false, false, true, false})
    ns.barBare = function(name) if (name == "MultiBarRight" or name == "MultiBarLeft") and W.sideBare then return true elseif W.bare ~= nil and name == "MultiBarBottomRight" then return W.bare end return barBare(name) end
    W.sideBare = true
    is("bars: the classic ones are chosen, and nothing fades", chosen(1) .. ", " .. ns.saved.fadeWhen, "Standard, never")
    go()
    is("three rows, and the fourth and fifth bar on", ns.barShape() .. toggles(), "classic1111")
    local _, other = stand(5)
    is("the fifth beside the fourth", other.point .. other.offsetX, "RIGHT-41.8")
    local how, at = stand(4)
    is("upright at the right edge", how .. at.point .. at.relativeTo .. at.offsetX, "1x12RIGHTUIParent-4")
    is("all of them can be seen from the start", ns.saved.fadeMultiBarRight + ns.saved.fadeMultiBarLeft, 2)
    is("what stands at the edge makes room", ns.edgeTaken(), 65.8)
    again() is("chosen again", chosen(1), "Standard") is("rows alone are no longer offered", finds("Three rows"), nil) rowsOnly()
    is("three rows: the edge is free again", ns.barShape() .. toggles() .. ns.edgeTaken() * 10 .. ns.saved.fadeMultiBarRight, "three110001")
    again() click("Standard") go()
    is("and back", ns.barShape() .. toggles() .. ns.edgeTaken() * 10 .. ns.saved.fadeMultiBarRight, "classic11116581")
    ns.saved.fadeMultiBarLeft, ns.saved.fadeMultiBarRight = 0, 0
    rowsOnly() again() click("Standard") go()
    is("hidden by hand: so it comes back", ns.saved.fadeMultiBarLeft + ns.saved.fadeMultiBarRight, 0)
    ns.saved.fadeMultiBarLeft, ns.saved.fadeMultiBarRight = 1, 1
    W.sideBare = nil
    new({true, false, false, false, false, true, false})
    rowsOnly()
    for i = 1, 3 do local how, at = stand(i) rows[i] = how .. " " .. math.floor(at.offsetY) end
    is("three rows of twelve, one above the other", table.concat(rows, ", "), "1x12 48, 1x12 86, 1x12 124")
    is("only what you need is on", toggles(), "1100")
    is("it knows what stands", ns.barShape(), "three")
    is("the fifth bar is no longer hidden", ns.saved.fadeMultiBarLeft, 1)
    is("two rows are no longer offered", finds("Two rows"), nil)
    for old, name in pairs({three = "Three rows", two = "Two rows", modern = "Two rows and one", sides = "Two rows and two"}) do
        SlideUIStage:Hide()
        ns.setBarShape(old)
        SlideUIProfiles.ready = nil
        ns.setUp(true) SlideUIStage.turn(1) is("whoever has them keeps them: " .. old, chosen(1), name) SlideUIStage:Hide()
        is("and nothing changes: " .. old, ns.barShape(), old)
    end
    again() click("12-button mouse") go()
    is("blocks for the mouse, all five bars", ns.barShape() .. toggles() .. stand(1) .. " " .. stand(3), "mouse11112x4 4x3")
    is("Shift and Ctrl beside it", stand(4), "3x4")
    is("only the last block waits for the mouse", ns.saved.fadeMultiBarLeft .. ns.saved.fadeMultiBarRight, "01")
    ns.saved.fadeMultiBarLeft = 1
    again() go()
    is("seen by hand: the setup leaves it", ns.barShape() .. ns.saved.fadeMultiBarLeft, "mouse1")
    again() click("Standard") go() again() click("12-button mouse") go()
    is("and it comes back the way it was", ns.barShape() .. ns.saved.fadeMultiBarLeft, "mouse1")
    new({true, false, false, false, false, true, false})
    click("12-button mouse") click("Show all") go()
    is("nothing hides: the last block neither", ns.barShape() .. ns.saved.fadeMultiBarLeft .. ns.viewNow(), "mouse1all")
    ns.saved.fadeMultiBarLeft = 0
    again() go()
    is("hidden by hand: it stays hidden", ns.saved.fadeMultiBarLeft, 0)
    new({true, false, false, false, false, true, false}) ns.setView("balanced")
    again() click("12-button mouse") go()
    is("the last block waits again", ns.barShape() .. ns.saved.fadeMultiBarLeft, "mouse0")
    ns.saved.fadeMultiBarLeft = 1
    -- A bar you hide is still seen in the pictures of your order, faint, and in full where you would get it back.
    local function faint() -- the parts of the small screen and of the pictures below it that are faint
        local tiles, mini = 0, 0
        for _, o in ipairs(allobjs) do
            if visible(o) and math.abs((o.alpha or 1) - ns.FAINT) < 0.01 then
                if o.bar then tiles = tiles + 1 elseif o.kind == "Frame" and o.parent and o.parent.parent and o.points and not o.text and #(o.children or {}) == 0 then mini = mini + 1 end
            end
        end
        return tiles, mini
    end
    again() SlideUIStage.turn(1) for _ = 1, 60 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    is("nothing hidden, nothing faint", faint(), 0)
    ns.saved.fadeMultiBarLeft = 0
    again() SlideUIStage.turn(1) for _ = 1, 60 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    is("the block you hide is faint in its picture", faint(), 1)
    picture(SlideUIStage, "setupblocks")
    SlideUIStage:Hide() ns.saved.fadeMultiBarLeft = 1
    for _, system in ipairs(W.layouts.layouts[1].systems) do if system.system == 0 and system.systemIndex == 1 then system.settings[5].value = 10 end end
    ns.setOn("blocks", true)
    again()
    is("moved by hand: that is chosen, as your own", chosen(1), "My own")
    do
        local tiles, inside, last = SlideUIStage.choices[1].tiles, true, nil
        local left, _, wide = rect(SlideUIStage)
        for i = 1, #SlideUIStage.asks.choices[1].list do
            local x, _, w = rect(tiles[i])
            inside, last = inside and tiles[i].shown and x >= left + 32 and x + w <= left + wide - 32 and (not last or x >= last + 6) and w >= 0.8 * 126, x + w
        end
        is("all cards beside each other, all inside", inside and #SlideUIStage.asks.choices[1].list >= 3, true)
    end
    rowsOnly()
    is("rows switch the blocks off", ns.barShape() .. tostring(ns.isOn("blocks")), "threefalse")
    again() click("My own") go()
    is("and your own comes back as it was", ns.barShape() .. tostring(ns.isOn("blocks")) .. W.layouts.layouts[1].systems[1].settings[5].value, "owntrue10")
    again() go()
    is("no other choice, nothing changes", ns.barShape() .. tostring(ns.isOn("blocks")), "owntrue")
    ns.setOn("blocks", false)
    new({true, true, true, true, false, true, false})
    rowsOnly()
    is("bars you had on stay, beside the rows", toggles() .. stand(4) .. " " .. stand(5), "11113x4 3x4")
    new({true, false, false, false, false, true, false})
    -- The blocks of twelve belong to their layout: they don't come with a profile, and go in all of them with the layout.
    do
        rowsOnly()
        local function came(blocks)
            local new = ns.readProfile("SLIDE1:" .. C_EncodingUtil.SerializeCBOR({modules = {blocks = blocks, fps = false}, blockMainActionBar = 4, blocksWay = "rows"}))
            return tostring(new.modules.blocks) .. tostring(new.modules.fps) .. new.blockMainActionBar .. new.blocksWay
        end
        local other = {modules = {blocks = true}, blockMainActionBar = 3}
        SlideUIProfiles.list.Other = other
        is("rows stay rows with a profile of somebody with blocks", came(true), "falsefalse1columns")
        ns.setBarShape("mouse")
        is("blocks stay blocks with one of somebody with rows", came(nil) .. ns.barShape(), "truefalse1columnsmouse")
        is("from blocks to blocks their order comes along", came(true), "truefalse4rows")
        ns.setBarShape("three")
        is("another profile follows the layout", tostring(other.modules.blocks) .. tostring(ns.isOn("blocks")), "falsefalse")
        ns.setBarShape("mouse")
        is("and back, with the order", tostring(other.modules.blocks) .. other.blockMainActionBar, "true1")
        SlideUIProfiles.list.Other = nil
    end
    new({true, false, false, false, false, true, false})
    -- "Classic" was two rows once.
    rowsOnly()
    ns.setBarShape("sides")
    SlideUIProfiles.bars, SlideUIProfiles.barsKept, SlideUIProfiles.classicThree = "classic", {classic = {systems = {}}}, nil
    ns.nameLayout()
    is("whoever had the classic one with two rows keeps it", ns.barShape() .. tostring(SlideUIProfiles.barsKept.classic) .. type(SlideUIProfiles.barsKept.sides), "sidesniltable")
    ns.nameLayout()
    is("only once", ns.barShape(), "sides")
    -- Up to 0.8.2 some parts of the game stood on others. The update puts them aside once, and nothing that you have moved.
    do
        local keep, presets = SlideUIProfiles.bagsLeft, EditModePresetLayoutManager.GetCopyOfPresetLayouts
        EditModePresetLayoutManager.GetCopyOfPresetLayouts = function() -- with everything the game has
            local list = {}
            for i = 1, 3 do
                list[i] = {layoutName = "Game " .. i, layoutType = 0, systems = {}}
                for system = 0, 28 do
                    for index = 0, 13 do table.insert(list[i].systems, {system = system, systemIndex = index, anchorInfo = {relativeTo = "none"}, settings = {}}) end
                end
            end
            return list
        end
        local OLD = {
            ["0:13"] = {"BOTTOM", "BOTTOM", 0, 45, true}, ["3:6"] = {"RIGHT", "RIGHT", -120, 0, true}, ["4:0"] = {"TOP", "TOP", 0, -140, true},
            ["5:0"] = {"BOTTOM", "BOTTOM", 0, 160, true}, ["18:0"] = {"TOPRIGHT", "TOPRIGHT", -300, -300, true}, ["19:0"] = {"TOP", "TOP", 0, -200, true},
            ["24:0"] = {"TOP", "TOP", 0, -120, true}, ["6:3"] = {"TOPLEFT", "BOTTOM", -370.1, 502.5}, ["7:0"] = {"TOP", "TOP", -33, -162},
            ["9:0"] = {"TOPLEFT", "BOTTOM", -278, 394}, ["22:1"] = {"TOPLEFT", "TOP", 206.6, -192.6}, ["14:0"] = {"BOTTOM", "BOTTOMLEFT", 119.3, 282},
        }
        local function each(run) for _, one in ipairs(W.layouts.layouts[1].systems) do run(one, one.system .. ":" .. (one.systemIndex or 0)) end end
        local function told() local all = {} each(function(one, name) local at = one.anchorInfo all[name] = ("%s %s %.1f %.1f"):format(at.point or "", at.relativePoint or "", at.offsetX or 0, at.offsetY or 0) end) return all end
        local function update(change)
            W.layouts = {activeLayout = 1, layouts = {}}
            SlideUIProfiles.bars = "three"
            ns.takeLook()
            local new = told()
            each(function(one, name)
                local old = OLD[name]
                if old then
                    one.anchorInfo = {point = old[1], relativeTo = "UIParent", relativePoint = old[2], offsetX = old[3], offsetY = old[4]}
                    one.isInDefaultPosition = old[5]
                end
                if change then change(one, name) end
            end)
            SlideUIProfiles.freePlaces, SlideUIProfiles.bagsLeft = nil, true
            local before = told()
            ns.nameLayout()
            return told(), new, before
        end
        local count = 0
        local now, new = update()
        for name in pairs(new) do
            if now[name] ~= new[name] then is("update: " .. name .. " where a new layout has it", now[name], new[name]) end
            count = count + (OLD[name] and now[name] == new[name] and 1 or 0)
        end
        is("update: everything that stood on something else moves", count, 12)
        -- The game writes a place that was saved from the upper left corner of the screen.
        now, new = update(function(one, name)
            if OLD[name] and not OLD[name][5] and name ~= "14:0" then
                local at, wide, high = one.anchorInfo, UIParent:GetSize()
                at.offsetX, at.offsetY = at.offsetX + wide / 2, at.relativePoint == "BOTTOM" and at.offsetY - high or at.offsetY
                at.relativePoint = "TOPLEFT"
            end
        end)
        for name, old in pairs(OLD) do
            if new[name] and now[name] ~= new[name] then is("update: " .. name .. " however the game wrote it", now[name], new[name]) end
        end
        -- What you have moved, and how something looks, stays.
        local seven
        local before
        now, new, before = update(function(one, name)
            if name == "7:0" or name == "3:6" or name == "14:0" then
                one.anchorInfo = {point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 41, offsetY = -7}
                one.isInDefaultPosition = false
            elseif name == "6:3" then
                one.settings = {{setting = 0, value = 77}}
                seven = one.settings
            end
        end)
        is("update: what you have moved stays", now["7:0"] .. now["3:6"] .. now["14:0"], before["7:0"] .. before["3:6"] .. before["14:0"])
        is("update: and how it looks", seven and seven[1].value or 77, 77)
        -- Only once: moved back there by hand it stays.
        each(function(one, name) if name == "7:0" then one.anchorInfo = {point = "TOP", relativeTo = "UIParent", relativePoint = "TOP", offsetX = -33, offsetY = -162} end end)
        before = told()["7:0"]
        ns.nameLayout()
        is("update: only once", told()["7:0"], before)
        -- Somebody else's layout is none of ours.
        update()
        table.insert(W.layouts.layouts, CopyTable(W.layouts.layouts[1]))
        local other = W.layouts.layouts[2]
        other.layoutName = "Raid night"
        for _, one in ipairs(other.systems) do
            if one.system == 7 then one.anchorInfo = {point = "TOP", relativeTo = "UIParent", relativePoint = "TOP", offsetX = -33, offsetY = -162} end
        end
        SlideUIProfiles.freePlaces = nil
        ns.nameLayout()
        for _, one in ipairs(W.layouts.layouts[2].systems) do
            if one.system == 7 then is("update: another layout is left alone", one.anchorInfo.offsetX, -33) end
        end
        -- The menu stands a little lower since 0.8.4, away from the experience. Moved by hand it stays.
        do
            local function menu(x, y)
                update(function(one, name)
                    if name == "13:0" then one.anchorInfo = {point = "TOP", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = x, offsetY = y} end
                end)
                SlideUIProfiles.menuLower = nil
                ns.nameLayout()
                return told()["13:0"]
            end
            local new = select(2, update())["13:0"]
            is("update: the menu goes to its new place", menu(0, 38), new)
            is("update: which is lower", new, "TOP BOTTOM 0.0 34.0")
            is("update: one you have moved stays", menu(-200, 38), "TOP BOTTOM -200.0 38.0")
            menu(0, 38)
            each(function(one, name) if name == "13:0" then one.anchorInfo = {point = "TOP", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 38} end end)
            ns.nameLayout()
            is("update: the menu only once", told()["13:0"], "TOP BOTTOM 0.0 38.0")
        end
        if not ns.forever then -- the second bar for experience, honor and reputation lay on the first one
            local function second(x, y)
                update(function(one, name)
                    if name == "15:2" then one.anchorInfo = {point = "TOP", relativeTo = "UIParent", relativePoint = "TOP", offsetX = x, offsetY = y} end
                end)
                SlideUIProfiles.secondLine = nil
                ns.nameLayout()
                return told()["15:2"]
            end
            is("update: the second bar goes below the first", second(0, -2), "TOP TOP 0.0 -21.0")
            is("update: one you have moved stays there", second(-200, -2), "TOP TOP -200.0 -2.0")
        end
        SlideUIProfiles.bagsLeft, EditModePresetLayoutManager.GetCopyOfPresetLayouts = keep, presets
        W.layouts = {activeLayout = 1, layouts = {}}
        SlideUIProfiles.bars = "sides"
        ns.takeLook()
    end
    -- Whose number is which.
    if not ns.forever then
        ns.saved.enemyHealer, ns.saved.teamOrder = 1, "me healer tank damage"
        new({true, false, false, false, false, true, false})
        local function places() local now = SlideUIStage.now() return now.you .. now.mate .. now.healer end
        is("order: you and their healer first", places(), "121")
        ns.saved.enemyHealer, ns.saved.teamOrder = 3, "healer me tank damage"
        again() is("order: the small picture shows yours", places(), "213") go()
        is("order: and it stays", ns.saved.enemyHealer .. " " .. ns.saved.teamOrder, "3 healer me tank damage")
        ns.saved.teamOrder = "me healer tank damage"
        -- You heal yourself: no other healer in your team, but two who deal damage.
        local heals = ns.youHeal
        ns.youHeal = function() return true end
        local function team() return table.concat((ns.orders("tank")).read(), " ") end
        is("healer: you and two damage dealers", team(), "me damage second")
        ns.orders("tank").keep({"damage", "me", "second"})
        is("healer: kept, and the healer and the tank keep their number", ns.saved.teamOrder, "damage healer tank me damage")
        is("healer: your place", ns.ownPlace(), 2) is("healer: your mates are both no healer", table.concat(ns.mateWords(), "-"), "-")
        is("healer: the second one comes after you", ns.placeOf("damage", 2) > ns.placeOf("me") and ns.placeOf("damage") < ns.placeOf("me"), true)
        is("healer: the same the next time", team(), "damage me second")
        ns.youHeal = heals
        is("and on a character that doesn't heal there is one of each", team(), "damage healer me")
        ns.saved.teamOrder = "me healer tank damage"
        ns.saved.enemyHealer = 1
    end
    -- How much you see: one answer sets it everywhere, and what was set by hand can be chosen again.
    do
        local function start() ns.saved.ownView = nil ns.setView("balanced", "few") new({true, false, false, false, false, true, false}) end
        start()
        is("view: three to choose from, the middle one is chosen", chosen(2) .. #SlideUIStage.asks.choices[2].list, "Balanced3")
        go()
        is("view: as it comes stays as it comes", ns.viewNow() .. ns.saved.fadeWhen .. ns.saved.barKeys .. ns.saved.mapZone, "balancedneveralwayshover")
        again() click("Show all") go()
        is("view: everything", ns.viewNow() .. ns.saved.mapZone .. ns.saved.mapTools .. tostring(ns.saved.chatFades) .. tostring(ns.saved.chatTabs), "allalwaysalwaysfalsetrue")
        again() click("Minimal") go()
        is("view: little", ns.viewNow() .. ns.saved.fadeWhen .. ns.saved.fadeTo .. ns.saved.barKeys .. ns.saved.fadeMultiBarRight .. tostring(ns.saved.chatFades), "fewrest0.25hover1true")
        again() click("12-button mouse") go()
        is("view: blocks keep all their bars", ns.viewNow() .. ns.saved.fadeMultiBarRight, "few1")
        again() click("Standard") go()
        is("view: still little with rows again", ns.viewNow(), "few")
        ns.saved.barKeys = "always"
        is("view: one thing by hand is your own", ns.viewNow(), "own")
        again()
        is("view: which is chosen and offered", chosen(2) .. #SlideUIStage.asks.choices[2].list, "My own4")
        go()
        is("view: and stays", ns.viewNow() .. ns.saved.barKeys .. ns.saved.fadeWhen, "ownalwaysrest")
        again() click("Show all") go()
        is("view: everything over it", ns.viewNow(), "all")
        again()
        is("view: your own is still offered", chosen(2) .. #SlideUIStage.asks.choices[2].list, "Show all4")
        click("My own") go()
        is("view: and comes back as it was", ns.viewNow() .. ns.saved.barKeys .. ns.saved.fadeWhen .. tostring(ns.saved.chatFades), "ownalwaysresttrue")
        start()
        for _, one in ipairs({"Show all", "Balanced", "Minimal"}) do
            click(one) SlideUIStage.turn(2) picture(SlideUIStage, "setupview_" .. one:sub(1, 3):lower() .. (ns.forever and "_forever" or ""))
        end
        ns.setView("balanced", "few") ns.saved.ownView = nil
    end
    -- How much tells you what to press. WoW Forever has only the procs, which everybody has.
    if ns.forever then
        new({true, false, false, false, false, true, false})
        is("only the bars and how much you see are asked", #SlideUIStage.asks.choices, 2)
        go()
        is("procs are on", ns.isOn("procs"), true)
        new({true, false, false, false, false, true, false})
        for i = 1, 2 do SlideUIStage.turn(i) picture(SlideUIStage, "setupstep" .. i) end
    else
        local EXTRA = {"tranq", "cleanse", "lastStand", "stillReady", "opening", "platesKick", "enemiesKick", "targetKick", "focusKick"}
        local function help()
            local on = (ns.isOn("calls") and "calls " or "") .. (ns.isOn("procs") and "procs" or "")
            for _, kind in ipairs({"setup", "defend", "kick", "peel", unpack(EXTRA)}) do on = on .. (ns.saved[kind] and " " .. kind or "") end
            return on
        end
        local function start() for _, kind in ipairs({"kick", "peel", unpack(EXTRA)}) do ns.saved[kind] = false end ns.saved.ownHelp = nil new({true, false, false, false, false, true, false}) end
        local NORMAL = "calls procs setup defend"
        start()
        is("help: three to choose from", #SlideUIStage.asks.choices[3].list, 3)
        is("help: what everybody has is chosen", chosen(3), "Important alerts")
        go()
        is("help: and that is how it was before", help(), NORMAL)
        start() click("No alerts") go()
        is("help: none, for somebody new", help(), " setup defend")
        is("help: everything else is on", ns.isOn("units") and ns.isOn("castbar") and ns.isOn("control") and ns.isOn("running") and ns.isOn("plates"), true)
        again()
        is("help: none is chosen the next time", chosen(3), "No alerts")
        click("Important alerts") go()
        is("help: and back", help(), NORMAL)
        start() click("All alerts") go()
        is("help: all means all", help(), NORMAL .. " kick peel " .. table.concat(EXTRA, " "))
        again()
        is("help: more is chosen the next time", chosen(3), "All alerts")
        click("No alerts") go()
        is("help: from more to none", help(), " setup defend")
        start() go()
        ns.saved.kick, ns.saved.defend = true, false
        local mine = help()
        ns.setUp()
        is("help: nobody is asked again", SlideUIStage.shown, false)
        again()
        is("help: changed by hand is your own", chosen(3) .. #SlideUIStage.asks.choices[3].list, "My own4")
        go()
        is("help: which stays", help(), mine)
        again() click("All alerts") go()
        again()
        is("help: your own is still offered", chosen(3) .. #SlideUIStage.asks.choices[3].list, "All alerts4")
        click("My own") go()
        is("help: and comes back as it was", help(), mine)
        ns.saved.ownHelp.platesKick = nil
        again() click("All alerts") go() again() click("My own") go()
        is("help: your own from before the interrupt was a setting has it off", tostring(ns.saved.platesKick) .. help(), "false" .. mine)
        again() click("No alerts") SlideUIStage:Hide()
        is("help: closed, nothing changes", help(), mine)
        ns.setOn("units", false)
        again() go()
        is("help: your own stays when all the rest comes on", ns.isOn("units") and help(), mine)
        -- The most there can be on the smallest screen: three rows, a list and your own of each.
        local high, wide = UIParent.GetHeight, UIParent.GetWidth
        UIParent.GetHeight, UIParent.GetWidth = function() return 768 end, function() return 960 end
        again() again()
        is("help: every row is there", chosen(1) ~= nil and chosen(2) ~= nil and chosen(3), "My own")
        local scale = SlideUIStage:GetScale() / UIParent:GetEffectiveScale()
        is("help: it all fits on a small screen", SlideUIStage:GetWidth() * scale <= 940.01 and SlideUIStage:GetHeight() * scale <= 748.01, true)
        is("help: and is still easy to read there: " .. scale, scale >= 0.8, true)
        picture(SlideUIStage, "setuphelpsmall")
        for i = 1, #SlideUIStage.asks.choices do SlideUIStage.turn(i) picture(SlideUIStage, "setupsmall" .. i) end
        UIParent.GetHeight, UIParent.GetWidth = high, wide
        start()
        picture(SlideUIStage, "setuphelp")
        for i = 1, #SlideUIStage.asks.choices do SlideUIStage.turn(i) picture(SlideUIStage, "setupstep" .. i) end
    end
    -- The pictures: still by themselves, moving under the mouse, still again.
    new({true, false, false, false, false, true, false})
    for number, row in ipairs(SlideUIStage.choices) do
        SlideUIStage.turn(number)
        for i, tile in ipairs(row.tiles) do
            if tile.shown then
                local function state() local all = {} for _, o in ipairs(allobjs) do local up = o while up and up ~= tile.scene do up = up.parent end if up then local _, y, w = rect(o) all[#all + 1] = ("%.2f %.1f %.1f"):format(o.alpha or 1, y, w or 0) end end return table.concat(all, " ") end
                local still, seen, moves = state(), {}, 0
                row.scripts.OnUpdate(row, 0.05)
                is("picture " .. number .. "." .. i .. " waits for the mouse", state() == still, true)
                tile.scripts.OnEnter(tile)
                is("and tells about itself", SlideUIStage.line.text, SlideUIStage.asks.choices[number].list[i][2])
                for _ = 1, 60 do row.scripts.OnUpdate(row, 0.05) local now = state() if not seen[now] then seen[now], moves = true, moves + 1 end end
                is("moves under it", moves > 5, true)
                tile.scripts.OnLeave(tile)
                is("and is as before", state() == still and SlideUIStage.line.text == SlideUIStage.asks.choices[number].list[SlideUIStage.picked[number]][2], true)
            end
        end
    end
    SlideUIStage:Hide()
    ns.barBare = barBare
end
-- Edit mode has room for five layouts of all characters and five of each. Ours goes where there is room, none of yours goes.
do
    local function names() local list = {} for i, one in ipairs(W.layouts.layouts) do list[i] = one.layoutType .. one.layoutName end return table.concat(list, " ") end
    local function new(account, own)
        SlideUIStage:Hide()
        SlideUIProfiles.ready, SlideUIProfiles.setUp, SlideUIProfiles.everywhere, SlideUIProfiles.bars, SlideUIProfiles.barsKept = nil, nil, nil, nil, nil
        ns.saved.welcomed, ns.saved.modules = nil, {}
        W.layouts, W.toggles = {activeLayout = 1, layouts = {}}, {true, false, false, false, false, true, false}
        for i = 1, account do table.insert(W.layouts.layouts, {layoutName = "a" .. i, layoutType = 1, systems = {}}) end
        for i = 1, own do table.insert(W.layouts.layouts, {layoutName = "c" .. i, layoutType = 2, systems = {}}) end
        character("Player-1-F")
        ns.setUp()
    end
    new(2, 1)
    click(finds("Quick start") and "Quick start" or "Start")
    is("room: for all characters, after yours", names() .. " " .. W.layouts.activeLayout, "1a1 1a2 1Slide UI 2c1 6")
    new(5, 1)
    click(finds("Quick start") and "Quick start" or "Start")
    is("no room there: for this character", names() .. " " .. W.layouts.activeLayout, "1a1 1a2 1a3 1a4 1a5 2c1 2Slide UI 10")
    is("and it is found there", ns.barShape(), "classic")
    new(5, 5)
    local all = names()
    is("no room at all: said first", finds("Edit Mode is full") ~= nil and SlideUIStage.shown and finds("Customize"), nil)
    click("Go on")
    is("nothing is touched", names() == all and not SlideUIStage.shown, true)
    EventRegistry:TriggerEvent("EditMode.Exit")
    tick(1)
    is("still full: it waits", SlideUIStage.shown, false)
    table.remove(W.layouts.layouts, 3)
    EventRegistry:TriggerEvent("EditMode.Exit")
    tick(1)
    is("one deleted: the setup is there", SlideUIStage.shown and finds("Customize") ~= nil, true)
    click(finds("Quick start") and "Quick start" or "Start")
    is("and takes that place", names(), "1a1 1a2 1a4 1a5 1Slide UI 2c1 2c2 2c3 2c4 2c5")
    new(5, 5)
    local tick = finds("a4").parent
    tick.scripts.OnClick(tick)
    is("one without its tick is still there", names(), all)
    click("Go on")
    is("and goes with the button", names(), "1a1 1a2 1a3 1a5 2c1 2c2 2c3 2c4 2c5")
    is("then the setup is there", SlideUIStage.shown and finds("Customize") ~= nil, true)
    SlideUIStage:Hide()
end
-- The game says of a deleted character that everything is on. That is no choice.
do
    SlideUIStage:Hide()
    local state = C_AddOns.GetAddOnEnableState
    C_AddOns.GetAddOnEnableState = function(name, who) return who == "Player-1-X" and 2 or state(name, who) end
    SlideUIProfiles.ready, SlideUIProfiles.kept = nil, {}
    SlideUIProfiles.setUp = {["Player-1-X"] = {yes = true, looks = {}, asked = {ArenaCoach = true, Details = true, SharedMediaAdditionalFonts = true}}}
    SlideUIProfiles.everywhere = {BetterBlizzFrames = true, Details = true, Details_Streamer = true, ArenaCoach = true, SharedMediaAdditionalFonts = true}
    character("Player-1-Q")
    ns.setUp()
    click(finds("Quick start") and "Quick start" or "Start")
    SlideUIStage:Hide()
    is("deleted character: still off", on[me].ArenaCoach, nil)
    is("and off for the next one", SlideUIProfiles.everywhere.ArenaCoach, true)
    C_AddOns.GetAddOnEnableState = state
end
-- The same name in both games, and nothing behind the logo.
do
    is("one name in both games", ns.NAME, "Slide UI")
    local said
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and o.text == "Forever" then said = o.text end
    end
    is("the word Forever stands nowhere", said, nil)
end

-- ForeverAuras switches the cooldown icons on again until the reload. After it they go, once, and nobody is told to reload.
do
    SlideUIStage:Hide()
    W.cvars = W.cvars or {}
    local get, set, value = C_CVar.GetCVar, C_CVar.SetCVar, "1"
    C_CVar.GetCVar = function(name) if name == "cooldownViewerEnabled" then return value end return get(name) end
    C_CVar.SetCVar = function(name, to)
        if name ~= "cooldownViewerEnabled" then return set(name, to) end
        value = W.loaded.ForeverAuras and "1" or to
    end
    character("Player-1-R")
    SlideUIProfiles.setUp["Player-1-R"] = {yes = true, looks = {}, asked = {}}
    W.loaded.ForeverAuras = true
    ns.startModules()
    is("icons: ForeverAuras has them", value, "1")
    W.loaded.ForeverAuras = nil
    local print, said = print, ""
    _G.print = function(text) said = said .. tostring(text) end
    ns.startModules()
    _G.print = print
    is("icons: gone after the reload", value, "0")
    is("icons: and it says so", said:find("Cooldown Manager", 1, true) ~= nil, true)
    value = "1"
    ns.startModules()
    is("icons: yours if you want them later", value, "1")
    C_CVar.GetCVar, C_CVar.SetCVar = get, set
end

-- What nothing of ours replaces is named at once and stays. DBM stays the way BigWigs does, and only one of the two comes on by itself.
do
    local count, nameOf, keep = C_AddOns.GetNumAddOns, C_AddOns.GetAddOnName, SlideUIProfiles.kept
    local function ask(installed, running, kept)
        SlideUIStage:Hide()
        SlideUIProfiles.ready, SlideUIProfiles.setUp, SlideUIProfiles.everywhere, SlideUIProfiles.kept = nil, nil, nil, kept
        ns.saved.welcomed, ns.saved.modules = nil, {}
        W.layouts = {activeLayout = 1, layouts = {}}
        C_AddOns.GetNumAddOns = function() return #installed end
        C_AddOns.GetAddOnName = function(i) return installed[i] end
        me = "Player-1-U"
        on[me] = {SlideUI = true}
        for _, name in ipairs(running) do on[me][name] = true end
        ns.welcome(function() end)
    end
    local function after()
        click(finds("Quick start") and "Quick start" or "Start")
        SlideUIStage:Hide()
        local list = {}
        for name in pairs(on[me]) do list[#list + 1] = name end
        table.sort(list)
        return table.concat(list, " ")
    end
    local all = {"BigWigs", "DBM-Core", "Details", "SlideUI", "TomTom"}
    ask(all, {"DBM-Core", "Details", "TomTom"})
    is("no replacement: named at once", finds("TomTom") ~= nil and finds("Slide UI doesn't replace these, so they stay on") ~= nil, true)
    is("what we replace is only a number", finds("Details") == nil and finds("1 addon will be switched off") ~= nil, true)
    is("DBM is not among them", finds("DBM-Core"), nil)
    is("DBM stays without a click, BigWigs stays off", after(), "DBM-Core SlideUI TomTom")
    ask(all, {"DBM-Core", "Details", "TomTom"})
    click("TomTom")
    is("clicked: still there, and counted", finds("TomTom") ~= nil and finds("2 addons will be switched off") ~= nil, true)
    is("and it goes off", after(), "DBM-Core SlideUI")
    do -- sent away on one character, another one has it on: not brought back
        local first = SlideUIProfiles.setUp
        ask(all, {"DBM-Core", "TomTom"})
        SlideUIStage:Hide()
        SlideUIProfiles.setUp, SlideUIProfiles.kept = {["Player-1-Z"] = {asked = {TomTom = true}, looks = {}, yes = true}}, {}
        ns.saved.welcomed, ns.saved.modules = true, {units = true, actionbars = true}
        ns.setUp()
        is("sent away once: it goes off here too", after(), "DBM-Core SlideUI")
        SlideUIProfiles.setUp = first
    end
    do -- a hundred of them: a few names and how many more
        local many = {"SlideUI"}
        for i = 1, 14 do many[#many + 1] = ("Strange%02d"):format(i) end
        ask(many, many)
        is("many: a few by name, the rest counted", tostring(finds("Strange05") ~= nil) .. tostring(finds("Strange06") ~= nil) .. tostring(finds("and 9 more") ~= nil), "truefalsetrue")
        is("many: nothing goes off", finds("switched off"), nil)
        if os.getenv("SHOTS") then picture(SlideUIStage, "setupmany") else for _, what in ipairs(clashes(SlideUIStage)) do is("many: nothing in the way", what, "") end end
        click("and 9 more")
        is("many: one click shows them all", finds("Strange14") ~= nil and finds("and 9 more") == nil, true)
        is("many: all stay", select(2, after():gsub("Strange", "")), 14)
    end
    ask(all, {"BigWigs"})
    is("with BigWigs DBM stays off", finds("TomTom") == nil and after(), "BigWigs SlideUI")
    ask(all, {"BigWigs", "DBM-Core"})
    is("both on: both stay", after(), "BigWigs DBM-Core SlideUI")
    ask(all, {})
    is("none on: BigWigs", after(), "BigWigs SlideUI")
    ask({"DBM-Core", "SlideUI"}, {})
    is("none on and only DBM there", after(), "DBM-Core SlideUI")
    ask(all, {"BigWigs", "DBM-Core"}, {BigWigs = true})
    is("a new character with both: the one kept before", finds("DBM-Core") ~= nil and after(), "BigWigs SlideUI")
    if os.getenv("SHOTS") then
        ask({"Bagnon", "BigWigs", "DBM-Core", "DBM-PvP", "Details", "SlideUI", "Simulationcraft", "TomTom", "WeakAuras"}, {"Bagnon", "DBM-Core", "Details", "Simulationcraft", "TomTom", "WeakAuras"})
        for _, o in ipairs(allobjs) do if o.parent == UIParent and o ~= SlideUIStage or o.parent == SlideUIStage and o.level == 500 then o.shown = false end end
        for _ = 1, 20 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.1) end
        UIParent:Show() SlideUIStage:SetAlpha(1)
        svg(os.getenv("SHOTS") .. "setupnames.svg", 1.3)
        SlideUIStage:Hide()
    end
    C_AddOns.GetNumAddOns, C_AddOns.GetAddOnName, SlideUIProfiles.kept = count, nameOf, keep
end

-- Names of any length, few and many of them: nothing runs into its neighbour, and no name an addon really has is cut off.
do
    local NAMES = {"Zygor", "SharedMediaAdditionalFonts", "BetterBlizzPlates", "Details! Damage Meter", "ElvUI", "BigWigs [Voice] - Default", "Simulationcraft",
        "Dejunk", "Auctionator", "WeakAuras Options", "Plater Nameplates", "Mythic Dungeon Tools"}
    local bad = {}
    for _, extra in ipairs({"", " of the Vicious Gladiator, Season 3 Edition"}) do
        for count = 1, 31 do
            local list = {}
            for i = 1, count do list[i] = {NAMES[(i * 5 + count) % #NAMES + 1] .. (i % 3 == 0 and extra or ""), 1, on = true, keep = i % 8 < 4 or nil, same = i % 4 == 0 and "Player and target, Party frames" or nil, parts = {1}} end
            ns.ask({title = ns.NAME, line = "Welcome, Wommwammwumm", list = list, listName = "Choose which addons stay on", action = {"Set up and play"}, other = {"Not now"}})
            SlideUIStage.lay(true)
            for _, what in ipairs(clashes(SlideUIStage, function(text) return extra ~= "" and text:find(extra, 1, true) end)) do bad[#bad + 1] = count .. ": " .. what end
        end
    end
    do
        local boxes = 0
        for _, fact in ipairs(SlideUIStage.facts) do
            for _, o in ipairs(allobjs) do if o.parent == fact and rawget(o, "edge") then boxes = boxes + 1 end end
        end
        is("no boxes inside the box", boxes, 0)
    end
    is("names in the list of addons run into nothing", table.concat(bad, "; "):sub(1, 400), "")
    SlideUIStage.lay(false)
    SlideUIStage:Hide()
end

-- Ninety addons on a small screen: the button stays in reach.
do
    local many = {}
    for i = 1, 90 do many[i] = {"Addon " .. i, 1, on = true} end
    local high, wide = UIParent.GetHeight, UIParent.GetWidth
    UIParent.GetHeight, UIParent.GetWidth = function() return 768 end, function() return 960 end
    ns.ask({title = "Many", list = many, listName = "Choose which addons stay on", action = {"Go"}, other = {"Not now"}})
    SlideUIStage.lay(true)
    local scale = SlideUIStage:GetScale() / UIParent:GetEffectiveScale()
    is("a long list fits on the screen", SlideUIStage:GetWidth() * scale <= 940.01 and SlideUIStage:GetHeight() * scale <= 748.01, true)
    SlideUIStage.lay(false)
    is("a short one keeps its size", SlideUIStage:GetScale(), UIParent:GetEffectiveScale())
    UIParent.GetHeight, UIParent.GetWidth = high, wide
    ns.ask({title = "Almost there", line = "The game needs one more reload for the layout.", action = {"Reload", reload = true}, other = {"Not now"}})
    picture(SlideUIStage, "question")
    is("any other question has a title with the stroke", SlideUIStage.title.shown and SlideUIStage.stroke.shown and not SlideUIStage.brand.shown, true)
    SlideUIStage:Hide()
end

-- A question over one that hides all the rest: closing it brings the interface back.
do
    ns.ask({title = "Alone", alone = true, action = {"Go"}, other = {"Not now"}})
    is("alone: the rest is hidden", UIParent:IsShown(), false)
    ns.ask({title = "Over it", action = {"Go"}, other = {"Later"}})
    SlideUIStage:Hide()
    is("the interface is back after a second question", UIParent:IsShown(), true)
    UIParent:Show()
end
