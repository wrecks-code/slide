-- The reminders above the character, clicked by hand: full bags open the bags, broken gear the character window.
-- covers: Needs
-- games: forever
Scene(function()
    local function on(word)
        for _, button in ipairs({SlideNS.elementFrame("needs").body:GetChildren()}) do
            if button:IsObjectType("Button") and button:IsShown() and button.from == word then
                local x, y = button:GetCenter()
                local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
                return ("click %d %d"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440)
            end
        end
    end
    local full = C_Container.CalculateTotalNumberOfFreeBagSlots
    C_Container.CalculateTotalNumberOfFreeBagSlots = function() return 0 end
    stand("GetInventoryItemDurability", function(slot) if slot == INVSLOT_CHEST then return 1, 100 end end)
    till("both reminders are there", 5, function() return on("Full bags") and on("Damaged gear") end)
    shot()
    hand(on("Damaged gear"))
    till("the character window opens", 5, function() return CharacterFrame:IsShown() end)
    shot() wait(0.5)
    HideUIPanel(CharacterFrame) wait(0.5)
    hand(on("Full bags"))
    till("the bags open", 5, function() return SlideUIBags and SlideUIBags:IsShown() end)
    wait(0.5) shot()
    C_Container.CalculateTotalNumberOfFreeBagSlots = full
end)
