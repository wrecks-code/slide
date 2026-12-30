-- Broken armour: the game's little figure, and what Slide says about it.
-- covers: Needs ActionBars Windows
-- server: tele name Slidetest Crossroads
Scene(function()
    for i, status in ipairs({1, 2}) do
        at(i * 1.5 - 1, function()
            stand("GetInventoryAlertStatus", function() return status end)
            fake("UPDATE_INVENTORY_ALERTS")
        end)
        at(i * 1.5, function()
            is("the figure is there", DurabilityFrame:IsVisible(), true)
            note("at", DurabilityFrame:GetRect())
            local info = DurabilityFrame.systemInfo.anchorInfo
            note("hangs", info.point, info.relativeTo, info.relativePoint, info.offsetX, info.offsetY)
            shot()
        end)
    end
end)
