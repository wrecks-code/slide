-- The enemies of a battleground as a list: a click targets one, the bar shows the health of those that are near.
-- Names come from the scoreboard. Whatever the game keeps secret there or about a unit leaves its row plain.
local _, ns = ...
local readable = ns.readable
local WIDTH, HEIGHT, GAP, MOST = 190, 21, 4, 40
local FEW = 15 -- more than that stand in a grid of small ones
local SMALL, LOW, ACROSS = 64, 28, 5
local RIGHT = 20
local function topOf() -- below the minimap, or as high as the bars at the edge
    return ns.edgeTop() or 206
end
local HEALER = 4 -- the role as the scoreboard has it

local function inBattle()
    return select(2, IsInInstance()) == "pvp"
end

local heals = {} -- [name] = true. The roles are secret once the match runs, before that they are not.
local function foes()
    local list = {}
    if not inBattle() then
        return list
    end
    local ours = GetBattlefieldArenaFaction()
    for i = 1, GetNumBattlefieldScores() do
        local info = C_PvP.GetScoreInfo(i)
        local name, side = info and readable(info.name), info and readable(info.faction)
        if name and side and side ~= ours then
            heals[name] = heals[name] or readable(info.roleAssigned) == (LFG_ROLE_FLAG_HEALER or HEALER) or nil
            list[#list + 1] = {name = name, class = readable(info.classToken), spec = info.talentSpec, healer = heals[name]}
        end
    end
    table.sort(list, function(a, b)
        if a.class ~= b.class then
            return (a.class or "") < (b.class or "")
        end
        return a.name < b.name
    end)
    return list
end

local SAMPLE = {{name = "Grodan", class = "PALADIN", spec = "Holy", healer = true}, {name = "Selwyn", class = "PRIEST", spec = "Discipline", healer = true},
    {name = "Tarkas", class = "ROGUE", spec = "Subtlety"}, {name = "Wildorn", class = "DRUID", spec = "Balance"}}

-- Who carries a flag: the game gives them the names arena1 to arena4 in battlegrounds. Health, name and side may be secret,
-- so they are only drawn. The rows come and go by themselves, in fights too.
local FLAGS = 4
local function startFlags()
    local anchor = ns.anchor("flag", "Flag carriers", 260, 235, WIDTH, FLAGS * (HEIGHT + 5 + GAP) - GAP)
    function anchor.home()
        return "TOP", UIParent, "TOP", 0, -ns.belowScore()
    end
    anchor.place()
    anchor.fit()
    local rows = {}
    for i = 1, FLAGS do
        local row = CreateFrame("Button", nil, anchor.body, "SecureUnitButtonTemplate")
        row:SetSize(WIDTH, HEIGHT + 5)
        row:SetPoint("TOP", 0, -(i - 1) * (HEIGHT + 5 + GAP))
        row:RegisterForClicks("AnyDown", "AnyUp")
        row:SetAttribute("type1", "target")
        row:SetAttribute("type2", "focus")
        row:SetAttribute("unit", "arena" .. i)
        row.bar = ns.bar(row, WIDTH, HEIGHT + 5)
        row.bar:SetAllPoints()
        ns.hover(row, row.bar)
        row.name = ns.text(row.bar.fill, 13, "text", "OUTLINE")
        row.name:SetPoint("LEFT", 6, 0)
        -- A shield: protect them. Swords: get them.
        row.ours = ns.picture(row.bar.fill, "guard", 20)
        row.theirs = ns.picture(row.bar.fill, "all_pvp", 20)
        row.ours:SetPoint("RIGHT", -5, 0)
        row.theirs:SetPoint("RIGHT", -5, 0)
        row:Hide()
        rows[i] = row
    end
    local watching, sampled, stood
    local function update()
        local sample = ns.isBattleSample() and ns.db.flag
        local on = not ns.isBattleSample() and ns.db.flag and inBattle()
        if stood ~= ns.belowScore() and not InCombatLockdown() then
            stood = ns.belowScore()
            anchor.place()
        end
        if on ~= watching and not InCombatLockdown() then
            watching = on
            for _, row in ipairs(rows) do
                if on then
                    RegisterUnitWatch(row)
                else
                    UnregisterUnitWatch(row)
                    row:Hide()
                end
            end
        end
        if sampled and not sample and not InCombatLockdown() then
            for i, row in ipairs(rows) do
                row:SetShown(on and UnitExists("arena" .. i))
            end
            sampled = false
        end
        sampled = sampled or sample
        for i, row in ipairs(rows) do
            local unit = "arena" .. i
            if sample and not InCombatLockdown() then
                row:SetShown(i <= 2)
                row.name:SetText(SAMPLE[i].name)
                row.bar.fill:SetStatusBarColor(ns.classShade(SAMPLE[i].class))
                row.bar.fill:SetMinMaxValues(0, 1)
                row.bar.fill:SetValue(i == 1 and 0.4 or 0.8)
                row.ours:SetAlpha(i - 1)
                row.theirs:SetAlpha(2 - i)
            elseif on and row:IsShown() then
                ns.nameUnit(row.name, unit)
                ns.classColor(row.bar.fill, unit)
                row.bar.fill:SetMinMaxValues(0, UnitHealthMax(unit))
                row.bar.fill:SetValue(UnitHealth(unit))
                local friend = UnitIsFriend("player", unit)
                ns.alphaFrom(row.ours, friend, 1, 0)
                ns.alphaFrom(row.theirs, friend, 0, 1)
            end
        end
    end
    ns.every(0.2, update)
    ns.frameGroups.flag = {update = update}
    update()
end

-- Calls for your team. The game lets only its own macros write in a match, and in a fight their text can't change: the place
-- they name stands beside them.
local CALLS = {{"Inc 1", "all_pvp", "1"}, {"Inc 2", "all_pvp", "2"}, {"Inc 3", "all_pvp", "3"}, {"Inc 5+", "all_pvp", "5+"}, {"Help", "calls"}, {"Safe", "guard"}}
local CALL = 34
local function startCalls()
    local wide = #CALLS * (CALL + GAP) - GAP
    local anchor = ns.anchor("say", "Calls for your team", 0, 0, wide, CALL)
    function anchor.home()
        local team = ns.raidAnchor
        if team then
            local left, bottom, _, height = ns.rectOf(team)
            if left then
                return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom + height + 8
            end
        end
        return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, 225
    end
    anchor.place()
    anchor.fit()
    local holder, x, buttons = CreateFrame("Frame", nil, anchor.body), 0, {}
    holder:SetAllPoints()
    for i, call in ipairs(CALLS) do
        local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
        button:SetSize(CALL, CALL)
        button:SetPoint("LEFT", x, 0)
        x = x + CALL + GAP
        button:SetAttribute("type", "macro")
        button:SetAttribute("useOnKeyDown", false)
        button:RegisterForClicks("LeftButtonUp")
        local view = CreateFrame("Frame", nil, button)
        view:SetAllPoints()
        view:EnableMouse(false)
        view.sign = ns.picture(view, call[2], CALL - 6)
        view.sign:SetPoint("CENTER")
        button.label = ns.text(view, 15, "text", "OUTLINE")
        button.label:SetPoint("BOTTOMRIGHT", 0, 0)
        button.label:SetText(call[3] or "")
        button.says = call[1]
        button:SetScript("OnEnter", function()
            view.sign:SetSize(CALL, CALL)
            GameTooltip:SetOwner(button, "ANCHOR_TOP", 0, 4)
            GameTooltip:SetText(strtrim("Tell your team: " .. button.says .. " " .. (button.place or "")), 1, 1, 1)
        end)
        button:SetScript("OnLeave", function()
            view.sign:SetSize(CALL - 6, CALL - 6)
            GameTooltip:Hide()
        end)
        buttons[i] = button
    end
    ns.overBags(anchor, function() return holder:IsShown() end)
    local where = ns.text(holder, 12, "soft", "OUTLINE")
    where:SetPoint("LEFT", holder, "RIGHT", 8, 0)
    local function update()
        if InCombatLockdown() then
            return
        end
        local on = ns.db.say and (ns.isBattleSample() or inBattle())
        holder:SetShown(on)
        if not on then
            return
        end
        local place = ns.isBattleSample() and "Farm" or readable(GetSubZoneText()) or ""
        where:SetText(place)
        local slash = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and SLASH_INSTANCE_CHAT1 or SLASH_RAID1
        for _, button in ipairs(buttons) do
            button:EnableMouse(not ns.isBattleSample())
            button.place = place
            local text = strtrim(slash .. " " .. button.says .. " " .. place)
            if text ~= button.text then
                button.text = text
                button:SetAttribute("macrotext", text)
            end
        end
    end
    function ns.placeCalls()
        if not InCombatLockdown() then
            anchor.place()
        end
    end
    ns.every(0.5, update)
    ns.frameGroups.say = {update = function()
        ns.placeCalls()
        update()
    end}
    update()
end

-- What the game has below the minimap makes room for the list: quests fade, and the bar of a base being taken moves beside it.
local function makeRoom()
    local bar = UIWidgetBelowMinimapContainerFrame
    local away = bar and ns.borrow(bar, function() return ns.db.versus and inBattle() end, function()
        bar:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -RIGHT - WIDTH - 2 * RIGHT - ns.edgeTaken(), -topOf())
    end)
    return function()
        ns.hideQuests("battle", inBattle() or ns.isBattleSample())
        if away then
            away()
        end
    end
