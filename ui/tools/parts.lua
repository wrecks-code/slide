-- Other addons in place of single parts of ours: kept at the first login, asked about later, given back and turned off.
local FOREVER, SHOTS = os.getenv("FOREVER") == "1", os.getenv("SHOTS")
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "parts " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL parts " .. tostring(text)) end end
local A, B = "Player-1-A", "Player-1-B"
local me, on, installed, runs = A, {}, {}, {}
UnitGUID = function() return me end
C_AddOns.GetAddOnEnableState = function(name, who)
    if who then return on[who] and on[who][name] and 2 or 0 end
    local some, all = false, true
    for _, list in pairs(on) do some, all = some or list[name], all and list[name] end
    return some and (all and 2 or 1) or 0
end
local function switch(to) return function(name, who) for id, list in pairs(on) do if not who or id == who then list[name] = to end end end end
C_AddOns.EnableAddOn, C_AddOns.DisableAddOn = switch(true), switch(nil)
C_AddOns.IsAddOnLoaded = function(name) return runs[name] == true end
C_AddOns.DoesAddOnExist = function(name) return tContains(installed, name) end
C_AddOns.GetNumAddOns = function() return #installed end
C_AddOns.GetAddOnName = function(i) return installed[i] end
W.deps.Details_Streamer, W.deps.BasicMinimap_Options, W.onDemand.BasicMinimap_Options = {"Details"}, {"BasicMinimap"}, true
UIParent.GetHeight = function() return 768 / tonumber(W.cvars.uiScale or 0.64) end
W.cvars.uiScale, W.cvars.useUiScale = "0.64", "0"
C_EditMode.OnLayoutDeleted = function() end
SlideUISettings = {}
local start = {}
for _, module in ipairs(ns.modules()) do start[module.key], module.start, module.stop = module.start ~= nil, module.start and function() end, nil end
fire("PLAYER_LOGIN")

local function text(what) for _, o in ipairs(allobjs) do if type(o.text) == "string" and o.text:find(what, 1, true) and visible(o) then return true end end return false end
local function asked() return SlideUIStage ~= nil and SlideUIStage.shown and SlideUIStage.title.text == "Which one?" and SlideUIStage.title.shown end
-- What the game does between two logins: what is on is loaded, and the settings are read again.
local function login(who)
    me = who or me
    if SlideUIStage then SlideUIStage:Hide() end
    runs = {}
    for name in pairs(on[me]) do runs[name] = not W.onDemand[name] end
    SlideUIProfiles.ready = nil
    local welcomed = ns.saved.welcomed -- sim.lua sets it
    ns.openSettings(ns.saved)
    ns.saved.welcomed = welcomed
    ns.startModules()
