-- The class of whoever plays (who.sh): what is missing before a fight, its spells on the bar, its procs, and a fight.
-- covers: Needs Reminders Middle Resource Calls ClassCalls Forever Spells Dots Order ActionBars
-- server: tele name Slidetest ValleyOfTrials
-- say: .unaura all
Scene(function()
    local slot, i = 1, 1
    while slot <= 24 and C_SpellBook.GetSpellBookItemInfo(i, 0) do
        local spell = C_SpellBook.GetSpellBookItemInfo(i, 0)
        if spell.spellID and not spell.isPassive and not spell.isOffSpec and not InCombatLockdown() then
            C_SpellBook.PickupSpellBookItem(i, 0)
            PlaceAction(slot <= 12 and slot or slot + 48) -- the first bar and the one above it
            ClearCursor()
            slot = slot + 1
        end
        i = i + 1
    end
    local procs = SlideNS.PROC_BUFFS or {}
    note("class", UnitClass("player"), "level", UnitLevel("player"), "spells", slot - 1, "procs", #procs)
    wait(0.5) shot()
    server("npc add temp " .. FOE.id)
    hand("type /target " .. FOE.name)
    till("somebody to fight", 4, function() return UnitName("target") == FOE.name end)
    hand("type /startattack")
    till("a fight", 8, InCombatLockdown)
    wait(0.5) shot()
    hand("type /target " .. UnitName("player")) -- an aura goes to the target
    for n, proc in ipairs(procs) do
        server("aura " .. proc.buff) wait(0.4)
        if n % 3 == 0 or n == #procs then wait(0.3) shot() end
    end
    hand("type /target " .. FOE.name)
    if UnitName("target") == FOE.name then server("die") end
    till("the fight is over", 12, function() return not InCombatLockdown() end)
end)
