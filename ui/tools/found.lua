-- Addons nobody told us about, known by what they show: each part that can be found, and what must not raise a question.
local FOREVER, SHOTS = os.getenv("FOREVER") == "1", os.getenv("SHOTS")
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "found " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL found " .. tostring(text)) end end
local ME, on, runs, made = "Player-1-A", {}, {}, {}
UnitGUID = function() return ME end
C_AddOns.GetAddOnEnableState = function(name) return on[name] and 2 or 0 end
C_AddOns.EnableAddOn = function(name) on[name] = true end
C_AddOns.DisableAddOn = function(name) on[name] = nil end
C_AddOns.IsAddOnLoaded = function(name) return runs[name] == true end
local installed = {}
C_AddOns.DoesAddOnExist = function(name) return tContains(installed, name) end
C_AddOns.GetNumAddOns = function() return #installed end
C_AddOns.GetAddOnName = function(i) return installed[i] end
C_EditMode.OnLayoutDeleted = function() end
UIParent.GetHeight = function() return 768 / tonumber(W.cvars.uiScale or 0.64) end
W.cvars.uiScale, W.cvars.useUiScale = "0.64", "0"
local party, raid = 0, 0
IsInRaid = function() return raid > 0 end
IsInGroup = function() return party + raid > 0 end
GetNumSubgroupMembers = function() return party end
GetNumGroupMembers = function() return raid > 0 and raid or party > 0 and party + 1 or 0 end
UnitExists = function(unit) return unit == "player" end
SlideUISettings = {}
CreateFrame("Frame", "SlideUIBags", UIParent):Hide()
for _, module in ipairs(ns.modules()) do module.start, module.stop = module.start and function() end, nil end
fire("PLAYER_LOGIN")
local function send(event, ...)
    for _, one in ipairs(allobjs) do
        if one.heard and one.heard[event] and (debug.getinfo(one.scripts.OnEvent).source:find("/Suite.lua") or debug.getinfo(one.scripts.OnEvent).source:find("/Found.lua")) then one.scripts.OnEvent(one, event, ...) end
    end
