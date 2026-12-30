-- Every specialization of the class of whoever plays (who.sh): its resource, its icon, its spells on the bar, and a fight with each.
-- covers: Middle Resource Reminders Spells Units Windows
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
-- say: .unaura all
Scene(function()
    local specs = C_SpecializationInfo
    for number = 1, specs.GetNumSpecializationsForClassID(select(3, UnitClass("player"))) do
        local _, name, _, icon = specs.GetSpecializationInfo(number)
        if specs.GetSpecialization() ~= number then
            specs.SetSpecialization(number)
        end
        if till(name, 12, function() return specs.GetSpecialization() == number end) then
            wait(1.5)
            local slot, i = 1, 1
            while slot <= 12 and C_SpellBook.GetSpellBookItemInfo(i, 0) do
                local spell = C_SpellBook.GetSpellBookItemInfo(i, 0)
                if spell.spellID and not spell.isPassive and not spell.isOffSpec and not InCombatLockdown() then
                    C_SpellBook.PickupSpellBookItem(i, 0) PlaceAction(slot) ClearCursor()
                    slot = slot + 1
                end
                i = i + 1
            end
            local power, token = UnitPowerType("player")
            note(name, "icon", icon, "spells", slot - 1, token or power)
            server("npc add temp " .. FOE.id)
            hand("type /target " .. FOE.name)
            hand("type /startattack")
            till("a fight as " .. name, 8, InCombatLockdown)
            wait(3) shot()
            finish(15) hand("type .npc delete") wait(0.5)
        end
    end
end)