end
local function names(list) local out = {} for name in pairs(list or {}) do if name ~= "SlideUI" then out[#out + 1] = name end end table.sort(out) return table.concat(out, " ") end
local function new(list, both)
    if SlideUIStage then SlideUIStage:Hide() end
    installed = {"SlideUI", unpack(list)}
    on = {[A] = {}, [B] = both and {} or nil}
    for id in pairs(on) do for _, name in ipairs(installed) do on[id][name] = true end end
    for _, key in ipairs({"ready", "setUp", "everywhere", "kept", "theirs", "addonsBefore", "bars", "barsKept", "barsBefore", "leaving"}) do SlideUIProfiles[key] = nil end
    ns.saved.welcomed, ns.saved.modules, ns.saved.addonsOff = nil, {}, nil
    W.layouts = {activeLayout = 1, layouts = {}}
    login(A)
end
local function go(what) click(what) SlideUIStage:Hide() end
local function pick(row, tile) tile = SlideUIStage.choices[row].tiles[tile] tile.scripts.OnClick(tile) end
local function keep(name) for _, o in ipairs(allobjs) do if o.entry and o.entry.all and tContains(o.entry.all, name) and visible(o) then return o.scripts.OnClick(o) end end error("not in the list: " .. name) end
local function off() local out = {} for _, module in ipairs(ns.modules()) do if module.default == false and not module.later and module.key ~= "blocks" and module.key ~= "phone" and module.key ~= "clicks" and not ns.isOn(module.key) then out[#out + 1] = module.key end end table.sort(out) return table.concat(out, " ") end
local function picture(name)
    for _ = 1, 40 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    local hidden = {}
    for _, o in ipairs(allobjs) do if o ~= SlideUIStage and o.shown ~= false and (o.parent == UIParent or o.strata == "TOOLTIP" and o.parent == SlideUIStage) then o.shown = false hidden[#hidden + 1] = o end end
    local alone = W.alone
    UIParent.shown = true
    SlideUIStage:SetAlpha(1)
    if SHOTS then svg(SHOTS .. name .. ".svg", 1.3) else checkPicture(name) end
    for _, o in ipairs(hidden) do o.shown = true end
    W.alone = alone
end

-- The first login.
do
    local LIST = {"BetterBlizzPlates", "Leatrix_Maps", "Details", "Details_Streamer", "idTip", "TomTom"}
    new(LIST, true)
    is("one click still is everything ours", text("4 addons"), true)
    go(finds("Quick start") and "Quick start" or "Start")
    is("and all of them off that ours replaces", names(on[A]) .. " " .. names(on[B]) .. off(), "TomTom TomTom")
    new(LIST, true)
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show)
    keep("BetterBlizzPlates")
    is("kept: says what goes off", text("instead of Nameplates") and text("3 addons"), true)
    if not FOREVER then keep("idTip") is("both can run: nothing goes off for it", text("works beside Slide UI") and not text("instead of Tooltip"), true) keep("idTip") end
    picture("partsfirst")
    go(finds("Quick start") and "Quick start" or "Start")
    is("kept: it stays, the others go", names(on[A]), "BetterBlizzPlates TomTom")
    is("kept: only its part goes off", off(), "plates")
    is("kept: on all characters", names(on[B]), "BetterBlizzPlates TomTom")
    is("kept: the switch in the profile is untouched", ns.saved.modules.plates, true)
    login()
    is("kept: nothing is asked later", SlideUIStage.shown, false)
    login(B)
    is("the next character: chosen already", SlideUIStage.shown and names(on[B]) .. off(), "BetterBlizzPlates TomTomplates")
    go(finds("Quick start") and "Quick start" or "Start")
    login()
    is("the next character: the same there", SlideUIStage.shown == false and off(), "plates")
    -- Without that addon ours is there again, by itself.
    on[A].BetterBlizzPlates = nil
    login(A)
    is("its addon is off: ours again", SlideUIStage.shown == false and off(), "")
    on[A].BetterBlizzPlates = true
    login()
    is("on again: theirs, without a question", SlideUIStage.shown == false and off(), "plates")
    ns.setUp(true)
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show)
    is("the setup once more: still chosen", text("instead of Nameplates"), true)
    keep("BetterBlizzPlates")
    go(finds("Quick start") and "Quick start" or "Start")
    is("and now not any more", names(on[A]) .. off(), "TomTom")
    if not FOREVER then
        new({"idTip", "DialogKey"})
        SlideUIStage.show.scripts.OnClick(SlideUIStage.show) keep("idTip") keep("DialogKey")
        go(finds("Quick start") and "Quick start" or "Start")
        is("both can run: they stay, and so does all of ours", names(on[A]) .. off(), "DialogKey idTip")
        login()
        is("both can run: nothing to ask", SlideUIStage.shown, false)
    end
    new({"BugSack", "!BugGrabber"})
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show) keep("BugSack")
    go(finds("Quick start") and "Quick start" or "Start")
    is("two halves stay together", names(on[A]) .. tostring(ns.isOn("errors")), "!BugGrabber BugSackfalse")
    new({"BetterBlizzPlates", "SharedMediaAdditionalFonts", "Details"})
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show) keep("BetterBlizzPlates")
    go(finds("Quick start") and "Quick start" or "Start")
    is("it keeps its fonts", names(on[A]), "BetterBlizzPlates SharedMediaAdditionalFonts")
end

