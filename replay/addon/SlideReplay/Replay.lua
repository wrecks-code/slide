-- What the app Slide Replay on the PC needs from the game: the combat log, rating changes and queue pops.
-- The same file is part of the small addon Slide Replay and of Slide UI. Either is enough; with both there, the small one,
-- which loads first, does the work.
local ADDON = ...
if SlideReplay then
    return
end
SlideReplay = {home = ADDON}
local OPTIONS, SCORES = ADDON .. "Options", ADDON .. "DB"

function SlideReplay.IsOn(key)
    return _G[OPTIONS][key] == true
end

function SlideReplay.SetOn(key, on)
    _G[OPTIONS][key], _G[OPTIONS].at = on, time() -- the later choice counts if the other addon comes back with older ones
end

local function loadOptions()
    -- Whoever has the small addon has the app. Slide UI is also for people without it.
    local app = ADDON == "SlideReplay"
    _G[OPTIONS] = _G[OPTIONS] or (app and {recording = true, phone = true} or {})
end

-- Below the minimap in arenas and battlegrounds: a warning if WoW writes no combat log. An addon can't see the recording itself.
local sign = CreateFrame("Frame", nil, UIParent)
SlideReplay.sign = sign
sign:SetSize(110, 16)
sign:SetPoint("TOP", Minimap, "BOTTOM", 0, -18)
sign:Hide()
sign.icon = sign:CreateTexture(nil, "ARTWORK")
sign.icon:SetSize(14, 14)
sign.icon:SetPoint("LEFT")
sign.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\icon")
sign.text = sign:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sign.text:SetPoint("LEFT", sign.icon, "RIGHT", 5, 0)

