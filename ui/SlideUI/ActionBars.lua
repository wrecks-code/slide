-- The look of the action buttons: the flat block of the suite around the icons. Places, keys and slots stay the game's.
-- What the buttons hide, grey out and light up is in Bars.lua.
local _, ns = ...
local readable = ns.readable
local COUNTS = {ActionButton = 12, MultiBarBottomLeftButton = 12, MultiBarBottomRightButton = 12, MultiBarRightButton = 12,
    MultiBarLeftButton = 12, MultiBar5Button = 12, MultiBar6Button = 12, MultiBar7Button = 12, PetActionButton = 10, StanceButton = 10}
-- Second pictures of what the cast bar and the swipe already show.
local DOUBLES = {"SpellCastAnimFrame", "InterruptDisplay", "CooldownFlash"}
local marks = {} -- [button] = {veil, line} for out of range and its rim
local slots = {} -- [button] = {frame, rim} of an empty one

local BAR_OF = {ActionButton = "MainActionBar", PetActionButton = "PetActionBar", StanceButton = "StanceBar"}
local bars = {} -- [button] = name of its bar
local pointed = {} -- [name of a bar] = true while the mouse is on its block

local function drawKey(button)
    local when = ns.db.barKeys
    ns.tint(button.HotKey, ns.COLORS.text, (when == "always" or when == "hover" and pointed[bars[button]]) and 1 or 0)
end

function ns.pointBar(name, on)
    if on ~= (pointed[name] or false) then
        pointed[name] = on
        for button in pairs(marks) do
            if bars[button] == name then
                drawKey(button)
            end
        end
    end
end

-- Charges as dashes, white for each one there is. How many there are is secret in arenas, so a bar behind bars counts them.
local MOST = 6
local function drawCharges(button)
    local mark = marks[button]
    local info = C_ActionBar.HasAction(button.action) and C_ActionBar.GetActionCharges(button.action)
    local most = info and readable(info.maxCharges) or 0
    local on = ns.db.barCharges == "dashes" and most > 1 and most <= MOST
    button.Count:SetAlpha(on and 0 or 1)
    if not on then
        if mark.charges then
            mark.charges:Hide()
        end
        return
    end
    local bar = mark.charges
    if not bar then
        bar = CreateFrame("StatusBar", nil, button)
        bar:SetFrameLevel(button.cooldown:GetFrameLevel() + 2)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        bar:SetStatusBarColor(1, 1, 1)
        bar.back = ns.block(bar, "dark", "BACKGROUND")
        bar.gaps = {}
        mark.charges = bar
    end
    -- Along the whole lower edge of the icon, one equal part for each.
    local one = ns.px(button, 1)
    local width, height, gap = button.icon:GetWidth(), 5 * one, 2 * one
    bar:SetPoint("BOTTOMLEFT", button.icon)
    bar:SetPoint("BOTTOMRIGHT", button.icon)
    bar:SetHeight(height)
    bar.back:SetPoint("TOPLEFT", 0, gap)
    bar.back:SetPoint("BOTTOMRIGHT")
    for i = 1, math.max(most - 1, #bar.gaps) do
        bar.gaps[i] = bar.gaps[i] or ns.block(bar, "dark", "OVERLAY")
        bar.gaps[i]:SetShown(i < most)
        bar.gaps[i]:SetSize(gap, height)
        bar.gaps[i]:SetPoint("LEFT", math.floor(i * width / most / one + 0.5) * one - gap / 2, 0)
    end
    bar:SetMinMaxValues(0, most)
    bar:SetValue(info.currentCharges)
    bar:Show()
end

local function placeKey(button)
    button.HotKey:ClearAllPoints()
    button.HotKey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -3, -3)
    button.HotKey:SetSize(button:GetWidth() - 4, math.max(button:GetWidth() * 0.32, 11) + 2)
end

local function wash(texture, button, alpha)
    texture:SetColorTexture(1, 1, 1, alpha)
    texture:ClearAllPoints()
    texture:SetAllPoints(button.icon)
end

