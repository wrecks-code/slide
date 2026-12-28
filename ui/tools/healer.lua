-- A priest who just installed it: the question of the first /slide, then an arena as healer with focus, marks and enemies on mates.
local function is(name, a, b)
    print(a == b and "ok" or "FAIL", "healer " .. name, a == b and "" or tostring(a) .. " ~= " .. tostring(b))
end
geterrorhandler = function() return function(text) print("FAIL healer " .. tostring(text)) end end
W.addons = setmetatable({BetterBlizzPlates = 2, BugSack = 2, ["!BugGrabber"] = 2}, {__index = function() return 0 end})
W.spec, W.role = 256, "HEALER"
W.known = {[15487] = true}
W.loaded = {BugSack = true, ["!BugGrabber"] = true}
SlideUISettings = {welcomed = true, split = true, modules = {}} -- somebody who chose single parts
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
is("asks before it switches addons off", W.addons.BugSack, 2)
is("two addons that belong together are one question", finds("Addon errors") ~= nil and finds("BugSack") ~= nil and SlideUIStage.asks.choices[2] == nil, true)
do
    local reload, saves, tries = GAMERELOAD, 0, 0
    GAMERELOAD = function() tries = tries + 1 end
    local save = C_AddOns.SaveAddOns
    C_AddOns.SaveAddOns = function() saves = saves + 1 end
    local tile = SlideUIStage.choices[1].tiles[1]
    tile.scripts.OnClick(tile)
    click("Reload to apply")
    is("ours: off, saved once, reloaded", W.addons.BugSack == 0 and W.addons["!BugGrabber"] == 0 and saves == 1 and tries == 1, true)
    is("nothing else is set up by it", SlideUIProfiles.setUp[UnitGUID("player")].yes, nil)
    GAMERELOAD, C_AddOns.SaveAddOns = reload, save
    SlideUIStage:Hide()
    W.addons.BugSack, W.addons["!BugGrabber"], ns.saved.addonsOff = 2, 2, nil
    SlideUIProfiles.setUp, SlideUIProfiles.everywhere = nil, nil
    ns.startModules()
end
click("Keep both")
is("kept", W.addons.BugSack, 2)
ns.saved.partyAttackers = "numbers" -- off for everybody new
ns.startModules()
is("asks once", finds("Keep both"), nil)
W.inst, W.state = "arena", 3
ns.updateArena()
is("own frame stays without ours", PlayerFrame.alpha, 1)
W.inst, W.state = nil, 0
ns.updateArena()
ns.saved.welcomed = nil -- just installed
ns.setUp()
is("asks by itself at the first login", finds("Only some parts") ~= nil and not SlideUIWindow, true)
SlideUIStage:Hide()
ns.saved.welcomed = nil
SlashCmdList.SLIDEUI("")
is("first a choice", (finds("Quick start") or finds("Start")) ~= nil and not SlideUIWindow, true)
click("Only some parts")
is("then the settings", SlideUIWindow.shown, true)
SlideUIWindow:Hide()
SlashCmdList.SLIDEUI("")
is("not asked again", finds("Only some parts"), nil)
SlideUIWindow:Hide()
ns.saved.welcomed, ns.saved.modules = nil, {}
SlashCmdList.SLIDEUI("")
click(finds("Quick start") and "Quick start" or "Start") SlideUIStage:Hide()
is("everything on", ns.isOn("party") and ns.isOn("units") and ns.isOn("plates") and W.reloaded, true)
is("the old one makes room", W.addons.BetterBlizzPlates, 0)

for _, module in ipairs(ns.modules()) do
    ns.setOn(module.key, false)
end
for _, key in ipairs({"party", "enemies", "units", "calls"}) do
    ns.setOn(key, true)
end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
ns.startModules()
W.names = {player = "Me", party1 = "Ann", party2 = "Bo", arena1 = "Mage", arena2 = "Priest", arena3 = "Rogue",
    arena1target = "Ann", arena2target = "Ann", arena3target = "Me", target = "Rogue", focus = "Mage"}
W.inst, W.state, W.foes, W.specs, W.order, W.healer = "arena", 3, 3, 3, {"arena1", "arena2", "arena3"}, "arena2"
W.target, W.focus, W.marks = true, true, {arena1 = 8, party1 = 1}
local function hear(file, event, ...)
    for _, o in ipairs(allobjs) do
        local call = o.scripts.OnEvent
        if call and debug.getinfo(call).source:find("/" .. file .. ".lua") then
            call(o, event, ...)
        end
    end
end
hear("Frames", "PLAYER_ENTERING_WORLD")
tick(1)
local function under(o, top)
    while o and o ~= top do
        o = o.parent
    end
    return o == top
end
local function containers(top, filter)
    for _, o in ipairs(allobjs) do
        if o.kind == "AuraContainer" and under(o, top) and o.groups and o.groups[1] == filter then
            return o
        end
    end
end
local function rowOf(name)
    for _, key in ipairs({"party", "enemies"}) do
        for i = 1, 3 do
            local top = _G["SlideUI" .. key .. i]
            for _, o in ipairs(allobjs) do
                if o.kind == "text" and o.text == name and under(o, top) and top.shown then
                    return top
                end
            end
        end
    end