-- Later: switched on again by hand, or new.
local function played(list) new(list, true) go(finds("Quick start") and "Quick start" or "Start") W.layouts.activeLayout = 1 login(B) go(finds("Quick start") and "Quick start" or "Start") login(A) end
do
    local LIST = {"BetterBlizzPlates", "Leatrix_Maps", "Bartender4", "Details"}
    played(LIST)
    is("nothing runs twice: no question", SlideUIStage.shown, false)
    on[A].BetterBlizzPlates = true
    login()
    is("later: asked", asked() and text("Nameplates") and text("BetterBlizzPlates") and SlideUIStage.asks.choices[2] == nil, true)
    is("later: still both until there is an answer", on[A].BetterBlizzPlates and off(), "")
    is("later: the addon that came last is chosen", SlideUIStage.picked[1], 2)
    picture("partsone")
    SlideUIStage.scripts.OnKeyDown(SlideUIStage, "ESCAPE")
    login()
    is("Esc is no answer", asked() and on[A].BetterBlizzPlates, true)
    SlideUIStage.scripts.OnEvent(SlideUIStage, "PLAYER_REGEN_DISABLED")
    W.combat = true
    is("away for a fight", SlideUIStage.shown, false)
    W.combat = false
    SlideUIStage.scripts.OnEvent(SlideUIStage, "PLAYER_REGEN_ENABLED")
    is("and back after it", asked(), true)
    go("Reload to apply")
    is("theirs: the part is off, the addon on", on[A].BetterBlizzPlates and off(), "plates")
    is("theirs: for the other character too", on[B].BetterBlizzPlates, true)
    login()
    is("theirs: not asked again", SlideUIStage.shown, false)
    login(B)
    is("theirs: nor on the other one", SlideUIStage.shown == false and off(), "plates")
    login(A)
    ns.setOn("plates", true)
    is("switched on in the settings: ours is on", off(), "")
    login()
    is("and that is a new question", asked() and SlideUIStage.picked[1], 1)
    go("Reload to apply")
    is("ours: the addon is off, on both", (on[A].BetterBlizzPlates or on[B].BetterBlizzPlates) == nil and off(), "")
    login()
    is("ours: not asked again", SlideUIStage.shown, false)
    login(B)
    is("ours: nor on the other one", SlideUIStage.shown == false and off(), "")

    played(LIST)
    on[A].BetterBlizzPlates = true
    login()
    click("For all my characters")
    go("Reload to apply")
    is("only here: the other character keeps ours", on[B].BetterBlizzPlates, nil)
    login(B)
    is("only here: and has it", SlideUIStage.shown == false and off(), "")
    login(A)
    is("only here: theirs", SlideUIStage.shown == false and off(), "plates")

    played(LIST)
    on[A].BetterBlizzPlates = true
    login()
    go("Keep both")
    login()
    is("both: not asked again", SlideUIStage.shown == false and on[A].BetterBlizzPlates and off(), "")
    on[A].BetterBlizzPlates = nil
    login()
    on[A].BetterBlizzPlates = true
    login()
    is("both: a new clash is a new question", asked(), true)

    -- In a fight or an arena it waits.
    played(LIST)
    on[A].BetterBlizzPlates = true
    W.combat = true
    login()
    is("in a fight: not yet", SlideUIStage.shown, false)
    tick(2)
    is("in a fight: still not", SlideUIStage.shown, false)
    W.combat, W.inst = false, "arena"
    tick(2)
    is("nor in an arena", SlideUIStage.shown, false)
    W.inst = nil
    tick(2)
    is("after it: asked", asked(), true)
    go("Keep both")
    tick(2)
    is("after it: once", SlideUIStage.shown, false)

    -- The map steps aside by itself: who has both today is not asked.
    played(LIST)
    on[A].Leatrix_Maps = true
    login()
    is("the map steps aside, so nobody is asked", SlideUIStage.shown, false)
    ns.setOn("map", true)
    login()
    is("unless you want ours", asked() and text("World map"), true)
    installed[#installed + 1] = "Chattynator"
    go("Reload to apply")
    on[A].Chattynator = true
    login()
    is("a new one is asked about", asked() and text("Chat") and SlideUIStage.asks.choices[2] == nil, true)
end

-- Up to today: both on, asked once by the old window, or Not now.
do
    played({"BetterBlizzPlates"})
    on[A].BetterBlizzPlates = true
    SlideUIProfiles.setUp[A] = {yes = true, fit = true, icons = true, asked = {BetterBlizzPlates = true}, looks = {[ns.lookSlot()] = true}}
    login()
    is("both running since long: asked once", asked(), true)
    go("Keep both")
    SlideUIProfiles.setUp[A] = {yes = true, fit = true, icons = true, asked = {BetterBlizzPlates = true}, looks = {[ns.lookSlot()] = true}}
    ns.saved.modules.plates = false
    login()
    is("settled by hand, no clash: not asked", SlideUIStage.shown == false and off(), "plates")
    new({"BetterBlizzPlates"})
    ns.saved.welcomed, ns.saved.modules = true, {units = true, actionbars = true, plates = true}
    login()
    click("Not now")
    is("Not now: nothing more in this session", SlideUIStage.shown, false)
    login()
    is("Not now: at the next login only the part", asked(), true)
    -- Single parts chosen by hand.
    new({"BetterBlizzPlates", "Bagnon"})
    click("Only some parts")
    SlideUIWindow:Hide()
    login()
    is("single parts: nothing twice, nothing asked", SlideUIStage.shown, false)
    ns.setOn("plates", true)
    login()
    is("single parts: ours was wanted last", asked() and SlideUIStage.picked[1] == 1 and SlideUIStage.asks.choices[2] == nil, true)
    go("Reload to apply")
    is("single parts: the other addon goes, the rest stays", names(on[A]), "Bagnon")
    login()
    is("single parts: no setup came with it", SlideUIStage.shown == false and SlideUIProfiles.setUp[A].yes, nil)
end

-- Several at once, and addons that do more than one thing.
do
    played({"BetterBlizzPlates", "Plater", "Leatrix_Maps", "ElvUI", "BasicMinimap", "BasicMinimap_Options", "SkillCapped", "Bagnon"})
    on[A].BetterBlizzPlates, on[A].Plater, on[A].Bagnon, on[A].SkillCapped = true, true, true, true
    login()
    is("several: a row for each part", #SlideUIStage.asks.choices, 3)
    is("several: two for the same part are one row", text("BetterBlizzPlates and Plater"), true)
    is("several: SkillCapped is only about small helpers", text("Quality of life") and not text("Player and target"), true)
    picture("partsmany")
    for i, choice in ipairs(SlideUIStage.asks.choices) do pick(i, choice.title == "Bags" and 1 or 2) end
    go("Reload to apply")
    is("several: each its own answer", names(on[A]) .. " " .. off(), "BetterBlizzPlates Plater SkillCapped everyday plates")
    login()
    is("several: not asked again", SlideUIStage.shown, false)

    new({"ElvUI", "Bagnon"})
    SlideUIStage.show.scripts.OnClick(SlideUIStage.show) keep("ElvUI")
    picture("partselv")
    go(finds("Quick start") and "Quick start" or "Start")
    is("ElvUI: everything it draws", off(), FOREVER and "actionbars bags castbar chat minimap party plates tooltip units" or "actionbars bags castbar chat enemies minimap party plates raid tooltip units")
    is("ElvUI: raid frames too", ns.isOn("raid"), false)
    is("ElvUI: the layout is ours all the same", ns.hasLook(), true)
    login()
    is("ElvUI: nothing is asked", SlideUIStage.shown, false)
    ns.setOn("chat", true)
    is("ElvUI: one part back, the others stay", ns.isOn("chat") and not ns.isOn("plates") and not ns.isOn("units"), true)
    login()
    is("ElvUI: that is your choice", SlideUIStage.shown == false and ns.isOn("chat"), true)
end

-- Turned off, all of it is as before.
do
    played({"BetterBlizzPlates", "Leatrix_Maps", "Details"})
    on[A].BetterBlizzPlates, on[A].Leatrix_Maps = true, true
    ns.setOn("map", true)
    login()
    for i, choice in ipairs(SlideUIStage.asks.choices) do pick(i, choice.title == "Nameplates" and 2 or 1) end
    go("Reload to apply")
    is("before: one theirs, one ours", names(on[A]) .. " " .. off(), "BetterBlizzPlates plates")
    ns.turnOff()
    is("turned off: every addon is back", names(on[A]), "BetterBlizzPlates Details Leatrix_Maps")
    is("turned off: nothing is remembered as given", SlideUIProfiles.theirs, nil)
end
if SHOTS then SlideUIStage:Hide() end