-- The game puts its own art back whenever a bar changes.
local function drawArt(button)
    for _, name in ipairs({"NormalTexture", "SlotArt", "SlotBackground"}) do
        if button[name] then
            button[name]:SetTexture(nil)
        end
    end
    wash(button.PushedTexture, button, 0.25)
end

-- The edge is two pixels on the screen, so it depends on the size of the bar.
local function fit(button)
    local edge = ns.px(button, 3)
    button.icon:SetPoint("TOPLEFT", edge, -edge)
    button.icon:SetPoint("BOTTOMRIGHT", -edge, edge)
    marks[button].rim.fit()
    if slots[button] then
        slots[button].rim.fit()
    end
    marks[button].active.fit()
    marks[button].line:SetThickness(ns.px(button, 3))
    local width = button:GetWidth()
    local number = button.cooldown:GetCountdownFontString()
    number:ClearAllPoints()
    button.cooldown.shift = ns.db.barKeys == "always" and -width * 0.12 or 0 -- clear of the key above
    number:SetPoint("CENTER", 0, button.cooldown.shift)
    if button.Name then
        -- The number of a macro stands above the dashes, below the middle otherwise.
        local side = ns.db.barCharges == "dashes" and "RIGHT" or ""
        button.Name:ClearAllPoints()
        button.Name:SetPoint("BOTTOM" .. side, side == "" and 0 or -3, side == "" and 3 or 9)
        button.Name:SetJustifyH(side == "" and "CENTER" or "RIGHT")
    end
    if button.action then
        drawCharges(button)
    end
end

-- Not usable: grey and dark. Not enough focus: only dark. The game tells them apart by a blue tint.
-- Dead: all of them the same grey.
local dead = false
local tints = {} -- [button] = draws it again
local function drawUsable(button)
    local icon, own = button.icon, false
    local last = {icon:GetVertexColor()}
    local function draw(_, red, green, blue)
        if own or not readable(red) then
            return
        end
        own = true
        last[1], last[2], last[3] = red, green, blue
        local poor = red < 1 and blue == 1 and not dead
        if dead then
            icon:SetVertexColor(0.4, 0.4, 0.4)
            red = 0.4
        elseif poor then
            icon:SetVertexColor(0.45, 0.45, 0.45)
        end
        icon:SetDesaturated(red < 1 and not poor)
        own = false
    end
    draw(icon, unpack(last))
    hooksecurefunc(icon, "SetVertexColor", draw)
    tints[button] = function() icon:SetVertexColor(unpack(last)) end
end

local function drawRange(button, checks, inside)
    local mark = marks[button]
    if mark then
        local far = not dead and readable(checks) == true and readable(inside) == false
        mark.veil:SetShown(far)
        mark.line:SetShown(far)
        if button.HotKey:GetText() == RANGE_INDICATOR then
            button.HotKey:Hide()
        end
        drawKey(button)
    end
end

local function readRange(button)
    local inside
    if C_ActionBar.HasAction(button.action) then
        inside = readable(C_ActionBar.IsActionInRange(button.action))
    end
    drawRange(button, inside ~= nil, inside)
end

local function readDead()
    local now = readable(UnitIsDeadOrGhost("player")) == true
    if now ~= dead then
        dead = now
        for button, tint in pairs(tints) do
            tint()
            if button.action then
                readRange(button)
            end
        end
    end
end

-- A white frame: this one is running. A line at the bottom would look like a charge, and anything behind the icon shines
-- through while the bars are faint.
local function newActive(button)
    local active, icon, sides = CreateFrame("Frame", nil, button), button.icon, {}
    active:SetAllPoints(icon)
    for i = 1, 4 do
        sides[i] = active:CreateTexture(nil, "OVERLAY")
        sides[i]:SetColorTexture(1, 1, 1)
    end
    local top, bottom, left, right = unpack(sides)
    function active.fit()
        local wide = ns.px(button, 3)
        top:SetPoint("BOTTOMLEFT", icon, "TOPLEFT", -wide, 0)
        top:SetPoint("BOTTOMRIGHT", icon, "TOPRIGHT", wide, 0)
        top:SetHeight(wide)
        bottom:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", -wide, 0)
        bottom:SetPoint("TOPRIGHT", icon, "BOTTOMRIGHT", wide, 0)
        bottom:SetHeight(wide)
        left:SetPoint("TOPRIGHT", icon, "TOPLEFT")
        left:SetPoint("BOTTOMRIGHT", icon, "BOTTOMLEFT")
        left:SetWidth(wide)
        right:SetPoint("TOPLEFT", icon, "TOPRIGHT")
        right:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT")
        right:SetWidth(wide)
    end
    return active