local function readable(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end

local function number(value)
    if value == nil or (issecretvalue and issecretvalue(value)) then
        return 0
    end
    return math.floor(tonumber(value) or 0)
end

-- What the combat log leaves out of a battleground: which kind it is, the score and the bases as they change, who won and the
-- scoreboard. Every line begins with B1, then come, parted by |: when we looked first, when it was over (0: left before), the map, the kind, our side
-- (0 Horde, 1 Alliance), who won, the most points, "seconds:ours:theirs" for every change of the score, "seconds:state:name" for every change of a
-- base (0 nobody's, 1 ours, 2 theirs, 3 we take it, 4 they take it), "value:name" of what only this map counts for you, and the players.
local BLITZ, RATED, BRAWL, KEPT = 2, 1, 3, 40
-- What the sign of a base on the map looks like, as numbers and as names of pictures: taken by the Horde (0) or the Alliance (1), and theirs.
local TAKING, HELD = {}, {}
local function signs(list, side, ...)
    for _, sign in ipairs({...}) do
        list[sign] = side
    end
end
signs(TAKING, 1, 4, 9, 17, 22, 27, 32, 37, 137, 142, 147, 152, 208, 213, 218)
signs(TAKING, 0, 12, 14, 19, 24, 29, 34, 39, 139, 144, 149, 154, 209, 214, 219)
signs(HELD, 1, 11, 15, 18, 23, 28, 33, 38, 136, 141, 146, 151, 205, 210, 215)
signs(HELD, 0, 10, 13, 20, 25, 30, 35, 40, 138, 143, 148, 153, 206, 211, 216)
local PICTURES = {["^eots_cappts%-lefticon%d%-state1$"] = {TAKING, 1}, ["^eots_cappts%-righticon%d%-state1$"] = {TAKING, 0},
    ["^eots_cappts%-lefticon%d%-state2$"] = {HELD, 1}, ["^eots_cappts%-righticon%d%-state2$"] = {HELD, 0},
    ["^cappts%-.*assaulted%-alliance$"] = {TAKING, 1}, ["^cappts%-.*assaulted%-horde$"] = {TAKING, 0},
    ["^cappts%-.*controlled%-alliance$"] = {HELD, 1}, ["^cappts%-.*controlled%-horde$"] = {HELD, 0}}
local ASHRAN = 1191 -- the same signs mean other things there
local battle

local function plain(text)
    return (tostring(text):gsub("[|;:\"\\%c]", " "))
end

local function stateOf(info, ours)
    local sign, picture = readable(info.textureIndex), readable(info.atlasName)
    local list, side = nil, nil
    for pattern, found in pairs(picture and PICTURES or {}) do
        if picture:lower():find(pattern) then
            list, side = found[1], found[2]
        end
    end
    if not list and sign then
        list = TAKING[sign] and TAKING or HELD
        side = list[sign]
    end
    if side == nil then
        return 0
    end
    return (side == ours and 1 or 2) + (list == TAKING and 2 or 0)
end

local function lookAtBattle()
    local zone, ours = select(8, GetInstanceInfo()), readable(GetBattlefieldArenaFaction())
    battle = battle or {since = time(), zone = zone, kind = 0, most = 0, points = {}, bases = {}, seen = {}}
    battle.ours = ours or battle.ours
    battle.kind = C_PvP.IsSoloRBG() and BLITZ or C_PvP.IsRatedBattleground() and RATED or C_PvP.IsInBrawl() and BRAWL or battle.kind
    if battle.over or readable(C_PvP.GetActiveMatchState()) ~= Enum.PvPMatchState.Engaged then
        return
    end
    local at = time() - battle.since
    for _, widget in ipairs(C_UIWidgetManager.GetAllWidgetsBySetID(C_UIWidgetManager.GetTopCenterWidgetSetID())) do
        local info = widget.widgetType == Enum.UIWidgetVisualizationType.DoubleStatusBar and C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo(widget.widgetID)
        local left, right, most = info and readable(info.leftBarValue), info and readable(info.rightBarValue), info and readable(info.leftBarMax)
        if left and right and most then
            -- The Alliance is on the left.
            local score = battle.ours == 1 and left .. ":" .. right or right .. ":" .. left
            if score ~= battle.score then
                battle.score, battle.most = score, most
                battle.points[#battle.points + 1] = at .. ":" .. score
            end
            break
        end
    end
    local map = zone ~= ASHRAN and C_Map.GetBestMapForUnit("player")
    for _, id in ipairs(map and C_AreaPoiInfo.GetAreaPOIForMap(map) or {}) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(map, id)
        local name = info and readable(info.name)
        if name then
            local state = stateOf(info, battle.ours)
            -- What nobody ever holds, such as a graveyard or a flag, is no base.
            if battle.seen[name] ~= state and (state > 0 or battle.seen[name]) then
                battle.seen[name] = state
                battle.bases[#battle.bases + 1] = at .. ":" .. state .. ":" .. plain(name)
            end
        end
    end
end

-- The scoreboard has the name of a spec, in the language of the game and for men and women.
local function specOf(class, name)
    for id = 1, GetNumClasses() do
        local _, file = GetClassInfo(id)
        for i = 1, file == class and C_SpecializationInfo.GetNumSpecializationsForClassID(id) or 0 do
            local spec = GetSpecializationInfoForClassID(id, i)
            for sex = 2, 3 do
                if spec and select(2, GetSpecializationInfoByID(spec, sex)) == name then
                    return spec
                end
            end
        end
    end
    return 0
end

local function saveBattle(players, own)
    local list = _G[SCORES] or {}
    _G[SCORES] = list
    if not battle.line then
        -- Up to 80 players each, so only the last ones stay. The app has read the others.
        local count = 0
        for i = #list, 1, -1 do
            if list[i]:sub(1, 3) == "B1|" then
                count = count + 1
                if count >= KEPT then
                    table.remove(list, i)
                end
            end
        end
    end
    battle.line = battle.line or #list + 1
    list[battle.line] = table.concat({"B1", battle.since, battle.over or 0, battle.zone, battle.kind, battle.ours or "", battle.winner or "", battle.most,
        table.concat(battle.points, ";"), table.concat(battle.bases, ";"), table.concat(own or {}, ";"), table.concat(players or {}, ";")}, "|")
end

-- Left before the end, or /reload in the middle.
local function keepBattle()
    if battle and not battle.line and #battle.points > 0 then
        saveBattle()
    end
end

-- Other addons may switch the log off, so it is checked every few seconds until the arena or battleground is left.
local tried = false
local function keepLogging()
    local _, kind = GetInstanceInfo()
    local on, inside = SlideReplay.IsOn("recording"), kind == "arena" or kind == "pvp"
    if not inside or not on then
        sign:Hide()
    end
    if not inside then
        return
    end
    -- Goes on while switched off, so switching it on during an arena works.
    C_Timer.After(5, keepLogging)
    if not on then
        return
    end
    if kind == "pvp" then
        lookAtBattle()
    end
    if not InCombatLockdown() and C_CVar.GetCVar("advancedCombatLogging") ~= "1" then
        C_CVar.SetCVar("advancedCombatLogging", "1")
    end
    local off = not LoggingCombat()
    if off then
        LoggingCombat(true)
    end
    -- During a match the game says no although it writes, so only the time before counts, and only trouble is shown.
    local running = readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged
    sign.text:SetText("Combat log OFF")
    sign:SetShown(not running and off and tried)
    tried = off -- switching it on takes a moment
end

-- The combat log only has ratings from before a match. One line per match: end time|guid:rating:change:mmr,...
local slot, ended, change, signal

-- A number as so many bits, the highest first, behind the ones that are there.
local function add(bits, value, size)
    for power = size - 1, 0, -1 do
        bits[#bits + 1] = math.floor(value / 2 ^ power) % 2
    end
end

local function invert(bits)
    for bit = 7, #bits do
        bits[#bits + 1] = 1 - bits[bit]
    end
    return bits
end

-- Once a battleground is over nothing on its scoreboard is secret any more.
local function saveBoard()
    local players, own, me = {}, {}, UnitGUID("player")
    for i = 1, GetNumBattlefieldScores() do
        local score = C_PvP.GetScoreInfo(i)
        if score and readable(score.guid) then
            players[#players + 1] = table.concat({score.guid, number(score.faction), score.classToken or "", specOf(score.classToken, readable(score.talentSpec)),
                number(score.killingBlows), number(score.honorableKills), number(score.deaths), number(score.damageDone), number(score.healingDone),
                number(score.rating), number(score.ratingChange), number(score.prematchMMR), plain(readable(score.name) or "")}, ":")
            if score.guid == me then
                change = number(score.ratingChange)
                for _, stat in ipairs(score.stats or {}) do
                    own[#own + 1] = number(stat.pvpStatValue) .. ":" .. plain(readable(stat.name) or "")
                end
            end
        end
    end
    if #players > 0 then
        saveBattle(players, own)
    end
end

-- Won, which kind and the rating change, for the app to know at once. The scoreboard follows with the file WoW writes on logout.
local function tellBattle()
    if not battle or not battle.over then
        return
    end
    local bits, up = {1, 0, 1, 0, 1, 0}, change or 0
    add(bits, battle.winner == battle.ours and 1 or battle.winner == 1 - (battle.ours or 0) and 2 or 3, 2)
    add(bits, battle.kind, 2)
    add(bits, up < 0 and 1 or 0, 1)
    add(bits, math.abs(up), 12)
    signal(invert(bits))
end

local function saveScore()
    if battle and battle.over and SlideReplay.IsOn("recording") then
        saveBoard()
        return
    end
    if not SlideReplay.IsOn("recording") or not ended or not C_PvP.IsRatedArena() and not C_PvP.IsRatedSoloShuffle() then
        return
    end
    local players, me = {}, UnitGUID("player")
    for i = 1, GetNumBattlefieldScores() do
        local score = C_PvP.GetScoreInfo(i)
        if score and score.guid and not (issecretvalue and issecretvalue(score.guid)) then
            players[#players + 1] = ("%s:%d:%d:%d"):format(score.guid, number(score.rating), number(score.ratingChange), number(score.prematchMMR))
            if score.guid == me and (number(score.rating) > 0 or number(score.ratingChange) ~= 0) then
                -- The first scoreboard may still be without the change, so it is told two seconds later.
                if not change then
                    C_Timer.After(2, function()
                        if change then
                            local bits = {1, 1, 0, 1, 0, 0, change < 0 and 1 or 0}
                            add(bits, math.abs(change), 12)
                            signal(invert(bits))
                        end
                    end)
                end
                change = number(score.ratingChange)
            end
        end
    end
    if #players > 0 then
        local list = _G[SCORES] or {}
        _G[SCORES] = list
        slot = slot or #list + 1
        list[slot] = ended .. "|" .. table.concat(players, ",")
    end
end

-- Tells the app about a queue pop, your rating change or the end of a battleground. A screenshot is the only file WoW writes at once, so one is taken
-- with a small marker in the corner, cells of 12 pixels. Pop: 100110, the kind of queue in two bits (0: no phone alert), the
-- seconds to accept in seven, the same nine inverted. Rating: 110100, a bit for minus, the change in twelve bits, the same thirteen inverted.
-- Battleground: 101010, two bits for won, lost or even (1 to 3), two for its kind, then the rating as above, the same seventeen inverted.
local KINDS = {RATEDSHUFFLE = 1, BRAWLSHUFFLE = 1, ARENA = 2, ARENASKIRMISH = 2}
local marker, cells, popped = CreateFrame("Frame"), {}, {}
marker:SetFrameStrata("TOOLTIP")
marker:SetFrameLevel(9999)
marker:SetSize(480, 12)
marker:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
marker:Hide()
for i = 1, 40 do
    cells[i] = marker:CreateTexture(nil, "OVERLAY")
    cells[i]:SetSize(12, 12)
    cells[i]:SetPoint("TOPLEFT", (i - 1) * 12, 0)
end

function signal(bits)
    for i, cell in ipairs(cells) do
        local bit = bits[i] or 0
        cell:SetColorTexture(bit, bit, bit, bits[i] and 1 or 0)
    end
    local _, height = GetPhysicalScreenSize()
    marker:SetScale(768 / height)
    marker:Show()
    C_Timer.After(3, function() marker:Hide() end)
    -- Handing over Screenshot itself fails: timers only take functions written in Lua.
    C_Timer.After(0.1, function() Screenshot() end)
end

local function checkQueues()
    for i = 1, GetMaxBattlefieldID() do
        local status, _, _, _, _, queue = GetBattlefieldStatus(i)
        local wanted = SlideReplay.IsOn("phone") or SlideReplay.IsOn("recording")
        if status == "confirm" and not popped[i] and wanted then
            local kind = SlideReplay.IsOn("phone") and (KINDS[queue] or 3) or 0
            local said = kind * 128 + math.max(0, math.min(math.floor(GetBattlefieldPortExpiration(i) or 0), 127))
            local bits = {1, 0, 0, 1, 1, 0}
            for place = 8, 0, -1 do
                local bit = math.floor(said / 2 ^ place) % 2
                bits[15 - place], bits[24 - place] = bit, 1 - bit
            end
            signal(bits)
        end
        popped[i] = status == "confirm"
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("PVP_MATCH_COMPLETE")
frame:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
frame:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
frame:RegisterEvent("SCREENSHOT_SUCCEEDED")
frame:RegisterEvent("SCREENSHOT_FAILED")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            loadOptions()
        end
    elseif event == "PLAYER_LOGIN" then
        if SlideReplay.start then
            SlideReplay.start()
        end
    elseif event == "PLAYER_LOGOUT" then
        keepBattle()
    elseif event == "PLAYER_ENTERING_WORLD" then
        keepBattle()
        slot, ended, change, battle = nil, nil, nil, nil
        marker:Hide()
        keepLogging()
    elseif event == "PVP_MATCH_COMPLETE" then
        ended = time()
        if battle then
            battle.over, battle.winner = ended, readable(name)
            C_Timer.After(2, tellBattle)
        end
        RequestBattlefieldScoreData()
    elseif event == "UPDATE_BATTLEFIELD_STATUS" then
        checkQueues()
    elseif event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
        marker:Hide()
    else
        saveScore()
    end
end)
