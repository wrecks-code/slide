-- A fight with somebody in front of you: target, nameplate, damage meter, and that nothing complains when it begins and ends.
-- covers: Units Nameplates Middle Frames Threat Bars Dots Theme Blocks Reminders QuestSign Talk
-- server: tele name Slidetest ValleyOfTrials
-- after: /target Mottled Boar
-- after: /startattack
Scene(function()
    server("npc add temp 3098")
    at(12, function() note("target", UnitName("target"), "fighting", InCombatLockdown()) shot() end)
    at(13, function() server("tele Orgrimmar") end) -- out of the fight, for the next scene
end)
