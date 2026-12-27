-- What the last round of a Solo Shuffle brought, where the damage meter stands: from the end of a round until the gates open
-- again. The game may keep all rounds as one fight, so a round is the difference between the totals after it and before it.
-- A list of its own, because switching the game's meter from here would run its code on secret values as this addon.
local _, ns = ...
local readable = ns.readable
local SETTLE = 2 -- seconds after the end of a round, for the last hits to arrive
local ROWS, HEAD = 6, 24
local TYPES = Enum.DamageMeterType
local NAMES = {[TYPES.DamageDone] = "Damage", [TYPES.HealingDone] = "Healing", [TYPES.Absorbs] = "Absorbs", [TYPES.Interrupts] = "Interrupts",
    [TYPES.Dispels] = "Dispels", [TYPES.DamageTaken] = "Damage taken", [TYPES.AvoidableDamageTaken] = "Avoidable damage",
    [TYPES.EnemyDamageTaken] = "Enemy damage taken", [TYPES.Deaths] = "Deaths"}
local PER_SECOND = {[TYPES.Dps] = TYPES.DamageDone, [TYPES.Hps] = TYPES.HealingDone} -- the same list, the number per second first
local COUNTS = {[TYPES.Interrupts] = true, [TYPES.Dispels] = true}
-- What pets interrupt and dispel stands in the game's list under the name of the pet, with a class of its own.
local PETS = {[416] = "WARLOCK", [417] = "WARLOCK", [17252] = "WARLOCK", [258584] = "WARLOCK", [223453] = "MAGE"}

-- The only one of a class, else nil.
local function onlyOf(people, class)
    local found
    for _, one in ipairs(people) do
        if one.class == class then
            if found then
                return nil
            end
            found = one
        end
    end
    return found
end

