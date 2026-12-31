-- Diminishing returns outside arenas, for nameplates. Only in arenas the game tells them. Everywhere else what is known is your own crowd
-- control: when it lands on somebody and when it is gone. What others cast stays unknown and is never guessed.
local _, ns = ...
local readable = ns.readable
local SECONDS, FRESH, LAID = 20, 1.5, 60 -- how long it lasts, and how soon after a cast its crowd control is there: at once, or once somebody steps on it
local LEFT = ns.forever and 3 or 2 -- how many land before nothing does
-- In a fight the game keeps to itself what somebody has on them. Then your own cast at them counts, unless the game said it missed, and the time
-- runs from the latest moment it can be over: rather a little too long than telling you they are free when they aren't.
local LONGEST = ns.forever and {Stun = 6, default = 15} or {Stun = 6, default = 8}
local LANDED, FAILED = 0.4, {IMMUNE = true, MISS = true, RESIST = true, DODGE = true, PARRY = true, REFLECT = true, EVADE = true, DEFLECT = true}
local MINE = "HARMFUL|CROWD_CONTROL|PLAYER"

local people = {} -- [who] = {running = {{word, kind, texture, immune, start, seconds, times}, ...}, on = {[aura] = entry}, many}
local casts = {} -- the latest first: {spell, at, laid}

local function who(unit)
    local name = ns.fullName(unit)
    return readable(UnitGUID(unit)) or name and ns.nameKey(name)
end

local function lately()
    local now = GetTime()
    for i = #casts, 1, -1 do
        if now - casts[i].at > (casts[i].laid and LAID or FRESH) then
            table.remove(casts, i)
        end
    end
    return casts[1] and casts[1].spell
end

