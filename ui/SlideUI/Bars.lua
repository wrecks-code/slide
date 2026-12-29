-- Your action buttons: which button holds which spell for which number, a glow on them, grey icons for macros of spells
-- that aren't talented, a pet bar that is gone in combat and arenas, and no macro names. Empty slots are a bare frame.
local _, ns = ...
local readable = ns.readable
local QUESTION_MARK = 134400
local BARS = {"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
    "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button"}

local talents -- [name in lower case] = spell, everything this spec could pick
local holders = {} -- [spell][who] = buttons. who: 1 to 3, "player", "party1", "party2", or "any"
local casts = {} -- [spell] = true once cast, for what no spell book lists
local stale = true

function ns.known(spell)
    if casts[spell] or C_SpellBook.IsSpellKnown(spell) or C_SpellBook.IsSpellKnown(spell, Enum.SpellBookSpellBank.Pet) then
        return true
    end
    for _, talent in ipairs(C_SpecializationInfo.GetAllSelectedPvpTalentIDs()) do
        local info = C_SpecializationInfo.GetPvpTalentInfo(talent)
        if info and info.spellID == spell then
            return true
        end
    end
    return false
end

local function readTalents()
    talents = {}
    local function add(spell)
        local name = spell and C_Spell.GetSpellName(spell)
        if name then
            talents[name:lower()] = spell
        end
    end
    local config = C_ClassTalents.GetActiveConfigID()
    local info = config and C_Traits.GetConfigInfo(config)
    for _, tree in ipairs(info and info.treeIDs or {}) do
        for _, node in ipairs(C_Traits.GetTreeNodes(tree)) do
            for _, id in ipairs(C_Traits.GetNodeInfo(config, node).entryIDs or {}) do
                local entry = C_Traits.GetEntryInfo(config, id)
                local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                add(definition and definition.spellID)
            end
        end
    end
    for slot = 1, 3 do
        local slotInfo = C_SpecializationInfo.GetPvpTalentSlotInfo(slot)
        for _, id in ipairs(slotInfo and slotInfo.availableTalentIDs or {}) do
            local talent = C_SpecializationInfo.GetPvpTalentInfo(id)
            add(talent and talent.spellID)
        end
    end
end

-- Macros by name: the text of their cast lines and whom they aim at.
local function readMacros()
    local byName = {}
    local account, character = GetNumMacros()
    local function add(index)
        local name, _, body = GetMacroInfo(index)
        if not name then
            return
        end
        local lines = {}
        for line in body:lower():gmatch("[^\n]+") do
            if line:find("^/cast") or line:find("^/use") then
                lines[#lines + 1] = line
            end
        end
        local low = body:lower():gsub("%[mod:shift[^%]]*%]", "") -- what Shift does is not what the button is for
        local number = low:match("#framesort%s+ef(%d)") or low:match("#slide%s+x?%s*e(%d)") or low:match("#arena%s?(%d)") or low:match("#enemy%s?(%d)")
        local aim = low:match("[@=](cursor)") or low:match("[@=](mouseover)") or low:match("[@=](focus)")
            or (low:find("#slide%s+x?%s*[tp]%d") or low:find("#party%s?%d") or low:find("#mate%s?%d") or low:find("#friendlyhealer") or low:find("#healer") or low:find("#framesort%s+f%d") or low:find("@party%d")) and "team" or low:match("[@=](player)")
        byName[name] = byName[name] or {}
        table.insert(byName[name], {text = table.concat(lines, "\n"), aim = aim,
            who = tonumber(number) or low:match("@(party%d)") or low:match("@(player)") or "any"})
    end
    for i = 1, account do
        add(i)
    end
    for i = 1, character do
        add(Constants.MacroConsts.MAX_ACCOUNT_MACROS + i)
    end
    return byName
end

-- A macro at the cursor shows no circle, so one can't tell whether the trap is really out. Its icon stands where it went for a
-- moment, and only once the game has cast it.
local landing
local function showLanding(spell)
    if not landing then
        landing = ns.flatIcon(UIParent, 34)
        landing:SetFrameStrata("TOOLTIP")
        landing:Hide()
        local fade = landing:CreateAnimationGroup()
        local alpha = fade:CreateAnimation("Alpha")
        alpha:SetFromAlpha(1)
        alpha:SetToAlpha(0)
        alpha:SetStartDelay(0.5)
        alpha:SetDuration(0.3)
        fade:SetScript("OnFinished", function() landing:Hide() end)
        landing.fade = fade
    end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    landing.art:SetTexture(C_Spell.GetSpellTexture(spell))
    landing:ClearAllPoints()
    landing:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale + 30)
    landing:Show()
    landing.fade:Stop()
    landing.fade:Play()