end
local ann, mage = rowOf("Ann"), rowOf("Mage")
local function tabs(top)
    local list = {}
    for _, o in ipairs(allobjs) do
        if o.w == 24 and o.h == 20 and under(o, top) and o.alpha == 1 then
            for _, text in ipairs(allobjs) do
                if text.kind == "text" and text.parent == o then
                    list[#list + 1] = text.text
                end
            end
        end
    end
    return table.concat(list, ",")
end
is("who is on Ann, without the healer", tabs(ann), "1")
is("and on yourself", tabs(rowOf("Me")), "3")
local function icons(top)
    local count = 0
    for _, o in ipairs(allobjs) do
        if o.w == 26 and o.h == 26 and o.spec and under(o, top) and o.alpha == 1 and o.shown then
            count = count + 1
        end
    end
    return count
end
is("no icons beside the numbers", icons(ann), 0)
ns.saved.partyAttackers = "icons"
tick(1)
is("as spec icons", icons(ann) .. icons(rowOf("Me")) .. tabs(ann), "11")
ns.saved.partyAttackers = "none"
tick(1)
is("or not at all", icons(ann) .. tabs(ann), "0")
ns.saved.partyAttackers = "numbers"
tick(1)
local function mark(top)
    for _, o in ipairs(allobjs) do
        if o.art and o.Draw and o.w == 24 and under(o, top) and o.shown then
            return o.art.cell
        end
    end
end
is("skull on the mage", mark(mage), 8)
is("star on Ann", mark(ann), 1)
is("none on the others", mark(rowOf("Me")), nil)
local function rows(unit)
    local count = 0
    for _, o in ipairs(allobjs) do
        if o.kind == "AuraContainer" and under(o, ann) and o.unit == unit and o.shown then
            count = count + 1
        end
    end
    return count
end
local with = rows("party1")
W.role = "DAMAGER"
hear("Frames", "PLAYER_SPECIALIZATION_CHANGED", "player")
is("two rows only while you heal", with - rows("party1"), 2)
W.role = "HEALER"
W.incoming, W.eaten = 20, 30
hear("Frames", "UNIT_HEAL_PREDICTION", "party1")
local heal, eaten = false, false
for _, o in ipairs(allobjs) do
    if o.kind == "StatusBar" and under(o, ann) then
        heal, eaten = heal or o.v == 20, eaten or o.v == 30
    end
end
is("healing on its way", heal, true)
is("and what swallows it", eaten, true)
-- The own kick
is("kick ready", ns.kickReady(), true)
W.cd[15487] = "cd"
is("kick gone", ns.kickReady(), false)
W.cast.arena1 = {tex = "bolt", fixed = false, spell = 1}
local bar = ns.castBar(UIParent, 200, 20, "enemies")
bar:SetUnit("arena1")
local function faint()
    for _, o in ipairs(allobjs) do
        if o.kind == "StatusBar" and under(o, bar) and o.alpha == 0.4 then
            return true
        end
    end
    return false
end
is("faint without a kick", faint(), true)
W.cd[15487] = nil
bar:SetUnit("arena1")
is("bright with one", faint(), false)
-- Focus in the open world
W.inst, W.state, W.foes, W.combat = nil, 0, 0, false
hear("Units", "PLAYER_ENTERING_WORLD")
hear("Units", "PLAYER_FOCUS_CHANGED")
local named = false
for _, o in ipairs(allobjs) do
    named = named or o.kind == "text" and o.text == "Mage" and under(o, SlideUIFocus)
end
is("focus frame", named and SlideUIFocus.watch, true)
-- The preview follows the switch for the percent
local function percent(on)
    ns.saved.targetHealth = on and "hurt" or "off"
    ns.setPreview(true)
    local seen
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and tostring(o.text) == "38" and under(o, SlideUITarget) then
            seen = math.max(seen or 0, o.alpha or 1)
        end
    end
    ns.setPreview(false)
    return seen
end
ns.saved.editPlace = "world"
is("preview with percent", percent(true), 1)
is("preview without", percent(false), 0)
ns.saved.editPlace = "arena"
ns.saved.targetHealth = nil
do
    local inst = W.inst
    W.inst = "arena"
    ns.setPreview(false)
    for key, list in pairs({party = {"saves", "partySaves"}, enemies = {"buffs", "enemiesBuffs"}}) do
        local group = ns.frameGroups[key]
        group.update()
        local icons = group.blocks[1][list[1]]
        is(list[2] .. " by default", group.blocks[1].unit ~= nil and icons.shown, true)
        ns.saved[list[2]] = false
        group.update()
        is(list[2] .. " off at once", icons.shown, false)
        ns.saved[list[2]] = true
        group.update()
        is(list[2] .. " on again", icons.shown, true)
    end
    W.inst = inst
end

-- What you heal with lights up without an enemy, what hurts doesn't.
do
    local inst, combat, target, foe, helpful = W.inst, W.combat, W.target, W.foe, C_Spell.IsSpellHelpful
    local HEAL, HURT = 2061, 585
    C_Spell.IsSpellHelpful = function(spell) return spell == HEAL end
    local function lit(spell)
        local file = C_Spell.GetSpellTexture(spell)
        for _, o in ipairs(allobjs) do
            if o.kind == "tex" and o.file == file and visible(o) then
                return true
            end
        end
        return false
    end
    ns.setOn("procs", true)
    W.inst, W.combat = "arena", true
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", HEAL)
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", HURT)
    for _, case in ipairs({{"nobody", false, false, true, false}, {"a friend", true, false, true, false}, {"an enemy", true, true, true, true}}) do
        W.target, W.foe = case[2], case[3]
        fire("PLAYER_TARGET_CHANGED")
        is("healing proc, target " .. case[1], lit(HEAL), case[4])
        is("damage proc, target " .. case[1], lit(HURT), case[5])
    end
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    is("no healing proc outside of fights", lit(HEAL), false)
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", HEAL)
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", HURT)
    C_Spell.IsSpellHelpful = helpful
    W.inst, W.combat, W.target, W.foe = inst, combat, target, foe
end

-- After the first login every table is your own, so a reset has something to go back to.
for key, value in pairs(ns.DEFAULTS) do
    if type(value) == "table" then
        is("own table: " .. key, ns.saved[key] ~= value, true)
    end
end
print("healer done")
