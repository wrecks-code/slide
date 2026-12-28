-- Which other addon shows its own thing where a part of ours is, found by what is on the screen and not by its name. Every frame
-- can say which file made it, and with that whose it is. What can't be told for sure counts as nothing: better one addon missed
-- than a wrong question. Nothing here is changed, only read, outside of fights, and each look goes once over what stands there.
local _, ns = ...
local raw = CreateFrame("Frame") -- its methods, so nothing an addon put over its own is called
local function readable(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end
local GAME, LIBRARY, OURS = 1, 2, 3
local DEEP, MOST = 8, 8000

-- A library inside an addon works for every other addon too, so its folder says nothing.
local LIBRARY_FOLDERS = {libs = true, lib = true, libraries = true, embeds = true, external = true, externals = true, libstub = true, ouf = true}
local function isLibrary(folder)
    local low = folder:lower()
    return LIBRARY_FOLDERS[low] ~= nil or folder:find("^Lib[%u%-]") ~= nil or low:find("_libraries$") ~= nil or low:find("^ace%d") ~= nil or low:find("^ace%a+%-%d") ~= nil
end

local makers = {} -- [where] = its addon, one of the above, or false
local function makerIn(where)
    where = where:gsub("\\", "/")
    local folder, rest = where:match("^[@%[]?Interface/AddOns/([^/]+)/(.+)$")
    if not folder then
        return where:find("^[@%[]?Interface/[^/]+/") and not where:find("AddOns") and GAME or false
    elseif folder:find("^Blizzard_") then
        return GAME
    elseif ns.isOurs(folder) then
        return OURS
    elseif not C_AddOns.DoesAddOnExist(folder) then
        return false
    end
    for part in (folder .. "/" .. rest):gmatch("[^/]+") do
        if isLibrary(part) then
            return LIBRARY
        end
    end
    return folder
end
local function makerOf(frame)
    local fine, where = pcall(raw.GetSourceLocation, frame)
    where = fine and readable(where) or nil
    if type(where) ~= "string" then
        return false
    end
    if makers[where] == nil then
        makers[where] = makerIn(where)
    end
    return makers[where]
end

local function attribute(frame, name)
    local fine, value = pcall(raw.GetAttribute, frame, name)
    return fine and readable(value) or nil
end
local function sizeOf(frame)
    return readable(raw.GetWidth(frame)) or 0, readable(raw.GetHeight(frame)) or 0
end
local function isSeen(frame)
    return readable(raw.IsVisible(frame)) == true and (readable(raw.GetEffectiveAlpha(frame)) or 0) > 0.05
end
local function childrenOf(frame)
    local list = {}
    for _, child in ipairs({raw.GetChildren(frame)}) do
        if not raw.IsForbidden(child) and raw.CanBeAccessedInContext(child) then
            list[#list + 1] = child
        end
    end
    return list
end

-- A bar at least that wide inside of it, and whose it is.
local function barOf(frame, least, depth)
    for _, child in ipairs(childrenOf(frame)) do
        if readable(raw.IsShown(child)) then
            local wide, high = sizeOf(child)
            if raw.GetObjectType(child) == "StatusBar" and wide >= least and high >= 2 and wide >= 2 * high then
                return child, makerOf(child)
            elseif depth > 1 then
                local bar, maker = barOf(child, least, depth - 1)
                if bar then
                    return bar, maker
                end
            end
        end
    end
end

local function isAddon(maker)
    return type(maker) == "string"
end

-- Calls visit(frame, its addon, whether a group header holds it) for all that belongs to addons, from the screen inwards. Frames
-- in a group header are made by the game for the addon the header is from. visit returns true if there is no need to look inside.
local function walk(visit)
    local count = 0
    local function inside(parent, owner, depth)
        local held = {}
        local i = 1
        while owner and attribute(parent, "child" .. i) do
            held[attribute(parent, "child" .. i)] = true
            i = i + 1
        end
        for _, child in ipairs(childrenOf(parent)) do
            count = count + 1
            if count > MOST then
                return
            end
            local maker = makerOf(child)
            local mine = isAddon(maker) and maker or (maker == LIBRARY or maker == GAME and held[child]) and owner or nil
            if (mine or maker == LIBRARY) and not visit(child, mine, held[child] == true) and depth < DEEP and readable(raw.IsVisible(child)) then
                inside(child, mine, depth + 1)
            end
        end
    end
    inside(UIParent, nil, 1)
end

local function isMainBarGone()
    for _, other in ipairs({HasVehicleActionBar or false, HasOverrideActionBar or false, C_PetBattles and C_PetBattles.IsInBattle or false}) do
        if other and other() then
            return false
        end
    end
    return ActionButton1 ~= nil and not ActionButton1:IsVisible()
end

-- {[addon] = {[module] = true}}
function ns.foundParts()
    local found, units, actions = {}, {}, {}
    local function add(addon, key)
        found[addon] = found[addon] or {}
        found[addon][key] = true
    end
    walk(function(frame, owner, isHeld)
        local unit = attribute(frame, "unit")
        if type(unit) == "string" and raw.IsProtected(frame) then
            local seen, wide = isSeen(frame), sizeOf(frame)
            local bar, maker
            if wide > 0 then
                bar, maker = barOf(frame, 0.6 * wide, 4)
            end
            local by = owner or isAddon(maker) and maker or nil
            if by and bar and (seen or UnitWatchRegistered and UnitWatchRegistered(frame)) then -- the second kind comes up once there is somebody
                units[by] = units[by] or {}
                units[by][unit] = units[by][unit] == "alone" and "alone" or seen and not isHeld and "alone" or seen and "held" or units[by][unit] or "waits"
            end
            return true
        elseif owner and attribute(frame, "type") == "action" and isSeen(frame) then
            local wide, high = sizeOf(frame)
            local slot = attribute(frame, "action")
            if slot and wide > 15 and math.abs(wide - high) < 0.3 * wide then
                actions[owner] = actions[owner] or {}
                actions[owner][slot] = true
            end
            return true
        end
    end)
    local members, team = IsInRaid() and GetNumGroupMembers() or 0, IsInRaid() and 0 or GetNumSubgroupMembers()
    for addon, list in pairs(units) do
        local party, raid = 0, 0
        for unit, how in pairs(list) do
            party = party + (how ~= "waits" and unit:find("^party%d$") and 1 or 0)
            raid = raid + (how ~= "waits" and unit:find("^raid%d+$") and 1 or 0)
        end
        -- The whole group, so frames for tanks or a single friend don't count.
        if team > 0 and party >= team then
            add(addon, "party")
        end
        if members > 1 and raid >= math.max(2, members / 2) then
            add(addon, "raid")
        end
        if list.player == "alone" and list.target then
            add(addon, "units")
        end
        if list.arena1 and list.arena2 then
            add(addon, "enemies")
        end
    end
    -- More buttons beside the game's own bars only add to them.
    for addon, slots in pairs(isMainBarGone() and actions or {}) do
        local count = 0
        for _ in pairs(slots) do
            count = count + 1
        end
        if count >= 6 then
            add(addon, "actionbars")
            add(addon, "blocks")
        end
    end
    return found
end

local WIDE_PLATE = 60
local function isHealth(bar, unit)
    local fine, _, most = pcall(bar.GetMinMaxValues, bar)
    most = fine and readable(most) or nil
    local health = readable(UnitHealthMax(unit))
    return not most or not health or most == health
end

-- The addons with a bar of their own over every enemy in view, and how many of those there are.
function ns.foundPlates()
    local count, all = 0, nil
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = not plate:IsForbidden() and readable(plate.unitToken or plate.namePlateUnitToken)
        if unit and readable(UnitCanAttack("player", unit)) then
            local here = {}
            for _, child in ipairs(childrenOf(plate)) do
                local maker = makerOf(child)
                if (isAddon(maker) or maker == LIBRARY) and readable(raw.IsShown(child)) and (readable(ns.plateAlpha(child)) or 0) > 0.05 then
                    local bar, from
                    if raw.GetObjectType(child) == "StatusBar" and sizeOf(child) >= WIDE_PLATE then
                        bar, from = child, maker
                    else
                        bar, from = barOf(child, WIDE_PLATE, 3)
                    end
                    local by = isAddon(maker) and maker or isAddon(from) and from or nil
                    if by and bar and isHealth(bar, unit) then
                        here[by] = true
                    end
                end
            end
            count = count + 1
            for by in pairs(all or {}) do
                all[by] = here[by]
            end
            all = all or here
        end
    end
    return all or {}, count
end

-- The addons with a window full of square buttons on the screen: bags, if it comes and goes with ours.
local SLOTS = 16
function ns.foundWindows()
    local windows = {}
    walk(function(frame, owner)
        if owner and isSeen(frame) and raw.GetObjectType(frame):find("Button") then
            local wide, high = sizeOf(frame)
            if wide >= 20 and wide <= 64 and math.abs(wide - high) < 2 then
                windows[owner] = (windows[owner] or 0) + 1
            end
            return true
        end
    end)
    for owner, count in pairs(windows) do
        windows[owner] = count >= SLOTS or nil
    end
    return windows
end

-- When to look: with everybody at the login and when a group or raid comes together (Suite.lua), here the plates and the bags.
-- Both only until they gave an answer once.
local function isCalm()
    return not InCombatLockdown() and not IsInInstance()
end

local AGAIN = 2 -- seconds: a cast bar or a timer is gone by then, a health bar is not
function ns.watchPlates(tell)
    local events, waiting = CreateFrame("Frame"), false
    local function look()
        waiting = false
        if not isCalm() then
            return
        end
        local first, before = ns.foundPlates()
        if before < 2 then
            return
        end
        waiting = true
        C_Timer.After(AGAIN, function()
            waiting = false
            if not isCalm() then
                return
            end
            local second, after = ns.foundPlates()
            if after < 2 then
                return
            end
            events:UnregisterAllEvents()
            for addon in pairs(second) do
                if first[addon] then
                    tell(addon, "plates")
                end
            end
        end)
    end
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    events:SetScript("OnEvent", function()
        if not waiting and isCalm() then
            waiting = true
            C_Timer.After(AGAIN, look)
        end
    end)
end

function ns.watchBags(tell)
    local window, open, done = SlideUIBags, nil, false
    if not window then
        return
    end
    window:HookScript("OnShow", function()
        open = nil
        if not done then
            C_Timer.After(0.3, function()
                -- At a merchant or a bank other windows come and go with the bags too.
                open = window:IsShown() and isCalm() and not UnitExists("npc") and ns.foundWindows() or nil
            end)
        end
    end)
    window:HookScript("OnHide", function()
        if done or not open then
            return
        end
        C_Timer.After(0.3, function()
            if not open or window:IsShown() or not isCalm() then
                return
            end
            done = true
            local still = ns.foundWindows()
            for addon in pairs(open) do
                if not still[addon] then
                    tell(addon, "bags")
                end
            end
        end)
    end)
end
