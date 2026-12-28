-- What your DoTs still take from an enemy, on its health bar: the part they will eat is dark, with a line where its health
-- will end, and a skull once that is all of it. No addon may read an enemy's health, so nothing is compared here: bars get
-- both numbers and show the rest. The damage comes from the texts of your spells, and hits on the enemy tell whether one
-- really runs. The idea and the way around the hidden health are from DoesItDie by Joe Greive (MIT License).
local _, ns = ...
local readable = ns.readable
local EVERY, NEAR, AVOIDED = 0.1, 0.45, 0.6 -- redrawn, how exact a tick comes, how soon after the cast a miss is told
local FLIGHT = 2 -- seconds an arrow or bolt may take, during which nothing runs yet
local LONG = 4000 -- so long that the skull only comes in at the very end
local active, sent, lines = {}, {}, {} -- active: [enemy][spell name] = what runs, sent: [cast] = who gets it
local heard = false -- whether the game tells the school of hits at all

-- Seconds between two ticks where the text doesn't say it.
local USUAL = ns.forever and 3 or 2
local TICKS = {["Insect Swarm"] = 2, ["Curse of Agony"] = 2, ["Bane of Agony"] = 2, ["Fireball"] = 2, ["Holy Fire"] = 2, ["Rip"] = 2, ["Rupture"] = 2}
-- Weak at first, strong at the end.
local GROWING = ns.forever and {["Curse of Agony"] = {0.5, 1, 1.5}, ["Bane of Agony"] = {0.5, 1, 1.5}} or {}
local SCHOOLS = {Physical = 1, Holy = 2, Fire = 4, Nature = 8, Frost = 16, Shadow = 32, Arcane = 64}
-- On the ground or around you, so nobody knows whom it hits.
local GROUND = {"^Heals", "[Cc]oats a weapon", "nearby enem", "all enem", "enemies in", "in the area", "in an area", "target area", "[Tt]rap", "within %d+ y"}

local function school(words)
    for word in words:gmatch("%a+") do
        if SCHOOLS[word] then
            return SCHOOLS[word]
        end
    end
    return 1
end

-- Damage, school, seconds, and seconds between ticks if it says so. Only English texts.
local function parse(text, points)
    for _, word in ipairs(GROUND) do
        if text:find(word) then
            return
        end
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for _ = 1, 3 do
        text = text:gsub("(%d),(%d%d%d)%f[%D]", "%1%2")
    end
    if text:find("Finishing move") then
        local best
        for count, amount, seconds in text:gmatch("(%d+) points?%s*:%s*(%d+)[%a ]- over (%d+%.?%d*) sec") do
            if not best or tonumber(count) <= points then
                best = {tonumber(amount), 1, tonumber(seconds)}
            end
        end
        return unpack(best or {})
    end
    local amount, words, seconds
    for a, b, c in text:gmatch("(%d+)%s*([%a ]-)%s*damage over (%d+%.?%d*) sec") do -- the last one: before it stands the hit
        amount, words, seconds = tonumber(a), b, tonumber(c)
    end
    if amount then
        return amount, school(words), seconds
    end
    local each, kind, every = text:match("(%d+)%s*([%a ]-)%s*damage every (%d+%.?%d*) sec")
    if not each then
        each, every = text:match("(%d+) health.-every (%d+%.?%d*) sec")
        kind = "Shadow"
    end
    local lasts = text:match("[Ll]asts (%d+%.?%d*) sec") or text:match("for (%d+%.?%d*) sec")
    if each and lasts and tonumber(every) > 0 then
        return tonumber(each) * math.floor(lasts / every + 0.5), school(kind), tonumber(lasts), tonumber(every)
    end
end

-- The game only tells the plate of the target and the focus, any other name is an error. Enemies of an arena are compared.
local function plateFor(unit)
    if unit == "target" or unit == "focus" then
        local there = C_NamePlate.GetNamePlateForUnit(unit)
        return there and readable(there.unitToken or there.namePlateUnitToken)
    elseif unit:find("^arena%d$") then
        for _, there in ipairs(C_NamePlate.GetNamePlates()) do
            local plate = readable(there.unitToken or there.namePlateUnitToken)
            if plate and ns.sameUnit(plate, unit) then
                return plate
            end
        end
    end
end

-- The same enemy under all its names. Where the game hides who it is, its nameplate stands for it.
local function keyOf(unit)
    local id = readable(UnitGUID(unit))
    if id then
        return id
    end
    local plate = unit:find("^nameplate") and unit or plateFor(unit)
    return plate or unit == "target" and "target" or nil
end

local function mayShow(unit)
    if not ns.isOn("dots") or readable(UnitIsDeadOrGhost(unit)) == true then
        return false
    end
    local place = select(2, IsInInstance())
    return ns.db.dotsPvP or place ~= "arena" and place ~= "pvp" and readable(UnitIsPlayer(unit)) ~= true