end

local cursorSpells -- [name or id as the macro says it] = true
local function atCursor(spell)
    if not cursorSpells then
        cursorSpells = {}
        for _, macros in pairs(readMacros()) do
            for _, macro in ipairs(macros) do
                for part in macro.text:gsub("/%a+", ";"):gmatch("[^;\n]+") do
                    if part:find("[@=]cursor") then
                        cursorSpells[strtrim((part:gsub("%b[]", ""):gsub("!", "")))] = true
                    end
                end
            end
        end
    end
    local name = readable(C_Spell.GetSpellName(spell))
    return cursorSpells[tostring(spell)] or name and cursorSpells[name:lower()]
end

-- The spell a macro would cast if it were talented, or nil if it can cast something.
local function untalented(text)
    local best
    for name, spell in pairs(talents) do
        if text:find(name, 1, true) then
            if ns.known(spell) then
                return nil
            end
            if not best or #name > #best then
                best = name
            end
        end
    end
    return best and talents[best]
end

local function drawGrey(button, spell)
    if not button.slideUIGrey then
        if not spell then
            return
        end
        local grey = button:CreateTexture(nil, "BACKGROUND", nil, 2)
        grey:SetAllPoints(button.icon)
        grey:SetDesaturated(true)
        grey:SetVertexColor(0.45, 0.45, 0.45)
        if ns.isOn("actionbars") then
            grey:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        elseif button.IconMask then
            grey:AddMaskTexture(button.IconMask)
        end
        button.slideUIGrey = grey
        hooksecurefunc(button.icon, "SetVertexColor", function(icon) -- a new colour makes it visible again
            icon:SetAlpha(grey:IsShown() and 0 or 1)
        end)
    end
    if spell then
        button.slideUIGrey:SetTexture(C_Spell.GetSpellTexture(spell))
    end
    button.slideUIGrey:SetShown(spell ~= nil)
    button.icon:SetAlpha(spell and 0 or 1) -- on a faded bar the question mark would shine through
end

-- A small sign in the corner for whom a macro is: at the cursor, on who is under the mouse, focus, yourself, your team.
-- Enemies have their number instead.
local function drawAim(button, aim)
    if not button.slideUIAim then
        if not aim then
            return
        end
        local holder = CreateFrame("Frame", nil, button)
        holder:SetAllPoints(button.icon)
        holder:SetFrameLevel(button:GetFrameLevel() + 3)
        button.slideUIAim = holder:CreateTexture(nil, "OVERLAY")
        button.slideUIAim:SetPoint("TOPLEFT", 1, -1)
        button.slideUIAim:SetSize(14, 14)
    end
    if aim then
        button.slideUIAim:SetTexture("Interface\\AddOns\\SlideUI\\sign_" .. aim)
    end
    button.slideUIAim:SetShown(aim ~= nil)
end

local carrying = false -- something hangs on the cursor that fits into a slot
local pointed = {} -- [name of a bar] = true while the mouse is on its block

-- Bars of one block belong together, any other bar is by itself.
local PREFIX = {MainActionBar = "ActionButton"}
local NAMED = {} -- the bars themselves, in the order of BARS
for i, prefix in ipairs(BARS) do
    NAMED[i] = i == 1 and "MainActionBar" or prefix:gsub("Button$", "")
end
ns.BAR_BUTTONS, ns.BAR_NAMES = BARS, NAMED
local function blockOf(name)
    local block = ns.isOn("blocks") and ns.saved["block" .. name] or 0
    return block > 0 and block or name
end

local function hasNone(name)
    local slots = false
    for i = 1, 12 do
        local button = _G[(PREFIX[name] or name .. "Button") .. i]
        if button and button.action then
            slots = true
            if C_ActionBar.HasAction(button.action) then
                return false
            end
        end
    end
    return slots
end

ns.barBare = hasNone

-- Both bars at the right edge come together.
local EDGE = {MultiBarRight = "MultiBarLeft", MultiBarLeft = "MultiBarRight"}

-- A bar without a single button on it is out of sight. In the layout of blocks all of them stay, so every character looks the same,
-- and so do those at the right edge: what stands beside them has made room.
function ns.barEmpty(name)
    return blockOf(name) == name and not (SlideUIProfiles.edge and EDGE[name]) and hasNone(name)
