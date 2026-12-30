-- Profiles: every character uses one, "Default" until it is told otherwise. A profile can be handed on as a line of text.
local _, ns = ...
local PREFIX = "SLIDE1:"
local DEFAULT = "Default"
-- What belongs to this account and not to a look: never handed on, kept from the profile in use.
local PRIVATE = {"addonsOff", "replaced", "retired", "seen", "dummy", "testing", "queueCentred", "roomy", "healingOff", "sharper",
    "dialogBefore", "names", "questPage", "meterSeated", "purgeSeen", "welcomed", "petBefore", "platesBefore", "edgeBefore",
    "autoLoot", "windows", "baseSeconds", "ownHelp", "ownView"}
-- What was changed once and is done. Without them the next login would do it again, over what came with the text.
local DONE = {}
for _, key in ipairs({"whole", "trades", "teamed", "raidLines", "calmer", "queueMoved", "castMoved", "platesStay", "oneCall", "faintEdge",
        "soloQueues", "split", "parted", "queueApart", "guardians", "bothChats", "kickAsked", "fromTop"}) do
    DONE[key] = true
end
-- What was one setting for several things until 0.8.1.
local PARTED = {immune = {"enemiesImmune", "platesImmune"}, threat = {"partyThreat", "platesThreat"}, unitsName = {"targetName", "focusName"}} -- your own name never showed
for _, ending in ipairs({"Long", "High", "Percent"}) do
    PARTED["units" .. ending] = {"player" .. ending, "target" .. ending, "focus" .. ending}
end
local function takeApart(saved)
    for old, new in pairs(PARTED) do
        for _, key in ipairs(new) do
            if saved[key] == nil then
                saved[key] = saved[old]
            end
        end
        saved[old] = nil
    end
    for _, key in ipairs({"player", "target", "focus", "party", "enemies"}) do -- a switch until 0.8.2
        if saved[key .. "Percent"] == false then
            saved[key .. "Health"] = "off"
        end
        saved[key .. "Percent"] = nil
    end
    if type(saved.chatClock) == "boolean" then
        saved.chatClock = saved.chatClock and "short" or "off"
    end
    if saved.cursorWhen == "shake" then
        saved.cursorWhen, saved.cursorShake = "never", true -- shaking has a switch of its own
    end
    return saved
end
local POINTS = {CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true}

local function copy(value)
    return type(value) == "table" and CopyTable(value) or value
end
ns.copy = copy

local inUse -- the name of the profile that is loaded

-- The settings of this character. first: what there was before there were profiles.
function ns.openProfile(first)
    SlideUIProfiles = SlideUIProfiles or {list = {[DEFAULT] = first}, used = {}}
    local list = SlideUIProfiles.list
    list[DEFAULT] = list[DEFAULT] or {}
    inUse = nil
    inUse = ns.profile()
    return takeApart(list[inUse])
end

local function spec()
    local index = C_SpecializationInfo.GetSpecialization()
    return index and C_SpecializationInfo.GetSpecializationInfo(index) or nil
end

-- The one this character should have: one for all, or one per specialization, where a new one starts with that for all.
local function meant()
    local who = UnitGUID("player")
    local perSpec = SlideUIProfiles.specs and SlideUIProfiles.specs[who]
    local name = perSpec and perSpec[spec() or 0] or SlideUIProfiles.used[who]
    return SlideUIProfiles.list[name] and name or DEFAULT
end

function ns.profile()
    return SlideUIProfiles.list[inUse] and inUse or meant()
end

function ns.perSpec()
    return SlideUIProfiles.specs ~= nil and SlideUIProfiles.specs[UnitGUID("player")] ~= nil
end

function ns.setPerSpec(on)
    local who, now = UnitGUID("player"), ns.profile()
    SlideUIProfiles.specs = SlideUIProfiles.specs or {}
    SlideUIProfiles.specs[who] = on and {[spec() or 0] = now} or nil
    SlideUIProfiles.used[who] = now
end

-- Another specialization with another profile. A reload needs a click, so it is offered.
local offer, offered
local function checkSpec()
    local name = meant()
    if name == offered or InCombatLockdown() then
        return
    end
    if offer then
        if offer.asks.title == offered then -- the window may ask something else by now
            offer:Hide()
        end
        offer, offered = nil, nil
    end
    if ns.perSpec() and name ~= ns.profile() then
        offered = name
        offer = ns.ask({title = name, line = "The profile of this specialization.", action = {"Load it", reload = true}, other = {"Not now"}})
    end
end
local watch = CreateFrame("Frame")
watch:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:RegisterEvent("PLAYER_ENTERING_WORLD")
watch:SetScript("OnEvent", function()
    if SlideUIProfiles and inUse and not ns.asleep then
        checkSpec()
    end
end)

function ns.profileNames()
    local names = {}
    for name in pairs(SlideUIProfiles.list) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b)
        if (a == DEFAULT) ~= (b == DEFAULT) then
            return a == DEFAULT
        end
        return a < b
    end)
    return names
end