-- One entry for each player, for deaths one for each death. nil while the game keeps the amounts to itself.
-- people: the list of damage, where everybody is. A class nobody there has is a pet whose number the game hides.
local function totals(kind, people)
    local list, classes, pets = {}, {}, {}
    for _, one in ipairs(people or {}) do
        classes[one.class] = true
    end
    for _, source in ipairs(C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Overall, kind).combatSources) do
        local amount, class, guid = readable(source.totalAmount), source.classFilename, readable(source.sourceGUID)
        if not amount then
            return nil
        end
        local creature = readable(source.sourceCreatureID) or guid and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
        if class ~= "" and not creature and (not people or classes[class] or guid and guid:find("^Player%-")) then
            list[#list + 1] = {amount = amount, source = source, guid = guid, name = readable(source.name),
                me = source.isLocalPlayer or nil, class = class, death = source.deathRecapID}
        elseif COUNTS[kind] then
            local owner = onlyOf(people, creature and PETS[creature] or not creature and class ~= "" and "WARLOCK")
            if owner then
                pets[owner] = (pets[owner] or 0) + amount
            end
        end
    end
    for owner, amount in pairs(pets) do
        local entry = onlyOf(list, owner.class)
        if not entry then
            entry = {amount = 0, source = owner.source, guid = owner.guid, name = owner.name, me = owner.me, class = owner.class}
            list[#list + 1] = entry
        end
        entry.amount = entry.amount + amount
    end
    return list
end

-- Damage first: an empty list of interrupts can be read at any time and says nothing about the others.
local function snapshot()
    local people = not InCombatLockdown() and totals(TYPES.DamageDone)
    if not people then
        return nil
    end
    local all = {[TYPES.DamageDone] = people}
    for kind in pairs(NAMES) do
        all[kind] = all[kind] or totals(kind, people)
    end
    return all
end

-- Who is who in two lists: [entry of after] = entry of before. The game hides the names of enemies, and the sides change with
-- every round, so whoever has a name in one list may have none in the other. The rest is told by what can't be: another class or
-- another name is somebody else, and nobody has less than before. Nobody drops out of the list either, so once only one is left
-- for somebody, that is them. The second list has those nobody can tell apart: they may be somebody of before, or new.
local function pairUp(before, after)
    local was, taken = {}, {}
    local function join(old, now)
        was[now], taken[old] = old, true
        now.guid, now.name = now.guid or old.guid, now.name or old.name -- once known, known in the next rounds too
    end
    for _, key in ipairs({"me", "guid", "name"}) do
        for _, now in ipairs(after) do
            for _, old in ipairs(before) do
                if now[key] and now[key] == old[key] and not was[now] and not taken[old] then
                    join(old, now)
                end
            end
        end
    end
    local function may(old, now)
        return not taken[old] and not was[now] and old.class == now.class and now.amount >= old.amount and not old.me and not now.me
            and not (old.guid and now.guid) and not (old.name and now.name)
    end
    local function only(list, fits)
        local found
        for _, entry in ipairs(list) do
            if fits(entry) then
                if found then
                    return nil
                end
                found = entry
            end
        end
        return found
    end
    local function left(list, class, done)
        local count = 0
        for _, entry in ipairs(list) do
            count = count + (entry.class == class and not done[entry] and 1 or 0)
        end
        return count
    end
    local again = true
    while again do
        again = false
        for _, old in ipairs(before) do
            local now = only(after, function(one) return may(old, one) end)
            if now then
                join(old, now)
                again = true
            end
        end
        for _, now in ipairs(after) do -- this way round only if nobody new is among them
            local old = left(before, now.class, taken) == left(after, now.class, was) and only(before, function(one) return may(one, now) end)
            if old then
                join(old, now)
                again = true
            end
        end
    end
    local open = {}
    for _, now in ipairs(after) do
        for _, old in ipairs(before) do
            open[now] = open[now] or may(old, now)
        end
    end
    return was, open
end

-- before, after: totals of one kind. Only who did something, the most first. Without an amount, and last, whoever can't be told apart.
function ns.roundOf(before, after)
    local was, open = pairUp(before, after)
    local list = {}
    for _, now in ipairs(after) do
        if open[now] then
            list[#list + 1] = {source = now.source, name = now.name}
        else
            local amount = now.amount - (was[now] and was[now].amount or 0)
            if amount > 0 then
                list[#list + 1] = {amount = amount, source = now.source, name = now.name}
            end
        end
    end
    table.sort(list, function(a, b) return (a.amount or 0) > (b.amount or 0) end)
    return list
end

-- Every death has a number of its own.
local function deathsOf(before, after)
    local known, list = {}, {}
    for _, entry in ipairs(before) do
        known[entry.death] = true
    end
    for _, entry in ipairs(after) do
        if entry.death ~= 0 and not known[entry.death] then
            list[#list + 1] = {amount = 1, source = entry.source, name = entry.name}
        end
    end
    return list
end

local shown = false
function ns.roundShown()
    return shown
end

function ns.startRounds()
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetAlpha(0)
    local title = ns.text(panel, 13, "text", "OUTLINE")
    title:SetPoint("LEFT", panel, "TOPLEFT", 8, -HEAD / 2)
    local note = ns.text(panel, 13, "soft", "OUTLINE")
    note:SetPoint("LEFT", title, "RIGHT", 10, 0)
    local rows = {}
    -- The game's list lies unseen below: its title still opens the menu of kinds, its rows must not answer.
    local cover = CreateFrame("Frame", nil, panel)
    cover:SetPoint("TOPLEFT", 0, -HEAD)
    cover:SetPoint("BOTTOMRIGHT")
    cover:EnableMouse(true)
    cover:EnableMouseWheel(true)
    cover:Hide()
    local function row(i)
        if rows[i] then
            return rows[i]
        end
        local high = DamageMeter:GetBarHeight()
        local line = ns.bar(panel, 200, high)
        local y = -HEAD - 2 - (i - 1) * (high + DamageMeter:GetBarSpacing())
        line:SetPoint("TOPLEFT", high + 2, y)
        line:SetPoint("TOPRIGHT", 0, y)
        line.icon = ns.flatIcon(line, high)
        line.icon:SetPoint("RIGHT", line, "LEFT", -2, 0)
        line.icon.cooldown:Hide()
        line.icon.spec = line.icon:CreateTexture(nil, "OVERLAY")
        line.icon.spec:SetAllPoints(line.icon.art)
        line.icon.spec:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        line.value = ns.text(line.fill, 13, "text", "OUTLINE")
        line.value:SetPoint("RIGHT", -6, 0)
        line.name = ns.text(line.fill, 13, "text", "OUTLINE")
        line.name:SetPoint("LEFT", 6, 0)
        line.name:SetPoint("RIGHT", line.value, "LEFT", -8, 0)
        line.name:SetJustifyH("LEFT")
        rows[i] = line
        return line
    end

    local last, drawn -- the totals before and after the round and its seconds; the kind that shows
    local function draw()
        local window = DamageMeterSessionWindow1
        drawn = window:GetDamageMeterType()
        local kind = PER_SECOND[drawn] or drawn
        local before, after, seconds = last.before[kind], last.after[kind], last.seconds
        if not (before and after) then
            return false
        end
        local list = (kind == TYPES.Deaths and deathsOf or ns.roundOf)(before, after)
        local most = list[1] and list[1].amount or 1
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", window, 5, 0)
        panel:SetPoint("BOTTOMRIGHT", window, -1, 0)
        cover:SetFrameLevel(window:GetFrameLevel() + 50)
        title:SetText(drawn == TYPES.Dps and "DPS" or drawn == TYPES.Hps and "HPS" or NAMES[kind])
        note:SetText(list[1] and "last round" or kind == TYPES.Deaths and "not known" or "none last round")
        for i = 1, math.max(math.min(#list, ROWS), #rows) do
            local line, entry = row(i), list[i]
            line:SetShown(entry ~= nil)
            if entry then
                local source = entry.source
                line.icon.art:SetAtlas("classicon-" .. source.classFilename:lower())
                line.icon.spec:SetTexture(source.specIconID) -- secret, and nothing for some: then the class below it shows
                line.fill:SetStatusBarColor(ns.classShade(source.classFilename))
                line.fill:SetValue((entry.amount or 0) / most)
                line.name:SetFormattedText("%d. %s", i, Ambiguate(entry.name or source.name, "short"))
                if not entry.amount then
                    line.value:SetText("?") -- two of one class changed sides, and both could be either
                elseif kind == TYPES.Deaths then
                    line.value:SetText("")
                elseif COUNTS[kind] then
                    line.value:SetText(entry.amount)
                else
                    local all, each = ns.short(entry.amount), ns.short(math.floor(entry.amount / seconds + 0.5))
                    line.value:SetFormattedText("%s (%s)", drawn ~= kind and each or all, drawn ~= kind and all or each)
                end
            end
        end
        shown = true
        cover:Show()
        ns.glide(panel, 1)
        return true
    end

    local function hide()
        if shown then
            shown = false
            cover:Hide()
            ns.glide(panel, 0)
        end
    end
    cover:SetScript("OnUpdate", function()
        if shown and DamageMeterSessionWindow1:GetDamageMeterType() ~= drawn and not draw() then
            hide()
        end
    end)

    -- before: the totals when the round began. unread: a round was played and is not on the screen yet.
    local before, fighting, began, ended, unread
    local function update()
        if select(2, IsInInstance()) ~= "arena" or not C_PvP.IsSoloShuffle() or not DamageMeterSessionWindow1 then
            hide()
            before, fighting, began, ended, unread = nil, nil, nil, nil, nil
            return
        end
        if readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged then
            hide()
            if not fighting then
                if unread then
                    before = nil -- the round before was never read, so this one can't be told from it
                end
                before = before or snapshot() -- the gates open a moment before the first hit
                fighting, began, ended, unread = true, GetTime(), nil, true
            end
            return
        end
        fighting = nil
        if unread then
            ended = ended or GetTime()
            if GetTime() - ended < SETTLE then
                return
            end
        end
        if unread or not ended then
            local now = snapshot()
            if now then -- right after a round the game may still keep it to itself, then it is asked again
                for kind, list in pairs(before or {}) do -- who is who, also for the kinds that don't show
                    if kind ~= TYPES.Deaths then
                        pairUp(list, now[kind] or {})
                    end
                end
                if unread and before and ns.db.meterRound then
                    last = {before = before, after = now, seconds = math.max(ended - began, 1)}
                    draw()
                end
                before, unread = now, nil
            end
        end
    end
    local events = CreateFrame("Frame")
    events:RegisterEvent("PVP_MATCH_STATE_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("DAMAGE_METER_RESET")
    events:SetScript("OnEvent", function(_, event)
        if event == "DAMAGE_METER_RESET" then
            before = before and {}
            for kind in pairs(before and NAMES or {}) do
                before[kind] = {}
            end
        else
            update()
        end
    end)
    C_Timer.NewTicker(0.5, update)
end
