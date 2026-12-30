-- The dungeon you are in, below FPS and time: its name and how long you are in there, XP, what the loot is worth and the bosses.
-- With a Mythic+ key the time that is left takes the place of the name. In retail the game says the same in the list of quests, with
-- a block for every dungeon: that one goes.
local _, ns = ...
local readable = ns.readable
local HEAD, KEY_HEAD, FACTS, LINE = 24, 42, 22, 21
local MOST = 10 -- lines for bosses, with more than fit the dead ones share one
local LONG = 230 -- the line of the time
local BACK = 1800 -- seconds outside after which it is a new visit
local GOALS = {{0.4, "+3"}, {0.2, "+2"}} -- a key goes up by three with two fifths of the time left, by two with one
local run, key -- this visit, and the key that runs or has run in it

local function clock(seconds)
    seconds = math.floor(seconds)
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(seconds / 3600, seconds / 60 % 60, seconds % 60)
    end
    return ("%d:%02d"):format(seconds / 60, seconds % 60)
end

local function inside()
    local name, kind, difficulty, _, _, _, _, map = GetInstanceInfo()
    return kind == "party" and name, map, difficulty
end

-- A visit goes on after a reload, a lost connection and the way back from the graveyard.
local function open()
    local name, map, difficulty = inside()
    local all, who = SlideUIProfiles.dungeons, UnitGUID("player")
    if not name then
        run, key = nil, nil
        return
    end
    if not all then
        all = {}
        SlideUIProfiles.dungeons = all
    end
    local last = all[who]
    if not last or last.map ~= map or last.difficulty ~= difficulty or time() - last.seen > BACK then
        last = {map = map, difficulty = difficulty, began = time(), xp = 0, loot = 0, dead = {}, others = {}}
        all[who] = last
        key = nil
    end
    last.name = name
    run = last
end

-- Time in a key counts with what deaths have cost.
local function elapsed()
    for _, id in ipairs({GetWorldElapsedTimers()}) do
        local _, passed, kind = GetWorldElapsedTime(id)
        if kind == Enum.WorldElapsedTimerTypes.ChallengeMode then
            return readable(passed)
        end
    end
end

local function readKey()
    if ns.forever or not run then
        return
    elseif C_ChallengeMode.IsChallengeModeActive() then
        local map = C_ChallengeMode.GetActiveChallengeMapID()
        local name, _, limit = C_ChallengeMode.GetMapUIInfo(map or 0)
        local level, affixes = C_ChallengeMode.GetActiveKeystoneInfo()
        if name and (limit or 0) > 0 then
            local deaths, lost = C_ChallengeMode.GetDeathCount()
            key = {name = name, limit = limit, level = level, affixes = affixes or {}, passed = elapsed() or 0, deaths = deaths or 0, lost = lost or 0, forces = key and key.forces}
        end
    elseif key and not key.done then -- it stays until you leave
        local info = C_ChallengeMode.GetChallengeCompletionInfo()
        local took = info and readable(info.time)
        key.done, key.passed = true, took and took > 0 and took / 1000 or key.passed
    end
end

local function passed()
    return key and key.passed or run and time() - run.began or 0
end

local function kill(name, at)
    if run.dead[name] == nil then
        run.dead[name] = at or false -- false: before you came
    end
end

