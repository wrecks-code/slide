-- Into a PvP queue with one click or key, without the group finder. Only the game's own button may join, so a
-- secure button of ours clicks it: first the row of the bracket, then "Join". That works while the window is closed.
-- The buttons lie beside the minimap and are only there while the mouse is on it. Keys work without them.
local _, ns = ...
local readable = ns.readable
local WIDTH, HEIGHT, GAP = 112, 28, 6 -- of the words when there is none
local SIZE = 36
local BRACKETS = { -- rated: its number for the ratings of the game
    {key = "Shuffle", sign = "shuffle", name = "Solo Shuffle", part = "RatedSoloShuffle", size = 1, rated = 7, kind = "RATEDSHUFFLE"},
    {key = "Skirmish", sign = "all_pvp", name = "Skirmish", part = "Arena1Button", size = 1, kind = "ARENASKIRMISH", casual = true},
    {key = "Blitz", sign = "blitz", name = "Blitz", part = "RatedBGBlitz", size = 1, rated = 9, kind = "RATEDSOLORBG"},
    {key = "Two", sign = "two", name = "Arena 2v2", part = "Arena2v2", size = 2, rated = 1, kind = "ARENA"},
    {key = "Three", sign = "three", name = "Arena 3v3", part = "Arena3v3", size = 3, rated = 2, kind = "ARENA"},
}
for _, bracket in ipairs(BRACKETS) do
    _G["BINDING_NAME_CLICK SlideUIJoin" .. bracket.key .. ":LeftButton"] = "Queue: " .. bracket.name
end

-- The list of keys is the same in both games.
_G["BINDING_NAME_CLICK SlideUITakeApart:LeftButton"] = "Disenchant or pick the next lock" .. (ns.forever and "" or " (WoW Forever)")
_G["BINDING_NAME_CLICK SlideUIEat:LeftButton"] = "Eat and drink" .. (ns.forever and "" or " (WoW Forever)")

local function secure(name, parent)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false) -- a click from a macro counts as let go
    return button
end

-- Teams only when the group fits and you lead it.
local function fits(bracket)
    local group = GetNumGroupMembers()
    if bracket.casual then
        local info = C_PvP.GetSkirmishInfo(HonorFrame.BonusFrame[bracket.part].arenaID)
        return HonorFrame.type == "bonus" -- else its join button is for the battleground picked in the list
            and (group == 0 or UnitIsGroupLeader("player") and group <= (info and info.maxPlayers or 3))
    end
    if bracket.size == 1 then
        return bracket.key == "Shuffle" or group == 0 or UnitIsGroupLeader("player")
    end
    return group == bracket.size and not IsInRaid() and UnitIsGroupLeader("player")
end

-- The kinds you wait for already or that are ready to enter. One you left early can count as running for a while, that stops
-- nobody. The others stay open: the game itself takes them at any time.
local function queued()
    local kinds = {}
    for i = 1, GetMaxBattlefieldID() do
        local status, _, _, _, _, kind = GetBattlefieldStatus(i)
        if status and status ~= "none" and status ~= "active" then
            kinds[kind or ""] = true
        end
    end
    return kinds
end

-- Your rating with the game's own sign of the rank and its name. nil without a rated game this season.
local function rating(bracket)
    if not bracket.rated then
        return nil
    end
    local now, _, _, _, _, _, _, _, _, tier = GetPersonalRatedInfo(bracket.rated)
    now, tier = readable(now) or 0, readable(tier)
    local info = now > 0 and tier and C_PvP.GetPvpTierInfo(tier)
    return info and ("|T%d:30:30|t %d  %s"):format(info.tierIconID, now, PVPUtil.GetTierName(info.pvpTierEnum) or "") or now > 0 and tostring(now) or nil
end

