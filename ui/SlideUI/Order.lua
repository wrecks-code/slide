-- Which enemy is number 1, 2 and 3, and the own team's order: the same everywhere, on plates, frames and in macros. The
-- healer is number 1 unless set otherwise. The game hides who heals, so Sorting.lua works it out where it can (markSure) and asks for a click before the gates
-- open. FrameSort does it as long as that runs. In combat the order stays, because buttons can't change their unit then.
local _, ns = ...
local order = {}

-- The healer, who comes first in the list if known, goes where you want it.
function ns.withHealerAt(list)
    local place = math.min(ns.saved.enemyHealer, #list)
    if place > 1 and list[1].healer then
        table.insert(list, place, table.remove(list, 1))
    end
    return list
end

local function read()
    local list, taken = {}, {}
    if ns.testing() and not IsInInstance() then
        return {{unit = "target", healer = false}}
    elseif select(2, IsInInstance()) ~= "arena" then
        return list
    end
    if ns.markedHealer then
        list[1] = {unit = ns.markedHealer, healer = true}
        taken[ns.markedHealer] = true
    end
    local api = not ns.sorts and FrameSortApi and FrameSortApi.v3 and FrameSortApi.v3.Enemy
    for _, entry in ipairs(api and api:GetAssignments() or {}) do
        list[#list + 1] = {unit = entry.Unit, healer = entry.Role == "HEALER"}
        taken[entry.Unit] = true
    end
    for i = 1, 3 do
        if not taken["arena" .. i] then
            list[#list + 1] = {unit = "arena" .. i, healer = false}
        end
    end
    if not api then
        list = ns.withHealerAt(list)
    end
    return list
end

function ns.enemies()
    local now = read()
    if #order == 0 or #now == 0 or not InCombatLockdown() then
        order = now
        return order
    end
    for _, entry in ipairs(order) do
        for _, new in ipairs(now) do
            if new.unit == entry.unit then
                entry.healer = new.healer
            end
        end
    end
    return order
end

function ns.numberOf(unit)
    for number, entry in ipairs(ns.enemies()) do
        if entry.unit == unit then
            return number, entry.healer
        end
    end
end

-- In WoW Forever the party frames are for the others, all four of them.
-- The order is a setting, with the words of ROLES. Two of a kind stay as they are in the group. Healer and tank are known by
-- role, or once the spec is.
local team = {}
local ROLES = {HEALER = "healer", TANK = "tank"}
-- count: for the second damage dealer, who has a place of their own if a healer has said so.
function ns.placeOf(role, count)
    local place, found = 0, nil
    count = count or 1
    for word in ns.saved.teamOrder:gmatch("%a+") do
        place = place + 1
        if word == role then
            found, count = place, count - 1
            if count == 0 then
                return place
            end
        end
    end
    return found or place + 1
end

-- If you heal, your two mates in an arena both deal damage.
function ns.youHeal()
    local spec = not ns.forever and C_SpecializationInfo.GetSpecialization()
    return spec and select(5, C_SpecializationInfo.GetSpecializationInfo(spec)) == "HEALER" or false
end
-- The words of the order that count for you: as a healer without another one but with "second", else with one of each.
local function orderWords()
    local list, heals, many = {}, ns.youHeal(), 0
    for word in ns.saved.teamOrder:gmatch("%a+") do
        many = many + (word == "damage" and 1 or 0)
        if word == "damage" and many == 2 and heals then
            list[#list + 1] = "second"
        elseif (word ~= "damage" or many == 1) and not (heals and word == "healer") then
            list[#list + 1] = word
        end
    end
    if heals and many < 2 then
        table.insert(list, (tIndexOf(list, "damage") or #list) + 1, "second")
    end
    return list
end
local TEAM = ns.forever and {"party1", "party2", "party3", "party4"} or {"player", "party1", "party2"}
function ns.team()
    local api = not ns.sorts and FrameSortApi and FrameSortApi.v3 and FrameSortApi.v3.Sorting
    local list, taken = {}, {}
    for _, unit in ipairs(api and not ns.forever and api:GetFriendlyUnits() or {}) do
        if (unit == "player" or unit == "party1" or unit == "party2") and UnitExists(unit) then
            list[#list + 1], taken[unit] = {unit = unit}, true
        end
    end
    for _, unit in ipairs(TEAM) do
        if not taken[unit] and UnitExists(unit) then
            list[#list + 1] = {unit = unit}
        end
    end
    local before = {}
    for place, entry in ipairs(InCombatLockdown() and team or {}) do
        before[entry.unit] = place
    end
    local dealers = 0
    for place, entry in ipairs(list) do
        local spec = ns.partySpec and ns.partySpec(entry.unit)
        local role = ROLES[ns.readable(UnitGroupRolesAssigned(entry.unit))] or spec and ROLES[select(5, GetSpecializationInfoByID(spec))] or "damage"
        entry.healer = role == "healer"
        dealers = dealers + (role == "damage" and entry.unit ~= "player" and 1 or 0)
        entry.place = before[entry.unit] or place + (api and 0 or 10 * ns.placeOf(entry.unit == "player" and "me" or role, role == "damage" and dealers or 1))
    end
    table.sort(list, function(a, b) return a.place < b.place end)
    team = list
    return list
end

-- Your team mates alone, in the same order. Numbers in macros count these, as the game does with its party 1 and 2.
function ns.mates()
    local list = {}
    for _, entry in ipairs(ns.team()) do
        if entry.unit ~= "player" then
            list[#list + 1] = entry
        end
    end
    return list
end

-- Who has which number, as said on the page for macros: mate 1 and 2 in an arena, without a tank.
function ns.mateWords()
    local words = {}
    for _, word in ipairs(orderWords()) do
        if word == "healer" or word == "damage" or word == "second" then
            words[#words + 1] = word == "healer" and "Your healer" or ""
        end
    end
    return words
end

-- Your own place in it, without a tank.
function ns.ownPlace()
    local place = 0
    for _, word in ipairs(orderWords()) do
        place = place + (word == "tank" and 0 or 1)
        if word == "me" then
            return place
        end
    end
end

-- Both orders as lists to drag. Only the healer is called by the role: the others are whoever they are. out: a word that isn't shown and keeps its number.
function ns.orders(out)
    local yours = {key = "teamOrder", name = "Your team",
        what = {me = {"You", "profiles"}, healer = {"Healer", "healer"}, tank = {"Tank", "guard"}, damage = {ns.forever and "Damage" or "Teammate", "all_pvp"}, second = {"Teammate", "all_pvp"}},
        read = function()
            local list = orderWords()
            if tIndexOf(list, out) then
                table.remove(list, tIndexOf(list, out))
            end
            return list
        end,
        keep = function(list)
            local all = {}
            for i, word in ipairs(list) do
                all[i] = word == "second" and "damage" or word
            end
            local place = 0
            for word in ns.saved.teamOrder:gmatch("%a+") do
                place = place + 1
                if word == out or word == "healer" and ns.youHeal() then
                    table.insert(all, math.min(place, #all + 1), word)
                end
            end
            ns.db.teamOrder = table.concat(all, " ")
        end}
    local theirs = {key = "enemyHealer", name = "Enemies in arenas",
        what = {healer = {"Healer", "healer"}, first = {"Enemy", "all_pvp"}, second = {"Enemy", "all_pvp"}},
        read = function()
            local list = {"first", "second"}
            table.insert(list, ns.saved.enemyHealer, "healer")
            return list
        end,
        keep = function(list) ns.db.enemyHealer = tIndexOf(list, "healer") end}
    return yours, theirs
end

function ns.orderPage(on)
    local yours, theirs = ns.orders(ns.forever and "me" or nil)
    if ns.forever then
        ns.kit.order(on, "Order of your team", "Drag them up or down. For the party frames.", {yours})
    else
        ns.kit.order(on, "Order of your team and the enemies", "Drag them up or down. For frames, nameplates and macros.", {yours, theirs})
    end
end
