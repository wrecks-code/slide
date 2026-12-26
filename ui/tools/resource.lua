-- What a class builds up and spends (CLASS=ROGUE): how many fields, how many full, and when it shows at all.
local class = os.getenv("CLASS")
local function is(name, a, b)
    print(a == b and "ok" or "FAIL", class .. " " .. name, a == b and "" or tostring(a) .. " ~= " .. tostring(b))
end
geterrorhandler = function() return function(text) print("FAIL " .. class .. " " .. tostring(text)) end end
SlideUISettings = {modules = {}}
for _, module in ipairs(ns.modules()) do
    SlideUISettings.modules[module.key] = module.key == "resource"
end
-- {spec, what is there, fields, full ones}
local CASES = {
    ROGUE = {{259, {points = 3, pointsMax = 7}, 7, 3}},
    DRUID = {{103, {points = 2, form = 1}, 5, 2}},
    PALADIN = {{70, {points = 4}, 5, 4}},
    WARLOCK = {{265, {points = 3}, 5, 3}, {267, {points = 25}, 5, 2}},
    EVOKER = {{1467, {points = 5, pointsMax = 6}, 6, 5}},
    DEATHKNIGHT = {{251, {runes = {[2] = 995, [5] = 998}}, 6, 4}},
    MONK = {{269, {points = 1}, 5, 1}, {268, {stagger = 40}, 1, 0}},
    MAGE = {{62, {points = 4, pointsMax = 4}, 4, 4}, {64, {stacks = {[205473] = 3}}, 5, 3}},
    SHAMAN = {{263, {stacks = {[344179] = 7}}, 10, 7}},
    HUNTER = {{255, {stacks = {[260286] = 2}}, 3, 2}},
    DEMONHUNTER = {{1480, {stacks = {[1225789] = 50}}, 1, 1}},
}
local NOTHING = {ROGUE = nil, SHAMAN = 262, HUNTER = 253, MAGE = 63, MONK = 270, DEMONHUNTER = 577}
W.spec = CASES[class][1][1]
fire("PLAYER_LOGIN")
local ears
for _, o in ipairs(allobjs) do
    if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("/Resource.lua") then
        ears = o
    end
end
local function draw(event)
    ears.scripts.OnEvent(ears, event or "UNIT_POWER_FREQUENT", "player")
end
local function count()
    local fields, full = 0, 0
    for _, o in ipairs(allobjs) do
        if o.kind == "StatusBar" and o.h == 10 and o.mark and visible(o) then
            fields = fields + 1
            full = full + (type(o.v) == "number" and type(o.hi) == "number" and o.v >= o.hi and 1 or 0)
        end
    end
    return fields, full
end
for _, case in ipairs(CASES[class]) do
    W.spec = case[1]
    for _, key in ipairs({"points", "pointsMax", "form", "runes", "stagger", "stacks"}) do
        W[key] = case[2][key]
    end
    W.inst, W.combat = nil, false
    draw("PLAYER_ENTERING_WORLD")
    is(case[1] .. " away while nothing happens", (count()), 0)
    W.combat = true
    draw("UNIT_AURA")
    draw()
    local fields, full = count()
    is(case[1] .. " fields in a fight", fields, case[3])
    is(case[1] .. " full ones", full, case[4])
    local left, right = math.huge, 0
    for _, o in ipairs(allobjs) do
        if o.kind == "StatusBar" and o.h == 10 and o.mark and visible(o) then
            local x, _, wide = rect(o)
            left, right = math.min(left, x), math.max(right, x + wide)
        end
    end
    is(case[1] .. " in the middle of the screen", math.abs((left + right) / 2 - UIParent:GetWidth() / 2) < 1, true)
    W.combat, W.inst = false, "arena"
    draw()
    is(case[1] .. " in arenas from the start", (count()), case[3])
    if case[2].stacks then
        W.hideStacks = true
        draw()
        is(case[1] .. " away where the game keeps the stacks secret", (count()), 0)
        W.hideStacks = false
    elseif not case[2].runes then
        local power, most, stagger = UnitPower, UnitPowerMax, UnitStagger
        UnitPower, UnitStagger = function() return W.SECRET end, function() return W.SECRET end
        UnitPowerMax = function() return W.SECRET end
        draw()
        UnitPower, UnitPowerMax, UnitStagger = power, most, stagger
        local still = 0
        for _, o in ipairs(allobjs) do
            still = still + (o.kind == "StatusBar" and o.h == 10 and o.mark and visible(o) and 1 or 0)
        end
        is(case[1] .. " a secret amount changes nothing", still, case[3])
    end
end
if NOTHING[class] then
    W.spec = NOTHING[class]
    draw()
    is("nothing for a spec without", (count()), 0)
end
if class == "DRUID" then
    W.form = 5
    draw()
    is("not as a bear", (count()), 0)
elseif class == "ROGUE" then
    W.charged = {2}
    draw()
    local marks = 0
    for _, o in ipairs(allobjs) do
        marks = marks + (o.mark and o.mark.shown and 1 or 0)
    end
    is("a charged point is marked", marks, 1)
    is("the game's own row is gone", RogueComboPointBarFrame.alpha, 0)
end
ns.setPreview(true)
W.spec = CASES[class][1][1]
ns.apply()
is("the row below your character is gone too", PersonalResourceDisplayFrame.ClassFrameContainer.alpha, 0)
is("preview", count() > 0, true)