end

local function tidy()
    for number, bar in ipairs(BARS) do
        local used = pointed[bar] or not ns.barEmpty(NAMED[number]) -- else out of sight until the mouse is there
        for i = 1, 12 do
            local button = _G[bar .. i]
            if button and button.action then
                local empty = not C_ActionBar.HasAction(button.action) and not carrying
                button:SetAlpha(empty and 0 or 1)
                ns.drawSlot(button, empty and used)
                -- Numbers stay: they tell which enemy a macro is for.
                local name = readable(button.Name:GetText())
                button.Name:SetAlpha(ns.db.hideMacroNames and not (name and name:find("^%d+$")) and 0 or 1)
            end
        end
    end
end

local function scan()
    stale = false
    if not talents then
        readTalents()
    end
    holders = {}
    local macros = readMacros()
    for _, bar in ipairs(BARS) do
        for i = 1, 12 do
            local button = _G[bar .. i]
            local slot = button and button.action
            local kind, spell = nil, nil
            if slot and C_ActionBar.HasAction(slot) then
                kind, spell = GetActionInfo(slot)
            end
            local who, grey, aim = "any", nil, nil
            if kind == "macro" then
                local named = macros[C_ActionBar.GetActionText(slot) or ""] or {}
                if C_ActionBar.GetActionTexture(slot) == QUESTION_MARK then
                    spell = nil
                    for _, macro in ipairs(named) do
                        grey = grey or untalented(macro.text)
                    end
                else
                    local name = spell and C_Spell.GetSpellName(spell)
                    for _, macro in ipairs(named) do
                        if name and macro.text:find(name:lower(), 1, true) then
                            who, aim = macro.who, macro.aim
                            break
                        end
                    end
                end
            elseif kind ~= "spell" then
                spell = nil
            end
            if button then
                drawGrey(button, ns.isOn("macros") and grey or nil)
                drawAim(button, ns.isOn("macros") and aim or nil)
            end
            if spell then
                holders[spell] = holders[spell] or {}
                holders[spell][who] = holders[spell][who] or {}
                table.insert(holders[spell][who], button)
            end
        end
    end
end

-- Between ns.startLights() and ns.endLights(), ns.light() asks for a glow. key keeps askers for one button apart.
-- dim gets two frames, one inside the other, each of which may take a secret alpha.
local lights, asked = {}, {}

function ns.startLights()
    if stale then
        scan()
    end
    wipe(asked)
end

function ns.light(key, spell, who, dim)
    local buttons = ns.db.buttonGlow and holders[spell]
    for _, button in ipairs(buttons and (buttons[who] or buttons.any) or {}) do
        if button:IsVisible() then
            local id = key .. who .. button:GetName()
            local light = lights[id]
            if not light then
                -- As faint as its bar: on a hidden bar nothing shines.
                local cover = CreateFrame("Frame", nil, UIParent)
                local place = CreateFrame("Frame", nil, cover)
                light = CreateFrame("Frame", nil, place)
                light.cover, light.place = cover, place
                light:SetFrameStrata(button:GetFrameStrata())
                light:SetFrameLevel(button:GetFrameLevel() + 20)
                light:SetAllPoints(button)
                light.inner = CreateFrame("Frame", nil, light)
                light.inner:SetAllPoints()
                ns.glow(light.inner, button)
                lights[id] = light
            end
            light:SetScale(button:GetEffectiveScale() / UIParent:GetEffectiveScale())
            light.cover:SetAlpha(button:GetEffectiveAlpha())
            asked[id] = true
            if dim then
                dim(light, light.inner)
            end
            ns.come(light.place, true)
        end
    end
end

function ns.endLights()
    for id, light in pairs(lights) do
        if not asked[id] then
            ns.come(light.place, false)
        end
    end
end

-- How visible each bar is while the mouse is elsewhere. Under the mouse, in edit mode and while carrying a spell it is all there.
local FADING = {{"MainActionBar", "Bar 1"}, {"MultiBarBottomLeft", "Bar 2"}, {"MultiBarBottomRight", "Bar 3"}, {"MultiBarRight", "Bar 4"},
    {"MultiBarLeft", "Bar 5"}, {"MultiBar5", "Bar 6"}, {"MultiBar6", "Bar 7"}, {"MultiBar7", "Bar 8"}, {"StanceBar", "Stance bar"},
    {"PetActionBar", "Pet bar"}}
