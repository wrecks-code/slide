-- World map: signs for dungeons, ships and portals can be seen, also in explored zones.
-- covers: Map MapData MapDataForever
-- server: tele name Slidetest Orgrimmar
-- wait: 6
-- last: 8
Scene(function()
    local maps = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE and {85, 1, 10, 12} or {1454, 1411, 1413, 1414}
    for i, id in ipairs(maps) do
        at(i * 2 - 1.5, function()
            if not WorldMapFrame:IsShown() then ToggleWorldMap() end
            WorldMapFrame:SetMapID(id)
            note(id, C_Map.GetMapInfo(id) and C_Map.GetMapInfo(id).name)
        end)
        at(i * 2 - 0.5, function() shot() end)
    end
end)
