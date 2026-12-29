-- Into a queue with one click or key, without the group finder. Only the game's own button may join, so a secure button of ours
-- clicks it: first the row of what you want, then "Join". That works while the window is closed.
-- They are bare signs in a row below FPS and time, there while the mouse is on those. The one you point at grows, gets a ring, and
-- its name comes below. Once you wait for something, that has its line there with the same sign (Reminders.lua), and the row comes
-- below it: pointing at the line opens it too. Keys work without them.
local _, ns = ...
local readable = ns.readable
local SIZE, GAP, APART, SIGN = 32, 4, 10, 25 -- APART: between the groups
local BELOW, NAME, NOTE = 7, 16, 15 -- from the ring to the name, and how high the two lines are
local WIDE = 326 -- as wide as the queue at most, beside it is a place of the game
local EDGE = 4 -- words keep that from the edge of the screen
local STAYS, LONGER = 3, 10 -- tenths of a second the row stays when the mouse slips off, and more after a menu or a change of place
local AIR = (SIZE - SIGN) / 2 -- around each sign, so that the first one stands right below the time
local SOON = 0.03 -- one sign after the other
local MOVE, WAIT = 0.25, 0.1 -- seconds to a new place, and until the line of the queue has gone from there
-- casual, rated: the page with its row, rated with the game's number for the rating. clicks: the game's own button instead.
local BRACKETS = {
    {key = "Shuffle", sign = "shuffle", name = "Solo Shuffle", short = "Shuffle", part = "RatedSoloShuffle", kind = "RATEDSHUFFLE", rated = 7},
    {key = "Skirmish", sign = "all_pvp", name = "Skirmish", part = "Arena1Button", kind = "ARENASKIRMISH", casual = true},
    {key = "Two", sign = "two", name = "Arena 2v2", part = "Arena2v2", size = 2, kind = "ARENA", rated = 1},
    {key = "Three", sign = "three", name = "Arena 3v3", part = "Arena3v3", size = 3, kind = "ARENA", rated = 2},
    {key = "Blitz", sign = "blitz", name = "Blitz", part = "RatedBGBlitz", kind = "RATEDSOLORBG", rated = 9},
    {key = "Battle", sign = "score", name = "Battleground", part = "RandomBGButton", kind = "BATTLEGROUND", casual = true},
    {key = "Epic", sign = "epic", name = "Epic BG", part = "RandomEpicBGButton", kind = "EPIC", casual = true},
    {key = "Brawl", sign = "brawl", name = "Brawl", part = "BrawlButton", kind = "BRAWL", casual = true},
    {key = "Dungeon", sign = "dungeon", name = "Dungeon", group = 2, clicks = "LFDQueueFrameFindGroupButton"},
    {key = "Raid", sign = "raid", name = "Raid Finder", group = 2, clicks = "RaidFinderFrameFindRaidButton"},
    {key = "Finder", sign = "search", name = "Group Finder", group = 2, clicks = "LFDMicroButton", opens = true},
}
-- The list of keys is the same in both games.
for _, bracket in ipairs(BRACKETS) do
    _G["BINDING_NAME_CLICK SlideUIJoin" .. bracket.key .. ":LeftButton"] = (bracket.opens and "Open: " or "Queue: ") .. bracket.name
        .. (ns.forever and not bracket.opens and " (Retail)" or "")
end
_G["BINDING_NAME_CLICK SlideUIEat:LeftButton"] = "Eat and drink" .. (ns.forever and "" or " (WoW Forever)")

