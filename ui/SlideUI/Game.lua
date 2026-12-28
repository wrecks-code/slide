-- Hidden game settings with one value for arenas and battlegrounds and one for everywhere else, written when you go from one to the other.
local _, ns = ...
local COLUMNS = {"Arena", "World"}
local TITLES = {Arena = "Arenas and battlegrounds", World = "Everywhere else"}

local function yards(value)
    return ("%d yd"):format(value + 0.5)
end

local function hyperframe()
    return C_AddOns.IsAddOnLoaded("Hyperframe") and "Hyperframe"
end

local function plates()
    return C_AddOns.IsAddOnLoaded("BetterBlizzPlates") and "BetterBlizzPlates"
end

-- quiet: follows the zone too, but is not on the page. low, high, step and format make a slider, options buttons, without them it is a tile with that sign. bit(): the setting is one bit of its CVar.
-- owner(): another addon that writes it as well. As long as that runs, the setting is left to it.
-- Values that differ by zone today are in DEFAULTS, all others start as the game has them.
local GROUPS = {
    {"View", {
        {key = "gameZoom", cvar = "cameraDistanceMaxZoomFactor", name = "Camera distance", text = "How far you can zoom out.", low = 1, high = 2.6, step = 0.1,
            format = function(value) return yards(value * 15) end},
        {key = "gameRange", cvar = "nameplateMaxDistance", name = "Nameplate range", low = 10, high = 60, step = 1, format = yards, owner = hyperframe},
        {quiet = true, key = "gameStack", cvar = "nameplateStackingTypes", bits = function() return {Enum.NamePlateStackType.Enemy, Enum.NamePlateStackType.Friendly} end, name = "Stack nameplates",
            text = "They never overlap, but float up above their owner.", owner = plates},
        {quiet = true, key = "gameMinions", cvar = "nameplateShowEnemyMinions", name = "Enemy minions", owner = plates},
        {quiet = true, key = "gameGuardians", cvar = "nameplateShowEnemyGuardians", name = "Enemy guardians", owner = plates},
        {key = "gamePets", cvar = "nameplateShowEnemyPets", sign = "pet", name = "Enemy pets", text = "Nameplates of enemy pets.", owner = plates},
        {quiet = true, key = "gameTotems", cvar = "nameplateShowEnemyTotems", name = "Enemy totems", owner = plates},
    }},
    {"Floating numbers", {
        {key = "gameDamage", cvar = "floatingCombatTextCombatDamage_v2", sign = "number", name = "Damage numbers", text = "The numbers that fly up when you do damage.", owner = hyperframe},
        {quiet = true, key = "gameDots", cvar = "floatingCombatTextCombatLogPeriodicSpells_v2", name = "Damage over time", owner = hyperframe},
        {quiet = true, key = "gameHealing", cvar = "floatingCombatTextCombatHealing_v2", name = "Healing", owner = hyperframe},
    }},
    {"Graphics", {
        {key = "gameSpells", cvar = "graphicsSpellDensity", name = "Spell effects", text = "Effects of other players.", low = 0, high = 2,
            options = {{0, "Essential"}, {1, "Reduced"}, {2, "All"}}, owner = hyperframe},
        {key = "gameRender", cvar = "RenderScale", name = "Render scale", text = "Lower: more FPS, less sharp.", low = 0.5, high = 1, step = 0.01,
            format = function(value) return ns.kit.percent(value) end, owner = hyperframe},
    }},
    {"Sound", {
        {key = "gameVolume", cvar = "Sound_MasterVolume", name = "Volume", low = 0, high = 1, step = 0.05, format = function(value) return ns.kit.percent(value) end},
        {key = "gameMusic", cvar = "Sound_EnableMusic", sign = "music", name = "Music"},
        {quiet = true, key = "gameAmbience", cvar = "Sound_EnableAmbience", name = "Ambience", text = "Wind, water, birds."},
        {quiet = true, key = "gameErrors", cvar = "Sound_EnableErrorSpeech", name = "Error voice", text = "\"I can't do that yet.\""},
    }},
}

