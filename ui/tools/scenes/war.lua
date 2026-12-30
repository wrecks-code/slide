-- Players against players in the open: enemies of every class around you, their nameplates, casts, debuffs, and dying to them.
-- covers: Nameplates Units Frames Dots Reminders Middle Calls ClassCalls Versus Windows Nearby
-- server: tele name Slidetest Crossroads
MayDie = true
Scene(function()
    server("bot add 6 alliance")
    wait(8) shot()
    if not UnitIsPVP("player") then hand("type /pvp") end
    server("modify hp 300000") -- six at once, and there should be something to see
    server("bot fight")
    till("their nameplates", 15, function() return #C_NamePlate.GetNamePlates() >= 2 end)
    hand("type /targetenemy")
    till("one is the target", 5, function() return UnitIsPlayer("target") end)
    hand("type /startattack")
    till("they fight", 10, InCombatLockdown)
    shot() wait(4) shot() wait(4) shot()
    note("dead", UnitIsDead("player"))
    server("bot stop") server("bot gone")
    if UnitIsDead("player") then server("revive") end
    wait(1)
end)
