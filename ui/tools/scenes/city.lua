-- From outside into a city: the reminders for buffs go, those for food and reagents come, and all of them can be seen.
-- covers: Needs Theme
-- games: forever
-- server: tele name Slidetest Crossroads
-- wait: 5
Scene(function()
    at(0.5, function() note("resting", IsResting()) shot() end)
    at(1, function() server("tele Orgrimmar") end)
    at(7, function() is("in the city", IsResting(), true) shot() end)
end)
