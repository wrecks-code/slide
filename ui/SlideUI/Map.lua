-- The world map: areas not explored yet are there as well, only darker, and where you and the mouse are stands in the title.
local _, ns = ...
local readable = ns.readable
local DARK = 0.6

local function read(art)
    local areas = {}
    for width, height, x, y, files in (ns.MAP_AREAS[art] or ""):gmatch("(%d+):(%d+):(%d+):(%d+):(%S+)") do
        local area = {width = tonumber(width), height = tonumber(height), x = tonumber(x), y = tonumber(y), files = {}}
        for first, count in files:gmatch("(%d+)%+?(%d*)") do
            for i = 0, (tonumber(count) or 1) - 1 do
                area.files[#area.files + 1] = tonumber(first) + i
            end
        end
        areas[#areas + 1] = area
    end
    return areas
end

local function keyOf(width, height, x, y)
    return ("%d:%d:%d:%d"):format(width, height, x, y)
end

-- The last tile of a row or column is only filled in part, its file is the next power of two.
local function tileSize(whole, full, index, count)
    local pixels = index < count and full or (whole - 1) % full + 1
    local file = index < count and full or 16
    while file < pixels do
        file = file * 2
    end
    return pixels, pixels / file
end

local textures = {} -- [pin] = its textures
local function reveal(pin)
    local pool = textures[pin]
    for _, texture in ipairs(pool) do
        texture:Hide()
    end
    local canvas = pin:GetMap()
    local map = canvas:GetMapID()
    local layers = map and C_Map.GetMapArtLayers(map)
    local layer = layers and layers[canvas:GetCanvasContainer():GetCurrentLayerIndex()]
    if not layer then
        return
    end
    local known = {}
    for _, info in ipairs(C_MapExplorationInfo.GetExploredMapTextures(map) or {}) do
        known[keyOf(info.textureWidth, info.textureHeight, info.offsetX, info.offsetY)] = true
    end
    local used = 0
    for _, area in ipairs(read(C_Map.GetMapArtID(map))) do
        local wide, high = math.ceil(area.width / layer.tileWidth), math.ceil(area.height / layer.tileHeight)
        if not known[keyOf(area.width, area.height, area.x, area.y)] and #area.files == wide * high then
            for i, file in ipairs(area.files) do
                local column, row = (i - 1) % wide + 1, math.ceil(i / wide)
                used = used + 1
                local texture = pool[used] or pin:CreateTexture()
                pool[used] = texture
                local width, right = tileSize(area.width, layer.tileWidth, column, wide)
                local height, bottom = tileSize(area.height, layer.tileHeight, row, high)
                local over, level = pin.dataProvider:GetDrawLayer()
                texture:SetDrawLayer(over, level - 1) -- below what is explored
                texture:SetSize(width, height)
                texture:SetTexCoord(0, right, 0, bottom)
                texture:SetPoint("TOPLEFT", area.x + (column - 1) * layer.tileWidth, -(area.y + (row - 1) * layer.tileHeight))
                texture:SetTexture(file, nil, nil, "TRILINEAR")
                texture:SetVertexColor(DARK, DARK, DARK)
                texture:Show()
            end
        end
    end
end

local function watch(canvas)
    for pin in canvas:EnumeratePinsByTemplate("MapExplorationPinTemplate") do
        if not textures[pin] then
            textures[pin] = {}
            hooksecurefunc(pin, "RefreshOverlays", reveal)
            if canvas:IsVisible() then
                reveal(pin)
            end
        end
    end
end

-- What the game's own map doesn't tell: portals and where they go, in WoW Forever dungeons, ships, zeppelins and whose city it is. Textures of ours on the
-- canvas, never pins of the game's map: those would make its clicks fail in a fight.
local PLACE, CLOSE = 22, 20 -- size on the screen, and how near two of them are one
local function newPlaces(map)
    local canvas, places, icons = map:GetCanvas(), {}, {}
    local side = UnitFactionGroup("player") == "Horde" and 2 or 1
    for _, portal in ipairs(not ns.forever and ns.MAP_PORTALS or {}) do
        if portal[4] == 0 or portal[4] == side then
            places[#places + 1] = {atlas = side == 2 and "mageportalhorde" or "mageportalalliance", at = portal[1],
                where = CreateVector2D(portal[2], portal[3]), name = function() return "Portal to " .. portal[5] end}
        end
    end
    for _, city in ipairs(ns.MAP_CITIES or {}) do -- first, so that nothing beside it hides it
        places[#places + 1] = {atlas = city[2] == 2 and "poi-horde" or "poi-alliance", at = city[3], where = CreateVector2D(city[4], city[5]), own = city[1],
            name = function() return C_Map.GetMapInfo(city[1]).name .. (city[2] == 2 and ", Horde" or ", Alliance") end}
    end
    for _, door in ipairs(ns.MAP_DOORS or {}) do
        places[#places + 1] = {atlas = door[2] and "raid" or "dungeon", at = door[3], where = CreateVector2D(door[4], door[5]),
            name = function() return GetRealZoneText(door[1]) end}
    end
    for _, ship in ipairs(ns.MAP_SHIPS or {}) do
        places[#places + 1] = {atlas = "flightmasterferry", at = ship[1], where = CreateVector2D(ship[2], ship[3]), name = function(here)
            local to = {}
            for _, id in ipairs(ship[4]) do
                to[#to + 1] = id == here and "the other shore" or C_Map.GetMapInfo(id).name
            end
            return "Ship to " .. table.concat(to, ", ")
        end}
    end
    -- The game knows every flight point and draws them in Retail, but not on the maps of WoW Forever.
    local function eachFlight(id, put)
        local own = side == 2 and Enum.FlightPathFaction.Horde or Enum.FlightPathFaction.Alliance
        for _, point in ipairs(C_TaxiMap.ShouldMapShowTaxiNodes(id) and {} or C_TaxiMap.GetTaxiNodesForMap(id)) do
            if (point.faction == own or point.faction == Enum.FlightPathFaction.Neutral) and ns.FLIGHTS[point.nodeID] then -- the others are for quests
                put(point.position, point.isUndiscovered and "TaxiNode_Undiscovered" or point.atlasName, "Flight to " .. point.name:match("^[^,]*")
                    .. (point.isUndiscovered and ", not discovered yet" or ""), C_Map.GetMapInfo(id).mapType > Enum.UIMapType.Continent) -- there is room for both
            end
        end
    end
    local function newIcon()
        local icon = CreateFrame("Frame", nil, canvas)
        icon:SetSize(PLACE, PLACE)
        icon:SetFrameLevel(map:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_FLIGHT_POINT")) -- what is explored lies above anything lower
        icon.art = icon:CreateTexture(nil, "ARTWORK")
        icon.art:SetAllPoints()
        icon:SetScript("OnEnter", function()
            GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
            for _, name in ipairs(icon.names) do
                GameTooltip:AddLine(name, 1, 1, 1)
            end
            GameTooltip:Show()
        end)
        icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        icon:SetMouseClickEnabled(false)
        icons[#icons + 1] = icon
        return icon
    end
    local function draw()
        local id = map:GetMapID()
        local info = id and C_Map.GetMapInfo(id)
        local near = info and info.mapType >= Enum.UIMapType.Continent
        local wide, high, scale, used = canvas:GetWidth(), canvas:GetHeight(), map:GetCanvasScale(), 0
        local function over(x, y)
            for i = used, 1, -1 do
                if math.abs(icons[i].x - x) < CLOSE and math.abs(icons[i].y - y) < CLOSE then
                    return icons[i]
                end
            end
        end
        local function put(spot, atlas, name, beside)
            local x, y = spot.x, spot.y
            if x > 0.01 and x < 0.99 and y > 0.01 and y < 0.99 then
                x, y = x * wide * scale, -y * high * scale
                local icon = over(x, y)
                if icon and beside and icon.atlas ~= atlas and not over(icon.x + CLOSE, y) then
                    icon, x = nil, icon.x + CLOSE
                end
                if icon then
                    if not tContains(icon.names, name) then
                        icon.names[#icon.names + 1] = name
                    end
                else
                    used = used + 1
                    icon = icons[used] or newIcon()
                    icon.x, icon.y, icon.names, icon.atlas = x, y, {name}, atlas
                    icon.art:SetAtlas(atlas)
                    icon:SetScale(1 / scale)
                    icon:SetPoint("CENTER", canvas, "TOPLEFT", x, y)
                    icon:Show()
                end
            end
        end
        for _, place in ipairs(near and ns.db.mapPlaces and places or {}) do
            local _, spot = C_Map.GetMapPosFromWorldPos(place.at, place.where, id)
            if spot and place.own ~= id then
                put(spot, place.atlas, place.name(id))
            end
        end
        if near and ns.forever and ns.db.mapFlights then
            eachFlight(id, put)
        end
        for i = used + 1, #icons do
            icons[i]:Hide()
        end
    end
    hooksecurefunc(map, "OnMapChanged", draw)
    hooksecurefunc(map, "OnCanvasScaleChanged", draw)
    map:HookScript("OnShow", draw)
    return draw
end

-- In the title, on both sides of its words: the corners of the map itself belong to the game, and it puts more there every patch.
local BESIDE, SIGN = 16, 14 -- from the words, and the signs of you and the mouse
local function newCoords(map)
    local bar = map.BorderFrame.TitleContainer
    local title = bar.TitleText
    local frame = CreateFrame("Frame", nil, bar)
    frame:SetAllPoints()
    local function newText(sign, side)
        local text = ns.text(frame, 13, "text", "OUTLINE")
        text.sign = ns.sign(frame, sign, SIGN, "soft")
        text.sign:SetPoint("RIGHT", text, "LEFT", -4, 0)
        text.side = side
        return text
    end
    local me, mouse = newText("person", -1), newText("clicks", 1)
    local function draw(text, x, y)
        x, y = readable(x), readable(y)
        local inside = x and y and x > 0 and x < 1 and y > 0 and y < 1
        text:SetText(inside and ("%.1f  %.1f"):format(x * 100, y * 100) or "")
        text.sign:SetShown(inside == true)
        local away = title:GetStringWidth() / 2 + BESIDE
        text:SetPoint(text.side < 0 and "RIGHT" or "LEFT", title, "CENTER", text.side * away + (text.side > 0 and SIGN + 4 or 0), 0)
    end
    -- The game has the same numbers on the map.
    local old
    for _, overlay in ipairs(map.overlayFrames or {}) do
        old = overlay.CursorCoords and overlay.PlayerCoords and overlay or old
    end
    local since = 1
    frame:SetScript("OnUpdate", function(_, passed)
        since = since + passed
        if since < 0.1 then
            return
        end
        since = 0
        local on, id = ns.db.mapNumbers, map:GetMapID()
        if old then
            old:SetAlpha(on and 0 or 1)
        end
        local place = on and id and C_Map.GetPlayerMapPosition(id, "player")
        draw(me, place and place.x, place and place.y)
        if on and map.ScrollContainer:IsMouseOver() then
            draw(mouse, map:GetNormalizedCursorPosition())
        else
            draw(mouse)
        end
    end)
end

local function dress()
    if WorldMapFrame.BlackoutFrame then
        WorldMapFrame.BlackoutFrame:SetAlpha(0)
        WorldMapFrame.BlackoutFrame:EnableMouse(false)
    end
    if C_CVar.GetCVar("mapFade") ~= (ns.db.mapFade and "1" or "0") then
        ns.setCVar("map", "mapFade", ns.db.mapFade and "1" or "0")
    end
end

local function start()
    if C_AddOns.IsAddOnLoaded("Leatrix_Maps") then
        return
    end
    watch(WorldMapFrame)
    newCoords(WorldMapFrame)
    local drawPlaces = newPlaces(WorldMapFrame)
    local drawWays = ns.newWayRow and ns.newWayRow(WorldMapFrame)
    WorldMapFrame:HookScript("OnShow", function()
        watch(WorldMapFrame)
        dress()
        C_ChatInfo.CancelEmote() -- your character needn't read along
    end)
    -- The small map for battlegrounds comes with the first time it is opened.
    local events = CreateFrame("Frame")
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent", function()
        if BattlefieldMapFrame then
            events:UnregisterAllEvents()
            BattlefieldMapFrame:HookScript("OnShow", watch)
            watch(BattlefieldMapFrame)
        end
    end)
    dress()
    function ns.updateMap()
        dress()
        drawPlaces()
        if drawWays then
            drawWays()
        end
        for pin in pairs(textures) do
            if pin:IsVisible() then
                reveal(pin)
            end
        end
    end
end

local function page(on)
    local kit = ns.kit
    if ns.forever then
        kit.toggle(on, "mapPlaces", "Dungeons, ships and cities", "Entrances, stops of ships and zeppelins, and whose city it is.")
        kit.toggle(on, "mapFlights", "Flight points", "Those of your faction. Where you haven't been yet, they are marked.")
        kit.toggle(on, "mapWays", "The way to the nearest", "Repair, trainers, inn and more, at the top. A click marks the nearest.")
    else
        kit.toggle(on, "mapPlaces", "Portals", "Point at one to see where it goes. Some only open with a quest.")
    end
    kit.toggle(on, "mapNumbers", "Show coordinates", "Your position and that of the mouse, beside the title.")
    kit.toggle(on, "mapFade", "Fade while you move")
end

ns.module({key = "map", name = "World map", text = "Unexplored areas, your coordinates, and what the game leaves out.", default = false, start = start, page = page})
