-- The PvP crest inside your own frame: in peace, with a raid mark, in a fight.
-- covers: Units Frames
-- games: forever
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    server("pvp on") wait(1)
    is("open to attacks", UnitIsPVP("player"), true)
    shot() wait(0.3)
    server("npc add temp 3098") wait(0.5)
    hand("type /target Mottled Boar") hand("type /startattack")
    till("they fight", 8, InCombatLockdown) wait(0.7) shot() wait(0.3)
end)