end

-- The game also calls a spell active while you cast it. The cast bar tells that.
local function isCast(button)
    if not button.action then
        return false
    end
    local kind, id, sub = GetActionInfo(button.action)
    -- A macro can be casting something else than the spell it shows, as the demon whose sacrifice comes next.
    if kind == "macro" and type((UnitCastingInfo("player"))) ~= "nil" then
        return true
    end
    local spell = kind == "spell" and id or kind == "macro" and (sub == "spell" and id or GetMacroSpell and GetMacroSpell(id)) or nil
    local info = spell and C_Spell.GetSpellInfo(spell)
    return info ~= nil and (ns.readable(info.castTime) or 0) > 0 or spell ~= nil and ns.readable((select(8, UnitChannelInfo("player")))) == spell
end

-- It can also call a spell active that can't be used at all, as the sacrifice of a demon that is gone. Low mana is no reason:
-- what runs keeps running.
local function isGrey(button)
    if not button.action then
        return false
    end
    local usable, poor = C_ActionBar.IsUsableAction(button.action)
    return readable(usable) == false and readable(poor) == false
end

local checked = {} -- [button] = true while the game marks it: only those can lose that without a word
local function drawActive(button)
    local on = button:GetChecked()
    checked[button] = (issecretvalue(on) or on) and true or nil
    if not issecretvalue(on) and on and (isCast(button) or isGrey(button)) then
        on = false
    end
    ns.alphaFrom(marks[button].active, on, 1, 0)
end

local function newMark(button)
    local veil = button:CreateTexture(nil, "BORDER")
    veil:SetAllPoints(button.icon)
    veil:SetColorTexture(0, 0, 0, 0.5)
    local line = button:CreateLine(nil, "BORDER", nil, 1)
    line:SetColorTexture(unpack(ns.COLORS.text))
    line:SetStartPoint("TOPLEFT", button.icon)
    line:SetEndPoint("BOTTOMRIGHT", button.icon)
    veil:Hide()
    line:Hide()
    marks[button] = {veil = veil, line = line, rim = ns.rim(button, button.icon), active = newActive(button)}
end

-- The frame of an empty slot. The button itself is gone then, with its key and whether the game shows it or not.
function ns.drawSlot(button, show)
    local slot = slots[button]
    if not slot then
        if not show or not marks[button] then
            return
        end
        local frame = CreateFrame("Frame", nil, button.container or button:GetParent())
        frame:SetAllPoints(button)
        slot = {frame = frame, rim = ns.hollow(frame, button.icon)}
        slots[button] = slot
    end
    slot.frame:SetShown(show)
end