local function start()
    C_AddOns.LoadAddOn("Blizzard_PVPUI")
    if not ConquestFrame then
        return
    end
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:SetWidth(SIZE)
    holder:Hide()
    for _, bracket in ipairs(BRACKETS) do
        local pick = secure("SlideUIPick" .. bracket.key, UIParent)
        pick:SetAttribute("type", "click")
        pick:SetAttribute("clickbutton", (bracket.casual and HonorFrame.BonusFrame or ConquestFrame)[bracket.part])
        local button = ns.box(secure("SlideUIJoin" .. bracket.key, holder), "raised")
        button:SetSize(SIZE, SIZE)
        button:SetAttribute("type", "macro")
        bracket.macro = "/click SlideUIPick" .. bracket.key .. "\n/click " .. (bracket.casual and "HonorFrameQueueButton" or "ConquestJoinButton")
        button:SetAttribute("macrotext", bracket.macro)
        ns.picture(button, bracket.sign, SIZE - 8):SetPoint("CENTER")
        ns.answer(button)
        function bracket.tell()
            GameTooltip:SetOwner(button, "ANCHOR_LEFT")
            GameTooltip:SetText(bracket.name, 1, 1, 1)
            local mine = rating(bracket)
            if mine then
                GameTooltip:AddLine(mine, 1, 1, 1)
            end
            GameTooltip:AddLine("Click to queue", unpack(ns.COLORS.soft))
            GameTooltip:Show()
        end
        button:HookScript("OnEnter", bracket.tell)
        button:HookScript("OnLeave", function() GameTooltip:Hide() end)
        bracket.button = button
    end

    -- How many of them there is a use for right now, stacked from the lower edge of the minimap.
    local count = 0
    local function update()
        if InCombatLockdown() then
            return
        end
        local kinds, free = queued(), not IsInInstance()
        local grown = GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
        count = 0
        for _, bracket in ipairs(BRACKETS) do
            local fit = fits(bracket)
            local on = free and not kinds[bracket.kind] and (grown or bracket.casual) and ns.db["join" .. bracket.key] and fit or false
            if bracket.casual then
                bracket.button:SetAttribute("macrotext", fit and bracket.macro or "") -- for its key
            end
            bracket.button:SetShown(on)
            if on then
                bracket.button:SetPoint("BOTTOM", 0, count * (SIZE + GAP))
                count = count + 1
            end
        end
        holder:SetHeight(math.max(count, 1) * (SIZE + GAP) - GAP)
        if count == 0 then
            holder:Hide()
        end
    end

    -- Why there are none, in their place.
    local why = CreateFrame("Frame", nil, UIParent)
    why:SetSize(WIDTH, HEIGHT)
    why:Hide()
    why.text = ns.text(why, 13, "soft", "OUTLINE")
    why.text:SetPoint("RIGHT")
    local function reason()
        return InCombatLockdown() and "No queue in combat"
            or GetNumGroupMembers() > 0 and not UnitIsGroupLeader("player") and "Only the leader queues" or nil
    end
    local function put(frame)
        local scale = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", Minimap:GetLeft() * scale - 2 * GAP, Minimap:GetBottom() * scale)
    end
    local wasOver = false

    -- Placed by numbers: hung on the minimap, that could no longer be hidden in a fight.
    local function look()
        local onMap = Minimap:IsVisible() and Minimap:GetLeft() ~= nil and readable(Minimap:IsMouseOver()) == true
        if onMap and not wasOver then
            update() -- not every change comes with an event
            RequestRatedInfo() -- the ratings come a moment later
        end
        wasOver = onMap
        local text = onMap and not IsInInstance() and (count == 0 or InCombatLockdown()) and not holder:IsShown() and reason() or nil
        why:SetShown(text ~= nil)
        if text then
            why.text:SetText(text)
            put(why)
        end
        if InCombatLockdown() then
            return
        end
        local over = count > 0 and (onMap
            or holder:IsShown() and readable(holder:IsMouseOver(GAP, -GAP, -GAP, 3 * GAP)) == true)
        if over and not holder:IsShown() then
            put(holder)
        end
        holder:SetShown(over)
    end

    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
            "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP", "PVP_RATED_STATS_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:RegisterEvent("PLAYER_REGEN_DISABLED") -- comes just before the lock
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            holder:Hide()
        elseif event == "PVP_RATED_STATS_UPDATE" then
            for _, bracket in ipairs(BRACKETS) do
                if GameTooltip:IsOwned(bracket.button) then
                    bracket.tell()
                end
            end
        else
            update()
        end
    end)
    C_Timer.NewTicker(0.1, look)
    hooksecurefunc("HonorFrame_SetTypeInternal", update)
    ns.frameGroups.join = {update = update}
    update()
end

local function page(on)
    local kit = ns.kit
    for _, bracket in ipairs(BRACKETS) do
        kit.toggle(on, "join" .. bracket.key, bracket.name, bracket.size > 1 and ("While you lead a group of %d."):format(bracket.size) or nil)
    end
end

ns.module({key = "join", name = "Queue buttons", label = "Show buttons", text = "Join a PvP queue. They appear when your mouse is near the minimap.", default = false,
    start = start, page = page})
