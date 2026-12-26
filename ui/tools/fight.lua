-- Plays on after tests.lua, when every module runs: the same frames through town, arena and fights, with everything about
-- others secret, every event they listen to and the mouse over all of them. No protected frame may be touched, nothing may break.
dofile((arg[0]:gsub("[^/]*$", "")) .. "tests.lua")
print("== fights")
local SECRET, where, seen = W.SECRET, "", {}
local function run(what, call, ...)
    local args, n = {...}, select("#", ...)
    xpcall(function() call(unpack(args, 1, n)) end, function(err)
        local text = tostring(err):gsub("^.*/", "")
        if not seen[text] then
            seen[text] = true
            print("FAIL in a fight: " .. text .. "  [" .. where .. ", " .. what .. "]" .. (os.getenv("TRACE") and debug.traceback() or ""))
        end
    end)
end

local function stranger(unit)
    return type(unit) == "string" and unit ~= "player" and unit ~= "pet" and not unit:find("^party")
end
local hide = false
for _, name in ipairs({"UnitName", "UnitGUID", "UnitClass", "UnitClassBase", "UnitHealth", "UnitHealthMax", "UnitIsUnit",
        "UnitCastingInfo", "UnitCastingDuration", "UnitChannelDuration"}) do
    local real = _G[name]
    _G[name] = function(unit, ...)
        if hide and (stranger(unit) or name == "UnitHealth") then
            if name == "UnitCastingInfo" then
                if unit == "arena2" or unit == "nameplate1" then -- not everybody casts
                    return
                end
                return SECRET, SECRET, SECRET, SECRET, SECRET, false, SECRET, SECRET, SECRET
            end
            return SECRET, SECRET
        end
        if name == "UnitName" and UnitExists(unit) and not real(unit) then
            return "Somebody"
        end
        return real and real(unit, ...)
    end
end
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return {} end}
Clamp = Clamp or function(value, low, high) return math.min(math.max(value, low), high) end
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
local colorOf = C_ClassColor.GetClassColor
C_ClassColor.GetClassColor = function(class)
    return colorOf(class ~= SECRET and class or "MAGE")
end

local UNITS = {"player", "pet", "target", "party1", "party2", "arena1", "arena2", "arena3", "nameplate1", "nameplate2"}
local function argsOf(event, unit)
    if event:find("^UNIT_SPELLCAST_SENT") then
        return "player", SECRET, "guid", 147362
    elseif event:find("^UNIT_SPELLCAST") then
        return unit, "guid", stranger(unit) and SECRET or 147362, stranger(unit) and SECRET or nil, nil
    elseif event:find("^UNIT_") or event:find("^NAME_PLATE_UNIT") then
        return unit
    elseif event:find("^MIRROR_TIMER") then
        return "BREATH", 90000, 180000, -1, 0, "Breath"
    elseif event == "ARENA_OPPONENT_UPDATE" then
        return "arena1", "unseen"
    end
end
local SKIP = {ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_LOGOUT = true, PLAYER_REGEN_DISABLED = true, STOP_TIMER_OF_TYPE = true, START_TIMER = true, ADDON_ACTION_BLOCKED = true}
local NEEDS = {"^CHAT_MSG", "^BN_", "^SPELL_ACTIVATION", "^GUILD_MOTD", "^PVP_ROLE", "^BAG_", "^INSPECT", "^UI_", "^GOSSIP", "^LOOT",
    "^PLAYERBANK", "^ITEM_LOCK", "^PLAYER_HOUSE", "^MODIFIER", "^GLOBAL_MOUSE", "^CVAR"} -- carry data that tests.lua checks

