-- The game's damage meter: a dark head with the name of the list, below it bars like the health bars.
-- Its rows are written with secret values, so nothing here reads one. Its buttons only show while the mouse is on it.
local _, ns = ...
local WHITE = "Interface\\Buttons\\WHITE8X8"
local HEAD, GAP = 24, 2 -- height of the head, pixels around a bar
local BUTTONS = {"MinimizeButton", "SettingsDropdown"}

local dressed = {} -- [part of the game] = what belongs to it here

local function isRegion(part)
    return type(part) == "table" and part.GetObjectType ~= nil
end

local function clear(region)
    if isRegion(region) and region:GetAlpha() ~= 0 then
        region:SetAlpha(0)
    end
end

local function clearAll(frame, keys)
    for _, key in ipairs(keys) do
        clear(frame[key])
    end
end

local function wash(texture, frame)
    if texture then
        texture:SetTexture(WHITE)
        texture:SetVertexColor(1, 1, 1)
        texture:SetAlpha(0.1)
        texture:ClearAllPoints()
        texture:SetAllPoints(frame)
    end
end

local function grey(frame)
    for _, region in ipairs({frame:GetRegions()}) do
        if region:GetObjectType() == "Texture" then
            region:SetDesaturated(true)
        end
    end
end

local function dressScrollBar(frame)
    local thumb = frame.Track.Thumb
    clearAll(frame.Track, {"Begin", "Middle", "End"})
    clearAll(thumb, {"Begin", "Middle", "End"})
    if not dressed[frame] then
        local flat = ns.block(thumb, "soft", "ARTWORK")
        flat:SetPoint("TOP")
        flat:SetPoint("BOTTOM")
        flat:SetWidth(4)
        dressed[frame] = {}
    end
end

local function dressClose(frame)
    clear(frame:GetNormalTexture())
    clear(frame:GetPushedTexture())
    clear(frame:GetDisabledTexture())
    if not dressed[frame] then
        dressed[frame] = {}
        for _, turn in ipairs({45, -45}) do
            local line = ns.block(frame, "text", "ARTWORK")
            line:SetSize(13, 2)
            line:SetPoint("CENTER")
            line:SetRotation(math.rad(turn))
        end
        wash(frame:GetHighlightTexture(), frame)
    end
end

-- The game paints and places a row anew with every change of its look.
local function layRow(row)
    local bar, icon = row.StatusBar, row.Icon
    clearAll(bar, {"Background", "BackgroundEdge"})
    local gap = ns.px(row, GAP)
    local size = (ns.readable(row:GetHeight()) or 24) - 2 * gap
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", gap, 0)
    icon:SetSize(size, size)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", row:ShouldShowBarIcons() and size + 2 * gap or gap, -gap)
    bar:SetPoint("BOTTOMRIGHT", -gap, gap)
    bar.Name:ClearAllPoints()
    bar.Name:SetPoint("LEFT", 6, 0)
    bar.Name:SetPoint("RIGHT", bar.Value, "LEFT", -8, 0)
    bar.Value:ClearAllPoints()
    bar.Value:SetPoint("RIGHT", -6, 0)
end

local function there(value)
    return issecretvalue(value) or value ~= nil
end

-- Short numbers, and no sign of the faction in front of enemies. Rows of the list have a source, those of its details a spell.
local function writeRow(row)
    local bar = row.StatusBar
    if row.deathRecapID and row.deathRecapID ~= 0 then
        return -- a time, not a number
    end
    if there(row.sourceName) and not row:GetClassificationAtlasElement() then
        bar.Name:SetFormattedText("%d. %s", row.index, row.sourceName)
    end
    local first, second = row.value, row.valuePerSecond
    if not there(first) then
        return
    end
    if row:ShowsValuePerSecondAsPrimary() and there(second) then
        first, second = second, first
    elseif row.suppressValuePerSecond then
        second = nil
    end
    local numbers, say = row:GetNumberDisplayType(), ns.db.meterShort and ns.short or BreakUpLargeNumbers
    local all, share = ns.readable(row.sessionTotalValue), ""
    if numbers == Enum.DamageMeterNumbers.Complete and all and all > 0 and ns.readable(row.value) then
        share = ("  %.0f%%"):format(row.value / all * 100)
    end
    if numbers ~= Enum.DamageMeterNumbers.Minimal and there(second) then
        bar.Value:SetFormattedText("%s (%s)%s", say(first), say(second), share)
    else
        bar.Value:SetFormattedText("%s%s", say(first), share)
    end
end

local function dressRow(row)
    if dressed[row] or not row.StatusBar then
        return
    end
    dressed[row] = {}
    ns.glassBehind(row)
    local bar = row.StatusBar
    local fill = bar:GetStatusBarTexture()
    fill:SetTexture(ns.BAR)
    local veil = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    veil:SetAllPoints(fill)
    veil:SetColorTexture(unpack(ns.VEIL))
    fill:SetVertexColor(ns.shade(fill:GetVertexColor()))
    hooksecurefunc(row, "SetStatusBarColor", function(_, color)
        fill:SetVertexColor(ns.shade(color:GetRGB()))
    end)
    for _, text in ipairs({bar.Name, bar.Value}) do
        text:SetFont(ns.FONT, 13, "OUTLINE")
        text:SetTextColor(unpack(ns.COLORS.text))
    end
    layRow(row)
    for _, change in ipairs({"UpdateStyle", "UpdateBackground", "SetBarHeight"}) do
        hooksecurefunc(row, change, layRow)
    end
    writeRow(row)
    for _, change in ipairs({"UpdateName", "UpdateValue"}) do
        hooksecurefunc(row, change, writeRow)
    end
end

local function dressList(list)
    local function rows()
        for _, row in ipairs({list.ScrollBox.ScrollTarget:GetChildren()}) do
            dressRow(row)
        end
    end
    rows()
    hooksecurefunc(list.ScrollBox, "Update", rows)
    dressScrollBar(list.ScrollBar)
end

-- The game only writes "O" and "C". A single fight keeps its number.
local SESSIONS = {[Enum.DamageMeterSessionType.Overall] = "Overall", [Enum.DamageMeterSessionType.Current] = "Current"}
local function saySession(meter)
    local dropdown, word = meter.SessionDropdown, SESSIONS[meter:GetSessionType()]
    if word then
        dropdown.SessionName:SetText(word)
    end
    dropdown:SetWidth(math.ceil(dropdown.SessionName:GetUnboundedStringWidth()) + 4)
end

