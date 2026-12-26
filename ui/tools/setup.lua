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
is("asks", finds("Set up and play") ~= nil and finds("4 addons") ~= nil, true) -- the plugin counts with its addon, Zygor stays by itself
is("nothing before the answer", on[me].Details and active() == "the game's", true)
is("the name instead of a title", SlideUIStage.brand.shown and not SlideUIStage.title.shown and not SlideUIStage.stroke.shown, true)
picture(SlideUIStage, "setup")
if os.getenv("SHOTS") then
    click("Choose addons")
    picture(SlideUIStage, "setuplist")
end
if not os.getenv("SHOTS") then click("Choose addons") end
is("what clashes can't stay", finds("Built into Slide UI, so always off") ~= nil, true)
for _, o in ipairs(allobjs) do if o.entry and o.entry[1] == "Details" then is("no box for it", o.box.shown, false) o.scripts.OnClick(o) is("no choice either", o.entry.keep, nil) end end
click("Zygor")
is("counts along", finds("5 addons") ~= nil, true)
click("Zygor")
is("and back", finds("4 addons") ~= nil, true)
click("For all my characters") -- off
click("Set up and play")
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
SlideUI_Open() ns.openPage("profiles")
W.combat = true click("Start") is("not in a fight", SlideUIWindow.shown and finds("Set up and play"), nil)
W.combat = false click("Start") is("the settings make room", SlideUIWindow.shown, false)
click("Choose addons")
is("again whenever you ask", finds("Set up and play") ~= nil and finds("Zygor") ~= nil, true)
is("what is off can be chosen too", finds("ArenaCoach") ~= nil, true)
is("but not what clashes", finds("Details"), nil)
is("none goes off, so nothing about it", finds("switched off"), nil)
click("Set up and play")
SlideUIStage:Hide()
is("a chosen one comes on", on[me].Zygor, true)
is("and on all characters", on["Player-1-C"].Zygor, true)
is("this one too", on["Player-1-C"].SlideUI, true)
ns.setUp() -- as after the reload
for _, o in ipairs(allobjs) do if o.text and o.text:find("^All set") then picture(o.parent, "ready") end end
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
click("Set up and play")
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
is("for the others only what is left", finds("Settings") ~= nil and finds("Choose addons") == nil and finds("For all my characters") == nil, true)
if os.getenv("O") then for _, o in ipairs(allobjs) do if o.parent == UIParent and o ~= SlideUIStage then o.shown = false end end for _, o in ipairs(allobjs) do if o.scripts.OnUpdate and debug.getinfo(o.scripts.OnUpdate).source:find("Theme.lua") then o.scripts.OnUpdate(o, 1) end end svg(os.getenv("O") .. "next.svg", 1.5) end
is("one click on every character", finds("Set up and play") ~= nil and active() == "the game's" and not W.toggles[2], true)
is("not told before it is true", cards() - seen, 0)
click("Set up and play")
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
is("set up without a click before: asked after all", finds("Set up and play") ~= nil, true)
click("Set up and play")
SlideUIStage:Hide()
ns.setUp()
W.layouts.activeLayout = 4
ns.setUp()
is("a layout you choose later stays", finds("Set up and play") == nil and active(), "Mine")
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
for i = 1, 5 do W.layouts.layouts[i] = {layoutName = "L" .. i, layoutType = 1, systems = {}} end
ns.takeLook()
is("never one too many", #W.layouts.layouts, 5)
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
    is("new: the short window", finds("Settings") ~= nil and finds("Choose addons") == nil, true)
    click("Set up and play")
    SlideUIStage:Hide()
    is("new: the same goes off", on[me].Details or on[me].BetterBlizzFrames or on[me].ArenaCoach, nil)
    SlideUIProfiles.ready = nil
    SlideUIProfiles.everywhere.Details = nil
    character("Player-1-O")
    ns.setUp()
    is("new: an unknown one is asked about", finds("Choose addons") ~= nil, true)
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
        return SlideUIStage.shown and finds("Choose myself") ~= nil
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
    is("fresh: back after the fight", SlideUIStage.shown and W.alone and finds("Choose myself") ~= nil, true)
    fight(true)
    W.combat = false
    is("fresh: a fight, and asked again at the next login", login(), true)
    click("Choose myself")
    is("fresh: chosen myself, the settings", SlideUIWindow.shown and not SlideUIStage.shown, true)
    SlideUIWindow:Hide()
    is("fresh: answered, so never again", login(), false)
    fight(true) fight(false)
    is("fresh: nor after a fight", finds("Choose myself"), nil)
    fresh("Player-1-T")
    login()
    if not ns.forever then
        local function kinds()
            local on = {}
            for _, kind in ipairs({"setup", "defend", "kick", "peel", "tranq", "cleanse"}) do on[#on + 1] = ns.db[kind] and kind or nil end
            return table.concat(on, " ")
        end
        local function ticked()
            local on = {}
            for place, tile in ipairs(SlideUIStage.choices[3].tiles) do on[#on + 1] = tile.shown and tile.tick.shown and place or nil end
            return table.concat(on, " ")
        end
        is("alerts: the important ones are chosen", SlideUIStage.picked[3], 2)
        is("alerts: with a tick, and only three to choose from", ticked() == "2" and finds("My own"), nil)
        click("Set up and play")
        is("alerts: untouched, only the important ones", ns.isOn("procs") and kinds(), "setup defend")
        fresh("Player-1-T") login() click("All") click("Set up and play")
        is("alerts: all", ns.isOn("procs") and kinds(), "setup defend kick peel tranq cleanse")
        fresh("Player-1-T") login() click("None") click("Set up and play")
        is("alerts: none, no procs either", not ns.isOn("procs") and not ns.isOn("calls") and kinds(), "")
        fresh("Player-1-T") ns.saved.kick = false login()
        is("alerts: what you set yourself is chosen already", SlideUIStage.picked[3] == 4 and finds("Stays the way you have set it.") ~= nil, true)
        is("alerts: with a tick, and only there", ticked(), "4")
        click("All") click("My own")
        click("Set up and play")
        is("alerts: still your mix", kinds(), "setup defend peel tranq cleanse")
        fresh("Player-1-T") login() click("Important") click("Choose myself")
        is("alerts: only the big button counts", ns.db.tranq, true)
        ns.saved.peel, ns.saved.tranq, ns.saved.cleanse = false, false, false
        fresh("Player-1-T") login()
    end
    click("Set up and play")
    fight(true) fight(false)
    is("fresh: set up, no fight brings it back", SlideUIStage.shown, false)
    is("fresh: set up, everything is on", ns.isOn("units") and ns.isOn("actionbars") and not login(), true)
end
-- Bars, fading and alerts are chosen in the first window, in pictures that move under the mouse.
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
        ns.saved.welcomed, ns.saved.modules, ns.saved.fadeWhen, ns.saved.fadeMultiBarLeft = nil, {}, "rest", 0
        ns.saved.setup, ns.saved.defend, ns.saved.kick, ns.saved.peel, ns.saved.tranq, ns.saved.cleanse = true, true, false, false, false, false
        W.layouts, W.toggles = {activeLayout = 1, layouts = {}}, before
        character("Player-1-V")
        ns.welcome(function() end)
    end
    local function chosen(row) for i, tile in ipairs(SlideUIStage.choices[row].tiles) do if tile.shown and tile.tick.shown then return tile.label.text end end end
    local function again() SlideUIStage:Hide() ns.setUp(true) end
    local function go() click("Set up and play") SlideUIStage:Hide() end
    local rows = {}
    new({true, false, false, false, false, true, false})
    is("bars: three rows are chosen, and faint out of combat", chosen(1) .. ", " .. chosen(2), "Three rows, Out of combat")
    go()
    for i = 1, 3 do local how, at = stand(i) rows[i] = how .. " " .. math.floor(at.offsetY) end
    is("three rows of twelve, one above the other", table.concat(rows, ", "), "1x12 48, 1x12 86, 1x12 124")
    is("only what you need is on", toggles(), "1100")
    is("it knows what stands", ns.barShape(), "three")
    is("the fifth bar is no longer hidden", ns.saved.fadeMultiBarLeft, 1)
    again() click("Two rows") go()
    is("two rows, the third bar goes", ns.barShape() .. toggles(), "two1000")
    again() click("12-button mouse") go()
    is("blocks for the mouse, all five bars", ns.barShape() .. toggles() .. stand(1) .. " " .. stand(3), "mouse11112x4 4x3")
    is("Shift and Ctrl beside it", stand(4), "3x4")
    for _, system in ipairs(W.layouts.layouts[1].systems) do if system.system == 0 and system.systemIndex == 1 then system.settings[5].value = 10 end end
    ns.setOn("blocks", true)
    again()
    is("moved by hand: that is chosen, as your own", chosen(1), "My own")
    click("Three rows") go()
    is("rows switch the blocks off", ns.barShape() .. tostring(ns.isOn("blocks")), "threefalse")
    again() click("My own") go()
    is("and your own comes back as it was", ns.barShape() .. tostring(ns.isOn("blocks")) .. W.layouts.layouts[1].systems[1].settings[5].value, "owntrue10")
    again() go()
    is("no other choice, nothing changes", ns.barShape() .. tostring(ns.isOn("blocks")), "owntrue")
    ns.setOn("blocks", false)
    new({true, true, true, true, false, true, false})
    go()
    is("bars you had on stay, beside the rows", toggles() .. stand(4) .. " " .. stand(5), "11113x4 3x4")
    new({true, false, false, false, false, true, false})
    click("Never") click("Two rows") if not ns.forever then click("All") end go()
    is("all three at once", ns.saved.fadeWhen .. ns.barShape() .. tostring(ns.forever or ns.saved.tranq), "nevertwotrue")
    -- The pictures: still by themselves, moving under the mouse, still again.
    new({true, false, false, false, false, true, false})
    for number, row in ipairs(SlideUIStage.choices) do
        for i, tile in ipairs(row.tiles) do
            if tile.shown then
                local function state() local all = {} for _, o in ipairs(allobjs) do local up = o while up and up ~= tile.scene do up = up.parent end if up then local _, y = rect(o) all[#all + 1] = ("%.2f %.1f"):format(o.alpha or 1, y) end end return table.concat(all, " ") end
                local still, seen, moves = state(), {}, 0
                row.scripts.OnUpdate(row, 0.05)
                is("picture " .. number .. "." .. i .. " waits for the mouse", state() == still, true)
                tile.scripts.OnEnter(tile)
                is("and tells about itself", row.words.text, SlideUIStage.asks.choices[number].list[i][2])
                for _ = 1, 60 do row.scripts.OnUpdate(row, 0.05) local now = state() if not seen[now] then seen[now], moves = true, moves + 1 end end
                is("moves under it", moves > 5 or number == 3 and i == 1, true)
                tile.scripts.OnLeave(tile)
                is("and is as before", state() == still and row.words.text == SlideUIStage.asks.choices[number].list[SlideUIStage.picked[number]][2], true)
            end
        end
    end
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
    click("Set up and play")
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
    ns.startModules()
    is("icons: gone after the reload", value, "0")
    value = "1"
    ns.startModules()
    is("icons: yours if you want them later", value, "1")
    C_CVar.GetCVar, C_CVar.SetCVar = get, set
end

-- What nothing of ours replaces is named at once. DBM stays the way BigWigs does, and only one of the two comes on by itself.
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
        click("Set up and play")
        SlideUIStage:Hide()
        local list = {}
        for name in pairs(on[me]) do list[#list + 1] = name end
        table.sort(list)
        return table.concat(list, " ")
    end
    local all = {"BigWigs", "DBM-Core", "Details", "SlideUI", "TomTom"}
    ask(all, {"DBM-Core", "Details", "TomTom"})
    is("no replacement: named at once", finds("TomTom") ~= nil and finds("Not built into Slide UI. Click what stays on") ~= nil, true)
    is("what we replace is only a number", finds("Details") == nil and finds("2 addons") ~= nil, true)
    is("DBM is not among them", finds("DBM-Core"), nil)
    is("DBM stays without a click, BigWigs stays off", after(), "DBM-Core SlideUI")
    ask(all, {"DBM-Core", "Details", "TomTom"})
    click("TomTom")
    is("clicked: still there, and counted", finds("TomTom") ~= nil and finds("1 addon") ~= nil, true)
    is("and it stays", after(), "DBM-Core SlideUI TomTom")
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
            for i = 1, count do list[i] = {NAMES[(i * 5 + count) % #NAMES + 1] .. (i % 3 == 0 and extra or ""), 1, on = true, keep = i % 2 == 0 or nil, fixed = i % 4 == 0 or nil} end
            ns.ask({title = ns.NAME, line = "Welcome, Wommwammwumm", list = list, listName = "Choose addons", action = {"Set up and play"}, other = {"Not now"}})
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
    ns.ask({title = "Many", list = many, listName = "Choose addons", action = {"Go"}, other = {"Not now"}})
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
