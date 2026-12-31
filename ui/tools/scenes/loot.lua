-- Need or greed: four rolls at once, as in a group, and the question before you bind something.
-- covers: Everyday
Scene(function()
    local items = {{132395, "Thunderfury, Blessed Blade of the Windseeker", 5}, {132341, "Cabochon-Stitched Leggings", 4}, {135225, "Blade of Hanna", 3}, {132889, "Runecloth", 2}}
    stand("GetLootRollItemInfo", function(id)
        local item = items[id - 900] or items[1]
        return item[1], item[2], 1, item[3], item[3] > 3, item[3] > 2, true, item[3] > 2, 1, 1, 1, 0, false
    end)
    stand("GetLootRollTimeLeft", function() return 40000 end)
    stand("GetLootRollItemLink", function() return "|cnIQ4:|Hitem:2589::::::::1:::::|h[Linen Cloth]|h|r" end)
    at(0.5, function() for id = 901, 904 do fake("START_LOOT_ROLL", id, 60000) end end)
    at(2, function()
        for i = 1, 4 do
            local roll = _G["GroupLootFrame" .. i]
            apart("roll " .. i .. " is on none of the bars", roll, MainActionBar or MainMenuBar)
            if DamageMeterSessionWindow1 and DamageMeterSessionWindow1:IsVisible() and DamageMeter:GetAlpha() > 0 then apart("roll " .. i .. " is not on the damage meter", roll, DamageMeterSessionWindow1) end
            if ObjectiveTrackerFrame.Header:IsVisible() then apart("roll " .. i .. " is not on the quests", roll, ObjectiveTrackerFrame.Header) end
            if TargetFrame:IsVisible() then apart("roll " .. i .. " is not on the target", roll, TargetFrame) end
            if i > 1 then apart("roll " .. i .. " is not on the one before", roll, _G["GroupLootFrame" .. i - 1]) end
        end
        shot()
    end)
end)
