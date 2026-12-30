-- Dead, then a ghost: what the bars, the frames and the reminders say then.
-- covers: ActionBars Needs Reminders Units Errors Asks
-- server: tele name Slidetest ValleyOfTrials
-- after: .npc add temp 3098
-- after: /target Slidetest
-- after: .die
-- after: /target Mottled Boar
MayDie = true
Scene(function()
    at(1, function() shot() end)
    at(14, function() note("target", UnitName("target"), "dead", UnitIsDeadOrGhost("player")) shot() end)
    at(16, function() RepopMe() end)
    at(21, function() note("ghost", UnitIsGhost("player")) shot() end)
    at(22, function() server("revive") server("tele Orgrimmar") end)
end)
