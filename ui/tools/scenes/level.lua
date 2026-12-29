-- A new level: experience, what the trainer has now, new spells on the bar.
-- covers: Experience Learning TrainerPages Spells Everyday
-- server: character level Slidetest 19
-- server: tele name Slidetest Crossroads
Scene(function()
    is("at level 19", UnitLevel("player"), 19)
    at(0.5, function() server("modify xp 5000") end)
    at(2, shot)
    at(2.5, function() server("levelup 1") end)
    at(4, function() is("a new level", UnitLevel("player") >= 20, true) shot() end)
    at(6, shot)
    at(7, function() server("levelup " .. (GetMaxPlayerLevel and math.max(1, 60 - UnitLevel("player")) or 40)) end)
end)