end

function ns.startVersus()
    xpcall(startFlags, geterrorhandler())
    startCalls()
end

function ns.startFoes()
    local room = makeRoom()
    local anchor = ns.anchor("versus", "Battleground enemies", 720, 40, WIDTH, FEW * (HEIGHT + GAP) - GAP)
    function anchor.home()
        local beside = UIParent:GetWidth() / 2 - 414 - WIDTH -- a narrow screen: just not on the frame of your target
        return "TOPRIGHT", UIParent, "TOPRIGHT", -Clamp(beside, 4, RIGHT) - ns.edgeTaken(), -topOf()
    end
    anchor.place()
    anchor.fit()
    local rows, byName, near = {}, {}, {}
    for i = 1, MOST do
        local row = CreateFrame("Button", nil, anchor.body, "SecureActionButtonTemplate")
        row:SetFrameStrata("MEDIUM") -- above the faded quests
        row:RegisterForClicks("AnyDown", "AnyUp")
        row:SetAttribute("type", "macro")
        row.bar = ns.bar(row, WIDTH, HEIGHT)
        row.bar:SetAllPoints()
        ns.hover(row, row.bar)
        row.name = ns.text(row.bar.fill, 12, "text", "OUTLINE")
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.spec = ns.text(row.bar.fill, 10, "text", "OUTLINE")
        row.spec:SetPoint("RIGHT", -6, 0)
        row.healer = ns.healerSign(row.bar.fill, 17)
        row.line = ns.outline(row)
        row:Hide()
        rows[i] = row
    end

    local small
    local function arrange(count)
        if small == (count > FEW) then
            return
        end
        small = count > FEW
        local wide, high = small and SMALL or WIDTH, small and LOW or HEIGHT
        for i, row in ipairs(rows) do
            row:SetSize(wide, high)
            row:ClearAllPoints()
            local across = small and ACROSS or 1
            row:SetPoint("TOPLEFT", (i - 1) % across * (wide + GAP), -math.floor((i - 1) / across) * (high + GAP))
            ns.fitName(row.name, row.healer, small)
            row.name:ClearAllPoints()
            row.name:SetPoint(small and "TOPLEFT" or "LEFT", small and 4 or 6, small and -4 or 0)
            row.healer:ClearAllPoints()
            row.healer:SetPoint(small and "TOPRIGHT" or "RIGHT", small and -4 or -6, small and -4 or 0)
        end
        if small then
            anchor.fit(ACROSS * (SMALL + GAP) - GAP, MOST / ACROSS * (LOW + GAP) - GAP)
        else
            anchor.fit(WIDTH, FEW * (HEIGHT + GAP) - GAP)
        end
        anchor.place()
    end

    local function drawHealth(row)
        local unit = near[row.key]
        if unit and readable(UnitExists(unit)) then
            row.bar.fill:SetMinMaxValues(0, UnitHealthMax(unit))
            row.bar.fill:SetValue(UnitHealth(unit))
            row.bar:SetAlpha(1)
        else
            row.bar.fill:SetMinMaxValues(0, 1)
            row.bar.fill:SetValue(1)
            row.bar:SetAlpha(ns.isBattleSample() and 1 or 0.45)
        end
        local target = readable(UnitExists("target")) and ns.nameKey(ns.fullName("target"))
        row.line:SetShown(target ~= nil and target == row.key)
    end

    -- Rows take clicks, so they only change out of combat.
    local function fill()
        if InCombatLockdown() then
            return
        end
        room()
        local list = not ns.db.versus and {} or ns.isBattleSample() and SAMPLE or foes()
        arrange(#list)
        wipe(byName)
        for i, row in ipairs(rows) do
            local foe = list[i]
            row.key = foe and ns.nameKey(foe.name)
            row:SetShown(foe ~= nil)
            if foe then
                byName[row.key] = row
                row:SetAttribute("macrotext", "/targetexact " .. foe.name)
                row.name:SetText(ns.forever and row.key or foe.name:match("^[^-]+"))
                row.name:SetWidth(small and SMALL - (foe.healer and 27 or 12) or WIDTH - 96)
                row.healer:SetShown(foe.healer == true)
                row.spec:SetShown(not small and not foe.healer and type(foe.spec) ~= "nil")
                if type(foe.spec) ~= "nil" then
                    row.spec:SetText(foe.spec)
                end
                if foe.class then
                    row.bar.fill:SetStatusBarColor(ns.classShade(foe.class))
                end
                drawHealth(row)
            end
        end
    end

    local function meet(unit)
        local name = readable(UnitExists(unit)) and ns.nameKey(ns.fullName(unit))
        if name and byName[name] then
            near[name] = unit
            drawHealth(byName[name])
        end
    end

    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_SCORE", "PLAYER_REGEN_ENABLED", "NAME_PLATE_UNIT_ADDED",
            "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            meet(unit)
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            for name, known in pairs(near) do
                if known == unit then
                    near[name] = nil
                    if byName[name] then
                        drawHealth(byName[name])
                    end
                end
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            for _, row in pairs(byName) do
                drawHealth(row)
            end
        else
            if event == "PLAYER_ENTERING_WORLD" then
                wipe(near)
                wipe(heals)
            end
            fill()
        end
    end)
    ns.every(0.25, function()
        for name in pairs(near) do
            if byName[name] then
                drawHealth(byName[name])
            end
        end
    end)
    ns.every(5, function()
        if inBattle() then
            RequestBattlefieldScoreData()
        end
    end)
    ns.frameGroups.versus = {update = fill}
    fill()
end