local function skin(button)
    local width = button:GetWidth()
    button.icon:RemoveMaskTexture(button.IconMask)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    newMark(button)
    drawArt(button)

    wash(button.HighlightTexture, button, 0.15)
    wash(button.NewActionTexture, button, 0.2)
    wash(button.SpellHighlightTexture, button, 0.4)
    button.Border:SetTexture(nil)
    button.Flash:SetTexture(nil)
    button.CheckedTexture:SetAlpha(0)
    hooksecurefunc(button, "SetChecked", drawActive)
    drawActive(button)
    fit(button)

    for _, cooldown in ipairs({button.cooldown, button.lossOfControlCooldown, button.chargeCooldown}) do
        cooldown:ClearAllPoints()
        cooldown:SetAllPoints(button.icon)
        cooldown:SetSwipeColor(0, 0, 0, 0.6)
        if cooldown ~= button.chargeCooldown then -- that one never has any
            ns.swipe(cooldown)
        end
    end
    button.lossOfControlCooldown:SetDrawEdge(false)
    local number = button.cooldown:GetCountdownFontString()
    number:SetFont(ns.FONT, math.max(width * 0.45, 8), "OUTLINE")
    number:SetTextColor(1, 1, 1)
    local start = ns.countLast(button.cooldown, true) -- "2m" and never "1:33", which is as wide as the button and runs into the charges
    hooksecurefunc(button.cooldown, "SetCooldown", function(_, from, seconds, rate)
        if not (issecretvalue(from) or issecretvalue(seconds) or issecretvalue(rate)) then
            if seconds > 2 then -- the global cooldown has no number
                start("SetCooldown", from, seconds, rate)
            else
                start("Clear")
            end
        elseif button.action then
            start("SetCooldownFromDurationObject", C_ActionBar.GetActionCooldownDuration(button.action, true))
        end
    end)
    for _, name in ipairs(DOUBLES) do
        button[name]:SetAlpha(0)
    end

    button.Count:SetFont(ns.FONT, math.max(width * 0.3, 8), "OUTLINE")
    button.Count:ClearAllPoints()
    button.Count:SetPoint("BOTTOMRIGHT", -3, 5)
    button.HotKey:SetFont(ns.FONT, math.max(width * 0.32, 11), "OUTLINE")
    if button.Name then
        button.Name:SetFont(ns.FONT, math.max(width * 0.28, 10), "OUTLINE")
    end
    placeKey(button)
    drawKey(button)
    drawUsable(button)

    hooksecurefunc(button, "UpdateButtonArt", function()
        drawArt(button)
        fit(button)
    end)
    if button.action then
        hooksecurefunc(button, "UpdateHotkeys", placeKey)
        hooksecurefunc(button, "Update", readRange)
        hooksecurefunc(button, "UpdateCount", drawCharges)
        readRange(button)
    end
end

-- The page of the first bar while it isn't the first, with an arrow to the next one and to the one before. Our layout leaves them
-- out, and then a key that turns the page by accident (Shift with a number or the wheel) looks as if every spell were gone. Number
-- and buttons are the game's own, so they work in fights. Only look and place are ours. All in units of UIParent.
local PAGE, SLIM, PAGE_GAP = 22, 8, 5 -- slim: as wide as the gap between two of our bars
local SIZES = {[PAGE] = {16, 18}, [SLIM] = {11, 12}} -- of number and arrow
local PASS = {"DurabilityFrame"} -- and every other bar: it may stand behind these, but not behind what follows
local STOP = {"ChatFrame1", "MicroMenuContainer", "BagsBar", "DamageMeter"}
local page, pagePlace
local arrows = {} -- [button] = its parts
local function drawPage()
    local turned = C_ActionBar.GetActionBarPage() > 1
    local seen = turned or ns.isShowing()
    page:SetShown(ns.db.barPage and pagePlace ~= nil)
    -- Never hidden for the first page: what the game's buttons do then would run as ours, and jumping with a gamepad fails in a fight.
    page:SetAlpha(seen and 1 or 0)
    page.UpButton:EnableMouse(seen)
    page.DownButton:EnableMouse(seen)
    page.Text:SetTextColor(unpack(ns.COLORS[turned and "gold" or "text"]))
end

-- What stands there already: its left and right end.
local function inTheWay(names, x, wide, low, high)
    for _, name in ipairs(names) do
        local frame = _G[name]
        if frame and frame:IsVisible() then
            local left, bottom, w, h = ns.rectOf(frame)
            if left and left < x + wide - 0.5 and left + w > x + 0.5 and bottom < low + high - 0.5 and bottom + h > low + 0.5 then
                return left, left + w
            end
        end
    end
end

-- Left of the first button. With another bar there: slim in the gap between the two, else behind that bar, else at the right end.
local function findPlace(from, to, low, high)
    local function free(x, wide)
        return not inTheWay(PASS, x, wide, low, high) and not inTheWay(STOP, x, wide, low, high)
    end
    if inTheWay(PASS, from - PAGE_GAP - PAGE, PAGE + PAGE_GAP, low, high) and free(from - SLIM, SLIM) then
        return from - SLIM, SLIM
    end
    for _, x in ipairs({from - PAGE_GAP - PAGE, to + PAGE_GAP}) do
        local toLeft = x < from
        local left, right = inTheWay(PASS, x, PAGE, low, high)
        while left do
            x = toLeft and left - PAGE_GAP - PAGE or right + PAGE_GAP
            left, right = inTheWay(PASS, x, PAGE, low, high)
        end
        if x >= 0 and x + PAGE <= UIParent:GetWidth() and free(x, PAGE) then
            return x, PAGE
        end
    end
