-- Worn gear leads to somebody who repairs it, and the row on the world map to everybody else.
-- covers: Way Places Wave Needs
-- games: forever
-- server: tele name Slidetest Crossroads
Scene(function()
    stand("GetInventoryItemDurability", function(slot) if slot == INVSLOT_CHEST then return 1, 100 end end)
    local function worn()
        for _, button in ipairs({SlideNS.elementFrame("needs").body:GetChildren()}) do
            if button:IsObjectType("Button") and button:IsShown() and button.from == "Damaged gear" then return button end
        end
    end
    local function spot(frame)
        local x, y = frame:GetCenter()
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return ("%d %d"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440)
    end
    if not till("the reminder is there", 5, worn) then return end
    local one, yards = SlideNS.nearest("r")
    note("nearest", one and one.name, yards, GetPlayerFacing())
    shot()
    hand("click " .. spot(worn()))
    till("the golden mark is set", 5, function() return C_Map.HasUserWaypoint() end)
    note("way", SlideNS.wayLeft("r"))
    hand("move 1280 1300") wait(0.5) shot()
    ToggleWorldMap() wait(1)
    till("the map is there", 5, function() return WorldMapFrame:IsShown() end)
    shot()
    local row
    for _, child in ipairs({WorldMapFrame.ScrollContainer:GetChildren()}) do
        if child.icons then row = child end
    end
    is("the row on the map", row ~= nil and row:IsVisible(), true)
    if row then
        hand("move " .. spot(row.icons[4])) wait(1) shot()
        hand("click " .. spot(row.icons[4])) wait(1) shot()
        is("a mark on the inn", C_Map.HasUserWaypoint(), true)
    end
    C_Map.ClearUserWaypoint()
end)
