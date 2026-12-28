-- Flat buffs at the minimap, faster loot and the questions the game asks although the answer is always yes.
local _, ns = ...
local readable = ns.readable

-- Several parts may ask for it. The game's list can't be hidden in a fight, but it can be faded.
local reasons, gone = {}, false
function ns.hideQuests(reason, on)
    reasons[reason] = on or nil
    local hide = next(reasons) ~= nil
    if not hide and not gone then
        return
    end
    ObjectiveTrackerFrame:SetAlpha(hide and 0 or 1)
    if not InCombatLockdown() then
        if hide then
            ObjectiveTrackerFrame:Hide()
        elseif gone then
            ObjectiveTrackerFrame:Show()
        end
        gone = hide
    end
end

-- The game lets everything blink that has less than half a minute left. In a fight that is nearly all of it, so only what lasts
-- long may, such as food or a flask. Its own numbers stay untouched: a changed one would run its code as this addon.
local LONG = 60
local function calmBlink(button)
    local busy = false
    hooksecurefunc(button, "SetAlpha", function()
        local lasts = button.buttonInfo and ns.readable(button.buttonInfo.duration)
        if not busy and not (lasts and lasts > LONG) then
            busy = true
            button:SetAlpha(1)
            busy = false
        end
    end)
end

local function flatBuffs(frame)
    for _, button in ipairs(frame.auraFrames) do
        if button.Icon and not button.isAuraAnchor and not button.flat then -- anchors have a frame of that name, not a picture
            button.flat = true
            calmBlink(button)
            button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local rim = ns.rim(button, button.Icon)
            if frame == DebuffFrame then -- a thin red line in place of the game's thick frame
                rim[1]:SetColorTexture(unpack(ns.COLORS.hostile))
                button.DebuffBorder:SetAlpha(0)
            end
            button.Duration:SetFont(ns.FONT, 11, "OUTLINE")
            -- The game rounds seconds down, so the last one is called 0 while the buff still works.
            hooksecurefunc(button, "UpdateDuration", function(_, left)
                left = ns.readable(left)
                if left and left > 0 and left < 90 then
                    button.Duration:SetFormattedText(SECOND_ONELETTER_ABBR, math.ceil(left))
                end
            end)
        end
    end
end

-- Buffs stand left of the minimap with the same upper edge, without it as far from the edges as the FPS. Debuffs below, equally
-- large. Without a buff they are in its place, level with the map: alone further down they look lost.
local GAP, MAP_GAP, DEBUFF_GAP = 20, 13, 16
local function put(frame, x, y)
    local point, _, _, oldX, oldY = frame:GetPoint(1)
    if point ~= "TOPRIGHT" or math.abs(oldX - x) > 0.5 or math.abs(oldY - y) > 0.5 then
        (frame.ClearAllPointsBase or frame.ClearAllPoints)(frame) -- not edit mode's versions, which remember who called
        ;(frame.SetPointBase or frame.SetPoint)(frame, "TOPRIGHT", UIParent, "TOPRIGHT", x, y)
    end
end

local function placeBuffs()
    local editing = EditModeManagerFrame and EditModeManagerFrame:IsShown()
    if editing and IsMouseButtonDown("LeftButton") or InCombatLockdown() and BuffFrame:IsProtected() then
        return
    end
    local right, down, wide, top = GAP, GAP, UIParent:GetWidth(), UIParent:GetHeight()
    local left, low, _, high = nil, nil, nil, nil
    if Minimap:IsVisible() then
        left, low, _, high = ns.rectOf(Minimap)
    end
    if left and left > wide * 0.75 and low > top / 2 then
        right, down = wide - left + MAP_GAP, top - low - high
    end
    -- The arrow that folds them takes room at the edge.
    local arrow = BuffFrame.CollapseAndExpandButton
    arrow:SetAlpha(0)
    arrow:EnableMouse(false)
    put(BuffFrame, arrow:GetWidth() - right, -down)
    local buffs, debuffs = BuffFrame.AuraContainer:GetScale(), DebuffFrame.AuraContainer:GetScale()
    local lowest = nil
    for _, button in ipairs(BuffFrame.auraFrames) do
        if button.Icon and not button.isAuraAnchor and button:IsShown() then
            local _, bottom = ns.rectOf(button)
            lowest = math.min(lowest or bottom or top, bottom or top)
        end
    end
    local scale = buffs / debuffs
    if math.abs(DebuffFrame:GetScale() - scale) > 0.001 then
        DebuffFrame:SetScale(scale)
    end
    put(DebuffFrame, -right / scale, (lowest and lowest - top - DEBUFF_GAP or -down) / scale)
