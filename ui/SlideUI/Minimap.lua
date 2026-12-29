-- A square minimap with a flat edge. Zone above, place below, each always there, under the mouse or never. On the map itself is only what
-- waits for you, down its right side: mail, invites, orders, errors. The difficulty of a dungeon or raid has the other corner. All you
-- click by yourself comes out of three dots, in a box below the map that is only there for as long as the mouse is: calendar, tracking
-- and every button that addons hang on it.
local _, ns = ...
local readable = ns.readable
local SIZE, EDGE, ACROSS = 160, 4, 6
local CELL = SIZE / ACROSS
local ICON, RING, SIGN = 20, 26, 18
local RIM, PAD, LINE, DROP = 2, 3, 24, 4 -- the edge around the map, air in the box, the line below the map, and how far the dots go down with it
local HARD = 24 -- the line of the difficulty
local STAYS, SOON = 3, 0.03 -- tenths of a second they stay when the mouse slips off, and one after the other
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ZOOM_BACK = 10 -- seconds
local NOT_ADDONS = {ExpansionLandingPageMinimapButton = true}
local view, drawer, zone, coords, signs, tools, hard, north
local eventButton
local collected, cells = {}, {} -- buttons in the drawer, in the order they came, and the place of each

local ZONES = {sanctuary = "us", friendly = "us", hostile = "them", arena = "them", combat = "them"}

local function updateZone()
    zone:SetText(GetMinimapZoneText())
    zone:SetTextColor(unpack(ns.COLORS[ZONES[C_PvP.GetZonePVPInfo()] or "text"]))
end

local function updateText()
    zone:SetShown(ns.db.mapZone ~= "never")
    local map = C_Map.GetBestMapForUnit("player")
    local at = map and C_Map.GetPlayerMapPosition(map, "player")
    local x, y = readable(at and at.x), readable(at and at.y)
    if x and y then
        coords:SetText(("%d, %d"):format(x * 100, y * 100))
    end
    coords:SetShown(ns.db.mapCoords ~= "never" and x ~= nil and y ~= nil)
end

-- How hard a dungeon or raid is, the way players write it: N, H, M, +12, LFR. Then how many are in the raid. WoW Forever has
-- only one difficulty.
local function difficulty()
    if ns.forever then
        return nil
    elseif ns.isSample("minimap") then
        return "H", 20, "Heroic", 20, 20
    end
    local _, kind, id, name, most, _, _, _, size = GetInstanceInfo()
    if kind ~= "party" and kind ~= "raid" then
        return nil
    end
    local _, _, heroic, keystone, likeHeroic, likeMythic, _, finder = GetDifficultyInfo(id)
    local level = keystone and C_ChallengeMode.GetActiveKeystoneInfo() or 0
    local short = keystone and (level > 0 and "+" .. level or "M+") or finder and "LFR" or likeMythic and "M" or (heroic or likeHeroic) and "H"
        or name:find("^%d") and "N" or name:match("^[%z\1-\127\194-\244][\128-\191]*")
    return short, kind == "raid" and size or nil, name, size, most
end

local function updateDifficulty()
    local short, players = difficulty()
    hard:SetShown(short ~= nil)
    if short then
        hard.difficulty:SetText(short)
        hard.players:SetText(players or "")
        hard:SetWidth(hard.difficulty:GetStringWidth() + (players and hard.players:GetStringWidth() + 5 or 0) + 8)
    end
end

