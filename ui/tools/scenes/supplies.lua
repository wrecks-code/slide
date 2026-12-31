-- In a city: no food, no reagents, and a click on them shows the way to who sells them.
-- covers: Needs Way Places
-- games: forever
-- server: tele name Slidetest Orgrimmar
Scene(function()
    stand("GetInventoryItemDurability", function() return 100, 100 end)
    local function spot(frame)
        local x, y = frame:GetCenter()
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return ("%d %d"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440)
    end
    local function lacking(from)
        for _, button in ipairs({SlideNS.elementFrame("needs").body:GetChildren()}) do
            if button:IsObjectType("Button") and button:IsShown() and button.from == from then return button end
        end
    end
    C_Map.ClearUserWaypoint()
    for _, from in ipairs({"Food and water", "Reagents"}) do
        if till(from .. " is lacking", 8, function() return lacking(from) end) then
            local button = lacking(from)
            wait(0.5)
            note(from, button.tip, button.does, button.who and button.who[1], button.who and button.who[2])
            hand("move " .. spot(button))
            till("the mouse is there", 8, function() return GameTooltip:IsOwned(button) end)
            wait(0.3) shot()
            hand("click " .. spot(button))
            till("the way there", 5, function() return C_Map.HasUserWaypoint() end)
            hand("move 1280 1300") wait(0.7) shot()
            hand("click " .. spot(lacking(from)))
            till("a second click ends it", 5, function() return not C_Map.HasUserWaypoint() end)
        end
    end
end)
