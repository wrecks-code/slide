-- Settings from Gatefall UI and Kill Window Companion move in (OWN=1 CASE=...). OLD=<a saved file> takes that in place of the made up one.
--   stub: the empty folder with the old name, twice in a row   asleep: the same, switched off on this character
--   running: the old addon itself is on   sleeping: it is there, but off here   broken: on, but the game doesn't load it
--   fresh: nothing from before   late: Slide UI was used before the empty folder came   app: only Kill Window Companion
local case = os.getenv("CASE")
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "former " .. case .. ", " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL former " .. case .. " " .. tostring(text)) end end
local ME, MATE = "Player-1-0A1B2C3D", "Player-1-0D4E5F60"
UnitGUID = function() return ME end
C_Timer.After = function(_, call) table.insert(LATER, call) end
LATER = {}
local function later()
    local list = LATER
    LATER = {}
    for _, call in ipairs(list) do call() end
end
local function same(a, b, path)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b, path
    end
    for key in pairs(a) do
        local fine, where = same(a[key], b[key], path .. "." .. tostring(key))
        if not fine then return false, where end
    end
    for key in pairs(b) do
        if a[key] == nil then return false, path .. "." .. tostring(key) end
    end
    return true
end

-- As the game writes it: the profile in use twice, as a copy.
local function oldFile()
    if os.getenv("OLD") then
        dofile(os.getenv("OLD"))
        return
    end
    local default = {
        welcomed = true, whole = true, trades = true, teamed = true, calmer = true, queueMoved = true, castMoved = true, platesStay = true, oneCall = true,
        soloQueues = true, split = true, parted = true, guardians = true, roomy = true, queueCentred = true, glass = 0.85, font = "narrow", barLook = "soft",
        colorSet = "redgreen", colors = {low = {1, 0.8, 0.1}}, teamOrder = "youFirst", enemyHealer = 2, platesLong = 250, unitsScale = 1.15, fadeWhen = "city", fadeTo = 0.4,
        modules = {units = true, actionbars = true, plates = true, chat = false, meter = false, sorting = true}, ignored = {[193455] = true}, seen = {[259489] = "HUNTER"},
        lists = {plates = {[589] = false, [980] = true}}, places = {queue = {"LEFT", "LEFT", 78, -148.7}, target = {"CENTER", "CENTER", 300, -120}},
        windows = {CharacterFrame = {100, 700}}, addonsOff = {Details = true, KillWindowCompanion = true, sArena_Reloaded = true},
        replaced = {["KillWindowCompanion" .. ME] = true}, blockMultiBarLeft = 4, names = {["1"] = "a mate"},
    }
    GatefallProfiles = {
        list = {Default = default, Healer = {welcomed = true, modules = {units = false}, glass = 0.5, addonsOff = {Bagnon = true}}},
        used = {[MATE] = "Healer"}, specs = {[ME] = {[259] = "Default", [257] = "Healer"}},
        everywhere = {Details = true, KillWindowCompanion = true}, kept = {ZygorGuidesViewer = true},
        setUp = {[ME] = {yes = true, fit = true, icons = true, asked = {Details = true, KillWindowCompanion = true}, looks = {[ME .. "#1"] = true}}},
        placed = {Zygor = {[ME] = "Gatefall UI", [MATE] = "Default"}, BigWigs = {}}, refit = {},
        before = {all = {["nameplateStackingTypes#1"] = {key = "plates", cvar = "nameplateStackingTypes", bit = 1, was = false, ours = true}}, [ME] = {}},
        barsBefore = {[ME] = {true, false, false, false, false}}, layoutBefore = {[ME .. "#1"] = "Modern"}, chatTabs = {[ME] = {party = 5, raid = 6}},
        typed = {"/gf", "/reload"}, shuffle = {{won = 4, lost = 2}}, stancesMiddle = true, errors = {{message = "an old one", count = 2, time = 1, session = 1}},
        cost = {arena = {session = 1, samples = 4, ours = 0.08}}, memory = {session = 1, "arena 12.1"},
    }
    GatefallSettings = CopyTable(default)
    GatefallStock = {chars = {[ME] = {name = "A mage", items = {[2589] = 40}}}, warband = {[2589] = 200}, prices = {["A realm"] = {at = 1798000000, list = {[2589] = 1200}}}}
    GatefallUIOptions = {recording = true, phone = false}
    GatefallUIDB = {"1798000000|" .. ME .. ":1850:12:1900", "1798000900|" .. ME .. ":1862:-9:1888"}
