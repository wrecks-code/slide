-- Experience as a thin line under the action bars, the rested part behind it, and a second line for the reputation that is
-- tracked in the character window. The numbers come with the mouse. Only in WoW
-- Forever, where levels are most of the game. In Retail the game's bar shows with the mouse, see Everyday.lua.
local _, ns = ...
if not ns.forever then
    return
end
local WIDTH, HEIGHT, GAP = 392, 6, 4
-- Two lines move together, so that both end above the menu buttons.
local SLIM, SLIM_GAP, BETWEEN = 4, 2, 1
local anchor, view, bar, rested, fame, standing

-- As wide as the bars around the first one and right below them. Those at a side of the screen are none of them.
local function span()
    local left, right
    for _, name in ipairs({"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft"}) do
        local seen = ns.saved["fade" .. name] ~= 0 and not ns.barEmpty(name)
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

local function showNumbers()
    local now, most, extra = UnitXP("player"), math.max(UnitXPMax("player"), 1), GetXPExhaustion()
    GameTooltip:SetOwner(view, "ANCHOR_TOP", 0, 6)
    GameTooltip:AddLine("Level " .. UnitLevel("player"), 1, 1, 1)
    GameTooltip:AddDoubleLine(percent(now, most), BreakUpLargeNumbers(now) .. " / " .. BreakUpLargeNumbers(most))
    GameTooltip:AddDoubleLine("To go", BreakUpLargeNumbers(most - now))
    if extra and extra > 0 then
        GameTooltip:AddDoubleLine("Rested", percent(extra, most))
    end
    ns.trainerLines(GameTooltip)
    ns.professionLines(GameTooltip)
    GameTooltip:Show()
end

-- The tracked faction: its name, how it stands to you, how far that has come and how far it goes.
local function tracked()
    local about = C_Reputation.GetWatchedFactionData()
    if not about or about.factionID == 0 or about.name == "" then
        return
    end
    local now, most = about.currentStanding - about.currentReactionThreshold, about.nextReactionThreshold - about.currentReactionThreshold
    if most <= 0 then -- as high as it goes
        now, most = 1, 1
    end
    return about.name, _G["FACTION_STANDING_LABEL" .. about.reaction], now, most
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
    local sample = ns.isSample("experience")
    if not sample and (GameRulesUtil.IsPlayerAtEffectiveMaxLevel() or IsXPUserDisabled()) then
        view:Hide()
        place()
        return
    end
    view:Show()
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
        for _, kind in ipairs({"Experience", "Reputation"}) do
            local own = container.bars and container.bars[StatusTrackingBarInfo.BarsEnum[kind]]
            if own then
                own:EnableMouse(false)
            end
        end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_CHANGED", "PLAYER_ENTERING_WORLD", "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "UPDATE_FACTION"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", update)
    ns.every(1, place)
    ns.frameGroups.experience = {update = update}
    update()
end
ns.module({key = "experience", name = "Experience", text = "Thin lines below your action bars for experience and reputation.", start = start})
