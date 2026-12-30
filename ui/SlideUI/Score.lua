-- Battlegrounds: who wins if nothing changes, with what score and when, and how long until a base is taken.
local _, ns = ...
local readable = ns.readable
local WINDOW, ENOUGH = 20, 8 -- seconds the pace is taken from, and the least it needs
local SMALLEST = 100 -- fewer points to win means flags, there is no pace in those

-- What a base's sign on the map looks like while the Alliance or the Horde takes it.
local TAKING = {}
for _, sign in ipairs({4, 9, 17, 22, 27, 32, 37, 137, 142, 147, 152, 208, 213, 218}) do
    TAKING[sign] = 1
end
for _, sign in ipairs({12, 14, 19, 24, 29, 34, 39, 139, 144, 149, 154, 209, 214, 219}) do
    TAKING[sign] = 0
end
-- The same as pictures by name, in the rated Eye of the Storm and in Slayer's Rise.
local TAKING_PICTURES = {["^eots_cappts%-lefticon%d%-state1$"] = 1, ["^eots_cappts%-righticon%d%-state1$"] = 0,
    ["^cappts%-.*assaulted%-alliance$"] = 1, ["^cappts%-.*assaulted%-horde$"] = 0}
-- And once it is theirs.
local HELD = {}
for _, sign in ipairs({11, 15, 18, 23, 28, 33, 38, 136, 141, 146, 151, 205, 210, 215}) do
    HELD[sign] = 1
end
for _, sign in ipairs({10, 13, 20, 25, 30, 35, 40, 138, 143, 148, 153, 206, 211, 216}) do
    HELD[sign] = 0
end
local EYE_OF_THE_STORM = 968
local RUNS_OUT = {[2107] = true, [2245] = true} -- Arathi Basin and Deepwind Gorge: in Blitz a base is only held for a while
local HELD_FOR = 50
-- Seconds until a base is theirs, where it isn't a minute. What a match shows to be different is remembered.
local ALTERAC = ns.forever and 300 or 240
local LASTS = {[30] = ALTERAC, [2197] = ALTERAC}
local ASHRAN = 1191 -- the same signs mean other things there
local TOP, LINE, LINES = 72, 24, 5
local paced, based = false, false -- whether this battleground has points with a pace, and bases

local function runsOut()
    return C_PvP.IsSoloRBG() and RUNS_OUT[select(8, GetInstanceInfo())] == true
end

-- Who takes the base with this sign, else who holds it.
local function sides(info)
    local sign, picture = readable(info.textureIndex), readable(info.atlasName)
    for pattern, side in pairs(picture and TAKING_PICTURES or {}) do
        if picture:find(pattern) then
            return side
        end
    end
    if sign then
        return TAKING[sign], HELD[sign]
    end
end