local all, byCVar = {}, {}
for _, group in ipairs(GROUPS) do
    for _, entry in ipairs(group[2]) do
        all[#all + 1] = entry
        byCVar[entry.cvar:lower()] = entry
    end
end

local place, writing -- "Arena" (battlegrounds too) or "World", nil until the first loading screen is over

local function live(entry)
    if entry.bits then
        for _, bit in ipairs(entry.bits()) do
            if C_CVar.GetCVarBitfield(entry.cvar, bit) then
                return true
            end
        end
        return false
    end
    local value = C_CVar.GetCVar(entry.cvar)
    if entry.low then
        return tonumber(value) or entry.low
    end
    return value == "1"
end

local function wanted(entry, column)
    local value = ns.db[entry.key .. column]
    if value == nil then
        return live(entry)
    end
    return value
end

local function same(a, b)
    return a == b or type(a) == "number" and math.abs(a - b) < 0.001
end

local function owner(entry)
    return entry.owner and entry.owner()
end

-- Some of them can't be changed in combat, so all wait for its end.
local function write()
    if not place or InCombatLockdown() then
        return
    end
    writing = true
    for _, entry in ipairs(all) do
        local value = wanted(entry, place)
        if not owner(entry) and not same(value, live(entry)) then
            if entry.bits then
                for _, bit in ipairs(entry.bits()) do
                    ns.setCVar("game", entry.cvar, value, bit)
                end
            else
                ns.setCVar("game", entry.cvar, entry.low and tostring(value) or value and "1" or "0")
            end
        end
    end
    writing = false
end

-- Whatever else changes one, the game's own menu or a key for the volume, is taken over instead of undone.
local function adopt(cvar)
    local entry = type(cvar) == "string" and byCVar[cvar:lower()]
    if place and not writing and entry and not owner(entry) and not same(live(entry), wanted(entry, place)) then
        ns.db[entry.key .. place] = live(entry)
        ns.forgetCVar(entry.cvar)
        ns.refreshSettings()
    end
end

-- Healing numbers over your pets in every arena: off once, here and in Hyperframe, which writes its own value again and again.
local function noHealing()
    if ns.saved.healingOff then
        return
    end
    ns.saved.healingOff = true
    ns.db.gameHealingArena = false
    if hyperframe() and HF_SETTINGS then
        HF_SETTINGS.Arena_floatingCombatTextCombatHealing_v2 = false
        -- Inside an arena Hyperframe has already written it.
        if select(2, IsInInstance()) == "arena" then
            ns.setCVar("game", "floatingCombatTextCombatHealing_v2", "0")
        end
    end
end

-- Once Hyperframe is gone: a sharper picture, shadows and effects as low as it left them. It wrote nameplates and buff times
-- by zone too, so whatever the last zone was, those come back on.
local SHARPER = {graphicsTextureResolution = "2", graphicsSSAO = "1", textureFilteringMode = "5", nameplateShowAll = "1", buffDurations = "1", UnitNameInteractiveNPC = "1"}
local function sharpen()
    if ns.saved.sharper or hyperframe() or InCombatLockdown() or not (ns.saved.replaced or {}).Hyperframe then
        return
    end
    ns.saved.sharper = true
    for cvar, value in pairs(SHARPER) do
        ns.setCVar("game", cvar, value)
    end
    for _, column in ipairs(COLUMNS) do
        ns.db["gameRender" .. column] = 1
        ns.db["gameSpells" .. column] = 0
    end
end

-- How early the next key counts: a tenth of the global cooldown and the way to the server. Too long and a key pressed early
-- can't be taken back, too short and there is a gap between two spells.
local LEAST, SPARE, WORTH = 50, 5, 3
local haste -- the last one the game told, in arenas it is secret
local function fitQueue()
    if hyperframe() then
        return
    end
    if not ns.db.gameQueueFits then
        ns.restoreCVars("game", "SpellQueueWindow")
        return
    end
    haste = ns.readable(GetHaste()) or haste
    local power = UnitPowerType("player")
    local _, _, home, world = GetNetStats()
    local lag = math.max(home, world)
    if not haste or lag == 0 then
        return
    end
    local cooldown = ns.readable(power) == Enum.PowerType.Energy and 1 or math.max(1.5 / (1 + haste / 100), 0.75)
    local value = math.floor(math.max(cooldown * 100 + lag, LEAST) + SPARE + 0.5)
    if math.abs(value - (tonumber(C_CVar.GetCVar("SpellQueueWindow")) or 0)) >= WORTH then
        ns.setCVar("game", "SpellQueueWindow", tostring(value))
    end
end

local function start()
    noHealing()
    sharpen()
    for _, entry in ipairs(all) do
        if not owner(entry) then
            for _, column in ipairs(COLUMNS) do
                ns.db[entry.key .. column] = wanted(entry, column)
            end
        end
    end
    local waiting = false
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("CVAR_UPDATE")
    events:RegisterUnitEvent("UNIT_SPELL_HASTE", "player")
    events:SetScript("OnEvent", function(_, event, cvar)
        if event == "CVAR_UPDATE" then
            if not waiting then
                adopt(cvar)
            end
            return
        end
        if event == "UNIT_SPELL_HASTE" then
            fitQueue()
            return
        end
        if event == "PLAYER_ENTERING_WORLD" then
            local _, kind = IsInInstance()
            place = (kind == "arena" or kind == "pvp") and "Arena" or "World"
            C_Timer.After(10, fitQueue) -- the delay is only known a while after a loading screen
        end
        fitQueue()
        waiting = InCombatLockdown()
        write()
    end)
end

-- One place at a time, the one you are in first.
local function page(on)
    local kit = ns.kit
    local shown = place or "World"
    local width = (on.content:GetWidth() + 8) / #COLUMNS
    for i, column in ipairs(COLUMNS) do
        local pick = ns.button(on.content, TITLES[column], width - 8, 34, function()
            shown = column
            kit.refresh()
        end)
        pick:SetPoint("TOPLEFT", (i - 1) * width, -4)
        kit.control(function() ns.lit(pick, shown == column) end)
        for _, entry in ipairs(all) do
            if not entry.quiet then
                kit.owns(on, entry.key .. column, write)
                ns.ranges[entry.key .. column] = entry.low and {entry.low, entry.high}
            end
        end
    end
    on.y = 48
    local list = {}
    for _, entry in ipairs(all) do
        if entry.sign then
            local other = owner(entry)
            list[#list + 1] = {function() return entry.key .. shown end, entry.sign, entry.name, other and "Set by " .. other .. " while that is on." or entry.text, write, function() return wanted(entry, shown) end}
        end
    end
    kit.tiles(on, list)
    for _, entry in ipairs(all) do
        if not entry.quiet and entry.low then
            local other = owner(entry)
            local frame = kit.row(on, entry.name, other and "Set by " .. other .. " while that is on." or entry.text, 300)
            frame:SetAlpha(other and 0.35 or 1)
            local function get()
                return wanted(entry, shown)
            end
            local function set(value)
                ns.db[entry.key .. shown] = value
                write()
            end
            if entry.options then
                for i, option in ipairs(entry.options) do
                    local pick = ns.button(frame, option[2], 82, 26, function()
                        set(option[1])
                        kit.changed()
                    end)
                    pick:SetPoint("RIGHT", (i - #entry.options) * 88, 0)
                    kit.control(function() ns.lit(pick, same(get(), option[1])) end)
                end
            else
                kit.dial(frame, get, set, entry.low, entry.high, entry.step, entry.format, 0, 220, 58)
            end
        end
    end
    kit.heading(on, "In both")
    kit.owns(on, "gameQueueFits", fitQueue)
    kit.switch(kit.row(on, "Adjust spell queue to your ping", "Sets how early you can press the next spell, based on ping and haste."), function() return ns.saved.gameQueueFits end, function(value)
        ns.db.gameQueueFits = value
        fitQueue()
    end)
end

ns.module({key = "game", name = "Game settings", text = "One set for PvP, one for everywhere else. Slide UI switches them for you.", default = false, start = start, page = page})