local function dressMeter(meter)
    local list, head = meter.MinimizeContainer, meter.Header
    local own = {}
    dressed[meter] = own
    clear(head)
    head:SetHeight(HEAD)
    clear(list.Background)
    ns.back(own, meter)
    own.rim:ClearAllPoints()
    own.rim:SetPoint("TOPLEFT", head, 5, 0) -- as wide as the rows below
    own.rim:SetPoint("BOTTOMRIGHT", head, -1, 0)

    local time, kind, session = meter.SessionTimer, meter.DamageMeterTypeDropdown, meter.SessionDropdown
    time:ClearAllPoints()
    time:SetPoint("LEFT", head, 13, 0)
    kind:ClearAllPoints()
    kind:SetPoint("LEFT", time, "RIGHT")
    kind:SetHitRectInsets(0, -100, 0, 0) -- the name opens the list, the arrow is gone
    session:ClearAllPoints()
    session:SetPoint("RIGHT", head, -7, 0)
    meter.SettingsDropdown:ClearAllPoints()
    meter.SettingsDropdown:SetPoint("RIGHT", session, "LEFT", -2, 0)
    meter.MinimizeButton:ClearAllPoints()
    meter.MinimizeButton:SetPoint("RIGHT", meter.SettingsDropdown, "LEFT", -2, 0)
    kind.TypeName:ClearAllPoints()
    kind.TypeName:SetPoint("LEFT", kind)
    kind.TypeName:SetPoint("RIGHT", meter.MinimizeButton, "LEFT", -4, 0)
    clear(kind.Arrow)
    clearAll(session, {"Background", "Arrow"})
    if session.Text then
        session.Text:SetAlpha(0) -- the choice of the list once more, squeezed to "O..."
    end
    for text, color in pairs({[time] = "soft", [kind.TypeName] = "text", [session.SessionName] = "soft", [list.NotActive] = "soft"}) do
        text:SetFont(ns.FONT, 13, "OUTLINE")
        text:SetTextColor(unpack(ns.COLORS[color]))
    end

    hooksecurefunc(meter, "SetSession", saySession)
    saySession(meter)

    grey(meter.SettingsDropdown)
    local fold = meter.MinimizeButton
    clear(fold:GetNormalTexture())
    clear(fold:GetPushedTexture())
    wash(fold:GetHighlightTexture(), fold)
    own.unfold = ns.block(fold, "soft")
    own.unfold:SetSize(2, 10)
    own.unfold:SetPoint("CENTER")
    local dash = ns.block(fold, "soft")
    dash:SetSize(10, 2)
    dash:SetPoint("CENTER")

    dressList(list)
    -- Your own row, pinned to the end of a long list: the game puts it a little below the last row there, which shows through it.
    local mine = list.LocalPlayerEntry
    dressRow(mine)
    local solid = mine:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetColorTexture(unpack(ns.COLORS.panel))
    solid:SetPoint("TOPLEFT", 0, 1)
    solid:SetPoint("BOTTOMRIGHT", 0, -1)
    hooksecurefunc(meter, "ShowLocalPlayerEntry", function(_, first)
        local bar, gap = DamageMeter:GetBarHeight(), DamageMeter:GetBarSpacing()
        local high = ns.readable(list.ScrollBox:GetHeight())
        if not high then
            return
        end
        local side = first and "TOP" or "BOTTOM"
        local rest = first and 0 or (high + gap) % (bar + gap)
        mine:SetPoint(side .. "LEFT", list.ScrollBox, side .. "LEFT", 0, rest)
        mine:SetPoint(side .. "RIGHT", list.ScrollBox, side .. "RIGHT", 0, rest)
    end)
    local source = list.SourceWindow
    clear(source.Background)
    ns.glassBehind(source, true)
    dressList(source)
    dressClose(source.CloseButton)
end

-- Six whole rows without a scroll bar, down to where the action bars end. Resizing the window from here would run the game's
-- list with this addon's hands and break it on secret values, so its place goes into the edit mode layout, once. The game
-- applies that itself at the next load.
local ROWS, METER_LEAST, EDGE_GAP = 6, 120, 20
local LAYOUT = "Slide UI"
local function seatMeter()
    if ns.saved.meterSeated or InCombatLockdown() or IsInInstance() then
        return
    end
    local bar, gap = DamageMeter:GetBarHeight(), DamageMeter:GetBarSpacing()
    local height = math.max(math.ceil(HEAD + 2 + ROWS * bar + (ROWS - 1) * gap + 6 + 1), METER_LEAST)
    local right, bottom = EDGE_GAP - 1, ns.barsBottom() - 6 -- what the game leaves free around the rows
    local left, low, wide, high = ns.rectOf(DamageMeter)
    if left and math.abs(high - height) < 1 and math.abs(low - bottom) < 1 and math.abs(UIParent:GetWidth() - left - wide - right) < 1 then
        ns.saved.meterSeated = true
        return
    end
    local info = C_EditMode.GetLayouts()
    local layouts = EditModePresetLayoutManager:GetCopyOfPresetLayouts() -- the number of the active one counts these too
    tAppendAll(layouts, info.layouts)
    info.layouts = layouts
    local active = layouts[info.activeLayout]
    if not active or active.layoutName ~= LAYOUT and not tContains(ns.FORMER.layouts, active.layoutName) then -- a layout of your own stays as it is
        return
    end
    for _, system in ipairs(active.systems) do
        if system.system == DamageMeter.system and system.systemIndex == DamageMeter.systemIndex then
            system.anchorInfo = {point = "BOTTOMRIGHT", relativeTo = "UIParent", relativePoint = "BOTTOMRIGHT", offsetX = -right, offsetY = bottom}
            system.anchorInfo2, system.isInDefaultPosition = nil, false
            for _, setting in ipairs(system.settings) do
                if setting.setting == Enum.EditModeDamageMeterSetting.FrameHeight then
                    setting.value = height - METER_LEAST
                end
            end
            C_EditMode.SaveLayouts(info)
            return
        end
    end
end

-- The second and third window are no part of the layout: the game keeps their places by itself, wherever they were before Slide. The
-- setup takes them along once, above the chat and one on the other. From then on they stay where you pull them.
local BESIDE, BETWEEN = 16, 8
function ns.seatOtherMeters()
    local wait, who = SlideUIProfiles.metersWait or {}, UnitGUID("player")
    if not wait[who] or InCombatLockdown() then
        return
    end
    wait[who] = nil
    local low = ns.aboveChat()
    for i = 2, 3 do
        local window = _G["DamageMeterSessionWindow" .. i]
        if window and window:IsShown() then
            local ratio = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
            window:ClearAllPoints()
            window:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", BESIDE / ratio, low / ratio)
            window:SetUserPlaced(true)
            low = low + window:GetHeight() * ratio + BETWEEN
        end
    end
    if ns.raidAnchor then
        ns.raidAnchor.place()
    end
    if ns.frameGroups.party and ns.frameGroups.party.fit then
        ns.frameGroups.party.fit()
    end
end

-- How far the party frames have to move over for those that stand left of them. nil: they are in nobody's way.
function ns.metersBeside(left, low, high)
    local most
    for i = 2, 3 do
        local window = _G["DamageMeterSessionWindow" .. i]
        if window and window:IsVisible() then
            local x, y, wide, tall = ns.rectOf(window)
            local over = x and x < left and y < low + high and y + tall > low and x + wide + BETWEEN - left
            if over and over > 0 and over < 160 then
                most = math.max(most or 0, over)
            end
        end
    end
    return most
end

-- How high they reach in the column above the chat, for the raid frames.
function ns.metersAbove(low, right)
    local top = low
    for i = 2, 3 do
        local window = _G["DamageMeterSessionWindow" .. i]
        if window and window:IsVisible() then
            local left, bottom, _, high = ns.rectOf(window)
            if left and left < right and bottom < top + 2 * BETWEEN and bottom + high > top then
                top = bottom + high + BETWEEN
            end
        end
    end
    return top
end

-- The list begins at the top, so a short one would leave a gap below and six rows stand on the bags. It slides along with its
-- length: the last row always ends the same distance above them. Only its point is shifted, never its size, and only while the
-- layout has it in our corner. Below the last row the mouse goes through to the bags. In edit mode it stands where the layout says.
local ABOVE_BAGS, REST = 12, 7 -- REST: what is left of the window below six rows
ns.meterFree = 0 -- how much of it is empty
local function emptyBelow(window)
    local list = window.MinimizeContainer
    local _, low, _, high = ns.rectOf(window)
    if not low or ns.roundShown() then
        return 0
    elseif not list:IsShown() then
        return high - HEAD - REST
    end
    local lowest
    for _, row in ipairs({list.ScrollBox.ScrollTarget:GetChildren()}) do
        local _, y = ns.rectOf(row)
        lowest = row:IsShown() and y and math.min(lowest or y, y) or lowest
    end
    return lowest and not list.LocalPlayerEntry:IsShown() and math.max(lowest - low - REST, 0) or 0
end
local function goalOfMeter(at)
    local floor, bag = at.offsetY + REST, MainMenuBarBackpackButton
    if bag and bag:IsVisible() then
        local left, low, wide, high = ns.rectOf(bag)
        local from, _, width = ns.rectOf(DamageMeter)
        if left and from and left < from + width and from < left + wide and low < at.offsetY + REST then
            floor = low + high + ABOVE_BAGS
        end
    end
    return floor - REST - ns.meterFree - at.offsetY
end
local slider = CreateFrame("Frame")
local function slide(_, passed)
    local now = select(5, DamageMeter:GetPoint(1)) - slider.from
    local new = slider.goal == 0 and EditModeManagerFrame:IsShown() and 0 or ns.step(now, slider.goal, passed)
    if math.abs(new - now) > 0.01 then
        DamageMeter:AdjustPointsOffset(0, new - now)
    else
        slider:SetScript("OnUpdate", nil)
    end
