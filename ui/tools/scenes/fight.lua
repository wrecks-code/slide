-- A fight with somebody in front of you: target, nameplate, damage meter, both signs of a fight and their switches, and that nothing
-- complains when it begins and ends.
-- covers: Units Nameplates Middle Frames Threat Bars Dots Theme Blocks Reminders QuestSign Talk
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local function begin()
        server("npc add temp " .. FOE.id) wait(0.8)
        hand("type /target " .. FOE.name)
        till("somebody to fight", 5, function() return UnitExists("target") end)
        hand("type /startattack")
    end
    local own = SlideUIFight
    begin()
    till("they fight", 8, InCombatLockdown)
    wait(0.3) shot()
    if own then is("crossed swords on your own frame", own:IsVisible(), true) end
    wait(3) shot()
    if own then
        SlideNS.saved.playerFight = false SlideNS.apply() wait(0.3)
        is("switched off", own:IsVisible(), false)
        SlideNS.saved.playerFight = true SlideNS.apply()
    end
    finish(20)
    wait(0.5) shot()
    if own then is("none after the fight", own:IsVisible(), false) end
    server("tele Orgrimmar") -- out of the fight, for the next scene
end)