end

local ARMOR = 8
-- The figure for broken armor hangs on the first bar in our layout. With another bar on that side it stands left of that one.
local function armorPlace()
    local info = DurabilityFrame and DurabilityFrame.systemInfo
    if not info or info.anchorInfo.relativeTo ~= "MainActionBar" or EditModeManagerFrame and EditModeManagerFrame:IsShown() then
        return
    end
    local from, low = ns.rectOf(MainActionBar)
    local _, _, wide, high = ns.rectOf(DurabilityFrame)
    if not from or not wide then
        return
    end
    local bars = {}
    for i = 2, #PASS do
        bars[#bars + 1] = PASS[i]
    end
    local x = from - ARMOR - wide
    local left = inTheWay(bars, x, wide, low, low + high)
    while left do
        x = left - ARMOR - wide
        left = inTheWay(bars, x, wide, low, low + high)
    end
    return x < from - ARMOR - wide - 0.5 and x >= 0 and not inTheWay(STOP, x, wide, low, low + high) and x or nil, low
end
local seated = false
local function seatArmor()
    local x, low = armorPlace()
    if not x and not seated then
        return
    end
    local frame, scale = DurabilityFrame, DurabilityFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ;(frame.ClearAllPointsBase or frame.ClearAllPoints)(frame)
    local put = frame.SetPointBase or frame.SetPoint
    if x then
        put(frame, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale, low / scale)
    else
        local at = frame.systemInfo.anchorInfo
        put(frame, at.point, _G[at.relativeTo], at.relativePoint, at.offsetX / scale, at.offsetY / scale)
    end
    seated = x ~= nil
end

local function placePage()
    local left, low, _, high = ns.rectOf(ActionButton1)
    local from, _, across = ns.rectOf(MainActionBar)
    if not left or not from then
        return
    end
    local x, wide = findPlace(math.min(from, left), from + across, low, high)
    local one = UIParent:GetEffectiveScale() / page:GetEffectiveScale()
    local place = x and ("%.1f %d %.1f %.3f"):format(x - left, wide, high, one)
    if place == pagePlace then
        return
    end
    pagePlace = place
    drawPage()
    if not place then
        return
    end
    local number, size = unpack(SIZES[wide])
    page:ClearAllPoints()
    page:SetPoint("CENTER", ActionButton1, "LEFT", (x + wide / 2 - left) * one, 0)
    page:SetSize(wide * one, high * one)
    page.Text:ClearAllPoints()
    page.Text:SetPoint("CENTER")
    page.Text:SetSize(wide * one, (number + 4) * one)
    page.Text:SetFont(ns.FONT, number * one, "OUTLINE")
    for side, button in pairs({[1] = page.UpButton, [-1] = page.DownButton}) do
        button:SetSize(wide * one, (high - number) / 2 * one)
        button:ClearAllPoints()
        button:SetPoint("CENTER", 0, side * (high + number) / 4 * one)
        for _, part in ipairs(arrows[button]) do
            part:SetSize(size * one, size * one)
            part:SetPoint("CENTER", part.across * one, part.over * one)
        end
    end
end

local function skinArrow(button, up)
    for _, texture in ipairs({button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture(), button:GetHighlightTexture()}) do
        texture:SetAlpha(0)
    end
    local arrow = CreateFrame("Frame", nil, button)
    arrow:SetPoint("CENTER")
    arrow:SetSize(1, 1)
    arrows[button] = {}
    for side = 0, 8 do -- the dark edge around it, then the arrow itself
        local part = ns.sign(arrow, "play", 18, side < 8 and "dark" or "text")
        part:SetDrawLayer(side < 8 and "BACKGROUND" or "ARTWORK")
        part.across = side < 8 and 1.1 * math.cos(side * math.pi / 4) or 0
        part.over = side < 8 and 1.1 * math.sin(side * math.pi / 4) or 0
        ns.setArrow(part, not up, false, up)
        arrows[button][side + 1] = part
    end
    ns.grows(button, function(size) arrow:SetScale(size) end)
    button:HookScript("OnEnter", function()
        if KeybindFrames_InQuickKeybindMode() then
            return
        end
        local function line(what, command, bright)
            local key = GetBindingKey(command)
            local shade = bright and ns.COLORS.text or ns.COLORS.soft
            GameTooltip:AddDoubleLine(what, key and GetBindingText(key) or "", shade[1], shade[2], shade[3], shade[1], shade[2], shade[3])
        end
        GameTooltip:SetOwner(button, "ANCHOR_TOP", 0, 4)
        line(up and "Next page" or "Previous page", button.commandName, true)
        if C_ActionBar.GetActionBarPage() > 1 then
            line("Back to page 1", "ACTIONPAGE1")
        end
        GameTooltip:Show()
    end)
end

-- nil while there is nothing to see of it.
function ns.seenPage()
    return page and page:IsVisible() and page:GetAlpha() > 0 and page or nil
end

local function startPage()
    for _, bar in ipairs(ns.FADING) do
        PASS[#PASS + 1] = bar[1] ~= "MainActionBar" and bar[1] or nil
    end
    page = MainActionBar.ActionBarPageNumber
    skinArrow(page.UpButton, true)
    skinArrow(page.DownButton, false)
    placePage()
    drawPage()
    ns.every(0.5, function()
        seatArmor()
        ns.turnBars()
        placePage()
        drawPage()
    end)
    hooksecurefunc(MainActionBar, "UpdateSystemSettingHideBarScrolling", drawPage) -- the layout hides it again
    local events = CreateFrame("Frame")
    events:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
    events:SetScript("OnEvent", drawPage)
end

local function start()
    for name, count in pairs(COUNTS) do
        for i = 1, count do
            local button = _G[name .. i]
            if button then
                bars[button] = BAR_OF[name] or name:gsub("Button$", "")
                skin(button)
            end
        end
    end
    hooksecurefunc("ActionButton_UpdateRangeIndicator", drawRange)
    -- The gryphons are parts of their own in WoW Forever, and a layout made before can still have them.
    if ns.forever and MainActionBar and MainActionBar.EndCaps then
        MainActionBar.EndCaps:SetAlpha(0)
    end
    if MainActionBar then
        startPage()
    end
    local life = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD"}) do
        life:RegisterEvent(event)
    end
    life:SetScript("OnEvent", readDead)
    readDead()
    ns.updateBars()
    -- What ends is often cleared by the game itself, without a call that could be hooked.
    local runs = 0
    ns.every(0.15, function()
        runs = runs + 1
        for button in pairs(runs % 7 == 0 and marks or checked) do -- now and then all, should one begin unheard
            drawActive(button)
        end
    end)

    -- The size of a bar is set after login, and again with every other layout.
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function()
        C_Timer.After(0, function()
            for button in pairs(marks) do
                fit(button)
            end
        end)
    end)
end

function ns.updateActionBars()
    for button in pairs(marks) do
        fit(button)
        drawKey(button)
    end
    if page then
        drawPage()
    end
end

-- Buttons as they look on the bar, for the pictures in the settings. each(icon, i) adds what it is about.
local SAMPLES = {853, 118, 1022, 133, 139}
function ns.sampleButtons(frame, count, each)
    for i = 1, count do
        local icon = ns.flatIcon(frame, 40)
        icon:SetPoint("CENTER", (i - (count + 1) / 2) * 43, 0)
        icon.art:SetTexture(C_Spell.GetSpellTexture(SAMPLES[i]))
        icon.over = CreateFrame("Frame", nil, icon)
        icon.over:SetAllPoints()
        icon.over:SetFrameLevel(icon:GetFrameLevel() + 5)
        each(icon.over, i)
    end
end
local function sampleKey(icon, i)
    local key = ns.text(icon, 13, "text", "OUTLINE")
    key:SetPoint("TOPRIGHT", -3, -3)
    key:SetText(({"1", "2", "E"})[i])
end
local function sampleMouse(frame)
    local mouse = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    mouse:SetTexture("Interface\\CURSOR\\Point")
    mouse:SetSize(24, 24)
    return mouse
end

local function page(on)
    ns.kit.elsewhere(on, "Order of the bars", "Rows, or blocks for a mouse with twelve buttons.", "blocks")
    -- The same switches as those of each bar on the page beside this one.
    local row = ns.kit.row(on, SlideUIProfiles.edge and "Hide the bars at the right edge" or "Hide the fourth and fifth bar", "They show when the mouse is on them.")
    ns.kit.owns(on, "fadeMultiBarRight")
    ns.kit.owns(on, "fadeMultiBarLeft")
    ns.kit.switch(row, function() return ns.saved.fadeMultiBarRight == 0 and ns.saved.fadeMultiBarLeft == 0 end, function(value)
        ns.saved.fadeMultiBarRight, ns.saved.fadeMultiBarLeft = value and 0 or 1, value and 0 or 1
    end)
    ns.kit.toggle(on, "barPage", "Page of the first bar", "The number with two arrows, on every page but the first. Some keys turn the page.")
    if ns.isOn("everyday") then
        ns.kit.toggle(on, "everydayCorners", "Hide bag bar", ns.isOn("experience") and "It shows when the mouse is on it. The menu beside it only turns faint."
            or "It shows when the mouse is on it, and the game's experience bar too. The menu only turns faint.")
        ns.kit.toggle(on, "everydayMenu", "Slide UI look for the rest", "Menu, bags, quest list and special buttons. Off needs a reload.")
    end
    ns.kit.pictures(on, "barKeys", "Keybinds on the buttons", nil, {
        {"always", "Always", function(frame) ns.sampleButtons(frame, 3, sampleKey) end},
        {"hover", "Under the mouse", function(frame)
            ns.sampleButtons(frame, 3, function(icon, i)
                sampleKey(icon, i)
                if i == 2 then
                    sampleMouse(icon):SetPoint("TOPLEFT", icon, "CENTER", -4, 4)
                end
            end)
        end},
        {"never", "Never", function(frame) ns.sampleButtons(frame, 3, function() end) end}})
    ns.kit.pictures(on, "hideMacroNames", "Names of macros", "Names that are just a number always stay.", {
        {true, "Hidden", function(frame) ns.sampleButtons(frame, 1, function() end) end},
        {false, "Shown", function(frame)
            ns.sampleButtons(frame, 1, function(icon)
                local name = ns.text(icon, 11, "text", "OUTLINE")
                name:SetPoint("BOTTOM", 0, 2)
                name:SetText("Stun")
            end)
        end}})
    ns.kit.pictures(on, "barCharges", "Charges of a spell", "Here two of three are ready.", {
        {"dashes", "Dashes", function(frame)
            ns.sampleButtons(frame, 1, function(icon)
                for i = 1, 3 do
                    local dash = ns.block(icon, i < 3 and "text" or "dark")
                    dash:SetSize(11, 5)
                    dash:SetPoint("BOTTOMLEFT", 2 + (i - 1) * 12.5, 2)
                end
            end)
        end},
        {"number", "Number", function(frame)
            ns.sampleButtons(frame, 1, function(icon)
                local number = ns.text(icon, 16, "text", "OUTLINE")
                number:SetPoint("BOTTOMRIGHT", -3, 2)
                number:SetText("2")
            end)
        end}})
    row = ns.kit.toggle(on, "buttonGlow", "Glow on the spell to press now", "What an alert or a proc suggests.")
    local sample = CreateFrame("Frame", nil, row)
    sample:SetSize(40, 40)
    sample:SetScale(0.8)
    sample:SetPoint("RIGHT", -75, 0)
    ns.sampleButtons(sample, 1, ns.runningGlow)
end

ns.module({key = "actionbars", name = "Action bars", text = "The look of your action buttons and what is shown on them.", default = false, start = start, page = page})