-- All bosses in the order of the game, {name, time or false or nil}. The game knows their names from the start. That one is dead it says
-- as it happens, and only sometimes in this list too. What else there is to do in a dungeon of retail follows after them.
local BOSS_STEP = 165 -- a step that is a boss, also where the game has another name for it there
local function bosses()
    local list, known, more = {}, {}, {}
    local early = time() - (run.entered or 0) < 5
    local _, _, count = GetInstanceLockTimeRemaining()
    for i = 1, count or 0 do
        local name, _, dead = GetInstanceLockTimeRemainingEncounter(i)
        name = readable(name)
        if name then
            known[#known + 1] = name
            if readable(dead) then
                kill(name, not early and passed())
            end
        end
    end
    local steps, wing = {}, false
    if not ns.forever and C_Scenario.IsInScenario() then
        local _, _, most = C_Scenario.GetStepInfo()
        for i = 1, most or 0 do
            local info = C_ScenarioInfo.GetCriteriaInfo(i)
            local text = info and readable(info.description)
            if info and info.isWeightedProgress then
                local now, all = readable(info.quantityString), readable(info.totalQuantity)
                now = now and tonumber(now:match("%d+"))
                if key and now and all and all > 0 then
                    key.forces = readable(info.completed) and 100 or math.min(math.floor(now / all * 1000) / 10, 100)
                end
            elseif text then
                local ours
                for _, name in ipairs(known) do
                    if text:find(name, 1, true) and #name > #(ours or "") then
                        ours = name
                    end
                end
                wing = wing or ours ~= nil
                if ours or key then
                    steps[#steps + 1] = ours or text
                    if readable(info.completed) then
                        local ago = readable(info.elapsed) or 0
                        kill(ours or text, (ago > 0 or not early) and ago <= passed() and passed() - ago)
                    end
                elseif #known == 0 or info.criteriaType ~= BOSS_STEP then
                    local have, all = readable(info.quantity), readable(info.totalQuantity)
                    more[#more + 1] = {(all or 0) > 1 and ("%s %d/%d"):format(text, have or 0, all) or text, readable(info.completed) and (run.dead[text] or false) or nil}
                end
            end
        end
    end
    local there = {}
    for _, name in ipairs((key or wing) and #steps > 0 and steps or known) do -- in a wing only its own
        there[name] = true
        list[#list + 1] = {name, run.dead[name]}
    end
    for _, name in ipairs(run.others) do
        if not there[name] then
            list[#list + 1] = {name, run.dead[name]}
        end
    end
    tAppendAll(list, more)
    return list
end

local SAMPLE = {{"Oggleflint", 372}, {"Taragaman the Hungerer", 700}, {"Jergosh the Invoker"}, {"Bazzalan"}}
local SAMPLE_KEY = {name = "Ragefire Chasm", level = 12, limit = 1800, passed = 1261, forces = 78.4, deaths = 3, lost = 45, affixes = {}}

-- Whether all that the game's block in the list of quests says stands here.
function ns.leadsDungeon()
    return run ~= nil and ns.isOn("dungeon") and (key and ns.db.dungeonKey or not key and ns.db.dungeonBosses) or false
end

local function start()
    local anchor = ns.anchor("dungeon", "Dungeon", 0, 0, LONG, 120)
    ns.dungeonFrame = anchor
    function anchor.home()
        return ns.clockHome()
    end
    anchor.place()
    anchor.fit()
    local panel = CreateFrame("Frame", nil, anchor.body)
    panel:SetAllPoints()
    panel:Hide()

    local name = ns.text(panel, 17, "text", "OUTLINE")
    name:SetPoint("TOPLEFT")
    local time = ns.text(panel, 17, "soft", "OUTLINE")
    time:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", 10, 0)

    local top = CreateFrame("Frame", nil, panel)
    top:SetSize(LONG, KEY_HEAD)
    top:SetPoint("TOPLEFT")
    local level = ns.text(top, 17, "lightblue", "OUTLINE")
    level:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 0, -25)
    local left = ns.text(top, 26, "text", "OUTLINE")
    left:SetPoint("BOTTOMLEFT", level, "BOTTOMRIGHT", 10, -3)
    local goal = ns.text(top, 15, "soft", "OUTLINE")
    goal:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 10, 3)
    local bar = CreateFrame("StatusBar", nil, top)
    bar:SetPoint("TOPLEFT", 0, -34)
    bar:SetSize(LONG, 3)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(unpack(ns.COLORS.text))
    bar:SetMinMaxValues(0, 1)
    local under = ns.block(bar, "dark", "BACKGROUND")
    under:SetPoint("TOPLEFT", -1, 1)
    under:SetPoint("BOTTOMRIGHT", 1, -1)
    for _, one in ipairs(GOALS) do
        local back, mark = ns.block(bar, "dark", "ARTWORK"), ns.block(bar, "text", "OVERLAY")
        mark:SetSize(2, 9)
        mark:SetPoint("CENTER", bar, "LEFT", LONG * one[1], 0)
        back:SetPoint("TOPLEFT", mark, -1, 1)
        back:SetPoint("BOTTOMRIGHT", mark, 1, -1)
    end

    -- What there is to count, each with its sign. The coins of the game are one themselves.
    local facts = CreateFrame("Frame", nil, panel)
    facts:SetSize(LONG, FACTS)
    local signs = {}
    for i, sign in ipairs({"experience", false, "all_pvp", "dots"}) do
        local fact = CreateFrame("Frame", nil, facts)
        fact:SetHeight(FACTS)
        fact.text = ns.text(fact, 15, "text", "OUTLINE")
        fact.text:SetPoint("LEFT", sign and 22 or 0, 0)
        fact.room = sign and 22 or 0
        if sign then
            local art = sign == "dots" and ns.sign(fact, sign, 18, "text") or ns.edgedPicture(fact, sign, 18)
            art:SetPoint("LEFT")
        end
        signs[i] = fact
    end
    local function say(texts)
        local x = 0
        for i, fact in ipairs(signs) do
            fact:SetShown(texts[i] ~= nil)
            if texts[i] then
                fact.text:SetText(texts[i])
                fact:SetWidth(fact.room + fact.text:GetStringWidth())
                fact:SetPoint("LEFT", x, 0)
                x = x + fact:GetWidth() + 16
            end
        end
        return math.max(x - 16, 0)
    end

    local lines = {}
    local function line(i)
        local one = lines[i]
        if not one then
            one = CreateFrame("Frame", nil, panel)
            one:SetSize(LONG, LINE)
            one.tick = ns.sign(one, "check", 16, "soft")
            one.tick:SetPoint("LEFT")
            one.dot = ns.block(one, "text")
            one.dot:SetSize(6, 6)
            one.dot:SetPoint("LEFT", 5, 0)
            ns.rounded({one.dot}, true)
            one.name = ns.text(one, 15, "text", "OUTLINE")
            one.name:SetPoint("LEFT", 22, 0)
            one.time = ns.text(one, 15, "soft", "OUTLINE")
            one.time:SetPoint("LEFT", one.name, "RIGHT", 8, 0)
            lines[i] = one
        end
        return one
    end
    local function write(i, y, text, dead, at)
        local one = line(i)
        one:SetPoint("TOPLEFT", 0, -y)
        one.tick:SetShown(dead)
        one.dot:SetShown(not dead)
        one.name:SetText(text)
        one.name:SetTextColor(unpack(ns.COLORS[dead and "soft" or "text"]))
        one.time:SetText(at and clock(at) or "")
        one:Show()
        return 22 + one.name:GetStringWidth() + (at and 8 + one.time:GetStringWidth() or 0)
    end

    local now -- what stands there, for the tooltip
    local function drawKey(one)
        local rest = one.limit - one.passed
        level:SetText("+" .. one.level)
        left:SetText(rest >= 0 and clock(rest) or "-" .. clock(-rest))
        left:SetTextColor(unpack(ns.COLORS[rest >= 0 and "text" or "them"]))
        bar:SetValue(math.max(rest, 0) / one.limit)
        local next
        for _, aim in ipairs(GOALS) do
            local still = rest - one.limit * aim[1]
            if not next and still >= 0 then
                next = one.done and aim[2] or aim[2] .. "  " .. clock(still)
            end
        end
        goal:SetText(next or one.done and rest >= 0 and "+1" or "")
        return level:GetStringWidth() + left:GetStringWidth() + goal:GetStringWidth() + 20
    end
    local function draw()
        local sample = ns.isSample("dungeon") and not run
        local waits = sample or run ~= nil
        panel:SetShown(waits)
        if anchor.waits ~= waits then
            anchor.waits = waits
            ns.updateQueue()
        end
        if not waits then
            return
        end
        local db = ns.db
        local list = sample and SAMPLE or bosses()
        local timer = db.dungeonKey and (key or sample and not ns.forever and SAMPLE_KEY) or nil
        local wide, y
        name:SetShown(not timer)
        time:SetShown(not timer)
        top:SetShown(timer ~= nil)
        if timer then
            wide, y = math.max(LONG, drawKey(timer)), KEY_HEAD
        else
            name:SetText(sample and SAMPLE_KEY.name or run.name)
            time:SetText(clock(sample and 1017 or passed()))
            wide, y = name:GetStringWidth() + time:GetStringWidth() + 10, HEAD
        end
        local xp, loot = sample and 4205 or run and run.xp or 0, sample and 3040 or run and run.loot or 0
        local across = say({not timer and db.dungeonXP and xp > 0 and BreakUpLargeNumbers(xp) or nil, not timer and db.dungeonLoot and loot > 0 and GetMoneyString(loot, true) or nil,
            timer and timer.forces and ("%s%%"):format(timer.forces) or nil, timer and timer.deaths > 0 and ("%d  +%s"):format(timer.deaths, clock(timer.lost)) or nil})
        facts:SetShown(across > 0)
        facts:SetPoint("TOPLEFT", 0, -y)
        wide, y = math.max(wide, across), y + (across > 0 and FACTS or 0)
        local used, dead = 0, 0
        for _, one in ipairs(list) do
            dead = dead + (one[2] ~= nil and 1 or 0)
        end
        -- The game shows the frames of a boss in this place: while you fight it they say more than the list.
        local left, low, across, high = ns.rectOf(anchor)
        local scale, most, taken = db.dungeonScale, MOST, nil
        if left then
            local from = low + high - y * scale
            local size = #list * LINE * scale
            taken = ns.inTheWay(left, from - size, math.max(across, LONG), size)
            local party = ns.elementFrame("party")
            local x, bottom, _, tall = ns.rectOf(party or anchor)
            if party and x and party:IsVisible() and x > left and x < left + 300 * scale and bottom + tall < from then -- its frames begin below
                most = Clamp(math.floor((from - bottom - tall - 8 - ns.queueRoom()) / (LINE * scale)), 0, MOST)
            end
        end
        if db.dungeonBosses and not taken then
            local shared = #list > most and most > 0 and (dead > 0 or most == 1)
            local room = most - (shared and 1 or 0)
            if shared then
                used = 1
                wide = math.max(wide, write(1, y, ("%d / %d"):format(dead, #list), true))
            end
            for _, one in ipairs(list) do
                if used < room + (shared and 1 or 0) and not (shared and one[2] ~= nil) then
                    used = used + 1
                    wide = math.max(wide, write(used, y + (used - 1) * LINE, one[1], one[2] ~= nil, one[2]))
                end
            end
        end
        for i = used + 1, #lines do
            lines[i]:Hide()
        end
        now = {list = list, key = timer, loot = not timer and db.dungeonLoot and loot > 0, dead = dead, name = timer and timer.name or sample and SAMPLE_KEY.name or run.name}
        wide, y = math.ceil(wide), y + used * LINE
        if anchor.wide ~= wide or anchor.high ~= y then
            anchor.wide, anchor.high = wide, y
            anchor.fit(wide, y)
            anchor.place()
            ns.updateQueue()
        end
    end

    panel:SetScript("OnEnter", function()
        if not now then
            return
        end
        GameTooltip:SetOwner(panel, "ANCHOR_BOTTOMRIGHT", 8, panel:GetHeight())
        GameTooltip:SetText(now.name, 1, 1, 1)
        if now.key then
            for _, id in ipairs(now.key.affixes) do
                GameTooltip:AddLine((C_ChallengeMode.GetAffixInfo(id)))
            end
            for _, aim in ipairs(GOALS) do
                GameTooltip:AddDoubleLine(aim[2] .. " within", clock(now.key.limit * (1 - aim[1])))
            end
            GameTooltip:AddDoubleLine("+1 within", clock(now.key.limit))
        end
        if #now.list > 0 then
            GameTooltip:AddDoubleLine("Bosses", ("%d / %d"):format(now.dead, #now.list))
        end
        for _, one in ipairs(#now.list > MOST and now.list or {}) do
            GameTooltip:AddDoubleLine(one[1], one[2] and clock(one[2]) or one[2] == false and "Dead" or "")
        end
        if now.loot then
            GameTooltip:AddDoubleLine("Loot", "What a merchant pays")
        end
        GameTooltip:Show()
    end)
    panel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel:SetMouseClickEnabled(false)

    -- The list of quests without the game's block for the dungeon: what comes after it moves up.
    local function tidy()
        local all, block, first = ObjectiveTrackerFrame, ScenarioObjectiveTracker, nil
        if not ns.leadsDungeon() then
            if block.away then
                block.away = nil
                block:SetShown(block:GetContentsHeight() > 0)
            end
            return
        end
        block.away = true
        block:Hide()
        for _, list in ipairs(all.modules or {}) do
            first = first or list ~= block and list:GetContentsHeight() > 0 and list or nil
        end
        if first then
            first:SetPoint("TOP", all, "TOP", 0, -all.topModulePadding)
        end
        if ns.oneHeadline then
            ns.oneHeadline()
        end
    end
    local listed = not ns.forever and ScenarioObjectiveTracker and ObjectiveTrackerFrame.UpdateHeaderPosition
    if listed then
        hooksecurefunc(ObjectiveTrackerFrame, "UpdateHeaderPosition", tidy)
    end

    local had
    local function update()
        if run then
            run.seen = _G.time()
            readKey()
        end
        draw()
        if listed and had ~= ns.leadsDungeon() then
            had = ns.leadsDungeon()
            tidy()
        end
    end

    -- XP over a new level, money and what a merchant pays for the loot.
    local xp, most, money = UnitXP("player"), UnitXPMax("player"), GetMoney()
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "BOSS_KILL", "PLAYER_XP_UPDATE", "PLAYER_MONEY", "CHAT_MSG_LOOT", "CHAT_MSG_SYSTEM"}) do
        events:RegisterEvent(event)
    end
    if not ns.forever then
        events:RegisterEvent("CHALLENGE_MODE_START")
        events:RegisterEvent("SCENARIO_CRITERIA_UPDATE")
    end
    events:SetScript("OnEvent", function(_, event, one, two)
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            local before = run
            open()
            if run and (run ~= before or event == "PLAYER_ENTERING_WORLD") then
                run.entered = _G.time()
            end
        elseif event == "PLAYER_XP_UPDATE" then
            local new, all = UnitXP("player"), UnitXPMax("player")
            if run then
                run.xp = run.xp + (all ~= most and most - xp + new or math.max(new - xp, 0))
            end
            xp, most = new, all
            return
        elseif event == "PLAYER_MONEY" then
            local new = GetMoney()
            if run and new > money and not (MerchantFrame and MerchantFrame:IsShown()) then
                run.loot = run.loot + new - money
            end
            money = new
            return
        elseif event == "CHAT_MSG_SYSTEM" then
            local text = readable(one)
            local last = SlideUIProfiles.dungeons and SlideUIProfiles.dungeons[UnitGUID("player")]
            if text and last and not run and text == INSTANCE_RESET_SUCCESS:format(last.name) then
                SlideUIProfiles.dungeons[UnitGUID("player")] = nil
            end
            return
        elseif not run then
            return
        elseif event == "CHAT_MSG_LOOT" then
            local text = readable(one)
            local item = text and ns.isOwnLoot(text) and text:match("|Hitem:[^|]+|h[^|]*|h")
            local link = item and item:match("|H(item:[^|]+)|h")
            local count = item and tonumber(text:match("|h|r%s*x(%d+)")) or 1
            if link and C_Item.DoesItemExistByID(link) then
                local visit = run
                Item:CreateFromItemLink(link):ContinueOnItemLoad(function()
                    visit.loot = visit.loot + (select(11, C_Item.GetItemInfo(link)) or 0) * count
                end)
            end
            return
        elseif event == "BOSS_KILL" then
            local boss = readable(two)
            if boss then
                kill(boss, passed())
                if not tContains(run.others, boss) then
                    table.insert(run.others, boss)
                end
            end
        elseif event == "CHALLENGE_MODE_START" then
            key = nil
            run.dead, run.others, run.began = {}, {}, _G.time()
        end
        update()
    end)
    open()
    ns.every(1, update)
    ns.frameGroups.dungeon = {update = update}
    update()
end

ns.module({key = "dungeon", name = "Dungeons", label = "Dungeon info", text = ns.forever and "Your time in a dungeon, the loot and its bosses, below FPS and ping." or "Your time in a dungeon, its bosses and the Mythic+ timer, below FPS and ping.",
    switches = {"dungeon"}, start = start, page = function(on)
    ns.kit.toggle(on, "dungeonBosses", "Bosses", ns.forever and "All of them, and when each one died." or "All of them, and when each one died. Off: the game's list among your quests.")
    ns.kit.toggle(on, "dungeonXP", "XP", "What you got in this dungeon.")
    ns.kit.toggle(on, "dungeonLoot", "Loot value", "The gold you found, and what a merchant pays for your loot.")
    if not ns.forever then
        ns.kit.toggle(on, "dungeonKey", "Mythic+ timer", "Time left, enemy forces and deaths. Off: the game's timer in the quest list.")
    end
end})