end

-- The text of the chat ends where the action bars do. Below it is only the line to type in.
local function placeChat()
    if IsMouseButtonDown("LeftButton") then
        return
    end
    for _, window in ipairs(ChattynatorHyperlinkHandler and {ChattynatorHyperlinkHandler:GetChildren()} or {}) do
        local lines = window.ScrollingMessagesWrapper
        local _, bottom = nil, nil
        if lines and window:IsVisible() and window:GetNumPoints() == 1 then
            _, bottom = ns.rectOf(lines)
        end
        local up = bottom and ns.barsBottom() - bottom or 0
        if math.abs(up) > 0.5 and math.abs(up) < 80 then
            local point, to, on, x, y = window:GetPoint(1)
            window:SetPoint(point, to, on, x, y + up)
        end
    end
end

local function sayYes(which)
    C_Timer.After(0, function() -- the game may ask only after this event
        local _, dialog = StaticPopup_Visible(which)
        if dialog then
            dialog:GetButton1():Click()
        end
    end)
end

local function isFriend(guid)
    guid = readable(guid)
    return guid and (C_FriendList.IsFriend(guid) or IsGuildMember(guid) or C_BattleNet.GetAccountInfoByGUID(guid) ~= nil)
end

local ANSWERS = {
    LOOT_BIND_CONFIRM = function() sayYes("LOOT_BIND") end,
    CONFIRM_LOOT_ROLL = function() sayYes("CONFIRM_LOOT_ROLL") end,
    PARTY_INVITE_REQUEST = function(_, _, _, _, _, _, _, guid)
        if isFriend(guid) then
            sayYes("PARTY_INVITE")
        end
    end,
    RESURRECT_REQUEST = function(name)
        if not readable(UnitAffectingCombat(name)) then
            for _, which in ipairs({"RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER"}) do
                sayYes(which)
            end
        end
    end,
    CONFIRM_SUMMON = function()
        if not InCombatLockdown() then
            sayYes("CONFIRM_SUMMON")
        end
    end,
}

local function answer()
    local events = CreateFrame("Frame")
    for event in pairs(ANSWERS) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, ...)
        if ns.db.everydayYes then
            ANSWERS[event](...)
        end
    end)
    if LFDRoleCheckPopup then -- not in WoW Forever
        LFDRoleCheckPopup:HookScript("OnShow", function()
            if ns.db.everydayYes then
                LFDRoleCheckPopupAcceptButton:Click()
            end
        end)
    end
end