-- samples: {time, ours, theirs}, oldest first. Returns whether we win ("even" if nobody does), both final scores and the seconds left.
function ns.outlook(samples, most)
    local first, last = samples[1], samples[#samples]
    local span = last and last[1] - first[1] or 0
    if span < ENOUGH or last[2] >= most or last[3] >= most then
        return nil
    end
    local ours, theirs = (last[2] - first[2]) / span, (last[3] - first[3]) / span
    local we = ours > 0 and (most - last[2]) / ours or math.huge
    local they = theirs > 0 and (most - last[3]) / theirs or math.huge
    local left = math.min(we, they)
    if left == math.huge then
        return nil
    end
    local a, b = math.min(most, math.floor(last[2] + ours * left + 0.5)), math.min(most, math.floor(last[3] + theirs * left + 0.5))
    return a == b and "even" or we < they, a, b, left
end

-- The game's own score at the top: left edge, lower edge, width, height.
local function gameScore()
    local game = UIWidgetTopCenterContainerFrame
    if game:IsShown() and next(game.widgetFrames or {}) ~= nil then
        return ns.rectOf(game)
    end
end

-- Below what the game itself shows at the top.
local function top()
    if ns.isBattleSample() and select(2, IsInInstance()) ~= "pvp" then
        return TOP
    end
    local _, bottom = gameScore()
    return math.min(math.max(TOP, bottom and UIParent:GetHeight() - bottom + 8 or 0), 150)
end

-- Where the flag carriers begin: below the score and the bases, or in their place.
function ns.belowScore()
    if ns.isBattleSample() then
        return top() + LINE + 4
    end
    return top() + (paced and based and 3 * LINE + 4 or 0)
end

local function points()
    if select(2, IsInInstance()) ~= "pvp" then
        paced = false
        return nil
    end
    local fighting = readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged
    for _, widget in ipairs(C_UIWidgetManager.GetAllWidgetsBySetID(C_UIWidgetManager.GetTopCenterWidgetSetID())) do
        if widget.widgetType == Enum.UIWidgetVisualizationType.DoubleStatusBar then
            local info = C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo(widget.widgetID)
            local most = info and readable(info.leftBarMax)
            local left, right = info and readable(info.leftBarValue), info and readable(info.rightBarValue)
            if most and left and right and most >= SMALLEST then
                paced = true
                if not fighting then
                    return nil
                end
                -- The Alliance is on the left.
                if GetBattlefieldArenaFaction() == 1 then
                    return left, right, most
                end
                return right, left, most
            end
        end
    end
end

-- The bases being taken, and in Blitz those that will be open again, the next one first. taken remembers when each began;
-- what was already so on arrival has no known end.
local taken, looked = {}, false
local function bases()
    local list, seen = {}, {}
    local map = select(2, IsInInstance()) == "pvp" and C_Map.GetBestMapForUnit("player")
    if not map then
        wipe(taken)
        looked, based = false, false
        return list
    end
    local zone = select(8, GetInstanceInfo())
    if zone == ASHRAN then
        return list
    end
    ns.saved.baseSeconds = ns.saved.baseSeconds or {}
    local opens = runsOut()
    local lasts = C_PvP.IsSoloRBG() and zone ~= EYE_OF_THE_STORM and 30 or ns.saved.baseSeconds[zone] or LASTS[zone] or 60
    local signs = C_AreaPoiInfo.GetAreaPOIForMap(map)
    based = #signs > 0
    for _, id in ipairs(signs) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(map, id)
        local side, held
        if info then
            side, held = sides(info)
        end
        local open = side == nil and held ~= nil and opens
        local before = held and taken[readable(info.name) or ""]
        if before and before.began and before.side == held and not before.open and not C_PvP.IsSoloRBG() then
            local took = math.floor(GetTime() - before.began + 0.5)
            if took > 20 and math.abs(took - lasts) > 3 then
                ns.saved.baseSeconds[zone] = took
            end
        end
        side = open and held or side
        local name = side and readable(info.name)
        if name then
            seen[name] = true
            local known = taken[name]
            if not known or known.side ~= side or known.open ~= open then
                local seconds = open and HELD_FOR or lasts
                known = {side = side, name = name, open = open, began = looked and GetTime() or nil, ends = looked and GetTime() + seconds or nil, lasts = seconds}
                taken[name] = known
            end
            local left = not open and readable(C_AreaPoiInfo.GetAreaPOISecondsLeft(id)) or 0 -- some the game times itself
            if left > 0 then
                known.ends, known.lasts = GetTime() + left, math.max(known.lasts, left)
            end
            if known.ends and known.ends > GetTime() then
                list[#list + 1] = known
            end
        end
    end
    for name in pairs(taken) do
        if not seen[name] then
            taken[name] = nil
        end
    end
    looked = looked or #signs > 0
    table.sort(list, function(a, b) return a.ends < b.ends end)
    return list
end

local function start()
    xpcall(ns.startVersus, geterrorhandler())
    if PVPMatchScoreboard then -- during a match the game's own back lets the fight shine through its numbers
        ns.glassBehind(PVPMatchScoreboard.Content, true)
    end
    -- Who wins and when, beside the score it belongs to: a cup or a broken heart, the time, and the score then.
    local anchor = ns.anchor("score", "Battleground", 260, 420, 130, 34)
    function anchor.home()
        local left, bottom, width, height
        if not ns.isBattleSample() then
            left, bottom, width, height = gameScore()
        end
        if left then
            return "LEFT", UIParent, "BOTTOMLEFT", left + width + 10, bottom + height / 2
        end
        return "TOP", UIParent, "TOP", 0, -34
    end
    anchor.place()
    anchor.fit()
    local panel = CreateFrame("Frame", nil, anchor.body)
    panel:SetAllPoints()
    local sign = ns.picture(panel, "won", 30)
    sign:SetPoint("LEFT")
    local result = ns.text(panel, 20, "text", "OUTLINE")
    result:SetPoint("TOPLEFT", sign, "TOPRIGHT", 8, 4)
    local final = ns.text(panel, 12, "soft", "OUTLINE")
    final:SetPoint("BOTTOMLEFT", sign, "BOTTOMRIGHT", 8, -4)

    -- Bases on their way: a shield for yours, swords for theirs, with a thin line that fills up.
    local base = ns.anchor("bases", "Bases", 260, 380, 190, 3 * LINE)
    function base.home()
        return "TOP", UIParent, "TOP", 0, -top()
    end
    base.place()
    base.fit()
    local lines = {}
    for i = 1, LINES do
        local line = CreateFrame("Frame", nil, base.body)
        line:SetSize(190, 20)
        line:SetPoint("TOP", 0, -(i - 1) * LINE)
        line.sign = ns.picture(line, "guard", 18)
        line.sign:SetPoint("LEFT")
        line.time = ns.text(line, 14, "text", "OUTLINE")
        line.time:SetPoint("RIGHT", 0, 1)
        line.name = ns.text(line, 13, "text", "OUTLINE")
        line.name:SetPoint("LEFT", line.sign, "RIGHT", 6, 1)
        line.name:SetPoint("RIGHT", line, -40, 1)
        line.name:SetJustifyH("LEFT")
        line.name:SetWordWrap(false)
        line.fill = CreateFrame("StatusBar", nil, line)
        line.fill:SetPoint("BOTTOMLEFT", line.sign, "BOTTOMRIGHT", 6, 0)
        line.fill:SetPoint("BOTTOMRIGHT")
        line.fill:SetHeight(2)
        line.fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        line.fill:SetMinMaxValues(0, 1)
        local rest = ns.block(line.fill, "dark", "BACKGROUND")
        rest:SetAllPoints()
        lines[i] = line
    end
    local function drawBases()
        local now, list = GetTime(), nil
        if ns.isBattleSample() then
            list = {{name = "Farm", side = GetBattlefieldArenaFaction(), ends = now + 21, lasts = 60}}
        else
            list = bases()
        end
        local most = paced and UnitExists("arena1") and 3 or LINES -- the flag carriers come below
        for i, line in ipairs(lines) do
            local base = i <= most and list[i] or nil
            line:SetShown(base ~= nil)
            if base then
                local ours = base.side == GetBattlefieldArenaFaction()
                ns.setSign(line.sign, ours and "guard" or "all_pvp")
                line.fill:SetStatusBarColor(unpack(ns.COLORS[ours and "us" or "them"]))
                line.fill:SetValue(1 - (base.ends - now) / base.lasts)
                line.name:SetText(base.name .. (base.open and " opens" or ""))
                line.ours = ours
                local left = math.ceil(base.ends - now)
                line.time:SetText(left > 60 and ("%d:%02d"):format(left / 60, left % 60) or left)
            end
        end
    end
    local samples = {}
    local function draw(win, ours, theirs, left)
        panel:SetShown(ours ~= nil)
        if ours then
            sign:SetShown(win ~= "even")
            ns.setSign(sign, win and "won" or "lost")
            result:SetText(("%d:%02d"):format(left / 60, left % 60))
            final:SetText(("%d : %d"):format(ours, theirs))
        end
    end
    local function count()
        if ns.isBattleSample() then
            draw(true, 1500, 1230, 252)
            return
        end
        local ours, theirs, most = points()
        if not ours or runsOut() then -- a pace says nothing where bases run out
            wipe(samples)
            draw()
            return
        end
        local now = GetTime()
        samples[#samples + 1] = {now, ours, theirs}
        while now - samples[1][1] > WINDOW do
            table.remove(samples, 1)
        end
        draw(ns.outlook(samples, most))
    end
    local stood
    local function update()
        count()
        drawBases()
        local left, bottom, width = gameScore()
        local stands = ("%d %d %d"):format(top(), (left or 0) + (width or 0), bottom or 0)
        if stood ~= stands then
            stood = stands
            anchor.place()
            base.place()
        end
    end
    ns.every(1, update)
    ns.frameGroups.score = {update = function()
        stood = nil
        update()
    end}
    local dead = CreateFrame("Frame")
    dead:RegisterEvent("PLAYER_DEAD")
    dead:SetScript("OnEvent", function() -- nothing to wait for, unless you can get up by yourself
        if ns.db.everydayRelease and select(2, IsInInstance()) == "pvp" and #(C_DeathInfo.GetSelfResurrectOptions() or {}) == 0 then
            RepopMe()
        end
    end)
    update()
end

ns.module({key = "foes", name = "Battleground enemies", sign = "crowd", text = "The other team in a list. Click one to target them, the ones near you are brighter. With forty of them only who is near.", switches = {"versus"}, default = ns.forever or false, start = function() ns.startFoes() end, page = function(on) ns.foesPage(on) end})
ns.module({key = "score", name = "Battleground info", text = "Who will win and when, the bases, flag carriers and calls for your team.", default = ns.forever or false, start = start, page = function(on)
    ns.kit.toggle(on, "flag", "Flag carriers", "Both of them and their health. Click to target.")
    ns.kit.toggle(on, "say", "Calls", "Buttons that tell your team in chat how many enemies come, and where.")
    ns.kit.toggle(on, "everydayRelease", "Auto release", "When you die in a battleground, unless you can resurrect yourself.")
end})
