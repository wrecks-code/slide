-- Experience as a thin line under the action bars, the rested part behind it, and a second line for the reputation that is
-- tracked in the character window. In a match of Retail the first line is your honor. The numbers come with the mouse, those of
-- the experience too where honor stands in its place.
local _, ns = ...
local WIDTH, HEIGHT, GAP = 392, 6, 4
-- Two lines move together, so that both end above the menu buttons.
local SLIM, SLIM_GAP, BETWEEN = 4, 2, 1
local anchor, view, bar, rested, fame, standing

-- As wide as the bars around the first one and right below them. Those at a side of the screen are none of them.
local function span()
    local left, right
    for _, name in ipairs({"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft"}) do
        local seen = ns.saved["fade" .. name] ~= 0
        for number = 1, seen and 12 or 0 do
            local button = _G[(name == "MainActionBar" and "ActionButton" or name .. "Button") .. number]
            if button and button:IsVisible() then
                local at, low, wide = ns.rectOf(button)
                if at and ns.inMiddle(at, low, wide) then
                    left, right = math.min(left or at, at), math.max(right or at + wide, at + wide)
                end
            end
        end
    end
    if left and right - left > 150 and right - left < 800 then
        return left, right - left
    end
    return (UIParent:GetWidth() - WIDTH) / 2, WIDTH
end

local function percent(part, whole)
    return ("%d%%"):format(math.floor(part / whole * 100 + 0.5))
end

local function levels()
    return not GameRulesUtil.IsPlayerAtEffectiveMaxLevel() and not IsXPUserDisabled()
end

-- Honor is what a match brings, experience only comes at its end. Outside it shows for whoever has nothing else there and either
-- fights in the open world or has told the game to show it.
local function honored()
    if ns.forever or ns.isSample("experience") then
        return false
    end
    local place = select(2, IsInInstance())
    return place == "pvp" or place == "arena" or not levels() and (IsWatchingHonorAsXP() or IsInActiveWorldPVP())
end

local function showNumbers()
    GameTooltip:SetOwner(view, "ANCHOR_TOP", 0, 6)
    if honored() then
        local now, most = UnitHonor("player"), math.max(UnitHonorMax("player"), 1)
        GameTooltip:AddLine("Honor level " .. UnitHonorLevel("player"), 1, 1, 1)
        GameTooltip:AddDoubleLine(percent(now, most), BreakUpLargeNumbers(now) .. " / " .. BreakUpLargeNumbers(most))
        GameTooltip:AddDoubleLine("To go", BreakUpLargeNumbers(most - now))
        if not levels() then
            GameTooltip:Show()
            return
        end
        GameTooltip:AddLine(" ")
    end
    local now, most, extra = UnitXP("player"), math.max(UnitXPMax("player"), 1), GetXPExhaustion()
    GameTooltip:AddLine("Level " .. UnitLevel("player"), 1, 1, 1)
    GameTooltip:AddDoubleLine(percent(now, most), BreakUpLargeNumbers(now) .. " / " .. BreakUpLargeNumbers(most))
    GameTooltip:AddDoubleLine("To go", BreakUpLargeNumbers(most - now))
    if extra and extra > 0 then
        GameTooltip:AddDoubleLine("Rested", percent(extra, most))
    end
    if ns.forever then
        ns.trainerLines(GameTooltip)
        ns.professionLines(GameTooltip)
    end
    GameTooltip:Show()
end

-- The tracked faction: its name, how it stands to you, how far that has come and how far it goes.
local function tracked()
    local about = C_Reputation.GetWatchedFactionData()
    if not about or about.factionID == 0 or about.name == "" then
        return
    end
    local now, most = about.currentStanding - about.currentReactionThreshold, about.nextReactionThreshold - about.currentReactionThreshold
    local label = _G["FACTION_STANDING_LABEL" .. about.reaction]
    if not ns.forever then -- renown, friends, and the chests after the last step
        local id = about.factionID
        local friend = C_GossipInfo.GetFriendshipReputation(id)
        local major = C_Reputation.IsMajorFaction(id) and C_MajorFactions.GetMajorFactionData(id)
        if major then
            label, now, most = "Renown " .. major.renownLevel, major.renownReputationEarned, major.renownLevelThreshold
            if C_MajorFactions.HasMaximumRenown(id) then
                now, most = 1, 1
            end
        elseif friend and friend.friendshipFactionID > 0 then
            label, now, most = friend.reaction, friend.standing - friend.reactionThreshold, (friend.nextThreshold or 0) - friend.reactionThreshold
        end
        if C_Reputation.IsFactionParagonForCurrentPlayer(id) then
            local earned, step, _, waits = C_Reputation.GetFactionParagonInfo(id)
            if earned and step and step > 0 then
                now, most = waits and step or earned % step, step
            end
        end
    end
    if most <= 0 then -- as high as it goes
        now, most = 1, 1
    end
    return about.name, label, now, most
end

