-- Into a dungeon with four others: what Slide shows there, a pull of three elites, the map, and the way out.
-- covers: Game Windows Middle Nameplates Units Frames Rounds Everyday Calls Raid
-- server: tele name Slidetest Orgrimmar
Scene(function()
    server("bot add 4") wait(5)
    till("a group of five", 20, function() server("bot group") wait(1) return GetNumGroupMembers() == 5 end)
    server("tele SlideDungeon")
    till("in a dungeon", 25, function() return select(2, IsInInstance()) == "party" end)
    wait(2) server("bot here") wait(5) shot()
    till("the others are here", 8, function() return UnitIsVisible("party1") end)
    for _ = 1, 3 do server("npc add temp 4540") end
    hand("type /target Scarlet Monk")
    server("bot fight") -- in there an addon cannot say anything once the fight is on
    hand("type /startattack")
    till("they fight", 10, InCombatLockdown)
    wait(1.5) shot() wait(3) shot()
    till("the fight is over", 40, function() return not InCombatLockdown() end)
    shot()
    ToggleWorldMap() wait(3) shot() ToggleWorldMap()
    server("bot gone") C_PartyInfo.LeaveParty() wait(1)
    server("tele Orgrimmar") wait(3)
end)
