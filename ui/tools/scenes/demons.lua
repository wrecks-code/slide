-- A warlock's demons: what each one has learned no longer stands as open in the book.
-- covers: Learning TrainerPages
-- games: forever
Scene(function()
    if select(2, UnitClass("player")) ~= "WARLOCK" then note("only for a warlock: ./who.sh forever WARLOCK") return end
    for _, line in ipairs({"learn 688", "learn 697", "learn 712", "learn 691"}) do server(line) end
    wait(1)
    local bank = Enum.SpellBookSpellBank.Pet
    local function open(kind)
        local names = {}
        for _, group in ipairs(SlideNS.allToLearn(60)) do
            for _, one in ipairs(group.list) do
                if one.pet == kind then names[#names + 1] = C_Spell.GetSpellName(one.spell) .. " " .. (C_Spell.GetSpellSubtext(one.spell) or "") end
            end
        end
        return names
    end
    note("before", SlideNS.petHint())
    for _, demon in ipairs({{"Imp", 688}, {"Voidwalker", 697}, {"Succubus", 712}, {"Felhunter", 691}}) do
        server("cast " .. demon[2] .. " triggered")
        till(demon[1] .. " is there", 8, function() return UnitCreatureFamily("pet") == demon[1] and C_SpellBook.HasPetSpells() end)
        wait(1.5)
        local has = {}
        for slot = 1, C_SpellBook.HasPetSpells() or 0 do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            if item then has[#has + 1] = tostring(item.name) .. "/" .. tostring(item.subName) .. "/" .. tostring(item.spellID) end
        end
        note(demon[1] .. " has", table.concat(has, ", "))
        note(demon[1] .. " still open", table.concat(open(demon[1]), ", "))
    end
    is("no hint any more", SlideNS.petHint(), nil)
end)