end

-- What is still to come from one, tick by tick.
local function left(dot, now)
    local done = math.max(0, math.floor((now - dot.from) / dot.every + 0.05))
    local sum = 0
    for i = done + 1, dot.count do
        local grows = dot.grows
        sum = sum + dot.tick * (grows and grows[math.ceil(i / dot.count * #grows)] or 1)
    end
    return sum
end

local function damageOn(key, now)
    local sum = 0
    for name, dot in pairs(active[key] or {}) do
        if now > dot.ends + 0.3 then
            active[key][name] = nil
        elseif not dot.missed then
            sum = sum + left(dot, now)
        end
    end
    if active[key] and not next(active[key]) then
        active[key] = nil
    end
    return sum
end

-- place: how far the skull stands from the right end.
function ns.dotLine(bar, place, size)
    local clip = CreateFrame("Frame", nil, bar.fill)
    clip:SetAllPoints()
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(bar.fill:GetFrameLevel() + 1)
    clip:Hide()
    local eats = CreateFrame("StatusBar", nil, clip)
    eats:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    eats:SetStatusBarColor(0.043, 0.047, 0.059, 0.62)
    eats:SetReverseFill(true)
    eats:SetPoint("TOPRIGHT", bar.fill:GetStatusBarTexture(), "TOPRIGHT")
    eats:SetPoint("BOTTOMRIGHT", bar.fill:GetStatusBarTexture(), "BOTTOMRIGHT")
    local ending = eats:CreateTexture(nil, "OVERLAY")
    ending:SetColorTexture(1, 1, 1)
    ending:SetWidth(ns.px(bar, 3))
    ending:SetPoint("TOPLEFT", eats:GetStatusBarTexture(), "TOPLEFT")
    ending:SetPoint("BOTTOMLEFT", eats:GetStatusBarTexture(), "BOTTOMLEFT")

    local window = CreateFrame("Frame", nil, bar)
    window:SetSize(size + 4, size + 4)
    window:SetPoint("RIGHT", -place, 0)
    window:SetFrameLevel(bar.fill:GetFrameLevel() + 6)
    window:SetClipsChildren(true)
    window:Hide()
    local reach = CreateFrame("StatusBar", nil, window)
    reach:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    reach:SetStatusBarColor(0, 0, 0, 0)
    reach:SetSize(LONG, size + 4)
    reach:SetPoint("RIGHT")
    for i, way in ipairs({{-1, -1}, {-1, 1}, {1, -1}, {1, 1}, {0, 0}}) do
        local skull = ns.sign(reach, "dots", size, i < 5 and "dark" or "text")
        skull:SetDrawLayer("OVERLAY", i < 5 and 1 or 2)
        skull:SetPoint("RIGHT", reach:GetStatusBarTexture(), "RIGHT", way[1] - 2, way[2])
    end

    -- For the texts of the bar, so that nothing goes dark over them.
    local over = CreateFrame("Frame", nil, bar.fill)
    over:SetAllPoints(bar)
    over:SetFrameLevel(bar.fill:GetFrameLevel() + 3)
    local line = {over = over, clip = clip, eats = eats, reach = reach, window = window}
    function line.draw(now)
        local unit = line.unit
        local key = unit and next(active) and UnitExists(unit) and keyOf(unit)
        local damage = key and active[key] and mayShow(unit) and damageOn(key, now) or 0
        clip:SetShown(damage > 0)
        window:SetShown(damage > 0)
        if damage > 0 then
            eats:SetWidth(bar.fill:GetWidth())
            eats:SetMinMaxValues(0, UnitHealthMax(unit))
            eats:SetValue(damage)
            reach:SetMinMaxValues(0, UnitHealth(unit))
            reach:SetValue(damage)
        end
    end
    function line:Set(unit)
        line.unit = unit
        line.draw(GetTime())
    end
    lines[#lines + 1] = line
    return line
end

local function drawAll()
    local now = GetTime()
    for _, line in ipairs(lines) do
        if line.unit then
            line.draw(now)
        end
    end
end

-- Who a spell goes to is known when it is sent. By the time it lands you may have another target.
local function send(name, cast, spell)
    local unit = "target"
    name = readable(name)
    if name and name ~= "" and readable(UnitName("target")) ~= name then
        for _, other in ipairs({"mouseover", "focus"}) do
            if UnitExists(other) and readable(UnitName(other)) == name then
                unit = other
                break
            end
        end
    end
    local points = readable(ns.forever and GetComboPoints("player", "target") or UnitPower("player", Enum.PowerType.ComboPoints))
    for other, one in pairs(sent) do -- those that never landed
        sent[other] = GetTime() - one.at < 15 and one or nil
    end
    if cast and UnitExists(unit) and readable(UnitCanAttack("player", unit)) ~= false then
        sent[cast] = {at = GetTime(), spell = spell, key = keyOf(unit), points = points and points > 0 and points or 1}
    end
end

local function landed(cast, spell)
    cast, spell = readable(cast), readable(spell)
    local one = cast and sent[cast]
    local key = one and one.key
    if not key or not spell or one.spell ~= spell then
        return
    end
    sent[cast] = nil
    local name, text = C_Spell.GetSpellName(spell), readable(C_Spell.GetSpellDescription(spell))
    local total, kind, seconds, every = parse(text or "", one.points)
    if not total or total <= 0 or seconds <= 0 then
        return
    end
    every = every or TICKS[name] or USUAL
    local count, now = math.max(1, math.floor(seconds / every + 0.5)), GetTime()
    every = seconds / count
    active[key] = active[key] or {}
    local dot = {tick = total / count, count = count, every = every, from = now, ends = now + seconds, school = kind, grows = GROWING[name]}
    active[key][name] = dot
    drawAll()
    C_Timer.After(0.1, function()
        if type((UnitChannelInfo("player"))) ~= "nil" and active[key] and active[key][name] == dot then
            active[key][name] = nil -- a channel ends whenever you move
            drawAll()
        end
    end)
end

local MISSES = {MISS = true, RESIST = true, IMMUNE = true, EVADE = true, DODGE = true, PARRY = true, REFLECT = true, DEFLECT = true}
local MELEE = {DODGE = true, PARRY = true, MISS = true, DEFLECT = true} -- a spell is resisted instead
local function hit(unit, action, kind)
    unit, action, kind = readable(unit), readable(action), readable(kind)
    local key = unit and action and next(active) and keyOf(unit)
    local now = GetTime()
    for _, dot in pairs(key and active[key] or {}) do
        local since = now - dot.from
        if MISSES[action] then
            if since < AVOIDED and not dot.ticked and (dot.school == 1 or not MELEE[action]) then
                dot.missed = true
            end
        elseif kind and (action == "WOUND" or action == "ABSORB") then
            heard = true
            -- It runs from when it landed, not from the cast: the first tick tells how much later that was.
            local late = since - dot.every
            if kind == dot.school and not dot.ticked and late >= NEAR and late < math.min(FLIGHT, dot.every - NEAR) then
                dot.from, dot.ends = dot.from + late, dot.ends + late
                since = dot.every
            end
            local tick = math.floor(since / dot.every + 0.5)
            if kind == dot.school and tick > 0 and math.abs(since - tick * dot.every) < NEAR then
                local off = since - tick * dot.every
                dot.from, dot.ends = dot.from + off, dot.ends + off
                dot.ticked, dot.missed = true, nil -- a miss was somebody else's
            end
        end
    end
end

-- One that has not hit by its second tick never took hold. Only while the enemy is in sight, else nobody would know.
local function doubt()
    if not heard then
        return
    end
    local now = GetTime()
    for _, line in ipairs(lines) do
        local key = line.unit and UnitExists(line.unit) and keyOf(line.unit)
        for _, dot in pairs(key and active[key] or {}) do
            if not dot.ticked and dot.count > 2 and now > dot.from + 2 * dot.every + 1.5 then
                dot.missed = true
            end
        end
    end
end

local function start()
    local events = CreateFrame("Frame")
    ns.unitEvents({UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_SUCCEEDED = true}, {"player"}, function(_, event, _, one, two, three)
        if event == "UNIT_SPELLCAST_SENT" then
            send(one, readable(two), readable(three))
        else
            landed(one, two)
        end
    end)
    for _, event in ipairs({"UNIT_COMBAT", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_ENTERING_WORLD", "NAME_PLATE_UNIT_REMOVED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit, action, _, _, kind)
        if event == "UNIT_COMBAT" then
            hit(unit, action, kind)
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            wipe(active)
        elseif event == "NAME_PLATE_UNIT_REMOVED" and readable(unit) then
            active[unit] = nil -- the next enemy may get the same plate
        elseif event == "PLAYER_TARGET_CHANGED" then
            active.target = nil
        end
        drawAll()
    end)
    local busy = false
    C_Timer.NewTicker(EVERY, function()
        if next(active) then
            busy = true
            doubt()
            drawAll()
            for key in pairs(active) do -- those out of sight run out as well
                damageOn(key, GetTime())
            end
        elseif busy then
            busy = false
            drawAll()
        end
    end)
end

ns.module({key = "dots", name = "Damage of your DoTs", label = "Show the damage still to come", text = "On nameplates and on the target's health bar.", start = start, page = function(on)
    ns.kit.tell(on, "A skull means your DoTs will kill.", true)
    ns.kit.toggle(on, "dotsPvP", "Against players too", "Off: only shown on creatures, not on players.")
end})
