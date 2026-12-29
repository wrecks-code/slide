-- Crafting: the cast bar shows what is made, the first of how many, and the profession window.
-- covers: Blocks Middle Professions Recipes
-- games: forever
-- say: .learn 3908
-- say: .learn 2963
-- say: .setskill 197 75 75
-- wait: 2
-- after: /cast Tailoring
-- after: click 1016 1040
Scene(function()
    for slot = 1, 3 do -- room for the cloth
        local item = C_Container.GetContainerItemInfo(0, slot)
        if item then server("additem " .. item.itemID .. " -" .. item.stackCount) end
    end
    at(0.7, function() server("additem 2589 20") end)
    at(1.5, function() note("known", C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(2963), "cloth", C_Item.GetItemCount(2589)) end)
    for second = 4, 13.5, 0.5 do
        at(second, function()
            local name, _, icon = UnitCastingInfo("player")
            if name and not SceneSeen then SceneSeen = true note("casting", name, "the game's icon", icon, "the item's", C_Item.GetItemIconByID(2996)) shot() end
        end)
    end
    at(5, function() note("window", ProfessionsFrame and ProfessionsFrame:IsVisible()) shot() end)
    at(14, function() is("something was made", SceneSeen, true) end)
end)
