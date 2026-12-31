-- The way to the nearest who does something for you in WoW Forever: repairs, teaches, has your mail. Who stands where is in Places.lua.
-- The world map has a row of them, and a click on worn gear before the next fight leads to somebody who repairs it.
local _, ns = ...
local readable = ns.readable
local THERE, MOST = 8, 300 -- yards: arrived, and the end of every profession
-- key, picture as the minimap has it, name
local KINDS = {{"r", 136465, "Repair"}, {"c", 136455, "Class trainer"}, {"p", 136463, "Profession trainer"}, {"i", 136458, "Inn"},
    {"m", 136459, "Mailbox"}, {"b", 136453, "Bank"}, {"a", 136452, "Auction house"}, {"s", 136466, "Stable"}}

local places
local function read()
    places = {}
    local side, class = UnitFactionGroup("player") == "Horde" and "2" or "1", tostring((select(3, UnitClass("player"))))
    for continent, x, y, whose, does, name in ns.STANDS:gmatch("(%d+):(%-?%d+):(%-?%d+):(%d):([^:\n]+):([^\n]+)") do
        if whose == "0" or whose == side then
            for kind, value, cap in does:gmatch("(%l)(%d*)/?(%d*)") do
                if kind ~= "c" or value == class then
                    places[#places + 1] = {continent = tonumber(continent), x = tonumber(x), y = tonumber(y), kind = kind, name = name,
                        line = kind == "p" and tonumber(value) or nil, cap = tonumber(cap)}
                end
            end
        end
    end
end

local function where()
    local x, y, _, continent = UnitPosition("player")
    x, y, continent = readable(x), readable(y), readable(continent)
    if x and y and continent then
        return x, y, continent
    end
end

-- Those of your professions that aren't at their end. Without any, whoever teaches one will do.
local function lines()
    local mine
    for _, index in pairs({GetProfessions()}) do
        local name, _, skill, _, _, _, line = GetProfessionInfo(index)
        if line and skill < MOST then
            mine = mine or {}
            mine[line] = name
        end
    end
    return mine
end

-- The nearest of a kind as the crow flies, and how many yards. A class trainer who has nothing more for your level doesn't count.
function ns.nearest(kind)
    local x, y, continent = where()
    if not x then
        return
    end
    if not places then
        read()
    end
    local best, yards, mine, level = nil, math.huge, kind == "p" and lines(), UnitLevel("player")
    for _, one in ipairs(places) do
        if one.kind == kind and one.continent == continent and (not one.cap or one.cap >= level) and (not mine or mine[one.line]) then
            local far = math.sqrt((one.x - x) ^ 2 + (one.y - y) ^ 2)
            if far < yards then
                best, yards = one, far
            end
        end
    end
    return best, best and yards, best and mine and mine[best.line]
end

local way -- where to, once it was asked for
local function mark(one)
    local spot = CreateVector2D(one.x, one.y)
    local map, at = C_Map.GetMapPosFromWorldPos(one.continent, spot)
    local info = map and at and C_Map.GetMapInfo(map)
    if info and info.mapType < Enum.UIMapType.Zone then -- the whole continent: rather the zone at that place
        local zone = C_Map.GetMapInfoAtPosition(map, at.x, at.y)
        if zone and zone.mapID ~= map and C_Map.CanSetUserWaypointOnMap(zone.mapID) then
            map, at = C_Map.GetMapPosFromWorldPos(one.continent, spot, zone.mapID)
        end
    end
    if not (map and C_Map.CanSetUserWaypointOnMap(map)) then
        map, at = C_Map.GetMapPosFromWorldPos(one.continent, spot, C_Map.GetBestMapForUnit("player"))
    end
    if map and at and C_Map.CanSetUserWaypointOnMap(map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, at.x, at.y))
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        return map, at
    end
end

function ns.endWay()
    local point = way and way.map and C_Map.GetUserWaypoint()
    if point and point.uiMapID == way.map and math.abs(point.position.x - way.at.x) < 0.001 and math.abs(point.position.y - way.at.y) < 0.001 then
        C_Map.ClearUserWaypoint()
    end
    way = nil
end

function ns.startWay(kind)
    local one = ns.nearest(kind)
    if one then
        way = {one = one, kind = kind}
        way.map, way.at = mark(one)
    end
    return way and way.map
end

-- How far it still is and how far to turn to the left, in radians. Nothing once you are there.
function ns.wayLeft(kind)
    if not way or way.kind ~= kind then
        return
    end
    local x, y, continent = where()
    if not x or continent ~= way.one.continent then
        return
    end
    local north, west = way.one.x - x, way.one.y - y
    local yards, facing = math.sqrt(north ^ 2 + west ^ 2), readable(GetPlayerFacing())
    if yards < THERE then
        return ns.endWay()
    end
    return yards, facing and math.atan2(west, north) - facing
end

