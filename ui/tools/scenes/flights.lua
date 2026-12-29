-- Flight points of the own faction on the world map of WoW Forever.
-- covers: Map MapDataForever FlightDataForever
-- games: forever
-- server: tele name Slidetest Crossroads
-- wait: 5
Scene(function()
    at(0.5, function()
        for _, name in ipairs({"TaxiNode_Undiscovered", "TaxiNode_Horde", "TaxiNode_Neutral", "TaxiNode_Continent_Horde"}) do
            local info = C_Texture.GetAtlasInfo(name) note(name, info and info.width, info and info.height)
        end
        for _, map in ipairs({1414, 1415}) do
            local sides = {[0] = {}, {}, {}}
            for _, one in ipairs(C_TaxiMap.GetTaxiNodesForMap(map)) do table.insert(sides[one.faction], one.nodeID .. " " .. one.name) end
            note(map .. " neutral", table.concat(sides[0], "; ")) note(map .. " Horde", table.concat(sides[1], "; "))
        end
        ToggleWorldMap() WorldMapFrame:Maximize()
    end)
    at(2, function() WorldMapFrame:SetMapID(1413) end)
    at(3, function() shot() end)
    at(4, function() WorldMapFrame:SetMapID(1414) end)
    at(5, function() shot() end)
    at(6, function() WorldMapFrame:SetMapID(1415) end)
    at(7, function() shot() end)
end)
