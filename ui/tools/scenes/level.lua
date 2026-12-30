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
    local most = select(4, GetBuildInfo()) < 20000 and 60 or 90 -- whoever stays low falls at once in the next fight
    at(7, function() server("levelup " .. most - UnitLevel("player")) end)
    at(9, function() is("back at the top", UnitLevel("player"), most) end)
end)
