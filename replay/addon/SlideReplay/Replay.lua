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
    _G[OPTIONS][key] = on
end

local function loadOptions()
    -- Whoever has the small addon has the app. Slide UI is also for people without it.
    local app = ADDON == "SlideReplay"
    _G[OPTIONS] = _G[OPTIONS] or (app and {recording = true, phone = true} or {})
end

-- Below the minimap in arenas: a warning if WoW writes no combat log. An addon can't see the recording itself.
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

-- Other addons may switch the log off, so it is checked every few seconds until the arena is left.
local tried = false
local function keepLogging()
    local _, kind = GetInstanceInfo()
    local on = SlideReplay.IsOn("recording")
    if kind ~= "arena" or not on then
        sign:Hide()
    end
    if kind ~= "arena" then
        return
    end
    -- Goes on while switched off, so switching it on during an arena works.
    C_Timer.After(5, keepLogging)
    if not on then
        return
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

local function number(value)
    if value == nil or (issecretvalue and issecretvalue(value)) then
        return 0
    end
    return math.floor(tonumber(value) or 0)
end

local function saveScore()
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
                            for power = 11, 0, -1 do
                                bits[#bits + 1] = math.floor(math.abs(change) / 2 ^ power) % 2
                            end
                            for bit = 7, 19 do
                                bits[#bits + 1] = 1 - bits[bit]
                            end
                            signal(bits)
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

-- Tells the app about a queue pop or your rating change. A screenshot is the only file WoW writes at once, so one is taken
-- with a small marker in the corner, cells of 12 pixels. Pop: 100110, the kind of queue in two bits (0: no phone alert), the
-- seconds to accept in seven, the same nine inverted. Rating: 110100, a bit for minus, the change in twelve bits, the same thirteen inverted.
local KINDS = {RATEDSHUFFLE = 1, BRAWLSHUFFLE = 1, ARENA = 2, ARENASKIRMISH = 2}
local marker, cells, popped = CreateFrame("Frame"), {}, {}
marker:SetFrameStrata("TOOLTIP")
marker:SetFrameLevel(9999)
marker:SetSize(384, 12)
marker:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
marker:Hide()
for i = 1, 32 do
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
    elseif event == "PLAYER_ENTERING_WORLD" then
        slot, ended, change = nil, nil, nil
        marker:Hide()
        keepLogging()
    elseif event == "PVP_MATCH_COMPLETE" then
        ended = time()
        RequestBattlefieldScoreData()
    elseif event == "UPDATE_BATTLEFIELD_STATUS" then
        checkQueues()
    elseif event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
        marker:Hide()
    else
        saveScore()
    end
end)
