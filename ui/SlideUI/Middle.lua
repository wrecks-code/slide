-- The middle of the screen: countdown with who is ready, dampening with the time until Shadow Sight, crowd control on you, your cast bar and cooldowns.
local _, ns = ...
local readable = ns.readable
local EYES, EYES_AFTER = 34709, 93 -- seconds from the start of a round
local DAMPENING = 110310
local updates = {}

function ns.updateMiddle()
    for _, update in ipairs(updates) do
        xpcall(update, geterrorhandler())
    end
end

local function newAnchor(...)
    local anchor = ns.anchor(...)
    anchor.place()
    anchor.fit()
    return anchor
end

-- The first of the game's own lines at the top that fits: "2/4 Players Ready", "Round: 3/6", "Wins: 1", "Time Remaining: 04:42".
local function topLine(pattern)
    for _, widget in pairs(UIWidgetTopCenterContainerFrame.widgetFrames or {}) do
        local text = widget.Text and widget.Text.GetText and readable(widget.Text:GetText())
        local one, two = (text or ""):match(pattern)
        if one then
            return tonumber(one), tonumber(two)
        end
    end
end
ns.topLine = topLine

-- Until the gates open or a pull: the time over a line that runs out, then the last ten seconds in large numbers. In the waiting
-- room who is ready stands below it, in the same element. For the gates the number slides into the middle of the screen at the end:
-- first what stands below it fades, then it moves. While "Select enemy healer" is open, which is in its way, it stays at the top. Where the
-- number was, crossed swords flash up as the gates open. The game's own runs on unseen, for its sounds, and is there again whenever
-- it keeps the time to itself.
local LONG = 160
local SLIDE, MOVE = 5, 0.45 -- seconds: when it slides, and how long that takes
local MIDDLE, LARGE = 72, 1.6 -- above your character, and how much larger it is there
local GO, LAND, LEAVE = 1.1, 0.16, 0.4 -- the swords in seconds: all of it, how they come in and how they go
local waiting -- the element, once it is there
local function startCountdown()
    local anchor = newAnchor("countdown", "Countdown", 0, 339, 200, 92, true)
    waiting = anchor
    local bar = CreateFrame("Frame", nil, anchor.body)
    bar:SetSize(LONG, 34)
    bar:SetPoint("TOP")
    bar.fill = CreateFrame("StatusBar", nil, bar)
    bar.fill:SetPoint("BOTTOMLEFT", 0, 1)
    bar.fill:SetSize(LONG, 3)
    bar.fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar.fill:SetStatusBarColor(unpack(ns.COLORS.text))
    bar.fill:SetMinMaxValues(0, 1)
    local under = ns.block(bar, "dark", "BACKGROUND")
    under:SetPoint("TOPLEFT", bar.fill, -1, 1)
    under:SetPoint("BOTTOMRIGHT", bar.fill, 1, -1)
    local clock = ns.text(bar, 24, "text", "OUTLINE")
    clock:SetPoint("TOP")
    local big = CreateFrame("Frame", nil, anchor.body)
    big:SetSize(1, 1)
    big:SetPoint("CENTER", bar, 0, 2)
    local number = ns.text(big, 40, "text", "OUTLINE") -- a third larger as it comes, still clear of what is above and below
    number:SetPoint("CENTER")
    local go = CreateFrame("Frame", nil, big)
    go:SetSize(1, 1)
    go:SetPoint("CENTER")
    for _, off in ipairs({{-1.5, 0}, {1.5, 0}, {0, -1.5}, {0, 1.5}}) do -- a dark line around, as the number has
        local edge = ns.sign(go, "all_pvp", 40, "dark")
        edge:SetDrawLayer("BACKGROUND")
        edge:SetPoint("CENTER", off[1], off[2])
    end
    ns.picture(go, "all_pvp", 40):SetPoint("CENTER")
    go:Hide()
    local kinds = Enum.StartTimerType
    ns.isCounting = function() return anchor.body:IsVisible() and (bar:IsVisible() or big:IsVisible()) end
    local running = {} -- [type] = {ends, total}
    local opened -- when the gates opened
    local driver = CreateFrame("Frame")
    local way, before, since = 0, 0, nil -- from the top, 0, to the middle, 1; the frame before; when the way became free

    local function place(now, left, gates)
        local asked = ns.healerWindow and ns.healerWindow:IsShown()
        local free = gates and left > 0 and left <= SLIDE + ns.FADE and not asked
        since = free and (since or now) or nil
        if free or left > SLIDE + ns.FADE then
            for _, one in ipairs(anchor.below or {}) do
                ns.glide(one, free and 0 or 1)
            end
        end
        local step = math.min(now - before, 0.1) / MOVE
        before = now
        if left <= 0 or left > SLIDE + ns.FADE then
            way = 0
        elseif since and now - since >= ns.FADE then
            way = math.min(way + step, 1)
        elseif not free then
            way = math.max(way - step, 0)
        end
        local eased = way * way * (3 - 2 * way)
        big:SetScale((1 + (LARGE - 1) * eased) * (1 + 0.3 * math.max(0, 1 - (math.ceil(left) - left) / 0.15)))
        big:ClearAllPoints()
        if way == 0 then
            big:SetPoint("CENTER", bar, 0, 2)
        else
            local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local x, y = bar:GetCenter()
            local middle, height = UIParent:GetCenter()
            x, y = (x * scale - middle) * (1 - eased), (y * scale - height) * (1 - eased) + MIDDLE * eased
            scale = scale * big:GetScale()
            big:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
        end
    end

    local function update()
        local now, ends, total, gates = GetTime(), nil, nil, false
        for kind, timer in pairs(running) do
            if timer.ends <= now then
                running[kind] = nil
                opened = kind == kinds.PvPBeginTimer and now - timer.ends < 1 and timer.ends or opened
            elseif not ends or timer.ends < ends then
                ends, total, gates = timer.ends, timer.total, kind == kinds.PvPBeginTimer
            end
        end
        local gone = opened and not ends and now - opened
        if gone and gone >= GO then
            opened, gone = nil, nil
        end
        driver:SetShown(ends ~= nil or gone ~= nil)
        go:SetShown(gone ~= nil)
        number:SetShown(gone == nil)
        if gone then
            local come, leave = math.min(1, gone / LAND), math.max(0, (gone - GO + LEAVE) / LEAVE)
            go:SetAlpha(come * (1 - leave))
            go:SetScale(1 + 0.8 * (1 - come) ^ 2 + 0.15 * leave)
            bar:Hide()
            big:Show()
            big:SetScale(1 + (LARGE - 1) * way)
            return
        end
        if ns.isSample("countdown") then
            ends, total = now + 27, 60
        end
        local left = ends and ends - now or 0
        bar:SetShown(left > 10)
        big:SetShown(left > 0 and left <= 10)
        local seconds = math.ceil(left)
        if left > 10 then
            bar.fill:SetValue(left / math.max(total, left))
            clock:SetFormattedText("%d:%02d", seconds / 60, seconds % 60)
        elseif left > 0 then
            number:SetText(seconds)
        end
        place(now, left, gates)
    end
    driver:SetScript("OnUpdate", update)

    local function stop(kind) -- the game may say so a moment before the number is through
        local last = running[kind]
        opened = kind == kinds.PvPBeginTimer and last and last.ends - GetTime() < 1 and GetTime() or opened
        running[kind] = nil
    end
    local function begin(kind, left, total)
        kind, left, total = readable(kind), readable(left), readable(total)
        local known = kind and left and total
        TimerTracker:SetAlpha(known and 0 or 1)
        if known then
            stop(kind)
            opened = left <= 0 and opened or nil
            running[kind] = left > 0 and {ends = GetTime() + left, total = total} or nil
        else
            wipe(running)
        end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"START_TIMER", "START_PLAYER_COUNTDOWN", "CANCEL_PLAYER_COUNTDOWN", "STOP_TIMER_OF_TYPE", "PLAYER_ENTERING_WORLD"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, first, second, third)
        if event == "START_TIMER" then
            begin(first, second, third)
        elseif event == "START_PLAYER_COUNTDOWN" then
            begin(kinds.PlayerCountdown, second, third)
        elseif event == "CANCEL_PLAYER_COUNTDOWN" then
            running[kinds.PlayerCountdown] = nil
        elseif event == "STOP_TIMER_OF_TYPE" then
            stop(first)
        else
            running[kinds.PvPBeginTimer], opened = nil, nil
        end
        update()
    end)
    updates[#updates + 1] = update
    update()
end

-- What the own kick did, shown on the icon of that enemy, on the frame and the nameplate: locked out with the seconds left,
-- or missed. Never as text. The game may keep to itself who stopped a cast, then it is yours when it ends right then.
local KICK_WAIT, KICK_LATE, MISS_SHOWN, LOCKED, RECENT = 0.4, 1, 1.4, 3, 0.6 -- seconds
local ENEMIES = {"arena1", "arena2", "arena3", "target"}
local lockouts = {} -- [unit] = {texture, start, seconds, missed}

function ns.lockoutOf(unit)
    local lock = lockouts[unit]
    return lock and GetTime() < lock.start + lock.seconds and lock or nil
end

local watching = false
function ns.watchKicks() -- for enemy frames and for the icons in the middle, whichever is on
    if watching then
        return
    end
    watching = true
    local kicks = ns.spells("kicks")
    local pressed, landed, stopped, stoppedUnit = 0, true, 0, nil
    local kick, locked, aimed = nil, LOCKED, nil
    local ended = {} -- [unit] = when the last cast ended

    local function mark(unit, seconds, missed)
        lockouts[unit] = {texture = C_Spell.GetSpellTexture(kick), start = missed and GetTime() or pressed, seconds = seconds, missed = missed}
        if ns.drawLockouts then
            ns.drawLockouts()
        end
    end
    local function fits(unit) -- in arenas everybody has a number, elsewhere there is only the target
        return (unit ~= "target") == (select(2, IsInInstance()) == "arena")
    end
    local function hit(unit)
        landed, ns.kickedAt = true, GetTime()
        if fits(unit) then
            mark(unit, locked)
        end
    end
    -- The game doesn't tell whom a kick went at. It is the one named with it, else the only one who was casting.
    local function victim(name)
        local found, casting = nil, 0
        for _, unit in ipairs(ENEMIES) do
            if fits(unit) and readable(UnitExists(unit)) then
                if name and ns.nameKey(ns.fullName(unit)) == ns.nameKey(name) then
                    return unit
                elseif type((ns.castOf(unit))) ~= "nil" or ended[unit] and GetTime() - ended[unit] < RECENT then
                    found, casting = unit, casting + 1
                end
            end
        end
        return casting == 1 and found or nil
    end

    local function mine(by)
        if type(by) == "nil" then
            return false
        end
        by = readable(by)
        return not by or by == UnitGUID("player") or by == UnitGUID("pet")
    end
    local function onStop(unit, event, fourth, fifth)
        local by = fourth
        if event == "UNIT_SPELLCAST_EMPOWER_STOP" then
            by = fifth
        end
        if not mine(by) then
            return
        end
        stopped, stoppedUnit = GetTime(), unit
        if stopped - pressed < KICK_LATE then
            hit(unit)
        end
    end
    for _, unit in ipairs(ENEMIES) do -- one frame each, as the event may hide its unit
        local enemy = CreateFrame("Frame")
        for _, event in ipairs({"STOP", "INTERRUPTED", "CHANNEL_STOP", "EMPOWER_STOP"}) do
            enemy:RegisterUnitEvent("UNIT_SPELLCAST_" .. event, unit)
        end
        enemy:SetScript("OnEvent", function(_, event, _, _, _, fourth, fifth)
            ended[unit] = GetTime()
            if event ~= "UNIT_SPELLCAST_STOP" then
                onStop(unit, event, fourth, fifth)
            end
        end)
    end
    local own = CreateFrame("Frame")
    own:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
    own:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
    own:SetScript("OnEvent", function(_, event, _, second, third, fourth)
        if event == "UNIT_SPELLCAST_SENT" then
            aimed = kicks[readable(fourth) or 0] and readable(second) or nil
            return
        end
        local spell = readable(third)
        if not spell or not kicks[spell] then
            return
        end
        kick, pressed = spell, GetTime()
        locked = tonumber((readable(C_Spell.GetSpellDescription(spell)) or ""):match("for ([%d%.]+) sec")) or LOCKED
        landed = pressed - stopped < 0.3
        if landed then
            hit(stoppedUnit)
            return
        end
        local this, unit = pressed, victim(aimed ~= "" and aimed or nil)
        C_Timer.After(KICK_WAIT, function()
            if pressed == this and not landed and unit then
                mark(unit, MISS_SHOWN, true)
            end
        end)
    end)
end

-- One line at the top edge, as plain as the FPS: no panel and no boxes, only texts and signs with a dark outline. In the middle,
-- always in the same place, the rounds of Solo Shuffle: a tick is won, a cross lost, the one with the white line is running or
-- comes next. On the left of them the dampening, on the right the time until Shadow Sight, each only while there is something to
-- say. The game says only the wins. The losses are the other rounds that are over: all before this one, and this one too from its
-- end until the game counts on, seven seconds later.
local COUNTED = 1 -- seconds after the end of a round until its win is counted
local LATE = 3 -- seconds the game may take to set the dampening back
local CLEAR = "0.15"
local HIGH, FIELD, STEP, ROUNDS, PART, GAP = 30, 18, 23, 152, 55, 36 -- PART: an icon and its number, GAP: from there to the rounds

-- Which of the rounds were won, in their order. After a reload it is read back, and what nobody saw counts as won first.
function ns.shuffleResults(list, over, wins)
    for i = #list, over + 1, -1 do
        list[i] = nil
    end
    local won = 0
    for _, result in ipairs(list) do
        won = won + (result and 1 or 0)
    end
    if won > wins then -- from another match
        wipe(list)
        won = 0
    end
    for i = #list + 1, over do
        list[i] = won < wins
        won = won + (list[i] and 1 or 0)
    end
    for i = #list, 1, -1 do -- a win that was counted late
        if won < wins and not list[i] then
            list[i], won = true, won + 1
        end
    end
    return list
end

-- The game's line leaves out a win in the last round. The scoreboard has it, and may be read once the match is over.
local function winsOnBoard()
    local info = readable(C_PvP.GetScoreInfoByPlayerGuid(UnitGUID("player")))
    local stats = info and readable(info.stats)
    return stats and stats[1] and readable(stats[1].pvpStatValue) or 0
end

-- A sign with the dark outline that texts have.
local function outlined(field, key, size, color)
    local all = {ns.sign(field, key, size, color)}
    all[1]:SetPoint("CENTER")
    for _, off in ipairs({{-1, 0}, {1, 0}, {0, -1}, {0, 1}}) do
        local dark = ns.sign(field, key, size, "dark")
        dark:SetDrawLayer("ARTWORK")
        dark:SetPoint("CENTER", unpack(off))
        all[#all + 1] = dark
    end
    all[1]:SetDrawLayer("OVERLAY")
    return function(on)
        for _, part in ipairs(all) do
            part:SetShown(on)
        end
    end
end

local function newField(parent, number)
    local field = CreateFrame("Frame", nil, parent)
    field:SetSize(FIELD, FIELD)
    field.number = ns.text(field, 16, "soft", "OUTLINE")
    field.number:SetPoint("CENTER")
    field.number:SetText(number)
    field.line = ns.block(field, "text", "OVERLAY")
    field.line:SetSize(FIELD - 4, 2)
    field.line:SetPoint("BOTTOM", 0, -4)
    local under = ns.block(field, "dark", "ARTWORK")
    under:SetPoint("TOPLEFT", field.line, -1, 1)
    under:SetPoint("BOTTOMRIGHT", field.line, 1, -1)
    local won, lost = outlined(field, "check", FIELD, "us"), outlined(field, "close", FIELD, "them")
    function field.draw(state)
        field.state = state
        field.number:SetShown(state == "now" or state == "later")
        field.number:SetTextColor(unpack(ns.COLORS[state == "now" and "text" or "soft"]))
        field.line:SetShown(state == "now")
        under:SetShown(state == "now")
        won(state == "won")
        lost(state == "lost")
    end
    return field
end

local function startTop()
    local anchor = newAnchor("shuffle", "Round score", 0, 450, ROUNDS + 2 * (PART + GAP), HIGH, true) -- on the line of the FPS
    anchor:SetFrameStrata("MEDIUM") -- nameplates run through here
    -- A click opens the scoreboard, as the eye at the minimap does.
    local panel = CreateFrame("Button", nil, anchor.body)
    panel:SetHeight(HIGH)
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(ROUNDS, HIGH)
    row:SetPoint("CENTER", anchor.body)
    local fields = {}
    for i = 1, 6 do
        fields[i] = newField(row, i)
        fields[i]:SetPoint("CENTER", (i - 3.5) * STEP, 0)
    end
    local function newPart(spell)
        local icon = ns.flatIcon(panel, 18)
        icon.cooldown:Hide()
        icon.art:SetTexture(C_Spell.GetSpellTexture(spell))
        return icon, ns.text(panel, 16, "text", "OUTLINE")
    end
    local weak, percent = newPart(DAMPENING)
    weak:SetPoint("LEFT", panel)
    percent:SetPoint("LEFT", weak, "RIGHT", 5, 0)
    local eyes, clock = newPart(EYES)
    eyes:SetPoint("RIGHT", panel)
    clock:SetPoint("RIGHT", eyes, "LEFT", -5, 0)

    local settling -- the dampening isn't known yet, and what stands beside it waits for it: one after the other would jump
    local began, last, old -- last: the dampening just shown, old: that of the round before, until the game has a new one
    local function dampening()
        local now = readable(C_Commentator.GetDampeningPercent()) or 0
        settling = old and began and now >= old and GetTime() - began < LATE
        if settling then
            return 0
        end
        old, last = nil, now
        return now
    end

    -- Plates of enemies far away stop below this line. The game measures it as a share of the screen.
    local function keepClear()
        local now = tonumber(C_CVar.GetCVar("nameplateTopInset") or "")
        if select(2, IsInInstance()) == "arena" and not ns.wasTopInset then
            -- Seen in recordings: some plates stand up here all the same. Kept for reading after the match, see SUITE.md.
            ns.wasTopInset = C_CVar.GetCVar("nameplateTopInset") or "none"
            SlideUIProfiles.topInset = {was = ns.wasTopInset}
        end
        if InCombatLockdown() or not now or now < 0 or now >= 1 then
            return
        elseif select(2, IsInInstance()) == "arena" then
            ns.setCVar("match", "nameplateTopInset", CLEAR)
            if SlideUIProfiles.topInset then
                SlideUIProfiles.topInset.now = C_CVar.GetCVar("nameplateTopInset")
            end
        else
            ns.restoreCVars("match", "nameplateTopInset")
        end
    end

    local fought, ended -- the last round seen running, and when it was over
    local words -- what the mouse says about the rounds, nil without any
    local function score(sample)
        local round, wins, over, results = 5, 3, 4, {true, false, true, true}
        if not sample then
            round = nil
            if C_PvP.IsSoloShuffle() then
                round = topLine("^%D+(%d+)%s*/%s*(%d+)%s*$")
                wins = topLine("^%D+%s(%d+)%s*$") or 0 -- the game leaves the line out before the first win
            end
            local state = readable(C_PvP.GetActiveMatchState()) or 0
            if round and state == Enum.PvPMatchState.Complete then
                wins = math.max(wins, winsOnBoard())
            end
            if not round or state == Enum.PvPMatchState.Engaged then
                fought = round
            end
            local done = round and state ~= Enum.PvPMatchState.Engaged and (fought == round or state >= Enum.PvPMatchState.PostRound)
            ended = done and (ended or GetTime()) or nil
            if done and GetTime() - ended < COUNTED then
                return
            end
            over = round and (done and round or round - 1)
            if round then
                SlideUIProfiles.shuffle = ns.shuffleResults(SlideUIProfiles.shuffle or {}, over, wins)
                results = SlideUIProfiles.shuffle
            end
        end
        if not round then
            words = nil
            return
        end
        for i, field in ipairs(fields) do
            local state = i == over + 1 and "now" or i > over and "later" or results[i] and "won" or "lost"
            if field.state ~= state then
                field.draw(state)
            end
        end
        words = ("Round %d of 6: %d won, %d lost"):format(math.min(over + 1, 6), wins, math.max(over - wins, 0))
    end

    local damp, left = 0, 0
    local function update()
        local sample = ns.isSample("shuffle")
        local fighting = select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged
        damp = sample and 20 or fighting and dampening() or 0
        left = sample and 48 or fighting and began and not settling and math.max(began + EYES_AFTER - GetTime(), 0) or 0
        score(sample)
        local less, soon, rounds = damp > 0, left > 0, words ~= nil
        local side = PART + (rounds and GAP or less and soon and GAP / 2 or 0)
        local before, after = less and side or 0, soon and side or 0
        panel:SetShown(less or soon or rounds)
        panel:EnableMouse(not sample and not ns.isUnlocked())
        panel:SetWidth(math.max(before + after + (rounds and ROUNDS or 0), 1))
        panel:SetPoint("LEFT", anchor.body, "CENTER", rounds and -ROUNDS / 2 - before or -(before + after) / 2, 0)
        row:SetShown(rounds)
        weak:SetShown(less)
        percent:SetShown(less)
        if less then
            percent:SetText(damp .. "%")
        end
        eyes:SetShown(soon)
        clock:SetShown(soon)
        if soon then
            clock:SetText(("%d:%02d"):format(left / 60, left % 60))
        end
    end

    panel:SetScript("OnClick", function() TogglePVPScoreboardOrResults() end)
    panel:SetScript("OnEnter", function()
        GameTooltip:SetOwner(panel, "ANCHOR_BOTTOM", 0, -4)
        GameTooltip:SetText(words or "Arena", 1, 1, 1)
        if damp > 0 then
            GameTooltip:AddLine(("Dampening: healing is %d%% weaker."):format(damp), 1, 1, 1)
        end
        if left > 0 then
            GameTooltip:AddLine(("Shadow Sight appears in %d:%02d."):format(left / 60, left % 60), 1, 1, 1)
        end
        GameTooltip:AddLine("Click for the scoreboard.", unpack(ns.COLORS.soft))
        GameTooltip:Show()
    end)
    panel:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local events = CreateFrame("Frame")
    events:RegisterEvent("PVP_MATCH_STATE_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent", function(_, event)
        -- Entering or reloading in the middle of a round leaves the start unknown.
        local fighting = readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged
        if event == "PLAYER_ENTERING_WORLD" or not fighting then
            began = nil
            last, old = nil, event ~= "PLAYER_ENTERING_WORLD" and (last or old) or nil
        elseif not began then
            began = GetTime()
        end
        keepClear()
        update()
    end)
    C_Timer.NewTicker(0.5, update)
    updates[#updates + 1] = update
    update()
end

-- The waiting room: the tick of the won rounds above for everybody who has pulled the lever, a question mark for who hasn't, and one line in gold for what is
-- missing: your own pull, else mates. The game doesn't say who did, so it was you when the number rises right after your click
-- on an object.
local TICK = 20
local function startReady()
    local row = CreateFrame("Frame", nil, waiting.body)
    row:SetHeight(TICK)
    row:SetPoint("TOP", 0, -46)
    local word = ns.text(row, 16, "text", "OUTLINE")
    word:SetPoint("LEFT")
    word:SetText("Ready")
    local places = {}
    local function newPlace(i)
        local place = CreateFrame("Frame", nil, row)
        place:SetSize(TICK, TICK)
        place:SetPoint("LEFT", word, "RIGHT", 8 + (i - 1) * TICK, 0)
        local tick, open = outlined(place, "check", TICK, "us"), ns.openSign(place, 16)
        function place.draw(on)
            place.on = on
            tick(on)
            open:SetShown(not on)
        end
        places[i] = place
        return place
    end
    local lever = ns.text(waiting.body, 16, "gold", "OUTLINE")
    lever:SetPoint("BOTTOM")
    waiting.below = {row, lever}
    local pulled, clicked, last = false, 0, nil

    local function update()
        local sample = ns.isSample("countdown")
        local count, total
        if sample then
            count, total = 2, 6
        elseif select(2, IsInInstance()) == "arena" then
            count, total = topLine("^%s*(%d+)%s*/%s*(%d+)")
        end
        if not sample then
            if not count then
                pulled = false
            elseif last and count ~= last and GetTime() - clicked < 1.5 then
                pulled = count > last
            end
            last = count
        end
        if not count then -- the next time it is there from the start
            ns.glide(row, 1)
            ns.glide(lever, 1)
        end
        row:SetShown(count ~= nil)
        row:SetWidth(word:GetStringWidth() + 8 + (total or 0) * TICK)
        for i = 1, math.max(total or 0, #places) do
            local place = places[i] or newPlace(i)
            place:SetShown(i <= (total or 0))
            place.draw(i <= (count or 0))
        end
        local size, here = total and math.ceil(total / 2) or 0, math.max(GetNumGroupMembers(), 1)
        local yours = count ~= nil and count < total and (sample or not pulled)
        lever:SetShown(yours or not sample and here < size) -- the game may start without somebody
        lever:SetText(yours and "Pull the lever" or ("Your team: %d of %d"):format(here, size))
    end

    local events = CreateFrame("Frame")
    events:RegisterEvent("GLOBAL_MOUSE_DOWN")
    events:SetScript("OnEvent", function()
        if last then
            local under = C_TooltipInfo.GetWorldCursor()
            if under and readable(under.type) == Enum.TooltipDataType.Object then
                clicked = GetTime()
            end
        end
    end)
    C_Timer.NewTicker(0.25, update)
    updates[#updates + 1] = update
    update()
end

local function startControl()
    local anchor = newAnchor("control", "Crowd control on you", 0, -20, 64, 84)
    local icon = ns.flatIcon(anchor.body, 64)
    icon:SetPoint("TOP")
    local kind = ns.text(anchor.body, 16, "text", "OUTLINE")
    kind:SetPoint("TOP", icon, "BOTTOM", 0, -4)

    local function update()
        if ns.isSample("control") then
            icon.art:SetTexture(C_Spell.GetSpellTexture(408))
            icon.cooldown:SetCooldown(GetTime(), 6)
            kind:SetText("Stunned")
            kind:SetShown(ns.db.controlWord)
            anchor.body:Show()
            return
        end
        local count = readable(C_LossOfControl.GetActiveLossOfControlDataCount()) or 0
        local data = count > 0 and C_LossOfControl.GetActiveLossOfControlData(1)
        -- Most roots leave you able to act. What it is may be secret, then it shows: better a root too many than a stun missed.
        local show = data and readable(data.displayType) ~= 0 and (ns.db.controlRoots or readable(data.locType) ~= "ROOT")
        anchor.body:SetShown(show == true)
        if show then
            icon.art:SetTexture(data.iconTexture)
            kind:SetText(data.displayText)
            kind:SetShown(ns.db.controlWord)
            local duration = C_LossOfControl.GetActiveLossOfControlDuration("player", 1)
            if duration then
                icon.cooldown:SetCooldownFromDurationObject(duration)
            else
                icon.cooldown:Clear()
            end
        end
    end

    LossOfControlFrame:UnregisterAllEvents()
    LossOfControlFrame:Hide()
    local events = CreateFrame("Frame")
    events:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player")
    events:RegisterUnitEvent("LOSS_OF_CONTROL_UPDATE", "player")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    local before = 0
    events:SetScript("OnEvent", function(_, event)
        update()
        -- What it is stays secret in arenas, that it begins doesn't. One that follows right after another stays quiet.
        local count = readable(C_LossOfControl.GetActiveLossOfControlDataCount()) or 0
        if event == "LOSS_OF_CONTROL_ADDED" and before == 0 and count > 0 then
            ns.play(ns.db.controlSound)
        end
        before = count
    end)
    updates[#updates + 1] = update
    update()
end

-- Feign Death, breath and exhaustion: a thin bar above the cast bar instead of the game's.
local TIMERS = {FEIGNDEATH = "Ability_Rogue_FeignDeath", BREATH = "Spell_Shadow_DemonBreath", EXHAUSTION = "Spell_Nature_Sleep"}
local THIN = 14
local function newTimer(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(THIN)
    local icon = ns.flatIcon(frame, THIN)
    icon:SetPoint("LEFT")
    icon.cooldown:Hide()
    local bar = ns.bar(frame, 100, THIN)
    bar:SetPoint("LEFT", icon, "RIGHT", ns.px(frame, 3), 0)
    bar:SetPoint("RIGHT")
    bar.veil:Hide()
    bar.fill:SetStatusBarColor(0.45, 0.47, 0.51)
    local over = CreateFrame("Frame", nil, bar.fill)
    over:SetAllPoints()
    local clock = ns.text(over, 10, "text", "OUTLINE")
    clock:SetPoint("RIGHT", -6, 0)
    local running = {} -- [name] = milliseconds when it is full

    -- What ends first counts.
    local function draw()
        local first, least
        for name in pairs(running) do
            local left = GetMirrorTimerProgress(name) or 0
            if not least or left < least then
                first, least = name, left
            end
        end
        frame:SetShown(first ~= nil)
        if first then
            local left = math.max(least / 1000, 0)
            icon.art:SetTexture("Interface\\Icons\\" .. (TIMERS[first] or TIMERS.EXHAUSTION))
            bar.fill:SetMinMaxValues(0, running[first] / 1000)
            bar.fill:SetValue(left)
            clock:SetText(left >= 60 and ("%d:%02d"):format(left / 60, left % 60) or ("%d"):format(left))
        end
    end
    frame:SetScript("OnUpdate", draw)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("MIRROR_TIMER_START")
    events:RegisterEvent("MIRROR_TIMER_STOP")
    events:SetScript("OnEvent", function(_, event, name, _, most)
        if event == "MIRROR_TIMER_START" then
            running[name] = most
        elseif event == "MIRROR_TIMER_STOP" then
            running[name] = nil
        else
            wipe(running)
            for i = 1, 3 do
                local known, _, full = GetMirrorTimerInfo(i)
                if known and known ~= "UNKNOWN" then
                    running[known] = full
                end
            end
        end
        draw()
    end)
    MirrorTimerContainer:UnregisterAllEvents()
    MirrorTimerContainer:Hide()
    draw()
    return frame
end

local function startCast()
    local width, height = ns.db.castLong, ns.db.castHigh
    local anchor = newAnchor("cast", "Cast bar", 0, -209, width, height)
    local bar = ns.castBar(anchor.body, width, height)
    bar:SetPoint("CENTER")
    bar.color = ns.COLORS.us
    bar.bar.fill:SetStatusBarColor(unpack(bar.color))
    -- The seconds left, and the end of the bar the server is already through with: from there on nothing can stop the spell.
    local over = CreateFrame("Frame", nil, bar.bar.fill)
    over:SetAllPoints()
    local clock = ns.text(over, 13, "text", "OUTLINE")
    clock:SetPoint("RIGHT", -6, 0)
    local late = over:CreateTexture(nil, "ARTWORK")
    late:SetColorTexture(1, 1, 1, 0.35)
    late:SetPoint("TOPRIGHT")
    late:SetPoint("BOTTOMRIGHT")
    local function drawLate(part)
        late:SetShown(part ~= nil and ns.db.castLate)
        if part then
            late:SetWidth(math.max(1, math.min(part, 0.5) * bar.bar.fill:GetWidth()))
        end
    end
    local function drawLatency()
        local starts, ends = select(4, UnitCastingInfo("player"))
        starts, ends = readable(starts), readable(ends)
        local _, _, _, world = GetNetStats()
        drawLate(starts and ends and ends > starts and world > 0 and world / (ends - starts) or nil)
    end
    -- Several of the same recipe one after the other: which one it is, a line below for all of them, and the time until the last.
    local total, recipe, each = 0, nil, 0
    local count = ns.text(over, 13, "text", "OUTLINE")
    count:SetPoint("LEFT", 6, 0)
    local all = over:CreateTexture(nil, "ARTWORK", nil, 3)
    all:SetColorTexture(1, 1, 1)
    all:SetPoint("BOTTOMLEFT")
    local function left()
        return total > 1 and math.min(C_TradeSkillUI.GetRemainingRecasts(), total - 1) or 0
    end
    local function drawBatch(done, of)
        count:SetShown(of ~= nil)
        all:SetShown(of ~= nil)
        if of then
            count:SetText(done .. " / " .. of)
            all:SetSize(math.max(1, bar.bar.fill:GetWidth() * done / of), 2)
        end
        bar.timed = ns.db.castTime or of ~= nil
        bar:Fit(ns.db.castHigh, ns.db.castLong)
    end
    local function noteBatch()
        local _, _, _, starts, ends, crafts, _, _, spell = UnitCastingInfo("player")
        crafts, spell, starts, ends = readable(crafts), readable(spell), readable(starts), readable(ends)
        if ns.db.castBatch == "off" or not (crafts and spell and starts and ends) then
            total = spell and 0 or total
            drawBatch()
            return
        end
        local rest = C_TradeSkillUI.GetRemainingRecasts()
        total = spell == recipe and math.max(total, rest + 1) or rest + 1
        recipe, each = spell, (ends - starts) / 1000
        drawBatch(total - rest, total > 1 and total or nil)
    end
    bar:HookScript("OnShow", drawLatency)
    local own = CreateFrame("Frame")
    own:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
    own:RegisterUnitEvent("UNIT_SPELLCAST_DELAYED", "player")
    own:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    own:RegisterEvent("UPDATE_TRADESKILL_CAST_STOPPED")
    own:SetScript("OnEvent", function(_, event)
        if event == "UPDATE_TRADESKILL_CAST_STOPPED" then
            total, recipe = 0, nil
            return
        end
        drawLatency()
        noteBatch()
    end)
    over:SetScript("OnUpdate", function()
        if not ns.db.castTime or not bar.unit then
            return
        end
        local duration = ns.castOf(bar.unit)
        if type(duration) == "table" or type(duration) == "userdata" then
            local rest = ns.db.castBatch == "all" and count:IsShown() and left() or 0
            if rest > 0 then
                local seconds = math.ceil(duration:GetRemainingDuration() + rest * each)
                clock:SetFormattedText("%d:%02d", seconds / 60, seconds % 60)
            else
                clock:SetFormattedText("%.1f", duration:GetRemainingDuration())
            end
        else
            clock:SetText("")
        end
    end)
    local timer = newTimer(anchor.body)
    timer:SetPoint("BOTTOM", bar, "TOP", 0, 4)
    PlayerCastingBarFrame:UnregisterAllEvents()
    PlayerCastingBarFrame:Hide()
    local sampled
    local function update()
        width, height = ns.db.castLong, ns.db.castHigh
        anchor.fit(width, height)
        bar.bare, bar.timed = not ns.db.castIcon, ns.db.castTime
        bar:Fit(height, width)
        timer:SetWidth(width)
        clock:SetFont(ns.FONT, height * 0.6, "OUTLINE")
        count:SetFont(ns.FONT, height * 0.6, "OUTLINE")
        clock:SetShown(ns.db.castTime)
        bar.name:SetShown(ns.db.castName)
        local sample = ns.isSample("cast")
        if sample and not sampled then
            bar:SetUnit(nil)
            bar:Sample(C_Spell.GetSpellName(982) or "", C_Spell.GetSpellTexture(982), 0.6)
            clock:SetText("0.8")
        elseif not sample and sampled ~= false then
            bar:SetUnit("player")
        end
        sampled = sample
        if sample then
            drawLate(0.08)
            drawBatch()
        else
            noteBatch()
        end
    end
    updates[#updates + 1] = update
    update()
end

-- Outside arenas the player frame shows these.
local function startRunning()
    local anchor = newAnchor("running", "Your cooldowns", 0, -242, 120, 36)
    -- With the bars for a mouse the pet or the stances reach up to here: then it stands beside them.
    function anchor.home()
        for _, bar in ipairs({PetActionBar or false, StanceBar or false}) do
            local left, low, wide, high = ns.rectOf(bar or anchor)
            local middle = UIParent:GetWidth() / 2
            if bar and bar:IsVisible() and left and left < middle and left + wide > middle and low + high > UIParent:GetHeight() / 2 - 260 and low + high < UIParent:GetHeight() / 2 then
                return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", math.max(left + wide, middle + 60) + 8, low
            end
        end
    end
    anchor.place()
    local row = ns.auras(anchor.body, 36, "CENTER", {{filter = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", count = 3, lit = true},
        {filter = "HELPFUL|!IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", count = 2, spells = ns.spells("burst"), lit = true}})
    row:SetPoint("CENTER")
    row:SetSize(120, 36)
    local samples = {}
    for i, spell in ipairs(ns.forever and {10060, 1719} or {19574, 359844}) do
        samples[i] = ns.flatIcon(anchor.body, 36)
        samples[i]:SetPoint("CENTER", (i - 1.5) * (36 + ns.LIT_GAP), 0)
        samples[i].art:SetTexture(C_Spell.GetSpellTexture(spell))
        ns.runningGlow(samples[i])
    end
    local watched
    local function update()
        local sample = ns.isSample("running")
        for _, icon in ipairs(samples) do
            icon:SetShown(sample)
        end
        local unit = not sample and (ns.forever or select(2, IsInInstance()) == "arena") and "player" or nil
        if unit ~= watched then
            watched = unit
            row:Watch(unit)
        end
    end
    row:Watch(nil)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent", update)
    for _, bar in ipairs({PetActionBar or false, StanceBar or false}) do
        if bar then
            for _, when in ipairs({"OnShow", "OnHide", "OnSizeChanged"}) do
                bar:HookScript(when, function() C_Timer.After(0, anchor.place) end)
            end
        end
    end
    updates[#updates + 1] = update
    update()
end

-- What holds your healer, as big as what holds you and right beside it. What it is stays secret, so the game fills it.
local function startHealerHeld()
    local anchor = newAnchor("healerheld", "Crowd control on your healer", 92, -20, 60, 60)
    local row = ns.auras(anchor.body, 60, "RIGHT", {{filter = "HARMFUL|CROWD_CONTROL", count = 1, healer = true}})
    row:SetPoint("TOPLEFT")
    row:SetSize(60, 60)
    local sample = ns.flatIcon(anchor.body, 60)
    sample:SetPoint("TOPLEFT")
    sample.art:SetTexture(C_Spell.GetSpellTexture(118))
    ns.sitHealer(sample, sample.cooldown)
    local watched, who
    local function update()
        local on = ns.isSample("healerheld")
        if on and not sample:IsShown() then
            sample.cooldown:SetCooldown(GetTime(), 6)
        end
        sample:SetShown(on)
        local unit
        if not on and ns.db.healerheld and (select(2, IsInInstance()) == "arena" or not IsInRaid()) then
            for _, mate in ipairs(ns.team()) do
                if mate.healer and mate.unit ~= "player" then
                    unit = mate.unit
                end
            end
        end
        local guid = unit and readable(UnitGUID(unit))
        if unit ~= watched or guid ~= who then
            watched, who = unit, guid
            row:Watch(unit)
        end
    end
    sample:Hide()
    row:Watch(nil)
    C_Timer.NewTicker(0.5, update) -- mates and their roles come in late, and change with every round of a shuffle
    updates[#updates + 1] = update
    update()
end

-- Your protections with the seconds they last, beside you.
local function startGuard()
    local anchor = newAnchor("guard", "Your defensives", -92, -20, 85, 40)
    local row = ns.auras(anchor.body, 40, "LEFT", {{filter = "HELPFUL|BIG_DEFENSIVE", count = 1, lit = true}, {filter = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE", count = 1, lit = true},
        {filter = "HELPFUL|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", count = 1, spells = ns.spells("friends"), lit = true}})
    row:SetPoint("TOPRIGHT")
    row:SetSize(85, 40)
    local sample = ns.flatIcon(anchor.body, 40)
    sample:SetPoint("RIGHT")
    sample.art:SetTexture(C_Spell.GetSpellTexture(ns.forever and 871 or 186265))
    ns.runningGlow(sample)
    local function update()
        sample:SetShown(ns.isSample("guard"))
        row:Watch(not ns.isSample("guard") and "player" or nil)
    end
    updates[#updates + 1] = update
    update()
end

-- Buffs you picked yourself, see Spells.lua. The preview shows the first three.
local function startBuffs()
    local set = ns.spells("buffs")
    local first = {}
    for spell in pairs(set) do
        first[#first + 1] = spell
    end
    if #first == 0 then
        return
    end
    table.sort(first)
    local anchor = newAnchor("buffs", "Your buffs", -235, -200, 5 * 41, 36) -- beside the cast bar: below it stand up to four rows of bars
    local row = ns.auras(anchor.body, 36, "CENTER", {{filter = "HELPFUL", count = 5, spells = set}})
    row:SetPoint("CENTER")
    row:SetSize(5 * 41, 36)
    local samples = {}
    for i = 1, math.min(#first, 3) do
        samples[i] = ns.flatIcon(anchor.body, 36)
        samples[i]:SetPoint("CENTER", (i - (math.min(#first, 3) + 1) / 2) * 41, 0)
        samples[i].art:SetTexture(C_Spell.GetSpellTexture(first[i]))
    end
    local function update()
        for _, icon in ipairs(samples) do
            icon:SetShown(ns.isSample("buffs"))
        end
        row:Watch(not ns.isSample("buffs") and "player" or nil)
    end
    updates[#updates + 1] = update
    update()
end

-- Why the pet doesn't do it: its crowd control while that lasts, and a sign for the reason when an order fails.
local PET_ORDERS = {
    HUNTER = {[34026] = true, [19577] = true, [53480] = true, [272651] = true, [264735] = true},
    WARLOCK = {[119898] = true, [19647] = true, [119910] = true, [89766] = true, [119914] = true, [119905] = true},
    DEATHKNIGHT = {[47481] = true, [47484] = true},
}
local SAY = 1.5 -- seconds a reason stays
local REASONS = {} -- [the game's text] = sign, false for what is no news
for sign, names in pairs({far = "ERR_PET_SPELL_OUT_OF_RANGE ERR_OUT_OF_RANGE SPELL_FAILED_OUT_OF_RANGE ERR_PET_SPELL_NOPATH SPELL_FAILED_NOPATH",
    arena = "SPELL_FAILED_LINE_OF_SIGHT", control = "ERR_PET_SPELL_ROOTED SPELL_FAILED_ROOTED SPELL_FAILED_STUNNED SPELL_FAILED_CONFUSED SPELL_FAILED_FLEEING SPELL_FAILED_PACIFIED",
    [false] = "ERR_ABILITY_COOLDOWN ERR_SPELL_COOLDOWN SPELL_FAILED_NOT_READY SPELL_FAILED_SPELL_IN_PROGRESS ERR_OUT_OF_FOCUS ERR_NO_ATTACK_TARGET ERR_GENERIC_NO_TARGET"}) do
    for name in names:gmatch("%S+") do
        if _G[name] then
            REASONS[_G[name]] = sign
        end
    end
end
function ns.startPetHeld()
    local orders = PET_ORDERS[ns.class]
    if not orders then
        return
    end
    local anchor = newAnchor("petheld", "Pet stunned", -250, -6, 40, 40)
    local icon = ns.flatIcon(anchor.body, 40)
    icon:SetPoint("TOP")
    -- The game may not count the pet's as lost control, then the debuff itself is shown.
    local row = ns.auras(anchor.body, 40, "RIGHT", {{filter = "HARMFUL|CROWD_CONTROL", count = 1}})
    row:SetPoint("TOPLEFT", icon)
    row:SetSize(40, 40)
    local badge = ns.box(CreateFrame("Frame", nil, anchor.body), "dark")
    badge:SetFrameLevel(anchor.body:GetFrameLevel() + 20) -- above the numbers of both
    badge:SetSize(22, 22)
    badge:SetPoint("CENTER", icon, "BOTTOMRIGHT", -3, 3)
    badge.sign = ns.sign(badge, "pet", 18)
    badge.sign:SetPoint("CENTER")
    local failed, reason, reasonAt, untilTime, texture
    local watched, who
    local function watch(unit)
        local guid = unit and readable(UnitGUID(unit))
        if unit ~= watched or guid ~= who then
            watched, who = unit, guid
            row:Watch(unit)
        end
    end

    local function update()
        if ns.isSample("petheld") then
            watch(nil)
            icon:Show()
            icon.art:SetTexture(C_Spell.GetSpellTexture(408))
            ns.setSign(badge.sign, "pet")
            badge:Show()
            return
        end
        local exists = UnitExists("pet") and not readable(UnitIsDead("pet"))
        local count = exists and readable(C_LossOfControl.GetActiveLossOfControlDataCountByUnit("pet")) or 0
        local data = count > 0 and C_LossOfControl.GetActiveLossOfControlDataByUnit("pet", 1)
        local saying = untilTime and GetTime() < untilTime
        icon:SetShown(data ~= nil and data ~= false or saying == true)
        watch(exists and not data and not saying and "pet" or nil)
        badge:SetShown(icon:IsShown())
        if data then
            icon.art:SetTexture(data.iconTexture)
            ns.setSign(badge.sign, "pet")
            local duration = C_LossOfControl.GetActiveLossOfControlDuration("pet", 1)
            if duration then
                icon.cooldown:SetCooldownFromDurationObject(duration)
            else
                icon.cooldown:Clear()
            end
        elseif saying then
            icon.art:SetTexture(texture)
            icon.cooldown:Clear()
            ns.setSign(badge.sign, reason)
        end
    end

    -- The failed order and the reason are two events, in either order.
    local function match()
        local now = GetTime()
        -- Under crowd control yourself it isn't the pet, and that already stands in the middle. For a dead or missing pet there is
        -- the large icon.
        if (readable(C_LossOfControl.GetActiveLossOfControlDataCount()) or 0) > 0 or UnitIsDeadOrGhost("player")
            or readable(UnitExists("pet")) == false or readable(UnitIsDead("pet")) == true then
            return
        end
        if failed and reasonAt and now - failed < 0.2 and now - reasonAt < 0.2 then
            untilTime = now + SAY
            update()
        end
    end
    local events = CreateFrame("Frame")
    events:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
    events:RegisterEvent("UI_ERROR_MESSAGE")
    events:SetScript("OnEvent", function(_, event, _, message, spell)
        if event == "UI_ERROR_MESSAGE" then
            local sign = not issecretvalue(message) and REASONS[message]
            if sign ~= false or issecretvalue(message) then
                reason, reasonAt = sign or "denied", GetTime()
                match()
            end
        else
            spell = readable(spell)
            if spell and orders[spell] then
                failed, texture = GetTime(), C_Spell.GetSpellTexture(spell)
                match()
            end
        end
    end)
    C_Timer.NewTicker(0.1, update)
    updates[#updates + 1] = update
    update()
end

-- Crossed swords for a moment when a fight starts, struck through when it is over.
local function startCombat()
    local anchor = newAnchor("combat", "Combat start and end", 0, 215, 56, 56)
    function anchor.home() -- on a low screen it stays below what stands at the top
        return "CENTER", UIParent, "CENTER", 0, math.min(215, UIParent:GetHeight() / 2 - 265)
    end
    anchor.place()
    local note = CreateFrame("Frame", nil, anchor.body)
    note:SetAllPoints()
    local sign = ns.picture(note, "all_pvp", 48)
    sign:SetPoint("CENTER")
    note:Hide()
    local moment = note:CreateAnimationGroup()
    for order, step in ipairs({{0, 1, 0.12, 0}, {1, 0, 0.5, 0.9}}) do
        local fade = moment:CreateAnimation("Alpha")
        fade:SetOrder(order)
        fade:SetFromAlpha(step[1])
        fade:SetToAlpha(step[2])
        fade:SetDuration(step[3])
        fade:SetStartDelay(step[4])
    end
    local grow = moment:CreateAnimation("Scale")
    grow:SetOrder(1)
    grow:SetScaleFrom(1.5, 1.5)
    grow:SetScaleTo(1, 1)
    grow:SetDuration(0.16)
    grow:SetSmoothing("OUT")
    moment:SetScript("OnFinished", function() note:Hide() end)

    -- In arenas the end of a round has its own large words, and after them "Select enemy healer" stands in this place.
    local function isTaken()
        local state = select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState())
        return state and state ~= Enum.PvPMatchState.Engaged or ns.healerWindow and ns.healerWindow:IsShown()
    end
    note:SetScript("OnUpdate", function()
        if not note.fighting and isTaken() then
            moment:Stop()
            note:Hide()
        end
    end)
    local function say(fighting)
        moment:Stop()
        ns.setSign(sign, fighting and "all_pvp" or "calmed")
        note.fighting = fighting
        note:Show()
    end
    local events, sampled = CreateFrame("Frame"), false
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function(_, event)
        say(event == "PLAYER_REGEN_DISABLED")
        moment:Play()
    end)
    local function update()
        local sample = ns.isSample("combat")
        if sample then
            say(true)
        elseif sampled then
            note:Hide()
        end
        sampled = sample
    end
    updates[#updates + 1] = update
    update()
end

-- You pressed something that isn't back yet: grey, with the seconds left, so it is never taken for a proc.
local STAY, SHORT = 1.5, 15 -- seconds an icon shows, and cooldowns below that are no news
local AGAIN = 1.5 -- seconds after a cast in which more presses of the same button are no question
local function startDenied()
    local anchor = newAnchor("denied", "Spell not ready", 103, -95, 42, 42)
    local icon = ns.flatIcon(anchor.body, 42)
    icon:SetPoint("TOP")
    icon.art:SetDesaturated(true)
    icon.art:SetAlpha(0.6)
    local cast, onGlobal, untilTime = {}, {}, 0 -- [spell] = when, [spell] = whether only the global cooldown runs

    local function update()
        local sample = ns.isSample("denied")
        icon:SetShown(sample or GetTime() < untilTime)
        if sample then
            icon.art:SetTexture(C_Spell.GetSpellTexture(ns.forever and ns.PRESS[1] or 187650))
            icon.cooldown:Clear()
        end
    end

    local function isLong(spell)
        local base = GetSpellBaseCooldown(spell)
        local charges = (not base or base == 0) and C_Spell.GetSpellCharges(spell)
        base = charges and readable(charges.cooldownDuration) or base and base / 1000
        return not base or base == 0 or base >= SHORT
    end

    local function isWaiting(spell)
        local info = C_Spell.GetSpellCooldown(spell)
        if not info or readable(info.isActive) ~= true or onGlobal[spell] then
            return false
        end
        -- Not cast since the login, so nobody knows which of the two runs.
        local global = onGlobal[spell] == nil and C_Spell.GetSpellCooldown(61304)
        return not (global and readable(global.isActive))
    end

    local events = CreateFrame("Frame")
    for _, event in ipairs({"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_SUCCEEDED"}) do
        events:RegisterUnitEvent(event, "player", "pet")
    end
    events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    events:SetScript("OnEvent", function(_, event, _, _, spell)
        if event == "SPELL_UPDATE_COOLDOWN" then -- the game only tells the two apart right here
            for known in pairs(cast) do
                local info = C_Spell.GetSpellCooldown(known)
                onGlobal[known] = info ~= nil and readable(info.isOnGCD) == true
            end
            return
        end
        spell = readable(spell)
        if not spell or not isLong(spell) then
            return
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            cast[spell] = GetTime()
        elseif GetTime() - (cast[spell] or 0) > AGAIN and isWaiting(spell) then
            icon.art:SetTexture(C_Spell.GetSpellTexture(spell))
            local left = C_Spell.GetSpellCooldownDuration(spell, true)
            if left then
                icon.cooldown:SetCooldownFromDurationObject(left)
            else
                icon.cooldown:Clear()
            end
            untilTime = GetTime() + STAY
            update()
            C_Timer.After(STAY + 0.05, update)
        end
    end)
    updates[#updates + 1] = update
    update()
end

ns.module({key = "denied", name = "Spell not ready", text = "Press a spell on cooldown and its icon appears with the seconds left.", start = startDenied, page = function(on)
    ns.kit.tell(on, "Cooldowns shorter than 15 seconds are left out.")
end})
ns.module({key = "control", name = "Crowd control", text = "A big icon with the time left while you or your healer can't act.", default = false, start = function()
    xpcall(ns.watchKicks, geterrorhandler())
    xpcall(startControl, geterrorhandler())
    startHealerHeld()
end, page = function(on)
    ns.kit.toggle(on, "controlWord", "Word below the icon", "Such as Stunned or Silenced.")
    ns.kit.toggle(on, "controlRoots", "Show roots too", "You can still cast while rooted, so they are left out at first.")
    ns.kit.choice(on, "controlSound", "Sound", "Plays when it begins on you.", ns.kit.sounds, ns.play)
    ns.kit.toggle(on, "healerheld", "Also when it is on your healer", "With a cross on the icon. Not in raids and battlegrounds.")
    ns.kit.spells(on, "control", "On enemies", ns.forever and "What nameplates show." or "On nameplates and arena frames. Stuns always count.")
    if ns.forever then -- has no enemy frames, where this belongs
        ns.kit.spells(on, "kicks", "Which interrupts", "Yours, so nameplates can show whether one hit.")
    end
end})
ns.module({key = "guard", name = "Defensives on me", text = "What protects you right now and for how long, your own and those of others.", default = false, start = startGuard, page = function(on)
    ns.kit.spells(on, "friends", "Which defensives", (ns.forever and "" or "The big ones always count. ") .. "Party frames show the same ones.")
end})
ns.module({key = "running", name = "My cooldowns", text = "Your big cooldowns while they run, such as Bestial Wrath, with the time left.", default = false, start = function()
    xpcall(startRunning, geterrorhandler())
    startBuffs()
end, page = function(on)
    ns.kit.spells(on, "burst", "Which cooldowns", (ns.forever and "" or "The big ones always count. ") .. "Add or remove some here.")
    ns.kit.spells(on, "buffs", "Which short buffs", "More buffs to see with their time. Empty at first.")
end})
ns.module({key = "match", name = "Arena info", text = "Countdown to the start, who is ready, dampening and rounds.", default = false, start = function()
    for _, start in ipairs({startTop, startCountdown, startReady}) do
        xpcall(start, geterrorhandler())
    end
end})
-- A ring around the mouse. Shaken, it comes from far outside.
local TURNS, SHAKE, FAR, COMES = 5, 0.8, 40, 0.7 -- turns of the mouse in how many seconds, pixels between two, seconds
local function startCursor()
    local ring = CreateFrame("Frame", "SlideUICursor", UIParent)
    ring:SetSize(1, 1)
    ring:SetFrameStrata("TOOLTIP")
    ring:Hide()
    local pictures = {}
    for i, name in ipairs({"circle", "circle_big"}) do -- made by tools/circle.py
        local picture = ring:CreateTexture(nil, "OVERLAY")
        picture:SetTexture("Interface\\AddOns\\SlideUI\\" .. name)
        picture:SetPoint("CENTER")
        picture:SetSnapToPixelGrid(false) -- else it trembles while it moves
        picture:SetTexelSnappingBias(0)
        pictures[i] = picture
    end
    local function fit()
        for _, picture in ipairs(pictures) do
            picture:SetSize(ns.db.cursorSize / 0.88, ns.db.cursorSize / 0.88) -- the line isn't quite at the edge
        end
    end

    local edge, way, turns, found = nil, 0, {}, nil
    local function shaken(x, now)
        edge = edge or x
        local moved = x - edge
        if moved * way > 0 then
            edge = x
        elseif math.abs(moved) > FAR then
            edge, way = x, moved > 0 and 1 or -1
            table.insert(turns, 1, now)
            turns[TURNS + 1] = nil
            return turns[TURNS] ~= nil and now - turns[TURNS] < SHAKE
        end
        return false
    end
    local driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local now, when = GetTime(), ns.db.cursorWhen
        if shaken(x, now) and ns.db.cursorShake and not (found and now - found < COMES) then
            found = now
        end
        local left = found and 1 - (now - found) / COMES or 0
        local on = left > 0 or ns.isSample("cursor") or when == "always" or when == "fight" and InCombatLockdown()
        ring:SetShown(on and not IsMouselooking()) -- the game hides the mouse while you turn with it
        if on then
            ring:SetScale(1 + 5 * math.max(left, 0) ^ 2)
            local scale = ring:GetEffectiveScale()
            local big = ns.db.cursorSize * scale * select(2, GetPhysicalScreenSize()) / 768 > 200
            pictures[1]:SetShown(not big)
            pictures[2]:SetShown(big)
            ring:ClearAllPoints()
            ring:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        end
    end)
    ns.frameGroups.cursor = {update = fit}
    fit()
end

ns.module({key = "cursor", name = "Cursor ring", sign = "middle", text = "A ring around your mouse, so you never lose sight of it.", start = startCursor, page = function(on)
    local function drawn(sign)
        return function(frame) ns.picture(frame, sign, 34):SetPoint("CENTER") end
    end
    ns.kit.pictures(on, "cursorWhen", "When", nil, {{"fight", "In combat", drawn("all_pvp")}, {"always", "Always", drawn("eye")}, {"never", "Never", drawn("denied")}}, 36)
    ns.kit.toggle(on, "cursorShake", "Show it when you shake the mouse", "A big ring closes in on your mouse, so you find it.")
    ns.kit.slider(on, "cursorSize", "Size", 30, 100, 2, ns.kit.pixels)
end})
ns.module({key = "combat", name = "Combat start and end", text = "Shows crossed swords for a moment when you enter combat, and struck through when you leave it.", start = startCombat})
ns.module({key = "castbar", name = "Cast bar", text = "Shows your own casts, and above them your breath and Feign Death. Replaces the game's bars.", default = false, start = startCast, page = function(on)
    ns.kit.slider(on, "castLong", "Width", 100, 400, 5, ns.kit.pixels)
    ns.kit.slider(on, "castHigh", "Height", 12, 40, 1, ns.kit.pixels)
    ns.kit.heading(on, "What it shows")
    ns.kit.tiles(on, {{"castName", "chat", "Spell name"}, {"castIcon", "blocks", "Spell icon", "Beside the bar."}, {"castTime", "running", "Seconds left"},
        {"castLate", "fps", "Latency", "Marks the end of the bar. Moving there no longer stops the cast."}})
    ns.kit.choice(on, "castBatch", "When you craft several", "Counts them, 3 / 24. The time is for one or for all.", {{"off", "Off"}, {"one", "This one"}, {"all", "All"}})
end})

-- Always 24 hours, as the weekday stands where AM and PM would. Your time or that of the realm, as set in the game.
local DAYS = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"}
local function clockTime()
    if GetCVarBool("timeMgrUseLocalTime") then
        return date("%H:%M"), DAYS[tonumber(date("%w")) + 1]
    end
    local hour, minute = GetGameTime()
    return ("%02d:%02d"):format(hour, minute), DAYS[C_DateAndTime.GetCurrentCalendarTime().weekday]
end

-- Point at the line and it goes on: your ratings with the game's own signs of the ranks, then conquest and honor, in the same letters.
-- What isn't there is left out.
local RATED = {{7, "shuffle"}, {9, "blitz"}, {1, "2v2"}, {2, "3v3"}} -- the game's numbers for them
local COINS = {"CONQUEST_CURRENCY_ID", "HONOR_CURRENCY_ID", CONQUEST_CURRENCY_ID = "conquest", HONOR_CURRENCY_ID = "honor"}
local function pvpNumbers()
    local list = {}
    for _, bracket in ipairs(ns.db.fpsRatings and RATED or {}) do
        local now, _, _, _, _, _, _, _, _, tier = GetPersonalRatedInfo(bracket[1])
        now, tier = readable(now) or 0, readable(tier)
        if now > 0 then
            local info = tier and C_PvP.GetPvpTierInfo(tier)
            list[#list + 1] = {info and info.tierIconID, now, bracket[2]}
        end
    end
    for _, key in ipairs(ns.db.fpsCoins and COINS or {}) do
        local info = C_CurrencyInfo.GetCurrencyInfo(Constants.CurrencyConsts[key])
        if info then
            -- Honor has a limit of what you can hold, conquest one of what you can earn so far.
            local most, word = info.maxQuantity, COINS[key]
            local left = most - (info.useTotalEarnedForMaxQty and info.totalEarned or info.quantity)
            if most > 0 and info.useTotalEarnedForMaxQty and left > 0 then
                word = word .. ", " .. BreakUpLargeNumbers(left) .. " to earn"
            elseif most > 0 and not info.useTotalEarnedForMaxQty and left <= 0 then
                word = word .. ", full"
            end
            list[#list + 1] = {info.iconFileID, BreakUpLargeNumbers(info.quantity), word, true}
        end
    end
    return list
end

-- They slide in one after the other behind the last word of the line, or in front of the line where it stands at the right. What
-- would reach the rounds in the middle of the top goes below: the currencies in a line of their own.
local SIGN, SLIDES, AFTER, MIDDLE = 18, 0.2, 0.04, 180
local function newMore(body, last, gap, high)
    local more, parts, way, on = CreateFrame("Frame", nil, body), {}, 0, false
    more.deep = 0 -- how far below the first line it reaches
    more:SetSize(1, high)
    more:Hide()
    local function part(i)
        local one = parts[i]
        if not one then
            one = CreateFrame("Frame", nil, more)
            one:SetHeight(high)
            one.sign = one:CreateTexture(nil, "ARTWORK")
            one.sign:SetSize(SIGN, SIGN)
            one.sign:SetPoint("LEFT")
            one.number = ns.text(one, 16, "text", "OUTLINE")
            one.word = ns.text(one, 12, "soft", "OUTLINE")
            one.word:SetPoint("BOTTOMLEFT", one.number, "BOTTOMRIGHT", 4, 1)
            parts[i] = one
        end
        return one
    end
    local function place()
        for i, one in ipairs(parts) do
            local done = 1 - (1 - math.min(math.max((way - (i - 1) * AFTER) / SLIDES, 0), 1)) ^ 3
            one:SetAlpha(done)
            one:SetPoint("LEFT", more, "LEFT", one.x - 12 * (1 - done), one.y)
        end
    end
    function more.fill()
        local list = pvpNumbers()
        local scale, middle = body:GetEffectiveScale() / UIParent:GetEffectiveScale(), UIParent:GetWidth() / 2
        local left, _, width = ns.rectOf(body)
        local right = left + width
        local front = left + width / 2 > middle
        local room = math.abs((front and left or right) - middle) - (IsInInstance() and MIDDLE or 0)
        room = room > 0 and room / scale or (front and left or UIParent:GetWidth() - right) / scale
        local all, lines = 0, {{width = 0}}
        for i, what in ipairs(list) do
            local one = part(i)
            one.sign:SetShown(what[1] ~= nil)
            one.sign:SetTexture(what[1])
            if what[4] then -- the frame drawn around the icons of currencies
                one.sign:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            else
                one.sign:SetTexCoord(0, 1, 0, 1)
            end
            one.number:ClearAllPoints()
            one.number:SetPoint("LEFT", what[1] and SIGN + 5 or 0, 0)
            one.number:SetText(what[2])
            one.word:SetText(what[3])
            one.long, one.coin = (what[1] and SIGN + 5 or 0) + one.number:GetStringWidth() + 4 + one.word:GetStringWidth(), what[4]
            one:SetWidth(one.long)
            one:Show()
            all = all + one.long + (i > 1 and gap or 0)
        end
        for i = #list + 1, #parts do
            parts[i]:Hide()
        end
        local wide = 1
        for i = 1, #list do
            local one, line = parts[i], lines[#lines]
            if #line > 0 and (line.width + gap + one.long > room or all > room and one.coin and not line[#line].coin) then
                line = {width = 0}
                lines[#lines + 1] = line
            end
            one.x, one.y = line.width + (#line > 0 and gap or 0), -(#lines - 1) * (high + 6)
            line[#line + 1], line.width = one, one.x + one.long
            wide = math.max(wide, line.width)
        end
        for _, line in ipairs(front and lines or {}) do
            for _, one in ipairs(line) do
                one.x = one.x + wide - line.width
            end
        end
        more.deep = (#lines - 1) * (high + 6) * scale
        more:SetWidth(wide)
        more:SetHitRectInsets(0, 0, 0, -(#lines - 1) * (high + 6))
        more:ClearAllPoints()
        if front then
            more:SetPoint("RIGHT", body, "LEFT", -gap, 0)
        else
            local from, _, long = ns.rectOf(last)
            more:SetPoint("LEFT", body, "LEFT", (from + long - left) / scale + gap, 0)
        end
        place()
        ns.pushDown()
    end
    more:SetScript("OnUpdate", function(_, passed)
        local whole = SLIDES + AFTER * #parts
        local goal = on and whole or 0
        if way ~= goal then
            way = on and math.min(way + passed, whole) or math.max(way - passed * 2, 0)
            place()
        elseif not on then
            more:Hide()
            ns.pushDown()
        end
    end)
    function more.turn(now)
        if now then
            on = true
            more.fill()
            more:Show()
            ns.pushDown()
        end
        on = now
    end
    return more
end

-- Read once a second, on after every login unlike the game's own. Each part hangs on the end of the one before, so the gaps
-- stay the same whatever the numbers are.
local function startFrames()
    local width, height, gap = 225, 20, 14
    local anchor = newAnchor("fps", "FPS, ping and time", 0, 0, width, height)
    function anchor.home()
        return "TOPLEFT", UIParent, "TOPLEFT", 20, -20
    end
    anchor.place()
    local measured = CreateFrame("Frame", nil, anchor.body)
    measured:SetAllPoints()
    local function value(name)
        local number = ns.text(measured, 16, "text", "OUTLINE")
        local unit = ns.text(measured, 12, "soft", "OUTLINE")
        unit:SetPoint("BOTTOMLEFT", number, "BOTTOMRIGHT", 4, 1)
        unit:SetText(name)
        local last
        return function(now)
            if now ~= last then
                last = now
                number:SetText(now)
            end
        end, number, unit
    end
    local frames, first, unit = value("fps")
    local ping, second, last = value("ms")
    second:SetPoint("BOTTOMLEFT", unit, "BOTTOMRIGHT", gap, -1)
    local update
    local clock = CreateFrame("Button", nil, anchor.body)
    clock:SetSize(74, height)
    clock:SetPoint("LEFT")
    clock.text = ns.text(clock, 16, "text", "OUTLINE")
    clock.text:SetPoint("LEFT")
    clock.day = ns.text(clock, 12, "soft", "OUTLINE")
    clock.day:SetPoint("BOTTOMLEFT", clock.text, "BOTTOMRIGHT", 4, 1)
    clock:SetScript("OnClick", ToggleTimeManager)
    local more
    if not ns.forever then -- has neither ratings nor these currencies
        more = newMore(anchor.body, last, gap, height)
        function anchor.depth()
            return more:IsShown() and more.deep or 0
        end
        local pointed, asked = false, false
        function more.look()
            local always = ns.db.fpsMore == "always"
            if always and not asked and ns.db.fpsRatings then
                asked = true
                RequestRatedInfo()
            end
            more.turn(always or pointed or ns.isSample("fps"))
        end
        local function point()
            if ns.db.fpsRatings and not pointed then
                RequestRatedInfo() -- the answer comes a moment later
            end
            pointed = true
            more.look()
        end
        -- Over the numbers themselves they stay, so nothing goes away while you look at it.
        local function leave()
            pointed = measured:IsMouseOver() or clock:IsShown() and clock:IsMouseOver() or more:IsShown() and more:IsMouseOver()
            more.look()
        end
        for _, part in ipairs({measured, more}) do
            part:EnableMouseMotion(true)
            part:SetMouseClickEnabled(false) -- a click still reaches the world
        end
        for _, part in ipairs({measured, clock, more}) do
            part:SetScript("OnEnter", point)
            part:SetScript("OnLeave", leave)
        end
        local news = CreateFrame("Frame")
        news:RegisterEvent("PVP_RATED_STATS_UPDATE")
        news:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
        news:SetScript("OnEvent", function()
            if more:IsShown() then
                more.fill()
            end
        end)
    end
    ns.frameGroups.fps = {update = function() update() end}
    function update()
        frames(math.floor(GetFramerate() + 0.5))
        local _, _, _, world = GetNetStats()
        ping(world > 0 and world or "-") -- 0 until the game has measured
        local now, day = clockTime()
        clock.text:SetText(now)
        clock.day:SetText(day)
        clock:SetShown(ns.db.fpsClock)
        first:ClearAllPoints()
        if ns.db.fpsClock then
            first:SetPoint("BOTTOMLEFT", clock.day, "BOTTOMRIGHT", gap, -1)
        else
            first:SetPoint("LEFT")
        end
        if more then
            more.look()
        end
    end
    C_Timer.NewTicker(1, update)
    update()
end
ns.module({key = "fps", name = "FPS, time and queues", text = "FPS, ping and the time. Below them your queues and the buttons for them.", start = startFrames, page = function(on)
    ns.kit.toggle(on, "fpsClock", "Show the time", "Click it for alarm and stopwatch.")
    ns.kit.toggle(on, "fpsRatings", "Show your ratings", "Your rating and rank in every bracket you played this season.")
    ns.kit.toggle(on, "fpsCoins", "Show conquest and honor", "How much you have, and how much conquest you can still earn.")
    if not ns.forever then
        ns.kit.choice(on, "fpsMore", "When both show", "Mouse: only while you point at the numbers.", {{"always", "Always"}, {"hover", "Mouse"}})
    end
end})
