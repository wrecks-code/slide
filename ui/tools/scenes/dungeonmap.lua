-- The world map inside a dungeon, alive and dead.
-- covers: Game Map
-- server: tele name Slidetest Orgrimmar
MayDie = true
Scene(function()
    server("tele SlideDungeon")
    till("in a dungeon", 25, function() return select(2, IsInInstance()) == "party" end)
    wait(3)
    local function open(name)
        ToggleWorldMap() wait(2)
        note(name, "shown", WorldMapFrame:IsShown(), "alpha", WorldMapFrame:GetEffectiveAlpha(), "map", WorldMapFrame:GetMapID(), "yours", C_Map.GetBestMapForUnit("player"),
            "place", WorldMapFrame:GetRect())
        shot() wait(0.3)
        is(name .. ": the map is open", WorldMapFrame:IsShown() and WorldMapFrame:GetEffectiveAlpha() > 0.9, true)
        if WorldMapFrame:IsShown() then ToggleWorldMap() end
        wait(1)
    end
    open("alive")
    server("die") wait(2)
    open("dead")
    server("revive") wait(1)
    server("tele Orgrimmar") wait(3)
end)
