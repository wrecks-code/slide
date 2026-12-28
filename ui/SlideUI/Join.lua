-- Into a PvP queue with one click or key, without the group finder. Only the game's own button may join, so a
-- secure button of ours clicks it: first the row of the bracket, then "Join". That works while the window is closed.
-- They stand beside the minimap as bare signs with a dark edge and are only there while the mouse is on it. The one you point at
-- grows, gets a ring, and its name and your rating come out to the left. Keys work without them.
local _, ns = ...
local readable = ns.readable
local WIDTH, HEIGHT, GAP = 112, 28, 6 -- of the words when there is none
local SIZE, INSET, SIGN = 36, 7, 27 -- INSET: beside the words
local BRACKETS = { -- rated: the game's number for its rating
    {key = "Shuffle", sign = "shuffle", name = "Solo Shuffle", part = "RatedSoloShuffle", size = 1, kind = "RATEDSHUFFLE", rated = 7},
    {key = "Skirmish", sign = "all_pvp", name = "Skirmish", part = "Arena1Button", size = 1, kind = "ARENASKIRMISH", casual = true},
    {key = "Blitz", sign = "blitz", name = "Blitz", part = "RatedBGBlitz", size = 1, kind = "RATEDSOLORBG", rated = 9},
    {key = "Two", sign = "two", name = "Arena 2v2", part = "Arena2v2", size = 2, kind = "ARENA", rated = 1},
    {key = "Three", sign = "three", name = "Arena 3v3", part = "Arena3v3", size = 3, kind = "ARENA", rated = 2},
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

-- The sign once more in dark on all sides, so it can be seen on any ground.
local function newSign(button, key)
    local place = CreateFrame("Frame", nil, button)
    place:SetSize(SIZE, SIZE)
    place:SetPoint("RIGHT")
    local art = CreateFrame("Frame", nil, place)
    art:SetSize(SIZE, SIZE)
    art:SetPoint("CENTER")
    for side = 0, 7 do
        local dark = ns.sign(art, key, SIGN, "dark")
        dark:SetDrawLayer("BACKGROUND")
        dark:SetPoint("CENTER", 1.3 * math.cos(side * math.pi / 4), 1.3 * math.sin(side * math.pi / 4))
    end
    ns.picture(art, key, SIGN):SetPoint("CENTER")
    local under, ring = ns.ring(art, SIZE + 5), ns.ring(art, SIZE + 3)
    under:SetDrawLayer("BORDER")
    ns.tint(under, ns.COLORS.dark)
    local function light(on)
        under:SetShown(on)
        ring:SetShown(on)
    end
    button:HookScript("OnEnter", function() light(true) end)
    button:HookScript("OnLeave", function() light(false) end)
    button:HookScript("OnHide", function() light(false) end)
    ns.grows(button, function(scale) art:SetScale(scale) end)
end

-- The words beside the sign come out from behind it.
local function newWords(button)
    local words = CreateFrame("Frame", nil, button)
    words:SetPoint("TOPLEFT")
    words:SetPoint("BOTTOMRIGHT", -SIZE, 0)
    words:SetClipsChildren(true)
    button.name = ns.text(words, 13, "text", "OUTLINE")
    button.note = ns.text(words, 12, "soft", "OUTLINE")
end

-- Returns how wide it is with them.
local function write(bracket)
    local button = bracket.button
    local rating = bracket.rated and readable((GetPersonalRatedInfo(bracket.rated))) or 0
    local note = button.waits and "In queue" or rating > 0 and "Rating " .. rating or nil
    button.name:SetText(bracket.name)
    button.note:SetText(note or "")
    button.note:SetTextColor(unpack(ns.COLORS[button.waits and "gold" or "soft"]))
    button.name:SetPoint("RIGHT", button, -SIZE - INSET, note and 8 or 0)
    button.note:SetPoint("RIGHT", button, -SIZE - INSET, -8)
    return math.ceil(math.max(button.name:GetStringWidth(), button.note:GetStringWidth())) + 2 * INSET + SIZE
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
    local open
    for _, bracket in ipairs(BRACKETS) do
        local pick = secure("SlideUIPick" .. bracket.key, UIParent)
        pick:SetAttribute("type", "click")
        pick:SetAttribute("clickbutton", (bracket.casual and HonorFrame.BonusFrame or ConquestFrame)[bracket.part])
        local button = secure("SlideUIJoin" .. bracket.key, holder)
        button:SetSize(SIZE, SIZE)
        button:SetAttribute("type", "macro")
        bracket.macro = "/click SlideUIPick" .. bracket.key .. "\n/click " .. (bracket.casual and "HonorFrameQueueButton" or "ConquestJoinButton")
        button:SetAttribute("macrotext", bracket.macro)
        newWords(button)
        newSign(button, bracket.sign)
        button:HookScript("OnEnter", function() open = button end)
        button:HookScript("OnLeave", function() open = open ~= button and open or nil end)
        bracket.button, button.way = button, 0
    end

    -- A fight locks their size, but they are gone just before it.
    local function fold(bracket, way)
        bracket.button.way = way
        bracket.button:SetWidth(SIZE + (write(bracket) - SIZE) * (1 - (1 - way) ^ 3))
    end
    holder:SetScript("OnUpdate", function(_, passed)
        for _, bracket in ipairs(BRACKETS) do
            local way, goal = bracket.button.way, bracket.button == open and 1 or 0
            if way ~= goal and not InCombatLockdown() then
                local step = passed / ns.FADE
                fold(bracket, way < goal and math.min(way + step, goal) or math.max(way - step, goal))
            end
        end
    end)
    holder:SetScript("OnHide", function()
        open = nil
        for _, bracket in ipairs(BRACKETS) do
            if bracket.button.way > 0 and not InCombatLockdown() then
                fold(bracket, 0)
            end
        end
    end)

    -- How many of them there is a use for right now, stacked from the lower edge of the minimap. The one you just clicked keeps its
    -- place and says so until the mouse is gone, or the next one would slide under it.
    local count = 0
    local function update()
        if InCombatLockdown() then
            return
        end
        local kinds, free = queued(), not IsInInstance()
        local grown = GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
        count = 0
        for _, bracket in ipairs(BRACKETS) do
            local fit, waits = fits(bracket), kinds[bracket.kind] == true
            local button = bracket.button
            button.waits = waits and holder:IsShown() and button:IsShown()
            local on = free and (button.waits or not waits and (grown or bracket.casual) and ns.db["join" .. bracket.key] and fit) or false
            button:SetAttribute("macrotext", not waits and (fit or not bracket.casual) and bracket.macro or "") -- for its key too
            button:SetShown(on)
            if on then
                button:SetPoint("BOTTOMRIGHT", 0, count * (SIZE + GAP))
                count = count + 1
            end
            if button.way > 0 then
                fold(bracket, button.way)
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
            RequestRatedInfo()
            update() -- not every change comes with an event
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
            or holder:IsShown() and readable((open or holder):IsMouseOver(GAP, -GAP, -GAP, 3 * GAP)) == true)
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
    local list = {}
    for i, bracket in ipairs(BRACKETS) do
        list[i] = {"join" .. bracket.key, bracket.sign, bracket.name, bracket.size > 1 and ("While you lead a group of %d."):format(bracket.size) or nil}
    end
    ns.kit.tiles(on, list)
end

ns.module({key = "join", name = "Queue buttons", label = "Show buttons", text = "Queue for PvP with one click. Point at the minimap to see them.", default = false,
    start = start, page = page})
