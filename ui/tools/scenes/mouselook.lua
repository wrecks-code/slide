-- Blocks of twelve buttons, in peace, with the bags, dead and in a fight. Play mouse before it and mouseback after it.
-- covers: BarBlocks
-- games: forever
-- server: tele name Slidetest ValleyOfTrials
MayDie = true
Scene(function()
    is("the layout", SlideNS.barShape(), "mouse")
    is("the blocks are on", SlideNS.isOn("blocks"), true)
    shot() wait(0.3)
    ToggleAllBags() wait(0.8) shot() wait(0.3) ToggleAllBags()
    server("npc add temp " .. FOE.id) wait(0.5)
    hand("type /target " .. FOE.name) hand("type /startattack")
    till("they fight", 8, InCombatLockdown) wait(1) shot() wait(0.3)
    server("die") wait(2) shot() wait(0.3)
    server("revive") wait(1)
end)