local fighting = false
local goals = {} -- [name of the bar] = the alpha it is on its way to

local function editing()
    return EditModeManagerFrame and EditModeManagerFrame:IsShown() or KeybindFrames_InQuickKeybindMode()
end

-- The game can keep you in combat long after an arena or a dummy. In cities a fight ends when you had no enemy as target for a while.
local QUIET, lastEnemy = 5, 0
local function noteFight()
    if fighting and not InCombatLockdown() and not UnitAffectingCombat("player") then
        fighting = false -- its end can get lost on a loading screen
    end
    if UnitExists("target") and readable(UnitCanAttack("player", "target")) ~= false and readable(UnitIsDead("target")) ~= true then
        lastEnemy = GetTime()
    end
end
function ns.inFight()
    return fighting and not (IsResting() and not IsInInstance() and GetTime() - lastEnemy > QUIET)
end

-- Everything that fades does so at the same time and as far, until the mouse is on it or a fight starts. Never in arenas and
-- battlegrounds, not even before the gates open.
local function isCalm()
    local _, place = IsInInstance()
    if ns.inFight() or carrying or editing() or place == "arena" or place == "pvp" or ns.isShowing() then -- the made-up fight is one too
        return false
    end
    return ns.db.fadeWhen == "rest" or ns.db.fadeWhen == "city" and IsResting()
end

-- How visible action bars are right now while the mouse is elsewhere.
function ns.barsFaint()
    return isCalm() and ns.db.fadeBars and ns.db.fadeTo or 1
end

-- The arrows for its pages belong to the first bar.
local function isOver(name)
    return _G[name]:IsMouseOver() or name == "MainActionBar" and ns.barPage ~= nil and ns.barPage:IsVisible() and ns.barPage:IsMouseOver()
end

local function overBlock()
    for _, bar in ipairs(FADING) do
        local frame = _G[bar[1]]
        if frame and frame:IsVisible() and isOver(bar[1]) then
            return blockOf(bar[1])
        end
    end
end

local function overEdge(name)
    local other = SlideUIProfiles.edge == 2 and _G[EDGE[name] or ""]
    return other and other:IsVisible() and other:IsMouseOver() or false
end

local function goalOf(name, away)
    if carrying or overEdge(name) or isOver(name) or editing() then
        return 1
    elseif name == "PetActionBar" and ns.db.petBarFade and (ns.inFight() or select(2, IsInInstance()) == "arena") then
        return ns.db.petBarFight
    end
    return math.max(math.min(ns.db["fade" .. name] or 1, away and ns.barsFaint() or 1), ns.isShowing() and ns.FAINT or 0)
end

local function overMeter()
    local i = 1
    while _G["DamageMeterSessionWindow" .. i] do
        local window = _G["DamageMeterSessionWindow" .. i]
        if window:IsVisible() and (window:IsMouseOver(0, i == 1 and ns.meterFree or 0, 0, 0) or window.MinimizeContainer.SourceWindow:IsShown()) then
            return true
        end
        i = i + 1
    end
    return false
end

-- By alpha only: showing and hiding the meter itself would run the game's code with secret values as this addon.
local function meterGoal(calm)
    if (ns.db.hideMeter or ns.roundShown()) and select(2, GetInstanceInfo()) == "arena" then
        return 0
    end
    return calm and ns.db.fadeMeter and ns.isOn("meter") and not overMeter() and ns.db.fadeTo or 1
end

-- Buffs and debuffs together, like everything else.
local function buffGoal(calm)
    if BuffFrame:IsMouseOver() or DebuffFrame:IsMouseOver() then
        return 1
    elseif ns.db.hideBuffs and ns.fighting() then
        return 0
    end
    return calm and ns.db.fadeBuffs and ns.isOn("auras") and ns.db.fadeTo or 1
end

local fader = CreateFrame("Frame")
fader:Hide()
fader:SetScript("OnUpdate", function(self, elapsed)
    local step, busy = elapsed / ns.FADE, false
    for name, goal in pairs(goals) do
        local now = _G[name]:GetAlpha()
        if math.abs(goal - now) > 0.004 then -- the game keeps alphas in 255 steps
            now = goal > now and math.min(goal, now + step) or math.max(goal, now - step)
            _G[name]:SetAlpha(now)
            busy = busy or now ~= goal
        end
    end
    if not (ns.fadeAnchors(step) or busy) then
        self:Hide()
    end
end)
function ns.startFading()
    fader:Show()
end

