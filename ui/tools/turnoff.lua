-- Set up, played with, turned off: afterwards the game is as it was before. Every STEP is a login of its own (tools/turnoff.sh),
-- and STATE holds what the game and the saved variables keep in between. PARTS=1: some addons stay in place of parts of ours.
local STEP, STATE, FOREVER = tonumber(os.getenv("STEP")), os.getenv("STATE"), os.getenv("FOREVER") == "1"
local PARTS = os.getenv("PARTS") == "1"
local A, B, NEW = "Player-1-A", "Player-1-B", "Player-1-C"
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "turn off, step " .. STEP .. ": " .. name
        .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL turn off, step " .. STEP .. ": " .. tostring(text):gsub("\n.*", "")) end end
local function written(value)
    if type(value) == "table" then
        local parts = {}
        for key, one in pairs(value) do
            if type(one) ~= "function" and type(one) ~= "userdata" then parts[#parts + 1] = "[" .. written(key) .. "]=" .. written(one) end
        end
        table.sort(parts)
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return type(value) == "string" and ("%q"):format(value) or tostring(value)
end

-- The world, as the game keeps it: for the account, for each character, for each specialization.
local world
if STEP == 1 then
    local function chat(heard) local wins = {} for i = 1, 10 do wins[i] = {shown = i == 1 or i == 5 and heard, docked = i < 4 and i or i == 5 and heard and 4 or nil, name = i == 5 and heard and "My guild" or "", list = i == 1 and {"SAY", "PARTY", "PARTY_LEADER", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "RAID", "RAID_LEADER"} or i == 5 and heard and {"GUILD", "OFFICER"} or {}} end if not heard then table.insert(wins[1].list, "GUILD") table.insert(wins[1].list, "OFFICER") end return wins end
    world = {
        cvars = {pvpFramesDisplayClassColor = "0", uiScale = "0.64", useUiScale = "0", cooldownViewerEnabled = "1", autoLootDefault = "0", whisperMode = "popout_and_inline", chatClassColorOverride = "1", showTimestamps = "%H:%M", Sound_DialogVolume = "0.8", advancedCombatLogging = "0", threatWorldText = "1", spellDiminishPVPEnemiesEnabled = "0", addonCombatRestrictionsForced = "0", addonPvPMatchRestrictionsForced = "0"},
        own = {[A] = {nameplateShowAll = "0", nameplateShowFriendlyPlayers = "0", nameplateMinAlpha = "0.6", nameplateShowEnemyTotems = "0", nameplateShowEnemyPets = "1", nameplateShowEnemyGuardians = "0"}, [B] = {nameplateShowAll = "1", nameplateShowFriendlyPlayers = "1", nameplateMinAlpha = "0.4", nameplateShowEnemyTotems = "1", nameplateShowEnemyPets = "0", nameplateShowEnemyGuardians = "0"}, [NEW] = {}},
        addons = {
            [A] = {SlideUI = true, Details = true, BetterBlizzFrames = true, SlideReplay = true}, -- Bagnon and BigWigs are off here
            [B] = {SlideUI = true, Details = true, BetterBlizzFrames = true, Bagnon = true, BigWigs = false},
            [NEW] = {SlideUI = true, Details = true, BetterBlizzFrames = true, Bagnon = true},
        },
        toggles = {[A] = {true, true, false, true, false, true, false}, [B] = {false, false, true, false, false, false, false}, [NEW] = {true, false, false, false, false, false, false}},
        layouts = {{layoutName = "Mine", layoutType = 1, systems = {}}, {layoutName = "Raid", layoutType = 1, systems = {}}, {layoutName = "Only here", layoutType = 2, systems = {}}},
        active = {[A .. 1] = 4, [A .. 2] = 5, [B .. 1] = 1, [NEW .. 1] = 1},
        chat = {[A] = chat(true), [B] = chat(false), [NEW] = chat(false)},
        macros = {{"a", "#showtooltip\n/cast [@party1]spell1"}, {"b", "/cast [@party2,help][@player]spell2"}, {"c", "#FrameSort EF2\n/cast [@arena2]spell3"}, {"d", "/say hello"}},
        saved = {},
    }
    world.before = loadstring("return " .. written({cvars = world.cvars, own = world.own, addons = world.addons, toggles = world.toggles, layouts = world.layouts, active = world.active, chat = world.chat, macros = world.macros}))()
else
    world = dofile(STATE)
end
local me, spec = ({A, A, A, B, B, A, A, A, NEW, B, B, A})[STEP], STEP == 3 and 2 or 1
if STEP == 8 then spec = 2 end
local start = world.addons[me].SlideUI -- not loaded where it is off
if not start then
    is("the addon is off where it should be", STEP == 8 or STEP == 11 or STEP == 12, true)
end
UnitGUID = function(unit) return unit == "player" and me or nil end
C_SpecializationInfo.GetSpecialization = function() return spec end
C_SpecializationInfo.GetSpecializationInfo = function(i) if i == 1 then return 253, "Beast Mastery" elseif i == 2 then return 254, "Marksmanship" end end
local function each(name) return name:find("^nameplate") ~= nil end
for name, value in pairs(W.cvars) do if each(name) then world.own[me][name] = world.own[me][name] or value else world.cvars[name] = world.cvars[name] == nil and value or world.cvars[name] end end
for name in pairs(W.cvars) do W.cvars[name] = nil end
if STEP == 1 then for _, who in ipairs({A, B}) do for name, value in pairs(world.own[me]) do world.own[who][name] = world.own[who][name] or value end end world.before.cvars, world.before.own = loadstring("return " .. written(world.cvars))(), loadstring("return " .. written(world.own))() end
setmetatable(W.cvars, {__index = function(_, name) return (each(name) and world.own[me] or world.cvars)[name] end, __newindex = function(_, name, value) (each(name) and world.own[me] or world.cvars)[name] = value end})
C_CVar.GetCVarInfo = function(name) return W.cvars[name], nil, not each(name), each(name) end
UIParent.GetHeight = function() return 768 / tonumber(W.cvars.uiScale) end
local NAMES = {"BetterBlizzFrames", "Bagnon", "BigWigs", "Details", "SlideReplay", "SlideUI"}
C_AddOns.DoesAddOnExist = function(name) return tContains(NAMES, name) end
local running = CopyTable(world.addons[me])
if PARTS then C_AddOns.IsAddOnLoaded = function(name) return running[name] == true end end
C_AddOns.GetNumAddOns = function() return #NAMES end
C_AddOns.GetAddOnName = function(i) return NAMES[i] end
C_AddOns.GetAddOnEnableState = function(name, who)
    if who then return world.addons[who][name] and 2 or 0 end
    local on, all = 0, 0
    for _, list in pairs(world.addons) do all, on = all + 1, on + (list[name] and 1 or 0) end
    return on == 0 and 0 or on == all and 2 or 1
end
local function switch(to) return function(name, who) for id, list in pairs(world.addons) do if not who or who == id then list[name] = to end end end end
C_AddOns.EnableAddOn, C_AddOns.DisableAddOn = switch(true), switch(false)
W.toggles = world.toggles[me]
SetActionBarToggles = function(...) world.toggles[me] = {...} W.toggles = world.toggles[me] end
W.wins = world.chat[me]
W.macros = world.macros
if W.pictures then W.pictures = nil end
EditMacro = function(i, _, _, body) world.macros[i - 120][2] = body end
-- Edit mode as the game does it: deleting a layout moves the numbers behind it, for every character and specialization.
local function slot() return me .. spec end
C_EditMode.GetLayouts = function() local list = CopyTable(world.layouts) return {layouts = list, activeLayout = world.active[slot()] or 1} end
C_EditMode.SetActiveLayout = function(i) assert(i >= 1 and i <= 3 + #world.layouts) world.active[slot()] = i end
C_EditMode.SaveLayouts = function(info) local list = {} for i = 4, #info.layouts do assert(info.layouts[i].layoutType ~= 0) list[#list + 1] = CopyTable(info.layouts[i]) end world.layouts = list end
C_EditMode.OnLayoutAdded = function(at, on) for key, active in pairs(world.active) do world.active[key] = active >= at and active + 1 or active end if on then world.active[slot()] = at end end
C_EditMode.OnLayoutDeleted = function(at) for key, active in pairs(world.active) do world.active[key] = active == at and 1 or active > at and active - 1 or active end end
local function activeName() local i = world.active[slot()] or 1 return i > 3 and world.layouts[i - 3].layoutName or "Preset " .. i end

local SAVED = {"SlideUISettings", "SlideUIProfiles", "SlideUIOptions", "SlideUIDB", "SlideUIStock"}
for _, name in ipairs(SAVED) do _G[name] = world.saved[name] end
for _, settings in pairs(SlideUIProfiles and SlideUIProfiles.list or {}) do settings.modules.map = false end -- needs a window that only tests.lua builds
local reloads = 0
FrameSortApi = nil
GAMERELOAD = function() reloads = reloads + 1 end
-- Modules find the rest of the game here, as in the test for WoW Forever.
Clamp = Clamp or function(value, low, high) return math.min(math.max(value, low), high) end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return {} end}
UIWidgetTopCenterContainerFrame.widgetFrames = {}
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
BARPARTS()
GAMEWINDOW()
local function text(what) for _, o in ipairs(allobjs) do if type(o.text) == "string" and o.text:find(what, 1, true) and visible(o) then return true end end return false end
local function login()
    local leaving = SlideUIProfiles and SlideUIProfiles.leaving and not SlideUIProfiles.leaving.done[me]
    fire("PLAYER_LOGIN")
    if leaving then for _ = 1, 8 do tick(0.5) end return end -- it listens to nothing else then
    fire("PLAYER_ENTERING_WORLD")
    for _ = 1, 3 do tick(0.5) end
end
-- Into an arena or out of it, for the files that change something there.
local function place(kind)
    W.inst = kind
    for i = 1, #allobjs do
        local o = allobjs[i]
        local call = o.kind ~= "text" and o.scripts.OnEvent
        local file = call and debug.getinfo(call).source:match("/(%a+)%.lua$")
        if file and tContains({"Nameplates", "Arena", "Sorting", "Reminders", "Game", "Minimap"}, file) then
            xpcall(call, geterrorhandler(), o, "PLAYER_ENTERING_WORLD")
        end
    end
    tick(1)
end

-- What differs from the first day. Only what is there: a setting nobody had before counts too.
local function differs(got, want, path, out)
    out = out or {}
    if type(got) == "table" and type(want) == "table" then
        for key in pairs(got) do differs(got[key], want[key], path .. "." .. tostring(key), out) end
        for key in pairs(want) do if got[key] == nil then differs(nil, want[key], path .. "." .. tostring(key), out) end end
    elseif got ~= want and not (tonumber(got) and tonumber(want) and math.abs(tonumber(got) - tonumber(want)) < 0.001) and not ((got or false) == (want or false)) then
        out[#out + 1] = path .. " " .. tostring(got) .. " for " .. tostring(want)
    end
    return out
end
local function heard(list) local out = {} for i, win in ipairs(list) do local kinds = {unpack(win.list)} table.sort(kinds) out[i] = (win.shown and win.name .. ":" .. table.concat(kinds, " ") or "") end return out end
local function compare(who, what)
    local was = world.before
    is(what .. " settings of the game", table.concat(differs(world.cvars, was.cvars, "account"), ", "), "")
    is(what .. " its own settings of the game", table.concat(differs(world.own[who], was.own[who], "own"), ", "), "")
    local addons, before = CopyTable(world.addons[who]), CopyTable(was.addons[who])
    addons.SlideUI, before.SlideUI = nil, nil
    is(what .. " addons", table.concat(differs(addons, before, "addon"), ", "), "")
    is(what .. " bars", table.concat(differs(world.toggles[who], was.toggles[who], "bar"), ", "), "")
    is(what .. " chat", table.concat(differs(heard(world.chat[who]), heard(was.chat[who]), "chat"), ", "), "")
    is(what .. " macros", table.concat(differs(world.macros, was.macros, "macro"), ", "), "")
    is(what .. " layouts", table.concat(differs(world.layouts, was.layouts, "layout"), ", "), "")
end

if STEP == 1 then
    login()
    is("asked", finds("Only some parts") ~= nil, true)
    is("the way back is told", text("Can be reset at any time"), true)
    if PARTS then SlideUIStage.show.scripts.OnClick(SlideUIStage.show) click("BetterBlizzFrames") end
    click(finds("Quick start") and "Quick start" or "Start")
    is("reload", reloads, 1)
    is("Slide UI's layout", activeName(), "Slide UI")
    if PARTS then
        is("the one kept stays on, for both", world.addons[A].BetterBlizzFrames and world.addons[B].BetterBlizzFrames and not ns.isOn("units"), true)
        world.addons[A].Details = true -- by hand, before the next login
    end
    is("addons off", not PARTS and world.addons[A].Details or world.addons[B].Details or false, false)
elseif STEP == 2 or STEP == 3 or STEP == 5 then
    login()
    if PARTS and STEP == 2 then
        is("not while everything is set", SlideUICard.shown and finds("Which one?") == nil, true)
        SlideUICard:Hide()
        tick(2)
        is("asked about the one switched on again", finds("Which one?") ~= nil and text("Damage meter") and not text("Player and target"), true)
        click("Reload to apply")
        is("theirs", world.addons[A].Details and world.addons[B].Details and not ns.isOn("meter"), true)
        SlideUIStage:Hide()
    elseif PARTS then
        is("nothing to ask", SlideUIStage and SlideUIStage.shown or false, false)
        is("both parts are theirs", ns.isOn("units") or ns.isOn("meter"), false)
    else
        for _, module in ipairs(ns.modules()) do ns.setOn(module.key, module.key ~= "map") end
    end
    is("Slide UI's layout", activeName(), "Slide UI")
    place("arena")
    if STEP == 2 then
        is("not asked again", (finds("Quick start") or finds("Start")), nil)
        place(nil) -- the next one closes the game inside
    end
elseif STEP == 4 then
    login()
    click(finds("Quick start") and "Quick start" or "Start")
    is("Slide UI's layout", activeName(), "Slide UI")
elseif STEP == 6 then
    login()
    is("settings changed meanwhile", #differs(world.cvars, world.before.cvars, "") > (FOREVER and 2 or 5), true)
    is("macros too", FOREVER or PARTS or #differs(world.macros, world.before.macros, "") > 1, true)
    is("and its own", #differs(world.own[A], world.before.own[A], "") > 1, true)
    place("arena") place(nil)
    SlideUI_Open()
    ns.openPage("about")
    W.combat = true click("Turn off") is("not in a fight", SlideUIStage and SlideUIStage.shown or false, false)
    W.combat = false click("Turn off")
    is("asked first", finds("Turn off Slide UI?") ~= nil and SlideUIProfiles.leaving == nil, true)
    click("Keep it")
    is("nothing happened", SlideUIProfiles.leaving == nil and (world.addons[A].Details or false) == PARTS, true)
    ns.askTurnOff()
    click("Turn it off")
    is("reload", reloads, 1)
    is("its old layout", activeName(), "Mine")
elseif STEP == 7 then
    login()
    compare(A, "first character:")
    is("layout", activeName(), "Mine")
    is("told", finds("Slide UI is off") ~= nil, true)
    is("what is left to do", text("switch once to Marksmanship and log in once with your other characters"), true)
    is("nothing of ours runs", ns.isOn("units"), false)
    is("still there for the other specialization", world.addons[A].SlideUI, true)
    SlideUIStage:Hide()
    spec = 2
    for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and debug.getinfo(call).source:find("/Suite.lua") then call(o, "PLAYER_SPECIALIZATION_CHANGED", "player") end end
    is("layout of the other specialization", activeName(), "Raid")
    is("no second window", SlideUIStage.shown, false)
    is("off here", world.addons[A].SlideUI, false)
    is("on there", world.addons[B].SlideUI, true)
    is("for the app its small addon", world.addons[A].SlideReplay, true)
elseif STEP == 9 then -- never seen by us
    login()
    is("a character that never had it: no window", SlideUIStage and SlideUIStage.shown or false, false)
    is("off there too", world.addons[NEW].SlideUI, false)
    is("addons stay on", world.addons[NEW].Details and world.addons[NEW].Bagnon, true)
elseif STEP == 10 then
    login()
    is("told once", finds("Slide UI is off") ~= nil and text("You can delete it now"), true)
    click("Reload")
    is("reload", reloads, 1)
    compare(B, "second character:")
    is("layout", activeName(), "Preset 1")
    is("gone everywhere", (world.addons[A].SlideUI or world.addons[B].SlideUI or world.addons[NEW].SlideUI) and SlideUIProfiles.leaving == nil, false)
elseif STEP == 12 then -- switched on again in the list of addons
    world.addons[A].SlideUI = true
    login()
    is("back: asked again", (finds("Quick start") or finds("Start")) ~= nil, true)
    is("back: its settings are still there", ns.saved.welcomed and ns.isOn("units"), true)
end
for _, name in ipairs(SAVED) do world.saved[name] = _G[name] end
local file = io.open(STATE, "w")
file:write("return " .. written(world))
file:close()