function ns.useProfile(name)
    local who = UnitGUID("player")
    if ns.perSpec() then
        SlideUIProfiles.specs[who][spec() or 0] = name
    else
        SlideUIProfiles.used[who] = name
    end
    inUse = name
    ns.reload()
end

local function free(name)
    local try, number = name, 2
    while SlideUIProfiles.list[try] do
        try, number = name .. " " .. number, number + 1
    end
    return try
end

function ns.addProfile(name, settings)
    name = free(name)
    SlideUIProfiles.list[name] = settings or CopyTable(ns.saved)
    ns.useProfile(name)
end

function ns.canDelete(name)
    return name ~= DEFAULT and name ~= ns.profile()
end

function ns.deleteProfile(name)
    if ns.canDelete(name) then
        SlideUIProfiles.list[name] = nil
    end
end

function ns.exportProfile()
    local out = CopyTable(ns.saved)
    for _, key in ipairs(PRIVATE) do
        out[key] = nil
    end
    return PREFIX .. C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(C_EncodingUtil.SerializeCBOR(out)))
end

-- Spell ids may come back as text.
local function spells(from)
    local out = {}
    for spell, on in pairs(type(from) == "table" and from or {}) do
        if tonumber(spell) and type(on) == "boolean" then
            out[tonumber(spell)] = on
        end
    end
    return out
end

local TABLES = {
    colors = function(from)
        local out = {}
        for role in pairs(ns.COLOR_SETS.standard) do
            local color = from[role]
            if type(color) == "table" and type(color[1]) == "number" and type(color[2]) == "number" and type(color[3]) == "number" then
                out[role] = {Saturate(color[1]), Saturate(color[2]), Saturate(color[3])}
            end
        end
        return out
    end,
    ignored = spells,
    clicks = function(from)
        local out = {}
        for spec, keys in pairs(from) do
            local ours = {}
            for key, what in pairs(type(keys) == "table" and keys or {}) do
                if type(key) == "string" and #key < 40 and (type(what) == "number" or what == "target" or what == "menu") then
                    ours[key] = what
                end
            end
            out[tonumber(spec) or tostring(spec)] = ours
        end
        return out
    end,
    lists = function(from)
        local out = {}
        for _, list in ipairs(ns.LISTS) do
            out[list.key] = type(from[list.key]) == "table" and spells(from[list.key]) or nil
        end
        return out
    end,
    modules = function(from)
        local out = {}
        for key, on in pairs(from) do
            out[key] = type(key) == "string" and type(on) == "boolean" and on or nil
            if on == false then
                out[key] = false
            end
        end
        return out
    end,
    places = function(from)
        local out = {}
        for key, place in pairs(from) do
            if type(place) == "table" and POINTS[place[1]] and POINTS[place[2]] and type(place[3]) == "number" and type(place[4]) == "number" then
                out[key] = {place[1], place[2], place[3], place[4]}
            end
        end
        return out
    end,
}

local function isAllowed(key, value)
    for _, option in ipairs(ns.allowed[key]) do
        if option[1] == value then
            return true
        end
    end
    return false
end

-- Text from somebody else: only settings we know, of the right kind and within what the sliders allow.
function ns.readProfile(text)
    text = text:gsub("%s", "")
    local prefix = text:sub(1, #ns.FORMER.prefix) == ns.FORMER.prefix and ns.FORMER.prefix or PREFIX
    if text:sub(1, #prefix) ~= prefix then
        return nil
    end
    local fine, from = pcall(function()
        return C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(text:sub(#prefix + 1))))
    end)
    if not fine or type(from) ~= "table" then
        return nil
    end
    local out = {}
    for _, key in ipairs(PRIVATE) do
        out[key] = copy(ns.saved[key])
    end
    for key, value in pairs(takeApart(from)) do
        local known = ns.DEFAULTS[key]
        if key == "partyAttackers" and type(value) == "boolean" then -- a switch until 0.8.1
            value = value and "numbers" or "none"
        end
        if type(key) ~= "string" or tContains(PRIVATE, key) then
            known = nil
        elseif DONE[key] then
            out[key] = value == true or nil
        elseif TABLES[key] then
            out[key] = type(value) == "table" and TABLES[key](value) or nil
        elseif known ~= nil and type(value) == type(known) or known == nil and (key:find("^fade%u") and type(value) == "number"
                or key:find("^game%u") and (type(value) == "number" or type(value) == "boolean")) then
            local range = ns.ranges[key] or known == nil and key:find("^fade%u") and {0, 1}
            if range then
                value = type(value) == "number" and value == value and math.min(math.max(value, range[1]), range[2]) or nil
            elseif known == nil and type(value) == "number" or ns.allowed[key] and not isAllowed(key, value) then
                value = nil
            end
            out[key] = value
        end
    end
    -- The layout of the bars doesn't come along. Blocks of twelve over plain rows, or the other way round, would pull them apart.
    local ours = ns.isOn("blocks")
    if ns.barShape() and (out.modules and out.modules.blocks or false) ~= ours then
        out.modules = out.modules or {}
        out.modules.blocks = ours
        for _, key in ipairs(ns.BAR_ORDER) do
            out[key] = ns.saved[key]
        end
    end
    return out
end
