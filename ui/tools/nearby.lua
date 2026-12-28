-- Enemy players outside: one word, never a flood.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "nearby " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL nearby " .. tostring(text)) end end
fire("PLAYER_LOGIN")
local now, inside, resting, sounds = 1000, false, false, 0
GetTime = function() return now end
IsInInstance = function() return inside, inside and "pvp" or "none" end
IsResting = function() return resting end
UnitOnTaxi, UnitIsDeadOrGhost = function() return false end, function() return false end
ns.isSample, ns.play = function() return false end, function() sounds = sounds + 1 end
W.pvp = "contested"
local people = {player = {level = 30, side = "Alliance"}}
UnitIsPlayer = function(unit) return people[unit] ~= nil and not people[unit].npc end
UnitCanAttack = function(unit) return people[unit] ~= nil and not people[unit].peaceful end
UnitGUID = function(unit) return "Player-" .. unit end
UnitLevel = function(unit) return people[unit].level end
UnitClass = function() return "Rogue", "ROGUE" end
UnitFactionGroup = function(unit) return people[unit].side or "Horde" end
ns.fullName = function(unit) return "Name " .. unit end
local events, note
for _, one in ipairs(allobjs) do
    local act, step = one.scripts.OnEvent, one.scripts.OnUpdate
    if act and debug.getinfo(act).source:find("Nearby.lua", 1, true) then events = one end
    if step and debug.getinfo(step).source:find("Nearby.lua", 1, true) then note = one end
end
note.shown = false
local function meet(unit, about)
    people[unit] = about or {level = 30}
    events.scripts.OnEvent(events, "NAME_PLATE_UNIT_ADDED", unit)
    return note.shown and note.word.text or nil
end
local function wait(seconds)
    now = now + seconds
    if note.shown then note.scripts.OnUpdate(note, 0.1) end
end
is("a creature", meet("wolf", {level = 30, npc = true}), nil)
is("who can't attack you", meet("calm", {level = 30, peaceful = true}), nil)
is("a duel", meet("friend", {level = 30, side = "Alliance"}), nil)
is("far weaker", meet("small", {level = 22}), nil)
resting = true
is("in a city", meet("a"), nil)
resting, inside = false, true
is("in a battleground", meet("a"), nil)
inside, W.pvp = false, "sanctuary"
is("where nobody may fight", meet("a"), nil)
W.pvp = "contested"
is("one", meet("a"), "Rogue 30")
is("quiet from the start", sounds, 0)
is("a second one at once", meet("b"), "2 enemies")
wait(5)
is("gone after a moment", note.shown, false)
is("the same one again", meet("a"), nil)
is("too soon for the next", meet("c"), nil)
wait(31)
ns.db.nearbySound = "ready"
is("the next", meet("skull", {level = -1}), "Rogue ??")
is("with a sound", sounds, 1)
wait(400)
meet("a")
wait(400)
is("still around", meet("a"), nil)
wait(700)
is("long gone, back again", meet("a"), "Rogue 30")
for i = 1, 6 do meet("crowd" .. i) end
wait(40)
is("a crowd is a battle", meet("late"), nil)
wait(400)
is("and then as before", meet("later"), "Rogue 30")
wait(400)
ns.isCounting = function() return true end
meet("pull")
is("below the countdown of a pull", select(2, rect(note)) + select(4, rect(note)) <= select(2, rect(note.parent)) + select(4, rect(note.parent)) - 68, true)