local function begin(person, spell)
    local word = spell and ns.returnWords(spell)
    if not word then
        return
    end
    local entry
    for _, other in ipairs(person.running) do
        entry = other.word == word and other or entry
    end
    if not entry then
        entry = {word = word, times = 0}
        person.running[#person.running + 1] = entry
    end
    entry.kind, entry.texture = ns.returnKind(spell), C_Spell.GetSpellTexture(spell)
    entry.times, entry.at = entry.times + 1, GetTime()
    entry.immune = entry.times >= LEFT
    entry.start, entry.seconds = nil, nil -- the time only runs once it is over
    return entry
end

local function finish(entry, ends)
    local now = GetTime()
    entry.start, entry.seconds = ends and math.min(ends, now) or now, SECONDS
end

local function look(unit, again) -- again: {[aura] = true}, what was cast anew on top of itself
    local key = who(unit)
    if not key then
        return
    end
    local person = people[key]
    local fine, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, MINE)
    ids = fine and readable(ids) or nil
    for _, id in ipairs(ids or {}) do
        if readable(id) == nil then
            ids = nil
            break
        end
    end
    if not person and (ids and #ids == 0) then
        return
    end
    person = person or {running = {}, on = {}, many = 0}
    people[key] = person
    if not ids then -- then the number of them has to do, right after your own cast
        local many = readable(C_LossOfControl.GetActiveLossOfControlDataCountByUnit(unit)) or 0
        if many > person.many and not person.on.any then
            person.on.any = begin(person, lately())
        elseif many == 0 and person.on.any then
            finish(person.on.any)
            person.on.any = nil
        end
        person.many = many
        return
    end
    local there = {}
    for _, id in ipairs(ids) do
        there[id] = true
        if person.on[id] == nil or again and again[id] then
            local known, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
            aura = known and readable(aura) or nil
            local entry = begin(person, aura and readable(aura.spellId) or lately())
            if entry then
                entry.ends = aura and readable(aura.expirationTime)
            end
            person.on[id] = entry or false
        end
    end
    for id, entry in pairs(person.on) do
        if not there[id] then
            if entry then
                finish(entry, entry.ends)
            end
            person.on[id] = nil
        end
    end
end

local failed = {} -- [who] = when the game last said that something missed them
local function assume(key, spell, at)
    if (failed[key] or -1) >= at - 0.3 then -- the game may say so a moment before the cast is through
        return false
    end
    local person = people[key] or {running = {}, on = {}, many = 0}
    local word = ns.returnWords(spell)
    for _, entry in ipairs(person.running) do
        if entry.word == word and entry.at >= at - 0.2 then
            return false -- the game has told it
        elseif entry.word == word and entry.immune and entry.start and GetTime() < entry.start + entry.seconds then
            return false
        end
    end
    people[key] = person
    local entry = begin(person, spell)
    local long = entry.kind == Enum.SpellDiminishCategory.Stun and LONGEST.Stun or LONGEST.default
    entry.start, entry.seconds = at, SECONDS + long / 2 ^ (entry.times - 1)
    return true
end

local function aimedAt(name)
    for _, unit in ipairs(name and name ~= "" and {"target", "mouseover", "focus"} or {}) do
        local full = readable(UnitExists(unit)) and ns.fullName(unit)
        if full and (ns.nameKey(full) == ns.nameKey(name) or readable((UnitName(unit))) == name) then
            return unit
        end
    end
    if name and name ~= "" then
        for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
            local unit = readable(plate.unitToken or plate.namePlateUnitToken)
            if unit and readable((UnitName(unit))) == name then
                return unit
            end
        end
    end
    return "target"
end

-- In the open and in battlegrounds: in arenas they stand on the arena frames, in dungeons there is nobody to count them on.
local PLACES = {none = true, pvp = true}
function ns.wantsReturns()
    return ns.db.platesReturns and PLACES[select(2, IsInInstance())]
end

-- What runs on somebody: drawn like what the game tells in arenas.
function ns.ownReturns(unit)
    local person = people[who(unit) or ""]
    return person and person.running or {}
end

local function forget()
    local now, changed = GetTime(), false
    for key, person in pairs(people) do
        for i = #person.running, 1, -1 do
            local entry = person.running[i]
            if entry.start and now >= entry.start + entry.seconds then
                table.remove(person.running, i)
                changed = true
            end
        end
        if #person.running == 0 and not next(person.on) then
            people[key] = nil
        end
    end
    return changed
end

-- changed(unit) once something is new on that unit, changed() if it may be anybody.
function ns.watchOwnReturns(changed)
    local function counts(unit)
        return unit and ns.wantsReturns() and readable(UnitIsPlayer(unit))
            and readable(UnitCanAttack("player", unit)) ~= false
    end
    local sent
    ns.unitEvents({UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_SUCCEEDED = true}, {"player", "pet"}, function(_, event, from, one, two, three)
        if event == "UNIT_SPELLCAST_SENT" then
            local spell = readable(three)
            if spell and ns.returnWords(spell) and not ns.isGround(spell) then
                local unit = aimedAt(readable(one))
                sent = counts(unit) and {spell = spell, who = who(unit)} or nil
            end
            return
        end
        local spell = readable(two)
        if sent and spell == sent.spell and sent.who and from == "player" then
            local key, at = sent.who, GetTime()
            sent = nil
            C_Timer.After(LANDED, function()
                if assume(key, spell, at) then
                    changed()
                end
            end)
        end
        if spell and ns.returnWords(spell) then
            table.insert(casts, 1, {spell = spell, at = GetTime(), laid = ns.isGround(spell)})
        end
    end)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"UNIT_AURA", "NAME_PLATE_UNIT_ADDED", "PLAYER_ENTERING_WORLD", "UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED", "UNIT_COMBAT"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit, info)
        unit = readable(unit)
        if event == "PLAYER_ENTERING_WORLD" then
            wipe(people)
            wipe(casts)
            wipe(failed)
            changed()
        elseif event == "UNIT_COMBAT" then
            if FAILED[readable(info) or ""] and counts(unit) then
                failed[who(unit) or ""] = GetTime()
            end
        elseif event == "UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED" then -- whether the game ever tells it here is noted, nobody knows yet
            if select(2, IsInInstance()) ~= "arena" then
                SlideUIProfiles.returnsOutside = (SlideUIProfiles.returnsOutside or 0) + 1
            end
        elseif unit and unit:find("^nameplate") and counts(unit) then
            local again = {}
            local updated = event == "UNIT_AURA" and readable(info) and readable(info.updatedAuraInstanceIDs)
            if updated and casts[1] and GetTime() - casts[1].at < 0.5 then
                for _, id in ipairs(updated) do
                    if readable(id) then
                        again[id] = true
                    end
                end
            end
            look(unit, again)
            changed(unit)
        end
    end)
    ns.every(0.5, function()
        if next(people) and forget() then
            changed()
        end
    end)
end
