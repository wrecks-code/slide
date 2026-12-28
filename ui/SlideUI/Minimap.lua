-- A square minimap with a flat edge. Zone above, time and place below, each always there, under the mouse or never, mail and orders in its corner, the difficulty
-- of a dungeon or raid in the other, and the calendar with every button that addons hang on it in one drawer.
local _, ns = ...
local readable = ns.readable
local SIZE, CELL, ACROSS, ICON = 160, 32, 5, 24
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ZOOM_BACK = 10 -- seconds
local NOT_ADDONS = {ExpansionLandingPageMinimapButton = true}
local view, drawer, zone, coords, signs, tools, hard, day, north
local eventButton
local collected = {} -- buttons in the drawer, in the order they came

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
    hard:SetHeight(24)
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

-- WoW Forever has day and night, and what goes by it.
local function newDay()
    local sign = CreateFrame("Frame", nil, view)
    sign:SetSize(22, 22)
    sign:SetPoint("TOPLEFT", 3, -3)
    sign.art = sign:CreateTexture(nil, "ARTWORK")
    sign.art:SetAllPoints()
    function sign.show(light)
        sign.light = light
        sign.art:SetAtlas(light and "UI-HUD-Minimap-DayCycle" or "UI-HUD-Minimap-NightCycle")
    end
    sign.show(C_DateAndTime.IsDayTime())
    sign:SetMouseClickEnabled(false)
    sign:SetMouseMotionEnabled(true)
    sign:SetScript("OnEnter", function()
        GameTooltip:SetOwner(sign, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(sign.light and "Day" or "Night")
        GameTooltip:Show()
    end)
    sign:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return sign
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

-- The calendar is in the drawer. How many invites wait stands on it, and on the button of the drawer, which stays as long as there are any.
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

local calendar
local function updateCalendar()
    local count = C_Calendar.GetNumPendingInvites() + (eventButton() and C_ExternalEventURL.IsNew() and 1 or 0)
    setNews(tools.more, count)
    tools.more:SetIgnoreParentAlpha(count > 0)
    if calendar then
        setNews(calendar, C_Calendar.GetNumPendingInvites())
    end
end

-- Only what waits for you, from the corner inwards.
local function updateSigns()
    updateCalendar()
    local x = -4
    for _, sign in ipairs(signs) do
        local title = sign.ask()
        sign:SetShown(title ~= nil and title ~= false)
        if sign:IsShown() then
            sign:SetPoint("TOPRIGHT", view, "TOPRIGHT", x, -4)
            x = x - 24
        end
    end
end

ns.updateSigns = function()
    if signs then
        updateSigns()
    end
end

local function newSign(atlas, ask, click)
    local sign = CreateFrame("Button", nil, view)
    sign:SetSize(20, 20)
    ns.back(sign)
    sign.art = sign:CreateTexture(nil, "ARTWORK")
    sign.art:SetPoint("TOPLEFT", 2, -2)
    sign.art:SetPoint("BOTTOMRIGHT", -2, 2)
    sign.art:SetAtlas(atlas)
    sign.ask = ask
    sign:SetScript("OnEnter", function(self)
        local title, lines = ask()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(title or "")
        for _, line in ipairs(lines) do
            GameTooltip:AddLine(line, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    sign:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns.answer(sign, sign.rim, {sign.rim:GetVertexColor()})
    sign:SetScript("OnClick", click)
    sign:Hide()
    return sign
end

local function isAddonButton(frame)
    local name = frame:GetName()
    return name ~= nil and not NOT_ADDONS[name] and not collected[name]
        and (name:find("^LibDBIcon10_") or name:find("[Mm]ini[Mm]ap_?[Bb]utton$") or name:find("[Mm]ini[Mm]ap_?[Ii]con$") or name:find("MapIcon$")) ~= nil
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
    end
end

local function collect(button)
    collected[#collected + 1] = button
    collected[button:GetName() or button] = true
    button:SetParent(drawer)
    button:RegisterForDrag()
    if button:GetName() then
        flatten(button)
    end
end

local function layout()
    local count, all = 0, 0
    for _, button in ipairs(collected) do
        all = all + (button:IsShown() and 1 or 0)
    end
    -- Rows as even as can be: six are two times three, not five and one alone.
    local across = math.max(math.ceil(all / math.max(math.ceil(all / ACROSS), 1)), 1)
    for _, button in ipairs(collected) do
        if button:IsShown() then
            local column, row = count % across, math.floor(count / across)
            count = count + 1
            local cell = drawer.cells[count]
            if not cell then
                cell = CreateFrame("Frame", nil, drawer)
                cell:SetSize(ICON + 2, ICON + 2)
                ns.back(cell)
                drawer.cells[count] = cell
            end
            cell:SetPoint("TOPLEFT", 7 + column * CELL, -7 - row * CELL)
            cell:Show()
            -- Addons may have moved it since.
            button:ClearAllPoints()
            button:SetPoint("CENTER", cell, "CENTER")
            button:SetAlpha(1)
            button:SetScale(math.min(1, ICON / math.max(button:GetWidth(), 1)))
            -- The icon library nails its buttons to a layer below the drawer.
            button:SetFixedFrameStrata(false)
            button:SetFixedFrameLevel(false)
            button:SetFrameStrata(drawer:GetFrameStrata())
            button:SetFrameLevel(drawer:GetFrameLevel() + 3)
        end
    end
    for i = count + 1, #drawer.cells do
        drawer.cells[i]:Hide()
    end
    drawer:SetSize(across * CELL + 8, math.max(math.ceil(count / across), 1) * CELL + 8)
    tools.more:SetShown(count > 0)
end

-- What addons put into the game's own list becomes a button like the others, unless it already has one.
local function plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^LibDBIcon10_", ""):gsub("%W", ""):lower())
end
local listed = {}
local function newEntry(text, picture, click)
    local button = CreateFrame("Button", nil, drawer)
    button:SetSize(ICON, ICON)
    local icon = button:CreateTexture(nil, "ARTWORK")
    local atlas = picture and C_Texture.GetAtlasInfo(picture)
    if atlas then
        local part = ICON / math.max(atlas.width, atlas.height) -- few of them are square
        icon:SetPoint("CENTER")
        icon:SetSize(atlas.width * part, atlas.height * part)
        icon:SetAtlas(picture)
    else
        icon:SetAllPoints()
        icon:SetTexture(picture or 134400)
    end
    button:RegisterForClicks("AnyUp")
    button:SetScript("OnClick", click)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    collected[#collected + 1] = button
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
            newEntry(addon.text, addon.icon, function(self, mouse) addon.func(addon, {buttonName = mouse}, self) end)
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

local function toggleDrawer()
    layout()
    drawer:SetShown(not drawer:IsShown())
end

local function newMore()
    local more = CreateFrame("Button", nil, tools)
    more:SetSize(24, 16)
    more:SetPoint("BOTTOMLEFT", 4, 4)
    ns.back(more)
    ns.answer(more, more.rim, {more.rim:GetVertexColor()})
    for i = -1, 1 do
        local dot = ns.block(more, "text")
        dot:SetSize(3, 3)
        dot:SetPoint("CENTER", i * 6, 0)
    end
    more:SetScript("OnClick", toggleDrawer)
    return more
end

-- Right click opens the calendar, middle click the tracking menu. The left button and the wheel stay with the map.
local function takeClicks()
    local clicks = CreateFrame("Frame", nil, Minimap)
    clicks:SetAllPoints()
    clicks:EnableMouse(true)
    clicks:SetPassThroughButtons("LeftButton")
    clicks:SetPropagateMouseMotion(true)
    clicks:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            GameTimeFrame:Click()
        elseif button == "MiddleButton" then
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
        updateCalendar()
    end,
    DIEL_CYCLE_CHANGED = function(light) day.show(light) end,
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
    edge:SetPoint("TOPLEFT", -2, 2)
    edge:SetPoint("BOTTOMRIGHT", 2, -2)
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

    signs = {
        newSign("ui-hud-minimap-mail-up", mail),
        newSign("ui-hud-minimap-craftingorder-up", orders),
        newSign("transmog-icon-warning-small", ns.errorSign, ns.showErrors),
    }

    newDifficulty()
    if C_DateAndTime.IsDayTime then
        day = newDay()
    end
    north = ns.text(view, 13, "text", "OUTLINE")
    north:SetText("N")
    north:Hide()

    -- Tracking and the drawer, by default only while the mouse is on the map.
    tools = CreateFrame("Frame", nil, view)
    tools:SetAllPoints()
    tools:SetAlpha(0)
    tools.more = newMore()
    drawer = CreateFrame("Frame", nil, view)
    drawer:SetFrameStrata("HIGH")
    drawer:SetPoint("TOPLEFT", view, "BOTTOMLEFT", -2, -24) -- under its button, clear of the buffs
    drawer:EnableMouse(true)
    drawer.cells = {}
    ns.box(drawer, nil, nil, true)
    drawer:Hide()
    anchor.lines = {drawer}
    local tracking = MinimapCluster.Tracking
    tracking:SetParent(tools)
    tracking:ClearAllPoints()
    tracking:SetPoint("BOTTOMRIGHT", tools, "BOTTOMRIGHT", -4, 4)
    tracking.Background:SetAlpha(0)
    calendar = newEntry("Calendar", ns.forever and "ui-hud-minimap-calendar-button" or ("ui-hud-calendar-%d-up"):format(C_DateAndTime.GetCurrentCalendarTime().monthDay), function()
        drawer:Hide()
        GameTimeFrame:Click()
    end)
    if ExpansionLandingPageMinimapButton then
        collect(ExpansionLandingPageMinimapButton)
    end
    if MinimapBackdrop and MinimapBackdrop.ExternalEventURLButton then
        collect(MinimapBackdrop.ExternalEventURLButton)
        MinimapBackdrop.ExternalEventURLButton.Border:SetAlpha(0)
        MinimapBackdrop.ExternalEventURLButton.SpellEffectModelScene:SetAlpha(0) -- as wide as the map, the number on the dots says it
    end
    -- A click anywhere else closes it.
    drawer:SetScript("OnShow", function() drawer:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    drawer:SetScript("OnHide", function() drawer:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    drawer:SetScript("OnEvent", function()
        if not drawer:IsMouseOver() and not tools.more:IsMouseOver() then
            drawer:Hide()
        end
    end)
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
        if event ~= "DIEL_CYCLE_CHANGED" or day then
            events:RegisterEvent(event)
        end
    end
    events:SetScript("OnEvent", function(_, event, ...) EVENTS[event](...) end)
    view:SetScript("OnUpdate", updateNorth)
    C_Timer.NewTicker(0.5, function()
        updateText()
        updateDifficulty()
    end)
    local texts = {[zone] = "mapZone", [coords] = "mapCoords"}
    if day then
        texts[day] = "mapDay"
    end
    C_Timer.NewTicker(0.1, function()
        local over = readable(Minimap:IsMouseOver()) == true or drawer:IsShown() or ns.isSample("minimap")
        ns.glide(tools, (over or ns.db.mapTools == "always") and 1 or 0)
        for text, key in pairs(texts) do
            ns.glide(text, (over and ns.db[key] ~= "never" or ns.db[key] == "always") and 1 or 0)
        end
    end)
    updateZone()
    updateSigns()
    updateText()
    updateDifficulty()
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
    ns.kit.tell(on, "The button with the three dots holds the calendar and your addons. Right-click the map for the calendar, middle-click it to choose what is tracked.", true)
    ns.kit.inArenas(on, "hideMap", "hidden")
    ns.kit.toggle(on, "mapTurns", "Rotate minimap", "The top is where you look, an N shows north. Off: the top is north.")
    ns.kit.choice(on, "mapTools", "Show buttons", "Tracking and the three dots. Mouse: only while you point at the map.", {WHEN[1], WHEN[2]})
    ns.kit.choice(on, "mapZone", "Show zone name", nil, WHEN)
    ns.kit.choice(on, "mapCoords", "Show coordinates", nil, WHEN)
    if ns.forever then
        ns.kit.choice(on, "mapDay", "Show day and night", "A sun or a moon in the corner.", WHEN)
    end
end

ns.module({key = "minimap", name = "Minimap", text = "A square minimap with your buffs beside it. Addon buttons are tucked away in a small menu.", default = false, start = start, page = page})