end

-- The game's list of addons. on: 0 or 2, demand: loads only when asked, broken: too old for the game.
local list, saves = {}, 0
C_AddOns.DoesAddOnExist = function(name) return list[name] ~= nil end
C_AddOns.IsAddOnLoadOnDemand = function(name) return list[name] ~= nil and list[name].demand == true end
C_AddOns.IsAddOnLoaded = function(name) return list[name] ~= nil and list[name].loaded == true end
C_AddOns.GetAddOnEnableState = function(name) return list[name] and list[name].on or 0 end
C_AddOns.EnableAddOn = function(name) if list[name] then list[name].on = 2 end end
C_AddOns.DisableAddOn = function(name) if list[name] then list[name].on = 0 end end
C_AddOns.GetNumAddOns = function() local n = 0 for _ in pairs(list) do n = n + 1 end return n end
C_AddOns.GetAddOnName = function(i) local names = {} for name in pairs(list) do names[#names + 1] = name end table.sort(names) return names[i] end
C_AddOns.SaveAddOns = function() saves = saves + 1 end
local reads = 0
C_AddOns.LoadAddOn = function(name)
    local one = list[name]
    if not one or not one.demand or one.on == 0 then return false end
    if not one.loaded then
        one.loaded, reads = true, reads + 1
        oldFile()
    end
    return true
end
list.SlideUI = {on = 2, loaded = true}

-- Keys and macros.
local keys = {F5 = "CLICK GatefallJoinShuffle:LeftButton", ["SHIFT-E"] = "CLICK GatefallEat:LeftButton", Q = "TARGETNEARESTENEMY"}
local kept = 0
GetBindingKey = function(command)
    local found = {}
    for key, what in pairs(keys) do if what == command then found[#found + 1] = key end end
    return unpack(found)
end
SetBinding = function(key, command) assert(not W.combat, "keys in a fight") keys[key] = command return true end
GetCurrentBindingSet = function() return 2 end
SaveBindings = function(set) assert(set == 2) kept = kept + 1 end
local macros = {"#showtooltip\n#Gatefall x E1\n/cast [mod:shift,@focus,harm,nodead][@none,exists,nodead][]Polymorph", "/click GatefallEat\n/say Gatefall is a nice word", "/cast Fireball"}
GetNumMacros = function() return 2, 1 end
GetMacroInfo = function(index) return "a macro", 1, macros[index <= 2 and index or index - Constants.MacroConsts.MAX_ACCOUNT_MACROS + 2] end
local written = 0
EditMacro = function(index, _, _, body)
    assert(not W.combat, "macros in a fight")
    macros[index <= 2 and index or index - Constants.MacroConsts.MAX_ACCOUNT_MACROS + 2], written = body, written + 1
end

local former
for _, o in ipairs(allobjs) do
    if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("Former.lua") then former = o end
end
local started, bootAll = 0, boot
function boot()
    bootAll()
    for _, module in ipairs(ns.modules()) do module.start = nil end
end
local begin = ns.startModules
ns.startModules = function() started = started + 1 begin() end
local function login()
    boot()
    fire("PLAYER_LOGIN")
    former.scripts.OnEvent(former, "PLAYER_ENTERING_WORLD")
end
local function asked()
    return SlideUIStage ~= nil and SlideUIStage.shown and SlideUIStage.line.text:find("Gatefall UI is now Slide UI", 1, true) ~= nil
end
local function press()
    SlideUIStage.go.scripts[SlideUIStage.go == SlideUIStage.reload and "PreClick" or "OnClick"](SlideUIStage.go)
end

-- What comes out is what went in, but for the names of the old addons.
local function checkAll()
    local want = CopyTable(GatefallProfiles)
    local function drop(from, name) if from then from[name] = nil end end
    for _, settings in pairs(want.list) do
        drop(settings.addonsOff, "KillWindowCompanion")
        for key in pairs(settings.replaced or {}) do if key:find("^KillWindow") then settings.replaced[key] = nil end end
    end
    drop(want.everywhere, "KillWindowCompanion")
    for _, mine in pairs(want.setUp or {}) do drop(mine.asked, "KillWindowCompanion") end
    for _, notes in pairs(want.placed or {}) do for who, name in pairs(notes) do if name == "Gatefall UI" then notes[who] = "Slide UI" end end end
    want.tookOver = true
    local fine, where = same(want, SlideUIProfiles, "profiles")
    is("every profile is the same", fine or where, true)
    fine, where = same(GatefallStock or {}, SlideUIStock or {}, "stock")
    is("what everybody has, and prices", fine or where, true)
    fine, where = same(GatefallUIOptions or {}, SlideUIOptions, "options")
    is("the switches of the app", fine or where, true)
    fine, where = same(GatefallUIDB or {}, SlideUIDB or {}, "ratings")
    is("ratings of the matches", fine or where, true)
    is("a copy, the old ones stay", SlideUIProfiles ~= GatefallProfiles and SlideUIProfiles.list.Default ~= GatefallProfiles.list.Default, true)
end

if case == "stub" or case == "asleep" then
    list.GatefallUI = {on = case == "stub" and 2 or 0, demand = true}
    boot()
    is("the old file is read", reads, 1)
    checkAll()
    is("the empty folder stays on until all is on the disk", list.GatefallUI.on, 2)
    fire("PLAYER_LOGIN")
    is("started", started, 1)
    is("the profile in use", ns.profile(), "Default")
    if not os.getenv("OLD") then
        is("a setting", ns.saved.glass .. ns.saved.font .. ns.saved.platesLong .. ns.saved.enemyHealer, "0.85narrow2502")
        is("a place", ns.saved.places.target[3], 300)
        is("a module that was off", ns.isOn("chat"), false)
        is("a list of spells", ns.saved.lists.plates[589], false)
        is("who has another profile", SlideUIProfiles.used[MATE], "Healer")
    end
    W.combat = true
    former.scripts.OnEvent(former, "PLAYER_ENTERING_WORLD")
    is("nothing in a fight", kept + written, 0)
    W.combat = false
    former.scripts.OnEvent(former, "PLAYER_REGEN_ENABLED")
    is("keys", keys.F5 .. keys["SHIFT-E"] .. keys.Q, "CLICK SlideUIJoinShuffle:LeftButtonCLICK SlideUIEat:LeftButtonTARGETNEARESTENEMY")
    is("saved once", kept, 1)
    is("the mark in a macro", macros[1], "#showtooltip\n#Slide x E1\n/cast [mod:shift,@focus,harm,nodead][@none,exists,nodead][]Polymorph")
    is("a click in a macro, not other words", macros[2], "/click SlideUIEat\n/say Gatefall is a nice word")
    is("two of them written", written, 2)
    is("the mark works", ns.sortedMacro(macros[1], {{unit = "arena2"}}, {}), "#showtooltip\n#Slide x E1\n/cast [mod:shift,@focus,harm,nodead][@arena2,exists,nodead][]Polymorph")
    -- The second login: what was saved comes back from the disk.
    ns.saved.glass = 0.7
    local before = {CopyTable(SlideUIProfiles), CopyTable(SlideUIStock), CopyTable(SlideUIOptions), CopyTable(SlideUIDB or {})}
    GatefallProfiles.list.Default.glass, GatefallUIOptions.phone = 0.1, true
    ns.applyLook = ns.applyColors -- fonts are only put on once
    login()
    local fine, where = same(before, {SlideUIProfiles, SlideUIStock, SlideUIOptions, SlideUIDB or {}}, "all")
    is("the second login changes nothing", fine or where, true)
    is("no key and no macro twice", kept .. written, "12")
    is("now the empty folder goes", list.GatefallUI.on, 0)
    is("its data stays as it was", GatefallProfiles.list.Default.addonsOff ~= nil, true)
    list.GatefallUI.loaded = false
    login()
    is("and is not read again", reads .. list.GatefallUI.on, "10")
    is("never asked", asked() or false, false)
    list.KillWindowCompanion = {on = 0}
    ns.oldAddonsBack()
    is("test off doesn't bring the old ones back", list.KillWindowCompanion.on, 0)
elseif case == "running" then
    oldFile()
    list.GatefallUI, list.KillWindowCompanion = {on = 2, loaded = true}, {on = 0}
    GatefallUI_Open = function() end
    KillWindowCompanion = {home = "GatefallUI", IsOn = function() return true end}
    SLASH_GATEFALL1 = "/gf"
    login()
    later()
    is("nothing of ours starts", started, 0)
    is("asks for a reload", asked(), true)
    is("no command of ours", SlashCmdList.SLIDEUI, nil)
    is("only the old one tells the app", SlideReplay.IsOn("phone") or not KillWindowCompanion.IsOn("phone"), false)
    is("keys stay with the old one", keys.F5, "CLICK GatefallJoinShuffle:LeftButton")
    is("on until the button is pressed", list.GatefallUI.on, 2)
    -- Whatever happens meanwhile must not break something.
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnEvent
        if call and debug.getinfo(call).source:find("SlideUI") then
            for event in pairs(o.events or {}) do
                local fine, text = event == "PLAYER_LOGIN" -- that comes once
                if not fine then fine, text = pcall(call, o, event, "player", 1, 1) end
                if not fine then is(event .. " without a start", text, "") end
            end
        end
    end
    SlideUI_Open()
    is("its button in the game asks too", asked(), true)
    GatefallProfiles.list.Default.glass = 0.33 -- changed in the old one meanwhile
    press()
    is("the old one goes", list.GatefallUI.on, 0)
    is("kept by the game", saves > 0, true)
    is("the newest is taken", SlideUIProfiles.list.Default.glass, 0.33)
    checkAll()
elseif case == "sleeping" then
    list.GatefallUI = {on = 0}
    login()
    later()
    is("asks before anything new begins", asked() and started == 0 and SlideUIProfiles == nil, true)
    press()
    is("the old one comes on once, to be read", list.GatefallUI.on, 2)
elseif case == "broken" then
    list.GatefallUI = {on = 2}
    login()
    is("starts anew", started, 1)
elseif case == "fresh" then
    login()
    later()
    is("starts", started, 1)
    is("nobody hears of old names", asked() or false, false)
    is("nothing taken", SlideUIProfiles.tookOver, nil)
elseif case == "late" then
    list.GatefallUI = {on = 2, demand = true}
    SlideUIProfiles, SlideUISettings = {list = {Default = {glass = 0.6, modules = {}}}, used = {}}, {glass = 0.6}
    SlideUIOptions = {}
    boot()
    is("the old ones are back", SlideUIProfiles.list.Default.glass, GatefallProfiles.list.Default.glass)
    is("the new ones stay beside them", SlideUIProfiles.list["Slide UI, Default"].glass, 0.6)
elseif case == "app" then
    list.KillWindowCompanion = {on = 2, loaded = true}
    KillWindowCompanionOptions = {recording = true, phone = false}
    local open = function() end
    KillWindowCompanion = {home = "KillWindowCompanion", IsOn = function(key) return KillWindowCompanionOptions[key] end, start = open}
    login()
    is("its switches move in", SlideUIOptions.recording == true and SlideUIOptions.phone == false, true)
    is("it is silent at once", KillWindowCompanion.IsOn("recording") or KillWindowCompanion.start ~= nil, false)
    is("and off from the next login on", list.KillWindowCompanion.on, 0)
    is("ours goes on", SlideReplay.IsOn("recording"), true)
    is("the old commands lead here", SLASH_SLIDEREPLAY1 .. SLASH_SLIDEREPLAY2 .. SLASH_SLIDEREPLAY3, "/slidereplay/kwc/killwindow")
    is("these too", SLASH_SLIDEUI1 .. SLASH_SLIDEUI2 .. SLASH_SLIDEUI3, "/slide/gf/gatefall")
end
