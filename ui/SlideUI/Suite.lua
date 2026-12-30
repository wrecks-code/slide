-- The modules of the suite. Each one registers here with a name, its page in the settings and, for the bigger ones, a
-- start function that only runs while the module is switched on, so a module that is off costs nothing.
local _, ns = ...
local modules, byKey, owners = {}, {}, {}
local started = {}
local given = {} -- [key] = true: another addon does this one on this character, see findGiven
local findGiven, takeBack
-- WoW Forever has no arenas, so what only serves those isn't there at all.
local absent = {}
if ns.forever then
    for _, key in ipairs({"calls", "match", "builds", "arena", "sorting", "enemies", "recording", "phone"}) do
        absent[key] = true
    end
end

-- key, name and text describe it, PAGES in Settings.lua says where it stands. switches: settings that read as off while the module is off.
-- page(on): fills its settings page. start(): builds it once after login, so switching such a module needs a reload.
-- stop(): puts back what start() changed for good in the game's settings, runs at login while it is off.
-- get(), set(on): the switch is kept elsewhere. wanted(): whether this character has any use for it. default = false: off until switched on.
function ns.module(module)
    modules[#modules + 1] = module
    byKey[module.key] = module
    for _, key in ipairs(module.switches or {}) do
        owners[key] = module.key
    end
end

function ns.modules()
    local list = {}
    for _, module in ipairs(modules) do
        if not absent[module.key] and (not module.wanted or module.wanted()) then
            list[#list + 1] = module
        end
    end
    return list
end

function ns.isOn(key)
    if absent[key] or given[key] then
        return false
    end
    if byKey[key].get then
        return byKey[key].get()
    end
    local on = ns.saved.modules[key]
    if on == nil then
        return byKey[key].default ~= false
    end
    return on
end

-- Settings of the game a module changes for good. What was there before is noted once and comes back at the first login with
-- the module off, unless somebody else has changed it since. Kept beside the profiles, as the game's settings don't follow those.
local function readCVar(cvar, bit)
    if bit then
        return C_CVar.GetCVarBitfield(cvar, bit)
    end
    return C_CVar.GetCVar(cvar)
end

local function writeCVar(cvar, bit, value)
    if bit then
        C_CVar.SetCVarBitfield(cvar, bit, value)
    else
        C_CVar.SetCVar(cvar, value)
    end
end

local function sameCVar(a, b)
    local x, y = tonumber(a), tonumber(b)
    return a == b or x ~= nil and y ~= nil and math.abs(x - y) < 0.001
end

local function notes(cvar)
    local _, _, _, perCharacter = C_CVar.GetCVarInfo(cvar)
    local before = SlideUIProfiles.before or {}
    SlideUIProfiles.before = before
    local who = perCharacter and UnitGUID("player") or "all"
    before[who] = before[who] or {}
    return before[who]
end

function ns.setCVar(key, cvar, value, bit)
    local list, name = notes(cvar), bit and cvar .. "#" .. bit or cvar
    local note = list[name]
    if not note then
        note = {key = key, cvar = cvar, bit = bit, was = readCVar(cvar, bit)}
        list[name] = note
    end
    note.ours = value
    writeCVar(cvar, bit, value)
end

-- You changed it yourself: that is what counts from now on.
function ns.forgetCVar(cvar)
    local list = notes(cvar)
    for name, note in pairs(list) do
        if note.cvar == cvar then
            list[name] = nil
        end
    end
end

-- cvar: only that one. Without a key those of every module.
function ns.restoreCVars(key, cvar)
    if InCombatLockdown() then
        return
    end
    for _, who in ipairs({"all", UnitGUID("player")}) do
        local list = (SlideUIProfiles.before or {})[who] or {}
        for name, note in pairs(list) do
            if (not key or note.key == key) and (not cvar or note.cvar == cvar) then
                if note.was ~= nil and sameCVar(readCVar(note.cvar, note.bit), note.ours) then
                    writeCVar(note.cvar, note.bit, note.was)
                end
                list[name] = nil
            end
        end
    end
end

-- Whether this character has the module and it is on.
function ns.inUse(key)
    local module = byKey[key]
    return module ~= nil and (not module.wanted or module.wanted()) and ns.isOn(key)
end

-- There in any case, whether it has something to do or not: no switch, and never shown as off.
function ns.stands(key)
    local stands = byKey[key] and byKey[key].stands
    return stands ~= nil and not given[key] and stands()
end

function ns.setOn(key, on)
    if byKey[key].set then
        byKey[key].set(on)
        return
    end
    ns.saved.modules[key] = on
    if on then
        takeBack(key)
    end
end

-- Until 1.8 these had a switch of their own inside their page.
local function adopt(saved)
    saved.modules = {}
    for _, key in ipairs({"queue", "pet", "procs"}) do
        if saved[key] == false then
            saved.modules[key], saved[key] = false, true
        end
    end
end

-- ns.saved is what you chose, ns.db the same with everything off that belongs to a module that is off.
function ns.openSettings(saved)
    if not saved.modules then
        adopt(saved)
    end
    -- Pages that were split keep the switch of the one they come from.
    if not saved.split then
        saved.split = true
        for new, old in pairs({match = "middle", combat = "middle", auras = "everyday", macros = "bars"}) do
            if saved.modules[new] == nil then
                saved.modules[new] = saved.modules[old]
            end
        end
    end
    if not saved.parted then
        saved.parted = true
        for new, old in pairs({control = "middle", guard = "middle", running = "middle", foes = "score"}) do
            if saved.modules[new] == nil then
                saved.modules[new] = saved.modules[old]
            end
        end
    end
    -- Until 0.8.1 the spell queue was set under Game settings.
    if not saved.queueApart then
        saved.queueApart = true
        if saved.modules.spellqueue == nil then
            saved.modules.spellqueue = saved.gameQueueFits ~= false and saved.modules.game
        end
        saved.gameQueueFits = nil
    end
    ns.saved = saved
    findGiven()
    ns.db = setmetatable({}, {
        __index = function(_, key)
            local owner = owners[key]
            if owner and not ns.isOn(owner) then
                return false
            end
            return saved[key]
        end,
        __newindex = saved,
    })
    return ns.db
end

local function switchAddon(name, on)
    C_AddOns[on and "EnableAddOn" or "DisableAddOn"](name, UnitGUID("player"))
end

-- The game lets no addon reload, not even from a click. Its own /reload does, from a button of the game's secure kind: before()
-- does our part, then the game goes on with the same click.
local function reloader(name, parent, before)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", "/reload")
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("PreClick", before)
    return button
end

-- For a window that has to open in fights too, which nothing secure may be part of: the secure button lies over the visible one
-- only while the mouse is there.
function ns.reloads(button)
    local over = reloader(nil, UIParent, function() end)
    over:SetFrameStrata("TOOLTIP")
    over:Hide()
    local function away()
        if not InCombatLockdown() then
            over:Hide()
        end
    end
    over:SetScript("OnEnter", function() ns.tint(button.edge, ns.COLORS.text) end)
    over:SetScript("OnLeave", function()
        ns.tint(button.edge, ns.COLORS.edge)
        away()
    end)
    over:RegisterEvent("PLAYER_REGEN_DISABLED")
    over:SetScript("OnEvent", away)
    button:HookScript("OnHide", away)
    button:HookScript("OnEnter", function()
        local left, bottom, width, height = ns.rectOf(button)
        if left and not InCombatLockdown() then
            over:ClearAllPoints()
            over:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
            over:SetSize(width, height)
            over:Show()
        end
    end)
    button:SetScript("OnClick", function() ns.tell("In combat", "Reload after the fight.") end)
end

-- Where no click of ours can carry it, after a slash command for example.
function ns.reload()
    ns.ask({title = "Ready", line = "One reload and it counts.", action = {"Reload", reload = true}, other = {"Later"}})
end

-- Addons that do the same as modules here, with those modules. Both at once is a mess.
local CLASHES = {
    BetterBags = {"bags"}, Bagnon = {"bags"}, Baganator = {"bags"}, AdiBags = {"bags"}, ArkInventory = {"bags"},
    HealthBarColor = {"units", "party"}, MiniOvershields = {"units", "party"}, FrameColor = {"units"}, FrameColorOptions = {"units"},
    BetterBlizzFrames = {"units"}, ShadowedUnitFrames = {"units"}, SkillCapped = {"everyday", "units"}, sArena_Reloaded = {"enemies"},
    BattleGroundEnemiesFixed = {"foes"}, BattlegroundWinConditions = {"score"}, Capping = {"score"}, Capping_Options = {"score"},
    BetterBlizzPlates = {"plates"}, Plater = {"plates"}, Kui_Nameplates = {"plates"}, TidyPlates_ThreatPlates = {"plates"},
    Bartender4 = {"actionbars"}, Dominos = {"actionbars"}, ElvUI = {"units", "actionbars"},
    BasicMinimap = {"minimap"}, BasicMinimap_Options = {"minimap"}, SexyMap = {"minimap"}, Chattynator = {"chat"}, Leatrix_Maps = {"map"},
    Details = {"meter"}, DejaCharacterStats = {"gear"}, TeleportMenu = {"teleports"}, idTip = {"tooltip"}, Auctionator = {"auction"},
    FrameSort = {"sorting"}, MacroToolkit = {"macros"}, MacroToolkitIcons = {"macros"}, MiniAuras = {"calls", "plates"}, SweepyBoop = {"plates"},
    Leatrix_Plus = {"everyday"}, ["!WilduTools"] = {"everyday"}, AdvancedInterfaceOptions = {"game"}, Hyperframe = {"game"}, DialogKey = {"everyday"}, DialogKey_Numy = {"everyday"},
    BugSack = {"errors"}, ["!BugGrabber"] = {"errors"}, SharedMediaAdditionalFonts = {}, InFlight = {"flights"},
    WarpDeplete = {"dungeon"}, MythicPlusTimer = {"dungeon"}, AngryKeystones = {"dungeon"},
}
if ns.forever then
    CLASHES.DoesItDie, CLASHES.PintsDisenchant = {"dots"}, {"professions"}
    CLASHES.AutoSpellRanks, CLASHES.FeedPetForever = {"learning"}, {"needs"}
    CLASHES.WhatsTraining, CLASHES.WhatsTraining_RecipeSources = {"learning"}, {"learning"}
    CLASHES.TipTac, CLASHES.Quartz, CLASHES.MiniAuras = {"tooltip"}, {"castbar"}, {"plates"}
    CLASHES.Leatrix_Plus = nil -- does more there than ours, so it may stay
end
for name, keys in pairs(CLASHES) do
    for _, key in ipairs(keys) do
        CLASHES[name] = not absent[key] and CLASHES[name] or nil
    end
end
-- What goes off when such an addon is kept, where that is not simply the modules above. ElvUI is everything it draws by itself,
-- SkillCapped only sets up other addons, MiniAuras tells nobody what to press. {}: both can run, ours leaves out what is double.
local GIVES = {
    ElvUI = {"actionbars", "units", "plates", "bags", "party", "raid", "enemies", "chat", "minimap", "castbar", "tooltip", "blocks", "experience"},
    Bartender4 = {"actionbars", "blocks"}, Dominos = {"actionbars", "blocks"}, SkillCapped = {"everyday"}, MiniAuras = {"plates"},
    idTip = {}, DialogKey = {}, DialogKey_Numy = {}, AdvancedInterfaceOptions = {},
}
-- Any other addon is known by what it shows (Found.lua). What was found once is remembered here, with the parts it replaces.
local FOUND = {} -- [name] = true
-- With these our module does nothing by itself.
local YIELDS = {Leatrix_Maps = true, Chattynator = true, BasicMinimap = true, BasicMinimap_Options = true}
-- One addon in two folders.
local HALVES = {["!BugGrabber"] = "BugSack"}
-- Of no use once none of these is on: they are the ones that take their fonts from it.
local FONT_USERS = {"BasicMinimap", "BattlegroundWinConditions", "BetterBlizzFrames", "BetterBlizzPlates", "Chattynator", "Details", "MacroToolkit",
    "sArena_Reloaded", "SkillCapped", "StutterAlert"}
-- One window for everything that is asked, built once:
-- title, line (or none), facts = {{sign, what, what about it}, ...}, list = {{name, icon, all = {...}, keep = your choice, same = what of ours it replaces}, ...}, listName, option = {label, on}, other = {label, call}
-- action = {label, call(option on), reload = true}, alone = everything else is hidden meanwhile
-- choices = {{title, list = {{label, words, picture}, ...}, at = what is chosen, fresh = nothing of it is set yet, call(which one)}, ...}: instead
-- of the facts, a row of pictures for each. Called with the action if something else was clicked, or if it is fresh.
-- flat = true: low rows with an icon and a name. key = what of the small screen it changes.
-- steps = true: first a small screen that shows how it all will be and two buttons, "Customize" leads through the choices one by one. back = true: comes back after a fight, as those that are alone do.
local WIDE, SIDE, COLUMNS, ROW, HIGH_ROW, MOST, LONGEST, CHOICE, FLAT, NAMED = 640, 44, 3, 26, 40, 10, 300, 126, 72, 6
local AIR = 24 -- around it, on every screen
local function nameOfPlayer()
    local name = ns.fullName("player") or UnitName("player")
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[ns.class]
    return color and color:WrapTextInColorCode(name) or name
end

local function listed(words)
    return #words < 2 and words[1] or table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

local TILE = 56
-- A big sign with a word or two below it. No square around it: it stands in a window already, and there is nothing to click.
local function newTile(parent)
    local tile = CreateFrame("Frame", nil, parent)
    tile:SetSize(TILE, TILE + 48)
    tile.sign = ns.sign(tile, "look", 46, "lightblue")
    tile.sign:SetPoint("CENTER", tile, "TOP", 0, -TILE / 2)
    tile.label = ns.text(tile, 15)
    tile.label:SetPoint("TOP", 0, -TILE - 6)
    tile.more = ns.text(tile, 13, "soft")
    tile.more:SetPoint("TOP", 0, -TILE - 27)
    return tile
end

-- 0 to 1, fast at first and then gently.
local function way(now, from, long)
    local part = math.min(math.max((now - from) / long, 0), 1)
    return 1 - (1 - part) ^ 3
end

-- Small pictures that move while the mouse is on them and show what a choice does. ns.scenes.x(value)(parent) draws one, its
-- play(seconds) moves it, play(nil) puts it back into the state that says the most by itself.
local SCENE_WIDE, SCENE_HIGH = 116, 58
local function newScene(parent)
    local scene = ns.box(CreateFrame("Frame", nil, parent), "panel")
    scene:SetSize(SCENE_WIDE, SCENE_HIGH)
    scene:SetPoint("CENTER")
    return scene
end

local KEY, KEYS = 6, 7.5
local CLASSIC_LONG = 6 -- buttons of the bar on the right in the picture
-- Buttons beside and below each other, their lower edge y above that of the scene.
local function newKeys(scene, columns, rows, x, y)
    local keys = CreateFrame("Frame", nil, scene)
    keys:SetSize(columns * KEYS - KEYS + KEY, rows * KEYS - KEYS + KEY)
    keys.x, keys.y = x, y
    keys:SetPoint("BOTTOM", x, y)
    for i = 1, columns * rows do
        local key = ns.block(keys, "calm")
        key:SetSize(KEY, KEY)
        key:SetPoint("TOPLEFT", (i - 1) % columns * KEYS, -math.floor((i - 1) / columns) * KEYS)
        key.lit = ns.block(keys, "text", "OVERLAY")
        key.lit:SetAllPoints(key)
        key.lit:SetAlpha(0)
        keys[i] = key
    end
    return keys
end

local function ownScene(parent)
    local scene = newScene(parent)
    ns.sign(scene, "edit", 26, "soft"):SetPoint("CENTER")
    function scene.play() end
    return scene
end

ns.scenes = {}
-- A bar you hide until the mouse is on it is faint in the pictures of your order, or it looks as if it was missing.
local function isHidden(shape, bar, now, much)
    if shape == (now or ns.barShape()) then
        return ns.saved["fade" .. bar] == 0
    end
    return ns.startsHidden(shape, bar, much)
end
-- The bars come in one after the other, then a few of their buttons are pressed.
local PRESSED = {2, 7, 4, 9, 3, 11}
function ns.scenes.bars(shape)
    return function(parent)
        local scene, groups = newScene(parent), {}
        if shape == "mouse" then
            groups = {newKeys(scene, 4, 2, -36, 7 + 2 * KEYS), newKeys(scene, 4, 2, -36, 7), newKeys(scene, 3, 4, -8, 7), newKeys(scene, 3, 4, 16, 7), newKeys(scene, 3, 4, 40, 7)}
            groups[4].bar, groups[5].bar = "MultiBarRight", "MultiBarLeft"
        elseif shape == "modern" or shape == "classic" or shape == "sides" then
            local both = shape ~= "modern"
            for i = 1, shape == "classic" and 3 or 2 do
                groups[i] = newKeys(scene, 11, 1, -8, 7 + (i - 1) * KEYS)
            end
            if shape == "classic" then
                groups[4], groups[5] = newKeys(scene, 1, CLASSIC_LONG, 49.75, 7), newKeys(scene, 1, CLASSIC_LONG, 42.25, 7)
                groups[4].bar, groups[5].bar = "MultiBarRight", "MultiBarLeft"
            else
                groups[3] = newKeys(scene, both and 2 or 1, CLASSIC_LONG, both and 46 or 50, 7)
            end
        else
            for i = 1, shape == "two" and 2 or 3 do
                groups[i] = newKeys(scene, 12, 1, 0, 7 + (i - 1) * KEYS)
            end
        end
        local pointer = (shape == "modern" or shape == "sides") and ns.sign(scene, "sorting", 15, "text")
        local now, much
        function scene.play(time)
            time = time and time % 3.4
            now, much = time and now or ns.barShape() or "", time and much or ns.viewNow() -- not with every picture, the game copies all layouts for it
            for i, keys in ipairs(groups) do
                local part = time and way(time, 0.1 + (i - 1) * 0.2, 0.45) or 1
                keys:SetAlpha(part * (keys.bar and isHidden(shape, keys.bar, now, much) and ns.FAINT or 1))
                if pointer and i == 3 then -- waits for the mouse
                    local near = time and way(time, 1.3, 0.4) or 0
                    keys:SetAlpha(part * (0.25 + 0.75 * near))
                    pointer:SetPoint("CENTER", scene, "BOTTOM", 50 - 26 * (1 - near), 34)
                    pointer:SetAlpha(near)
                end
                keys:SetPoint("BOTTOM", keys.x, keys.y - 6 * (1 - part))
                for k, key in ipairs(keys) do
                    local shine = 0
                    for n, pressed in ipairs(time and PRESSED or {}) do
                        local since = time - 1.1 - n * 0.3
                        if since >= 0 and since < 0.4 and (n - 1) % #groups + 1 == i and (pressed - 1) % #keys + 1 == k then
                            shine = 1 - since / 0.4
                        end
                    end
                    key.lit:SetAlpha(shine)
                end
            end
        end
        scene.play(nil)
        return scene
    end
end

-- A small screen where nothing happens: frames, chat, bars and the map with its small signs. The mouse goes to the map and to the chat.
function ns.scenes.much(view)
    return function(parent)
        local scene, big, small = newScene(parent), {}, {}
        local function group(list, x, y)
            local frame = CreateFrame("Frame", nil, scene)
            frame:SetSize(1, 1)
            frame:SetPoint("CENTER", x, y)
            list[#list + 1] = frame
            return frame
        end
        local function line(frame, x, y, wide, high, color)
            local bar = ns.block(frame, color)
            bar:SetSize(wide, high)
            bar:SetPoint("TOPLEFT", x, y)
        end
        local map, chat, team = group(big, 46, 15), group(big, -54, -12), group(big, -22, 4)
        line(map, -7, 7, 14, 14, "soft")
        for i = 0, 2 do
            line(chat, 0, -i * 5, ({26, 20, 24})[i + 1], 2, "text")
        end
        line(team, 0, 0, 26, 5, "us")
        local names, tabs = group(small, 46, 15), group(small, -54, -12)
        line(names, -10, 11, 20, 2, "text") -- the zone above, the coordinates below
        line(names, -3, -9, 10, 2, "text")
        for i = 0, 2 do
            line(tabs, i * 9, 5, 7, 2, "gold")
        end
        big[4] = newKeys(scene, 7, 2, 18, 5)
        local pointer = ns.sign(scene, "sorting", 15, "text")
        function scene.play(time)
            time = time and time % 4
            local near = {time and way(time, 0.6, 0.4) - way(time, 1.9, 0.3) or 0, time and way(time, 2.1, 0.4) - way(time, 3.5, 0.3) or 0, 0, 0}
            for i, frame in ipairs(big) do
                frame:SetAlpha(view == "few" and 0.25 + 0.75 * near[i] or 1)
            end
            for i, frame in ipairs(small) do
                frame:SetAlpha(view == "all" and 1 or near[i])
            end
            local over = time and time < 2 and way(time, 0.4, 0.5) or 1
            local to = time and time >= 2 and way(time, 1.9, 0.5) or 0
            pointer:SetPoint("CENTER", 14 + 34 * over - 88 * to, 2 + 10 * over - 26 * to)
            pointer:SetAlpha(time and view ~= "all" and way(time, 0.3, 0.3) - way(time, 3.6, 0.3) or 0)
        end
        scene.play(nil)
        return scene
    end
end

-- How an alert comes and goes: slower than the real ones, so there is something to see.
function ns.scenes.comes(motion)
    return function(parent)
        local scene = newScene(parent)
        local icon = CreateFrame("Frame", nil, scene)
        icon:SetPoint("CENTER")
        local art = ns.picture(icon, "procs", 26)
        art:SetPoint("CENTER")
        local edge = ns.outline(icon, "gold", 2)
        edge:Show()
        function scene.play(time)
            time = time and time % 2.2
            local there = 1
            if time and motion == "off" then
                there = time > 0.4 and time < 1.5 and 1 or 0
            elseif time then
                there = way(time, 0.4, 0.3) - way(time, 1.5, 0.35)
            end
            local size = 26
            if motion == "pop" and time and time < 1.5 then
                there = time > 0.4 and 1 or 0
                local since = (time - 0.4) / 2
                for _, step in ipairs(ns.POP) do
                    if since >= 0 and since < step[3] then
                        size = 26 * (step[1] + (step[2] - step[1]) * since / step[3])
                    end
                    since = since - step[3]
                end
            end
            icon:SetAlpha(there)
            icon:SetSize(size, size)
            art:SetSize(size, size)
        end
        scene.play(nil)
        return scene
    end
end

-- Frames, and between them what tells you to press something, one after the other as they come in a fight: a proc, a defensive, crowd
-- control for their healer. With more of them also a dispel, your trinket, and a target that can die.
local CALLS = {none = {}, main = {"procs", "guard", "crowd"}, more = {"procs", "guard", "crowd", "denied", "friend", "running"}, procs = {"procs"}}
local CALLED = {procs = "Proc", guard = "Defensive", crowd = "Stun", denied = "Kick", friend = "Dispel", running = "Trinket"}
function ns.scenes.help(much)
    return function(parent)
        local scene, icons, bars = newScene(parent), {}, {}
        for i = 1, 3 do
            for side = -1, 1, 2 do
                local bar = ns.block(scene, side < 0 and "us" or "them")
                bar:SetSize(18, 5)
                bar:SetPoint(side < 0 and "LEFT" or "RIGHT", -side * 7, 20 - i * 8)
                bars[#bars + 1] = bar
            end
        end
        local cast = ns.block(scene, "calm")
        cast:SetShown(#CALLS[much] < 4)
        cast:SetSize(52, 5)
        cast:SetPoint("BOTTOM", 0, 8)
        local done = ns.block(scene, "text", "OVERLAY")
        done:SetPoint("LEFT", cast)
        done:SetShown(cast:IsShown())
        for i, key in ipairs(CALLS[much]) do
            local icon = CreateFrame("Frame", nil, scene)
            icon:SetSize(16, 16)
            local row = math.min(#CALLS[much], 3)
            icon:SetPoint("CENTER", ((i - 1) % 3 - (row - 1) / 2) * 21, #CALLS[much] > 3 and (i > 3 and -11 or 11) or 6)
            ns.picture(icon, key, 16):SetPoint("CENTER")
            icon.edge = ns.outline(icon, "gold", 2)
            icons[i] = icon
        end
        function scene.play(time)
            time = time and time % 3.6
            done:SetSize(math.max(52 * (time and time % 1.8 / 1.8 or 0.6), 0.1), 5)
            bars[1]:SetWidth(18 - 9 * (time and way(time, 0.3, 0.8) - way(time, 2.6, 0.6) or 0))
            local now = time and math.floor(time / (#icons > 3 and 0.6 or 1.2)) % #icons + 1 or 0
            for i, icon in ipairs(icons) do
                icon.edge:SetShown(i == now)
                icon:SetAlpha(time and i ~= now and 0.3 or time and #icons == 1 and way(time, 0.6, 0.3) - way(time, 3.2, 0.3) or 1)
            end
        end
        scene.play(nil)
        return scene
    end
end

-- A small screen that shows all the choices together. draw(now): now = {bars, help, you, mate, healer}, the last three = the places of you and both healers, what changed comes in anew.
local MINI_WIDE, MINI_HIGH, MAP = 444, 250, 42
local function newMini(parent)
    local mini = ns.box(CreateFrame("Frame", nil, parent), "panel")
    mini:SetSize(MINI_WIDE, MINI_HIGH)
    local parts, order, time, shown = {}, {}, 0, {}
    -- What changes with the same choice is one part and comes in together.
    local function part(name)
        local frame = CreateFrame("Frame", nil, mini)
        frame:SetSize(MINI_WIDE, MINI_HIGH)
        frame.from = #order * 0.12
        parts[name], order[#order + 1] = frame, frame
        return frame
    end
    -- layer: what lies below something else says so, on one layer the game draws in an order of its own.
    local function bar(frame, x, y, wide, high, color, layer)
        local block = ns.block(frame, color, layer)
        block:SetSize(wide, high)
        block:SetPoint("TOPLEFT", x, -y)
        return block
    end
    -- Like the real ones: the class, the name and the health. Whoever has a place of their own is told by the word in it.
    local function newTeam(name, x, people)
        local frame, rows, high = part(name), {}, 18
        for i = 1, #people do
            local y = 58 + (i - 1) * 25
            local row = {back = bar(frame, x, y, 98, high, "dark", "BACKGROUND"), art = frame:CreateTexture(nil, "ARTWORK")}
            row.art:SetSize(high, high)
            row.art:SetPoint("TOPLEFT", x, -y)
            row.fill = frame:CreateTexture(nil, "ARTWORK")
            row.fill:SetPoint("TOPLEFT", x + high + 1, -y)
            row.name = ns.text(frame, 10, "text", "OUTLINE")
            row.name:SetPoint("LEFT", row.fill, 5, 0)
            rows[i] = row
        end
        function frame.mark(places)
            local others = {}
            local people = places.healer and people or people.heals or people
            for i, one in ipairs(people) do
                if not places[one.is] then
                    others[#others + 1] = i
                end
            end
            for i, row in ipairs(rows) do
                local one
                for _, each in ipairs(people) do
                    one = places[each.is] == i and each or one
                end
                one = one or people[table.remove(others, 1)]
                row.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                if one.spec then
                    ns.sampleIcon(row.art, one.class, one.spec)
                else
                    row.art:SetAtlas("classicon-" .. one.class:lower())
                end
                row.fill:SetSize(79 * one.health, high)
                row.fill:SetColorTexture(ns.classShade(one.class))
                row.name:SetText(one.name)
            end
        end
        return frame, rows
    end
    if ns.forever then
        newTeam("team", 28, {{is = "you", class = ns.class, name = "You", health = 1}, {class = "PRIEST", name = "Selwyn", health = 0.9},
            {class = "HUNTER", name = "Tessa", health = 0.6}, {class = "MAGE", name = "Morrak", health = 1}}).mark({you = 1})
    else
        local spec = C_SpecializationInfo.GetSpecialization()
        local you = {is = "you", class = ns.class, spec = spec and (C_SpecializationInfo.GetSpecializationInfo(spec)), name = "You", health = 1}
        local mate = {class = "WARRIOR", spec = 71, name = "Dredge", health = 0.6}
        newTeam("team", 28, {you, {is = "healer", class = "SHAMAN", spec = 264, name = "Healer", health = 0.85}, mate,
            heals = {you, mate, {class = "HUNTER", spec = 253, name = "Tessa", health = 0.85}}})
        local foes, rows = newTeam("foes", MINI_WIDE - 160, {{is = "healer", class = "PRIEST", spec = 257, name = "Healer", health = 0.9},
            {class = "PALADIN", spec = 70, name = "Grodan", health = 0.55}, {class = "DRUID", spec = 102, name = "Thessa", health = 1}})
        for i, row in ipairs(rows) do
            local number = ns.text(foes, 12)
            number:SetPoint("LEFT", row.back, "RIGHT", 6, 0)
            number:SetText(i)
        end
    end
    -- Everything stands where it stands on the screen. What shows without the mouse only for whoever wants to see everything lies in
    -- small[name of its part].
    local small = {}
    local function details(name)
        small[name] = CreateFrame("Frame", nil, parts[name])
        small[name]:SetAllPoints()
        return small[name]
    end
    local function words(frame, text, x, y, side, color)
        local line = ns.text(frame, 10, color)
        line:SetPoint(side or "TOPLEFT", mini, side or "TOPLEFT", x, -y)
        line:SetText(text)
        return line
    end
    words(part("clock"), "20:15   135 fps", 8, 7)
    local map = ns.box(CreateFrame("Frame", nil, part("map")), "raised")
    map:SetSize(MAP, MAP)
    map:SetPoint("TOPRIGHT", mini, -8, -19)
    ns.picture(map, "minimap", 18):SetPoint("CENTER")
    local zone = ns.text(details("map"), 10)
    zone:SetPoint("BOTTOM", map, "TOP", 0, 2)
    zone:SetText(ns.forever and "Goldshire" or "Dornogal")
    words(small.map, "42, 57", -8, 21 + MAP, "TOPRIGHT")
    for corner, sign in pairs({TOPLEFT = "calendar", BOTTOMLEFT = "dots"}) do
        ns.picture(small.map, sign, 11):SetPoint(corner, map, corner == "TOPLEFT" and 2 or 3, corner == "TOPLEFT" and -2 or 1)
    end
    local quests = part("quests")
    local list = CreateFrame("Frame", nil, quests)
    list:SetSize(1, 1)
    for i, text in ipairs({"Quests", "A new threat", "4/8 Boars slain"}) do
        local line = ns.text(list, 10, i == 1 and "gold" or i == 3 and "soft" or "text")
        line:SetPoint("TOPRIGHT", 0, -(i - 1) * 13)
        line:SetText(text)
    end
    local you = part("you")
    local class = you:CreateTexture(nil, "ARTWORK")
    class:SetSize(16, 16)
    class:SetPoint("TOPLEFT", 92, -148)
    class:SetAtlas("classicon-" .. ns.class:lower())
    class:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bar(you, 109, 148, 64, 16, "dark", "BACKGROUND")
    local mine = bar(you, 109, 148, 64, 16, "us")
    mine:SetColorTexture(ns.classShade(ns.class))
    local name = ns.text(you, 10, "text", "OUTLINE")
    name:SetPoint("LEFT", mine, 5, 0)
    name:SetText("You")
    local bags = part("bags")
    ns.picture(bags, "bags", 13):SetPoint("BOTTOMRIGHT", mini, -7, 3)
    words(bags, "38", -24, 236, "TOPRIGHT")
    local meter = part("meter")
    words(meter, "Damage", MINI_WIDE - 92, 187)
    for i, one in ipairs({{"HUNTER", "Tessa", 84}, {"MAGE", "Morrak", 62}, {"PRIEST", "Selwyn", 30}}) do
        local y = 188 + i * 12
        bar(meter, MINI_WIDE - 92, y, 84, 11, "dark", "BACKGROUND")
        bar(meter, MINI_WIDE - 92, y, one[3], 11, "us"):SetColorTexture(ns.classShade(one[1]))
        local who = ns.text(meter, 9, "text", "OUTLINE")
        who:SetPoint("LEFT", mini, "TOPLEFT", MINI_WIDE - 89, -y - 5.5)
        who:SetText(one[2])
    end
    part("chat")
    words(details("chat"), "General   Guild   Log", 14, 178)
    local said = {}
    for i, text in ipairs({"Selwyn: Dungeon?", "Morrak: One minute.", "Tessa: On my way."}) do
        said[i] = words(parts.chat, text, 14, 178 + i * 14)
    end
    local help, icons = part("help"), {}
    for much, keys in pairs(CALLS) do
        icons[much] = CreateFrame("Frame", nil, help)
        icons[much]:SetAllPoints()
        for i, key in ipairs(keys) do
            local icon, row = CreateFrame("Frame", nil, icons[much]), math.min(#keys, 3)
            icon:SetSize(22, 22)
            icon:SetPoint("CENTER", icons[much], "TOP", ((i - 1) % 3 - (row - 1) / 2) * 44, -(#keys > 3 and 66 or 88) - math.floor((i - 1) / 3) * 44)
            ns.picture(icon, key, 20):SetPoint("CENTER")
            local word = ns.text(icon, 9)
            word:SetPoint("TOP", icon, "BOTTOM", 0, -4)
            word:SetText(CALLED[key])
            ns.outline(icon, "gold", 1)
        end
    end
    -- With what really lies on your bars: slots = where the numbers of each row begin.
    local bars, shapes = part("bars"), {}
    local function key(holder, x, y, size, texture)
        bar(holder, x, y, size, size, "calm", "BACKGROUND"):SetAlpha(0.45)
        if texture then
            local art = holder:CreateTexture(nil, "OVERLAY")
            art:SetPoint("TOPLEFT", x, -y)
            art:SetSize(size, size)
            art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            art:SetTexture(texture)
        end
    end
    local function onSlot(slot)
        return C_ActionBar.HasAction(slot) and ns.readable(C_ActionBar.GetActionTexture(slot)) or nil
    end
    local sides = {} -- {shape, frame, the bar on it}
    local function keys(shape, columns, rows, x, y, slots, side)
        local holder = shapes[shape] or CreateFrame("Frame", nil, bars)
        shapes[shape] = holder
        holder:SetAllPoints()
        if columns == 1 then -- at the edge
            holder.edge = holder.edge or CreateFrame("Frame", nil, holder)
            holder.edge:SetAllPoints()
            holder = holder.edge
        end
        if side then
            holder = CreateFrame("Frame", nil, holder)
            holder:SetAllPoints()
            sides[#sides + 1] = {shape, holder, side}
        end
        for i = 0, columns * rows - 1 do
            key(holder, x + i % columns * 13, y + math.floor(i / columns) * 13, 12, onSlot(slots[math.floor(i / 12) + 1] + i % 12))
        end
    end
    local middle = MINI_WIDE / 2
    local cast = part("cast")
    key(cast, middle - 58, 168, 12, onSlot(1) or onSlot(2))
    bar(cast, middle - 45, 168, 103, 12, "dark", "BACKGROUND")
    local fill = bar(cast, middle - 45, 168, 60, 12, "cast")
    keys("modern", 12, 2, middle - 77.5, 216, {61, 1})
    keys("modern", 1, 8, MINI_WIDE - 20, 80, {25})
    keys("classic", 12, 3, middle - 77.5, 203, {49, 61, 1})
    keys("sides", 12, 2, middle - 77.5, 216, {61, 1})
    for _, shape in ipairs({"classic", "sides"}) do
        keys(shape, 1, 8, MINI_WIDE - 20, 80, {25}, "MultiBarRight")
        keys(shape, 1, 8, MINI_WIDE - 33, 80, {37}, "MultiBarLeft")
    end
    keys("three", 12, 3, middle - 77.5, 203, {49, 61, 1})
    keys("two", 12, 2, middle - 77.5, 216, {61, 1})
    keys("mouse", 4, 4, middle - 70.5, 190, {1, 61})
    keys("mouse", 3, 4, middle - 14.5, 190, {49})
    keys("mouse", 3, 4, middle + 28.5, 190, {25}, "MultiBarRight")
    keys("mouse", 3, 4, middle + 71.5, 190, {37}, "MultiBarLeft")
    -- Your own: as they stand on your screen right now.
    shapes.own = CreateFrame("Frame", nil, bars)
    shapes.own:SetAllPoints()
    local many = 0
    if ns.barShape() == "own" then
        local share = MINI_HIGH / UIParent:GetHeight()
        for number, prefix in ipairs(ns.BAR_BUTTONS) do
            local holder = _G[ns.BAR_NAMES[number]]
            for i = 1, holder and holder:IsShown() and 12 or 0 do
                local button = _G[prefix .. i]
                local left, bottom, wide = nil, nil, nil
                if button and button:IsShown() and button:GetParent():IsShown() then
                    left, bottom, wide = ns.rectOf(button)
                end
                if left then
                    local x, size = middle + (left - UIParent:GetWidth() / 2) * share, wide * share
                    local y = MINI_HIGH - bottom * share - size
                    if x > 0 and y > 0 and x + size < MINI_WIDE and y + size < MINI_HIGH then
                        key(shapes.own, x, y, size - 1, onSlot(button.action or 0))
                        many = many + 1
                    end
                end
            end
        end
    end
    if many == 0 then
        local words = ns.text(shapes.own, 12, "soft")
        words:SetPoint("BOTTOM", 0, 22)
        words:SetText("Your own bars")
    end

    -- Under the mouse everything comes back: it goes from one to the next and shows it.
    local top = CreateFrame("Frame", nil, mini)
    top:SetAllPoints()
    top:SetFrameLevel(mini:GetFrameLevel() + 40)
    local pointer = top:CreateTexture(nil, "OVERLAY")
    pointer:SetTexture("Interface\\CURSOR\\Point")
    pointer:SetSize(20, 20)
    local SPOTS = {map = {MINI_WIDE - 40, 32}, chat = {110, 200}, bars = {middle + 10, 222}, you = {140, 156}, bags = {MINI_WIDE - 20, 234}}
    local TOUR = {balanced = {"map", "chat"}, few = {"map", "bars", "you", "bags"}}
    local WAITS, GOES, STAYS = 0.9, 0.5, 1.3 -- seconds before the first, from one to the next, and on it
    local toured = 0
    local OF = {bars = "bars", help = "help", you = "team", mate = "team", healer = "foes"}
    local FIGHT, REST = {foes = true, help = true, cast = true, team = true}, {quests = true, you = true, meter = true, bags = true}
    local STAYS_ON = {clock = 1, quests = 1, chat = 1} -- with little on the screen, everything else is faint
    function mini.draw(now)
        if shown.much ~= now.much or shown.calm ~= now.calm then
            toured = 0
        end
        for key, name in pairs(OF) do
            if shown[key] ~= nil and shown[key] ~= now[key] and parts[name] then
                parts[name].from = time
            end
        end
        for shape, holder in pairs(shapes) do
            holder:SetShown(shape == now.bars)
        end
        for much, holder in pairs(icons) do
            holder:SetShown(much == (ns.forever and (ns.isOn("procs") and "procs" or "none") or now.help == "own" and "main" or now.help))
        end
        -- How much you see is asked where nothing happens, everything else in a fight.
        local few = now.much == "few"
        for name, frame in pairs(parts) do
            frame.goal = (now.calm and FIGHT or REST)[name] and 0 or now.calm and few and (STAYS_ON[name] or 0.3) or 1
        end
        for _, side in ipairs(sides) do -- the rows get theirs back with another answer to how much you see, blocks don't
            local stays = side[1] == "mouse" and now.much ~= "all" or not now.much or now.much == "own" or now.much == ns.viewNow()
            side[2]:SetAlpha(stays and isHidden(side[1], side[3], nil, now.much) and ns.FAINT or 1)
        end
        list:SetPoint("TOPRIGHT", mini, shapes[now.bars] and shapes[now.bars].edge and -42 or -8, -82)
        if parts.foes then
            parts.team.mark({you = now.you, healer = now.mate})
            parts.foes.mark({healer = now.healer})
        end
        shown = now
    end
    function mini.again()
        time, shown = 0, {}
        for i, frame in ipairs(order) do
            frame.from = (i - 1) * 0.12
        end
    end
    function mini.play(passed)
        time, toured = time + passed, toured + passed
        fill:SetWidth(math.max(103 * (time % 2.2 / 2.2), 0.1))
        local tour, on = shown.calm and TOUR[shown.much], nil
        pointer:SetShown(tour ~= nil and tour ~= false)
        if tour then
            local since = math.max(toured - WAITS, 0)
            local at = math.floor(since / (GOES + STAYS))
            local from, to = SPOTS[tour[(at - 1) % #tour + 1]], SPOTS[tour[at % #tour + 1]]
            if at == 0 then
                from = {middle, 120}
            end
            local part = way(since % (GOES + STAYS), 0, GOES)
            on = part > 0.7 and tour[at % #tour + 1]
            pointer:SetPoint("TOPLEFT", from[1] + (to[1] - from[1]) * part, -from[2] - (to[2] - from[2]) * part)
            pointer:SetAlpha(way(toured, WAITS - 0.4, 0.4))
        end
        for _, frame in ipairs(order) do
            local there, goal = way(time, frame.from, 0.4), on and parts[on] == frame and 1 or frame.goal or 1
            frame:SetPoint("TOPLEFT", 0, -8 * (1 - there))
            frame.now = frame.now or goal
            frame.now = frame.now + Clamp(goal - frame.now, -passed * 4, passed * 4)
            frame:SetAlpha(there * frame.now)
        end
        for i, line in ipairs(said) do -- old lines go, the newest is still there
            local goal = shown.calm and shown.much ~= "all" and on ~= "chat" and ({0, 0.4})[i] or 1
            line.now = (line.now or goal) + Clamp(goal - (line.now or goal), -passed * 4, passed * 4)
            line:SetAlpha(line.now)
        end
        for name, frame in pairs(small) do
            local goal = (shown.much == "all" or on == name) and 1 or 0
            frame.now = (frame.now or goal) + Clamp(goal - (frame.now or goal), -passed * 4, passed * 4)
            frame:SetAlpha(frame.now)
        end
    end
    return mini
end

-- An intro or a film: the game hides its interface for it and closes every window.
function ns.watching()
    return CinematicFrame and CinematicFrame:IsShown() or MovieFrame and MovieFrame:IsShown() or false
end

function ns.skipFilm()
    if CinematicFrame and CinematicFrame:IsShown() then
        if CinematicFrame.isRealCinematic then
            StopCinematic()
        elseif CanCancelScene() then
            CancelScene()
        end
    elseif MovieFrame and MovieFrame:IsShown() then
        MovieFrame:FinishMovie()
    end
end

local function addonFact(off)
    return {"others", off == 0 and "Addons" or off == 1 and "1 addon" or off .. " addons", off == 0 and "nothing goes off" or "will be switched off"}
end

local stage
local function buildStage()
    -- It belongs to nobody, so that it stays when the whole interface is hidden.
    stage = CreateFrame("Frame", "SlideUIStage")
    stage:Hide()
    stage:SetScale(UIParent:GetEffectiveScale())
    ns.box(stage, "panel")
    -- In front of what other addons open at the login, which mostly is as high as the game lets a window be.
    stage:SetFrameStrata("TOOLTIP")
    stage:SetFrameLevel(600)
    stage:EnableMouse(true)
    stage:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    stage:EnableKeyboard(true)
    stage:SetScript("OnKeyDown", function(_, key)
        if not InCombatLockdown() then
            stage:SetPropagateKeyboardInput(key ~= "ESCAPE")
        end
        if key == "ESCAPE" then
            stage:Hide()
        end
    end)
    stage:SetScript("OnHide", function()
        if stage.alone then
            stage.alone = false
            if not ns.watching() then -- the game shows it by itself after a film
                UIParent:Show()
            end
        end
    end)
    local shade = CreateFrame("Frame", nil, stage)
    shade:SetFrameStrata("TOOLTIP")
    shade:SetFrameLevel(500)
    shade:SetAllPoints(UIParent)
    shade:EnableMouse(true)
    local dark = shade:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints()
    dark:SetColorTexture(0, 0, 0, 0.65)
    -- The name in the first window, a title with the stroke below it over any other question.
    stage.brand = ns.brandName(stage, 92)
    stage.brand:SetPoint("TOP", 0, -40)
    stage.title = ns.text(stage, 28)
    stage.title:SetPoint("TOP", 0, -44)
    stage.stroke = ns.stroke(stage, 220, 12)
    stage.stroke:SetPoint("TOPLEFT", stage, "TOP", -110, -84)
    stage.line = ns.text(stage, 16, "soft")
    stage.facts, stage.names, stage.headings = {}, {}, {}
    stage.mini = newMini(stage)
    for i = 1, 2 do
        stage.headings[i] = ns.text(stage, 13)
    end
    for i = 1, COLUMNS do
        local fact = newTile(stage)
        stage.facts[i] = fact
    end
    stage:SetScript("OnUpdate", function(_, passed)
        stage.since = stage.since + math.min(passed, 0.05)
        if stage.alone and UIParent:IsShown() and not InCombatLockdown() and not GetCurrentKeyBoardFocus() then
            UIParent:Hide()
        end
        stage.stroke.pull(way(stage.since, 0.1, 0.7))
        for i, fact in ipairs(stage.facts) do
            fact:SetAlpha(way(stage.since, 0.1 + i * 0.12, 0.35))
        end
        if stage.mini:IsShown() then
            stage.mini.play(math.min(passed, 0.05))
        end
    end)
    local function press()
        stage.answered = true
        if stage.asks.action.reload then
            stage.go.label:SetText("One moment")
            local go = stage.go
            C_Timer.After(3, function() -- only seen if the game refused
                go.label:SetText("Type /reload")
                stage.alone = false
                UIParent:Show()
            end)
        else
            stage:Hide()
        end
        for i, choice in ipairs(stage.asks.choices or {}) do
            if choice.fresh or stage.picked[i] ~= choice.at then
                choice.call(stage.picked[i])
            end
        end
        if stage.asks.action[2] then
            stage.asks.action[2](stage.on)
        end
    end
    local function big(button)
        ns.shine(button, 300, 48)
        return button
    end
    stage.reload = big(reloader("SlideUIReload", stage, press))
    stage.plain = big(CreateFrame("Button", nil, stage))
    stage.plain:SetScript("OnClick", press)
    stage.reload.sign = ns.sign(stage.reload.front, "play", 22)
    stage.reload.sign:SetPoint("RIGHT", stage.reload.label, "LEFT", -5, 0)
    stage.reload.label:SetPoint("CENTER", 12, 0)
    -- One question after the other: forward and back stand still, whatever is asked. The last one reloads, as the big button does.
    stage.step = 0
    stage.last = reloader("SlideUIReloadLast", stage, press)
    stage.next = CreateFrame("Button", nil, stage)
    stage.next:SetScript("OnClick", function() stage.turn(stage.step + 1) end)
    for button, word in pairs({[stage.last] = "Start", [stage.next] = "Next"}) do
        ns.shine(button, 130, 40)
        button.label:SetText(word)
        button:SetPoint("BOTTOMRIGHT", -SIDE, 24)
    end
    stage.back = ns.button(stage, "Back", 130, 40, function() stage.turn(stage.step - 1) end)
    stage.back:SetPoint("BOTTOMLEFT", SIDE, 24)
    stage.customize = ns.button(stage, "Customize", 300, 36, function() stage.turn(1) end)
    stage.dots = {}
    -- Words that can be clicked.
    local function link(size, click)
        local button = CreateFrame("Button", nil, stage)
        button.label = ns.text(button, size, "soft")
        button:SetScript("OnEnter", function() button.label:SetTextColor(unpack(ns.COLORS.text)) end)
        button:SetScript("OnLeave", function() button.label:SetTextColor(unpack(ns.COLORS.soft)) end)
        button:SetScript("OnClick", click)
        button.says = function(text, more)
            button.label:SetText(text)
            button:SetSize(button.label:GetStringWidth() + (more or 0), 24)
        end
        return button
    end
    stage.option = link(14, function()
        stage.on = not stage.on
        stage.option.mark:SetShown(stage.on)
    end)
    stage.option.label:SetPoint("RIGHT")
    local square = ns.box(CreateFrame("Frame", nil, stage.option), "raised", "soft")
    square:SetSize(18, 18)
    square:SetPoint("LEFT")
    stage.option.mark = ns.block(square, "text")
    stage.option.mark:SetPoint("TOPLEFT", 4, -4)
    stage.option.mark:SetPoint("BOTTOMRIGHT", -4, 4)
    -- A row for each thing to choose: what it is, what the chosen one does, and a picture of each. One is always chosen.
    stage.choices, stage.picked = {}, {}
    -- What there is room for between the edges: four pictures beside each other, with a fifth the window gets wider.
    function stage.inside()
        local most = 4
        for _, choice in ipairs(stage.asks.choices or {}) do
            most = math.max(most, choice.list and #choice.list or 0)
        end
        return (WIDE - 2 * SIDE + 10) / 4 * most - 10
    end
    -- What is chosen right now, for the small screen.
    function stage.now()
        local now = {}
        for i, choice in ipairs(stage.asks.choices) do
            now[choice.key] = choice.list[stage.picked[i]].value
        end
        now.calm = stage.step > 0 and stage.asks.choices[stage.step].key == "much"
        if not ns.forever then
            local team, foes = ns.orders("tank") -- there is none in arenas
            team, foes = team.read(), foes.read()
            now.you, now.mate, now.healer = tIndexOf(team, "me"), tIndexOf(team, "healer"), tIndexOf(foes, "healer")
        end
        return now
    end
    function stage.newChoice(number)
        local row = CreateFrame("Frame", nil, stage)
        row.title = ns.text(row, 15)
        row.title:SetPoint("TOPLEFT")
        row.words = ns.text(row, 13, "soft")
        row.words:SetPoint("TOPRIGHT", 0, -2)
        row.tiles, row.drawn = {}, {}
        function row.say(place)
            row.words:SetText(stage.asks.choices[number].list[place or stage.picked[number]][2])
            if stage.step == number then
                stage.line:SetText(row.words:GetText())
            end
        end
        for i = 1, 5 do
            local tile
            tile = ns.button(row, "", 10, CHOICE - 48, function()
                stage.picked[number] = i
                row.draw()
                if stage.asks.steps then
                    stage.mini.draw(stage.now())
                end
            end)
            tile.label:SetWordWrap(false)
            tile.place = CreateFrame("Frame", nil, tile)
            tile:HookScript("OnEnter", function()
                row.over, row.since = tile, 0
                row.say(i)
            end)
            tile:HookScript("OnLeave", function()
                row.over = row.over ~= tile and row.over or nil
                tile.scene.play(nil)
                row.say()
            end)
            row.tiles[i] = tile
        end
        local function shape(tile, flat)
            tile.label:ClearAllPoints()
            tile.place:ClearAllPoints()
            tile.label:SetJustifyH(flat and "LEFT" or "CENTER")
            if flat then
                tile.place:SetSize(24, 24)
                tile.place:SetPoint("LEFT", 12, 0)
                tile.label:SetPoint("LEFT", tile.place, "RIGHT", 10, 0)
                tile.label:SetPoint("RIGHT", -28, 0)
            else
                tile.label:SetPoint("BOTTOM", 0, 8)
                tile.place:SetSize(SCENE_WIDE, SCENE_HIGH)
                tile.place:SetPoint("TOP", 0, -8)
            end
        end
        function row.draw()
            local list, flat = stage.asks.choices[number].list, stage.asks.choices[number].flat
            local head = stage.asks.steps and 0 or 28 -- by itself its title is that of the window
            local wide, high = (stage.inside() + 10) / #list, (flat and FLAT or CHOICE) - 28
            row:SetSize(stage.inside(), high + head)
            row.title:SetShown(head > 0)
            row.words:SetShown(head > 0)
            for place, tile in ipairs(row.tiles) do
                local one, on = list[place], place == stage.picked[number]
                tile:SetShown(one ~= nil)
                if one then
                    -- Drawn once for each picture and kept, whatever is asked later.
                    if tile.scene then
                        tile.scene:Hide()
                    end
                    row.drawn[one[3]] = row.drawn[one[3]] or one[3](tile.place)
                    tile.scene = row.drawn[one[3]]
                    tile.scene:SetParent(tile.place)
                    tile.scene:SetPoint("CENTER", tile.place)
                    tile.scene:Show()
                    if row.over ~= tile then
                        tile.scene.play(nil) -- a bar may have been hidden since
                    end
                    shape(tile, flat)
                    tile:SetSize(wide - 10, high)
                    tile:SetPoint("TOPLEFT", (place - 1) * wide, -head)
                    tile.label:SetText(one[1])
                    tile.label:SetTextColor(unpack(ns.COLORS[on and "text" or "soft"]))
                    tile.place:SetAlpha(on and 1 or 0.6)
                    ns.chosen(tile, on)
                end
            end
            row.say()
        end
        row:SetScript("OnUpdate", function(_, passed)
            if row.over then
                row.since = row.since + math.min(passed, 0.05)
                row.over.place:SetAlpha(1)
                row.over.scene.play(row.since)
            end
        end)
        stage.choices[number] = row
        return row
    end
    -- How many old addons go off, where the pictures took the place of the facts.
    stage.off = CreateFrame("Frame", nil, stage)
    stage.off:SetSize(1, 20)
    stage.off.many = ns.text(stage.off, 14)
    stage.off.what = ns.text(stage.off, 14, "soft")
    stage.off.what:SetPoint("LEFT", stage.off.many, "RIGHT", 6, 0)
    ns.sign(stage.off, "others", 18, "lightblue"):SetPoint("RIGHT", stage.off.many, "LEFT", -7, 0)
    stage.note = ns.text(stage, 13, "soft")
    stage.note:SetWidth(WIDE - 2 * SIDE)
    stage.note:SetWordWrap(true)
    stage.show = link(13, function() stage.lay(not stage.open) end)
    stage.show.label:SetPoint("RIGHT")
    ns.sign(stage.show, "lists", 18, "soft"):SetPoint("LEFT")
    stage.show:SetPoint("BOTTOMLEFT", 24, 16)
    stage.more = link(13, function() stage.lay(true) end)
    stage.more.label:SetPoint("LEFT")
    stage.other = link(13, function()
        local call = stage.asks.other[2]
        stage:Hide()
        if call then
            call()
        end
    end)
    stage.other.label:SetPoint("RIGHT")
    stage.other:SetPoint("BOTTOMRIGHT", -24, 16)

    stage.ruler = ns.text(stage, 13) -- never seen, only measures
    stage.ruler:Hide()
    -- A name in the list with a box to click. Below it, small, what of ours it replaces.
    local function newName()
        local name = CreateFrame("Button", nil, stage)
        name.box = ns.box(CreateFrame("Frame", nil, name), "raised", "soft")
        name.box:SetSize(16, 16)
        name.box:SetPoint("LEFT")
        name.mark = ns.block(name.box, "text")
        name.mark:SetPoint("TOPLEFT", 4, -4)
        name.mark:SetPoint("BOTTOMRIGHT", -4, 4)
        name.icon = name:CreateTexture(nil, "ARTWORK")
        name.icon:SetSize(18, 18)
        name.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        name.label = ns.text(name, 13)
        name.icon:SetPoint("LEFT", 24, 0)
        name.label:SetJustifyH("LEFT")
        name.label:SetWordWrap(false)
        name.same = ns.text(name, 11, "soft")
        name.same:SetPoint("TOPLEFT", name.label, "BOTTOMLEFT", 0, -1)
        name:SetScript("OnClick", function()
            name.entry.keep = not name.entry.keep
            stage.lay(stage.open)
        end)
        function name.draw()
            local entry = name.entry
            name.mark:SetShown(entry.keep == true)
            name.icon:SetTexture(entry[2])
            name.label:SetPoint("LEFT", name.icon, "RIGHT", 8, entry.same and 7 or 0)
            name.label:SetPoint("RIGHT", 0, entry.same and 7 or 0)
            name.label:SetText(entry[1])
            name.label:SetTextColor(unpack(ns.COLORS[entry.keep and "text" or "soft"]))
            name.same:SetText(entry.same and stage.said(entry) or "")
        end
        return name
    end

    function stage.said(entry)
        return (entry.keep and #entry.parts > 0 and "instead of " or "") .. entry.same
    end

    -- How many go off, as it stands right now.
    function stage.count()
        if not stage.asks.list then
            stage.off:Hide()
            return
        end
        local off = 0
        for _, entry in ipairs(stage.asks.list) do
            off = off + (entry.on and not entry.keep and 1 or 0)
        end
        local words = addonFact(off)
        if stage.asks.facts then
            stage.facts[1].label:SetText(words[2])
            stage.facts[1].more:SetText(words[3])
        end
        stage.off:SetShown(stage.asks.choices ~= nil and off > 0 and (stage.open or not stage.asks.steps))
        if stage.asks.steps and not stage.open and off > 0 then -- the way to the list says it
            stage.show.says(words[2] .. " " .. words[3], 26)
        end
        stage.off.many:SetText(words[2])
        stage.off.what:SetText(words[3])
        stage.off.many:ClearAllPoints()
        stage.off.many:SetPoint("LEFT", stage.off, "CENTER", (25 - stage.off.many:GetStringWidth() - 6 - stage.off.what:GetStringWidth()) / 2, 0)
    end

    -- How big it is, with some air around it on every screen: it gets smaller for that, and sits a little above the middle only if
    -- there is room.
    local function resize(wide, high)
        stage:SetSize(wide, high)
        local small = math.min(1, (UIParent:GetWidth() - 2 * AIR) / wide, (UIParent:GetHeight() - 2 * AIR) / high)
        stage:SetScale(UIParent:GetEffectiveScale() * small)
        stage:SetPoint("CENTER", UIParent, "CENTER", 0, math.min(30, math.max(UIParent:GetHeight() / small / 2 - high / 2 - AIR / small, 0)))
    end
    local function putMini(top, high)
        stage.mini:SetScale(high / MINI_HIGH)
        stage.mini:SetPoint("TOP", 0, -top * MINI_HIGH / high)
        stage.mini:Show()
    end

    -- 0 is the first page, then one page for each choice.
    function stage.turn(step)
        local asks = stage.asks
        local choice, first, last = asks.choices and asks.choices[step], step == 0, asks.steps and step == #asks.choices
        local named = first and asks.title == ns.NAME
        stage.step, stage.since = step, 0
        stage.brand:SetShown(named)
        stage.title:SetShown(not named)
        stage.stroke:SetShown(not named)
        stage.title:SetText(choice and asks.steps and choice.title or asks.title)
        stage.line:SetPoint("CENTER", stage, "TOP", 0, named and -166 or -124)
        stage.line:SetText(first and asks.line or "")
        stage.go = not asks.action.reload and stage.plain or last and stage.last or stage.reload
        for _, button in ipairs({stage.plain, stage.reload, stage.last}) do
            button:SetShown(button == stage.go and (first or last))
        end
        stage.customize:SetShown(first and asks.steps == true)
        stage.back:SetShown(not first)
        stage.next:SetShown(not first and not last)
        stage.option:SetShown(first and asks.option ~= nil)
        stage.note:SetShown(first)
        stage.other:SetShown(first and asks.other ~= nil)
        local many = asks.steps and #asks.choices or 0
        for i = 1, math.max(#stage.dots, many) do
            local dot = stage.dots[i] or ns.block(stage, "calm")
            stage.dots[i] = dot
            dot:SetShown(not first and many > 1 and i <= many)
            dot:SetSize(i == step and 26 or 10, 4)
            dot:SetPoint("BOTTOMLEFT", stage, "BOTTOM", (i - 1) * 18 + (i > step and 16 or 0) - many * 9 - 4, 42)
            ns.tint(dot, ns.COLORS[i == step and "blue" or "calm"])
        end
        if first then
            stage.lay(false)
            return
        end
        stage.show:Hide()
        stage.more:Hide()
        stage.off:Hide()
        for _, list in ipairs({stage.names, stage.headings, stage.choices}) do
            for _, one in ipairs(list) do
                one:Hide()
            end
        end
        stage.mini.draw(stage.now())
        stage.choices[step].say()
        stage.choices[step]:SetPoint("TOP", 0, -362)
        stage.choices[step]:Show()
        putMini(148, 200)
        resize(2 * SIDE + stage.inside(), 556)
    end

    function stage.lay(open)
        local asks = stage.asks
        local list, y = asks.list or {}, asks.facts and (stage.brand:IsShown() and 364 or 304) or asks.choices and (stage.brand:IsShown() and 198 or 160) or stage.brand:IsShown() and 226 or 172
        stage.open = open
        stage.show:SetShown(#list > 0)
        stage.show.says(open and "Hide the list" or asks.listName or "", 26)
        local count, long, strange = 0, 0, {}
        for _, entry in ipairs(list) do
            strange[#strange + 1] = entry.strange and entry or nil
        end
        -- Closed, a few of what we don't replace are named and the rest is counted: some have a hundred addons.
        local more = not open and #strange > NAMED and #strange - NAMED + 1 or 0
        local named = {}
        for i = 1, #strange - more do
            named[strange[i]] = true
        end
        for _, entry in ipairs(list) do
            if open or named[entry] then
                count = count + 1
                stage.ruler:SetText(entry[1])
                long = math.max(long, stage.ruler:GetStringWidth() + 66) -- box, icon and some air
                stage.ruler:SetText(entry.same and "instead of " .. entry.same or "")
                long = math.max(long, stage.ruler:GetStringWidth() * 11 / 13 + 66)
            end
        end
        -- As many beside each other as their names have room for. Many addons make it wider before they make it higher.
        local inside = WIDE - 2 * SIDE
        local fit = math.max(1, math.min(COLUMNS, math.floor(inside / math.min(long, LONGEST))))
        local columns = math.min(math.max(math.ceil(count / MOST), fit), 6)
        local step = math.max(inside / columns, math.min(math.max(long, inside / COLUMNS), LONGEST))
        local wide = 2 * SIDE + math.max(columns * step, stage.inside())
        local used = 0
        -- The open list takes the place of the pictures.
        for i, row in ipairs(stage.choices) do
            row:SetShown(not open and not asks.steps and asks.choices ~= nil and asks.choices[i] ~= nil)
        end
        stage.mini:SetShown(asks.steps == true and not open)
        if stage.mini:IsShown() then
            putMini(y, 236)
            y = y + 236 + 28
        end
        for i, choice in ipairs(not open and not asks.steps and asks.choices or {}) do
            stage.choices[i]:SetPoint("TOP", 0, -y)
            y = y + stage.choices[i]:GetHeight() + (choice.flat and 16 or 18)
        end
        local words = {open and "Tick what you want to keep" or "Slide UI doesn't replace these, so they stay on", "Slide UI replaces these. Tick one to keep it, then that part of Slide UI goes off"}
        for i, heading in ipairs(stage.headings) do
            local group, row = {}, i == 2 and HIGH_ROW or ROW
            for _, entry in ipairs(list) do
                if (entry.same ~= nil) == (i == 2) and (open or named[entry]) then
                    group[#group + 1] = entry
                end
            end
            heading:SetText(words[i])
            heading:SetShown(#group > 0)
            if #group > 0 then
                heading:SetPoint("TOPLEFT", SIDE, -y)
                y = y + 28
                for place, entry in ipairs(group) do
                    used = used + 1
                    local name = stage.names[used] or newName()
                    stage.names[used], name.entry = name, entry
                    name:SetSize(step - 8, row)
                    name:SetPoint("TOPLEFT", SIDE + (place - 1) % columns * step, -y - math.floor((place - 1) / columns) * row)
                    name.draw()
                    name:Show()
                end
                local lines = math.ceil((#group + (more > 0 and 1 or 0)) / columns)
                if more > 0 then -- in the place of the next name
                    stage.more.says("and " .. more .. " more")
                    stage.more:SetPoint("TOPLEFT", SIDE + #group % columns * step, -y - math.floor(#group / columns) * row - 1)
                end
                y = y + lines * row + 24
            end
        end
        stage.more:SetShown(more > 0)
        for i = used + 1, #stage.names do
            stage.names[i]:Hide()
        end
        stage.count()
        if stage.off:IsShown() then
            stage.off:SetPoint("TOP", 0, -y)
            y = y + 42
        elseif asks.choices then
            y = y + 6
        end
        stage.go:ClearAllPoints()
        stage.go:SetPoint("TOP", 0, -y)
        if asks.steps then
            stage.customize:SetPoint("TOP", 0, -y - 60)
            y = y + 48
        end
        stage.option:ClearAllPoints()
        stage.option:SetPoint("TOP", 0, -y - 64)
        local high = y + (asks.option and 146 or 104)
        stage.note:SetPoint("TOP", 0, (asks.option and 50 or 36) - high)
        high = high + (asks.note and stage.note:GetStringHeight() + (asks.option and 14 or 28) or 0)
        resize(wide, high)
        for i, fact in ipairs(stage.facts) do
            fact:SetPoint("TOPLEFT", wide / 2 - TILE / 2 + (i - 2) * 170, stage.brand:IsShown() and -226 or -166)
        end
    end
    stage:RegisterEvent("PLAYER_REGEN_DISABLED") -- a secure button is part of it, so it has to go before the fight
    stage:RegisterEvent("PLAYER_REGEN_ENABLED")
    local after -- the question a fight took away
    stage:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            after = stage:IsShown() and (stage.asks.alone or stage.asks.back) and not stage.answered and stage.asks or nil
            stage:Hide()
        elseif after and not IsInInstance() then
            ns.ask(after)
            after = nil
        end
    end)
end

-- A window that hides the interface waits for whoever is typing: it would take the chat its focus, and what the game does
-- then fails once an addon is behind it.
local untyped
local function typing(asks)
    untyped = asks.alone and GetCurrentKeyBoardFocus() and asks or nil
    if untyped then
        C_Timer.After(0.3, function()
            if untyped == asks and not IsInInstance() then
                ns.ask(asks)
            end
        end)
    end
    return untyped ~= nil
end

function ns.ask(asks)
    if InCombatLockdown() or typing(asks) then
        return
    end
    if not stage then
        buildStage()
    end
    stage.asks, stage.on, stage.answered = asks, asks.option and asks.option[2] or false, false
    for i, fact in ipairs(stage.facts) do
        fact:SetShown(asks.facts ~= nil)
        if asks.facts then
            ns.setSign(fact.sign, asks.facts[i][1])
            fact.label:SetText(asks.facts[i][2])
            fact.more:SetText(asks.facts[i][3])
        end
    end
    for _, button in ipairs({stage.reload, stage.plain}) do
        button.label:SetText(asks.action[1])
    end
    stage.last.label:SetText("Start")
    ns.setSign(stage.reload.sign, asks.title == ns.NAME and "play" or "reload")
    if asks.option then
        stage.option.says(asks.option[1], 28)
        stage.option.mark:SetShown(stage.on)
    end
    stage.note:SetText(asks.note or "")
    stage.other.says(asks.other and asks.other[1] or "")
    for i, choice in ipairs(asks.choices or {}) do
        stage.picked[i] = choice.at
        local row = stage.choices[i] or stage.newChoice(i)
        row.title:SetText(choice.title)
        row.draw()
    end
    if asks.steps then
        stage.mini.again()
        stage.mini.draw(stage.now())
    end
    stage.turn(0)
    ns.glide(stage, 0)
    stage:SetAlpha(0)
    ns.freeMiddle()
    stage:Show()
    local before = stage.alone
    stage.alone = asks.alone or false -- nothing else is seen meanwhile
    if stage.alone then
        UIParent:Hide()
    elseif before and not ns.watching() then -- asked over a question that had hidden the rest
        UIParent:Show()
    end
    ns.glide(stage, 1)
    return stage
end

-- The preview: made-up players and spells, one place at a time, and a line that says so. A click on something leads to its page, and
-- the preview stays behind it, with or without the settings. Done, Esc or a real fight ends it.
local strip
-- What belongs to the game can't lead to its settings by itself: bars, chat, minimap, buffs. In the preview a pane lies over each of
-- them, seen only under the mouse, and any button on it opens the page. {frame, page, name}
local doors
-- What you only want to see under the mouse. The preview shows it faint, or nobody would find it.
local CORNERS = {BagsBar = true, MainStatusTrackingBarContainer = true}
local function hides(name)
    return CORNERS[name] and ns.isOn("everyday") and ns.db.everydayCorners or type(name) == "string" and ns.saved["fade" .. name] == 0
end
-- What lies over something, outlined and with its name above, and takes the click.
local function newPane(level)
    local pane = CreateFrame("Frame", nil, UIParent)
    pane:Hide()
    pane:SetFrameStrata("HIGH")
    pane:SetFrameLevel(level)
    pane:EnableMouse(true)
    pane.edge = CreateFrame("Frame", nil, pane)
    pane.edge:SetAllPoints()
    ns.box(pane.edge, "lightblue", "lightblue").fill:SetAlpha(0.1)
    local tag = CreateFrame("Frame", nil, pane.edge)
    ns.box(tag, "dark", "lightblue")
    local label = ns.text(tag, 12)
    label:SetPoint("CENTER")
    tag:SetPoint("BOTTOM", pane, "TOP", 0, 3)
    tag:SetClampedToScreen(true)
    pane.say = function(name)
        label:SetText(name)
        tag:SetSize(label:GetStringWidth() + 14, 19)
    end
    pane.cover = function(frame, above)
        pane:ClearAllPoints()
        pane:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, above)
        pane:SetPoint("BOTTOMRIGHT", frame)
    end
    return pane
end
local function partOf(which)
    if type(which) == "function" then
        return which()
    end
    return _G[which]
end
local theirs
local function theirParts()
    if not theirs then
        theirs = {{"ChatFrame1", "chat", "Chat", 34}, {"Minimap", "minimap", "Minimap"}, {"BuffFrame", "minimap", "Buffs"}, {"DebuffFrame", "minimap", "Debuffs"},
            {"MicroMenu", "actionbars", "Menu"}, {"BagsBar", "actionbars", "Bag bar"}, {"MainStatusTrackingBarContainer", "experience", "Experience"}, {"DamageMeter", "meter", "Damage meter"}}
        theirs[#theirs + 1] = {ns.seenPage, "actionbars", "Page of the first bar"} -- a part of the bar, so before it
        for _, bar in ipairs(ns.FADING) do
            theirs[#theirs + 1] = {bar[1], "actionbars", bar[2]}
        end
    end
    return theirs
end
local function newDoors()
    local list = {unpack(theirParts())}
    for which, name in pairs({"Enemy nameplate", "Enemy nameplate", mate = "Friendly nameplate", mine = "Nameplate of your pet"}) do
        list[#list + 1] = {function() return ns.plateSample and ns.plateSample(which) end, "plates", name}
    end
    doors = {}
    for i, one in ipairs(list) do
        local door = newPane(600) -- above the parts of ours that lie there too
        door.edge:Hide()
        door:SetScript("OnEnter", function()
            door.say(one[3] .. (hides(one[1]) and ", only shows under the mouse" or ""))
            door.edge:Show()
        end)
        door:SetScript("OnLeave", function() door.edge:Hide() end)
        door:SetScript("OnMouseDown", function() ns.openPart(one[2]) end)
        door.of, door.page, door.above = one[1], one[2], one[4] or 0
        doors[i] = door
    end
end

local function showsThere(frame)
    return frame ~= nil and frame:IsVisible() and (frame:GetWidth() or 0) > 1 and ns.readable(frame:GetEffectiveAlpha()) ~= 0
end

function ns.fitDoors(open)
    if open and not doors then
        newDoors()
    end
    for place, pick in pairs(strip and strip.picks or {}) do
        ns.lit(pick, place == ns.editPlace())
    end
    if strip then
        local raid = ns.isSample("raid") and ns.isOn("raid")
        strip.words:SetText(raid and "Preview with" or "Preview. Click anything to change it.")
        strip.players:SetShown(raid)
        for many, pick in pairs(strip.sizes) do
            pick:SetShown(raid)
            ns.lit(pick, raid and many == ns.raidSize())
        end
    end
    for _, door in ipairs(doors or {}) do
        local frame = partOf(door.of)
        local there = open and not InCombatLockdown() and (showsThere(frame) or hides(door.of) and frame ~= nil and frame:IsVisible()) and not absent[door.page] and not given[door.page]
        door:SetShown(there == true)
        if there then
            door.cover(frame, door.above)
        end
    end
    ns.placeStrip(true)
end

-- With the settings open and no preview, one such pane goes with the mouse, over whatever really shows there. A click opens its page
-- and does nothing else: no buff is cast, nobody becomes your target. What lies behind another window is left alone.
local spot
-- Nobody would find that by himself: when the settings open, everything a click works on lights up once, with its name.
local COMES, STAYS, LEAVES, TOUCH = 0.25, 2, 0.5, 12
local glow
local function drop()
    if glow then
        glow:Hide()
    end
end
function ns.glowParts()
    if InCombatLockdown() or ns.isUnlocked() or ns.isShowing() then
        return
    end
    if not glow then
        glow = CreateFrame("Frame", nil, UIParent)
        glow.panes, glow.began = {}, 0
        glow:SetScript("OnUpdate", function()
            local time = GetTime() - glow.began
            local left = COMES + STAYS + LEAVES - time
            glow:SetAlpha(Clamp(math.min(time / COMES, left / LEAVES), 0, 1))
            if left <= 0 then
                glow:Hide()
            end
        end)
    end
    local spots, kinds = {}, {BuffFrame = "Buffs and debuffs", DebuffFrame = "Buffs and debuffs"}
    for _, bar in ipairs(ns.FADING) do
        kinds[bar[1]] = "Action bars"
    end
    for _, frame in ipairs(ns.seenElements()) do
        spots[#spots + 1] = {frame.title, 0, ns.rectOf(frame)}
    end
    for _, one in ipairs(theirParts()) do
        local part = type(one[1]) == "string" and _G[one[1]] -- the page number is a part of the bars
        if part and showsThere(part) and not absent[one[2]] and not given[one[2]] then
            local new = {one[3], one[4] or 0, ns.rectOf(part)}
            new.kind = new[3] and kinds[one[1]]
            for i = new.kind and #spots or 0, 1, -1 do -- those of a kind side by side are one thing, else their names would lie on each other
                local old = spots[i]
                if old.kind == new.kind and new[3] < old[3] + old[5] + TOUCH and old[3] < new[3] + new[5] + TOUCH
                        and new[4] < old[4] + old[6] + TOUCH and old[4] < new[4] + new[6] + TOUCH then
                    local right, top = math.max(old[3] + old[5], new[3] + new[5]), math.max(old[4] + old[6], new[4] + new[6])
                    local left, low = math.min(old[3], new[3]), math.min(old[4], new[4])
                    new = {new.kind, 0, left, low, right - left, top - low, kind = new.kind}
                    table.remove(spots, i)
                end
            end
            spots[#spots + 1] = new
        end
    end
    for i = 1, math.max(#spots, #glow.panes) do
        local at, pane = spots[i], glow.panes[i]
        if at and at[3] then
            if not pane then
                pane = newPane(690)
                pane:SetParent(glow)
                pane:SetFrameStrata("HIGH")
                pane:SetFrameLevel(690)
                pane:EnableMouse(false)
                glow.panes[i] = pane
            end
            pane:ClearAllPoints()
            pane:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at[3], at[4])
            pane:SetSize(at[5], at[6] + at[2])
            pane.say(at[1])
            pane:Show()
        elseif pane then
            pane:Hide()
        end
    end
    glow.began = GetTime()
    glow:SetAlpha(0)
    glow:Show()
end

function ns.browse(open)
    local on = open and not InCombatLockdown() and not ns.isUnlocked() and not ns.isShowing() and not GetCursorInfo()
    if not on then
        drop()
    end
    if spot and spot:IsShown() then
        if on and spot.of:IsVisible() and spot:IsMouseOver() then
            return
        end
        spot:Hide()
    end
    if not on or IsMouseButtonDown() then
        return
    end
    local under = GetMouseFoci()[1]
    if under == WorldFrame or under == UIParent then
        under = nil
    elseif under and not under:CanBeAccessedInContext() then
        return
    end
    local frame, page, name, above = ns.elementAt(under), nil, nil, 0
    if frame then
        page, name = frame.key, frame.title
    else
        for _, one in ipairs(theirParts()) do
            local part, up = partOf(one[1]), under
            while up and up ~= part do
                up = up:GetParent()
            end
            if not frame and part and (up or not under and ns.readable(part:IsMouseOver())) and showsThere(part) and not absent[one[2]] and not given[one[2]] then
                frame, page, name, above = part, one[2], one[3], one[4] or 0
            end
        end
    end
    if not frame then
        return
    end
    if not spot then
        spot = newPane(700)
        spot:SetScript("OnMouseDown", function()
            spot:Hide()
            local setting = spot.of.setting and spot.of.setting()
            if setting then
                ns.openPage(spot.page, setting)
            else
                ns.openPart(spot.page)
            end
        end)
    end
    spot.of, spot.page = frame, page
    spot.cover(frame, above)
    spot.say(name)
    spot:Show()
end

function ns.isShowing()
    return strip ~= nil and strip:IsShown()
end

-- The line of the preview has its place in the middle, or where you pulled it. It never lies on the settings: then it goes to the
-- nearest place beside them, best one where nothing shows. On a screen without any it waits outside until they are closed.
-- again: also look whether it can go back.
function ns.placeStrip(again)
    if not ns.isShowing() then
        return
    end
    local wide, high, width, height = UIParent:GetWidth(), UIParent:GetHeight(), strip:GetSize()
    local left, low, across, up = ns.rectOf(SlideUIWindow or strip)
    local open = SlideUIWindow and SlideUIWindow:IsShown() and left ~= nil
    local function onIt(x, y)
        return open and x < left + across + 8 and left - 8 < x + width and y < low + up + 8 and low - 8 < y + height
    end
    local x, y = ns.rectOf(strip)
    if not again and x and not onIt(x, y) then
        return
    end
    strip:SetClampedToScreen(true)
    strip:ClearAllPoints()
    strip:SetPoint(unpack(strip.home))
    x, y = ns.rectOf(strip)
    if not x or not onIt(x, y) then
        return
    end
    local taken = {}
    for key in pairs(ns.elements()) do
        local frame = ns.elementFrame(key)
        taken[#taken + 1] = frame.body:IsVisible() and {ns.rectOf(frame)} or nil
    end
    for _, one in ipairs(theirParts()) do
        taken[#taken + 1] = _G[one[1]] and showsThere(_G[one[1]]) and {ns.rectOf(_G[one[1]])} or nil
    end
    local best, spotX, spotY
    for toX = 10, wide - width - 10, 15 do
        for toY = 10, high - height - 10, 15 do
            local far = (toX - x) ^ 2 + (toY - y) ^ 2
            if (not best or far < best) and not onIt(toX, toY) then
                for _, one in ipairs(taken) do
                    if one[1] and toX < one[1] + one[3] and one[1] < toX + width and toY < one[2] + one[4] and one[2] < toY + height then
                        far = far + 1e8 -- only if there is no other
                    end
                end
                if not best or far < best then
                    best, spotX, spotY = far, toX, toY
                end
            end
        end
    end
    strip:SetClampedToScreen(best ~= nil)
    strip:ClearAllPoints()
    strip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", spotX or 0, spotY or -2 * height)
end

function ns.endPreview()
    if ns.isShowing() then
        strip:Hide()
    end
end
function ns.showPreview()
    if InCombatLockdown() then
        ns.tell("No preview right now", "Not in a fight.")
        return
    end
    if not strip then
        strip = ns.box(CreateFrame("Frame", "SlideUIStrip", UIParent), "panel")
        strip:Hide()
        strip:SetFrameStrata("DIALOG")
        strip:EnableMouse(true)
        table.insert(UISpecialFrames, "SlideUIStrip")
        local eye, words = ns.sign(strip, "eye", 20, "lightblue"), ns.text(strip, 14)
        eye:SetPoint("TOPLEFT", 14, -11)
        words:SetPoint("LEFT", eye, "RIGHT", 9, 0)
        strip.words = words
        local x = 12
        strip.picks = {}
        for i, place in ipairs(ns.PLACES) do
            local pick = ns.button(strip, place[2], place[3], 28, function() ns.setEditPlace(place[1]) end)
            pick:SetPoint("BOTTOMLEFT", x, 10)
            x = x + place[3] + 6
            strip.picks[place[1]] = pick
        end
        local out = ns.button(strip, "Done", 58, 28, function() strip:Hide() end)
        out:SetPoint("BOTTOMRIGHT", -12, 10)
        strip.sizes = {}
        local last = words
        for _, many in ipairs(ns.RAID_SIZES) do
            local pick = ns.button(strip, tostring(many), 34, 22, function()
                ns.raidSize(many)
                ns.fitDoors(true)
            end)
            pick:SetPoint("LEFT", last, "RIGHT", last == words and 9 or 5, 0)
            strip.sizes[many], last = pick, pick
        end
        strip.players = ns.text(strip, 14)
        strip.players:SetPoint("LEFT", last, "RIGHT", 9, 0)
        strip.players:SetText("players")
        strip:SetSize(x + 12 + 64, 80)
        strip.home = {"CENTER", UIParent, "CENTER", 0, ns.forever and 124 or 65} -- the one gap in every place: above it scores, flags and the healer selection, below it your own spells
        ns.draggable(strip, function(point, left, top)
            strip.home = {point, UIParent, point, left, top}
            strip:ClearAllPoints()
            strip:SetPoint(unpack(strip.home))
        end)
        strip:HookScript("OnDragStop", function() ns.placeStrip(true) end)
        strip:RegisterEvent("PLAYER_REGEN_DISABLED")
        strip:SetScript("OnEvent", function() strip:Hide() end)
        strip:SetScript("OnHide", function()
            strip:Hide() -- the whole interface was hidden
            ns.setPreview(false)
            ns.refreshSettings()
        end)
    end
    ns.freeMiddle()
    strip:Show()
    ns.setPreview(true)
    ns.refreshSettings()
end

-- After the reload: the card of the setup once more, everything ticked off by itself. It stays until it is used or closed, and
-- goes for a fight.
local CARD = 460
local card
local function sayReady()
    if card then
        card:Hide()
    end
    local done = CreateFrame("Frame", "SlideUICard", UIParent)
    card = done
    ns.box(done)
    done:SetFrameStrata("DIALOG")
    done:EnableMouse(true)
    done:SetSize(CARD, 414)
    table.insert(UISpecialFrames, "SlideUICard")
    ns.closeSign(ns.button(done, "", 26, 26, function() done:Hide() end)):SetPoint("TOPRIGHT", -10, -10)
    local go = CreateFrame("Button", nil, done)
    ns.shine(go, 170, 46)
    go:SetPoint("BOTTOM", 93, 62)
    go.label:SetText("Done")
    go:SetScript("OnClick", function() done:Hide() end)
    -- Only for whoever is curious: nothing is left to do.
    local look = ns.button(done, "Preview", 170, 46, function()
        done:Hide()
        ns.showPreview()
    end)
    look:SetPoint("BOTTOM", -93, 62)
    look.label:SetPoint("CENTER", 13, 0)
    ns.sign(look, "eye", 20, "soft"):SetPoint("RIGHT", look.label, "LEFT", -7, 0)
    ns.brandName(done, 80):SetPoint("TOP", 0, -34)
    local line = ns.text(done, 16, "soft")
    line:SetPoint("CENTER", done, "TOP", 12, -150)
    line:SetText("All set, " .. nameOfPlayer())
    ns.sign(done, "check", 20, "lightblue"):SetPoint("RIGHT", line, "LEFT", -5, 0)

    local ticks = {}
    for _, one in ipairs({{"Layout", true, "blocks"}, {"Settings", true, "all_general"}, {"Zygor", ZGV, addon = "ZygorGuidesViewer"}, {"BigWigs", ns.forever and BigWigsLoader, addon = "BigWigs"}}) do
        if one[2] then
            local tile = newTile(done)
            local art = one.addon and (C_AddOns.GetAddOnMetadata(one.addon, "IconTexture") or C_AddOns.GetAddOnMetadata(one.addon .. "Forever", "IconTexture"))
            if art then
                tile.sign:SetTexture(art)
                tile.sign:SetTexCoord(0, 1, 0, 1)
                tile.sign:SetVertexColor(1, 1, 1)
                tile.sign:SetSize(44, 44)
            else
                ns.setSign(tile.sign, one[3] or "others")
            end
            tile.label:SetText(one[1])
            ticks[#ticks + 1] = tile
        end
    end
    for i, tile in ipairs(ticks) do
        tile:SetPoint("TOP", (i - (#ticks + 1) / 2) * 96, -196)
    end
    local hint = ns.text(done, 12, "soft")
    hint:SetPoint("BOTTOM", 11, 14)
    hint:SetText("/slide")
    ns.sign(done, "game", 16, "soft"):SetPoint("RIGHT", hint, "LEFT", -6, 0)

    local since = 0
    local function draw()
        done:SetAlpha(way(since, 0, 0.35))
        done:SetPoint("TOP", 0, -130 - 18 * (1 - way(since, 0, 0.6)))
        for i, tick in ipairs(ticks) do
            tick:SetAlpha(way(since, 0.45 + i * 0.22, 0.3))
        end
    end
    done:SetScript("OnUpdate", function(_, passed)
        since = since + math.min(passed, 0.05) -- the first pictures after a reload take long
        draw()
    end)
    done:RegisterEvent("PLAYER_REGEN_DISABLED")
    done:SetScript("OnEvent", function() done:Hide() end)
    draw()
    PlaySound(SOUNDKIT.UI_WORLDQUEST_COMPLETE)
end

local function clashing(name)
    local any = false
    for _, key in ipairs(CLASHES[name]) do
        any = any or ns.isOn(key)
        if not ns.isOn(key) and not FOUND[name] then
            return false
        end
    end
    return any or not FOUND[name]
end

local function isBoth(name, key)
    local both = ((SlideUIProfiles.setUp or {})[UnitGUID("player")] or {}).both
    both = both and both[name]
    return both == true or type(both) == "table" and both[key] == true
end

-- The modules that make room for an addon, those this character has. every: also those that are off or run beside a found one.
local function partsOf(name, every)
    local parts = {}
    for _, key in ipairs(GIVES[name] or CLASHES[name] or {}) do
        if byKey[key] and not absent[key] and (every or not FOUND[name] or (ns.isOn(key) or given[key]) and not isBoth(name, key)) then
            parts[#parts + 1] = key
        end
    end
    return parts
end

local function isEnabled(name)
    return C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) > 0
end

-- What was given to an addon: on this character, else on all. {key, ...}
local function givenTo(name)
    local mine = (SlideUIProfiles.setUp or {})[UnitGUID("player")]
    return mine and (mine.theirs or {})[name] or (SlideUIProfiles.theirs or {})[name]
end

-- A module stays off only as long as the addon that has its work is on. Without that addon ours is there again by itself, and
-- the switch in the profile, which other characters use too, is never touched.
function findGiven()
    for name in pairs(FOUND) do
        FOUND[name], CLASHES[name] = nil, nil
    end
    for name, parts in pairs(SlideUIProfiles and SlideUIProfiles.found or {}) do
        if FOUND[name] or not CLASHES[name] then
            FOUND[name], CLASHES[name] = true, parts
        end
    end
    wipe(given)
    for name in pairs(CLASHES) do
        for _, key in ipairs(givenTo(name) or {}) do
            if isEnabled(name) then
                given[key] = true
            end
        end
    end
end

-- What this character has on and does not need. asked: those it was asked about already, so one can be switched on again.
local function clashes(asked)
    local me, list = UnitGUID("player"), {}
    for name in pairs(CLASHES) do
        if name ~= "SharedMediaAdditionalFonts" and not FOUND[name] and not asked[name] and C_AddOns.GetAddOnEnableState(name, me) > 0 and clashing(name) then
            list[#list + 1] = name
        end
    end
    local fonts = not asked.SharedMediaAdditionalFonts and C_AddOns.GetAddOnEnableState("SharedMediaAdditionalFonts", me) > 0
    for _, user in ipairs(FONT_USERS) do
        fonts = fonts and (C_AddOns.GetAddOnEnableState(user, me) == 0 or tContains(list, user))
    end
    if fonts then
        list[#list + 1] = "SharedMediaAdditionalFonts"
    end
    return list
end

-- Everything else that is on: this one addon is meant to be the whole interface.
-- Those it leaves the work to are offered even when they are off, and chosen from the start. Clique has the clicks of years in it.
local function warnsOfBosses(name)
    return name:find("^BigWigs") or name:find("^LittleWigs") or name:find("^DBM")
end

local function partner(name)
    return name:find("^Zygor") or name == "Clique" or warnsOfBosses(name)
end

-- DBM and BigWigs do the same, so only one comes on by itself: the one kept before, else the one that is on, else BigWigs.
local function isPartnerOn(name)
    if not warnsOfBosses(name) then
        return partner(name)
    end
    local kept, on, there = {}, {}, {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local other = C_AddOns.GetAddOnName(i)
        if warnsOfBosses(other) then
            local dbm = other:find("^DBM") ~= nil
            there[dbm] = true
            kept[dbm] = kept[dbm] or (SlideUIProfiles.kept or {})[other]
            on[dbm] = on[dbm] or C_AddOns.GetAddOnEnableState(other, UnitGUID("player")) > 0
        end
    end
    local dbm = name:find("^DBM") ~= nil
    for _, has in ipairs({kept, on}) do
        if has[dbm] or has[not dbm] then
            return has[dbm]
        end
    end
    return not dbm or not there[false]
end

local OURS = {SlideUI = true, SlideBuilds = true, SlideReplay = true}
function ns.isOurs(name)
    return OURS[name] or ns.FORMER.addons[name] ~= nil
end

-- again: also those that are off already, to choose anew.
local function others(again)
    local me, list = UnitGUID("player"), {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnName(i)
        if not OURS[name] and not ns.FORMER.addons[name] and not name:find("^Blizzard_") and (again or partner(name) or C_AddOns.GetAddOnEnableState(name, me) > 0) then
            list[#list + 1] = name
        end
    end
    return list
end

-- Kept before: on this character, or else on another one. The game is not asked about others: it calls every addon of a deleted
-- character on.
local function stays(name, before)
    local kept = SlideUIProfiles.kept
    if before and before.asked[name] then
        return before.yes and C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) > 0
    end
    return kept ~= nil and kept[name] == true
end

-- What nothing of ours replaces stays on by itself, unless it was sent away once, on whatever character.
local function wasSentAway(name)
    if (SlideUIProfiles.everywhere or {})[name] then
        return true
    end
    for _, one in pairs(SlideUIProfiles.setUp or {}) do
        if one.asked and one.asked[name] and not (SlideUIProfiles.kept or {})[name] then
            return true
        end
    end
    return false
end

local function partNames(parts)
    local names = {}
    for i, key in ipairs(parts) do
        names[i] = byKey[key].name
    end
    return #names > 2 and names[1] .. " and " .. #names - 1 .. " more" or table.concat(names, ", ")
end

-- As you know them: title and icon, with what is only a part of another one (Capping_Options) under that. What does the same as
-- we do, or can't run without such an addon: same says what that is, parts are the modules that go off if it stays. strange: on,
-- and nothing of ours does its work. all: as if every module were on.
local function shown(list, all, before)
    local me, there, groups, entries = UnitGUID("player"), {}, {}, {}
    for _, name in ipairs(list) do
        there[name] = true
    end
    local function home(name)
        if there[HALVES[name]] then
            return HALVES[name]
        end
        local best = name
        for other in pairs(there) do
            if #other < #best and name:sub(1, #other) == other then
                best = other
            end
        end
        if best == name and C_AddOns.IsAddOnLoadOnDemand(name) then
            for _, other in ipairs({C_AddOns.GetAddOnDependencies(name)}) do
                if there[other] and other ~= name then
                    return other
                end
            end
        end
        return best
    end
    local function clash(name, entry, seen)
        if seen[name] then
            return
        end
        seen[name] = true
        if name ~= "SharedMediaAdditionalFonts" and CLASHES[name] and (all or clashing(name) or givenTo(name)) then
            entry.parts = entry.parts or {}
            for _, key in ipairs(partsOf(name, all or before)) do
                if not tContains(entry.parts, key) then
                    table.insert(entry.parts, key)
                end
            end
        end
        for _, other in ipairs({C_AddOns.GetAddOnDependencies(name)}) do
            clash(other, entry, seen)
        end
    end
    for _, name in ipairs(list) do
        local main = home(name)
        local entry = groups[main]
        if not entry then
            local title = (C_AddOns.GetAddOnMetadata(main, "Title") or main):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
                :gsub("|[TA].-|[ta]", ""):gsub("^%W+", "")
            title = strtrim(title)
            entry = {title ~= "" and title or main, C_AddOns.GetAddOnMetadata(main, "IconTexture") or "Interface\\Icons\\INV_Misc_Gear_01",
                all = {}, on = false,
                keep = (isPartnerOn(main) or stays(main, before)) and true or nil}
            groups[main], entries[#entries + 1] = entry, entry
        end
        table.insert(entry.all, name)
        clash(name, entry, {})
        entry.on = entry.on or C_AddOns.GetAddOnEnableState(name, me) > 0
    end
    for main, entry in pairs(groups) do
        if entry.parts then
            entry.same = #entry.parts > 0 and partNames(entry.parts) or "works beside Slide UI"
            local kept = givenTo(main)
            if #entry.parts > 0 then
                entry.keep = (kept and #kept > 0 or not kept and not before and stays(main)) and true or nil
            end
        end
        entry.strange = entry.on and not entry.same and not (partner(main) and entry.keep) and entry.all[1] ~= "SharedMediaAdditionalFonts"
        if entry.strange and not partner(main) and not (before and before.asked[main]) and not wasSentAway(main) then
            entry.keep = true
        end
    end
    table.sort(entries, function(a, b) return a[1]:lower() < b[1]:lower() end)
    return entries
end

-- What goes off by this answer, and what stays, together with everything it needs to run.
local function chosen(entries)
    local keep, off, kept = {}, {}, {}
    local function need(name)
        if keep[name] then
            return
        end
        keep[name] = true
        for _, other in ipairs({C_AddOns.GetAddOnDependencies(name)}) do
            need(other)
        end
    end
    for _, entry in ipairs(entries) do
        for _, name in ipairs(entry.keep and entry.all or {}) do
            need(name)
            if tContains(FONT_USERS, name) and (isEnabled("SharedMediaAdditionalFonts") or (ns.saved.addonsOff or {}).SharedMediaAdditionalFonts) then
                need("SharedMediaAdditionalFonts")
            end
        end
    end
    for _, entry in ipairs(entries) do
        for _, name in ipairs(entry.all) do
            table.insert(keep[name] and kept or off, name)
        end
    end
    return off, kept
end

local function facts(entries, settled)
    local count = 0
    for _, entry in ipairs(entries) do
        count = count + (entry.on and not entry.keep and 1 or 0)
    end
    local width, height = GetPhysicalScreenSize()
    return {
        addonFact(count),
        {"blocks", "Layout", "bars and frames"},
        settled and {"all_general", "Settings", "as on your others"} or {"all_screen", ("%d x %d"):format(width, height), "fits your screen"},
    }
end

-- Each character has a list of addons and a layout of its own, everything else is the same for all.
local function setUpOf(me)
    SlideUIProfiles.setUp = SlideUIProfiles.setUp or {}
    local mine = SlideUIProfiles.setUp[me] or {asked = {}, looks = {}}
    SlideUIProfiles.setUp[me] = mine
    return mine
end

-- Switched on by hand: from now on it is ours again, whoever has it.
function takeBack(key)
    local mine = setUpOf(UnitGUID("player"))
    mine.picked = mine.picked or {}
    mine.picked[key] = true
    for name in pairs(YIELDS) do
        if tContains(CLASHES[name], key) then
            mine.asked[name] = nil
        end
    end
    if not given[key] then
        return
    end
    mine.theirs = mine.theirs or {}
    for name in pairs(CLASHES) do
        local parts = givenTo(name)
        if parts and tContains(parts, key) then
            local rest = {}
            for _, other in ipairs(parts) do
                rest[#rest + 1] = other ~= key and other or nil
            end
            mine.theirs[name] = rest
        end
    end
    findGiven()
end

-- Before the first change: which addons were on for this character. Also those we leave alone, as another character may change them
-- for all. What is off because of that already is left out. touched: what we change, with its state on all characters (0 none,
-- 1 some, 2 all).
local function noteAddons(names, everywhere)
    local all, me = SlideUIProfiles, UnitGUID("player")
    local before = all.addonsBefore or {touched = {}}
    all.addonsBefore = before
    if not before[me] then
        before[me] = {}
        for i = 1, C_AddOns.GetNumAddOns() do
            local name = C_AddOns.GetAddOnName(i)
            if not name:find("^Blizzard_") and not (all.everywhere or {})[name] then
                before[me][name] = before.touched[name] ~= 0 and C_AddOns.GetAddOnEnableState(name, me) > 0
            end
        end
    end
    for _, name in ipairs(names) do
        before.touched[name] = before.touched[name] or everywhere and C_AddOns.GetAddOnEnableState(name) or false
    end
end

-- These go off, those stay and get the modules that do the same.
local function switchOver(list, kept, everywhere)
    local all = SlideUIProfiles
    local mine = setUpOf(UnitGUID("player"))
    ns.saved.addonsOff, all.kept = ns.saved.addonsOff or {}, all.kept or {}
    mine.theirs, all.theirs, mine.picked = mine.theirs or {}, all.theirs or {}, nil
    for _, name in ipairs(list) do
        mine.asked[name], all.kept[name] = true, nil
        if everywhere then
            all.theirs[name] = nil
        end
        mine.theirs[name] = all.theirs[name] and {} or nil
        if C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) > 0 then -- else it stays off when everything comes back
            ns.saved.addonsOff[name] = true
            switchAddon(name, false)
        end
    end
    for _, name in ipairs(kept) do
        mine.asked[name], ns.saved.addonsOff[name], all.kept[name] = true, nil, true
        if CLASHES[name] then
            mine.theirs[name] = partsOf(name)
            all.theirs[name] = everywhere and partsOf(name) or all.theirs[name]
        end
        if all.everywhere then
            all.everywhere[name] = nil
        end
        if C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) == 0 then
            switchAddon(name, true)
        end
        if everywhere then
            C_AddOns.EnableAddOn(name) -- without a character: for all
        end
    end
    findGiven()
end

local function prepare(list, look, everywhere, kept)
    local all = SlideUIProfiles
    local mine = setUpOf(UnitGUID("player"))
    noteAddons(list, everywhere)
    noteAddons(kept or {}, everywhere)
    mine.yes, mine.no = true, nil
    if look then
        mine.looks[ns.lookSlot()] = "wanted"
        ns.takeLook()
        all.metersWait = all.metersWait or {}
        all.metersWait[UnitGUID("player")] = true
    end
    switchOver(list, kept or {}, everywhere)
    if everywhere then
        all.everywhere = all.everywhere or {}
        C_AddOns.EnableAddOn("SlideUI")
        for name in pairs(CLASHES) do
            if C_AddOns.GetAddOnEnableState(name) > 0 and not FOUND[name] and clashing(name) and not tContains(kept or {}, name)
                    and (name ~= "SharedMediaAdditionalFonts" or tContains(list, name)) then
                all.everywhere[name] = true
            end
        end
        for _, name in ipairs(list) do
            all.everywhere[name] = all.everywhere[name] or ns.saved.addonsOff[name] or C_AddOns.GetAddOnEnableState(name) > 0 or nil
        end
        for name in pairs(all.everywhere) do
            C_AddOns.DisableAddOn(name)
        end
    end
    C_AddOns.SaveAddOns() -- else the game forgets it at the reload
end

-- What the game keeps for each character by itself and the layout counts on: its bars are on and the chat has its tabs. Beside
-- plain rows the fourth and fifth bar only stay for who had them on, or has something on them. The game shows it after a reload.
local SIDES = {[3] = "MultiBarRight", [4] = "MultiBarLeft"}
local THIRD = {three = true, mouse = true, classic = true}
local function barsFor(toggles, before)
    local shape = ns.barShape() or SlideUIProfiles.bars or "three"
    toggles[1] = true
    if shape ~= "own" then
        toggles[2] = THIRD[shape] or false
    end
    for i, name in pairs(SIDES) do
        toggles[i] = shape == "mouse" or shape == "classic" or shape == "sides" or shape == "modern" and i == 3 or toggles[i] and (before[i] or not ns.barBare(name)) or false
    end
    return toggles
end
local function fitCharacter()
    local toggles = {GetActionBarToggles()}
    local before = SlideUIProfiles.barsBefore or {}
    SlideUIProfiles.barsBefore = before
    before[UnitGUID("player")] = before[UnitGUID("player")] or CopyTable(toggles)
    SetActionBarToggles(unpack(barsFor(toggles, before[UnitGUID("player")])))
    local mine = setUpOf(UnitGUID("player"))
    mine.fit, mine.icons = true, nil
    ns.fitChat()
end

-- The game's own cooldown icons in the middle of the screen, kept for each character. Once, and yours if you want them later.
-- Only after the reload: ForeverAuras switches them on again as long as it runs, and it does until then.
local function clearIcons()
    local mine = setUpOf(UnitGUID("player"))
    if mine.yes and not mine.icons and not C_AddOns.IsAddOnLoaded("ForeverAuras") then
        if C_CVar.GetCVar("cooldownViewerEnabled") == "1" then
            ns.tell("The game's Cooldown Manager is off now", "Switch it on again in the game's options under " .. (ADVANCED_OPTIONS_LABEL or "Gameplay Enhancements") .. ".")
        end
        ns.setCVar("setup", "cooldownViewerEnabled", "0")
        mine.icons = true
    end
end

local function arrived()
    local toggles, shape = {GetActionBarToggles()}, ns.barShape()
    return ns.hasLook() and toggles[1] and (toggles[2] or not THIRD[shape])
        and (shape ~= "modern" or toggles[3]) and (shape ~= "mouse" and shape ~= "classic" and shape ~= "sides" or toggles[3] and toggles[4])
end

-- Returns whether they were other ones.
local function freeCharacter()
    local before, changed = (SlideUIProfiles.barsBefore or {})[UnitGUID("player")], false
    if before then
        for i, on in ipairs({GetActionBarToggles()}) do
            changed = changed or (on and true or false) ~= (before[i] and true or false)
        end
        SetActionBarToggles(unpack(before))
        SlideUIProfiles.barsBefore[UnitGUID("player")] = nil
    end
    return changed
end

-- What tells you to press something in a fight, as it is from the start. calls and procs are modules, the rest are settings.
local HELP = {
    calls = true, procs = true, setup = true, defend = true,
    kick = false, peel = false, tranq = false, cleanse = false, lastStand = false, stillReady = false, opening = false,
    platesKick = false, enemiesKick = false, targetKick = false, focusKick = false,
}
local function helpWith(other)
    return setmetatable(other, {__index = HELP})
end
-- kick and peel have places of their own, everything else shares one and shows one icon at a time.
local HELPS = {
    none = helpWith({calls = false, procs = false}), main = HELP,
    more = helpWith({kick = true, peel = true, tranq = true, cleanse = true, lastStand = true, stillReady = true, opening = true,
        platesKick = true, enemiesKick = true, targetKick = true, focusKick = true}),
}
local function helpNow()
    local now = {}
    for key in pairs(HELP) do
        now[key] = ns.saved[key]
        if byKey[key] then
            now[key] = ns.saved.modules[key]
            if now[key] == nil then
                now[key] = byKey[key].default ~= false or next(ns.saved.modules) == nil
            end
        end
    end
    return now
end
local function isHelp(now, one)
    for key in pairs(HELP) do
        if now[key] ~= one[key] then
            return false
        end
    end
    return true
end
local function setHelp(one)
    local now = helpNow()
    for key in pairs(HELP) do
        if not byKey[key] then
            ns.saved[key] = one[key] or false -- your own from an older version may lack one
        elseif now[key] ~= one[key] or ns.saved.modules[key] == nil then
            ns.setOn(key, one[key])
        end
    end
end
local helpChosen -- in the window, for ns.everything after it

-- How much you see while nothing happens. What only shows under the mouse has a switch on its own page, one of these sets them all.
local VIEW = {"fadeWhen", "barKeys", "petBarFight", "fadeMultiBarRight", "fadeMultiBarLeft", "everydayCorners", "mapTools", "mapZone", "mapCoords", "chatTabs", "chatFades"}
local LESS = {"fadeTo", "fadeBars", "fadeFrames", "fadeMap", "fadeBuffs", "fadeMeter"} -- only counts while something fades
local SEEN = {
    all = {barKeys = "always", petBarFight = 1, mapTools = "always", mapZone = "always", mapCoords = "always", chatTabs = true, chatFades = false},
    balanced = {},
    few = {fadeWhen = "rest", barKeys = "hover",
        fadeTo = 0.25, fadeBars = true, fadeFrames = true, fadeMap = true, fadeBuffs = true, fadeMeter = true},
}
local function viewOf(value)
    local one = {}
    for _, key in ipairs(VIEW) do
        one[key] = SEEN[value][key]
        if one[key] == nil then
            one[key] = ns.DEFAULTS[key]
        end
        -- Blocks have no bar to spare.
        if (ns.lacks or {})[key] or key:find("fadeMultiBar") and ns.isOn("blocks") then
            one[key] = nil
        end
    end
    for _, key in ipairs(LESS) do
        one[key] = SEEN[value][key]
    end
    return one
end
function ns.viewNow()
    for value in pairs(SEEN) do
        local fits = true
        for key, wanted in pairs(viewOf(value)) do
            fits = fits and ns.saved[key] == wanted
        end
        if fits then
            return value
        end
    end
    return "own"
end
-- What was set by hand is kept and can be chosen again. before: what it was, if something else has changed since.
function ns.setView(value, before)
    before = before or ns.viewNow()
    if value == "own" and (before == "own" or not ns.saved.ownView) then
        return
    end
    if before == "own" then
        local mine = {}
        for _, keys in ipairs({VIEW, LESS}) do
            for _, key in ipairs(keys) do
                mine[key] = ns.saved[key]
            end
        end
        ns.saved.ownView = mine
    end
    for key, wanted in pairs(value == "own" and ns.saved.ownView or viewOf(value)) do
        -- The same answer again: a bar you hid in this order of the bars stays hidden.
        if before ~= value or wanted ~= 1 or not key:find("fadeMultiBar") then
            ns.saved[key] = wanted
        end
    end
    if value == "all" and before ~= "all" and ns.isOn("blocks") then -- nothing hides, the last block neither
        ns.saved.fadeMultiBarLeft, ns.saved.fadeMultiBarRight = 1, 1
    end
end

-- Everything for arenas at once, the old addons make room. Off again: all as before. Counts after a reload.
function ns.everything(on, everywhere, entries)
    local shape = ns.barShape() or SlideUIProfiles.bars or "three"
    local blocks = shape == "mouse" or shape == "own" and ns.isOn("blocks")
    ns.setTesting(false)
    for _, module in ipairs(ns.modules()) do
        if module.default == false then
            ns.setOn(module.key, on and not module.later and (module.key ~= "blocks" or blocks))
        end
    end
    if on and helpChosen then
        setHelp(helpChosen)
    end
    if on then
        local list, kept = clashes({}), nil
        if entries then
            list, kept = chosen(entries)
        end
        prepare(list, not ns.hasLook(), everywhere, kept)
        fitCharacter()
        ns.fitOthers(true)
        SlideUIProfiles.ready = true
    else
        ns.oldAddonsBack()
        ns.leaveLook()
        ns.freeOthers()
        freeCharacter()
        SlideUIProfiles.setUp, SlideUIProfiles.theirs, SlideUIProfiles.found = nil, nil, nil
        findGiven()
    end
end

local OWN = "Stays the way you have set it."
local function newOption(kind, value, label, words)
    return {label, words, value == "own" and ownScene or ns.scenes[kind](value), value = value}
end
local BAR_SHAPES = {
    newOption("bars", "classic", "Standard", "As in the game itself: three rows, and two at the right edge."),
    newOption("bars", "mouse", "12-button mouse", "Blocks for the side buttons. The last one shows under the mouse."),
}
-- Only for whoever has them already.
local FORMER_BARS = {
    three = newOption("bars", "three", "Three rows", "Twelve buttons in each row."),
    modern = newOption("bars", "modern", "Two rows and one", "Two rows, and one at the right edge that appears under the mouse."),
    sides = newOption("bars", "sides", "Two rows and two", "Two rows, and two at the right edge that appear under the mouse."),
    two = newOption("bars", "two", "Two rows", "Twelve buttons in each row."),
}
local MY_BARS = newOption("bars", "own", "My own", OWN)
ns.VIEWS = {
    newOption("much", "all", "Show all", "Everything is always there. Nothing fades or hides."),
    newOption("much", "balanced", "Balanced", "Map buttons and chat tabs show under the mouse. Old chat lines fade."),
    newOption("much", "few", "Minimal", "Out of combat, most of it fades until you point at it."),
    newOption("much", "own", "My own", OWN),
}
local MUCH = {
    newOption("help", "none", "No alerts", "No icons. You still see casts, crowd control and cooldowns."),
    newOption("help", "main", "Important alerts", "An icon shows when it is time for a proc, a defensive or your crowd control."),
    newOption("help", "more", "All alerts", "Also when to kick, dispel or use your trinket."),
}
local MY_HELP = newOption("help", "own", "My own", OWN)
local function placeOf(list, value)
    for i, one in ipairs(list) do
        if one.value == value then
            return i
        end
    end
end

local function barChoices()
    local shape, bars = ns.barShape(), {unpack(BAR_SHAPES)}
    local at = shape or SlideUIProfiles.bars or "classic" -- what most know, and every bar you may have something on is there
    if shape == "own" or ns.keptBars() then
        bars[#bars + 1] = MY_BARS
    end
    bars[#bars + 1] = FORMER_BARS[at]
    return bars, at, shape
end
-- The same on the page of the bars, for whoever only wants to change that.
function ns.barOrders(on)
    local bars = barChoices()
    if not tContains(bars, MY_BARS) then
        bars[#bars + 1] = MY_BARS
    end
    local tiles = {}
    for i, one in ipairs(bars) do
        tiles[i] = {one.value, one[1], one[3]}
    end
    local now
    ns.kit.control(function() now = ns.barShape() end)
    ns.kit.pictures(on, "bars", "Order of the bars", "Bars you have moved by hand are kept as My own.", tiles, 58, nil, {
        now = function() return now end,
        can = function(value) return now ~= nil and (value ~= "own" or now == "own" or ns.keptBars()) end,
        set = function(value)
            if value == now then
                return
            end
            ns.ask({title = bars[placeOf(bars, value)][1], line = "The game needs a reload for it.", action = {"Reload", function()
                ns.setBarShape(value)
                fitCharacter()
                SlideUIProfiles.ready = "bars"
            end, reload = true}, other = {"Not now"}})
        end})
end

-- What a new player would really want in another way, everything else is on its page.
local function choices()
    local bars, at, shape = barChoices()
    helpChosen = nil
    local rows = {
        {key = "bars", title = "Action bars", list = bars, at = placeOf(bars, at), fresh = shape == nil, call = function(i) ns.setBarShape(bars[i].value, SlideUIStage.now().much) end},
    }
    local views, view = {unpack(ns.VIEWS)}, ns.viewNow()
    if view ~= "own" and not ns.saved.ownView then
        views[#views] = nil
    end
    -- After the bars, which would bring back what this hides.
    rows[2] = {key = "much", title = "How much you see", list = views, at = placeOf(views, view), fresh = true, call = function(i) ns.setView(views[i].value, view) end}
    if ns.forever then
        return rows
    end
    local help, much, now = "own", {unpack(MUCH)}, helpNow()
    for _, one in ipairs(MUCH) do
        help = isHelp(now, HELPS[one.value]) and one.value or help
    end
    if help == "own" or ns.saved.ownHelp then
        much[#much + 1] = MY_HELP
    end
    rows[3] = {key = "help", title = "Combat alerts", list = much, at = placeOf(much, help), fresh = true, call = function(i)
        if help == "own" then
            ns.saved.ownHelp = now
        end
        helpChosen = HELPS[much[i].value] or ns.saved.ownHelp
        setHelp(helpChosen)
    end}
    return rows
end

local EVERYWHERE = "For all my characters"
local BACK = "Can be reset at any time in the settings under About."
-- The setup needs a free place in edit mode for its layout. Without one it says that first, and comes back by itself once
-- edit mode is closed and there is one.
local waiting
local function askWithRoom(asks, again)
    if ns.lookFits() then
        ns.ask(asks)
        return
    end
    local mine = ns.ownLayouts()
    ns.ask({
        alone = true, title = "Edit Mode is full", line = "Slide UI needs one free place there for its layout.",
        list = mine, listName = "Choose which layouts stay",
        note = "Take the tick off a layout you no longer use. It is deleted for good, and the setup goes on. "
            .. "With all ticks on nothing is deleted: then make room in Edit Mode yourself.",
        action = {"Go on", function()
            for _, one in ipairs(mine) do
                if not one.keep then
                    ns.deleteLayout(one[1], one.kind)
                end
            end
            if ns.lookFits() then
                C_Timer.After(0.5, function() ns.setUp(again) end)
            else
                waiting = {again = again}
            end
        end}, other = asks.other,
    })
    if stage then
        stage.lay(true)
    end
end
EventRegistry:RegisterCallback("EditMode.Exit", function()
    local now = waiting
    if now and ns.lookFits() then
        waiting = nil
        C_Timer.After(0.5, function() ns.setUp(now.again) end)
    end
end, "SlideUISetUp")
-- The first login of a character. again: asked for with /slide setup.
function ns.setUp(again)
    if IsInInstance() or InCombatLockdown() then
        return -- asked at the next login instead
    end
    local me, all = UnitGUID("player"), SlideUIProfiles
    local told = all.ready
    if told then
        all.ready = nil
        if arrived() then
            if told ~= "bars" then
                sayReady()
            end
        elseif told ~= "again" then
            ns.ask({
                alone = true, title = "Almost there", line = "The game needs one more reload for the layout.",
                action = {"Reload", function()
                    ns.takeLook()
                    fitCharacter()
                    all.ready = "again"
                end, reload = true},
                other = {"Not now", function() end},
            })
            return
        else
            ns.tell("The layout is not on", "Press Esc, open Edit Mode and choose \"Slide UI\" at the top.")
        end
    end
    ns.saved.replaced = ns.saved.replaced or {}
    if not ns.saved.replaced["SlideReplay" .. me] and C_AddOns.GetAddOnEnableState("SlideReplay", me) > 0 then
        ns.saved.replaced["SlideReplay" .. me] = true
        switchAddon("SlideReplay", false) -- the same work twice, but whoever switches it on again keeps it
        C_AddOns.SaveAddOns()
    end
    local before = again and (all.setUp or {})[me]
    local whole = (ns.isOn("units") or given.units) and (ns.isOn("actionbars") or given.actionbars)
    if again and not whole or not ns.saved.welcomed and next(ns.saved.modules) == nil then
        ns.welcome(SlideUI_Open, again) -- just installed
        return
    end
    -- Asked for by hand it starts anew, but only an answer counts: closed again, everything stays as it was.
    local mine, slot = again and {asked = {}, looks = {}} or setUpOf(me), ns.lookSlot()
    -- Up to 0.7.0 closing it lost the note that this character is set up, and it was asked at every login. Its bars from before are
    -- only noted by a yes (fitCharacter).
    if whole and not again and not (mine.yes or mine.no) and (all.barsBefore or {})[me] and ns.hasLook() then
        mine.yes, mine.fit, mine.icons = true, true, true
        for _, one in ipairs(clashes({})) do
            mine.asked[one] = true
        end
    end
    ns.renameLayout()
    if whole then
        ns.nameLayout()
        if mine.yes and not mine.fit then -- set up without a click once, and that was not enough
            mine.fit = arrived() or nil
            if not mine.fit then
                mine.yes, mine.looks = nil, {}
            end
        end
    end
    local look = whole and mine.looks[slot] ~= true and not mine.no and not ns.hasLook()
    -- A character seen for the first time: all the others make room. Later askParts asks about what does the same.
    local fresh = whole and (again or not (mine.yes or mine.no))
    local list = fresh and others(again) or {}
    if mine.looks[slot] == "wanted" then
        mine.looks[slot] = true -- once more below if the reload was faster than the game, then never again
    end
    if not again and #list == 0 and (not look or mine.yes) and not (fresh and not arrived()) then
        if look then
            prepare(list, true) -- known already, so nothing to ask and nothing to reload
            mine.looks[slot] = true
        end
        return
    end
    local names = shown(list, nil, before)
    -- Chosen for all characters once, so there is nothing more to choose. A new one has every addon on, whatever the others have.
    local settled = not again and all.everywhere ~= nil
    for _, entry in ipairs(names) do
        for _, one in ipairs(entry.on and not entry.keep and entry.all or {}) do
            settled = settled and (all.everywhere[one] or C_AddOns.GetAddOnEnableState(one, me) == 0)
        end
    end
    local known -- somebody else of yours is set up already
    for who, one in pairs(not again and all.setUp or {}) do
        known = known or who ~= me and one.yes
    end
    askWithRoom({
        alone = true, title = ns.NAME, line = known and nameOfPlayer() .. " gets the same setup as your other characters" or "Welcome, " .. nameOfPlayer(),
        facts = not again and facts(names, settled) or nil,
        list = not settled and names or nil, listName = "Choose which addons stay on",
        option = not settled and {EVERYWHERE, true} or nil,
        choices = again and choices() or nil, steps = again and true or nil,
        note = BACK,
        action = {again and "Quick start" or "Start", function(everywhere)
            if again then
                all.setUp = all.setUp or {}
                all.setUp[me] = mine
            end
            local off, kept = chosen(names)
            for _, one in ipairs(settled and list or {}) do
                mine.asked[one] = true
            end
            prepare(off, look, everywhere, kept)
            fitCharacter()
            ns.fitOthers(true)
            all.ready = true
        end, reload = true},
        other = {"Not now", function()
            if again then
                return
            end
            for _, one in ipairs(list) do
                mine.asked[one] = C_AddOns.GetAddOnEnableState(one, me) > 0 or nil
            end
            mine.no = look or fresh or mine.no
        end},
    }, again)
end

-- The first login, or else the first /slide, of somebody who has nothing chosen yet. Only a button counts as an answer.
function ns.welcome(choose, again)
    local names = shown(others(again), true)
    askWithRoom({
        alone = true, title = ns.NAME, line = "Welcome, " .. nameOfPlayer(),
        list = names, listName = "Choose which addons stay on",
        option = {EVERYWHERE, true},
        choices = choices(), steps = true,
        note = BACK,
        action = {"Quick start", function(everywhere)
            ns.saved.welcomed = true
            if again then
                (SlideUIProfiles.setUp or {})[UnitGUID("player")] = nil
            end
            ns.everything(true, everywhere, names)
        end, reload = true},
        other = {"Only some parts", function()
            ns.saved.welcomed = true
            choose()
        end},
    }, again)
end

local present, told = {}, {} -- since the login: [found addon] = {[module] = true}, and what was asked about, [name] = {[module] = true}

-- With what is known by name in it: an addon that is one of those, belongs to one or needs one.
local function isKnown(name)
    if CLASHES[name] and not FOUND[name] then
        return true
    end
    for other in pairs(CLASHES) do
        if not FOUND[other] and isEnabled(other) and (name:find(other .. "_", 1, true) == 1 or tContains({C_AddOns.GetAddOnDependencies(name)}, other)) then
            return true
        end
    end
    return false
end

local function wasTold(name)
    for _, key in ipairs(partsOf(name)) do
        if not (told[name] or {})[key] then
            return false
        end
    end
    return true
end

-- WeakAuras shows whatever somebody builds with it.
local function found(name, key)
    if isKnown(name) or partner(name) or name:find("Auras$") or not isEnabled(name) or not ns.isOn(key) then
        return false
    end
    local all = SlideUIProfiles.found or {}
    SlideUIProfiles.found, all[name] = all, all[name] or {}
    FOUND[name], CLASHES[name] = true, all[name]
    if not tContains(all[name], key) then
        table.insert(all[name], key)
    end
    present[name] = present[name] or {}
    present[name][key] = true
    return true
end

-- Another addon and a module that do the same, both running: which of the two it should be. At login, outside of fights.
local function doubles(mine)
    local both, names, running = mine.both or {}, {}, {}
    for name in pairs(FOUND) do
        for key in pairs(both[name] or {}) do
            both[name][key] = ns.isOn(key) and isEnabled(name) or nil -- else the next time is a new question
        end
    end
    for name in pairs(CLASHES) do
        if FOUND[name] then
            local seen = false
            for _, key in ipairs(isEnabled(name) and partsOf(name) or {}) do
                seen = seen or ns.isOn(key) and (present[name] or {})[key]
            end
            if seen and not wasTold(name) then
                names[#names + 1] = name
            end
        elseif name ~= "SharedMediaAdditionalFonts" and #partsOf(name) > 0 and isEnabled(name) and clashing(name) then
            if not both[name] and not (YIELDS[name] and mine.asked[name]) and not wasTold(name) then
                names[#names + 1] = name
            end
        else
            both[name] = nil
        end
    end
    -- Two of them for the same module are one question.
    local rows = {}
    for _, entry in ipairs(shown(names)) do
        local runs, row = false, {entries = {entry}, parts = CopyTable(entry.parts)}
        for _, name in ipairs(entry.all) do
            runs = runs or C_AddOns.IsAddOnLoaded(name)
        end
        for i = #rows, 1, -1 do
            local meets = false
            for _, key in ipairs(row.parts) do
                meets = meets or tContains(rows[i].parts, key)
            end
            if runs and meets then
                local other = table.remove(rows, i)
                for _, key in ipairs(row.parts) do
                    if not tContains(other.parts, key) then
                        table.insert(other.parts, key)
                    end
                end
                tAppendAll(other.entries, row.entries)
                row = other
            end
        end
        if runs then
            rows[#rows + 1] = row
        end
    end
    return rows
end

local function iconScene(texture, cut)
    return function(parent)
        local scene = CreateFrame("Frame", nil, parent)
        scene:SetSize(24, 24)
        scene:SetPoint("CENTER")
        local icon = scene:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture(texture)
        icon:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
        function scene.play() end
        return scene
    end
end
local ourIcon = iconScene("Interface\\AddOns\\SlideUI\\icon", 0)

local looked = {} -- since the login: [alone, party or raid] = true

-- Everything on the screen once: at the login, and when the first group and the first raid come together.
local function lookAround()
    local kind = IsInRaid() and "raid" or IsInGroup() and "party" or "alone"
    if looked[kind] or not UIParent:IsVisible() then
        return
    end
    looked[kind] = true
    for name, parts in pairs(ns.foundParts()) do
        for _, module in ipairs(modules) do
            if parts[module.key] then
                found(name, module.key)
            end
        end
    end
end

-- What was switched on by hand last is what is wanted: the module, else the addon that came later. Returns false if it has to wait.
local function askParts()
    if InCombatLockdown() or IsInInstance() or ns.watching() or card and card:IsShown() or ns.isShowing() then
        return false
    end
    if stage and stage:IsShown() then
        return stage.asks.alone -- the setup, which asks about them too
    end
    local mine = setUpOf(UnitGUID("player"))
    local whole = ns.isOn("units") and ns.isOn("actionbars")
    if whole and not (mine.yes or mine.no) or not ns.saved.welcomed and next(ns.saved.modules) == nil then
        return true
    end
    lookAround()
    local rows, choices = doubles(mine), {}
    if #rows == 0 then
        mine.picked = next(FOUND) and mine.picked or nil -- a found one may still come up later
        return true
    end
    for i, row in ipairs(rows) do
        local titles = {}
        for n, entry in ipairs(row.entries) do
            titles[n] = entry[1]
            for _, name in ipairs(entry.all) do
                told[name] = told[name] or {}
                for _, key in ipairs(entry.parts) do
                    told[name][key] = true
                end
            end
        end
        for _, key in ipairs(row.parts) do
            row.ours = row.ours or (mine.picked or {})[key]
        end
        choices[i] = {
            title = partNames(row.parts), flat = true, fresh = true, at = row.ours and 1 or 2,
            list = {
                {ns.NAME, #titles > 1 and "The other addons go off." or "The other addon goes off.", ourIcon},
                {listed(titles), #row.parts > 1 and "These parts of Slide UI go off." or "This part of Slide UI goes off.", iconScene(row.entries[1][2], 0.08)},
            },
            call = function(at) row.ours = at == 1 end,
        }
    end
    ns.ask({
        back = true, title = "Which one?", line = #rows > 1 and "These do the same. Pick one of each." or "Both do the same. Pick one.",
        choices = choices, option = {EVERYWHERE, true},
        note = "You can change it later: switch the part on again in the settings, or the addon off.",
        action = {"Reload to apply", function(everywhere)
            local off, kept = {}, {}
            for _, row in ipairs(rows) do
                for _, entry in ipairs(row.entries) do
                    tAppendAll(row.ours and off or kept, entry.all)
                end
            end
            noteAddons(off, everywhere)
            noteAddons(everywhere and kept or {}, everywhere)
            switchOver(off, kept, everywhere)
            if everywhere then
                SlideUIProfiles.everywhere = SlideUIProfiles.everywhere or {}
                for _, name in ipairs(off) do
                    SlideUIProfiles.everywhere[name] = true
                    C_AddOns.DisableAddOn(name)
                end
            end
            C_AddOns.SaveAddOns()
        end, reload = true},
        other = {"Keep both", function()
            mine.both, mine.picked = mine.both or {}, nil
            for _, row in ipairs(rows) do
                for _, entry in ipairs(row.entries) do
                    for _, name in ipairs(entry.all) do
                        if FOUND[name] then
                            mine.both[name] = mine.both[name] or {}
                            for _, key in ipairs(entry.parts) do
                                mine.both[name][key] = true
                            end
                        else
                            mine.both[name] = true
                        end
                    end
                end
            end
        end},
    })
    return true
end

local ticker
function ns.askParts()
    if ticker or askParts() then
        return
    end
    ticker = ns.every(2, function()
        if askParts() then
            ticker:Cancel()
            ticker = nil
        end
    end)
end

local function tell(name, key)
    if found(name, key) then
        ns.askParts()
    end
end

local GATHER = 5 -- seconds until everybody has a frame
local groups = CreateFrame("Frame")
groups:SetScript("OnEvent", function()
    local kind = IsInRaid() and "raid" or IsInGroup() and "party"
    if kind and not looked[kind] and not groups.waiting then
        groups.waiting = true
        C_Timer.After(GATHER, function()
            groups.waiting = false
            ns.askParts()
        end)
    end
end)

local specs = CreateFrame("Frame")
specs:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
specs:SetScript("OnEvent", function()
    C_Timer.After(3, function() ns.setUp() end)
end)

-- SkillCapped greets a new character by putting the whole interface into a frame nobody sees, this window with it. As long as
-- ours is or will be asked, the interface goes back to where it was and the greeting away. It comes again at the next login
-- if SkillCapped is still on then.
function ns.makeRoom()
    local parent = UIParent:GetParent()
    if not parent or parent:IsVisible() or not SkillCappedTutorial or InCombatLockdown() then
        return
    end
    SkillCappedTutorial:UnregisterAllEvents()
    SkillCappedTutorial:Hide()
    UIParent:SetParent(nil)
    Minimap:Show()
    if SettingsPanel and SettingsPanel:GetParent() == parent then
        SettingsPanel:SetParent(UIParent)
    end
end

-- A new character sees nothing but the world until it is asked. Its intro is skipped.
local function greet()
    local mine = setUpOf(UnitGUID("player"))
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    wipe(present) wipe(told) wipe(looked)
    groups:RegisterEvent("GROUP_ROSTER_UPDATE")
    local covered = not mine.yes and not mine.no and not IsInInstance()
    local ticks, due, ticker = 0, false, nil
    if covered then
        UIParent:SetAlpha(0)
    end
    local function ask()
        due = false
        xpcall(ns.setUp, geterrorhandler())
        ns.askParts()
        if covered then
            covered = false
            UIParent:SetAlpha(1)
        end
    end
    ticker = ns.every(0.1, function()
        ticks = ticks + 1
        local open = stage and stage:IsShown()
        if covered or open then
            ns.makeRoom()
        end
        if ns.watching() then
            if open then
                stage:Hide()
                due = true
            end
            if covered and ticks % 10 == 0 then
                pcall(ns.skipFilm) -- if the game refuses, the question waits for the end
            end
        elseif due then
            ask()
        elseif ticks > 600 and not open then
            ticker:Cancel()
        end
    end)
    C_Timer.After(3, function() -- the layouts are not there before
        if ns.watching() then
            due = true
        else
            ask()
        end
    end)
end

function ns.startModules()
    ns.adoptReplay()
    clearIcons()
    greet()
    for _, module in ipairs(ns.modules()) do
        if module.start and ns.isOn(module.key) then
            started[module.key] = true
            xpcall(module.start, geterrorhandler()) -- a broken module must not take the others with it
        else
            ns.restoreCVars(module.key)
            if module.stop then
                module.stop()
            end
        end
    end
    if started.plates then
        ns.watchPlates(tell)
    end
    if started.bags then
        ns.watchBags(tell)
    end
end

function ns.needsReload()
    if ns.listsChanged or ns.newHeights() or ns.lookUsed[1] ~= ns.saved.font or ns.lookUsed[2] ~= ns.saved.barLook then
        return true
    end
    for _, module in ipairs(ns.modules()) do
        if module.start and ns.isOn(module.key) ~= (started[module.key] == true) then
            return true
        end
    end
    return false
end

-- Makes the game treat the open world like an arena, so modules can be tried on a training dummy.
local FORCED = {"addonCombatRestrictionsForced", "addonPvPMatchRestrictionsForced"}
local TEST_SECONDS = 1800

function ns.testing()
    return ns.saved.dummy ~= nil
end

local function force(on)
    for _, name in ipairs(FORCED) do
        C_CVar.SetCVar(name, on and "1" or "0")
    end
end

function ns.setTesting(on)
    ns.saved.dummy = on and time() or nil
    force(on)
end

function ns.oldAddonsBack()
    for name in pairs(ns.saved.addonsOff or {}) do
        switchAddon(name, true)
    end
    for name in pairs(SlideUIProfiles.everywhere or {}) do
        C_AddOns.EnableAddOn(name)
    end
    C_AddOns.SaveAddOns()
    SlideUIProfiles.everywhere, ns.saved.addonsOff = nil, nil
end

-- Turned off for good: everything outside of this addon is as it was before. The click does what only a reload shows, the rest
-- follows after it, when nothing of ours runs any more (settle). Every other character, and every specialization with an edit
-- mode layout of its own, can only be put right while you are on it. So there the addon comes once more, does that and goes.
local function never()
    return false
end

-- Returns whether something changed that needs a reload.
local function addonsBack()
    local all, me = SlideUIProfiles, UnitGUID("player")
    local before, asked = all.addonsBefore or {}, ((all.setUp or {})[me] or {}).asked or {}
    local wanted, changed = {}, false
    for name in pairs(all.everywhere or {}) do
        C_AddOns.EnableAddOn(name)
    end
    for name, state in pairs(before.touched or {}) do
        if state == 0 then -- switched on by us, for all
            C_AddOns.DisableAddOn(name)
        end
    end
    for name in pairs(all.leaving.touched) do
        wanted[name] = (before[me] or {})[name]
        if wanted[name] == nil then
            wanted[name] = asked[name]
        end
    end
    local small = "SlideReplay" .. me
    for _, saved in pairs(all.list) do
        if (saved.replaced or {})[small] then -- the app Slide Replay needs one of the two
            wanted.SlideReplay, saved.replaced[small] = true, nil
        end
    end
    for name, on in pairs(wanted) do
        if not ns.FORMER.addons[name] and C_AddOns.DoesAddOnExist(name) and (C_AddOns.GetAddOnEnableState(name, me) > 0) ~= on then
            switchAddon(name, on)
            changed = true
        end
    end
    all.everywhere, before.touched, before[me] = nil, nil, nil
    if (all.setUp or {})[me] then
        all.setUp[me].asked = {}
    end
    C_AddOns.SaveAddOns()
    return changed
end

-- What is only changed for a while, an arena for example, if the game was closed in the middle of it.
local function momentsBack()
    for _, saved in pairs(SlideUIProfiles.list) do
        for cvar, was in pairs({nameplateShowAll = saved.platesBefore, nameplateShowFriendlyPlayerPets = saved.petBefore}) do
            if C_CVar.GetCVar(cvar) == "1" then
                C_CVar.SetCVar(cvar, was)
            end
        end
        for _, list in ipairs({saved.edgeBefore or {}, saved.names or {}}) do
            for cvar, was in pairs(list) do
                C_CVar.SetCVar(cvar, was)
            end
        end
        if saved.dialogBefore and tonumber(C_CVar.GetCVar("Sound_DialogVolume")) == 0 then
            C_CVar.SetCVar("Sound_DialogVolume", tostring(saved.dialogBefore))
        end
        saved.platesBefore, saved.petBefore, saved.edgeBefore, saved.names, saved.dialogBefore = nil, nil, nil, nil, nil
    end
end

-- Whether a character still has something to get back. who: only that one, else any but this one.
local function isWaiting(who)
    local all, me = SlideUIProfiles, UnitGUID("player")
    local function counts(guid)
        return guid ~= "all" and guid ~= "touched" and (who and guid == who or not who and guid ~= me and not all.leaving.done[guid])
    end
    for _, list in pairs({all.before or {}, all.barsBefore or {}, all.chatTabs or {}, all.addonsBefore or {}, all.setUp or {}}) do
        for guid, notes in pairs(list) do
            if counts(guid) and next(notes) ~= nil then
                return true
            end
        end
    end
    for slot in pairs(all.layoutBefore or {}) do
        if counts(slot:match("^[^#]+")) then
            return true
        end
    end
    return false
end

function ns.turnOff()
    local all, touched = SlideUIProfiles, {}
    ns.setTesting(false)
    local function add(list)
        for name in pairs(list or {}) do
            touched[name] = true
        end
    end
    add(all.everywhere)
    add((all.addonsBefore or {}).touched)
    for _, saved in pairs(all.list) do
        add(saved.addonsOff)
        saved.addonsOff = nil
    end
    all.theirs, all.found = nil, nil
    all.leaving, all.ready = {touched = touched, by = UnitGUID("player"), done = {}, told = {}}, nil
    addonsBack()
    ns.dropLook()
    freeCharacter()
    ns.chatBack()
    ns.freeOthers()
end

function ns.askTurnOff()
    local count = 0
    local names = CopyTable(SlideUIProfiles.everywhere or {})
    for name in pairs(ns.saved.addonsOff or {}) do
        names[name] = true
    end
    for name in pairs(names) do
        count = count + (C_AddOns.DoesAddOnExist(name) and C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) == 0 and 1 or 0)
    end
    ns.ask({
        title = "Turn off Slide UI?", line = "Everything goes back to how it was before Slide UI.",
        facts = {
            {"others", count == 1 and "1 addon" or count > 0 and count .. " addons" or "Addons", count > 0 and "switched on again" or "stay as they are"},
            {"blocks", "Layout", "your old one"},
            {"all_general", "Game settings", "chat and macros too"},
        },
        note = "Your settings in Slide UI are kept, in case you come back.",
        action = {"Turn it off", ns.turnOff, reload = true},
        other = {"Keep it"},
    })
end

local function settle()
    if InCombatLockdown() or IsInInstance() then
        C_Timer.After(5, settle)
        return
    end
    local all, me = SlideUIProfiles, UnitGUID("player")
    local leaving = all.leaving
    local first = leaving.by == me or isWaiting(me)
    ns.restoreCVars()
    momentsBack()
    ns.plainMacros()
    ns.dropLook()
    ns.freeOthers()
    local again = addonsBack()
    again = freeCharacter() or again
    again = ns.chatBack() or again
    for _, list in pairs({all.before or {}, all.chatTabs or {}, all.setUp or {}}) do
        list[me] = nil
    end
    local specs, others = ns.looksWaiting(), isWaiting()
    if #specs == 0 then
        leaving.done[me] = true
        switchAddon("SlideUI", false)
        if not others then
            all.leaving, all.setUp = nil, nil
            C_AddOns.DisableAddOn("SlideUI")
        end
        C_AddOns.SaveAddOns()
    end
    if not first or leaving.told[me] then
        return
    end
    leaving.told[me] = true
    local left = {#specs > 0 and "switch once to " .. listed(specs) or nil}
    left[#left + 1] = others and "log in once with your other characters" or nil
    ns.ask({
        title = "Slide UI is off", line = "Everything is the way it was before.",
        note = #left > 0 and "Before you delete it, " .. listed(left) .. ". They get theirs back then." or "You can delete it now, or switch it on again in the list of addons.",
        action = again and {"Reload", reload = true} or {"Done"},
        other = again and {"Later"} or nil,
    })
end

local function offerReturn()
    ns.ask({
        title = ns.NAME, line = "It is off. Do you want it back?",
        action = {"Switch it on", function()
            SlideUIProfiles.leaving, SlideUIProfiles.setUp = nil, nil
            switchAddon("SlideUI", true)
            C_AddOns.SaveAddOns()
        end, reload = true},
        other = {"No"},
    })
end

-- At login. True: it was turned off, so nothing of ours starts.
function ns.isLeaving()
    local all = SlideUIProfiles
    if not all.leaving then
        return false
    end
    if all.leaving.done[UnitGUID("player")] then -- switched on again in the list of addons
        all.leaving, all.setUp = nil, nil
        return false
    end
    ns.applyLook()
    ns.asleep, ns.isOn, ns.setUp, SlideUI_Open = true, never, settle, offerReturn -- another specialization asks for setUp
    ns.db = setmetatable({}, {__index = never})
    SLASH_SLIDEUI1, SlashCmdList.SLIDEUI = "/slide", offerReturn
    ns.restoreCVars()
    C_Timer.After(3, settle) -- the layouts are not there before
    return true
end

function ns.checkTesting()
    if ns.saved.testing then -- until 12-24 /kw test did this as well
        ns.saved.testing = nil
        force(false)
    end
    if ns.testing() and time() - ns.saved.dummy > TEST_SECONDS then
        ns.setTesting(false)
    end
end

-- After login the rules are set again, and every fight takes its own pictures, so a test is only: hit the dummy, leave.
local SHOTS = {5, 12, 20}
function ns.resumeTesting()
    ns.checkTesting()
    if ns.testing() then
        force(true)
        ns.tell("Dummy mode is on", "Your target stands in for an enemy, fights take pictures. /slide dummy off ends it.")
    end
    local fight = CreateFrame("Frame")
    fight:RegisterEvent("PLAYER_REGEN_DISABLED")
    fight:SetScript("OnEvent", function()
        if not ns.testing() then
            return
        end
        for _, seconds in ipairs(SHOTS) do
            C_Timer.After(seconds, function()
                if ns.testing() and InCombatLockdown() then
                    Screenshot()
                end
            end)
        end
    end)
end

-- Another resolution or size of the interface: every place and every line of a pixel anew, after the fight at the latest.
local screen = CreateFrame("Frame")
local function fitScreen()
    if InCombatLockdown() then
        screen:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    screen:UnregisterEvent("PLAYER_REGEN_ENABLED")
    ns.apply()
    ns.placeAll()
end
screen:SetScript("OnEvent", function()
    if ns.db and not ns.asleep then
        C_Timer.After(0, fitScreen)
    end
end)
screen:RegisterEvent("UI_SCALE_CHANGED")
screen:RegisterEvent("DISPLAY_SIZE_CHANGED")

local measuring = false

-- What the addon costs, noted while you play: SlideUIProfiles.cost[place], milliseconds per frame and memory in MB.
-- Per place the newest session counts. /slide cpu says it in the chat.
local ME, EVERY = "SlideUI", 5
local function placeNow()
    local _, kind = IsInInstance()
    return (kind ~= "none" and kind or IsResting() and "city" or "outside") .. (InCombatLockdown() and ", fight" or "")
end

-- With the settings or the edit bars open the numbers go to a place of their own: building pages is no part of playing.
local function settingUp()
    for _, name in ipairs({"SlideUIWindow", "SlideUIEdit", "SlideUIEditOne"}) do
        if _G[name] and _G[name]:IsShown() then
            return true
        end
    end
    return false
end

function ns.watchCost()
    local Metric, session = Enum.AddOnProfilerMetric, time()
    local costs = SlideUIProfiles.cost or {}
    SlideUIProfiles.cost = costs
    local slow = C_AddOnProfiler.GetAddOnMetric(ME, Metric.CountTimeOver5Ms)
    local before = false
    ns.every(EVERY, function()
        if not C_AddOnProfiler.IsEnabled() then
            return
        end
        local open = settingUp() or ns.settingsUsed
        local place = placeNow() .. ((open or before) and ", settings" or "")
        before, ns.settingsUsed = open, false
        local cost = costs[place]
        if not cost or cost.session ~= session then
            cost = {session = session, version = C_AddOns.GetAddOnMetadata(ME, "Version"), samples = 0, ours = 0, most = 0, addons = 0, game = 0, over5 = 0}
            costs[place] = cost
        end
        local function mean(key, value)
            cost[key] = cost[key] + (value - cost[key]) / cost.samples
        end
        cost.samples = cost.samples + 1
        local ours = C_AddOnProfiler.GetAddOnMetric(ME, Metric.RecentAverageTime)
        mean("ours", ours)
        mean("addons", C_AddOnProfiler.GetOverallMetric(Metric.RecentAverageTime))
        mean("game", C_AddOnProfiler.GetApplicationMetric(Metric.RecentAverageTime))
        cost.most = math.max(cost.most, ours)
        local count = C_AddOnProfiler.GetAddOnMetric(ME, Metric.CountTimeOver5Ms)
        cost.over5, slow = cost.over5 + count - slow, count
    end)
    -- Counting memory halts the game for a moment, so only behind a loading screen.
    local events = CreateFrame("Frame")
    events:RegisterEvent("LOADING_SCREEN_DISABLED")
    events:SetScript("OnEvent", function()
        UpdateAddOnMemoryUsage()
        local list = SlideUIProfiles.memory
        if not list or list.session ~= session then
            list = {session = session}
            SlideUIProfiles.memory = list
        end
        list[#list + 1] = placeNow() .. (" %.1f"):format(GetAddOnMemoryUsage(ME) / 1024)
        if #list > 40 then
            table.remove(list, 2) -- the first stays, to see whether it grows
        end
    end)
end

-- Pictures that took far too long, and whose fault it was: SlideUIProfiles.hitches, the last of them. Milliseconds of the picture,
-- of ours in it and of all addons, seconds since the last fight ended, and Lua memory before and after, as cleaning it up halts too.
local LONG, TIMES, KEPT = 0.06, 3, 60
function ns.watchHitches()
    local Metric = Enum.AddOnProfilerMetric
    local usual, quiet, left, looked, memory, long, ours, all = 0.01, GetTime() + 10, nil, 0, 0, nil, 0, 0
    local watch = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_REGEN_ENABLED", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED"}) do
        watch:RegisterEvent(event)
    end
    watch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            left = GetTime()
        else
            quiet = GetTime() + (event == "LOADING_SCREEN_ENABLED" and 600 or 5)
        end
    end)
    watch:SetScript("OnUpdate", function(_, passed)
        local now = GetTime()
        if long then -- the game's own clock for addons may be a picture late
            ours = math.max(ours, C_AddOnProfiler.GetAddOnMetric(ME, Metric.LastTime))
            all = math.max(all, C_AddOnProfiler.GetOverallMetric(Metric.LastTime))
            local list = SlideUIProfiles.hitches or {}
            SlideUIProfiles.hitches = list
            list[#list + 1] = long:format(ours, all)
            if #list > KEPT then
                table.remove(list, 1)
            end
            long = nil
        end
        if passed > LONG and passed > TIMES * usual and now > quiet and C_AddOnProfiler.IsEnabled() then
            ours, all = C_AddOnProfiler.GetAddOnMetric(ME, Metric.LastTime), C_AddOnProfiler.GetOverallMetric(Metric.LastTime)
            long = ("%s %s%s: %d ms, ours %%.1f, addons %%.1f, memory %d > %d"):format(date("%d.%m. %H:%M:%S"),
                placeNow() .. (settingUp() and ", settings" or "") .. (measuring and ", measuring" or ""),
                left and now - left < 30 and (", %.1f s after a fight"):format(now - left) or "", passed * 1000, memory / 1024, collectgarbage("count") / 1024)
        end
        usual = usual + (math.min(passed, 0.2) - usual) * 0.05
        looked = looked + passed
        if looked > 0.5 then
            looked, memory = 0, collectgarbage("count")
        end
    end)
end

-- What each part costs, for a minute of play: SlideUIProfiles.costParts, per place in the code how often it ran in a second and the
-- milliseconds it took of each second. Scripts of our own plain frames are timed as they run. What repeats is called ten times more.
-- What hangs on functions of the game is only in the whole.
local MINUTE, AGAIN = 60, 10
function ns.measureParts()
    if measuring then
        return
    end
    measuring = true
    local parts, wrapped, began = {}, {}, GetTime()
    local function note(key, took, times)
        local part = parts[key] or {calls = 0, took = 0}
        parts[key] = part
        part.calls, part.took = part.calls + (times or 1), part.took + took
    end
    local frame = EnumerateFrames()
    while frame do
        if not frame:IsForbidden() and frame:GetObjectType() == "Frame" and not frame:IsProtected() then
            local where = ns.readable(frame:GetSourceLocation())
            local file, line = (type(where) == "string" and where or ""):match("AddOns[/\\]SlideUI[/\\]([%w_]+)%.lua[^%d]*(%d+)")
            where = file and file .. ":" .. line
            for _, kind in ipairs(where and {"OnUpdate", "OnEvent"} or {}) do
                local call = frame:GetScript(kind)
                if call then
                    local function timed(self, what, ...)
                        local start = debugprofilestop()
                        call(self, what, ...)
                        note(where .. " " .. (kind == "OnEvent" and what or kind), debugprofilestop() - start)
                    end
                    frame:SetScript(kind, timed)
                    wrapped[#wrapped + 1] = {frame, kind, timed, call}
                end
            end
        end
        frame = EnumerateFrames(frame)
    end
    -- One each time, so that none of it can be felt.
    local queue = {}
    for where, one in pairs(ns.repeating) do
        if not (one.ticker.IsCancelled and one.ticker:IsCancelled()) then
            for _ = 1, AGAIN do
                queue[#queue + 1] = {where, one}
            end
        end
    end
    local pace = C_Timer.NewTicker(0.05, function()
        local where, one = unpack(table.remove(queue) or {})
        if where then
            local start = debugprofilestop()
            one.call(one.ticker)
            note(where .. " repeats", (debugprofilestop() - start) * MINUTE / one.seconds / AGAIN, MINUTE / one.seconds / AGAIN)
        end
    end)
    local whole, count = 0, 0
    local watch = C_Timer.NewTicker(1, function()
        whole, count = whole + C_AddOnProfiler.GetAddOnMetric(ME, Enum.AddOnProfilerMetric.RecentAverageTime) * GetFramerate(), count + 1
    end)
    ns.tell("Measuring for a minute", "Just play on. At the end the game halts for a moment.")
    C_Timer.After(MINUTE, function()
        pace:Cancel()
        watch:Cancel()
        for _, one in ipairs(wrapped) do
            if one[1]:GetScript(one[2]) == one[3] then
                one[1]:SetScript(one[2], one[4])
            end
        end
        local lasted, list, sum = GetTime() - began, {}, 0
        for key, part in pairs(parts) do
            list[#list + 1] = {part = key, times = part.calls / lasted, took = part.took / lasted}
            sum = sum + part.took / lasted
        end
        table.sort(list, function(a, b) return a.took > b.took end)
        collectgarbage()
        UpdateAddOnMemoryUsage()
        SlideUIProfiles.costParts = {place = placeNow(), at = time(), fps = GetFramerate(), whole = whole / math.max(count, 1), parts = sum, memory = GetAddOnMemoryUsage(ME) / 1024, list = list}
        measuring = false
        ns.tell("Measured", ("%.1f ms of each second, %.1f MB"):format(whole / math.max(count, 1), SlideUIProfiles.costParts.memory))
        for i = 1, math.min(5, #list) do
            ns.tell(list[i].part, ("%.2f ms, %d times"):format(list[i].took, list[i].times))
        end
    end)
end

function ns.sayCost()
    for place, cost in pairs(SlideUIProfiles.cost or {}) do
        ns.tell(place, ("%.2f ms of %.1f ms per frame, all addons %.2f, at most %.2f"):format(cost.ours, cost.game, cost.addons, cost.most))
    end
end