end
local function place(window)
    local at = DamageMeter.systemInfo and DamageMeter.systemInfo.anchorInfo
    local ours = at and at.point == "BOTTOMRIGHT" and at.relativePoint == "BOTTOMRIGHT" and math.abs(at.offsetX + EDGE_GAP - 1) < 1 and at.offsetY < 60
    if not ours then
        return
    end
    local editing = EditModeManagerFrame:IsShown()
    if editing and slider.goal == 0 or not editing and window:IsMouseOver(0, ns.meterFree, 0, 0) then
        return
    end
    ns.meterFree = editing and 0 or emptyBelow(window)
    for _, part in ipairs({window, window.MinimizeContainer.ScrollBox}) do
        part:SetHitRectInsets(0, 0, 0, ns.meterFree)
    end
    for _, part in ipairs({DamageMeter, window}) do
        part:SetClampedToScreen(editing) -- the empty part may go below the edge of the screen
    end
    slider.goal, slider.from = editing and 0 or goalOfMeter(at), at.offsetY
    slider:SetScript("OnUpdate", slide)
end

-- A window that shows one fight stays on its number when all of them are deleted, and would be empty for good. Then it goes to the
-- newest one, which is "Current".
local function toNewest()
    local saved, i = {}, 1
    for _, fight in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do
        saved[fight.sessionID] = true
    end
    while _G["DamageMeterSessionWindow" .. i] do
        local meter = _G["DamageMeterSessionWindow" .. i]
        local chosen = dressed[meter] and meter:GetSessionID()
        if chosen and not saved[chosen] then
            DamageMeter:SetSessionWindowSessionID(meter, Enum.DamageMeterSessionType.Current, nil)
        end
        i = i + 1
    end
end

-- Whoever was in your group stays in the list for good. Alone again, all of it starts anew with your first fight, so until then the
-- numbers of the group are still there. In the moment before the fight, when nothing is secret yet.
local COUNTED, mine = {Enum.DamageMeterType.DamageDone, Enum.DamageMeterType.HealingDone}, false
local function startAnew()
    if IsInGroup() then
        mine = false
    elseif ns.db.meterAlone and not mine then
        mine = true
        for _, kind in ipairs(COUNTED) do
            for _, source in ipairs(C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Overall, kind).combatSources) do
                if not source.isLocalPlayer then
                    C_DamageMeter.ResetAllCombatSessions()
                    toNewest()
                    return
                end
            end
        end
    end
end

-- Not a single fight in any segment: then there is nothing to choose either, and the title goes too.
local function isEmpty()
    return not InCombatLockdown() and not ns.roundShown() and #C_DamageMeter.GetAvailableCombatSessions() == 0
        and #C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Overall, Enum.DamageMeterType.DamageDone).combatSources == 0
end

local function watchMeters()
    ns.meterEmpty = isEmpty()
    if not InCombatLockdown() then
        toNewest()
    end
    local i = 1
    while _G["DamageMeterSessionWindow" .. i] do
        local meter = _G["DamageMeterSessionWindow" .. i]
        if meter:IsVisible() then
            if not dressed[meter] then
                xpcall(dressMeter, geterrorhandler(), meter)
            end
            if i == 1 and dressed[meter].rim then
                place(meter)
            end
            local over = meter:IsMouseOver(0, i == 1 and ns.meterFree or 0, 0, 0)
            if dressed[meter].rim then
                dressed[meter].rim:SetAlpha(ns.db.meterBack)
                dressed[meter].back:SetAlpha(ns.db.meterBack)
            end
            for _, key in ipairs(BUTTONS) do
                ns.glide(meter[key], over and 1 or 0)
            end
            if dressed[meter].unfold then
                dressed[meter].unfold:SetShown(not meter.MinimizeContainer:IsShown())
            end
        end
        i = i + 1
    end
end

ns.module({key = "meter", name = "Damage meter", text = "Changes the look of the game's own damage meter.", start = function()
    ns.startRounds()
    watchMeters()
    ns.every(0.2, watchMeters)
    C_Timer.After(6, function()
        seatMeter()
        ns.seatOtherMeters()
    end)
    local fights = CreateFrame("Frame")
    fights:RegisterEvent("PLAYER_REGEN_DISABLED")
    fights:RegisterEvent("GROUP_JOINED") -- a short one without a fight of yours counts too
    fights:SetScript("OnEvent", startAnew)
end, page = function(on)
    ns.kit.inArenas(on, "hideMeter", "hidden, it keeps counting")
    ns.kit.toggle(on, "meterRound", "Show last Solo Shuffle round", "Shows damage and healing of the last round until the next one starts.")
    ns.kit.toggle(on, "meterAlone", "Start anew when you are alone", "After a group, with your first fight. Its numbers stay until then.")
    ns.kit.toggle(on, "meterShort", "Short numbers", "1.2M in place of 1,234,567.")
    ns.kit.slider(on, "meterBack", "Title bar opacity", 0, 1, 0.05, ns.kit.percent)
end})

-- The game's windows go where they are pulled to by their title and get the size they are pulled to at the corner.
local NEVER = {GameMenuFrame = true, EditModeManagerFrame = true}
local LEAST, MOST = 0.5, 1.8
local taken = {} -- [window] = {strip, grip, before: its own scale}
local placing = false

local function locked(window)
    return InCombatLockdown() and window:IsProtected()
end

local function whole(window) -- the large map covers the screen
    return window == WorldMapFrame and window:IsMaximized()
end

local function putWindow(window)
    local kept = (ns.saved.windows or {})[window:GetName()]
    if placing or not kept or locked(window) or whole(window) then
        return
    end
    placing = true
    if kept[3] and window:GetScale() ~= kept[3] then
        window:SetScale(kept[3])
    end
    local ratio = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left = Clamp(kept[1], 60 - window:GetWidth() * ratio, UIParent:GetWidth() - 60)
    local top = Clamp(kept[2], 60, UIParent:GetHeight())
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / ratio, top / ratio)
    placing = false
end

-- The arrow in the title is only there while there is something to put back.
local function showBack(window)
    local back = taken[window] and taken[window].back
    if back then
        back:SetShown(ns.saved.windows ~= nil and ns.saved.windows[window:GetName()] ~= nil)
    end
end

local function keepWindow(window)
    local left, bottom, _, height = ns.rectOf(window)
    if left then
        ns.saved.windows = ns.saved.windows or {}
        ns.saved.windows[window:GetName()] = {left, bottom + height, taken[window].grip and window:GetScale() or nil}
        showBack(window)
    end
end

local function giveBack(window)
    if ns.saved.windows and not locked(window) then
        ns.saved.windows[window:GetName()] = nil
        window:SetScale(taken[window].before)
        UpdateUIPanelPositions(window)
        showBack(window)
    end
end

