-- Calls in arenas, as icons: when to hold their healer (hunters: stun, then trap), what to kick, whom to peel, when to defend,
-- what to take off an enemy or a mate. The spells of each class are in ClassCalls.lua. The numbers are those of Order.lua, the same as in EF1 to EF3 macros.
-- The game hides health, casts, targets and diminishing returns from addons. Those are only drawn here, never read: secret
-- values go straight into alphas, textures and bars. What decides here is not secret: own casts and cooldowns, ranges, the
-- healer marked in FrameSort.
local _, ns = ...
local kit = ns.callSpells
if not kit or ns.forever then
    return
end
local readable = ns.readable
local INTIMIDATION, TRAP, STING, BINDING = 19577, 187650, 356719, 109248
-- Room for defensives you add on the page. Which they are is only known after the login.
local FREE = 3
for _ = 1, FREE do
    kit.defend[#kit.defend + 1] = {0, 0, heal = true, free = true}
end
local WATCHED = kit.trap and {INTIMIDATION, TRAP, STING, BINDING} or {}
for _, list in ipairs({kit.kick, kit.lock or {}, kit.follow or {}, kit.peel, kit.guard or {}, kit.defend, kit.purge or {}, kit.cleanse or {}}) do
    for _, entry in ipairs(list) do
        if type(entry) ~= "table" or not entry.free then
            WATCHED[#WATCHED + 1] = type(entry) == "table" and entry[1] or entry
        end
    end
end
local STUN_SECONDS, TICK = 3, 0.1
local TEAM = {"player", "party1", "party2"}

local enemies = {} -- by number: the unit, or nil
local healer -- the number marked as healer
local onGlobal = {} -- [spell] = true while only the global cooldown runs
local usable = {} -- [spell] = true if talented
local stunTarget, trapUntil, trapReady, burstUntil

-- A button you just pressed is not asked for again right away, even with a second charge. What takes something off is left out:
-- the game shows that only while there still is something.
local JUST = 3
local pressed, removes = {}, {} -- [spell] = when
for _, list in ipairs({kit.purge or {}, kit.cleanse or {}}) do
    for _, entry in ipairs(list) do
        removes[type(entry) == "table" and entry[1] or entry] = true
    end
end

local isReady = {} -- [spell] = the answer of this moment: several calls ask for the same spells
local function ready(spell)
    if isReady[spell] == nil then
        local info = usable[spell] and GetTime() - (pressed[spell] or -JUST) >= JUST and C_Spell.GetSpellCooldown(spell)
        isReady[spell] = info and (not info.isActive or onGlobal[spell] == true) or false
    end
    return isReady[spell]
end

-- Keeps a call calm: nothing that is over at once, no second time right after the first, and one you leave alone goes quiet.
-- possible: false once the spell is used or gone, so it ends without waiting. Only for what the game lets an addon know;
-- your health and the buffs of enemies it doesn't.
local WAIT, GAP, REST, LONG, IGNORED = 0.3, 0.5, 5, 8, 20
local calm = {}
local function steady(key, possible, wanted)
    local now, one = GetTime(), calm[key] or {rest = 0}
    calm[key] = one
    -- A gap only counts as none once the call is there.
    if one.since and (not possible or now - one.last > GAP or not wanted and not one.shown) then
        if one.shown then
            one.rest = math.max(one.rest, one.last + REST)
        end
        one.since, one.shown = nil, nil
    end
    if possible and wanted then
        one.since, one.last = one.since or now, now
    end
    if not one.since or now < one.rest or now - one.since < WAIT then
        return false
    end
    one.shown = one.shown or now
    if now - one.shown > LONG then
        one.rest, one.since, one.shown = now + IGNORED, nil, nil
        return false
    end
    return true
end

-- Range for what the game shows by itself: there after a moment, gone after a moment, so one step across the limit doesn't flash.
local function steadyRange(gate, near)
    local now = GetTime()
    if near then
        gate.near, gate.nearest = gate.near or now, now
    elseif gate.near and now - gate.nearest > GAP then
        gate.near = nil
    end
    return gate.near ~= nil and now - gate.near >= WAIT
end

-- nil for a spec without a kick, else whether it is ready, and with a unit also which one, if it reaches that far. Asked by cast
-- bars everywhere, so not only while the calls run.
local kicks, kicksAt = {}, nil
function ns.kickReady(unit)
    if not kicksAt or GetTime() - kicksAt > 2 then
        kicksAt = GetTime()
        wipe(kicks)
        for _, spell in ipairs(kit.kick) do
            if ns.known(spell) then
                kicks[#kicks + 1] = spell
            end
        end
    end
    local ready
    for _, spell in ipairs(kicks) do
        local info = C_Spell.GetSpellCooldown(spell)
        if not info or readable(info.isActive) ~= true or onGlobal[spell] == true then
            if unit and readable(C_Spell.IsSpellInRange(spell, unit)) ~= false then
                return true, spell
            end
            ready = true
        end
        ready = ready or false
    end
    return ready
end

-- What works around you has no range the game could be asked for: an item that reaches as far stands in for it.
local AROUND = {
    [99] = 9606, [5484] = 9606, [115750] = 9606, -- Incapacitating Roar, Howl of Terror, Blinding Light: 10 yards
    [31661] = 9606, [207167] = 9606, -- Dragon's Breath, Blinding Sleet: 12 yards ahead
    [8122] = 35943, [179057] = 35943, -- Psychic Scream, Chaos Nova: 8 yards
    [119381] = 37727, -- Leg Sweep, 6 yards
}
local function inRange(spell, unit)
    local item = AROUND[spell]
    if item then
        return readable(C_Item.IsItemInRange(item, unit)) == true
    end
    return readable(C_Spell.IsSpellInRange(spell, unit)) == true
end

-- Whether an enemy is within reach, nil if nobody can say. Spells that also need a distance would lie up close.
local reach, reachAt
function ns.reaches(unit)
    if not reachAt or GetTime() - reachAt > 2 then
        reachAt, reach = GetTime(), nil
        for _, spell in ipairs(ns.reachSpells or {}) do
            local info = ns.known(spell) and C_Spell.GetSpellInfo(spell)
            if info and (info.minRange or 0) == 0 then
                reach = spell
                break
            end
        end
    end
    return reach and readable(C_Spell.IsSpellInRange(reach, unit))
end

-- A sound when your target starts to cast while your kick is ready and reaches it. Whether the cast can be stopped at all is
-- secret in arenas, so it can't be left out here.
local CAST_STARTS = {UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true}
local function targetCasts()
    if not ns.saved or ns.db.kickSound == "none" or readable(UnitCanAttack("player", "target")) == false or ns.kickReady() ~= true then
        return
    end
    for _, spell in ipairs(kit.kick) do
        if ns.known(spell) and readable(C_Spell.IsSpellInRange(spell, "target")) then
            ns.play(ns.db.kickSound)
            return
        end
    end
end

-- The first of a list that is learned and ready.
local function pick(list)
    for _, spell in ipairs(list or {}) do
        if ready(spell) then
            return spell
        end
    end
end

local function practicing()
    return ns.db.practice and select(2, IsInInstance()) ~= "arena"
end

-- The lists as they are after your changes: what was taken out is gone, what was added comes last.
local mine, may, readAt, readFrom = {}, {}, nil, nil
local newIcons -- draws the icons of added defensives
local function readLists()
    if readAt == ns.listsAt and readFrom == ns.saved.lists then
        return
    end
    readAt, readFrom = ns.listsAt, ns.saved.lists
    local function sift(list, key)
        local out = {}
        for _, entry in ipairs(list or {}) do
            if key == nil or may[key][type(entry) == "table" and entry[1] or entry] then
                out[#out + 1] = entry
            end
        end
        return out
    end
    local added = {}
    for _, list in ipairs(ns.LISTS) do
        if list.key:find("^call") then
            may[list.key], added[list.key] = ns.spells(list.key), {}
            for spell in pairs(may[list.key]) do
                if not tContains(list.spells, spell) then
                    table.insert(added[list.key], spell)
                    if not tContains(WATCHED, spell) then
                        WATCHED[#WATCHED + 1] = spell
                    end
                end
            end
            table.sort(added[list.key])
        end
    end
    local hold = not kit.trap and "callHold" or nil
    mine.lock, mine.follow = sift(kit.lock, hold), sift(kit.follow, hold)
    mine.peel, mine.guard = sift(kit.peel, "callHelp"), sift(kit.guard, "callHelp")
    for _, spell in ipairs(added.callHold or {}) do
        table.insert(mine.lock, spell)
    end
    for _, spell in ipairs(added.callHelp) do
        table.insert(ns.aimOf(spell) == "enemy" and mine.peel or mine.guard, ns.aimOf(spell) == "enemy" and spell or {spell})
    end
    local place = 0
    for _, defence in ipairs(kit.defend) do
        if defence.free then
            place = place + 1
            defence[1] = added.callDefend[place] or 0
        end
    end
    newIcons()
end

local function findMine()
    readLists()
    for _, spell in ipairs(WATCHED) do
        usable[spell] = ns.known(spell)
    end
end

local function findEnemies()
    findMine()
    if practicing() then
        wipe(enemies)
        enemies[1] = UnitExists("target") and readable(UnitCanAttack("player", "target"))
            and not readable(UnitIsDead("target")) and "target" or nil
        healer = 1
        return
    end
    healer = nil
    local order = ns.enemies()
    for number = 1, 3 do
        local entry = order[number]
        enemies[number] = entry and entry.unit or "arena" .. number
        if entry and entry.healer then
            healer = number
        end
    end
    for number = 1, 3 do
        if not UnitExists(enemies[number]) then
            enemies[number] = nil
        end
    end
end

local lowAlpha = ns.lowAlpha

-- A still, gold edge. The icons the game draws can't have a glow that moves, and the same call has to look the same.
local function rim(frame)
    local edge = ns.block(frame, "gold", "BORDER")
    edge:SetPoint("TOPLEFT", -4, 4)
    edge:SetPoint("BOTTOMRIGHT", 4, -4)
end

local function showIfTargets(frame, enemy, mate)
    ns.showIfTargets(frame, enemy, mate, 0.5)
end

local function spellIcon(parent, size, spell)
    local frame = ns.icon(parent, size)
    if spell then
        frame.texture:SetTexture(C_Spell.GetSpellTexture(spell))
    end
    rim(frame)
    frame.glow = CreateFrame("Frame", nil, frame)
    frame.glow:SetAllPoints()
    frame.number = ns.text(frame.glow, math.floor(size * 0.6), "text", "THICKOUTLINE")
    frame.number:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
    return frame
end

-- One place for what to press now, with one icon at a time. What the game keeps secret can't be compared, so they lie on top of
-- each other, the most urgent uppermost: your own life, their healer, a mate that is held, a buff to take off.
local call = ns.anchor("setup", "What to press", -128, -99, 100, 62)
local LAYER = {defend = 110, setup = 60, cleanse = 30, tranq = 1}
local asking = CreateFrame("Frame", nil, call.body) -- all of it but what you see after your death
asking:SetAllPoints()
local function layer(level, parent)
    local frame = CreateFrame("Frame", nil, parent or asking)
    frame:SetAllPoints(call.body)
    frame:SetFrameLevel(call.body:GetFrameLevel() + level)
    return frame
end

-- Stun into trap
local setup = (kit.trap or kit.lock or kit.follow) and layer(LAYER.setup)
local updateSetup = function() end
if setup then
    local stun = spellIcon(setup, 40, INTIMIDATION)
    stun:SetPoint("CENTER", 0, 4)
    local trap = spellIcon(setup, 40, TRAP)
    trap:SetPoint("CENTER", 0, 4)
    local sting = spellIcon(setup, 40, STING)
    sting:SetPoint("CENTER", 0, 4)
    local trapBar = CreateFrame("StatusBar", nil, trap)
    trapBar:SetSize(90, 8)
    trapBar:SetPoint("TOP", trap, "BOTTOM", 0, -5)
    ns.surface(trapBar)
    trapBar:SetStatusBarColor(unpack(ns.COLORS.gold))
    trapBar:SetMinMaxValues(0, STUN_SECONDS)
    local trapBack = ns.block(trapBar, "panel", "BACKGROUND")
    ns.glass(trapBack)
    trapBack:SetPoint("TOPLEFT", -2, 2)
    trapBack:SetPoint("BOTTOMRIGHT", 2, -2)
    -- Whether their healer has diminishing returns, from the enemy frames or, while those are off, from sArena.
    local function isWorn(unit)
        if ns.isOn("enemies") then
            return #ns.returnsOf(unit) > 0
        end
        local source = _G["sArenaEnemyFrame" .. (unit:match("%d") or "")]
        for _, from in ipairs(source and source.drFrames or {}) do
            if readable(from:IsShown()) ~= false then
                return true
            end
        end
        return false
    end

    local function drawSetup(first, alone, silence)
        ns.come(stun, first)
        ns.come(trap, alone)
        ns.come(sting, silence)
    end

    -- Right after the gates nobody stuns the healer: in 310 rounds of a hunter one in six of these stuns came within 15 seconds,
    -- the first of a round after 24. Asked for at once the call was left alone, and then quiet just when it was time.
    local OPENS = 15
    local opened
    local function tooEarly()
        if select(2, IsInInstance()) ~= "arena" or readable(C_PvP.GetActiveMatchState()) ~= Enum.PvPMatchState.Engaged then
            opened = nil
            return false
        end
        opened = opened or GetTime()
        return GetTime() - opened < OPENS
    end

    local went, sounded = false, 0
    function updateSetup(sample)
        local now = GetTime()
        local number = sample and 1 or healer
        if number then -- else what is just leaving would change
            stun.number:SetText(number)
            sting.number:SetText(number)
        end
        if not kit.trap then
            local unit = healer and enemies[healer]
            local spell = not sample and ns.db.setup and unit and readable(HasFullControl()) ~= false and (pick(mine.lock) or burstUntil and now < burstUntil and pick(mine.follow))
            local go = steady("setup", spell, spell and inRange(spell, unit) and not isWorn(unit))
            drawSetup(false, false, sample and ns.db.setup or go)
            if spell or sample then
                sting.texture:SetTexture(C_Spell.GetSpellTexture(spell or (kit.lock or kit.follow)[1]))
            end
            if go then
                ns.light("setup", spell, healer)
                if not went and now - sounded > 5 then
                    sounded = now
                    ns.play(ns.db.trapSound)
                end
            end
            went = go
            return
        end
        if sample then
            drawSetup(ns.db.setup, false, false)
            return
        end
        if trapUntil and now >= trapUntil then
            trapUntil = nil
        end
        trapReady = ready(TRAP)
        local early = tooEarly()
        if not ns.db.setup then
            drawSetup(false, false, false)
            return
        end
        if trapUntil then
            drawSetup(false, true, false)
            trapBar:SetValue(trapUntil - now)
            ns.light("setup", TRAP, "any")
            return
        end
        local unit = healer and enemies[healer]
        local pet = UnitExists("pet") and not readable(UnitIsDead("pet"))
        if ready(INTIMIDATION) and trapReady then
            -- Only when it is clear who heals, and not while you can't press anything.
            local go = steady("setup", pet and unit and readable(HasFullControl()) ~= false and not early,
                unit and inRange(INTIMIDATION, unit) and not isWorn(unit))
            drawSetup(go, false, false)
            if go then
                ns.light("setup", INTIMIDATION, healer)
            end
            return
        end
        -- No stun and trap for this burst: silence the healer instead.
        steady("setup")
        local silence = steady("silence", unit and burstUntil and now < burstUntil and ready(STING), unit and inRange(STING, unit))
        drawSetup(false, false, silence)
        if silence then
            ns.light("setup", STING, healer)
        end
    end
end

-- Kick: only important casts that can be stopped, in one place. Just the bar and no "kick now": nothing here can
-- tell a fake from a real cast, so when to press is for you to read.
local BAR = 84
local kick = ns.anchor("kick", "Casts to kick", 202, -62, 130, 3 * 34)
local kickRows = {}
for i = 1, 3 do
    local place = CreateFrame("Frame", nil, kick.body) -- comes and goes, while the game decides about what is in it
    place:SetSize(130, 30)
    place:SetPoint("TOPLEFT", 0, -(i - 1) * 34 - 2)
    local row = CreateFrame("Frame", nil, place)
    row:SetAllPoints()
    row.place = place
    row.open = CreateFrame("Frame", nil, row)
    row.open:SetAllPoints()
    row.icon = ns.icon(row.open, 28)
    row.icon:SetPoint("LEFT", 2, 0)
    row.bar = CreateFrame("StatusBar", nil, row.open)
    row.bar:SetSize(BAR, 22)
    row.bar:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    ns.surface(row.bar)
    ns.paint(function() row.bar:SetStatusBarColor(unpack(ns.COLORS.cast)) end)
    local back = ns.block(row.bar, "panel", "BACKGROUND")
    ns.glass(back)
    back:SetPoint("TOPLEFT", -2, 2)
    back:SetPoint("BOTTOMRIGHT", 2, -2)
    local number = ns.text(row.bar, 20, "text", "THICKOUTLINE")
    number:SetPoint("CENTER")
    number:SetText(i)
    kickRows[i] = row
end

local function drawCast(row, unit)
    local duration, way, _, texture, fixed, spell = ns.castOf(unit)
    if not duration then
        return false
    end
    row.icon.texture:SetTexture(texture)
    row.bar:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, way)
    ns.alphaFrom(row, C_Spell.IsSpellImportant(spell), 1, 0)
    ns.alphaFrom(row.open, fixed, 0, 1)
    return true
end

local function updateKick(sample)
    if not ns.db.kick then
        kick:Hide()
        return
    end
    local spell = pick(kit.kick)
    local on = spell ~= nil
    kick:SetShown(sample or on)
    for number, row in ipairs(kickRows) do
        local unit = enemies[number]
        if sample then
            ns.come(row.place, number == 1)
            row:SetAlpha(1)
            row.open:SetAlpha(1)
            row.icon.texture:SetTexture(C_Spell.GetSpellTexture(2061))
            row.bar:SetMinMaxValues(0, 1)
            row.bar:SetValue(0.6)
        else
            ns.come(row.place, on and unit ~= nil and readable(C_Spell.IsSpellInRange(spell, unit)) ~= false and drawCast(row, unit))
        end
    end
end

-- Peel: a row per mate. Crowd control on whoever is on them, already well before they are low. Once they are low, what protects
-- them, for hunters Binding Shot as well.
local HELP, DEFEND = 50, 70 -- percent: a team mate below the first gets help, you below the second a defensive
local PEEL, EARLY = 32, 30 -- EARLY: so many percent before the others the crowd control is shown
local peel = ns.anchor("peel", "Peel", -312, -90, 172, 3 * (PEEL + 4))
local peelRows = {}
for i in ipairs(TEAM) do
    local row = CreateFrame("Frame", nil, peel.body)
    row:SetSize(172, PEEL)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * (PEEL + 4) - 2)
    row.early, row.low = CreateFrame("Frame", nil, row), CreateFrame("Frame", nil, row)
    row.early:SetAllPoints()
    row.low:SetAllPoints()
    row.mate = ns.icon(row.early, 22)
    row.mate:SetPoint("LEFT", 2, 0)
    row.scatter = {}
    for number = 1, 3 do
        local place = CreateFrame("Frame", nil, row.early)
        place:SetSize(PEEL, PEEL)
        row.scatter[number] = spellIcon(place, PEEL, kit.peel[1])
        row.scatter[number]:SetPoint("CENTER")
        row.scatter[number].number:SetText(number)
        row.scatter[number].place = place
    end
    row.binding = spellIcon(row.low, PEEL, BINDING)
    row.binding:SetPoint("LEFT", 32, 0)
    row.guard = spellIcon(row.low, PEEL, kit.guard and kit.guard[1][1])
    peelRows[i] = row
end

local function drawPeel(row, unit, sample)
    row.mate.texture:SetAtlas("classicon-" .. (readable(select(2, UnitClass(unit))) or ns.class):lower())
    local low = sample and 1 or lowAlpha(unit, HELP)
    local early = sample and 1 or lowAlpha(unit, HELP + EARLY)
    row.low:SetAlpha(low)
    row.early:SetAlpha(early)
    local x, scatter = 32, pick(mine.peel) -- each enemy has a place of its own, so nothing moves when one goes out of range
    for number, frame in ipairs(row.scatter) do
        local enemy = enemies[number]
        local on = sample and number == 2 or not sample and scatter ~= nil and number ~= healer and enemy ~= nil and inRange(scatter, enemy)
        ns.come(frame.place, on)
        if sample and on or not sample and scatter and enemy ~= nil and number ~= healer then
            frame.place:SetPoint("LEFT", x, 0)
            x = x + PEEL + 6
        end
        if on then
            frame.texture:SetTexture(C_Spell.GetSpellTexture(scatter or kit.peel[1]))
            if sample then
                frame:SetAlpha(1)
            else
                showIfTargets(frame, enemy, unit)
                ns.light("peel" .. unit, scatter, number, function(outer, inner)
                    outer:SetAlpha(early)
                    showIfTargets(inner, enemy, unit)
                end)
            end
        end
    end
    local function dim(outer)
        outer:SetAlpha(low)
    end
    -- Binding Shot shares its diminishing returns with Intimidation, so only when that is gone anyway.
    local binding = kit.trap and not sample and not scatter and ready(BINDING) and not ready(INTIMIDATION)
    ns.come(row.binding, binding)
    if binding then
        x = x + PEEL + 6
        ns.light("peel" .. unit, BINDING, "any", dim)
    end
    local guard = sample and kit.guard and kit.guard[1][1]
    for _, entry in ipairs(sample and {} or mine.guard or {}) do
        if not guard and ready(entry[1]) and (entry.own ~= false or unit ~= "player")
            and (not entry.pet or UnitExists("pet") and not readable(UnitIsDead("pet"))) then
            guard = entry[1]
        end
    end
    if guard then
        row.guard.texture:SetTexture(C_Spell.GetSpellTexture(guard))
        ns.slide(row.guard, "LEFT", x)
    end
    ns.come(row.guard, guard)
    if guard and not sample then
        ns.light("peel" .. unit, guard, unit, dim)
    end
end

local function updatePeel(sample)
    peel:SetShown(ns.db.peel)
    if not sample and not ns.db.peel then
        return
    end
    for i, unit in ipairs(TEAM) do
        local on = sample and i == 1 or not sample and UnitExists(unit)
        peelRows[i]:SetShown(on)
        if on then
            drawPeel(peelRows[i], unit, sample)
        end
    end
end

-- An icon that only exists while an enemy has a buff of that kind. The game decides that, no addon gets to know. In arenas
-- the game also refuses every touch of what is inside, so it is finished here, with a still frame for a glow. own: the icon
-- of the buff itself, small in the corner: press this, because of that.
local function reason(frame)
    local small = ns.icon(frame, 18)
    small:SetPoint("CENTER", frame, "TOPLEFT", 4, -4)
    return small
end

local function whileBuffed(parent, unit, filters, candidates, spell, number, own)
    local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    container:SetAllPoints(parent)
    container:SetUnit(unit)
    for i, filter in ipairs(filters) do
        container:AddAuraSlot("Slot" .. i, filter, {
            sortMethod = AuraContainerSortMethod.ExpirationOnly,
            sortDirection = AuraContainerSortDirection.Reverse,
            candidateFilters = candidates,
            initializeFrame = function(button)
                button:SetAllPoints(parent)
                button:EnableMouse(false)
                local frame = ns.icon(button, 40)
                frame:SetPoint("CENTER")
                frame.texture:SetTexture(C_Spell.GetSpellTexture(spell))
                if own then
                    button:SetIcon(reason(frame).texture)
                end
                rim(frame)
                if number then
                    local text = ns.text(frame, 24, "text", "THICKOUTLINE")
                    text:SetPoint("BOTTOMRIGHT", 3, -3)
                    text:SetText(number)
                end
            end,
        })
    end
    container:SetEnabled(false)
    container:Hide()
    return container
end

local function switch(container, on)
    if container.on ~= on then
        container.on = on
        container:SetEnabled(on)
        container:SetShown(on)
    end
end

-- Defend: by own health, and the first of them already when an enemy with a burst buff is on you.
-- While you are all but unhurt it can wait: in 480 rounds it would have come before the same falls below 40 percent, on average
-- 0.2 seconds later.
local BURST = {"HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE"}
local UNHURT, SOFT = 90, 3 -- percent
local defend = layer(LAYER.defend - 20)
local defences, bursts = {}, {}
-- Uppermost what is only for the last moment, then the order of the list.
local LAST, inOrder = 40, {}
for _, last in ipairs({true, false}) do
    for i, defence in ipairs(kit.defend) do
        if (defence[2] >= LAST) == last then
            inOrder[#inOrder + 1] = i
        end
    end
end
local function able(defence)
    return may.callDefend ~= nil and may.callDefend[defence[1]] == true and ready(defence[1])
end
local guards, guardedUntil = {}, 0 -- one protection at a time: while your own runs, no other is called for. Heals still are.
local GUARD_SECONDS = 8 -- if the game's text doesn't say
local function says(spell) -- how long it lasts, with what your talents add
    return tonumber((readable(C_Spell.GetSpellDescription(spell)) or ""):match("for ([%d%.]+) sec"))
end
local function guard(spell)
    if guards[spell] then
        guardedUntil = GetTime() + (says(spell) or GUARD_SECONDS)
    end
end
local TALENTS_ADD = 10 -- a text that says more than this on top means something else
local function burstLasts(spell)
    local usual, said = kit.burst[spell], says(spell) or 0
    return said > usual and said <= usual + TALENTS_ADD and said or usual
end
for place, i in ipairs(inOrder) do
    local defence = kit.defend[i]
    guards[defence[1]] = not defence.heal
    local own = layer(LAYER.defend - 5 * place, defend) -- comes and goes, while your health decides about the icon in it
    local frame = spellIcon(own, 40, defence[1])
    frame:SetPoint("CENTER", 0, 4)
    frame.place = own
    defences[i] = frame
end
for place, i in ipairs(inOrder) do
    local defence = kit.defend[i]
    -- One per enemy, all in one place: whoever bursts, it is the same icon.
    for enemy = 1, defence.heal and 0 or 3 do
        local gate = CreateFrame("Frame", nil, layer(LAYER.defend - 5 * place, defend))
        gate:SetSize(40, 40)
        gate:SetPoint("CENTER", 0, 4)
        gate.unit, gate.defence = "arena" .. enemy, i
        gate.container = whileBuffed(gate, gate.unit, BURST, {maxDuration = 40}, defence[1])
        bursts[#bursts + 1] = gate
    end
end

-- Held by crowd control while an enemy bursts on you and you are low: before any of these comes the trinket.
local TRINKET, HELD_LOW = 336126, 60
local free = layer(LAYER.defend)
free.low = CreateFrame("Frame", nil, free)
free.low:SetAllPoints()
for enemy = 1, 3 do
    local gate = CreateFrame("Frame", nil, free.low)
    gate:SetSize(40, 40)
    gate:SetPoint("CENTER", call.body, 0, 4)
    gate.unit = "arena" .. enemy
    gate.container = whileBuffed(gate, gate.unit, BURST, {maxDuration = 40}, TRINKET)
    free[enemy] = gate
end
local function updateFree(sample)
    local on = not sample and ns.db.lastStand and select(2, IsInInstance()) == "arena"
    if on then
        ns.askTrinket("player") -- early, so it is known when it counts
    end
    on = on and readable(HasFullControl()) == false
    free:SetShown(on)
    if on then
        free:SetAlpha(ns.trinketAlpha("player", false))
        free.low:SetAlpha(lowAlpha("player", HELD_LOW))
    end
    for _, gate in ipairs(free) do
        local watch = on and UnitExists(gate.unit)
        switch(gate.container, watch)
        if watch then
            showIfTargets(gate, gate.unit, "player")
        end
    end
end

-- What was still ready when you died, for as long as one needs to look, in the place where it was asked for. Only what you could
-- have pressed: ready and with control over your character for a while in the last seconds.
local LOOK_BACK, ENOUGH, STILL = 5, 1, 12 -- seconds
local ticks, still = {}, layer(LAYER.defend + 5, call.body)
ns.come(still, false, true)
still.icons = {}
for i, defence in ipairs(kit.defend) do
    still.icons[i] = spellIcon(still, 40, defence[1])
end
function newIcons()
    for i, defence in ipairs(kit.defend) do
        if defence.free and defence[1] ~= 0 then
            defences[i].texture:SetTexture(C_Spell.GetSpellTexture(defence[1]))
            still.icons[i].texture:SetTexture(C_Spell.GetSpellTexture(defence[1]))
        end
    end
end
still.words = ns.text(still, 16, "text", "OUTLINE")
still.words:SetPoint("TOP", still, "CENTER", 0, -24)
still.words:SetText("Still ready")
local function note()
    local now, tick = GetTime(), {}
    tick.at = now
    if readable(HasFullControl()) ~= false and readable(UnitIsDeadOrGhost("player")) == false then
        for i, defence in ipairs(kit.defend) do
            tick[i] = able(defence)
        end
    end
    ticks[#ticks + 1] = tick
    while ticks[1].at < now - LOOK_BACK do
        table.remove(ticks, 1)
    end
end
local function showStill(sample)
    local found = {}
    for i, icon in ipairs(still.icons) do
        local count = 0
        for _, tick in ipairs(ticks) do
            count = count + (tick[i] and 1 or 0)
        end
        local info = C_Spell.GetSpellCooldown(kit.defend[i][1])
        local is = sample or count * TICK >= ENOUGH and info and (not info.isActive or onGlobal[kit.defend[i][1]] == true)
        icon:SetShown(is and true or false)
        if is then
            found[#found + 1] = icon
        end
    end
    for i, icon in ipairs(found) do
        icon:SetPoint("CENTER", (i - (#found + 1) / 2) * 52, 4)
    end
    wipe(ticks)
    still.till = GetTime() + STILL
    ns.come(still, #found > 0)
    return #found
end

local dimmed -- secret, for the glow that is being asked for right now
local function dimLight(outer)
    outer:SetAlpha(dimmed)
end

local function updateDefend(sample)
    local on = ns.db.defend
    defend:SetShown(on)
    local first
    for i, defence in ipairs(kit.defend) do
        if not first and not defence.heal and able(defence) and GetTime() >= guardedUntil then
            first = i
        end
    end
    -- One at a time, on the bars as well: each only below its own percentage and above that of whatever comes before it.
    local covered, most = 0, 0
    for _, defence in ipairs(kit.defend) do
        if able(defence) and (defence.heal or GetTime() >= guardedUntil) then
            most = math.max(most, DEFEND - defence[2])
        end
    end
    for _, i in ipairs(inOrder) do
        local defence = kit.defend[i]
        local spell, percent = defence[1], DEFEND - defence[2]
        local shown = on and percent > covered and able(defence) and (defence.heal or GetTime() >= guardedUntil)
        ns.come(defences[i].place, sample and i == 1 and on and not (setup and ns.db.setup) or not sample and shown)
        if sample then
            defences[i]:SetAlpha(1)
        elseif shown then
            dimmed = lowAlpha("player", percent, covered, percent == most and SOFT or nil)
            covered = percent
            defences[i]:SetAlpha(dimmed)
            ns.light("defend", spell, "any", dimLight)
        end
    end
    for _, gate in ipairs(bursts) do
        local watch = not sample and on and gate.defence == first and UnitExists(gate.unit)
        switch(gate.container, watch)
        if watch then
            gate:GetParent():SetAlpha(lowAlpha("player", UNHURT, 0, SOFT))
            showIfTargets(gate, gate.unit, "player")
        end
    end
end

-- What to take off an enemy: important buffs and protections. And crowd control off a mate, for healers.
local PRIZES = {"HELPFUL|IMPORTANT|!EXTERNAL_DEFENSIVE", "HELPFUL|EXTERNAL_DEFENSIVE"}
local HELD = {"HARMFUL|CROWD_CONTROL"}
local prizes = {}

-- spells: {spell, kinds}, one gate for each and each of the units. own: show the buff as well.
local STAY = 1.5 -- seconds it is still watched after the cast: what came off is gone, what didn't is still there
local held = {} -- [spell] = until when
local function newRemovals(key, spells, units, filters, own)
    local anchor = layer(LAYER[key])
    local sampleIcon = spellIcon(anchor, 40, spells[1][1])
    sampleIcon:SetPoint("CENTER", 0, 4)
    if own then
        reason(sampleIcon).texture:SetTexture(C_Spell.GetSpellTexture(1044))
    end
    sampleIcon.number:SetText(2)
    local gates = {}
    for _, entry in ipairs(spells) do
        for number, unit in ipairs(units) do
            local gate = CreateFrame("Frame", nil, layer(LAYER[key] + 5 * (#units - number), anchor))
            gate:SetSize(40, 40)
            gate:SetPoint("CENTER", 0, 4)
            gate.unit, gate.number, gate.spell = unit, number, entry[1]
            gate.container = whileBuffed(gate, unit, filters, {includeDispelTypes = entry[2]}, entry[1], number, own)
            gates[#gates + 1], prizes[#prizes + 1] = gate, gate
        end
    end
    -- unitOf(number): who has that number now, or nil
    return anchor, function(sample, unitOf)
        local on = ns.db[key]
        local spell
        for _, entry in ipairs(spells) do
            spell = spell or (ready(entry[1]) or GetTime() < (held[entry[1]] or 0)) and entry[1] or nil
        end
        anchor:SetShown(on and (sample or spell ~= nil or anchor.result ~= nil and anchor.result:IsShown()))
        sampleIcon:SetShown(sample and not (setup and ns.db.setup) and not ns.db.defend)
        for _, gate in ipairs(gates) do
            local unit = unitOf(gate.number)
            if unit and unit ~= gate.unit then
                gate.unit = unit
                gate.container:SetUnit(unit)
                gate.near = nil
            end
            local near = steadyRange(gate, unit ~= nil and inRange(gate.spell, unit))
            switch(gate.container, not sample and on and gate.spell == spell and unit ~= nil
                and (GetTime() < (held[spell] or 0) or near))
        end
    end
end

local tranq, updateTranq, cleanse, updateCleanse
if kit.purge then
    tranq, updateTranq = newRemovals("tranq", kit.purge, {"arena1", "arena2", "arena3"}, PRIZES, true)
end

-- What came off: the enemy's buffs before the cast against those after it, beside the call for as long as one needs to look.
-- Nothing came off: the spell, grey and crossed out. Where the game keeps the buffs to itself nothing is shown.
local REMOVABLE = {"HELPFUL|RAID_PLAYER_DISPELLABLE", "HELPFUL|DISPELLABLE"}
local WAIT, LOOK, MOST = 0.8, 2.5, 3
local purges, before, result = {}, nil, nil
for _, entry in ipairs(kit.purge or {}) do
    purges[entry[1]] = true
end

local function buffsOf(unit)
    local buffs = {}
    for _, filter in ipairs(REMOVABLE) do
        local fine, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, filter)
        ids = fine and readable(ids) or nil
        for _, id in ipairs(ids or {}) do
            if readable(id) == nil then
                return nil
            elseif not buffs[id] then
                local known, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
                buffs[id] = {icon = known and aura and aura.icon or nil}
            end
        end
        if not ids then
            return nil
        end
    end
    return buffs
end

local function isNamed(unit, target)
    local name, realm = UnitName(unit)
    name, realm = readable(name), readable(realm)
    return name ~= nil and (target == name or ns.nameKey(target) == ns.nameKey(name .. "-" .. (realm or "")))
end

local function remember(target)
    local unit = "target"
    for _, enemy in ipairs({"arena1", "arena2", "arena3"}) do
        if target and UnitExists(enemy) and isNamed(enemy, target) then
            unit = enemy
        end
    end
    before = UnitExists(unit) and {unit = unit, buffs = buffsOf(unit)} or nil
    if before and select(2, IsInInstance()) == "arena" then
        ns.db.purgeSeen = before.buffs ~= nil
    end
end

if tranq then
    result = CreateFrame("Frame", nil, tranq)
    result:SetSize(140, 34)
    result:SetPoint("LEFT", call.body, "CENTER", 34, 4)
    result:Hide()
    tranq.result = result
    result.icons = {}
    for i = 1, MOST do
        result.icons[i] = ns.icon(result, 34)
        result.icons[i]:SetPoint("LEFT", (i - 1) * 40, 0)
    end
    result.cross = ns.cross(result.icons[1], 34)
end

local function showResult(spell, gone)
    if not ns.db.tranq then
        return
    end
    for i, icon in ipairs(result.icons) do
        local buff = gone[i]
        icon:SetShown(buff ~= nil or i == 1)
        icon.texture:SetTexture(buff and buff.icon or C_Spell.GetSpellTexture(spell))
        icon.texture:SetDesaturated(#gone == 0)
    end
    result.cross:SetShown(#gone == 0)
    result.left = LOOK
    ns.come(result, true)
    tranq:Show()
    call:Show()
end

local judge = CreateFrame("Frame")
judge:Hide()
judge:SetScript("OnUpdate", function(_, passed)
    if not before then
        return
    end
    judge.left = judge.left - passed
    local now = UnitExists(before.unit) and not readable(UnitIsDead(before.unit)) and buffsOf(before.unit) or nil
    local gone = {}
    for id, buff in pairs(now and before.buffs or {}) do
        if not now[id] then
            gone[#gone + 1] = buff
        end
    end
    if now and (#gone > 0 or judge.left <= 0) then
        showResult(judge.spell, gone)
    end
    if not now or #gone > 0 or judge.left <= 0 then
        judge:Hide()
        before = nil
    end
end)

local function purged(spell)
    held[spell] = GetTime() + STAY
    if before and before.buffs then
        judge.spell, judge.left = spell, WAIT
        judge:Show()
    end
end

if result then
    result.left = 0
    result:SetScript("OnUpdate", function(_, passed)
        result.left = result.left - passed
        if result.left <= 0 then
            ns.come(result, false)
        end
    end)
    result:SetScript("OnHide", function()
        if not result.there then
            ns.updateCalls()
        end
    end)
end
if kit.cleanse then
    local spells = {}
    for i, spell in ipairs(kit.cleanse) do
        spells[i] = {spell, {Magic = true}}
    end
    cleanse, updateCleanse = newRemovals("cleanse", spells, {"party1", "party2"}, HELD)
end

local function enemyOf(number)
    return enemies[number]
end

-- The number of a mate is the one in macros.
local mates = {}
local function mateOf(number)
    return mates[number]
end

local function findMates()
    wipe(mates)
    for number, entry in ipairs(cleanse and ns.mates() or {}) do
        mates[number] = entry.unit
    end
end

local function update(sample)
    wipe(isReady)
    ns.startLights()
    asking:SetShown(not still:IsShown())
    call:SetShown(ns.db.setup or ns.db.defend or ns.db.tranq or ns.db.cleanse or ns.db.lastStand or still:IsShown())
    updateSetup(sample)
    updateKick(sample)
    updatePeel(sample)
    updateDefend(sample)
    if tranq then
        updateTranq(sample, enemyOf)
    end
    if cleanse then
        updateCleanse(sample, mateOf)
    end
    updateFree(sample)
    ns.endLights()
end

local KINDS = {"setup", "kick", "peel", "defend", "tranq", "cleanse", "lastStand"}
local function isAsked()
    for _, kind in ipairs(KINDS) do
        if ns.db[kind] then
            return true
        end
    end
    return false
end

local driver, sinceTick, sinceFind = CreateFrame("Frame"), 0, 0
driver:Hide()
driver:SetScript("OnUpdate", function(_, elapsed)
    sinceTick, sinceFind = sinceTick + elapsed, sinceFind + elapsed
    if sinceTick < TICK then
        return
    end
    sinceTick = 0
    local asked = isAsked()
    if still.there and GetTime() >= still.till then
        ns.come(still, false)
    end
    if sinceFind >= (practicing() and 0.2 or 1) then
        sinceFind = 0
        if asked then
            findEnemies()
            findMates()
        end
        ns.updateProcs()
    end
    if asked then
        update(false)
    end
    if ns.db.stillReady then
        if not asked then
            wipe(isReady)
            findMine()
        end
        note()
    end
end)

function ns.updateCalls()
    local sample = ns.isSample() or ns.isSample("calls") and not practicing()
    local arena = select(2, IsInInstance()) == "arena"
    local on = arena or practicing()
    if on and not sample and not driver:IsShown() then
        wipe(onGlobal) -- outside only the kicks were kept up to date
    end
    driver:SetShown(on and not sample)
    findMates()
    if sample then
        update(true)
    elseif on then
        findEnemies()
        update(false)
    else
        for _, frame in pairs({call, kick, peel}) do
            frame:Hide()
        end
        ns.come(still, false, true)
        for _, gates in ipairs({bursts, prizes, free}) do
            for _, gate in ipairs(gates) do
                switch(gate.container, false)
            end
        end
        ns.startLights()
        ns.endLights()
    end
end

local function isHealer(target)
    local unit = healer and enemies[healer]
    if not unit or not target then
        return true
    end
    return not readable((UnitName(unit))) or isNamed(unit, target)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_DEAD")
events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
for event in pairs(CAST_STARTS) do
    events:RegisterUnitEvent(event, "target")
end
events:SetScript("OnEvent", function(_, event, first, second, spell, sentSpell)
    if event == "SPELL_UPDATE_COOLDOWN" then
        for _, id in ipairs(driver:IsShown() and WATCHED or kit.kick) do
            local info = C_Spell.GetSpellCooldown(id)
            onGlobal[id] = info and info.isOnGCD
        end
    elseif event == "PLAYER_DEAD" then
        if ns.db.stillReady and driver:IsShown() and showStill() > 0 then
            call:Show()
        end
    elseif CAST_STARTS[event] then
        targetCasts()
    elseif event == "UNIT_SPELLCAST_SENT" then
        if kit.trap and readable(sentSpell) == INTIMIDATION then
            stunTarget = readable(second)
        end
        if purges[readable(sentSpell) or 0] and not judge:IsShown() then
            remember(readable(second))
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        spell = readable(spell)
        if spell then
            guard(spell)
            pressed[spell] = not removes[spell] and GetTime() or nil
        end
        if purges[spell or 0] then
            purged(spell)
        end
        if spell == TRAP then
            trapUntil = nil
        elseif spell and kit.burst and kit.burst[spell] then
            burstUntil = GetTime() + burstLasts(spell)
        elseif kit.trap and spell == INTIMIDATION and driver:IsShown() and isHealer(stunTarget) and trapReady then
            trapUntil = GetTime() + STUN_SECONDS
            if ns.db.setup then
                ns.play(ns.db.trapSound)
            end
        end
    else
        trapUntil, burstUntil, guardedUntil = nil, nil, 0
        wipe(pressed)
        wipe(calm)
        wipe(ticks)
        ns.come(still, false, true)
        -- On login, after a reload and in arenas practice is over.
        if first or second or select(2, IsInInstance()) == "arena" then
            ns.db.practice = false
        end
        ns.updateCalls()
    end
end)