local function everything()
    local list = {}
    for i, frame in ipairs(allobjs) do
        list[i] = frame
    end
    for _, frame in ipairs(list) do
        local name = frame.scripts.OnEvent and debug.getinfo(frame.scripts.OnEvent).source:match("([^/]+)%.lua$")
        local events = {}
        for event in pairs(frame.heard or {}) do
            events[event] = UNITS
        end
        for event, units in pairs(frame.events or {}) do
            events[event] = type(units) == "table" and units or UNITS
        end
        for event, units in pairs(name and events or {}) do
            local skip = SKIP[event]
            for _, pattern in ipairs(NEEDS) do
                skip = skip or event:find(pattern) ~= nil
            end
            for _, unit in ipairs(not skip and (event:find("^UNIT_") or event:find("^NAME_PLATE")) and units or not skip and {"player"} or {}) do
                if not event:find("^NAME_PLATE_UNIT") or unit:find("^nameplate") then -- never told for any other name
                    run(name .. " " .. event .. " " .. unit, frame.scripts.OnEvent, frame, event, argsOf(event, unit))
                end
            end
        end
    end
    for _ = 1, 4 do
        run("ticker", tick, 0.6)
        for _, frame in ipairs(list) do
            if frame.scripts.OnUpdate and frame.shown and debug.getinfo(frame.scripts.OnUpdate).source:find("SlideUI") then
                run("OnUpdate", frame.scripts.OnUpdate, frame, 0.1)
            end
        end
    end
    for _, frame in ipairs(list) do
        if frame.scripts.OnEnter and visible(frame) and debug.getinfo(frame.scripts.OnEnter).source:find("SlideUI") then
            run("mouse over", frame.scripts.OnEnter, frame)
            run("mouse away", frame.scripts.OnLeave or function() end, frame)
        end
    end
    -- A kick at somebody, for the one that has to be found.
    for _, frame in ipairs(list) do
        if frame.events and type(frame.events.UNIT_SPELLCAST_SUCCEEDED) == "table" then
            run("kick", frame.scripts.OnEvent, frame, "UNIT_SPELLCAST_SENT", "player", nil, "guid", 147362)
            run("kick", frame.scripts.OnEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 147362)
        end
    end
    for _, part in ipairs({"apply", "updateBars", "updateFrames", "updatePlates", "updateArena", "updateQueue"}) do
        run(part, ns[part])
    end
end

if ns.isUnlocked() then
    ns.setUnlocked(false)
end
ns.setPreview(false)
local STAGES = {
    {"town", inst = nil, resting = true}, {"dummy in town", inst = nil, resting = true, combat = true, target = true},
    {"waiting room", inst = "arena", state = 2, foes = 0, group = 3}, {"gates open", inst = "arena", state = 3, foes = 3, hide = true},
    {"arena fight", inst = "arena", state = 3, foes = 3, combat = true, hide = true, target = true},
    {"one gone", inst = "arena", state = 3, foes = 2, combat = true, hide = true},
    {"match over", inst = "arena", state = 5, foes = 2, combat = true, hide = true},
    {"back in town, still in combat", inst = nil, resting = true, combat = true, hide = true},
    {"free again", inst = nil, resting = true}, {"battleground", inst = "pvp", state = 3, combat = true, hide = true, target = true},
    {"dungeon", inst = "party", combat = true, target = true}, {"home", inst = nil},
}
local exists, members = UnitExists, GetNumGroupMembers
for _, stage in ipairs(STAGES) do
    local before = W.combat
    where = stage[1]
    W.inst, W.state, W.foes, W.resting, W.target = stage.inst, stage.state or 0, stage.foes or 0, stage.resting, stage.target
    if stage.combat and not before then
        -- The game says so just before the lock.
        for _, frame in ipairs(allobjs) do
            if frame.heard and frame.heard.PLAYER_REGEN_DISABLED and frame.scripts.OnEvent then
                run("PLAYER_REGEN_DISABLED", frame.scripts.OnEvent, frame, "PLAYER_REGEN_DISABLED")
            end
        end
    end
    W.combat, hide = stage.combat or false, stage.hide or false
    for _, pet in ipairs({true, false}) do
        W.pet = pet
        everything()
    end
end
print("fights done")