local function showFame()
    local name, label, now, most = tracked()
    if not name then
        return
    end
    GameTooltip:SetOwner(fame, "ANCHOR_TOP", 0, 6)
    GameTooltip:AddLine(name, 1, 1, 1)
    if most > 1 then
        GameTooltip:AddDoubleLine(label, BreakUpLargeNumbers(now) .. " / " .. BreakUpLargeNumbers(most))
        GameTooltip:AddDoubleLine("To go", BreakUpLargeNumbers(most - now))
    else
        GameTooltip:AddLine(label)
    end
    GameTooltip:Show()
end

local function both()
    return view:IsShown() and tracked() ~= nil
end

local function home()
    local two = both()
    local left = span()
    return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, math.max(ns.barsBottom() - (two and SLIM_GAP + 2 * SLIM + BETWEEN or GAP + HEIGHT), 2)
end

-- The bars move whenever one of them comes, goes or gets its first button.
local drawn = {}
local function place()
    local name, _, now, most = tracked()
    fame:SetShown(name ~= nil)
    if name then
        standing:SetMinMaxValues(0, most)
        standing:SetValue(now)
    end
    local _, wide = span()
    local _, _, _, left, low = home()
    local two = both()
    if left ~= drawn[1] or wide ~= drawn[2] or low ~= drawn[3] or two ~= drawn[4] then
        drawn = {left, wide, low, two}
        local high = two and SLIM or HEIGHT
        view:SetHeight(high)
        fame:SetHeight(high)
        anchor.fit(wide, two and 2 * SLIM + BETWEEN or HEIGHT)
        anchor.place()
    end
end

local function update()
    local honor = honored()
    if not honor and not ns.isSample("experience") and not levels() then
        view:Hide()
        place()
        return
    end
    view:Show()
    bar:SetStatusBarColor(unpack(honor and ns.COLORS.them or ns.COLORS.us))
    if honor then
        for _, line in ipairs({rested, bar}) do
            line:SetMinMaxValues(0, math.max(UnitHonorMax("player"), 1))
            line:SetValue(line == bar and UnitHonor("player") or 0)
        end
        place()
        return
    end
    local now, most = UnitXP("player"), math.max(UnitXPMax("player"), 1)
    bar:SetMinMaxValues(0, most)
    bar:SetValue(now)
    rested:SetMinMaxValues(0, most)
    rested:SetValue(math.min(now + (GetXPExhaustion() or 0), most))
    place()
end

local function start()
    anchor = ns.anchor("experience", "Experience", 0, 0, WIDTH, HEIGHT)
    anchor.home = home
    fame = ns.box(CreateFrame("Frame", nil, anchor.body), "raised", "dark")
    standing = CreateFrame("StatusBar", nil, fame)
    fame:SetPoint("BOTTOMLEFT", anchor.body)
    fame:SetPoint("BOTTOMRIGHT", anchor.body)
    standing:SetPoint("TOPLEFT", 1, -1)
    standing:SetPoint("BOTTOMRIGHT", -1, 1)
    ns.surface(standing)
    standing:SetStatusBarColor(unpack(ns.COLORS.soft))
    fame:EnableMouse(true)
    fame:SetScript("OnEnter", showFame)
    fame:SetScript("OnLeave", GameTooltip_Hide)
    view = ns.box(CreateFrame("Frame", nil, anchor.body), "raised", "dark")
    view:SetPoint("TOPLEFT", anchor.body)
    view:SetPoint("TOPRIGHT", anchor.body)
    rested = CreateFrame("StatusBar", nil, view)
    bar = CreateFrame("StatusBar", nil, rested)
    for _, line in ipairs({rested, bar}) do
        line:SetPoint("TOPLEFT", view, 1, -1)
        line:SetPoint("BOTTOMRIGHT", view, -1, 1)
        ns.surface(line)
    end
    local r, g, b = unpack(ns.COLORS.us)
    bar:SetStatusBarColor(r, g, b)
    rested:SetStatusBarColor(r, g, b, 0.3)
    view:EnableMouse(true)
    view:SetScript("OnEnter", showNumbers)
    view:SetScript("OnLeave", GameTooltip_Hide)
    -- The game's own is invisible then, and still would put its numbers under the mouse.
    for _, container in ipairs({MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer}) do
        for _, kind in ipairs({"Experience", "Reputation", "Honor"}) do
            local own = container.bars and container.bars[StatusTrackingBarInfo.BarsEnum[kind] or 0]
            if own then
                own:EnableMouse(false)
            end
        end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_CHANGED", "PLAYER_ENTERING_WORLD", "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "UPDATE_FACTION"}) do
        events:RegisterEvent(event)
    end
    for _, event in ipairs(ns.forever and {} or {"HONOR_XP_UPDATE", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "ZONE_CHANGED_NEW_AREA", "CVAR_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", update)
    ns.every(1, place)
    ns.frameGroups.experience = {update = update}
    update()
end
ns.module({key = "experience", name = "Experience", text = ns.forever and "Thin lines below your action bars for experience and reputation." or "Thin lines below your action bars for experience, honor and reputation.", start = start})
