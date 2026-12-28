-- The world map: areas not explored yet are there as well, only darker, and where you and the mouse are stands below.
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
    local function newIcon()
        local icon = CreateFrame("Frame", nil, canvas)
        icon:SetSize(PLACE, PLACE)
        icon:SetFrameLevel(canvas:GetFrameLevel() + 1000)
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
        local on = ns.db.mapPlaces and info and info.mapType >= Enum.UIMapType.Continent
        local wide, high, scale, used = canvas:GetWidth(), canvas:GetHeight(), map:GetCanvasScale(), 0
        for _, place in ipairs(on and places or {}) do
            local _, spot = C_Map.GetMapPosFromWorldPos(place.at, place.where, id)
            local x, y = spot and spot.x, spot and spot.y
            if x and x > 0.01 and x < 0.99 and y > 0.01 and y < 0.99 and place.own ~= id then
                x, y = x * wide * scale, -y * high * scale
                local icon
                for i = 1, used do
                    icon = math.abs(icons[i].x - x) < CLOSE and math.abs(icons[i].y - y) < CLOSE and icons[i] or icon
                end
                if icon then
                    if not tContains(icon.names, place.name(id)) then
                        icon.names[#icon.names + 1] = place.name(id)
                    end
                else
                    used = used + 1
                    icon = icons[used] or newIcon()
                    icon.x, icon.y, icon.names = x, y, {place.name(id)}
                    icon.art:SetAtlas(place.atlas)
                    icon:SetScale(1 / scale)
                    icon:SetPoint("CENTER", canvas, "TOPLEFT", x, y)
                    icon:Show()
                end
            end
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

local function newCoords(map)
    local frame = CreateFrame("Frame", nil, map.ScrollContainer)
    frame:SetFrameStrata("HIGH")
    frame:SetSize(1, 1)
    frame:SetPoint("BOTTOMLEFT", 10, 10)
    local me, mouse = ns.text(frame, 14, "text", "OUTLINE"), ns.text(frame, 14, "soft", "OUTLINE")
    me:SetPoint("BOTTOMLEFT")
    mouse:SetPoint("BOTTOMLEFT", 100, 0)
    local function draw(text, x, y)
        x, y = readable(x), readable(y)
        local inside = x and y and x > 0 and x < 1 and y > 0 and y < 1
        text:SetText(inside and ("%.1f  %.1f"):format(x * 100, y * 100) or "")
    end
    -- The game has the same numbers at the same place.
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
            mouse:SetText("")
        end
    end)
end

-- The wheel goes on where the game's own zoom ends: in to the zone under the mouse, out to the map around it.
-- The game opens the map itself, so nothing of its window gets ours. After it has handled the wheel, hence the scale from before.
-- The game jumps from one step to the next. Here the picture glides there, out of the point under the mouse: an animation is
-- only seen, so the map itself stays untouched.
local ZONE, PAUSE, GLIDE = 3, 0.3, 0.22 -- Enum.UIMapType.Zone, seconds until the next map, and for the way there
local NEXT = 1.25 -- how much larger or smaller the next map starts
local function newGlide(map)
    local canvas = map:GetCanvas()
    local group = canvas:CreateAnimationGroup()
    local size, light, from = group:CreateAnimation("Scale"), group:CreateAnimation("Alpha"), 1
    for _, part in ipairs({size, light}) do
        part:SetDuration(GLIDE)
        part:SetSmoothing("OUT")
    end
    light:SetToAlpha(1)
    size:SetScaleTo(1, 1)
    return function(ratio, alpha)
        local still = group:IsPlaying() and from + (1 - from) * size:GetSmoothProgress() or 1 -- on its way: from where it is
        from = still * ratio
        local x, y = 0.5, 0.5
        if readable(map.ScrollContainer:IsMouseOver()) == true then
            x, y = map:GetNormalizedCursorPosition()
        end
        group:Stop()
        size:SetOrigin("TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
        size:SetScaleFrom(from, from)
        light:SetFromAlpha(alpha or 1)
        group:Play()
    end
end

local function zoomOn(map)
    local inside, changed, way = map.ScrollContainer, 0, nil
    local glide = newGlide(map)
    local scale, before, at = map:GetCanvasScale(), nil, nil
    hooksecurefunc(map, "OnCanvasScaleChanged", function()
        before, scale, at = scale, map:GetCanvasScale(), GetTime()
    end)
    hooksecurefunc(map, "OnMapChanged", function()
        if way and GetTime() - changed < 1 then
            glide(way > 0 and 1 / NEXT or NEXT, 0.3)
        end
        way = nil
    end)
    inside:HookScript("OnMouseWheel", function(_, turn)
        local id, now = map:GetMapID(), GetTime()
        local about = id and C_Map.GetMapInfo(id)
        if ns.db.mapWheel and at == now and before and before ~= scale then
            glide(before / scale)
            at = nil
            if turn < 0 or not about or about.mapType >= ZONE then
                return
            end
        end
        if not about or now - changed < PAUSE or not ns.db.mapWheel or InCombatLockdown() then
            return
        end
        local to
        if turn < 0 then
            to = inside:IsAtMinZoom() and about.parentMapID
        elseif about.mapType < ZONE or inside:IsAtMaxZoom() then
            local x, y = map:GetNormalizedCursorPosition()
            local under = x and y and C_Map.GetMapInfoAtPosition(id, x, y)
            to = under and under.mapID
        end
        if to and to > 0 and to ~= id then
            changed, way = now, turn
            C_Map.OpenWorldMap(to)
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
    zoomOn(WorldMapFrame)
    local drawPlaces = newPlaces(WorldMapFrame)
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
    else
        kit.toggle(on, "mapPlaces", "Portals", "Point at one to see where it goes. Some only open with a quest.")
    end
    kit.toggle(on, "mapWheel", "Zoom through all maps", "Turn the wheel over a zone to glide into it, and back to see the map around it.")
    kit.toggle(on, "mapNumbers", "Show coordinates", "Shows your position and that of the mouse.")
    kit.toggle(on, "mapFade", "Fade while you move")
end

ns.module({key = "map", name = "World map", text = "Unexplored areas, coordinates, and the wheel zooms into every zone.", default = false, start = start, page = page})
