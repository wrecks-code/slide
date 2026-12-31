-- Diminishing returns on the nameplate of an enemy in the open: a mage turns one into a sheep, again and again.
-- covers: Returns Nameplates
-- server: tele name Slidetest Crossroads
MayDie = true
Scene(function()
    server("bot add 2 alliance")
    wait(6)
    if not UnitIsPVP("player") then hand("type /pvp") end
    server("modify hp 300000")
    local sheep = C_Spell.GetSpellName(118)
    note("class", UnitClass("player"), "knows it", C_SpellBook.IsSpellKnown(118))
    if not C_SpellBook.IsSpellKnown(118) then server("learn 118") wait(1) end
    server("bot fight")
    till("a nameplate", 15, function() return #C_NamePlate.GetNamePlates() >= 1 end)
    hand("type /targetenemy")
    till("the target", 5, function() return UnitIsPlayer("target") end)
    server("bot stop")
    local function running() return SlideNS.ownReturns("target") end
    for i = 1, 3 do
        hand("type /cast " .. sheep) wait(3)
        local one = running()[1]
        note("cast " .. i, #running(), one and one.times, one and one.immune, one and one.start and GetTime() - one.start)
        shot()
        if one and not one.start then hand("type /startattack") wait(4) hand("type /stopattack") shot() end
    end
    is("one kind runs", #running(), 1)
    note("the game's own event", SlideUIProfiles.returnsOutside)
    server("bot gone")
end)