local function newBack(window, strip)
    local back = CreateFrame("Button", nil, strip)
    back:SetSize(20, 20)
    back:SetPoint("RIGHT", -2, 0)
    back.sign = ns.sign(back, "undo", 16, "lightblue")
    back.sign:SetPoint("CENTER")
    back.sign:SetAlpha(0.8)
    back:SetScript("OnClick", function() giveBack(window) end)
    back:SetScript("OnEnter", function()
        back.sign:SetAlpha(1)
        GameTooltip:SetOwner(back, "ANCHOR_TOP")
        GameTooltip:SetText("Reset this window")
        GameTooltip:AddLine("Back to its normal size and place.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    back:SetScript("OnLeave", function()
        back.sign:SetAlpha(0.8)
        GameTooltip:Hide()
    end)
    return back
end

local function newStrip(window)
    local title = window.TitleContainer or window.BorderFrame and window.BorderFrame.TitleContainer or window
    local strip = CreateFrame("Frame", nil, window)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT", -56, 0) -- its buttons are there
    strip:SetHeight(24)
    strip:SetFrameLevel(title:GetFrameLevel() + 1)
    strip:EnableMouse(true)
    strip:SetPropagateMouseClicks(true)
    strip:SetPropagateMouseMotion(true)
    strip:RegisterForDrag("LeftButton")
    strip:SetScript("OnDragStart", function()
        if not locked(window) and not whole(window) then
            strip.pulls = true
            window:SetMovable(true)
            window:StartMoving()
        end
    end)
    strip:SetScript("OnDragStop", function()
        if strip.pulls then
            strip.pulls = nil
            window:StopMovingOrSizing()
            window:SetUserPlaced(false) -- else the game keeps a place of its own
            keepWindow(window)
            putWindow(window)
        end
    end)
    strip:SetScript("OnMouseUp", function(_, key)
        if key == "RightButton" then
            giveBack(window)
        end
    end)
    return strip
end

local function newGrip(window, level)
    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(level)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function pull()
        local x = GetCursorPosition() / UIParent:GetEffectiveScale()
        local kept = ns.saved.windows[window:GetName()]
        kept[3] = Clamp(grip.scale * (x - kept[1]) / grip.wide, LEAST, MOST)
        putWindow(window)
    end
    grip:SetScript("OnMouseDown", function(_, key)
        if key == "LeftButton" and not locked(window) then
            keepWindow(window)
            local _, _, wide = ns.rectOf(window)
            grip.scale, grip.wide = window:GetScale(), wide
            grip:SetScript("OnUpdate", pull)
        end
    end)
    local function done()
        grip:SetScript("OnUpdate", nil)
    end
    grip:SetScript("OnMouseUp", done)
    grip:SetScript("OnHide", done)
    grip:SetScript("OnEnter", function()
        GameTooltip:SetOwner(grip, "ANCHOR_RIGHT")
        GameTooltip:SetText("Drag to change the size")
        GameTooltip:AddLine("Ctrl + mouse wheel does the same, anywhere on the window. Drag the title to move it. The arrow in the title resets the window.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return grip
end

-- Ctrl and the wheel, anywhere on a window. What scrolls in there would take the wheel, so while Ctrl is down something lies over
-- the window that only knows the wheel. Clicks go through it.
local wheel = CreateFrame("Frame", nil, UIParent)
wheel:SetFrameStrata("TOOLTIP")
wheel:EnableMouse(false)
wheel:EnableMouseWheel(true)
wheel:Hide()

local function windowUnderMouse()
    local best
    for window, own in pairs(taken) do
        if own.grip and window:IsVisible() and window:IsMouseOver() and not locked(window)
                and (not best or window:GetFrameLevel() > best:GetFrameLevel()) then
            best = window
        end
    end
    return best
end

local function aimWheel()
    local window = IsControlKeyDown() and windowUnderMouse() or nil
    if window ~= wheel.window then
        wheel.window = window
        wheel:ClearAllPoints()
        if window then
            wheel:SetAllPoints(window)
        end
    end
    wheel:SetShown(window ~= nil)
end

-- What is under the mouse stays under it.
wheel:SetScript("OnMouseWheel", function(_, delta)
    local window = wheel.window
    if not window or locked(window) then
        return
    end
    keepWindow(window)
    local kept = ns.saved.windows[window:GetName()]
    local x, y = GetCursorPosition()
    local screen, before = UIParent:GetEffectiveScale(), window:GetScale()
    x, y = x / screen, y / screen
    local after = Clamp(before + delta * 0.05, LEAST, MOST)
    kept[1], kept[2], kept[3] = x - (x - kept[1]) * after / before, y + (kept[2] - y) * after / before, after
    putWindow(window)
end)

local ctrl = CreateFrame("Frame")
local function whileDown()
    aimWheel()
    if not IsControlKeyDown() then
        ctrl:SetScript("OnUpdate", nil)
    end
end
ctrl:SetScript("OnEvent", function()
    if IsControlKeyDown() then
        ctrl:SetScript("OnUpdate", whileDown)
    end
end)

local function takeWindow(window)
    local name = window and window:GetName()
    if not name or not window:IsShown() then
        return
    elseif taken[window] then
        putWindow(window)
        showBack(window)
        return
    end
    local panel = UIPanelWindows[name]
    local area = panel and panel.area or window:GetAttribute("UIPanelLayout-area")
    if NEVER[name] or area == "full" or InCombatLockdown() then -- in a fight at its next opening
        return
    end
    local own = {before = window:GetScale(), strip = newStrip(window)}
    taken[window] = own
    own.back = newBack(window, own.strip)
    showBack(window)
    if window ~= WorldMapFrame then -- the map finds the mouse only in its own size
        own.grip = newGrip(window, own.strip:GetFrameLevel())
    end
    hooksecurefunc(window, "SetPoint", function() putWindow(window) end)
    putWindow(window)
end

ns.module({key = "windows", name = "Move Blizzard windows", text = "Drag the title. Ctrl + mouse wheel changes the size. The arrow there resets it.", start = function()
    hooksecurefunc("ShowUIPanel", takeWindow)
    ctrl:RegisterEvent("MODIFIER_STATE_CHANGED")
    for name in pairs(UIPanelWindows) do -- those open already
        if type(_G[name]) == "table" and _G[name].GetName then
            takeWindow(_G[name])
        end
    end
end})

-- The edit mode layout that belongs to all this: {system, its number, place or false, settings}. The interface is always equally
-- high, but not equally wide: what belongs to the side hangs on the edge it is close to, what belongs to the fight on the middle.
local SCALE = 0.8
local SYSTEMS = {
    {0, 1, {"TOPRIGHT", "MultiBarBottomRight", "TOPLEFT", -4, 0}, "0=0 1=2 2=8 3=3 4=2 6=1 8=1 9=1"},
    {0, 2, {"TOPLEFT", "UIParent", "BOTTOM", -189.8, 122.4}, "0=0 1=2 2=8 3=3 4=2 5=0 9=1"},
    {0, 3, {"TOPLEFT", "UIParent", "BOTTOM", -37, 198}, "0=0 1=4 2=12 3=3 4=2 5=0 9=1"},
    {0, 4, {"BOTTOMLEFT", "MultiBarBottomRight", "BOTTOMRIGHT", 4, 0}, "0=1 1=3 2=12 3=3 4=2 5=0 9=1"},
    {0, 5, {"BOTTOMLEFT", "MultiBarRight", "BOTTOMRIGHT", 4, 0}, "0=1 1=3 2=12 3=3 4=2 5=0 9=1"},
    {0, 6, {"BOTTOM", "UIParent", "BOTTOM", 385, 242}, "0=0 1=3 2=12 3=5 4=2 5=0 9=0"},
    {0, 7, {"BOTTOMLEFT", "MainActionBar", "BOTTOMRIGHT", 4, 0}, "0=0 1=3 2=12 3=5 4=2 5=0 9=0"},
    {0, 8, {"TOPLEFT", "UIParent", "TOPLEFT", 0, 0}, "0=1 1=1 2=12 3=5 4=2 5=0 9=0"},
    {0, 11, {"BOTTOM", "UIParent", "BOTTOM", 0, 202}, "0=0 1=1 3=5 4=2"}, -- stances: nobody has them and a pet
    {0, 12, {"BOTTOM", "UIParent", "BOTTOM", 0, 202}, "0=0 1=1 3=5 4=2 9=0"},
    {0, 13, {"BOTTOM", "UIParent", "BOTTOM", 322, 202}, "0=0 1=1 3=5 4=2"}, -- beside the pet you control with it
    {1, 0, {"CENTER", "UIParent", "CENTER", 0, -227.2}, "0=0 1=0 2=0"},
    {2, 0, false, "0=0 1=0 2=5 3=5"},
    -- What bosses, quests and vehicles bring stands on the action bars or the quests if the game places it. The large button has its
    -- icon in the middle of 256 x 128. Boss frames are the only thing beside the party and above the raid.
    {3, 6, {"TOPRIGHT", "UIParent", "TOPLEFT", 150, -122}, ""},
    {4, 0, {"TOP", "UIParent", "BOTTOM", -288, 258}, ""},
    {5, 0, {"BOTTOMLEFT", "UIParent", "BOTTOM", 16.5, 218}, ""},
    {6, 1, {"TOPLEFT", "UIParent", "TOP", 246, -22}, "0=0 1=0 2=0 3=11 5=5 6=5"},
    {6, 2, {"TOPRIGHT", "BuffFrame", "BOTTOMRIGHT", -15, -4}, "0=0 1=0 2=0 4=8 5=5 6=5 10=1"},
    {6, 3, {"TOPLEFT", "UIParent", "CENTER", -336, 58}, "0=0 1=0 2=0 3=11 5=5 6=5 8=0"},
    {7, 0, {"TOP", "UIParent", "CENTER", -55, 314}, ""},
    {8, 0, {"TOPLEFT", "UIParent", "BOTTOMLEFT", 40.3, 178}, "0=3 1=89 2=1 3=20"},
    {9, 0, {"TOPLEFT", "UIParent", "BOTTOM", 357, 234}, ""},
    {11, 0, {"TOPLEFT", "UIParent", "BOTTOMRIGHT", -307.4, 304}, ""},
    {12, 0, {"TOPLEFT", "UIParent", "TOPRIGHT", -277.4, -211}, "0=0 1=0 2=0"},
    {13, 0, {"TOP", "UIParent", "BOTTOM", 0, 34}, "0=0 1=0 2=3"}, -- below the experience
    -- Above the chat are the raid and the calls for your team, so the bags go into the corner, the first one outermost.
    {14, 0, {"BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -19, 4}, "0=0 1=0 2=5"},
    {15, 1, {"TOP", "UIParent", "TOP", 0, -2}, "3=10"},
    {15, 2, {"TOP", "UIParent", "TOP", 0, ns.forever and -2 or -21}, "3=10"}, -- below the first: a reputation beside experience or honor
    {16, 0, {"BOTTOMRIGHT", "MainActionBar", "BOTTOMLEFT", -8, 0}, "0=5"}, -- the figure for broken armor, on one line with the first bar
    {17, 0, false, "0=0"},
    {18, 0, {"TOPLEFT", "UIParent", "TOPLEFT", 200, -140}, "0=10"},
    {19, 0, {"TOP", "UIParent", "BOTTOM", -288, 258}, "0=0"},
    {20, 1, {"CENTER", "UIParent", "CENTER", 0, 100.4}, "0=0 1=12 2=1 3=5 4=2 6=0 8=1 9=1 10=1"},
    {20, 2, {"CENTER", "UIParent", "CENTER", 0, 0}, "0=0 1=7 2=1 3=5 4=2 6=0 8=1 9=1 10=1"},
    {20, 3, {"CENTER", "UIParent", "CENTER", 0, 200}, "0=1 1=1 2=1 3=4 4=5 6=0 8=0 9=1 10=1"},
    {20, 4, false, "0=1 1=1 2=0 3=5 4=5 6=2 7=0 8=1 9=1 10=1"},
    {21, 0, {"TOPLEFT", "UIParent", "BOTTOM", -77, 414.1}, "0=1 2=1 3=0 4=5 5=5 6=0 8=0 9=3 10=0 11=0 12=5 13=0 14=1 15=0"},
    {22, 1, {"TOPLEFT", "UIParent", "TOP", 232, -192.6}, "0=1 1=1 2=0 3=5 4=3 5=0 6=50 7=1 8=1 9=1 10=1 11=0 12=50 13=0"},
    {22, 2, false, "3=5 4=3 6=50 7=0 8=1"},
    {22, 3, false, "3=5 4=3 6=50 7=0 8=1"},
    {22, 4, false, "3=5 4=3 6=50 7=0 8=1"},
    {23, 0, {"BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -19, 42.8}, "0=0 1=0 2=1 4=29 5=2 6=50 8=1 9=1 10=1 11=5 12=50"},
    {24, 0, {"TOP", "UIParent", "CENTER", 0, 158}, ""},
    {25, 0, {"BOTTOM", "UIParent", "BOTTOM", 0, 202}, ""}, -- totems, where others have their pet
    {26, 1, false, "0=1"}, -- the two gryphons, in WoW Forever a part of their own
    {26, 2, false, "0=1"},
    {27, 0, false, "0=10"},
    {28, 0, false, "0=5"},
}

-- How the bars stand, chosen in the setup. "mouse" is what SYSTEMS says: two bars for the keyboard as one block, then one of
-- three by four for each finger of a mouse with twelve buttons. "classic", for the player "Standard", is three
-- rows of twelve and the fourth and fifth bar upright at the right edge of the screen, as the game has them. "three" and "two" are
-- plain rows on the same line above the edge; further bars, if somebody has them on, stand left and right of the rows and are as high
-- as they are. Those, "sides" with two rows and both bars at the edge, and "modern" with only the fourth bar there, are no longer
-- offered, but stay for whoever has them.
local LOW, LINE = 48.6, 37.8
local function inRows(count)
    local side = "0=0 1=" .. count .. " 2=12 3=3 4=2 5=0 9=1"
    local top = {"BOTTOM", "UIParent", "BOTTOM", 0, LOW + count * LINE + 4}
    return {
        {0, 1, {"BOTTOM", "UIParent", "BOTTOM", 0, LOW}, "0=0 1=1 2=12 3=3 4=2 6=1 8=1 9=1"},
        {0, 2, {"BOTTOM", "UIParent", "BOTTOM", 0, LOW + LINE}, "0=0 1=1 2=12 3=3 4=2 5=0 9=1"},
        {0, 3, {"BOTTOM", "UIParent", "BOTTOM", 0, LOW + 2 * LINE}, "0=0 1=1 2=12 3=3 4=2 5=0 9=1"},
        {0, 4, {"BOTTOMLEFT", "MainActionBar", "BOTTOMRIGHT", 8, 0}, side},
        {0, 5, {"BOTTOMRIGHT", "MainActionBar", "BOTTOMLEFT", -8, 0}, side},
        {0, 7, {"BOTTOM", "UIParent", "BOTTOM", -385, 242}, "0=0 1=3 2=12 3=5 4=2 5=0 9=0"},
        {0, 11, top, "0=0 1=1 3=5 4=2"},
        {0, 12, top, "0=0 1=1 3=5 4=2 9=0"},
        {25, 0, top, ""},
    }
end
local SHAPES = {two = inRows(2), three = inRows(3), modern = inRows(2), sides = inRows(2), classic = inRows(3), mouse = {}}
SHAPES.modern[4] = {0, 4, {"RIGHT", "UIParent", "RIGHT", -4, 0}, "0=1 1=1 2=12 3=3 4=2 5=0 9=1"}
for _, name in ipairs({"classic", "sides"}) do
    SHAPES[name][4] = SHAPES.modern[4]
    SHAPES[name][5] = {0, 5, {"RIGHT", "UIParent", "RIGHT", -4 - LINE, 0}, SHAPES.modern[4][4]}
end
-- With those two at the edge there is room beside the rows for whoever has the last three on as well.
SHAPES.classic[6] = {0, 7, {"BOTTOMLEFT", "MainActionBar", "BOTTOMRIGHT", 8, 0}, "0=0 1=3 2=12 3=3 4=2 5=0 9=0"}
table.insert(SHAPES.classic, {0, 6, {"BOTTOMRIGHT", "MainActionBar", "BOTTOMLEFT", -8, 0}, "0=0 1=3 2=12 3=3 4=2 5=0 9=0"})
table.insert(SHAPES.classic, {0, 8, {"BOTTOMLEFT", "UIParent", "BOTTOM", 394, 8}, "0=1 1=2 2=12 3=3 4=2 5=0 9=0"})
for _, one in ipairs(SHAPES.two) do
    for _, ours in ipairs(SYSTEMS) do
        if ours[1] == one[1] and ours[2] == one[2] then
            table.insert(SHAPES.mouse, ours)
        end
    end
end

-- only: just these systems, else all. A number of its own, as "0:11", is one of several.
-- place: only where they stand, how they look stays.
local function putOurs(layout, only, from, place)
    for _, system in ipairs(layout.systems) do
        for _, ours in ipairs(from or SYSTEMS) do
            if (not only or only[ours[1]] or only[ours[1] .. ":" .. ours[2]]) and ours[1] == system.system and ours[2] == (system.systemIndex or 0) then
                local at, values = ours[3], {}
                if at then
                    system.anchorInfo = {point = at[1], relativeTo = at[2], relativePoint = at[3], offsetX = at[4], offsetY = at[5]}
                    system.anchorInfo2, system.isInDefaultPosition = nil, false
                end
                for setting, value in (place and "" or ours[4]):gmatch("(%d+)=(%d+)") do
                    values[tonumber(setting)] = tonumber(value)
                end
                for _, setting in ipairs(system.settings) do
                    setting.value = values[setting.setting] or setting.value
                end
            end
        end
    end
end

-- What stands at the right edge makes room for the bars there and begins as high as they do: the quests in the layout, our own
-- things and Zygor's guide by themselves (ns.edgeTaken, ns.edgeFree, ns.edgeTop).
local BESIDE, QUESTS, LIST = 28, -277.4, 260 -- the list is that wide with the lines below its headlines
function ns.edgeTaken()
    return SlideUIProfiles.edge == 2 and BESIDE + LINE or SlideUIProfiles.edge and BESIDE or 0
end
-- How far the bars reach in from the right edge, and a little air.
local function reach(bars)
    return bars > 0 and 4 + bars * LINE + 6 or 0
end
function ns.edgeFree()
    return reach(SlideUIProfiles.edge == 2 and 2 or SlideUIProfiles.edge and 1 or 0)
end
-- Where we have put the list so far, from the right edge.
local PUT = {QUESTS, QUESTS - BESIDE, QUESTS - BESIDE - LINE, QUESTS - BESIDE + 20, QUESTS - BESIDE - LINE + 20, -LIST - reach(1), -LIST - reach(2)}
local function shareOf(point)
    return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("TOP") and 0 or point:find("BOTTOM") and 1 or 0.5
end
-- Where something of the layout is, from the upper right corner. The game writes the same place in other words once you have been in
-- edit mode.
local function fromCorner(system, long, tall)
    local at, wide, high = system.anchorInfo, UIParent:GetSize()
    local toX, toY = shareOf(at.relativePoint)
    local fromX, fromY = shareOf(at.point)
    return at.offsetX + (toX - 1) * wide - fromX * long, at.offsetY - toY * high + fromY * tall
end
local function put(system, left, top, long, tall)
    local x, y = fromCorner(system, long, tall)
    if math.abs(x - left) < 0.5 and math.abs(y - top) < 0.5 then
        return
    end
    system.anchorInfo = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPRIGHT", offsetX = left, offsetY = top}
end
-- On a narrow screen the list would reach your target that far down. There two bars at the edge begin higher, and what the boss does
-- next is further left, with bars of 70 %, between the list and the raid warnings.
local NARROW, TOP, HIGHER = 1640, 211, 209 -- TOP: of the list without bars beside it, HIGHER: of the bars
local BUTTON, BAR, AIR = 36, 449.6, 6 -- a button, twelve below each other, and what is empty above the first picture of the list
local NEXT, NEXT_LONG, SHORT, NEXT_SHORT = 232, 256, 20, 188 -- SHORT: 70 % as the layout writes it, 50 is all of it
local function isClose()
    return UIParent:GetWidth() < NARROW and SlideUIProfiles.edge == 2
end
-- How far below the upper edge of the screen the bars begin, or nil without any.
function ns.edgeTop()
    if not SlideUIProfiles.edge then
        return nil
    end
    local first, wide, high = _G.MultiBarRightButton1, UIParent:GetSize()
    if first and first:IsVisible() then
        local left, low, _, tall = ns.rectOf(first)
        if left and left > wide - 100 and low + tall > high / 2 then
            return high - low - tall
        end
    end
    return isClose() and HIGHER or (high - BAR) / 2
end
local function edgeTopIn(layout)
    local high, close, top = UIParent:GetHeight(), isClose(), nil
    for _, system in ipairs(layout.systems) do
        if system.system == 0 and (system.systemIndex == 4 or system.systemIndex == 5) and system.anchorInfo.relativeTo == "UIParent" then
            local left, y = fromCorner(system, BUTTON, BAR)
            if left > -100 and (math.abs(y + (high - BAR) / 2) < 1 or math.abs(y + HIGHER) < 1) then -- else you have moved it
                y = close and -HIGHER or -(high - BAR) / 2
                put(system, left, y, BUTTON, BAR)
            end
            top = left > -100 and -y or top
        end
    end
    return top or (high - BAR) / 2
end
-- before: where the list was the last time with this order of the bars.
local function moveQuests(layout, before)
    local free, wide, close = ns.edgeFree(), UIParent:GetWidth(), isClose()
    local bars = free > 0 and edgeTopIn(layout)
    local level = bars and math.max(bars - AIR, close and 0 or TOP) or TOP
    local last = SlideUIProfiles.questsTop
    for _, system in ipairs(layout.systems) do
        local placed = system.anchorInfo.relativeTo == "UIParent" and not system.isInDefaultPosition -- else the game does it
        if system.system == 12 and placed then
            system.anchorInfo = CopyTable(before or system.anchorInfo)
            local tall = 400
            for _, setting in ipairs(system.settings) do
                tall = setting.setting == 0 and 400 + setting.value * 10 or tall
            end
            local left, top = fromCorner(system, LIST, tall)
            local goal, ours = free > 0 and -LIST - free or QUESTS, false
            for _, x in ipairs(PUT) do
                ours = ours or math.abs(left - x) < 1
            end
            if ours then
                local usual = math.abs(top + TOP) < 1 or last and math.abs(top + last) < 1
                put(system, goal, usual and -level or top, LIST, tall)
                SlideUIProfiles.questsTop = usual and level or last
            elseif bars and left > goal and -top < bars + BAR and -top + tall > bars then
                put(system, goal, top, LIST, tall) -- you have put it there, but now it would be on the bars
            end
        elseif system.system == 22 and system.systemIndex == 1 and placed then
            local left, top = fromCorner(system, NEXT_LONG, 300)
            local usual, aside = NEXT - wide / 2, -LIST - free - 4 - NEXT_SHORT
            if math.abs(left - usual) < 1 or math.abs(left - aside) < 1 then
                put(system, close and aside or usual, top, NEXT_LONG, 300)
                for _, setting in ipairs(system.settings) do
                    if setting.setting == 12 and (setting.value == 50 or setting.value == SHORT) then
                        setting.value = close and SHORT or 50
                    end
                end
            end
        end
    end
end

-- On a narrow screen the chat ends where the fifth bar begins, left of the rows, and between a raid and that of your pet is no
-- room for the energy of a boss. The width of the chat is written in two parts.
local CHAT, LEFTMOST = 389, 430
local function chatWidth(system)
    local wide = 0
    for _, setting in ipairs(system.settings) do
        wide = wide + (setting.setting == 0 and setting.value * 100 or setting.setting == 1 and setting.value or 0)
    end
    return wide
end
local function fitNarrow(layout, energy)
    local all = UIParent:GetWidth()
    local wide = math.floor(math.min(CHAT, all / 2 - LEFTMOST))
    for _, system in ipairs(all < NARROW and layout.systems or {}) do
        for _, setting in ipairs(system.system == 8 and wide >= 300 and chatWidth(system) == CHAT and system.settings or {}) do
            setting.value = setting.setting == 0 and math.floor(wide / 100) or setting.setting == 1 and wide % 100 or setting.value
        end
        if system.system == 4 and energy then
            system.anchorInfo = {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = 350, offsetY = -20}
        end
    end
end

local function newLayout(kind)
    local layout = EditModePresetLayoutManager:GetCopyOfPresetLayouts()[1]
    layout.layoutName, layout.layoutType, layout.layoutIndex = LAYOUT, kind, nil
    putOurs(layout)
    putOurs(layout, nil, SHAPES[SlideUIProfiles.bars or "three"])
    moveQuests(layout)
    fitNarrow(layout, true)
    return layout
end

-- All layouts as the game counts them, its own first, which of them is ours, and where a new one goes: to those for all
-- characters, or if they are full to those of this one. No place without room in either.
local function layouts()
    local info = C_EditMode.GetLayouts()
    local all, kinds = EditModePresetLayoutManager:GetCopyOfPresetLayouts(), Enum.EditModeLayoutType
    local presets, count, last = #all, {}, {}
    tAppendAll(all, info.layouts)
    info.layouts = all
    local ours, former
    for i, layout in ipairs(all) do
        local kind = layout.layoutType
        if kind ~= kinds.Preset then
            count[kind], last[kind] = (count[kind] or 0) + 1, i
            ours = layout.layoutName == LAYOUT and (kind == kinds.Account or not ours) and i or ours
            former = tContains(ns.FORMER.layouts, layout.layoutName) and i or former
        end
    end
    local place
    for _, kind in ipairs({kinds.Character, kinds.Account}) do
        if (count[kind] or 0) < Constants.EditModeConsts.EditModeMaxLayoutsPerType then
            place = {at = (last[kind] or last[kinds.Account] or presets) + 1, kind = kind}
        end
    end
    return info, ours, former, place
end

function ns.lookFits()
    local _, ours, former, place = layouts()
    return (ours or former or place) ~= nil
end

-- What you have of your own in edit mode, as the list of the first window wants it.
function ns.ownLayouts()
    local info, list = layouts(), {}
    for _, layout in ipairs(info.layouts) do
        if layout.layoutType ~= Enum.EditModeLayoutType.Preset then
            list[#list + 1] = {layout.layoutName, 134269, keep = true, parts = {}, kind = layout.layoutType}
        end
    end
    return list
end

-- The way the game's own window deletes one.
function ns.deleteLayout(name, kind)
    local info = layouts()
    for i, layout in ipairs(info.layouts) do
        if layout.layoutName == name and layout.layoutType == kind then
            table.remove(info.layouts, i)
            C_EditMode.SaveLayouts(info)
            C_EditMode.OnLayoutDeleted(i)
            return
        end
    end
end

function ns.renameLayout()
    local info, ours, former = layouts()
    if former and not ours then
        info.layouts[former].layoutName = LAYOUT
        C_EditMode.SaveLayouts(info)
    end
end

-- "Classic" had two rows at first. Whoever has them keeps them under another name.
local function splitClassic()
    local kept = SlideUIProfiles.barsKept
    if SlideUIProfiles.classicThree then
        return
    elseif SlideUIProfiles.bars == "classic" then
        SlideUIProfiles.bars = "sides"
    end
    if kept then
        kept.classic, kept.sides = nil, kept.classic
    end
    SlideUIProfiles.classicThree = true
end

-- Where a part of the game hangs, from the lower left corner. The game writes the same place in other words when it saves.
local function spot(system)
    local at = system.anchorInfo
    if at.relativeTo ~= "UIParent" then
        return 0, 0
    end
    local to, wide, high = at.relativePoint, UIParent:GetSize()
    return at.offsetX + (to:find("LEFT") and 0 or to:find("RIGHT") and wide or wide / 2),
        at.offsetY + (to:find("BOTTOM") and 0 or to:find("TOP") and high or high / 2)
end

-- Up to 0.8.2 some parts stood on others: here is where, from the middle of the screen and from its lower edge, or from the upper
-- one if that is less than zero. What bosses and quests bring was where the game puts it. Elsewhere it was you who put them there.
local WAS = {["6:3"] = {-370.1, 502.5}, ["7:0"] = {-33, -162}, ["9:0"] = {-278, 394}, ["22:1"] = {206.6, -192.6}}
local BROUGHT = {["0:13"] = true, ["3:6"] = true, ["4:0"] = true, ["5:0"] = true, ["18:0"] = true, ["19:0"] = true, ["24:0"] = true}
local function freePlaces(layout)
    local only = {}
    for _, system in ipairs(layout.systems) do
        local number, name = system.system, system.system .. ":" .. (system.systemIndex or 0)
        local x, y = spot(system)
        local was, wide, high = WAS[name], UIParent:GetSize()
        if was and math.abs(x - wide / 2 - was[1]) < 1 and math.abs(y - was[2] - (was[2] < 0 and high or 0)) < 1
            or number == 14 and x > 20 and x < 220 and y > 275 and y < 330
            or BROUGHT[name] and system.isInDefaultPosition then
            only[name] = true
        end
    end
    putOurs(layout, only, nil, true)
    if only["14:0"] then -- upright on others before, now lying in the corner
        putOurs(layout, {[14] = true})
    end
    fitNarrow(layout, only["4:0"])
end

function ns.nameLayout()
    local info, ours = layouts()
    splitClassic()
    -- Layouts from the first day in WoW Forever have gryphons, and totems on top of the bars.
    if ns.forever and ours and not SlideUIProfiles.noGryphons then
        putOurs(info.layouts[ours], {[25] = true, [26] = true})
        C_EditMode.SaveLayouts(info)
        SlideUIProfiles.noGryphons = true
    end
    if ns.forever and ours and not SlideUIProfiles.bagsLeft then
        putOurs(info.layouts[ours], {[14] = true})
        C_EditMode.SaveLayouts(info)
        SlideUIProfiles.bagsLeft = true
    end
    if ours and not SlideUIProfiles.menuLower then
        for _, system in ipairs(info.layouts[ours].systems) do
            local x, y = spot(system)
            if system.system == 13 and math.abs(x - UIParent:GetWidth() / 2) < 1 and math.abs(y - 38) < 1 then -- else you have moved it
                putOurs(info.layouts[ours], {[13] = true}, nil, true)
                C_EditMode.SaveLayouts(info)
                break
            end
        end
        SlideUIProfiles.menuLower = true
    end
    if ours and not SlideUIProfiles.freePlaces then
        freePlaces(info.layouts[ours])
        C_EditMode.SaveLayouts(info)
        SlideUIProfiles.freePlaces = true
    end
    if ours and not SlideUIProfiles.stancesMiddle then
        for _, system in ipairs(info.layouts[ours].systems) do
            if system.system == 0 and system.systemIndex == 11 and system.isInDefaultPosition then -- else you have moved it
                putOurs(info.layouts[ours], {["0:11"] = true})
                C_EditMode.SaveLayouts(info)
                break
            end
        end
        SlideUIProfiles.stancesMiddle = true
    end
    if not ns.forever and ours and not SlideUIProfiles.secondLine then
        for _, system in ipairs(info.layouts[ours].systems) do
            local x, y = spot(system)
            if system.system == 15 and system.systemIndex == 2 and math.abs(x - UIParent:GetWidth() / 2) < 1 and math.abs(y - UIParent:GetHeight() + 2) < 1 then -- else you have moved it
                putOurs(info.layouts[ours], {["15:2"] = true}, nil, true)
                C_EditMode.SaveLayouts(info)
                break
            end
        end
        SlideUIProfiles.secondLine = true
    end
    if ours and not SlideUIProfiles.armorLevel then
        for _, system in ipairs(info.layouts[ours].systems) do
            local at = system.anchorInfo
            if system.system == 16 and at.relativeTo == "MainActionBar" and at.point == "TOPRIGHT" and at.relativePoint == "TOPLEFT" then -- else you have moved it
                putOurs(info.layouts[ours], {[16] = true}, nil, true)
                C_EditMode.SaveLayouts(info)
                break
            end
        end
        SlideUIProfiles.armorLevel = true
    end
    if ours and SlideUIProfiles.edge and not SlideUIProfiles.questsLevel then
        moveQuests(info.layouts[ours])
        C_EditMode.SaveLayouts(info)
        SlideUIProfiles.questsLevel = true
    end
end

-- What the layout holds right now: "classic", "three", "mouse", the older "two", "sides" and "modern", or "own" for what somebody made of it. nil without our layout.
function ns.barShape()
    local info, ours = layouts()
    if not ours then
        return nil
    end
    local values = {}
    for _, system in ipairs(info.layouts[ours].systems) do
        for _, setting in ipairs(system.system == 0 and system.settings or {}) do
            values[system.systemIndex .. ":" .. setting.setting] = setting.value
        end
    end
    local lines, buttons, moved = values["1:1"], values["1:2"], ns.isOn("blocks") -- the module that puts them together itself
    if lines == 2 and buttons == 8 and not (moved and ns.saved.blocksWay == "rows") then
        return "mouse"
    end
    if moved or lines ~= 1 or buttons ~= 12 then
        return "own"
    elseif values["4:0"] == 1 then
        return values["4:1"] ~= 1 and "own" or values["5:0"] == 1 and values["5:1"] == 1 and (SlideUIProfiles.bars == "sides" and "sides" or "classic") or "modern"
    end
    return values["4:1"] == 2 and "two" or values["4:1"] == 3 and "three" or "own"
end

-- Whether a bar will wait for the mouse in a shape you don't have yet. much: how much you see, if that is still being chosen.
function ns.startsHidden(shape, bar, much)
    local kept = (SlideUIProfiles.barsKept or {})[shape]
    if shape ~= "mouse" or kept then
        return shape == "mouse" and (bar == "MultiBarLeft" and kept.last or bar == "MultiBarRight" and kept.fourth) == 0
    end
    return bar == "MultiBarLeft" and (much or ns.viewNow()) ~= "all"
end

-- The next shape. The one before is kept as it was, with everything moved by hand, so trying one out takes nothing away.
local ORDER = {"blocksWay"} -- which bar is in which block
for _, name in ipairs({"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}) do
    ORDER[#ORDER + 1] = "block" .. name
end
ns.BAR_ORDER = ORDER
function ns.setBarShape(shape, much)
    splitClassic()
    local info, ours = layouts()
    local before, kept = ns.barShape(), SlideUIProfiles.barsKept or {}
    local last = ns.startsHidden(shape, "MultiBarLeft", much)
    if shape == before then
        last = ns.saved.fadeMultiBarLeft == 0
    end
    SlideUIProfiles.bars, SlideUIProfiles.barsKept = shape ~= "own" and shape or SlideUIProfiles.bars, kept
    local again, edge = kept[shape], SlideUIProfiles.edge
    if again then
        SlideUIProfiles.edge = again.edge
    elseif shape ~= "own" then
        SlideUIProfiles.edge = (shape == "classic" or shape == "sides") and 2 or shape == "modern" and 1 or nil
    end
    if ours then
        local layout, mine = info.layouts[ours], {}
        for i, system in ipairs(layout.systems) do
            for _, one in ipairs(SHAPES.two) do
                if one[1] == system.system and one[2] == (system.systemIndex or 0) then
                    mine[#mine + 1] = CopyTable(system)
                    for _, old in ipairs(again and again.systems or {}) do
                        if old.system == system.system and old.systemIndex == system.systemIndex then
                            layout.systems[i] = CopyTable(old)
                        end
                    end
                    break
                end
            end
        end
        local quests
        for _, system in ipairs(layout.systems) do
            quests = quests or system.system == 12 and not system.isInDefaultPosition and system.anchorInfo
        end
        kept[before] = {systems = mine, blocks = ns.isOn("blocks"), last = ns.saved.fadeMultiBarLeft, fourth = ns.saved.fadeMultiBarRight, edge = edge, quests = quests and CopyTable(quests)}
        kept[before].order = {}
        for _, key in ipairs(ORDER) do
            kept[before].order[key] = ns.saved[key]
        end
        if not again then
            putOurs(layout, nil, SHAPES[shape])
        end
        moveQuests(layout, again and again.quests)
        C_EditMode.SaveLayouts(info)
    end
    local blocks = shape == "mouse"
    if again then
        blocks = again.blocks
    end
    for _, key in ipairs(blocks and ORDER or {}) do
        ns.saved[key] = again and (again.order or ns.saved)[key] or not again and ns.DEFAULTS[key] or ns.saved[key]
    end
    if ns.isOn("blocks") ~= blocks then
        ns.setOn("blocks", blocks)
    end
    -- The layout is one for all profiles, so the order that belongs to it is too.
    for _, other in pairs(SlideUIProfiles.list or {}) do
        if other ~= ns.saved and type(other.modules) == "table" and (other.modules.blocks or false) ~= blocks then
            other.modules.blocks = blocks
            for _, key in ipairs(blocks and ORDER or {}) do
                other[key] = ns.saved[key]
            end
        end
    end
    -- All of them can be seen from the start, only the last of the blocks waits for the mouse. The page of the bars changes it.
    ns.saved.fadeMultiBarLeft = again and (again.last or 1) or last and 0 or 1
    ns.saved.fadeMultiBarRight = again and (again.fourth or again.edge and 0) or 1
end

function ns.keptBars()
    return (SlideUIProfiles.barsKept or {}).own ~= nil
end

-- Ours, or the one you have chosen in the game since then. That one stays, on the next character or specialization too.
local function scaleFits()
    if math.abs(UIParent:GetHeight() - 768 / SCALE) < 1 then
        return true
    end
    local note = ((SlideUIProfiles.before or {}).all or {}).uiScale
    local now = tonumber(C_CVar.GetCVar("uiScale"))
    return note ~= nil and now ~= nil and math.abs(now - SCALE) > 0.001 and math.abs(now - (tonumber(note.was) or 0)) > 0.001
end

function ns.hasLook()
    local info, ours = layouts()
    return ours ~= nil and info.activeLayout == ours and scaleFits()
end

-- The game remembers the layout for every specialization of every character.
function ns.lookSlot()
    return UnitGUID("player") .. "#" .. (C_SpecializationInfo.GetSpecialization() or 0)
end

-- On a low screen the small letters would only be eight pixels high, so they start larger, where there is room for it. Only with a
-- new layout and only what is still as it came; in the settings it is a text size like any other.
local LETTERS = {"party", "enemies", "player", "target", "focus", "versus", "flag", "bases", "score", "fps", "queue"}
local function fitLetters()
    local _, height = GetPhysicalScreenSize()
    local size = math.floor(Clamp(768 / SCALE / height, 1, 1.25) * 20 + 0.001) / 20
    for _, key in ipairs(size > 1 and LETTERS or {}) do
        ns.saved[key .. "Text"] = ns.saved[key .. "Text"] == 1 and size or ns.saved[key .. "Text"]
    end
end

function ns.takeLook()
    local info, ours, _, place = layouts()
    local active = info.layouts[info.activeLayout]
    if active and info.activeLayout ~= ours then
        SlideUIProfiles.layoutBefore = SlideUIProfiles.layoutBefore or {}
        SlideUIProfiles.layoutBefore[ns.lookSlot()] = active.layoutName
    end
    if ours then
        if info.activeLayout ~= ours then
            C_EditMode.SetActiveLayout(ours)
        end
    elseif place then
        table.insert(info.layouts, place.at, newLayout(place.kind))
        fitLetters()
        SlideUIProfiles.noGryphons, SlideUIProfiles.bagsLeft, SlideUIProfiles.freePlaces, SlideUIProfiles.stancesMiddle, SlideUIProfiles.questsLevel, SlideUIProfiles.menuLower, SlideUIProfiles.secondLine = true, true, true, true, true, true, true
        C_EditMode.SaveLayouts(info)
        C_EditMode.OnLayoutAdded(place.at, true, false)
    else
        ns.tell("Edit Mode is full", "Delete a layout you no longer use, then type /slide setup.")
    end
    if not scaleFits() then
        ns.setCVar("setup", "useUiScale", "1")
        ns.setCVar("setup", "uiScale", tostring(SCALE))
    end
end

-- Without ours for good. This specialization gets the layout from before, and deleting ours takes it from all others: there the game
-- goes back to its own first one, so only who had another one before has to come by (looksWaiting).
function ns.dropLook()
    local notes, slot = SlideUIProfiles.layoutBefore or {}, ns.lookSlot()
    local info, ours = layouts()
    local before, active = notes[slot], info.layouts[info.activeLayout]
    if ours and info.activeLayout == ours or not ours and before and active and active.layoutType == Enum.EditModeLayoutType.Preset then
        local at = 1
        for i, layout in ipairs(info.layouts) do
            at = i ~= ours and layout.layoutName == before and i or at
        end
        if at ~= info.activeLayout then
            info.activeLayout = at
            C_EditMode.SetActiveLayout(at)
        end
    end
    if ours then
        table.remove(info.layouts, ours)
        C_EditMode.SaveLayouts(info)
        C_EditMode.OnLayoutDeleted(ours)
    else
        notes[slot] = nil -- only now it is sure: a reload right after the click can be faster than the game
    end
end

-- The names of the other specializations of this character that had a layout of their own.
function ns.looksWaiting()
    local names, first = {}, EditModePresetLayoutManager:GetCopyOfPresetLayouts()[1].layoutName
    for slot, layout in pairs(SlideUIProfiles.layoutBefore or {}) do
        local who, spec = slot:match("^([^#]+)#(%d+)$")
        local _, name = C_SpecializationInfo.GetSpecializationInfo(tonumber(spec) or 0)
        if layout == first or who == UnitGUID("player") and not name then
            SlideUIProfiles.layoutBefore[slot] = nil
        elseif who == UnitGUID("player") then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

-- The layout from before, on this specialization.
function ns.leaveLook()
    local before = (SlideUIProfiles.layoutBefore or {})[ns.lookSlot()]
    local info, ours = layouts()
    if before and info.activeLayout == ours then
        for i, layout in ipairs(info.layouts) do
            if layout.layoutName == before then
                C_EditMode.SetActiveLayout(i)
                break
            end
        end
    end
    ns.restoreCVars("setup")
end