end
local later = {}
C_Timer.After = function(seconds, call) if seconds < 0.1 then call() else later[#later + 1] = call end end
local function pass() for _ = 1, 3 do local due = later later = {} for _, call in ipairs(due) do call() end end tick(2) end

local function asked() return SlideUIStage ~= nil and SlideUIStage.shown and SlideUIStage.title.text == "Which one?" and SlideUIStage.title.shown end
local function rows()
    if not asked() then return "" end
    local out = {}
    for _, choice in ipairs(SlideUIStage.asks.choices) do out[#out + 1] = choice.title .. ": " .. choice.list[2][1] end
    table.sort(out)
    return table.concat(out, ", ")
end
local function login()
    if SlideUIStage then SlideUIStage:Hide() end
    if SlideUICard then SlideUICard:Hide() end
    runs = {}
    for name in pairs(on) do runs[name] = true end
    SlideUIProfiles.ready = nil
    for _, frame in ipairs(made) do frame.shown = frame.made == nil or on[frame.made] == true end
    ns.openSettings(ns.saved)
    ns.saved.welcomed = true
    ns.startModules()
    pass()
end
local function new(...)
    for _, frame in ipairs(made) do frame.shown, frame.parent = false, nil end
    made, installed, on, party, raid = {}, {"SlideUI", ...}, {}, 0, 0
    for _, name in ipairs(installed) do on[name] = true end
    for _, key in ipairs({"ready", "setUp", "everywhere", "kept", "theirs", "found", "addonsBefore", "leaving"}) do SlideUIProfiles[key] = nil end
    SlideUIProfiles.setUp = {[ME] = {yes = true, fit = true, icons = true, asked = {}, looks = {[ns.lookSlot()] = true}}}
    ns.saved.modules, ns.saved.addonsOff = {}, nil
    for _, module in ipairs(ns.modules()) do ns.saved.modules[module.key] = true end
end
local function frame(kind, parent, addon, template, file)
    local one = CreateFrame(kind, nil, parent or UIParent, template)
    one.source = addon and "Interface/AddOns/" .. addon .. "/" .. (file or "Frames.lua") .. ":12" or nil
    one:SetSize(120, 40)
    one:SetPoint("CENTER")
    if parent == nil then made[#made + 1], one.made = one, addon end
    return one
end
local function unitButton(parent, addon, unit, file)
    local button = frame("Button", parent, addon, "SecureUnitButtonTemplate", file)
    button:SetAttribute("unit", unit)
    local bar = frame("StatusBar", button, addon, nil, file)
    bar:SetSize(110, 20)
    return button
end
local function group(addon, unit, count, source)
    local header = frame("Frame", nil, addon, "SecureGroupHeaderTemplate")
    for i = 1, count do
        local button = unitButton(header, addon, unit .. i)
        button.source = source or button.source
        header:SetAttribute("child" .. i, button)
    end
    return header
end
local function pair(addon, file)
    unitButton(nil, addon, "player", file)
    local target = unitButton(nil, addon, "target", file)
    RegisterUnitWatch(target)
    return target
end
local function joined(p, r) party, raid = p, r send("GROUP_ROSTER_UPDATE") pass() end
local function go(what) click(what) SlideUIStage:Hide() end
local function choose(tile) tile = SlideUIStage.choices[1].tiles[tile] tile.scripts.OnClick(tile) end
local GAME = "Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.lua:180"

-- Player and target.
new("SomeFrames") pair("SomeFrames") login()
is("player and target", rows(), "Player and target: SomeFrames")
if SHOTS then
    for _ = 1, 40 do SlideUIStage.scripts.OnUpdate(SlideUIStage, 0.05) end
    for _, o in ipairs(allobjs) do if o ~= SlideUIStage and o.parent == UIParent then o.shown = false end end
    SlideUIStage:SetAlpha(1)
    svg(SHOTS .. "partsfound.svg", 1.3)
    return
end
choose(2)
go("Reload to apply")
is("theirs: ours goes off", ns.isOn("units"), false)
login()
is("theirs: not asked again", rows() .. tostring(ns.isOn("units")), "false")
on.SomeFrames = nil login()
is("its addon is off: ours again", ns.isOn("units"), true)
on.SomeFrames = true login()
is("on again: theirs, without a question", rows() .. tostring(ns.isOn("units")), "false")
SlideUIProfiles.found.Gone = {"units"} on.Gone = nil
ns.turnOff()
is("turned off: nothing is remembered", SlideUIProfiles.found == nil and SlideUIProfiles.theirs == nil, true)

new("SomeFrames") pair("SomeFrames") login()
go("Keep both") login()
is("both: not asked again", rows(), "")
on.SomeFrames = nil login() on.SomeFrames = true login()
is("both: a new clash is a new question", rows(), "Player and target: SomeFrames")
go("Keep both") login()
group("SomeFrames", "raid", 10)
if not FOREVER then
    joined(0, 10)
    is("both: another part of it is a question of its own", rows(), "Raid frames: SomeFrames")
end

new("SomeFrames") pair("SomeFrames") login()
choose(1) go("Reload to apply")
is("ours: the addon goes off", on.SomeFrames == nil and ns.isOn("units"), true)
login()
is("ours: not asked again", rows(), "")

-- In a group and in a raid. The game itself makes the buttons in a header.
if ns.isOn("party") then
    new("SomeGroup") login()
    is("alone: nothing to see", rows(), "")
    group("SomeGroup", "party", 4, GAME) joined(4, 0)
    is("a party comes together", rows(), "Party frames: SomeGroup")
end
new("SomeGroup") group("SomeGroup", "party", 1) login() joined(4, 0)
is("one friend is not the party", rows(), "")
if ns.isOn("raid") then
    new("SomeRaid") login() group("SomeRaid", "raid", 20, GAME) joined(0, 20)
    is("a raid comes together", rows(), "Raid frames: SomeRaid")
    new("SomeRaid") login() group("SomeRaid", "raid", 20, GAME)
    W.combat = true joined(0, 20)
    is("not in a fight", rows(), "")
    W.combat = false tick(2)
    is("but after it", rows(), "Raid frames: SomeRaid")
    new("SomeTanks") login() group("SomeTanks", "raid", 2, GAME) joined(0, 20)
    is("two tanks are not the raid", rows(), "")
end
new("SomeArena")
for i = 1, 3 do RegisterUnitWatch(unitButton(nil, "SomeArena", "arena" .. i)) end
login()
is("arena opponents, also while nobody is there", rows(), FOREVER and "" or "Arena frames: SomeArena")

-- Action bars.
local function buttons(addon, count)
    local bar = frame("Frame", nil, addon)
    for i = 1, count do
        local button = frame("Button", bar, addon, "SecureActionButtonTemplate")
        button:SetSize(36, 36) button:SetAttribute("type", "action") button:SetAttribute("action", i)
    end
end
local before = ActionButton1.shown
new("SomeBars") buttons("SomeBars", 12) ActionButton1.shown = true login()
is("more buttons beside the game's bars", rows(), "")
ActionButton1.shown = false login()
is("action bars", rows(), "Action bars, Action bar layout: SomeBars")
ActionButton1.shown = before

-- Nameplates: a bar over every enemy, and still there two seconds later. Ours hide all of it meanwhile.
local function plates(addon, count, wide, stays)
    W.plates = {}
    for i = 1, 3 do
        local plate = PLATE("nameplate" .. i, {name = "Enemy" .. i})
        plate.unitToken = "nameplate" .. i
        for _, child in ipairs(made) do if child.parent == plate then child.parent = nil end end
        if i <= count then
            local own = frame("Frame", plate, addon)
            made[#made + 1] = own
            frame("StatusBar", own, addon):SetSize(wide, 12)
        end
    end
    send("NAME_PLATE_UNIT_ADDED", "nameplate1")
    if not stays then pass() return end
    local due = later later = {} for _, call in ipairs(due) do call() end
    for _, own in ipairs(made) do own.shown = false end
    pass()
end
new("SomePlates") login() plates("SomePlates", 3, 110)
is("nameplates", rows(), "Nameplates: SomePlates")
new("SomePlates") login() W.inst = "party" plates("SomePlates", 3, 110)
is("nameplates in a dungeon: not there", rows(), "")
W.inst = nil plates("SomePlates", 3, 110)
is("but back outside", rows(), "Nameplates: SomePlates")
new("SomeTimer") login() plates("SomeTimer", 1, 110)
is("a bar over one of them", rows(), "")
new("SomeTimer") login() plates("SomeTimer", 3, 30)
is("small bars on the plates", rows(), "")
new("SomeTimer") login() plates("SomeTimer", 3, 110, true)
is("bars that go away again", rows(), "")
W.plates = {}

-- Bags: a window full of squares that comes and goes with ours.
local function window(addon, count)
    local one = frame("Frame", nil, addon)
    one:SetSize(400, 400)
    for _ = 1, count do frame("Button", one, addon):SetSize(37, 37) end
    return one
end
local function bagged(one, goes)
    one.shown = true SlideUIBags:Show() pass()
    if goes then one.shown = false end
    SlideUIBags:Hide() pass()
end
do
    new("SomeBags") login() bagged(window("SomeBags", 40), true)
    is("bags", rows(), "Bags: SomeBags")
    new("SomeBags") login() bagged(window("SomeBags", 40), false)
    is("squares that stay are something else", rows(), "")
    new("SomeBags") login() bagged(window("SomeBags", 5), true)
    is("a few squares too", rows(), "")
end

-- What must not raise it.
new("Icons") do
    local button = unitButton(nil, nil, "player") button.source = "Interface/AddOns/Blizzard_UnitFrame/PlayerFrame.lua:3"
    local other = unitButton(nil, nil, "target") other.source = button.source
    frame("Frame", button, "Icons") frame("Button", other, "Icons")
    frame("StatusBar", nil, "Icons")
end login()
is("icons on the game's frames", rows(), "")
new("Clicks") frame("Button", nil, "Clicks", "SecureActionButtonTemplate"):SetAttribute("unit", "player") frame("Button", nil, "Clicks", "SecureActionButtonTemplate"):SetAttribute("unit", "target") login()
is("click casting without a bar", rows(), "")
new("Hidden") pair("Hidden").source = nil login()
is("no word of who made one", rows(), "")
new("Secret") pair("Secret") for _, one in ipairs(made) do one.source = SECRET or W.SECRET end login()
is("a secret source", rows(), "")
for _, where in ipairs({"[string \"loaded\"]:1", "...ddOns/SomeFrames/Frames.lua:4", "Interface/AddOns/NotThere/Frames.lua:4", "Interface/AddOns/", "*unknown*", ""}) do
    new("SomeFrames") pair("SomeFrames") for _, one in ipairs(made) do one.source = where end login()
    is("an unclear path: " .. where, rows(), "")
end
new("Lender") pair("Lender", "Libs/LibFrames/Frames.lua") login()
is("made by a library in another addon", rows(), "")
new("MyWeakAuras", "WeakAuras") pair("WeakAuras") login()
is("WeakAuras", rows(), "")
new("ElvUI", "ElvUI_More") on.ElvUI = true pair("ElvUI_More") login()
is("what belongs to a known one is that one's matter", rows():find("ElvUI_More"), nil)
new("SomeFrames") pair("SomeFrames") for _, one in ipairs(made) do one.alpha = 0 end UnregisterUnitWatch(made[2]) login()
is("there but not to be seen", rows(), "")
new("SomeFrames") pair("SomeFrames") ns.saved.modules.units = false login()
is("ours is off anyway", rows(), "")
new("SomeFrames") pair("SomeFrames") W.inst = "arena" login()
is("not in an arena", rows(), "")
W.inst = nil
new("SomeFrames") login()
local walked, children = 0, M.GetChildren
M.GetChildren = function(...) walked = walked + 1 return children(...) end
for _ = 1, 20 do send("GROUP_ROSTER_UPDATE") pass() end
is("alone nothing is looked at again", walked, 0)
party = 4 for _ = 1, 20 do send("GROUP_ROSTER_UPDATE") end pass()
local once = walked
for _ = 1, 20 do send("GROUP_ROSTER_UPDATE") pass() end
is("a group is looked at once", walked == once and once > 0, true)
M.GetChildren = children

-- The first window: kept there, so it is asked about after the reload.
new("SomeFrames") pair("SomeFrames")
SlideUIProfiles.setUp = nil
ns.openSettings(ns.saved) ns.saved.welcomed = nil
runs = {SomeFrames = true}
ns.startModules() pass()
SlideUIStage.show.scripts.OnClick(SlideUIStage.show)
for _, o in ipairs(allobjs) do if o.entry and o.entry.all and tContains(o.entry.all, "SomeFrames") and visible(o) then o.scripts.OnClick(o) break end end
go(finds("Quick start") and "Quick start" or "Start")
is("kept in the first window", on.SomeFrames, true)
SlideUIStage:Hide()
runs, SlideUIProfiles.ready = {SomeFrames = true}, true
SlideUIProfiles.setUp[ME].fit = true
ns.saved.welcomed = true
ns.startModules() pass()
if SlideUIStage.shown and not asked() then go("Reload") SlideUIProfiles.ready = true ns.startModules() pass() end
is("first everything is set", SlideUICard.shown and rows(), "")
SlideUICard:Hide() tick(2)
is("and asked about after it", rows(), "Player and target: SomeFrames")
