-- The reminders above the character, clicked by hand: full bags open the bags, broken gear shows the way (more in way.lua).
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
    local worn = INVSLOT_CHEST
    for slot = 1, 18 do if GetInventoryItemLink("player", slot) and GetInventoryItemDurability(slot) then worn = slot end end
    note("worn", GetInventoryItemLink("player", worn))
    stand("GetInventoryItemDurability", function(slot) if slot == worn then return 1, 100 end end)
    till("both reminders are there", 5, function() return on("Full bags") and on("Damaged gear") end)
    shot()
    hand((on("Damaged gear"):gsub("click", "move"))) -- why it is there, and below it what the game says
    till("the reason stands in the tooltip", 3, function() return GameTooltip:IsVisible() and GameTooltipTextLeft1:GetText() == "Repair your gear" end)
    is("nothing beside it", ShoppingTooltip1:IsShown(), false)
    is("the game's lines stand below it", GameTooltip:NumLines() > 3, true)
    shot()
    hand(on("Damaged gear"))
    till("the way is shown", 5, function() return SlideNS.wayLeft("r") ~= nil end)
    shot() wait(0.5)
    hand(on("Damaged gear"))
    till("a second click ends it", 5, function() return SlideNS.wayLeft("r") == nil end)
    hand(on("Full bags"))
    till("the bags open", 5, function() return SlideUIBags and SlideUIBags:IsShown() end)
    wait(0.5) shot()
    C_Container.CalculateTotalNumberOfFreeBagSlots = full
end)
