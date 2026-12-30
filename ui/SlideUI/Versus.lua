-- The enemies of a battleground as a list: a click targets one, the bar shows the health of those that are near. Where forty come,
-- the list is about those near you, and how much of them it shows is a choice.
-- Names come from the scoreboard. Whatever the game keeps secret there or about a unit leaves its row plain.
local _, ns = ...
local readable = ns.readable
local WIDTH, HEIGHT, GAP = 190, 21, 4
local FEW = 15 -- with more than that only those near you count
-- How they stand: wide, high, beside each other, how many at most, and what is left free above them for the number.
local SHAPE = {few = {WIDTH, HEIGHT, 1, FEW, 0}, near = {120, 24, 2, 10, 22}, healers = {150, 24, 1, 6, 0}, number = {150, 24, 1, 0, 30}}
local SEATS = 14 -- in a fight a button can't change hands, so there are a few places more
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

local CROWD = {{name = "Grodan", class = "PALADIN", healer = true}, {name = "Selwyn", class = "PRIEST", healer = true}, {name = "Moonwhis", class = "DRUID", healer = true},
    {name = "Tarkas", class = "ROGUE", hits = true}, {name = "Wildorn", class = "HUNTER"}, {name = "Kaelith", class = "MAGE"}, {name = "Zulgor", class = "WARLOCK"},
    {name = "Oduin", class = "DEATHKNIGHT"}, {name = "Bram", class = "WARRIOR"}, {name = "Annfried", class = "SHAMAN"}}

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
    -- A row is a button, which only changes out of combat, and what you see of it, which always does.
    local rows, near, known, hits = {}, {}, {}, {}
    for i = 1, FEW do
        local row = CreateFrame("Button", nil, anchor.body, "SecureActionButtonTemplate")
        row:SetFrameStrata("MEDIUM") -- above the faded quests
        row:RegisterForClicks("AnyDown", "AnyUp")
        row:SetAttribute("type", "macro")
        row.view = CreateFrame("Frame", nil, anchor.body)
        row.view:SetFrameStrata("MEDIUM")
        row.view:SetAllPoints(row)
        row.view.button = row
        row.bar = ns.bar(row.view, WIDTH, HEIGHT)
        row.bar:SetAllPoints()
        ns.hover(row, row.bar)
        row.name = ns.text(row.bar.fill, 12, "text", "OUTLINE")
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.name:SetPoint("LEFT", 6, 0)
        row.spec = ns.text(row.bar.fill, 10, "text", "OUTLINE")
        row.spec:SetPoint("RIGHT", -6, 0)
        row.healer = ns.healerSign(row.bar.fill, 17)
        row.healer:SetPoint("RIGHT", -5, 0)
        row.hits = ns.picture(row.view, "all_pvp", 20)
        row.hits:SetPoint("RIGHT", row.view, "LEFT", -4, 0)
        row.line = ns.outline(row.view)
        row:Hide()
        row.view:Hide()
        rows[i] = row
    end
    local count = CreateFrame("Frame", nil, anchor.body)
    count:SetFrameStrata("MEDIUM")
    count:SetSize(150, 26)
    count.back = ns.block(count, "dark", "BACKGROUND")
    count.back:SetAllPoints()
    count.back:SetAlpha(0.6)
    count.text = ns.text(count, 13, "text", "OUTLINE")
    count.healer = ns.healerSign(count, 17)
    count.healers = ns.text(count, 13, "text", "OUTLINE")
    count.healer:SetPoint("LEFT", count.text, "RIGHT", 10, 0)
    count.healers:SetPoint("LEFT", count.healer, "RIGHT", 4, 0)
    count:Hide()

    local shape
    local function arrange(kind)
        if shape == kind then
            return
        end
        shape = kind
        local wide, high, across, most, above = unpack(SHAPE[kind])
        for i, row in ipairs(rows) do
            row:SetSize(wide, high)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", (i - 1) % across * (wide + GAP), -above - math.floor((i - 1) / across) * (high + GAP))
            row.name:SetWidth(kind == "few" and wide - 96 or wide - 34)
        end
        count.back:SetShown(kind == "number")
        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT")
        count.text:ClearAllPoints()
        count.text:SetPoint("LEFT", kind == "number" and 10 or 6, 0)
        count:SetWidth(kind == "number" and wide or across * (wide + GAP) - GAP)
        anchor.fit(across * (wide + GAP) - GAP, math.max(26, above + math.ceil(most / across) * (high + GAP) - GAP))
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

    local function draw(row, foe)
        local key = foe and ns.nameKey(foe.name)
        row.foe, row.key, row.gone = foe, key, nil
        row.view:SetShown(foe ~= nil)
        if not foe then
            return
        end
        row.name:SetText(ns.forever and key or foe.name:match("^[^-]+"))
        row.healer:SetShown(foe.healer == true)
        row.spec:SetShown(shape == "few" and not foe.healer and type(foe.spec) ~= "nil")
        if type(foe.spec) ~= "nil" then
            row.spec:SetText(foe.spec)
        end
        row.hits:SetShown(shape == "healers" and (foe.hits or hits[key] ~= nil))
        if foe.class then
            row.bar.fill:SetStatusBarColor(ns.classShade(foe.class))
        end
        drawHealth(row)
    end
    local function arm(row) -- out of combat
        row:SetShown(row.foe ~= nil)
        if row.foe then
            row:SetAttribute("macrotext", "/targetexact " .. row.foe.name)
        end
    end

    -- Where forty come: who of those near you is in the list, healers first. In a fight everybody keeps his place, somebody new
    -- takes one no button belongs to, and can be clicked after the fight. A click never hits another than the one you see.
    local HELD = 3 -- seconds somebody stays who no longer looks at you, or is out of sight
    local function gather()
        local list, healers, all, now = {}, 0, 0, GetTime()
        for key, unit in pairs(near) do
            local foe = known[key]
            if foe and readable(UnitIsDeadOrGhost(unit)) ~= true then
                all = all + 1
                healers = healers + (foe.healer and 1 or 0)
                if readable(UnitIsUnit(unit .. "target", "player")) == true then
                    hits[key] = now
                elseif hits[key] and now - hits[key] > HELD then
                    hits[key] = nil
                end
                if shape == "near" or shape == "healers" and (foe.healer or hits[key]) then
                    list[#list + 1] = foe
                end
            end
        end
        table.sort(list, function(a, b)
            if a.healer ~= b.healer then
                return a.healer == true
            elseif a.class ~= b.class then
                return (a.class or "") < (b.class or "")
            end
            return a.name < b.name
        end)
        return list, all, healers
    end
    local function settle()
        local sample = ns.isBattleSample()
        local list, all, healers, now, fight = {}, 0, 0, GetTime(), InCombatLockdown()
        if sample then
            for _, foe in ipairs(CROWD) do
                healers = healers + (foe.healer and 1 or 0)
                list[#list + 1] = (shape == "near" or shape == "healers" and (foe.healer or foe.hits)) and foe or nil
            end
            all = 12
        else
            list, all, healers = gather()
        end
        local most, there, shown = SHAPE[shape][4], {}, 0
        if fight or anchor.body:IsMouseOver() then -- nothing moves away from under the mouse
            for _, foe in ipairs(list) do
                there[foe.name] = foe
            end
            for _, row in ipairs(rows) do
                local foe = row.foe
                if foe and there[foe.name] then
                    there[foe.name], row.gone = nil, nil
                elseif foe then
                    row.gone = row.gone or now
                    if now - row.gone > HELD then
                        draw(row)
                    end
                end
                shown = shown + (row.foe and 1 or 0)
            end
            for _, foe in ipairs(list) do
                local free
                for i = 1, there[foe.name] and shown < most and SEATS or 0 do
                    local row = rows[i]
                    local own = row:IsShown() and row.armed and row.armed.name == foe.name
                    if not row.foe and (own or not free and not (fight and row:IsShown())) then
                        free = row
                        if own then
                            break
                        end
                    end
                end
                if free then
                    draw(free, foe)
                    shown = shown + 1
                end
            end
        else
            for i, row in ipairs(rows) do
                local foe = i <= most and list[i] or nil
                if row.foe ~= foe then
                    draw(row, foe)
                end
            end
        end
        for _, row in ipairs(rows) do
            if row.foe then
                row.hits:SetShown(shape == "healers" and (row.foe.hits or hits[row.key] ~= nil))
                drawHealth(row)
            end
            if not fight and (row.armed ~= row.foe or row:IsShown() ~= (row.foe ~= nil)) then
                arm(row)
                row.armed = row.foe
            end
        end
        count:SetShown(shape ~= "healers" and all > 0)
        count.text:SetText(all .. " near")
        count.healers:SetText(healers)
        count.healer:SetShown(shape == "number" and healers > 0)
        count.healers:SetShown(shape == "number" and healers > 0)
    end

    -- Rows take clicks, so they only change out of combat.
    local function fill()
        if InCombatLockdown() then
            return
        end
        room()
        local sample = ns.isBattleSample()
        local list = not ns.db.versus and {} or sample and (ns.page == "foes" and CROWD or SAMPLE) or foes()
        wipe(known)
        for _, foe in ipairs(list) do
            known[ns.nameKey(foe.name)] = foe
        end
        if #list > FEW or list == CROWD then
            arrange(ns.db.versusMany)
            for _, row in ipairs(rows) do -- the scoreboard knows them anew
                if row.foe and known[row.key] then
                    row.foe = known[row.key]
                elseif row.foe then
                    draw(row)
                end
            end
            settle()
            return
        end
        arrange("few")
        count:Hide()
        for i, row in ipairs(rows) do
            draw(row, list[i])
            arm(row)
            row.armed = row.foe
        end
    end

    local function meet(unit)
        local name = inBattle() and readable(UnitExists(unit)) and ns.nameKey(ns.fullName(unit))
        if name then
            near[name] = unit
        end
    end
    local function drawAll()
        if shape ~= nil and shape ~= "few" then
            settle()
            return
        end
        for _, row in ipairs(rows) do
            if row.foe then
                drawHealth(row)
            end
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
            drawAll()
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            for name, plate in pairs(near) do
                if plate == unit then
                    near[name] = nil
                end
            end
            drawAll()
        elseif event == "PLAYER_TARGET_CHANGED" then
            drawAll()
        else
            if event == "PLAYER_ENTERING_WORLD" then
                wipe(near)
                wipe(heals)
                wipe(hits)
            end
            fill()
        end
    end)
    ns.every(0.25, function()
        if next(near) or shape ~= "few" then
            drawAll()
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

-- The page of it: the same few enemies as each of the three shows them.
function ns.foesPage(on)
    local function drawn(way)
        return function(frame)
            local function bar(x, y, wide, class, part, healer)
                local one = ns.bar(frame, wide, 12)
                one:SetSize(wide, 12)
                one:SetPoint("CENTER", x, y)
                one.fill:SetStatusBarColor(ns.classShade(class))
                one.fill:SetMinMaxValues(0, 1)
                one.fill:SetValue(part)
                if healer then
                    ns.healerSign(one.fill, 11):SetPoint("RIGHT", -2, 0)
                end
            end
            if way == "near" then
                for i, foe in ipairs({CROWD[1], CROWD[2], CROWD[4], CROWD[5], CROWD[6], CROWD[7]}) do
                    bar(i % 2 == 1 and -26 or 26, 16 - math.floor((i - 1) / 2) * 16, 48, foe.class, 1 - i % 4 * 0.2, foe.healer)
                end
            elseif way == "healers" then
                for i, foe in ipairs({CROWD[1], CROWD[2], CROWD[4]}) do
                    bar(6, 16 - (i - 1) * 16, 72, foe.class, 1 - i * 0.2, foe.healer)
                end
                ns.picture(frame, "all_pvp", 14):SetPoint("CENTER", -40, -16)
            else
                local number, sign, healers = ns.text(frame, 13), ns.healerSign(frame, 16), ns.text(frame, 13)
                number:SetPoint("CENTER", -20, 0)
                number:SetText("12 near")
                sign:SetPoint("LEFT", number, "RIGHT", 8, 0)
                healers:SetPoint("LEFT", sign, "RIGHT", 3, 0)
                healers:SetText("3")
            end
        end
    end
    ns.kit.pictures(on, "versusMany", "With more than 15 enemies", "Only those near you count then. Who comes near during a fight can be clicked after it.", {
        {"near", "Everybody near", drawn("near"), "Healers first, 10 at most"}, {"healers", "Healers and attackers", drawn("healers"), "Swords: they attack you"},
        {"number", "Only how many", drawn("number"), "And how many of them heal"}})
end