if ns.forever then -- battlegrounds only at the battlemaster, and its group finder is a list
    BRACKETS = {BRACKETS[#BRACKETS]}
end

local function secure(name, parent)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false) -- a click from a macro counts as let go
    return button
end

local function hasNoRole()
    local _, tank, healer, dps = GetLFGRoles()
    return not (tank or healer or dps)
end

-- PvP asks for a role of its own. Who can only be one thing has it without being asked.
local given = false -- only tried once, each try comes back as an event
local function hasNoPvpRole()
    local tank, healer, dps = GetPVPRoles()
    if tank or healer or dps then
        return false
    end
    tank, healer, dps = UnitGetAvailableRoles("player")
    if not given and (tank and 1 or 0) + (healer and 1 or 0) + (dps and 1 or 0) == 1 then
        given = true
        SetPVPRoles(tank, healer, dps)
        return false
    end
    return true
end

local function chooseRole(bracket, after)
    local tank, healer, dps = UnitGetAvailableRoles("player")
    MenuUtil.CreateContextMenu(UIParent, function(_, root)
        root:CreateTitle("Your role for " .. bracket.name)
        for _, role in ipairs({{"Tank", tank, true, false, false}, {"Healer", healer, false, true, false}, {"Damage", dps, false, false, true}}) do
            if role[2] then
                root:CreateButton(role[1], function()
                    SetPVPRoles(role[3], role[4], role[5])
                    after()
                end)
            end
        end
    end)
end

-- Why the game wouldn't let you in. It says so only on the button in its own window.
local function reasonFor(bracket)
    if not bracket.part then
        return
    elseif hasNoPvpRole() then
        return "Choose your role first"
    end
    local least = bracket.key == "Shuffle" and C_PvP.GetRatedSoloShuffleMinItemLevel() or bracket.key == "Blitz" and C_PvP.GetRatedSoloRBGMinItemLevel() or 0
    local level = readable((select(3, GetAverageItemLevel())))
    if level and level < least then
        return ("PvP item level %d, it takes %d"):format(level, least)
    end
end

-- What the finder has chosen: the game takes the best one, or what you took last. Nothing until it has told about them.
local function chosen(bracket)
    local what
    if bracket.key == "Dungeon" then
        what = LFDQueueFrame.type
    else
        what = RaidFinderQueueFrame.raid
    end
    if type(what) == "number" then
        return IsLFGDungeonJoinable(what) and GetLFGDungeonInfo(what) or nil
    end
    return what == "follower" and "Follower dungeon" or what == "specific" and "The ones you picked" or nil
end

-- Teams only when the group fits and you lead it.
local function fits(bracket)
    local group = GetNumGroupMembers()
    local leads = group == 0 or UnitIsGroupLeader("player")
    if bracket.opens then
        return LFDMicroButton:IsEnabled()
    elseif bracket.clicks then
        return leads and chosen(bracket) ~= nil and (hasNoRole() or _G[bracket.clicks]:IsEnabled())
    elseif bracket.casual then
        local row = HonorFrame.BonusFrame[bracket.part]
        if HonorFrame.type ~= "bonus" or not leads then -- else its join button is for the battleground picked in the list
            return false
        elseif bracket.key == "Skirmish" then
            local info = C_PvP.GetSkirmishInfo(row.arenaID)
            return group <= (info and info.maxPlayers or 3)
        end
        return row.canQueue == true
    elseif bracket.size then
        return group == bracket.size and not IsInRaid() and UnitIsGroupLeader("player")
    end
    return bracket.key == "Shuffle" or leads
end

-- The kinds you wait for already or that are ready to enter. One you left early can count as running for a while, that stops
-- nobody. The others stay open: the game itself takes them at any time.
local function queued()
    local kinds = {}
    for i = 1, GetMaxBattlefieldID() do
        local status, name, _, _, _, kind = GetBattlefieldStatus(i)
        if status and status ~= "none" and status ~= "active" then
            kinds[ns.queueKind(name, kind)] = true
        end
    end
    return kinds
end

local function isQueued(bracket, kinds)
    if bracket.key == "Dungeon" then
        return GetLFGMode(LE_LFG_CATEGORY_LFD) ~= nil
    elseif bracket.key == "Raid" then
        return RaidFinderQueueFrame.raid ~= nil and GetLFGMode(LE_LFG_CATEGORY_RF, RaidFinderQueueFrame.raid) ~= nil
    end
    return kinds[bracket.kind] == true
end

local function macroFor(bracket)
    if bracket.clicks then
        return "/click " .. (hasNoRole() and "LFDMicroButton" or bracket.clicks)
    elseif hasNoPvpRole() then
        return "" -- the click asks for it
    end
    return "/click SlideUIPick" .. bracket.key .. "\n/click " .. (bracket.casual and "HonorFrameQueueButton" or "ConquestJoinButton")
end

local function noteFor(bracket)
    if bracket.button.waits then
        return "In queue"
    elseif bracket.opens then
        return "Opens the window"
    elseif bracket.clicks then
        return hasNoRole() and "Choose your role first" or chosen(bracket)
    end
    local reason = reasonFor(bracket)
    if reason then
        return reason
    end
    local rating = bracket.rated and readable((GetPersonalRatedInfo(bracket.rated))) or 0
    return rating > 0 and rating or nil
end

local function newSign(button, key)
    local art = CreateFrame("Frame", nil, button)
    art:SetSize(SIZE, SIZE)
    art:SetPoint("CENTER")
    ns.edgedPicture(art, key, SIGN):SetPoint("CENTER")
    button.keep = ns.ringed(button, art, SIZE)
    return art
end

local function start()
    if not ns.forever then
        C_AddOns.LoadAddOn("Blizzard_PVPUI")
        if not ConquestFrame then
            return
        end
    end
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:Hide()
    local open, write, update
    for _, bracket in ipairs(BRACKETS) do
        if bracket.part then
            local pick = secure("SlideUIPick" .. bracket.key, UIParent)
            pick:SetAttribute("type", "click")
            pick:SetAttribute("clickbutton", (bracket.casual and HonorFrame.BonusFrame or ConquestFrame)[bracket.part])
        end
        local button = secure("SlideUIJoin" .. bracket.key, holder)
        button:SetSize(SIZE, SIZE)
        button:SetAttribute("type", "macro")
        bracket.button, button.art = button, newSign(button, bracket.sign)
        -- Also for its key, with the row closed: a press that does nothing says why.
        button:HookScript("PostClick", function()
            if not bracket.part or button.waits or InCombatLockdown() or IsInInstance() then
                return
            elseif hasNoPvpRole() then
                chooseRole(bracket, function() update() end)
                return
            end
            if ns.awaitAnswer then
                ns.awaitAnswer()
            end
            local join = bracket.casual and HonorFrameQueueButton or ConquestJoinButton
            local reason = reasonFor(bracket)
            if not reason and button:GetAttribute("macrotext") == "" then
                reason = GetNumGroupMembers() > 0 and not UnitIsGroupLeader("player") and "Only the leader queues" or "Not open right now"
            elseif not reason and not join:IsEnabled() then
                reason = join.tooltip
            end
            if reason then
                ns.tell("Can't queue for " .. bracket.name, reason)
            end
        end)
        button:HookScript("OnEnter", function()
            open = bracket
            write()
        end)
        button:HookScript("OnLeave", function()
            open = open ~= bracket and open or nil
            write()
        end)
    end

    -- The words for all of them, or why there are none: each line centred below its sign, as far as the screen goes.
    local words = CreateFrame("Frame", nil, holder)
    words:SetAllPoints()
    words.name = ns.text(words, 13, "text", "OUTLINE")
    words.note = ns.text(words, 12, "soft", "OUTLINE")
    words.note:SetWordWrap(false)
    ns.glide(words, 0)
    local count, why, start, leaving = 0, nil, 0, false -- start: where the row begins on the screen
    local function centre(text, x, y)
        local half = text:GetStringWidth() / 2
        x = math.min(math.max(start + x, EDGE + half), UIParent:GetWidth() - EDGE - half) - start
        text:ClearAllPoints()
        text:SetPoint("TOP", holder, "TOPLEFT", x, -y)
    end
    function write()
        local bracket, hint = open, why or ns.isOnQueue(true) and "Right click: leave the queue"
        if leaving or not bracket and not hint then
            ns.glide(words, 0)
            return
        end
        words.name:SetText(bracket and (bracket.short or bracket.name) or hint)
        words.name:SetTextColor(unpack(ns.COLORS[bracket and "text" or "soft"]))
        local x, y = bracket and bracket.button.x + SIZE / 2 or AIR + words.name:GetStringWidth() / 2, count > 0 and SIZE + BELOW or 0
        centre(words.name, x, y)
        words.note:SetWidth(0)
        words.note:SetText(bracket and noteFor(bracket) or "")
        words.note:SetWidth(math.min(math.ceil(words.note:GetStringWidth()), WIDE)) -- some dungeons have long names
        words.note:SetTextColor(unpack(ns.COLORS[bracket and bracket.button.waits and "gold" or "soft"]))
        centre(words.note, x, y + NAME)
        ns.glide(words, 1)
    end

    -- They come one after the other and go the same way back. To another place the whole row glides.
    local since, path = 0, nil
    local side, x, y, atX, atY, lines
    local function put(left, low)
        atX, atY = left, low
        holder:ClearAllPoints()
        holder:SetPoint(side, UIParent, "BOTTOMLEFT", left, low)
    end
    local function come()
        for _, bracket in ipairs(BRACKETS) do
            local button = bracket.button
            local way = math.min(math.max((since - (button.turn or 0) * SOON) / ns.FADE, 0), 1)
            local done = 1 - (1 - way) ^ 3
            button.art:SetAlpha(done)
            button.art:SetPoint("CENTER", 0, 8 * (1 - done))
        end
    end
    holder:SetScript("OnShow", function()
        since = 0
        come()
    end)
    holder:SetScript("OnHide", function() open, leaving, path = nil, false, nil end)
    holder:SetScript("OnUpdate", function(_, passed)
        local whole = ns.FADE + SOON * math.max(count - 1, 0)
        if leaving then
            since = math.min(since, whole) - passed
            come()
        elseif since < whole then
            since = since + passed
            come()
        end
        if path then
            path.past = path.past + passed
            local way = math.min(math.max(path.past / MOVE, 0), 1)
            local done = 1 - (1 - way) ^ 3
            put(path.x + (x - path.x) * done, path.y + (y - path.y) * done)
            path = way < 1 and path or nil
        end
        if leaving and since <= 0 then
            holder:Hide()
            update()
        end
    end)

    -- Those there is a use for right now, and those you wait for.
    function update()
        if InCombatLockdown() then
            return
        end
        local kinds, free = queued(), not IsInInstance()
        local grown = GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
        local row, apart = {}, 0
        for _, bracket in ipairs(BRACKETS) do
            local fit, waits = fits(bracket), isQueued(bracket, kinds)
            local button = bracket.button
            button.waits = waits
            button.keep(waits)
            local on = free and (waits or (grown or not bracket.rated) and ns.db["join" .. bracket.key] and fit) or false
            local works = not waits and (fit or bracket.rated) and (free or not bracket.clicks)
            button:SetAttribute("macrotext", works and macroFor(bracket) or "") -- for its key too
            button:SetShown(on)
            if on then
                apart = apart + (#row > 0 and row[#row].group ~= bracket.group and APART or 0)
                button.x, button.turn = apart, #row
                row[#row + 1] = bracket
            end
        end
        count = #row
        local step = math.min(SIZE + GAP, (WIDE - SIZE - apart) / math.max(count - 1, 1))
        for i, bracket in ipairs(row) do
            local button = bracket.button
            button.x = button.x + (i - 1) * step
            button:SetSize(math.min(step, SIZE), SIZE)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", button.x + (SIZE - button:GetWidth()) / 2, 0)
        end
        why = count == 0 and free and GetNumGroupMembers() > 0 and not UnitIsGroupLeader("player") and "Only the leader queues" or nil
        holder:SetSize(count > 0 and row[count].button.x + SIZE or SIZE, count > 0 and SIZE + BELOW + NAME + NOTE or NAME)
        write()
    end

    -- Below the clock or below the queue. Placed by numbers: hung on those, they could no longer be moved in a fight.
    local wasOver, gone = false, 0
    local function seat()
        local place, left, low, now = ns.belowClock(holder:GetWidth(), holder:GetHeight())
        left = left + (place:find("LEFT") and -AIR or AIR)
        local glides = holder:IsShown() and side == place
        local still = glides and x == left and y == low
        local after = lines and now < lines and -WAIT or 0
        side, x, y, lines = place, left, low, now
        start = place:find("LEFT") and left or left - holder:GetWidth()
        if still then
            return
        elseif glides then
            path = {x = atX, y = atY, past = after}
            gone = math.min(gone, STAYS - LONGER) -- so it is seen where it went
        else
            path = nil
            put(x, y)
        end
        write()
    end

    local function look()
        if InCombatLockdown() then
            return
        end
        local there = not ns.isUnlocked()
        local near = there and (ns.isOnClock() or ns.isOnQueue())
        if near and not wasOver then
            if not ns.forever then
                RequestRatedInfo()
                RequestLFDPlayerLockInfo()
            end
            update() -- not every change comes with an event
        end
        wasOver = near
        -- From the clock down to the row and all around it, so nothing goes while you are on your way.
        local over = near or there and holder:IsShown() and readable(holder:IsMouseOver(16, -16, -12, 12)) == true
        if holder:IsShown() and not leaving and Menu.GetManager():GetOpenMenu() then -- that of the queue
            gone = STAYS - LONGER
        else
            gone = over and math.min(gone, 0) or gone + 1
        end
        over = there and (count > 0 or why ~= nil) and (over or holder:IsShown() and gone < STAYS)
        if over then
            leaving = false
            seat()
            holder:Show()
        elseif holder:IsShown() and not leaving then
            leaving = true
            write()
        end
        if over and not open then
            write() -- the hint comes and goes with the queue below the mouse
        end
    end

    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
            "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP", "PVP_RATED_STATS_UPDATE", "LFG_UPDATE", "LFG_UPDATE_RANDOM_INFO",
            "LFG_LOCK_INFO_RECEIVED", "LFG_ROLE_UPDATE", "PVP_ROLE_UPDATE", "PLAYER_SPECIALIZATION_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:RegisterEvent("PLAYER_REGEN_DISABLED") -- comes just before the lock
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            holder:Hide()
            return
        elseif event == "PLAYER_ENTERING_WORLD" and not ns.forever then
            RequestLFDPlayerLockInfo() -- so a key works before the row was ever seen
        end
        update()
    end)
    ns.every(0.1, look)
    if not ns.forever then
        hooksecurefunc("HonorFrame_SetTypeInternal", update)
    end
    ns.frameGroups.join = {update = update}
    update()
end

local function page(on)
    local list = {}
    for i, bracket in ipairs(BRACKETS) do
        list[i] = {"join" .. bracket.key, bracket.sign, bracket.name, bracket.size and ("While you lead a group of %d."):format(bracket.size) or nil}
    end
    ns.kit.tiles(on, list)
end

ns.module({key = "join", name = "Queue buttons", label = "Show buttons",
    text = ns.forever and "The group finder with one click. Point at FPS and time to see it." or "Into a queue with one click. Point at FPS and time to see them.",
    default = ns.forever or false, start = start, page = page})
