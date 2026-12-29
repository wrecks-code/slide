-- What disenchanting gives, in the tooltip: a row of icons, and with Shift names and prices.
-- covers: Professions Auction Tooltip
-- say: .setskill 333 300 300
-- say: .learn 7411
Scene(function()
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
    local held = false
    stand("IsShiftKeyDown", function() return held end)
    for _, item in ipairs({6331, 2037, 15225}) do C_Item.RequestLoadItemDataByID(item) end
    wait(1.5)
    for _, item in ipairs({2037, 15225}) do
        for _, down in ipairs({false, true}) do
            held = down
            GameTooltip:SetHyperlink("item:" .. item)
            GameTooltip:Show()
            fake("MODIFIER_STATE_CHANGED", "LSHIFT", down and 1 or 0)
            wait(0.5) shot() wait(0.3)
        end
    end
    GameTooltip:Hide()
end)
