-- What the last round of a Solo Shuffle brought, where the damage meter stands: from the end of a round until the gates open
-- again. The game may keep all rounds as one fight, so a round is the difference between the totals after it and before it.
-- A list of its own, because switching the game's meter from here would run its code on secret values as this addon.
local _, ns = ...
local readable = ns.readable
local SETTLE = 2 -- seconds after the end of a round, for the last hits to arrive
local ROWS, HEAD = 6, 24
local TYPES = Enum.DamageMeterType
local NAMES = {[TYPES.DamageDone] = "Damage", [TYPES.HealingDone] = "Healing", [TYPES.Absorbs] = "Absorbs", [TYPES.Interrupts] = "Interrupts",
    [TYPES.Dispels] = "Dispels", [TYPES.DamageTaken] = "Damage taken", [TYPES.AvoidableDamageTaken] = "Avoidable damage"}
local LIKE = {[TYPES.Hps] = TYPES.HealingDone} -- what can't be told apart by round shows damage
local COUNTS = {[TYPES.Interrupts] = true, [TYPES.Dispels] = true}

-- One entry for each player. nil while the game keeps the amounts to itself.
local function totals(kind)
    local list = {}
    for _, source in ipairs(C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Overall, kind).combatSources) do
        if source.classFilename ~= "" then -- players only
            local amount = readable(source.totalAmount)
            if not amount then
                return nil
            end
            list[#list + 1] = {amount = amount, source = source, guid = readable(source.sourceGUID), name = readable(source.name),
                me = source.isLocalPlayer or nil, class = source.classFilename}
        end
    end
    return list
end

local function snapshot()
    if InCombatLockdown() then
        return nil
    end
    local all = {}
    for kind in pairs(NAMES) do
        all[kind] = totals(kind)
    end
    return all
end

-- Who is who in two lists: [entry of after] = entry of before. The game hides the names of enemies, and the sides change with
-- every round, so whoever has a name in one list may have none in the other. Then the class tells, if only one is left of it.
local SAME = {"me", "guid", "name", "class"}
local function pairUp(before, after)
    local was, taken = {}, {}
    for _, key in ipairs(SAME) do
        local old, new = {}, {}
        for side, list in pairs({[old] = before, [new] = after}) do
            for _, entry in ipairs(list) do
                local value = entry[key]
                if value and not was[entry] and not taken[entry] then
                    side[value] = side[value] == nil and entry or false -- false: more than one
                end
            end
        end
        for value, entry in pairs(new) do
            if entry and old[value] then
                was[entry], taken[old[value]] = old[value], true
            end
        end
    end
    return was, taken
end

-- before, after: totals of one kind. Only who did something, the most first. Without an amount, and last, whoever can't be told apart.
function ns.roundOf(before, after)
    local was, taken = pairUp(before, after)
    local open = {} -- [class] = somebody of it was there before and is nobody now
    for _, entry in ipairs(before) do
        open[entry.class] = open[entry.class] or not taken[entry]
    end
    local list = {}
    for _, now in ipairs(after) do
        if was[now] or not open[now.class] then
            local amount = now.amount - (was[now] and was[now].amount or 0)
            if amount > 0 then
                list[#list + 1] = {amount = amount, source = now.source}
            end
        else
            list[#list + 1] = {source = now.source}
        end
    end
    table.sort(list, function(a, b) return (a.amount or 0) > (b.amount or 0) end)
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
    note:SetText("last round")
    local rows = {}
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

    local function wanted()
        local kind = DamageMeterSessionWindow1:GetDamageMeterType()
        return NAMES[kind] and kind or LIKE[kind] or TYPES.DamageDone
    end
    local function draw(before, after, seconds)
        local window, kind = DamageMeterSessionWindow1, wanted()
        if not (before[kind] and after[kind]) then
            return
        end
        local list = ns.roundOf(before[kind], after[kind])
        if not (list[1] and list[1].amount) then
            return
        end
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", window, 5, 0)
        panel:SetPoint("BOTTOMRIGHT", window, -1, 0)
        title:SetText(NAMES[kind])
        for i = 1, math.max(math.min(#list, ROWS), #rows) do
            local line, entry = row(i), list[i]
            line:SetShown(entry ~= nil)
            if entry then
                local source = entry.source
                line.icon.art:SetAtlas("classicon-" .. source.classFilename:lower())
                line.icon.spec:SetTexture(source.specIconID) -- secret, and nothing for some: then the class below it shows
                line.fill:SetStatusBarColor(ns.classShade(source.classFilename))
                line.fill:SetValue((entry.amount or 0) / list[1].amount)
                line.name:SetFormattedText("%d. %s", i, ns.readable(source.name) and Ambiguate(source.name, "short") or source.name)
                if not entry.amount then
                    line.value:SetText("")
                elseif COUNTS[kind] then
                    line.value:SetText(entry.amount)
                else
                    line.value:SetFormattedText("%s (%s)", ns.short(entry.amount), ns.short(math.floor(entry.amount / seconds + 0.5)))
                end
            end
        end
        shown = true
        ns.glide(panel, 1)
    end

    local function hide()
        if shown then
            shown = false
            ns.glide(panel, 0)
        end
    end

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
            now = now and now[wanted()] and now -- right after a round the game may still keep it to itself, so it is asked again
            if now and unread and before and ns.db.meterRound then
                draw(before, now, math.max(ended - began, 1))
            end
            if now then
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