function ns.newWayArrow(parent, size)
    local arrow = CreateFrame("Frame", nil, parent)
    arrow:SetSize(size, size)
    local parts = {}
    for side = 0, 8 do
        local part = ns.sign(arrow, "way", size, side < 8 and "dark" or "gold")
        part:SetDrawLayer(side < 8 and "BACKGROUND" or "ARTWORK")
        part:SetPoint("CENTER", side < 8 and 1.3 * math.cos(side * math.pi / 4) or 0, side < 8 and 1.3 * math.sin(side * math.pi / 4) or 0)
        parts[#parts + 1] = part
    end
    function arrow.turn(angle)
        for _, part in ipairs(parts) do
            part:SetRotation(angle)
        end
    end
    return arrow
end

-- The row on the map, as free as the game's own menu: no boxes, brighter under the mouse.
local ICON, STEP, TOP = 22, 31, 12
local function newIcon(row, kind)
    local icon = CreateFrame("Button", nil, row)
    icon:SetSize(ICON, ICON)
    for side = 0, 8 do
        local art = icon:CreateTexture(nil, side < 8 and "BACKGROUND" or "ARTWORK")
        art:SetTexture(kind[2], nil, nil, "TRILINEAR")
        art:SetSize(ICON, ICON)
        if side < 8 then
            art:SetVertexColor(0, 0, 0, 0.6)
            art:SetPoint("CENTER", 1.2 * math.cos(side * math.pi / 4), 1.2 * math.sin(side * math.pi / 4))
        else
            art:SetPoint("CENTER")
            icon.art = art
        end
    end
    local light = icon:CreateTexture(nil, "HIGHLIGHT")
    light:SetTexture(kind[2], nil, nil, "TRILINEAR")
    light:SetAllPoints()
    light:SetBlendMode("ADD")
    light:SetAlpha(0.45)
    icon.light = light
    local function tell(done)
        local one, yards, what = ns.nearest(kind[1])
        GameTooltip:SetOwner(icon, "ANCHOR_NONE")
        GameTooltip:SetPoint("TOP", icon, "BOTTOM", 0, -8)
        GameTooltip:AddLine(kind[3])
        if one then
            GameTooltip:AddDoubleLine(what and one.name .. ", " .. what or one.name, ("%d yd"):format(yards), 1, 1, 1, 1, 1, 1)
        else
            GameTooltip:AddLine("None on this continent", 1, 1, 1)
        end
        if done then
            GameTooltip:AddLine(ns.signText("check", 13, true) .. " On your map", unpack(ns.COLORS.text))
        end
        GameTooltip:Show()
    end
    icon:SetScript("OnEnter", function() tell(false) end)
    icon:SetScript("OnLeave", GameTooltip_Hide)
    icon:SetScript("OnClick", function()
        local map = ns.startWay(kind[1])
        if map then
            PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE)
            tell(true)
            local shown = row.map:GetMapID()
            local info = C_Map.GetMapInfo(shown or 0)
            if shown ~= map and info and info.mapType >= Enum.UIMapType.Zone and not InCombatLockdown() then
                C_Map.OpenWorldMap(map) -- it stands in another zone than the one you look at
            end
        end
    end)
    return icon
end

function ns.newWayRow(map)
    local row, icons = CreateFrame("Frame", nil, map.ScrollContainer), {}
    row.map = map
    row:SetFrameLevel(map.ScrollContainer:GetFrameLevel() + 3000) -- above every pin
    row:SetPoint("TOP", 0, -TOP)
    for _, kind in ipairs(KINDS) do
        if kind[1] ~= "s" or ns.class == "HUNTER" then
            local icon = newIcon(row, kind)
            icon.kind, icons[#icons + 1] = kind[1], icon
        end
    end
    row.icons = icons
    row:SetSize(#icons * STEP - STEP + ICON, ICON)
    local function rest()
        for i, icon in ipairs(icons) do
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", row, "BOTTOMLEFT", ICON / 2 + (i - 1) * STEP, ICON / 2)
        end
    end
    rest()
    local wave = ns.wave({along = "x", away = "down", on = row, inside = map.ScrollContainer, rest = rest, read = function()
        local list = {}
        for i, icon in ipairs(icons) do
            list[i] = {frame = icon, x = ICON / 2 + (i - 1) * STEP, y = ICON / 2, wide = ICON, high = ICON}
        end
        return list
    end})
    for _, icon in ipairs(icons) do
        icon:HookScript("OnEnter", wave.come)
    end
    row:SetScript("OnHide", wave.stop)
    local function draw()
        row:SetShown(ns.db.mapWays and where() ~= nil and not IsInInstance())
        for _, icon in ipairs(icons) do
            local there = ns.nearest(icon.kind) ~= nil
            icon.art:SetDesaturated(not there)
            icon:SetAlpha(there and 1 or 0.4)
        end
    end
    map:HookScript("OnShow", draw)
    return draw
end