local function newDifficulty()
    hard = CreateFrame("Frame", nil, view)
    hard:SetPoint("TOPLEFT")
    hard:SetHeight(HARD)
    hard.difficulty = ns.text(hard, 16, "text", "OUTLINE")
    hard.difficulty:SetPoint("LEFT", 5, 0)
    hard.players = ns.text(hard, 13, "text", "OUTLINE")
    hard.players:SetPoint("BOTTOMLEFT", hard.difficulty, "BOTTOMRIGHT", 5, 1)
    hard:SetMouseClickEnabled(false) -- those are for the map
    hard:SetMouseMotionEnabled(true)
    hard:SetScript("OnEnter", function()
        local _, _, name, size, most = difficulty()
        GameTooltip:SetOwner(hard, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(name or "")
        if most and most > 0 then
            GameTooltip:AddLine(("%d of %d players"):format(size, most), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    hard:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function today()
    local count = C_Calendar.GetNumPendingInvites()
    return "Calendar", {date("%A, ") .. tonumber(date("%d")) .. date(" %B"), count > 0 and (count == 1 and "An invite waits for you" or count .. " invites wait for you") or nil}
end

local function openCalendar()
    GameTimeFrame:Click()
end

local function invites()
    local title, lines = today()
    return lines[2] and title, lines
end

local function mail()
    return HasNewMail() and HAVE_MAIL, {GetLatestThreeSenders()}
end

local function orders()
    local lines = {}
    for i, info in ipairs(C_CraftingOrders.GetPersonalOrdersInfo()) do
        lines[i] = PERSONAL_CRAFTING_ORDERS_AVAIL_FMT:format(info.numPersonalOrders, info.professionName)
    end
    return #lines > 0 and MAILFRAME_CRAFTING_ORDERS_TOOLTIP_TITLE, lines
end

-- For some events the game has a button that opens a page in the browser. It has no name, and shows itself as long as there is one.
function eventButton()
    local button = MinimapBackdrop and MinimapBackdrop.ExternalEventURLButton
    return button and C_ExternalEventURL.CanShow() and C_ExternalEventURL.HasURL() and button or nil
end

-- A map that turns with you needs to say where north is.
local function updateNorth()
    local facing = GetCVarBool("rotateMinimap") and readable(GetPlayerFacing())
    north:SetShown(type(facing) == "number")
    if north:IsShown() then
        local x, y = math.sin(facing), math.cos(facing)
        local edge = (SIZE / 2 - 9) / math.max(math.abs(x), math.abs(y))
        north:SetPoint("CENTER", view, "CENTER", x * edge, y * edge)
    end
end

-- How many of something wait, on its sign.
local function setNews(on, count)
    if not on.news then
        on.news = CreateFrame("Frame", nil, on)
        on.news:SetSize(14, 14)
        on.news:SetPoint("CENTER", on, "TOPRIGHT", -1, -1)
        local round = on.news:CreateTexture(nil, "ARTWORK")
        round:SetTexture(ns.ROUND)
        round:SetVertexColor(unpack(ns.COLORS.gold))
        round:SetAllPoints()
        on.count = ns.text(on.news, 11, "dark")
        on.count:SetPoint("CENTER")
    end
    on.count:SetText(count > 9 and "9+" or count)
    on.news:SetShown(count > 0)
end

-- A new page of an event stands on the three dots, which stay as long as nobody has looked.
local function updateNews()
    local count = eventButton() and C_ExternalEventURL.IsNew() and 1 or 0
    setNews(tools.more, count)
    tools.more:SetIgnoreParentAlpha(count > 0)
end

-- Only what waits for you, from the corner down.
local waiting -- how many invites the signs know of
local function updateSigns()
    updateNews()
    waiting = C_Calendar.GetNumPendingInvites()
    setNews(signs.calendar, waiting)
    local y = -6
    for _, sign in ipairs(signs) do
        local title = sign.ask()
        sign:SetShown(title ~= nil and title ~= false)
        if sign:IsShown() then
            sign:SetPoint("TOPRIGHT", view, "TOPRIGHT", -6, y)
            y = y - SIGN - 9
        end
    end
end

ns.updateSigns = function()
    if signs then
        updateSigns()
    end
end

-- Few of the game's pictures are square.
local function fitAtlas(texture, atlas, size)
    local info = C_Texture.GetAtlasInfo(atlas)
    local part = info and size / math.max(info.width, info.height) or 1
    texture:SetSize(info and info.width * part or size, info and info.height * part or size)
    texture:SetAtlas(atlas)
end

local function tell(from, title, lines)
    GameTooltip:SetOwner(from, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText(title or "")
    for _, line in ipairs(lines or {}) do
        GameTooltip:AddLine(line, 1, 1, 1)
    end
    GameTooltip:Show()
end

-- The game's own picture, as bare as our signs and with the same dark edge.
local function newSign(atlas, ask, click)
    local sign = CreateFrame("Button", nil, view)
    sign:SetSize(SIGN, SIGN)
    local art = CreateFrame("Frame", nil, sign)
    art:SetSize(SIGN, SIGN)
    art:SetPoint("CENTER")
    for side = 0, 8 do
        local texture = art:CreateTexture(nil, side < 8 and "BACKGROUND" or "ARTWORK")
        fitAtlas(texture, atlas, SIGN)
        if side < 8 then
            texture:SetVertexColor(0, 0, 0)
            texture:SetPoint("CENTER", 1.3 * math.cos(side * math.pi / 4), 1.3 * math.sin(side * math.pi / 4))
        else
            texture:SetPoint("CENTER")
        end
    end
    sign.ask = ask
    sign:SetScript("OnEnter", function(self) tell(self, ask()) end)
    sign:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns.ringed(sign, art, SIGN + 6)
    sign:SetScript("OnClick", click)
    return sign
end

local function isAddonButton(frame)
    local name = frame:GetName()
    return name ~= nil and not NOT_ADDONS[name] and not collected[name]
        and (name:find("^LibDBIcon10_") or name:find("[Mm]ini[Mm]ap_?[Bb]utton$") or name:find("[Mm]ini[Mm]ap_?[Ii]con$") or name:find("MapIcon$")) ~= nil
end

-- Round corners as on the action bars, whose mask has a wide margin.
local function soften(icon)
    local mask = icon:GetParent():CreateMaskTexture()
    mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask")
    mask:SetPoint("CENTER", icon)
    mask:SetSize(ICON * 64 / 45, ICON * 64 / 45)
    icon:AddMaskTexture(mask)
end

-- The round ring and background of the usual icon library. Its icon stays.
local function flatten(button)
    if button.icon and button:GetName():find("^LibDBIcon10_") then
        for _, region in ipairs({button:GetRegions()}) do
            if region ~= button.icon then
                region:SetAlpha(0)
            end
        end
        button:SetSize(ICON, ICON)
        button.icon:ClearAllPoints()
        button.icon:SetAllPoints()
        soften(button.icon)
    end
end

-- Each has a place with a ring. The button itself grows, whatever addon it is from. hears: what of it has the mouse.
local function add(button, hears)
    local cell = CreateFrame("Frame", nil, drawer)
    cell:SetSize(CELL, CELL)
    cells[button], cell.fits = cell, 1
    collected[#collected + 1] = button
    ns.ringed(hears or button, cell, RING, function(scale) button:SetScale(cell.fits * scale) end)
end

local function collect(button)
    collected[button:GetName() or button] = true
    button:SetParent(drawer)
    button:RegisterForDrag()
    if button:GetName() then
        flatten(button)
    end
    add(button)
end

-- They come out of the dots, one after the other.
local since = 0
local function come()
    local function eased(late)
        return 1 - (1 - math.min(math.max((since - late) / ns.FADE, 0), 1)) ^ 3
    end
    drawer:SetAlpha(eased(0))
    tools.more.art:SetPoint("CENTER", 0, -DROP * eased(0))
    for _, button in ipairs(collected) do
        local cell = cells[button]
        local done = eased((cell.turn or 0) * math.min(SOON, 0.3 / #collected))
        cell:SetAlpha(done)
        button:SetAlpha(done)
        cell:SetPoint("CENTER", drawer, "TOPLEFT", (cell.x or 0) - 8 * (1 - done), cell.y or 0)
    end
end

-- The dots have the first place, from there to the right and row by row down.
local function layout()
    local count = 0
    for _, button in ipairs(collected) do
        local cell = cells[button]
        cell:SetShown(button:IsShown())
        if button:IsShown() then
            cell.turn, count = count, count + 1
            local row = math.floor(count / ACROSS)
            cell.x, cell.y = RIM + CELL * (count % ACROSS + 0.5), -PAD - CELL * (row + 0.5)
            -- Addons may have moved it since.
            button:ClearAllPoints()
            button:SetPoint("CENTER", cell, "CENTER")
            cell.fits = math.min(1, ICON / math.max(button:GetWidth(), button:GetHeight(), 1))
            button:SetScale(cell.fits)
            -- The icon library nails its buttons to a layer below the drawer.
            button:SetFixedFrameStrata(false)
            button:SetFixedFrameLevel(false)
            button:SetFrameStrata(drawer:GetFrameStrata())
            button:SetFrameLevel(drawer:GetFrameLevel() + 3)
        end
    end
    drawer:SetHeight(2 * PAD + CELL * (math.floor(count / ACROSS) + 1))
    come()
end

-- What addons put into the game's own list becomes a button like the others, unless it already has one.
local function plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^LibDBIcon10_", ""):gsub("%W", ""):lower())
end
local listed = {}
local function newEntry(ask, picture, click)
    local button = CreateFrame("Button", nil, drawer)
    button:SetSize(ICON, ICON)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    if picture and C_Texture.GetAtlasInfo(picture) then
        fitAtlas(icon, picture, ICON)
    else
        icon:SetSize(ICON, ICON)
        icon:SetTexture(picture or 134400)
        soften(icon)
    end
    button:RegisterForClicks("AnyUp")
    button:SetScript("OnClick", click)
    button:SetScript("OnEnter", function(self) tell(self, ask()) end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    add(button)
    return button
end

local function takeList()
    for _, addon in ipairs(AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons or {}) do
        local name = plain(addon.text)
        local there = listed[name]
        for _, button in ipairs(collected) do
            there = there or button:GetName() and plain(button:GetName()) == name
        end
        if not there then
            listed[name] = true
            newEntry(function() return addon.text end, addon.icon, function(self, mouse) addon.func(addon, {buttonName = mouse}, self) end)
        end
    end
end

local function gather()
    for _, frame in ipairs({Minimap:GetChildren()}) do
        if isAddonButton(frame) then
            collect(frame)
        end
    end
    takeList()
    layout()
end

local function open()
    since = 0
    layout()
    tools.more:SetFrameStrata(drawer:GetFrameStrata())
    drawer:Show()
end

local function newMore()
    local more = CreateFrame("Button", nil, tools)
    more:SetSize(CELL, LINE)
    more:SetPoint("TOPLEFT", drawer, "TOPLEFT", RIM, -1)
    more.art = CreateFrame("Frame", nil, more)
    more.art:SetSize(CELL, CELL)
    more.art:SetPoint("CENTER")
    ns.edgedPicture(more.art, "more", 26):SetPoint("CENTER")
    ns.ringed(more, more.art, RING)
    more:SetScript("OnClick", open)
    return more
end

-- They are there while the mouse is on the dots or on them, and as long as a menu of theirs is open: it would go with them.
local gone = 0
local function look()
    local on = tools.more:IsVisible() and readable(tools.more:IsMouseOver()) == true
    if on and not drawer:IsShown() then
        open()
    elseif on or drawer:IsShown() and (readable(drawer:IsMouseOver(EDGE, -EDGE, -EDGE, EDGE)) == true or Menu.GetManager():GetOpenMenu()) then
        gone = 0
    else
        gone = gone + 1
        if gone >= STAYS then
            drawer:Hide()
        end
    end
end

-- Right click opens the calendar, middle click the tracking menu, which hangs on its button in the box. The left button and the wheel stay with the map.
local function takeClicks()
    local clicks = CreateFrame("Frame", nil, Minimap)
    clicks:SetAllPoints()
    clicks:EnableMouse(true)
    clicks:SetPassThroughButtons("LeftButton")
    clicks:SetPropagateMouseMotion(true)
    clicks:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            openCalendar()
        elseif button == "MiddleButton" then
            open()
            MinimapCluster.Tracking.Button:OpenMenu()
        end
    end)
    return clicks
end

local function zoomBack()
    local last = 0
    Minimap:HookScript("OnMouseWheel", function()
        last = last + 1
        local mine = last
        C_Timer.After(ZOOM_BACK, function()
            if mine == last then
                for _ = 1, Minimap:GetZoom() do
                    Minimap.ZoomOut:Click()
                end
            end
        end)
    end)
end

local function square()
    Minimap:SetMaskTexture(WHITE)
    for _, ring in ipairs({MinimapCompassTexture, MinimapCompassTextureUnderlay}) do
        ring:SetAlpha(0)
    end
    Minimap:SetArchBlobRingScalar(0)
    Minimap:SetArchBlobRingAlpha(0)
    Minimap:SetQuestBlobRingScalar(0)
    Minimap:SetQuestBlobRingAlpha(0)
    function GetMinimapShape() -- other addons ask for it
        return "SQUARE"
    end
end

-- The map of some indoor places is a frame of its own.
local function squareHybrid()
    HybridMinimap.MapCanvas:SetUseMaskTexture(false)
    HybridMinimap.CircleMask:SetTexture(WHITE)
    HybridMinimap.MapCanvas:SetUseMaskTexture(true)
end

local EVENTS = {
    ZONE_CHANGED = updateZone, ZONE_CHANGED_INDOORS = updateZone, ZONE_CHANGED_NEW_AREA = updateZone,
    UPDATE_PENDING_MAIL = updateSigns, CRAFTINGORDERS_UPDATE_PERSONAL_ORDER_COUNTS = updateSigns,
    CALENDAR_UPDATE_PENDING_INVITES = updateSigns, CALENDAR_ACTION_PENDING = updateSigns,
    EXTERNAL_EVENT_URL_CHANGED = function()
        layout()
        updateNews()
    end,
    PET_BATTLE_OPENING_START = function() Minimap:Hide() end,
    PET_BATTLE_CLOSE = function() Minimap:Show() end,
    PLAYER_ENTERING_WORLD = function()
        updateZone()
        updateSigns()
        C_Timer.After(3, gather)
    end,
    ADDON_LOADED = function(name)
        if name == "Blizzard_HybridMinimap" then
            squareHybrid()
        end
        gather()
    end,
}

local function start()
    if C_AddOns.IsAddOnLoaded("BasicMinimap") then
        return
    end
    local anchor = ns.anchor("minimap", "Minimap", 0, 0, SIZE, SIZE)
    function anchor.home()
        return "TOPRIGHT", UIParent, "TOPRIGHT", -20, -20
    end
    anchor.place()
    anchor.fit()
    -- Everything of ours hangs on the map, so it goes with it when an arena round hides it.
    Minimap:SetParent(anchor.body)
    Minimap:SetFrameStrata("LOW")
    Minimap:SetFixedFrameStrata(true)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", anchor.body, "CENTER")
    Minimap:SetSize(SIZE, SIZE)
    square()
    if HybridMinimap then
        squareHybrid()
    end
    -- After a new size the map only draws right once its zoom has changed.
    local zoom = Minimap:GetZoom()
    Minimap:SetZoom(zoom == 0 and 1 or 0)
    Minimap:SetZoom(zoom)

    local edge = CreateFrame("Frame", nil, Minimap)
    edge:SetFrameLevel(math.max(Minimap:GetFrameLevel() - 1, 0))
    local function fitEdge() -- in pixels like the rims of the buffs beside it, so both end on one line
        local out = ns.px(Minimap, 3)
        edge:SetPoint("TOPLEFT", -out, out)
        edge:SetPoint("BOTTOMRIGHT", out, -out)
    end
    fitEdge()
    table.insert(ns.boxes, fitEdge)
    ns.back(edge)
    local clicks = takeClicks()
    view = CreateFrame("Frame", nil, Minimap)
    view:SetAllPoints()
    view:SetFrameLevel(clicks:GetFrameLevel() + 2)

    zone = ns.text(view, 13, "text", "OUTLINE")
    zone:SetPoint("BOTTOM", view, "TOP", 0, 4)
    zone:SetWidth(SIZE + 30)
    zone:SetJustifyH("CENTER")
    coords = ns.text(view, 13, "text", "OUTLINE")
    coords:SetPoint("TOPRIGHT", view, "BOTTOMRIGHT", -2, -4)

    local dates = ns.forever and "ui-hud-minimap-calendar-button" or ("ui-hud-calendar-%d-up"):format(C_DateAndTime.GetCurrentCalendarTime().monthDay)
    signs = {
        newSign("ui-hud-minimap-mail-up", mail),
        newSign(dates, invites, openCalendar),
        newSign("ui-hud-minimap-craftingorder-up", orders),
        newSign("transmog-icon-warning-small", ns.errorSign, ns.showErrors),
    }
    signs.calendar = signs[2]

    newDifficulty()
    north = ns.text(view, 13, "text", "OUTLINE")
    north:SetText("N")
    north:Hide()

    -- The three dots, by default only while the mouse is on the map.
    tools = CreateFrame("Frame", nil, view)
    tools:SetAllPoints()
    tools:SetAlpha(0)
    drawer = ns.box(CreateFrame("Frame", nil, view), "panel") -- no glass: words lie below it
    drawer:SetFrameStrata("HIGH") -- above the quests and Zygor's guide
    tools:SetFrameLevel(drawer:GetFrameLevel() + 5)
    drawer:SetPoint("TOPLEFT", view, "BOTTOMLEFT", -RIM, -1)
    drawer:SetPoint("TOPRIGHT", view, "BOTTOMRIGHT", RIM, -1)
    drawer:SetClampedToScreen(true) -- on the map, if that stands at the lower edge
    drawer:EnableMouse(true)
    drawer:Hide()
    tools.more = newMore()
    anchor.lines = {tools.more, drawer}
    drawer:SetScript("OnHide", function()
        since = 0
        tools.more:SetFrameStrata(tools:GetFrameStrata())
        come()
    end)
    drawer:SetScript("OnUpdate", function(_, passed)
        if since < ns.FADE + 0.3 then
            since = since + passed
            come()
        end
    end)
    newEntry(today, dates, openCalendar)
    local tracking = MinimapCluster.Tracking
    tracking:SetParent(drawer)
    tracking.Background:SetAlpha(0)
    add(tracking, tracking.Button)
    if ExpansionLandingPageMinimapButton then
        collect(ExpansionLandingPageMinimapButton)
    end
    if MinimapBackdrop and MinimapBackdrop.ExternalEventURLButton then
        collect(MinimapBackdrop.ExternalEventURLButton)
        MinimapBackdrop.ExternalEventURLButton.Border:SetAlpha(0)
        MinimapBackdrop.ExternalEventURLButton.SpellEffectModelScene:SetAlpha(0) -- as wide as the map, the number on the dots says it
    end
    local attic = CreateFrame("Frame")
    attic:Hide()
    if AddonCompartmentFrame then
        AddonCompartmentFrame:SetParent(attic)
    end
    MinimapCluster:SetParent(attic)
    for _, name in ipairs({"ZoomIn", "ZoomOut", "ZoomHitArea"}) do
        Minimap[name]:SetParent(attic)
    end
    zoomBack()
    gather()
    local icons = LibStub and LibStub("LibDBIcon-1.0", true)
    if icons then
        icons.RegisterCallback(view, "LibDBIcon_IconCreated", gather)
    end

    local events = CreateFrame("Frame")
    for event in pairs(EVENTS) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, ...) EVENTS[event](...) end)
    local turns = false
    ns.every(0.5, function()
        if GetCVarBool("rotateMinimap") ~= turns then
            turns = not turns
            view:SetScript("OnUpdate", turns and updateNorth or nil)
            updateNorth()
        end
        updateText()
        updateDifficulty()
        if C_Calendar.GetNumPendingInvites() ~= waiting then
            updateSigns()
        end
    end)
    local texts = {[zone] = "mapZone", [coords] = "mapCoords"}
    ns.every(0.1, function()
        local over = readable(Minimap:IsMouseOver(0, -LINE, 0, 0)) == true or drawer:IsShown() or ns.isSample("minimap")
        look()
        ns.glide(tools, (over or ns.db.mapTools == "always") and 1 or 0)
        for text, key in pairs(texts) do
            ns.glide(text, (over and ns.db[key] ~= "never" or ns.db[key] == "always") and 1 or 0)
        end
    end)
    updateZone()
    updateText()
    updateDifficulty()
    updateNorth()
    updateSigns()
    ns.frameGroups.minimap = {update = function()
        if ns.db.mapTurns then
            ns.setCVar("minimap", "rotateMinimap", "1")
        else
            ns.restoreCVars("minimap", "rotateMinimap")
        end
    end}
    ns.frameGroups.minimap.update()
end

local WHEN = {{"always", "Always"}, {"hover", "Mouse"}, {"never", "Never"}}
local function page(on)
    ns.kit.tell(on, "On the map is only what waits for you. Calendar, tracking and the buttons of your addons come out of the three dots below it.", true)
    ns.kit.inArenas(on, "hideMap", "hidden")
    ns.kit.toggle(on, "mapTurns", "Rotate minimap", "The top is where you look, an N shows north. Off: the top is north.")
    ns.kit.choice(on, "mapTools", "Show buttons", "The three dots. Mouse: while you point at the map.", {WHEN[1], WHEN[2]})
    ns.kit.choice(on, "mapZone", "Show zone name", nil, WHEN)
    ns.kit.choice(on, "mapCoords", "Show coordinates", nil, WHEN)
end

ns.module({key = "minimap", name = "Minimap", text = "A square minimap with your buffs beside it. Calendar, tracking and the buttons of your addons come out of three dots below it.", default = false, start = start, page = page})
