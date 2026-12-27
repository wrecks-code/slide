-- Slide UI was Gatefall UI until 0.6, and its app Slide Replay was Kill Window. All that takes over from there is here.
-- An addon can't read what another one has saved. So a folder with the old name and nothing in it but a .toc (former/ in the
-- repository) has the game read the old file, and everything is copied once. The old file stays as it was.
local ADDON, ns = ...
local OLD, OLD_APP = "GatefallUI", "KillWindowCompanion"
ns.FORMER = {name = "Gatefall UI", layouts = {"Gatefall UI", "Kill Window"}, font = "Gatefall", bar = "Gatefall flat", prefix = "GATEFALL1:",
    addons = {[OLD] = true, GatefallBuilds = true, [OLD_APP] = true}, commands = {"/gf", "/gatefall"}, appCommands = {"/kwc", "/killwindow"}}

local function never()
    return false
end

-- The old addon itself, not the empty folder: what it would show twice is not started here.
local function oldRuns()
    return GatefallUI_Open ~= nil
end

local function isStub()
    return C_AddOns.DoesAddOnExist(OLD) and C_AddOns.IsAddOnLoadOnDemand(OLD)
end

-- Off on this character, so its settings can't be read until it has been on once.
local function oldSleeps()
    return C_AddOns.DoesAddOnExist(OLD) and not isStub() and not oldRuns() and not (SlideUIProfiles and SlideUIProfiles.tookOver)
        and C_AddOns.GetAddOnEnableState(OLD, UnitGUID("player")) == 0
end

-- Names of old addons that must not come back with "test off", or be asked about.
local function forget(list)
    for name in pairs(ns.FORMER.addons) do
        (list or {})[name] = nil
    end
end

local function clean(all)
    forget(all.everywhere)
    forget(all.kept)
    for _, mine in pairs(all.setUp or {}) do
        forget(mine.asked)
    end
    for _, settings in pairs(all.list) do
        forget(settings.addonsOff)
        for key in pairs(settings.replaced or {}) do
            if key:find(OLD_APP, 1, true) then
                settings.replaced[key] = nil
            end
        end
    end
    for _, notes in pairs(all.placed or {}) do -- [character] = the profile of Zygor or BigWigs before ours
        for who, name in pairs(notes) do
            notes[who] = name == ns.FORMER.name and "Slide UI" or name
        end
    end
    return all
end

local function takeOver()
    local first = GatefallSettings or not SlideUIProfiles and KillWindowCompanionSettings -- before there were profiles
    local old = GatefallProfiles or first and {list = {Default = first}, used = {}}
    if not old then
        return
    end
    old = clean(CopyTable(old))
    for name, settings in pairs(SlideUIProfiles and SlideUIProfiles.list or {}) do -- used before the old settings were there
        old.list["Slide UI, " .. name] = settings
    end
    old.tookOver = true
    SlideUIProfiles, SlideUISettings = old, nil
    SlideUIStock = GatefallStock and CopyTable(GatefallStock) or SlideUIStock
    if GatefallUIDB then
        local matches = CopyTable(GatefallUIDB)
        for _, match in ipairs(SlideUIDB or {}) do
            matches[#matches + 1] = match
        end
        SlideUIDB = matches
    end
end

local function takeSwitches(from)
    SlideUIOptions = SlideUIOptions or {}
    for key, on in pairs(from or {}) do
        if SlideUIOptions[key] == nil then
            SlideUIOptions[key] = on
        end
    end
end

local function loaded()
    if SlideUIProfiles and SlideUIProfiles.tookOver then
        if isStub() and C_AddOns.IsAddOnLoaded(OLD) then -- by now the copy is on the disk, so nobody needs the old file any more
            C_AddOns.DisableAddOn(OLD)
            C_AddOns.SaveAddOns()
        end
    elseif isStub() then
        if not C_AddOns.IsAddOnLoaded(OLD) then
            C_AddOns.EnableAddOn(OLD)
            C_AddOns.LoadAddOn(OLD)
        end
        takeOver()
        takeSwitches(GatefallUIOptions)
    elseif not oldRuns() then
        takeOver()
    end
    if oldRuns() then
        SlideReplay.IsOn = never -- the old one still does it
    elseif KillWindowCompanion then
        takeSwitches(KillWindowCompanionOptions)
        KillWindowCompanion.IsOn, KillWindowCompanion.start = never, nil -- else both take the same pictures
        C_AddOns.DisableAddOn(OLD_APP, UnitGUID("player"))
        C_AddOns.SaveAddOns()
    end
end

-- The old mark and the old buttons in macros. nil if there is nothing to change.
function ns.renamedMacro(body)
    local new = body:gsub("#[Gg][Aa][Tt][Ee][Ff][Aa][Ll][Ll]", "#Slide"):gsub("(/click%s+)Gatefall(%u)", "%1SlideUI%2")
    return new ~= body and new or nil
end

-- Keys and macros belong to each character, so this looks after them at every loading screen.
local BUTTONS = {"JoinShuffle", "JoinSkirmish", "JoinTwo", "JoinThree", "JoinBlitz", "TakeApart", "Eat"}
local function renameKeys()
    local moved = false
    for _, name in ipairs(BUTTONS) do
        for _, key in ipairs({GetBindingKey("CLICK Gatefall" .. name .. ":LeftButton")}) do
            moved = SetBinding(key, "CLICK SlideUI" .. name .. ":LeftButton") or moved
        end
    end
    if moved then
        SaveBindings(GetCurrentBindingSet())
    end
end

local function renameMacros()
    local account, character = GetNumMacros()
    for i = 1, account + character do
        local index = i <= account and i or Constants.MacroConsts.MAX_ACCOUNT_MACROS + i - account
        local _, _, body = GetMacroInfo(index)
        local new = body and ns.renamedMacro(body)
        if new then
            EditMacro(index, nil, nil, new)
        end
    end
end

local function askToSwitch()
    if InCombatLockdown() or IsInInstance() then
        C_Timer.After(5, askToSwitch)
        return
    end
    local sleeps = oldSleeps()
    ns.ask({
        title = ns.NAME, line = "Gatefall UI is now Slide UI. One reload and your settings move in.",
        action = {"Reload", function()
            if sleeps then
                C_AddOns.EnableAddOn(OLD, UnitGUID("player"))
            else
                if not (SlideUIProfiles and SlideUIProfiles.tookOver) then
                    SlideUIOptions = nil
                    takeOver()
                    takeSwitches(GatefallUIOptions)
                end
                C_AddOns.DisableAddOn(OLD)
            end
            C_AddOns.SaveAddOns()
        end, reload = true},
        other = {"Not now"},
    })
end

-- At login. True: nothing of ours starts this time, only the question comes.
function ns.waitsForFormer()
    if not oldRuns() and not oldSleeps() then
        return false
    end
    ns.saved = CopyTable(ns.DEFAULTS)
    ns.applyLook()
    ns.asleep, ns.saved, ns.isOn, ns.setUp, SlideUI_Open = true, nil, never, never, askToSwitch
    ns.db = setmetatable({}, {__index = never}) -- for what listens before it is started
    C_Timer.After(3, askToSwitch)
    return true
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            loaded()
        end
    elseif ns.isOn == never then
        return
    elseif InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
        renameKeys()
        renameMacros()
    end
end)