local function send(name, goal)
    if goal ~= (goals[name] or 1) then
        goals[name] = goal
        fader:Show()
    end
end

local function aim()
    local calm = isCalm()
    local over, all = overBlock(), carrying or KeybindFrames_InQuickKeybindMode()
    local changed = false
    ns.dimAnchors(calm)
    for _, bar in ipairs(FADING) do
        if _G[bar[1]] then
            local here = over == blockOf(bar[1])
            ns.pointBar(bar[1], here or all)
            local prefix = PREFIX[bar[1]] or bar[1] .. "Button"
            if here ~= (pointed[prefix] or false) then
                pointed[prefix], changed = here, true
            end
            send(bar[1], goalOf(bar[1], not here and calm))
        end
    end
    if changed then
        tidy()
    end
    send("DamageMeter", meterGoal(calm))
    local buffs = buffGoal(calm)
    send("BuffFrame", buffs)
    send("DebuffFrame", buffs)
end
ns.every(0.1, function()
    noteFight()
    aim()
end)

-- Where your bars end at the bottom, in units of UIParent. Chat, tooltip and damage meter end there too.
function ns.barsBottom()
    local lowest
    for i, name in ipairs(BARS) do
        for number = 1, ns.saved["fade" .. FADING[i][1]] ~= 0 and 12 or 0 do -- a bar you hide doesn't count
            local button = _G[name .. number]
            if button and button:IsVisible() then
                local _, bottom = ns.rectOf(button)
                lowest = bottom and math.min(lowest or bottom, bottom) or lowest
            end
        end
    end
    return lowest or 45
end

-- Whether a button there belongs to the bars in the middle, and not to those at a side of the screen.
function ns.inMiddle(left, low, wide)
    local middle = UIParent:GetWidth() / 2
    return low < UIParent:GetHeight() / 4 and math.abs(left + wide / 2 - middle) < middle * 0.6
end

-- How far they reach to the right of the middle.
function ns.barsRight()
    local middle, right = UIParent:GetWidth() / 2, 0
    for _, name in ipairs(BARS) do
        for number = 1, 12 do
            local button = _G[name .. number]
            if button and button:IsVisible() then
                local left, low, wide = ns.rectOf(button)
                if left and ns.inMiddle(left, low, wide) then
                    right = math.max(right, left + wide - middle)
                end
            end
        end
    end
    return right
end

-- One that edit mode hides still says it is shown. The pet bar comes and goes with the pet.
function ns.barThere(name)
    local bar = _G[name]
    return name == "PetActionBar" or bar ~= nil and bar:IsShown() and bar.visibility ~= "Hidden"
end
ns.FADING = FADING
ns.module({key = "macros", name = "Macro builder", sign = "lists", text = "Pick a spell and who it should hit, then drag it onto a bar.",
    start = function() ns.startMacros() end, page = function(on) ns.macroPage(on) end})

function ns.updateBars()
    aim()
    stale = true
    tidy()
    if not InCombatLockdown() then
        scan()
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
        "UPDATE_MACROS", "SPELLS_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED",
        "PLAYER_PVP_TALENT_UPDATE", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID",
        "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR"}) do
    events:RegisterEvent(event)
end
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
local waiting = false
events:SetScript("OnEvent", function(_, event, unit, _, spell)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        spell = readable(spell)
        if spell then
            casts[spell] = true
            if unit == "player" and ns.isOn("macros") and atCursor(spell) then
                showLanding(spell)
            end
        end
        return
    elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
        carrying = event == "ACTIONBAR_SHOWGRID"
        tidy()
        return
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        fighting = event == "PLAYER_REGEN_DISABLED"
        lastEnemy = fighting and GetTime() or lastEnemy
        ns.updateBars()
        return
    elseif event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" or event == "TRAIT_CONFIG_UPDATED"
            or event == "PLAYER_PVP_TALENT_UPDATE" then
        talents = nil
        wipe(casts)
    elseif event == "PLAYER_ENTERING_WORLD" then
        talents = nil
        fighting = UnitAffectingCombat("player")
    elseif event:find("ACTIONBAR$") or event == "ACTIONBAR_PAGE_CHANGED" then
        C_Timer.After(0, tidy) -- as soon as the buttons have their new slots, or a full bar would look empty for a moment
    end
    -- These events come in bursts.
    stale, cursorSpells = true, nil
    if not waiting then
        waiting = true
        C_Timer.After(0.5, function()
            waiting = false
            ns.updateBars()
        end)
    end
end)