-- At a merchant: junk goes, and what is broken gets repaired with your own money.
-- What belongs to a gear set stays, and so does what lies in a bag the game itself sells nothing from. kept: there is some.
local function junk()
    local list, worth, kept, sets = {}, 0, false, ns.gearSets()
    for bag = 0, NUM_BAG_SLOTS do
        local spared = ns.sparesJunk(bag)
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local grey = info and info.quality == Enum.ItemQuality.Poor and not info.hasNoValue and not info.isLocked
            if grey and (spared or sets[bag] and sets[bag][slot]) then
                kept = true
            elseif grey then
                list[#list + 1] = {bag, slot}
                worth = worth + (select(11, C_Item.GetItemInfo(info.itemID)) or 0) * info.stackCount
            end
        end
    end
    return list, worth, kept
end

local function sell()
    local list, worth, kept = junk()
    if #list == 0 then
        return
    end
    if C_MerchantFrame.IsSellAllJunkEnabled() and not kept then
        C_MerchantFrame.SellAllJunkItems()
    else
        for _, place in ipairs(list) do
            C_Container.UseContainerItem(place[1], place[2])
        end
    end
    ns.tell("Junk sold", "+ " .. GetMoneyString(worth))
end

local function repair()
    local cost, needed = GetRepairAllCost()
    if CanMerchantRepair() and needed and cost > 0 and cost <= GetMoney() then
        RepairAllItems()
        ns.tell("Repaired", "- " .. GetMoneyString(cost))
    end
end

local function trade()
    local events = CreateFrame("Frame")
    events:RegisterEvent("MERCHANT_SHOW")
    events:SetScript("OnEvent", function()
        if ns.db.everydaySell then
            sell()
        end
        if ns.db.everydayRepair then
            repair()
        end
    end)
end

-- Red texts at the top say what you see anyway. These few stay.
local ERRORS = {}
for _, name in ipairs({"ERR_INV_FULL", "ERR_QUEST_LOG_FULL", "ERR_PET_SPELL_DEAD", "ERR_NOT_ENOUGH_MONEY"}) do
    if _G[name] then
        ERRORS[_G[name]] = true
    end
end

local AGAIN = 3 -- seconds before the same text comes again, however often you press
local group = {}
local function calmErrors()
    local said = {}
    function group.errors()
        UIErrorsFrame[ns.db.everydayErrors and "UnregisterEvent" or "RegisterEvent"](UIErrorsFrame, "UI_ERROR_MESSAGE")
    end
    local events = CreateFrame("Frame")
    events:RegisterEvent("UI_ERROR_MESSAGE")
    events:SetScript("OnEvent", function(_, _, _, message)
        message = readable(message)
        local shown = message == ERR_PET_SPELL_DEAD and ns.isOn("pet") -- as an icon
        if ns.db.everydayErrors and message and ERRORS[message] and not shown and GetTime() - (said[message] or 0) > AGAIN then
            said[message] = GetTime()
            UIErrorsFrame:AddMessage(message, 1, 0.3, 0.3)
        end
    end)
end

-- Whether this bar of the game shows experience or reputation, which have lines of their own, see Experience.lua.
function ns.ownExperience(container)
    local shown = ns.forever and ns.isOn("experience") and container.shownBarIndex
    return shown and (shown == StatusTrackingBarInfo.BarsEnum.Experience or shown == StatusTrackingBarInfo.BarsEnum.Reputation) or false
end

-- The game's bag bar lies in front of our frames and takes the mouse from them, unseen too. As long as one of them stands on it,
-- it neither shows nor hears a click; the key for the bags still works.
local BAG_BUTTONS = {"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
    "CharacterReagentBag0Slot", "BagBarExpandToggle"}
local onBags, covered, fading, single = {}, false, false, false
local function bagBar() -- with our bags only the one button is left of it
    return single and MainMenuBarBackpackButton or BagsBar
end
local function clearBags()
    local over = false
    local left, low, wide, high = ns.rectOf(bagBar())
    for _, one in ipairs(left and onBags or {}) do
        if one.shown() then
            local x, y, width, height = ns.rectOf(one.anchor)
            over = over or x ~= nil and x < left + wide and left < x + width and y < low + high and low < y + height
        end
    end
    if over == covered then
        return
    end
    covered = over
    for _, name in ipairs(BAG_BUTTONS) do
        if _G[name] then
            _G[name]:EnableMouse(not over)
        end
    end
    if not fading then
        BagsBar:SetAlpha(over and 0 or 1)
    end
end

function ns.overBags(anchor, shown)
    if BagsBar and #onBags == 0 then
        C_Timer.NewTicker(0.25, clearBags)
    end
    onBags[#onBags + 1] = {anchor = anchor, shown = shown}
end

-- The game's menu and its bags in our signs: white with a dark rim, larger under the mouse, a blue line below what is open. The
-- buttons stay the game's, only their art goes. The game draws it anew now and then, that lands in the attic too.
local MENU_SIGNS = {Character = "person", Profession = "professions", PlayerSpells = "talents", Talent = "talents", Spellbook = "book", Scribe = "scroll", Achievement = "won",
    Legacy = "scroll", QuestLog = "quest", Housing = "teleports", Guild = "all_group", LFD = "eye", Collections = "pet", EJ = "all_world", Help = "help", Store = "vendor", MainMenu = "game"}
local SIGN, BAG_SIGN = 22, 30
local attic = CreateFrame("Frame")
attic:Hide()
local function strip(button)
    for _, region in ipairs({button:GetRegions()}) do
        if region ~= button.QuickKeybindHighlightTexture then
            region:SetParent(attic)
        end
    end
end

local function newArt(button, key, size)
    strip(button)
    local art = CreateFrame("Frame", nil, button)
    art:SetSize(size, size)
    art:SetPoint("CENTER")
    ns.boldSign(art, key, size):SetPoint("CENTER")
    ns.grows(button, function(scale) art:SetScale(scale) end)
    return art
end

local function dressMenu()
    local news = {}
    for name, key in pairs(MENU_SIGNS) do
        local button = _G[name .. "MicroButton"]
        if button then
            local art = newArt(button, key, SIGN)
            hooksecurefunc(button, "SetNormalAtlas", strip)
            hooksecurefunc(button, "SetHighlightAtlas", strip)
            local line = ns.block(art, "blue")
            line:SetSize(SIGN - 6, 2)
            line:SetPoint("TOP", art, "BOTTOM", 0, -1)
            line:SetShown(button:GetButtonState() == "PUSHED")
            hooksecurefunc(button, "SetPushed", function() line:Show() end)
            hooksecurefunc(button, "SetNormal", function() line:Hide() end)
            -- Something new in there, or talents left to spend.
            strip(button.NotificationOverlay)
            local dot = CreateFrame("Frame", nil, art)
            dot:SetSize(9, 9)
            dot:SetPoint("TOPRIGHT", 3, 2)
            for i, color in ipairs({"dark", "gold"}) do
                local round = dot:CreateTexture(nil, "OVERLAY", nil, i)
                round:SetTexture(ns.ROUND)
                round:SetVertexColor(unpack(ns.COLORS[color]))
                round:SetPoint("CENTER")
                round:SetSize(13 - 2 * i, 13 - 2 * i)
            end
            news[button] = function() dot:SetShown(button:HasNotification() or button:IsPulsing()) end
            news[button]()
            hooksecurefunc(button, "SetHasNotification", news[button])
        end
    end
    local function tell(button)
        if news[button] then
            news[button]()
        end
    end
    hooksecurefunc("MicroButtonPulse", tell)
    hooksecurefunc("MicroButtonPulseStop", tell)
end

local function dressBags()
    local pack = MainMenuBarBackpackButton
    local art = newArt(pack, "bags", BAG_SIGN)
    local free = ns.text(art, 14, "text", "OUTLINE")
    free:SetPoint("BOTTOMRIGHT", 5, -4)
    single = ns.isOn("bags") -- there the bags themselves are in the window
    for i = 2, #BAG_BUTTONS do
        local slot = _G[BAG_BUTTONS[i]]
        if slot and single then
            slot:SetParent(attic)
        elseif slot == BagBarExpandToggle and slot then
            strip(slot)
            local arrow = ns.sign(CreateFrame("Frame", nil, slot), "play", 14)
            arrow:GetParent():SetAllPoints()
            arrow:SetPoint("CENTER")
            local function turn()
                ns.setArrow(arrow, not BagsBar:IsHorizontal(), slot:GetRotation() == 0)
            end
            turn()
            hooksecurefunc(slot, "UpdateOrientation", turn)
        elseif slot then
            local skin = CreateFrame("Frame", nil, slot)
            skin:SetPoint("TOPLEFT", 3, -3)
            skin:SetPoint("BOTTOMRIGHT", -3, 3)
            slot.icon:SetParent(skin)
            for mask = slot.icon:GetNumMaskTextures(), 1, -1 do
                slot.icon:RemoveMaskTexture(slot.icon:GetMaskTexture(mask))
            end
            slot.icon:ClearAllPoints()
            slot.icon:SetAllPoints(skin)
            slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            ns.rim(skin, slot.icon)
            strip(slot)
        end
    end
    local function count()
        local many = 0
        for bag = 0, NUM_BAG_SLOTS do
            local slots, kind = C_Container.GetContainerNumFreeSlots(bag)
            many = many + (kind == 0 and slots or 0) -- not those for arrows or herbs only
        end
        free:SetText(many)
    end
    count()
    art:RegisterEvent("BAG_UPDATE_DELAYED")
    art:RegisterEvent("PLAYER_ENTERING_WORLD")
    art:SetScript("OnEvent", count)
end

-- If you want that, the bag bar and experience only show with the mouse on them. The menu stays faint: nobody finds what isn't there.
local LINGER, MENU = 0.1, 0.4
local function fadeCorners()
    local corners = {}
    fading = true
    for _, name in ipairs({"MicroMenuContainer", "BagsBar", "MainStatusTrackingBarContainer", ns.forever and "SecondaryStatusTrackingBarContainer" or nil}) do
        if _G[name] then
            local low = name == "MicroMenuContainer" and MENU or 0
            corners[#corners + 1] = {frame = _G[name], alpha = low, low = low, left = 0}
            _G[name]:SetAlpha(low)
        end
    end
    for _, bar in pairs({MicroMenu or false, BagsBar or false}) do -- only WoW Forever puts a frame around them
        for _, name in ipairs({"BorderArt", "BackgroundArt"}) do
            if bar and type(bar[name]) == "table" then
                bar[name]:SetAlpha(0)
            end
        end
    end
    local since, moving = 0, false
    CreateFrame("Frame"):SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if not moving and since < 0.1 then
            return
        end
        elapsed, since, moving = moving and since or math.min(since, 0.02), 0, false
        local editing = EditModeManagerFrame and EditModeManagerFrame:IsShown()
        for _, corner in ipairs(corners) do
            local shows = editing or not (covered and corner.frame == BagsBar) and (not ns.db.everydayCorners or (corner.frame == BagsBar and bagBar() or corner.frame):IsMouseOver())
            corner.left = shows and not ns.ownExperience(corner.frame) and LINGER or corner.left - elapsed
            moving = moving or corner.left > 0 or corner.alpha > corner.low
            local step = (corner.left > 0 and 1 or -1) * elapsed / ns.FADE
            corner.alpha = Clamp(corner.alpha + step, corner.low, 1)
            if corner.frame:GetAlpha() ~= corner.alpha then
                corner.frame:SetAlpha(corner.alpha)
            end
        end
    end)
end

-- Faster loot needs the game's own auto loot. Once, so whoever switches that off in the game's options keeps it off.
local function autoLoot()
    if not ns.db.everydayLoot then
        ns.restoreCVars("everyday", "autoLootDefault")
        ns.saved.autoLoot = nil
    elseif not ns.saved.autoLoot then
        ns.saved.autoLoot = true
        if not GetCVarBool("autoLootDefault") then
            ns.setCVar("everyday", "autoLootDefault", "1")
        end
    end
end

-- Need or greed and "You receive" come where the action bars of the game would end, which is on top of ours. They grow upwards
-- beside the bars, small enough that four of them stay below the target.
local POPUP = 0.7
local function placeRolls()
    local anchor = ns.anchor("rolls", "Loot", 0, 0, 280, 300)
    function anchor.home()
        return "BOTTOM", UIParent, "BOTTOM", 392, ns.barsBottom()
    end
    local fit, busy = anchor.fit, false
    function anchor.fit(...)
        fit(...)
        for i = 1, NUM_GROUP_LOOT_FRAMES or 4 do
            local roll = _G["GroupLootFrame" .. i]
            if roll then
                roll:SetScale(ns.db.rollsScale)
            end
        end
    end
    anchor.fit()
    anchor.place()
    for _, frame in ipairs({GroupLootContainer or false, AlertFrame or false}) do
        if frame then
            local function put()
                if not busy then
                    busy = true
                    anchor.place() -- the bars may have moved
                    frame:ClearAllPoints()
                    frame:SetPoint("BOTTOM", anchor, "BOTTOM")
                    busy = false
                end
            end
            hooksecurefunc(frame, "SetPoint", put) -- the game lines it up again with everything else down there
            put()
        end
    end
    if AlertFrame then
        hooksecurefunc(AlertFrame, "AddAlertFrame", function(_, popup) popup:SetScale(POPUP * ns.db.rollsScale) end)
    end
end

-- The game asks for the word before something good is gone for ever. The button stays yours to press.
local function wordThere()
    for _, which in ipairs({"DELETE_GOOD_ITEM", "DELETE_GOOD_QUEST_ITEM"}) do
        local _, dialog = StaticPopup_Visible(which)
        if dialog then
            dialog:GetEditBox():SetText(DELETE_ITEM_CONFIRM_STRING)
            dialog:GetEditBox():ClearFocus() -- or the next Enter would do it
        end
    end
end

-- Some can only be left after a moment, and a ride in a vehicle not at all.
local TRIES = 6
local function noFilm()
    C_Timer.NewTicker(0.5, function(ticker)
        if ns.watching() then
            ns.skipFilm()
        else
            ticker:Cancel()
        end
    end, TRIES)
end

local function watch()
    local events = CreateFrame("Frame")
    for _, event in ipairs({"DELETE_ITEM_CONFIRM", "CINEMATIC_START", "PLAY_MOVIE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "DELETE_ITEM_CONFIRM" then
            if ns.db.everydayDelete then
                C_Timer.After(0, wordThere)
            end
        elseif ns.db.everydayFilms and not IsShiftKeyDown() then
            noFilm()
        end
    end)
end

-- The glow over everything, the grey of death and the haze of some spells.
local function calmScreen()
    for _, cvar in ipairs({"ffxGlow", "ffxDeath", "ffxNether"}) do
        if ns.db.everydayCalm then
            ns.setCVar("everyday", cvar, "0")
        else
            ns.restoreCVars("everyday", cvar)
        end
    end
end

-- The glitter on a body with loot, which the game leaves out with most graphics settings. Changing those takes it away again.
local SPARKLE = "outlineModeShowLootEffectWhenDisabled"
local function sparkle()
    if not C_CVar.GetCVar(SPARKLE) then
        return
    elseif not ns.db.everydaySparkle then
        ns.restoreCVars("everyday", SPARKLE)
    elseif C_CVar.GetCVar(SPARKLE) ~= "1" then
        ns.setCVar("everyday", SPARKLE, "1")
    end
end

-- The quest list: a fine line in place of the golden banners, our arrow to fold it, flat bars.
local function dressBar(own)
    local bar = own and own.Bar
    if not bar or bar.edge then
        return
    end
    for _, key in ipairs({"BorderLeft", "BorderMid", "BorderRight", "BarFrame", "BarFrame2", "BarFrame3", "IconBG", "BarBG"}) do
        if bar[key] then
            bar[key]:SetTexture(nil)
        end
    end
    bar.edge = {}
    ns.surface(bar)
    ns.back(bar.edge, bar)
    bar.edge.rim:ClearAllPoints()
    bar.edge.rim:SetPoint("TOPLEFT", -2, 2)
    bar.edge.rim:SetPoint("BOTTOMRIGHT", 2, -2)
end

local lists = {}
local function dressList(list)
    local head = list and list.Header
    if not head or lists[head] then
        return
    end
    lists[head] = true
    head.Background:SetTexture(nil) -- the game brings its alpha back
    head.Text:SetTextColor(unpack(ns.COLORS.text))
    local line = ns.block(head, "soft", "BACKGROUND")
    line:SetPoint("BOTTOMLEFT", 6, 1)
    line:SetPoint("BOTTOMRIGHT", 0, 1)
    line:SetHeight(1)
    line:SetAlpha(0.5)
    local fold = head.MinimizeButton
    for _, art in ipairs({fold:GetNormalTexture(), fold:GetPushedTexture(), fold:GetHighlightTexture()}) do
        art:SetAlpha(0)
    end
    local arrow = ns.sign(CreateFrame("Frame", nil, fold), "play", 14)
    arrow:GetParent():SetAllPoints()
    arrow:SetPoint("CENTER")
    ns.grows(fold, function(scale) arrow:SetScale(scale) end)
    ns.setArrow(arrow, not list.isCollapsed)
    hooksecurefunc(head, "SetCollapsed", function(_, folded) ns.setArrow(arrow, not folded) end)
    if list.GetProgressBar then
        hooksecurefunc(list, "GetProgressBar", function(self, key) dressBar(self.usedProgressBars[key]) end)
        for _, bar in pairs(list.usedProgressBars or {}) do
            dressBar(bar)
        end
    end
end

local function dressQuests()
    dressList(ObjectiveTrackerFrame)
    for _, list in ipairs(ObjectiveTrackerFrame.modules or {}) do
        dressList(list)
    end
    if ObjectiveTrackerFrame.AddModule then
        hooksecurefunc(ObjectiveTrackerFrame, "AddModule", function(_, list) dressList(list) end)
    end
end

-- The large button some quests and bosses give you, that of a zone, and the way out of a vehicle.
local function dressSpecials()
    local function square(button, icon)
        if button.flat then
            return
        end
        button.flat = true
        for mask = icon:GetNumMaskTextures(), 1, -1 do
            icon:RemoveMaskTexture(icon:GetMaskTexture(mask))
        end
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", -3, 3)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.rim(button, icon)
        if button:GetNormalTexture() then
            button:GetNormalTexture():SetAlpha(0)
        end
        for _, text in ipairs({button.HotKey, button.Count}) do
            text:SetFont(ns.FONT, 13, "OUTLINE")
        end
    end
    local extra, zone, leave = ExtraActionButton1, ZoneAbilityFrame, MainMenuBarVehicleLeaveButton
    if extra then
        square(extra, extra.icon)
        extra.style:SetAlpha(0)
    end
    if zone then
        local function each()
            for button in zone.SpellButtonContainer:EnumerateActive() do
                square(button, button.Icon)
            end
        end
        zone.Style:SetAlpha(0)
        each()
        hooksecurefunc(zone, "UpdateDisplayedZoneAbilities", each)
    end
    if leave then
        newArt(leave, "undo", 26)
    end
end

-- Both large buttons at once would be side by side, on your cast bar and on your focus: that of the zone goes above the other.
local function stackSpecials()
    local both, extra, zone = ExtraAbilityContainer, ExtraActionBarFrame, ZoneAbilityFrame
    if not (both and extra and zone) then
        return
    end
    if not InCombatLockdown() then
        extra:EnableMouse(false) -- it is five times as wide as its button
    end
    hooksecurefunc(both, "Layout", function()
        if extra:IsShown() and zone:IsShown() then
            zone:ClearAllPoints()
            zone:SetPoint("CENTER", extra, "CENTER", 0, 60)
        end
    end)
    hooksecurefunc(zone, "UpdateDisplayedZoneAbilities", function()
        local count = 0
        for _ in zone.SpellButtonContainer:EnumerateActive() do
            count = count + 1
        end
        zone.SpellButtonContainer:SetScale(math.min(1, 84 / math.max(1, count * 56 - 4)))
    end)
end

-- Raid warnings are 800 wide, across the party and what the boss does next. What some zones show below the minimap would lie on the
-- quests; in battlegrounds Versus.lua has a place for it.
local function clearWay()
    for _, text in ipairs(RaidWarningFrame and {RaidWarningFrame:GetRegions()} or {}) do
        if text:GetObjectType() == "FontString" then
            text:SetWidth(460)
        end
    end
    local bar = UIWidgetBelowMinimapContainerFrame
    if bar then
        ns.borrow(bar, function() return select(2, IsInInstance()) ~= "pvp" and ns.hasLook() end, function()
            bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 350, -20)
        end)()
    end
end

local function start()
    answer()
    watch()
    placeRolls()
    calmErrors()
    trade()
    if ns.db.everydayMenu then
        dressMenu()
        dressBags()
        xpcall(dressQuests, geterrorhandler())
        xpcall(dressSpecials, geterrorhandler())
    end
    xpcall(stackSpecials, geterrorhandler())
    xpcall(clearWay, geterrorhandler())
    fadeCorners()
    xpcall(ns.startTalk, geterrorhandler())
    function group.update()
        group.errors()
        autoLoot()
        calmScreen()
        sparkle()
    end
    group.update()
    ns.frameGroups.everyday = group
    if C_AddOns.IsAddOnLoaded("Chattynator") then
        C_Timer.NewTicker(1, placeChat)
    end
    ObjectiveTrackerFrame.Header.Background:SetAlpha(0)
    local events = CreateFrame("Frame")
    events:RegisterEvent("LOOT_READY")
    events:RegisterEvent("CVAR_UPDATE")
    events:SetScript("OnEvent", function(_, event, cvar)
        if event == "CVAR_UPDATE" then
            if cvar == SPARKLE then
                C_Timer.After(0, sparkle)
            end
            return
        end
        if ns.db.everydayLoot and GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE") then
            for slot = GetNumLootItems(), 1, -1 do
                LootSlot(slot)
            end
        end
    end)
end

ns.module({key = "everyday", name = "Quality of life", text = "Faster loot, automatic repair, selling junk, skipping dialogs and cinematics.", default = false, start = start, page = function(on)
    for _, part in ipairs({
        {"Loot and merchants",
            {"everydayLoot", "Faster loot", "Takes all loot at once without the loot window."},
            C_CVar.GetCVar(SPARKLE) and {"everydaySparkle", "Loot sparkles", "Bodies with loot for you glitter, whatever your graphics settings."} or false,
            {"everydaySell", "Sell junk", "Sells grey items when you open a merchant."},
            {"everydayRepair", "Auto repair", "Repairs all gear at a merchant with your own gold."},
            {"everydayDelete", "Easy delete", "The word is already filled in. You only press the button."}},
        {"Quests and dialogs",
            {"everydayQuests", "Auto quests", "Takes and hands in quests. You choose the reward. Hold Shift to read first."},
            {"everydayTalk", "Skip dialogs", "When there is only one answer. Hold Shift to read it first."},
            {"everydayFilms", "Skip cinematics", "All of them, also new ones. Hold Shift as one starts to watch it."},
            {"everydayYes", "Auto accept", "Role checks, invites from friends, resurrections, summons, bound loot."}},
        {"Windows", "windows", "gear", "teleports"},
        {"In combat", "spellqueue",
            {"everydayErrors", "Hide errors", "The red messages. Important ones stay, such as full bags or not enough gold."},
            {"everydayCalm", "No screen glow", "No glow over the picture and no grey when you are dead."}}}) do
        ns.kit.heading(on, part[1])
        for i = 2, #part do
            if type(part[i]) == "table" then
                ns.kit.toggle(on, unpack(part[i]))
            elseif part[i] then
                ns.kit.seat(on, part[i])
            end
        end
    end
end})
ns.module({key = "auras", name = "Buffs and debuffs", text = "The look of your buffs and debuffs next to the minimap.", hidden = true,
    get = function() return ns.isOn("minimap") end, set = function() end, start = function()
    for _, frame in ipairs({BuffFrame, DebuffFrame}) do
        hooksecurefunc(frame, "UpdateAuraButtons", flatBuffs)
        flatBuffs(frame)
    end
    placeBuffs()
    C_Timer.NewTicker(0.25, placeBuffs)
end})
