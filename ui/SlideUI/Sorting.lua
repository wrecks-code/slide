-- Marks the enemy healer with one click before the gates open and writes the order into macros: a macro with the line
-- "#Slide E1" gets enemy 1 behind its first @, "T2" is the second of the own team, "x" leaves one out. FrameSort's
-- "#FrameSort EF1" and "F2" work as well, so no macro has to change. Does nothing while FrameSort itself runs.
local _, ns = ...
local readable = ns.readable
local ICON, QUESTION_MARK = 56, "INV_Misc_QuestionMark"
local specs, asked = {}, nil -- [name of a mate] = spec

local function matchState()
    return select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState()) or nil
end

local function unitFor(word, enemies, team)
    local kind, number = word:lower():match("^(%a+)(%d*)$")
    number = tonumber(number) or 1
    local list = (kind == "e" or kind == "ef" or kind == "enemyframe") and enemies or (kind == "t" or kind == "f" or kind == "frame") and team
    if list then
        return list[number] and list[number].unit or "none"
    end
    list = (kind == "eh" or kind == "enemyhealer") and enemies or (kind == "h" or kind == "healer") and team
    for _, entry in ipairs(list or {}) do
        if entry.healer then
            return entry.unit
        end
    end
    return list and "none" or word
end

-- The new text of a macro, or nil if it carries no mark.
function ns.sortedMacro(body, enemies, team)
    local words = body:match("#[Ss][Ll][Ii][Dd][Ee]([^\n]*)") or body:match("#[Ff][Rr][Aa][Mm][Ee][Ss][Oo][Rr][Tt]([^\n]*)") or body:match("#[Ff][Ss] ([^\n]*)")
    if not words then
        return nil
    end
    local units = {}
    for word in words:gmatch("%w+") do
        units[#units + 1] = word:lower() == "x" and "x" or unitFor(word, enemies, team)
    end
    local at = 0
    return (body:gsub("@[^%s,%]]+", function(old)
        at = at + 1
        return units[at] and units[at] ~= "x" and "@" .. units[at] or old
    end))
end

-- Macros for the game's "party1" and "party2", which stand for whoever joined first, get a mark, so 1 is your healer there as well.
local PARTY = {party1 = "T2", party2 = "T3"}
function ns.markedMacro(body)
    if ns.forever or not body:find("@party[12]") or body:find("#[Ss][Ll][Ii][Dd][Ee]") or body:find("#[Ff][Rr][Aa][Mm][Ee][Ss][Oo][Rr][Tt]") or body:find("#[Ff][Ss] ") then
        return nil
    end
    local words = {}
    for unit in body:gmatch("@([^%s,%]]+)") do
        words[#words + 1] = PARTY[unit] or "x"
    end
    local mark = "#Slide " .. table.concat(words, " ") .. "\n"
    local first = body:match("^#showtooltip[^\n]*\n") or ""
    local new = first .. mark .. body:sub(#first + 1)
    return #new <= 255 and new or nil
end

-- Without us nobody writes the names any more: numbers stand for whom the game calls that, and the mark of markedMacro goes.
local PLAIN = {t1 = "player", t2 = "party1", t3 = "party2", f1 = "player", f2 = "party1", f3 = "party2"}
for i = 1, 3 do
    for _, word in ipairs({"e", "ef", "enemyframe"}) do
        PLAIN[word .. i] = "arena" .. i
    end
    PLAIN["frame" .. i] = PLAIN["t" .. i]
end
function ns.plainMacro(body)
    local mark, words = body:match("(#[Ss][Ll][Ii][Dd][Ee]([^\n]*)\n?)")
    words = words or body:match("#[Ff][Rr][Aa][Mm][Ee][Ss][Oo][Rr][Tt]([^\n]*)") or body:match("#[Ff][Ss] ([^\n]*)")
    if not words then
        return nil
    end
    local units, own = {}, mark ~= nil
    for word in words:gmatch("%w+") do
        word = word:lower()
        units[#units + 1] = PLAIN[word] or "x"
        own = own and (word == "x" or word == "t2" or word == "t3")
    end
    local at = 0
    local new = body:gsub("@[^%s,%]]+", function(old)
        at = at + 1
        return units[at] and units[at] ~= "x" and "@" .. units[at] or old
    end)
    if own then
        local from, to = new:find(mark, 1, true)
        new = new:sub(1, from - 1) .. new:sub(to + 1)
    end
    return new
end

function ns.plainMacros()
    local account, character = GetNumMacros()
    for i = 1, account + character do
        local index = i <= account and i or Constants.MacroConsts.MAX_ACCOUNT_MACROS + i - account
        local _, _, body = GetMacroInfo(index)
        local new = body and ns.plainMacro(body)
        if new and new ~= body then
            EditMacro(index, nil, nil, new)
        end
    end
end

-- The same for the keys of the game that target party 1 and 2, in arenas.
local partyKeys
local function bindParty()
    partyKeys = partyKeys or CreateFrame("Frame")
    ClearOverrideBindings(partyKeys)
    if ns.forever or select(2, IsInInstance()) ~= "arena" then
        return
    end
    for i = 1, 2 do
        for _, key in ipairs({GetBindingKey("TARGETPARTYMEMBER" .. i)}) do
            SetOverrideBindingClick(partyKeys, false, key, "FSTarget" .. i + 1)
        end
    end
end

local function writeMacros()
    if InCombatLockdown() then
        return
    end
    local arena = select(2, IsInInstance()) == "arena"
    local enemies, team = arena and ns.enemies() or {}, ns.team()
    local account, character = GetNumMacros()
    local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
    for i = 1, account + character do
        local index = i <= account and i or first + i - account
        local _, _, body = GetMacroInfo(index)
        body = body and ns.markedMacro(body) or body
        -- Outside arenas numbers mean nobody, so a macro that knows another way, [], takes the target. Mates too.
        local new = body and ns.sortedMacro(body, enemies, not arena and body:find("[]", 1, true) and {} or team)
        if new and new ~= body then
            EditMacro(index, nil, nil, new)
        end
    end
    -- Keys bound to FrameSort's target buttons keep working.
    for i = 1, 3 do
        local button = _G["FSTarget" .. i] or CreateFrame("Button", "FSTarget" .. i, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("type", "target")
        button:SetAttribute("unit", team[i] and team[i].unit or "none")
    end
    bindParty()
end

local STEP, HEAD, CHOICE, NONE = 112, 54, 96, 34
-- The specs of the enemies, until one is clicked or the gates open.
local function newWindow(changed)
    local anchor = ns.anchor("healer", "Who heals?", 0, 240 - (HEAD + CHOICE + NONE) / 2, 3 * STEP + 24, HEAD + CHOICE + NONE)
    anchor.strata = "HIGH"
    anchor.place()
    anchor.fit()
    local window = CreateFrame("Frame", nil, anchor.body)
    window:SetPoint("TOPLEFT")
    window:SetPoint("TOPRIGHT")
    ns.appear(window)
    ns.healerPlace, ns.healerWindow = anchor.body, window
    local title = ns.text(window, 20, "text", "OUTLINE")
    title:SetPoint("CENTER", window, "TOP", 13, -28)
    title:SetText("Who heals?")
    ns.picture(window, "healer", 24):SetPoint("RIGHT", title, "LEFT", -7, 0)
    window.none = CreateFrame("Button", nil, window)
    window.none:SetSize(120, NONE)
    window.none.label = ns.text(window.none, 14, "soft", "OUTLINE")
    window.none.label:SetPoint("CENTER")
    window.none.label:SetText("No healer")
    window.none:SetScript("OnEnter", function() window.none.label:SetTextColor(unpack(ns.COLORS.text)) end)
    window.none:SetScript("OnLeave", function() window.none.label:SetTextColor(unpack(ns.COLORS.soft)) end)
    window.none:SetScript("OnClick", function()
        ns.markedHealer = nil
        window.closed = true
        window:Hide()
        changed()
        ns.updateFrames()
    end)
    window.none:SetPoint("BOTTOM", 0, 3)
    window.rows = {}
    for i = 1, 3 do
        local unit = "arena" .. i
        local button = CreateFrame("Button", nil, window)
        button:SetSize(STEP - 8, CHOICE)
        button.icon = ns.pickIcon(button, ICON)
        button.icon.place:SetPoint("TOP", 0, -4)
        button.sign = ns.healerSign(button.icon, 24)
        button.sign:SetPoint("CENTER", button.icon, "BOTTOMRIGHT", -4, 4)
        button.name = button.icon.word
        button.name:SetWidth(STEP - 8)
        button:SetScript("OnClick", function()
            if not ns.isSample("sorting") then
                ns.markedHealer = unit
                window.closed = true
                changed()
                ns.updateFrames()
            end
        end)
        window.rows[i] = button
    end
    return window
end

-- The large "Round Won" stands right where the window is. In the waiting room it stays away, in Solo Shuffle all the time: the
-- line at the top has the round and the wins. Unseen it would still take the mouse, and stays as long as the mouse is on it, so it also goes behind.
local away, level = false, nil
local function clearBanners(on)
    if on == away then
        return
    end
    away = on
    level = on and EventToastManagerFrame:GetFrameStrata() or level
    EventToastManagerFrame:SetAlpha(on and 0 or 1)
    EventToastManagerFrame:SetFrameStrata(on and "BACKGROUND" or level)
end

local SAMPLE = {{257, "Holy"}, {70, "Retribution"}, {102, "Balance"}}
local function drawWindow(window)
    local sample, state = ns.isSample("sorting"), matchState()
    local states = Enum.PvPMatchState
    local known = GetNumArenaOpponentSpecs()
    clearBanners(select(2, IsInInstance()) == "arena" and (C_PvP.IsSoloShuffle() and ns.isOn("match")
        or state ~= states.Engaged and state ~= states.PostRound and state ~= states.Complete))
    window:SetShown(sample or not window.closed and known > 0
        and state == states.StartUp)
    local count = sample and 3 or known
    window.none:SetShown(count < 3) -- one of three always heals
    window:SetHeight(HEAD + CHOICE + (count < 3 and NONE or 8))
    for i, button in ipairs(window.rows) do
        button:SetPoint("TOP", (i - (count + 1) / 2) * STEP, -HEAD)
        button:EnableMouse(not sample)
        local marked = sample and i == 1 or not sample and ns.markedHealer == "arena" .. i
        button.icon.choose(marked)
        button.sign:SetShown(marked)
        if sample then
            button:Show()
            button.icon.art:SetTexture((select(4, GetSpecializationInfoByID(SAMPLE[i][1]))))
            button.name:SetText(SAMPLE[i][2])
        else
            button:SetShown(i <= known)
            local info = i <= known and UnitFrameUtil.GetArenaOpponentSpecDisplayInfo(i)
            if info then
                button.icon.art:SetTexture(info.specIcon)
                button.name:SetText(info.specName)
            end
        end
    end
end

-- The specs of the own team are asked from the game one after the other.
function ns.partySpec(unit)
    return ns.sorts and specs[readable(UnitName(unit)) or ""] or nil
end

local function askSpecs()
    if asked and GetTime() - asked < 3 or InCombatLockdown() or InspectFrame and InspectFrame:IsShown() then
        return
    end
    for _, unit in ipairs({"party1", "party2"}) do
        local name = UnitExists(unit) and readable(UnitName(unit))
        if name and not specs[name] and readable(CanInspect(unit)) then
            asked = GetTime()
            NotifyInspect(unit)
            return
        end
    end
end

-- Who heals without a click. The game shows the specs of enemies but keeps them from every addon. What it does tell: the roles of
-- your mates, the classes on the scoreboard, and the names of all once the gates are open. In Solo Shuffle the same six play
-- every round and two of them heal, so whoever healed once is known from then on, also by your click.
local HEALS = {PRIEST = true, PALADIN = true, DRUID = true, SHAMAN = true, MONK = true, EVOKER = true}
local HEALER = 4 -- the role as the scoreboard has it
local heals, clicked, found, board = {}, {}, nil, nil -- [name] = whether, from the game and from you
local function learn(room)
    local told = {names = 0, classes = 0, roles = 0}
    for _, unit in ipairs({"player", "party1", "party2"}) do
        local name, role = UnitExists(unit) and ns.fullName(unit), readable(UnitGroupRolesAssigned(unit))
        if name and role and role ~= "NONE" then
            heals[name] = role == "HEALER"
        end
    end
    if room and not (board and GetTime() - board < 5) then
        board = GetTime()
        RequestBattlefieldScoreData()
    end
    for i = 1, GetNumBattlefieldScores() do
        local info = C_PvP.GetScoreInfo(i)
        local name = info and readable(info.name)
        local class, role = name and readable(info.classToken), name and readable(info.roleAssigned)
        told.classes, told.roles = told.classes + (class and 1 or 0), told.roles + (role and 1 or 0)
        if role == HEALER then
            heals[name] = true
        elseif class and not HEALS[class] then
            heals[name] = false
        end
    end
    return told
end

-- The one who heals for sure, or nil. In the waiting room only if all are there and nobody is left from the round before, who
-- would be in your team by now.
local function sureHealer(room, told)
    local shuffle, count, mates, two = C_PvP.IsSoloShuffle(), GetNumArenaOpponentSpecs(), {}, 0
    for _, unit in ipairs({"player", "party1", "party2"}) do
        mates[UnitExists(unit) and ns.fullName(unit) or ""] = true
    end
    for _, does in pairs(heals) do
        two = two + (does and 1 or 0)
    end
    local sure, left, open = nil, nil, 0
    for i = 1, count do
        local unit = "arena" .. i
        local name = ns.fullName(unit)
        if name and mates[name] or room and not name then
            return nil
        end
        told.names = told.names + (name and 1 or 0)
        local does = name and heals[name]
        if name and does == nil then
            does = clicked[name] or nil
            if not does and shuffle and two >= 2 then
                does = false
            end
        elseif not name then
            does = nil
        end
        if does then
            sure = unit
        elseif does == nil then
            left, open = unit, open + 1
        end
    end
    return sure or shuffle and count == 3 and open == 1 and left or nil
end

-- True if somebody else is marked now. A click of yours always counts more.
local function markSure(window)
    local state, states = matchState(), Enum.PvPMatchState
    if not state then
        wipe(heals)
        wipe(clicked)
        found = nil
        return false
    end
    local room = state == states.StartUp
    if not room and state ~= states.Engaged then
        return false
    end
    local told = learn(room)
    local sure = sureHealer(room, told)
    -- What the game told there, to see whether the question is needed at all.
    local notes = SlideUIProfiles.healerNotes or {}
    SlideUIProfiles.healerNotes = notes
    local note = notes[room and "room" or "open"] or {}
    notes[room and "room" or "open"] = note
    for key, value in pairs(told) do
        note[key] = math.max(note[key] or 0, value)
    end
    if ns.markedHealer and ns.markedHealer ~= found then
        local name = not room and ns.fullName(ns.markedHealer)
        if name and not clicked[name] then
            clicked[name] = true
            local word = not sure and "alone" or sure == ns.markedHealer and "same" or "other"
            note[word] = (note[word] or 0) + 1
        end
        return false
    end
    if sure == found then
        return false
    end
    note.found = (note.found or 0) + (sure and 1 or 0)
    found, ns.markedHealer = sure, sure
    if room then
        window.closed = sure ~= nil or nil
    end
    return true
end

-- In arenas and battlegrounds your key for the nearest enemy skips pets and totems.
local NEAREST, NEAREST_PLAYER = "TARGETNEARESTENEMY", "TARGETNEARESTENEMYPLAYER"
local function targetPlayers()
    local owner = CreateFrame("Frame")
    local function bind()
        if InCombatLockdown() then
            return
        end
        ClearOverrideBindings(owner)
        local _, place = IsInInstance()
        if ns.db.everydayTab and (place == "arena" or place == "pvp") then
            for _, key in ipairs({GetBindingKey(NEAREST)}) do
                SetOverrideBinding(owner, false, key, NEAREST_PLAYER)
            end
        end
    end
    owner:RegisterEvent("PLAYER_ENTERING_WORLD")
    owner:RegisterEvent("PLAYER_REGEN_ENABLED")
    owner:SetScript("OnEvent", bind)
    ns.frameGroups.targeting = {update = bind}
    bind()
end

-- The macro generator: a spell, whom it is for, extras, and the finished macro to pull out. Sign and number are those the macro
-- has on the bar later. {name, unit, sign, how the sentence below names it, code: how a macro says it}.
local WHO = {
    {name = "Target", mark = "enemies", said = "your target", code = "/cast"},
    {name = "Mouseover", unit = "mouseover", code = "@mouseover", sign = "mouseover", said = "who is under your mouse"},
    {name = "Focus", unit = "focus", code = "@focus", sign = "focus", said = "your focus"},
    {name = "Cursor", unit = "cursor", code = "@cursor", sign = "cursor", bare = true, said = "the ground at your mouse"},
    {name = "You", unit = "player", code = "@player", sign = "player", bare = true, said = "yourself"},
}
if not ns.forever then -- the numbers follow your healer in arenas
    for _, one in ipairs({{"E", "Enemy", "enemy "}, {"T", "Team", "team mate "}}) do
        for i = 1, 3 do
            WHO[#WHO + 1] = {name = one[2] .. " " .. i, unit = "none", sign = one[1] == "T" and "team" or nil, side = one[1], number = i, said = one[3] .. i, code = "#Slide " .. one[1] .. i}
        end
    end
end

-- Only what makes sense for the spell. What the lists don't know is asked from the game.
local aims
local function aimOf(spell)
    if not aims then
        aims = {}
        for aim, list in pairs(ns.AIMS) do
            for id in list:gmatch("%d+") do
                aims[tonumber(id)] = aim
            end
        end
    end
    if aims[spell] or not C_Spell.SpellHasRange(spell) then
        return aims[spell] or "none"
    end
    local enemy, friend = C_Spell.IsSpellHarmful(spell), C_Spell.IsSpellHelpful(spell)
    return enemy and friend and "both" or enemy and "enemy" or friend and "friend" or "none"
end

local FITS = {enemy = "Target Mouseover Focus E", friend = "Target Mouseover Focus You T", others = "Target Mouseover Focus T",
    both = "Target Mouseover Focus You E T", ground = "Cursor You", dead = "Target Mouseover", none = ""}
-- What the one has to be. Over a friend an attack then still goes to your target.
local IS = {enemy = "harm,nodead", friend = "help,nodead", others = "help,nodead", both = "exists,nodead", dead = "help,dead"}
local function fits(who, spell)
    if who.side == "T" and ns.teamWords()[who.number] == "You" then
        return false
    end
    return (" " .. FITS[aimOf(spell)] .. " "):find(" " .. (who.side or who.name) .. " ", 1, true) ~= nil
end

-- Your trinket with a use, but never the one that frees you.
local function trinket()
    for slot = INVSLOT_TRINKET1, ns.forever and 0 or INVSLOT_TRINKET2 do
        local item = GetInventoryItemID("player", slot)
        local use = item and select(2, C_Item.GetItemSpell(item))
        if use and use ~= 336126 then
            return (C_Item.GetItemInfo(item))
        end
    end
end
local function isBurst(spell)
    local kit = ns.callSpells
    return kit and kit.burst and kit.burst[spell] or ns.spells("burst")[spell]
end
-- While Shift is held: a second one for the same button.
local function shifted(who, spell)
    local aim = aimOf(spell)
    if aim == "enemy" then
        return who.name ~= "Focus" and "focus"
    end
    return who.name ~= "You" and (" " .. FITS[aim] .. " "):find(" You ", 1, true) and "player"
end

-- {key, name, what it does, for which macros, how a macro says it}
local EXTRAS = {
    {"target", "Fall back to target", "If nobody is there, the spell goes to your target.", function(who) return who.unit and not who.bare end, "[]"},
    {"stop", "Stop casting first", "Breaks off what you are casting, so the spell comes at once.",
        function(_, spell) return C_Spell.GetSpellInfo(spell).castTime == 0 end, "/stopcasting"}, -- one with a cast time would only stop itself
    {"shift", function(who, spell) return shifted(who, spell) == "focus" and "Shift: your focus" or "Shift: yourself" end,
        "A second one on the same button, for while you hold Shift.", shifted,
        function(who, spell) return "mod:shift,@" .. shifted(who, spell) end},
    {"off", "Press again to end it", "A second press takes the effect off you, so you can act again.",
        function(who, spell) return (aimOf(spell) == "none" or who.name == "You") and (" " .. ns.ENDS .. " "):find(" " .. spell .. " ", 1, true) end, "/cancelaura"},
    {"trinket", "Use your trinket too", "The trinket goes off with the spell. Never the one that frees you.",
        function(_, spell) return isBurst(spell) and trinket() end, function() return "/use " .. trinket() end},
}
-- picks: spell, wish: the one of WHO that was clicked, who: the one it is, picks[key of an extra] = true.
local function has(picks, key)
    for _, extra in ipairs(EXTRAS) do
        if extra[1] == key then
            return picks[key] and extra[4](picks.who, picks.spell) and true or false
        end
    end
end

-- nil where the spell itself does the same.
local function bodyOf(picks)
    local who, spell, name = picks.who, picks.spell, C_Spell.GetSpellName(picks.spell)
    local target, stop, shift, off, use = has(picks, "target"), has(picks, "stop"), has(picks, "shift"), has(picks, "off"), has(picks, "trinket")
    if not (who.unit or stop or shift or off or use) then
        return nil
    end
    local is, lines, ways = IS[aimOf(spell)], {"#showtooltip"}, ""
    if who.number then
        lines[#lines + 1] = ("#Slide %s%s%d"):format(shift and "x " or "", who.side, who.number)
    end
    if off then
        lines[#lines + 1] = "/cancelaura " .. name
    end
    if stop then
        lines[#lines + 1] = "/stopcasting"
    end
    if shift then
        ways = shifted(who, spell) == "focus" and "[mod:shift,@focus," .. is .. "]" or "[mod:shift,@player]"
    end
    if who.unit then
        ways = ways .. "[@" .. who.unit .. (who.bare and "" or "," .. (who.number and "exists,nodead" or is)) .. "]"
    end
    lines[#lines + 1] = "/cast " .. ways .. ((target or shift and not who.unit) and "[]" or "") .. ((who.unit or shift) and " " or "") .. name
    if use then
        lines[#lines + 1] = "/use " .. trinket()
    end
    return table.concat(lines, "\n")
end

-- Whom it hits. What else it does is ticked above and stands in the macro below.
local function sentenceOf(picks)
    local who, name = picks.who, C_Spell.GetSpellName(picks.spell)
    if not bodyOf(picks) then
        return "This is just the spell. Choose more above, and it becomes a macro."
    end
    local words = name
    if FITS[aimOf(picks.spell)] ~= "" then
        words = words .. " on " .. who.said
    end
    if has(picks, "target") then
        words = words .. (who.number and ", outside arenas on your target" or ", or on your target")
    elseif who.side == "E" then
        words = words .. ", only in arenas"
    end
    return words .. "."
end

-- The one there is already, whoever its number stands for at the moment, also one from before the generator told friend from enemy.
local function alike(body)
    body = body:lower():gsub("#showtooltip[^\n]*\n?", "")
    if body:find("#slide", 1, true) then
        body = body:gsub("@arena%d", "@none"):gsub("@party%d", "@none"):gsub("@player", "@none")
    end
    return (body:gsub(",harm,", ",exists,"):gsub(",help,", ",exists,"):gsub("%]%s+", "]"):gsub("%s+$", ""))
end
local function findMacro(wanted)
    local first, account, character = Constants.MacroConsts.MAX_ACCOUNT_MACROS, GetNumMacros()
    for i = 1, character + account do -- those of this character first
        local index = i <= character and first + i or i - character
        local _, _, body = GetMacroInfo(index)
        if body and alike(body) == alike(wanted) then
            return index
        end
    end
end

-- Where a new one goes: to this character, or to the general ones once it has no room left. nil without room in either.
local function roomFor()
    local account, character = GetNumMacros()
    return character < Constants.MacroConsts.MAX_CHARACTER_MACROS and "character" or account < Constants.MacroConsts.MAX_ACCOUNT_MACROS and "account" or nil
end

-- On the mouse, ready for a bar.
local function takeMacro(picks)
    local body, number = bodyOf(picks), picks.who.number
    if InCombatLockdown() then
        ns.tell("Not in combat", "Macros can be made after the fight.")
        return
    elseif not body then
        C_Spell.PickupSpell(picks.spell)
        return
    end
    if not findMacro(body) then
        local room = roomFor()
        if not room then
            ns.tell("No room for another macro", "Type /macro and delete one you no longer use.")
            return
        end
        CreateMacro(number and tostring(number) or C_Spell.GetSpellName(picks.spell):sub(1, 16), QUESTION_MARK, body, room == "character")
        if number and not ns.isOn("sorting") then
            ns.setOn("sorting", true)
            ns.tell("Targeting is on now", "It keeps the numbers right. Reload the interface once.")
        end
        writeMacros()
    end
    ClearCursor()
    PickupMacro(findMacro(body))
end

-- What your class and spec can cast, in the order of the spellbook.
local function castable()
    local list, seen, bank = {}, {}, Enum.SpellBookSpellBank.Player
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if line ~= Enum.SpellBookSkillLineIndex.General and not info.offSpecID and not info.shouldHide then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and item.spellID and not item.isPassive and not item.isOffSpec
                        and not seen[item.name] and not C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
                    seen[item.name] = true
                    local use = aimOf(item.spellID) ~= "none"
                    for _, extra in ipairs(EXTRAS) do
                        use = use or extra[4](WHO[1], item.spellID)
                    end
                    if use then
                        list[#list + 1] = item.spellID
                    end
                end
            end
        end
    end
    return list
end

-- Sign and number of whom it is for, as they stand on the button later.
local function newMark(icon)
    local over = CreateFrame("Frame", nil, icon)
    over:SetAllPoints()
    over:SetFrameLevel(icon:GetFrameLevel() + 5)
    local sign, number = over:CreateTexture(nil, "OVERLAY"), ns.text(over, 20, "text", "OUTLINE")
    sign:SetSize(20, 20)
    sign:SetPoint("TOPLEFT", 3, -3)
    number:SetPoint("BOTTOMRIGHT", -4, 3)
    return function(who)
        sign:SetShown(who.sign ~= nil)
        if who.sign then
            sign:SetTexture("Interface\\AddOns\\SlideUI\\sign_" .. who.sign)
        end
        number:SetText(who.number or "")
    end
end

local ICONS, WHO_HIGH, HEALER_HIGH, EXTRA_HIGH, DONE_HIGH, CODE = 16, 40, 54, 40, 88, 15 -- spells in a row, heights
function ns.macroPage(on)
    local kit, content = ns.kit, on.content
    local whole = content:GetWidth()
    local picks, spells, people, extras = {target = true}, {}, {}, {}
    local help = kit.button(content, "Syntax", 72, 28, function() ns.openPage("macrohelp") end)
    help:SetPoint("TOPRIGHT", 0, -on.y - 13)
    kit.heading(on, "1. Pick a spell")
    local top, step = on.y + 4, whole / ICONS
    local rows = math.max(3, math.ceil(#castable() / ICONS))
    for i = 1, rows * ICONS do
        local spell = CreateFrame("Button", nil, content)
        spell:SetSize(step - 6, step - 6)
        spell:SetPoint("TOPLEFT", 3 + (i - 1) % ICONS * step, -top - math.floor((i - 1) / ICONS) * step)
        spell.icon = ns.flatIcon(spell, step - 6)
        spell.icon:SetAllPoints()
        spell.icon:EnableMouse(false)
        spell.icon.cooldown:Hide()
        spell.ring = ns.block(spell, "blue", "BACKGROUND")
        spell.ring:SetPoint("TOPLEFT", -3, 3)
        spell.ring:SetPoint("BOTTOMRIGHT", 3, -3)
        spell:SetScript("OnClick", function()
            picks.spell = spell.id
            kit.refresh()
        end)
        spell:SetScript("OnEnter", function()
            GameTooltip:SetOwner(spell, "ANCHOR_TOP")
            GameTooltip:SetSpellByID(spell.id)
            GameTooltip:Show()
        end)
        spell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        spells[i] = spell
    end
    local first, second = ns.text(content, 19, "text"), ns.text(content, 19, "text")
    first:SetText("2. Who is it for?")

    for i, who in ipairs(WHO) do
        local tile = kit.button(content, who.name, 100, WHO_HIGH, function()
            picks.wish = who
            kit.refresh()
        end)
        tile.label:ClearAllPoints()
        tile.more, tile.code = ns.text(tile, 11, "text"), ns.text(tile, 11, "soft")
        tile.more:SetPoint("TOPLEFT", 32, -22)
        tile.code:SetPoint("BOTTOMLEFT", 32, 7)
        tile.code:SetText(who.code)
        if who.number then
            local number = ns.text(tile, 19, "text")
            number:SetPoint("CENTER", tile, "LEFT", 17, 0)
            number:SetText(who.number)
        elseif who.sign then
            local sign = tile:CreateTexture(nil, "ARTWORK")
            sign:SetTexture("Interface\\AddOns\\SlideUI\\sign_" .. who.sign)
            sign:SetSize(20, 20)
            sign:SetPoint("CENTER", tile, "LEFT", 17, 0)
        else
            ns.sign(tile, who.mark, 18):SetPoint("CENTER", tile, "LEFT", 17, 0)
        end
        tile.tick = ns.sign(tile, "check", 14, "lightblue")
        tile.tick:SetPoint("TOPRIGHT", -3, -3)
        people[i] = tile
    end
    local third = (whole + 8) / 3
    for i, extra in ipairs(EXTRAS) do
        local tile = kit.button(content, "", third - 8, EXTRA_HIGH, function()
            picks[extra[1]] = not picks[extra[1]] or nil
            kit.refresh()
        end)
        tile.label:ClearAllPoints()
        tile.label:SetPoint("TOPLEFT", 34, -6)
        tile.code = ns.text(tile, 11, "soft")
        tile.code:SetPoint("BOTTOMLEFT", 34, 7)
        tile.code:SetWidth(third - 8 - 40)
        tile.code:SetJustifyH("LEFT")
        local box = ns.box(CreateFrame("Frame", nil, tile), "track")
        box:SetSize(16, 16)
        box:SetPoint("LEFT", 10, 0)
        tile.tick = ns.sign(box, "check", 16, "lightblue")
        tile.tick:SetPoint("CENTER")
        tile:HookScript("OnEnter", function()
            GameTooltip:SetOwner(tile, "ANCHOR_TOP")
            GameTooltip:SetText(extra[3], 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        tile:HookScript("OnLeave", function() GameTooltip:Hide() end)
        extras[i] = tile
    end

    -- Always in sight at the lower edge, however many spells there are.
    local done = ns.box(CreateFrame("Frame", nil, content), "raised")
    done:SetSize(whole, DONE_HIGH)
    done:SetPoint("BOTTOMLEFT", on.page)
    done:SetFrameLevel(content:GetFrameLevel() + 30)
    done:EnableMouse(true)
    local take = CreateFrame("Button", nil, done)
    ns.shine(take, 68, 68)
    take:SetPoint("TOPLEFT", 20, -10)
    local icon = ns.flatIcon(take.front, 60)
    icon:SetPoint("CENTER")
    icon:EnableMouse(false)
    icon.cooldown:Hide()
    local mark = newMark(icon)
    take:RegisterForDrag("LeftButton")
    take:SetScript("OnDragStart", function() takeMacro(picks) end)
    take:SetScript("OnClick", function() takeMacro(picks) end)
    local title, words = ns.text(done, 17, "text"), ns.text(done, 13, "soft")
    title:SetPoint("TOPLEFT", 106, -10)
    words:SetPoint("TOPLEFT", 106, -32)
    words:SetWidth(whole - 118)
    words:SetJustifyH("LEFT")
    words:SetWordWrap(true)
    -- The macro itself, word for word as it goes into the game.
    local code = ns.box(CreateFrame("Frame", nil, done), "track")
    code:SetPoint("TOPLEFT", words, "BOTTOMLEFT", 0, -7)
    code.lines = {}
    local copy = kit.button(done, "Copy", 58, 24, function() ns.copyText(bodyOf(picks), 120) end)
    copy:SetPoint("TOPRIGHT", -12, -8)
    local filled = ns.text(done, 11, "soft")
    filled:SetPoint("TOPLEFT", code, "BOTTOMLEFT", 0, -5)
    filled:SetText("Slide UI puts the right player in place of @none, anew in every arena.")
    local function writeCode(body)
        local high, count = 0, 0
        for line in (body or ""):gmatch("[^\n]+") do
            count = count + 1
            local text = code.lines[count] or ns.text(code, 12)
            code.lines[count] = text
            text:SetWidth(whole - 118 - 20)
            text:SetJustifyH("LEFT")
            text:SetWordWrap(true)
            text:SetText(line)
            text:SetTextColor(unpack(ns.COLORS[line:find("^#Slide") and "lightblue" or "text"]))
            text:SetPoint("TOPLEFT", 10, -6 - high)
            high = high + math.max(CODE, text:GetStringHeight() + 3)
        end
        for i, text in ipairs(code.lines) do
            text:SetShown(i <= count)
        end
        code:SetSize(whole - 118, high + 10)
        code:SetShown(count > 0)
        copy:SetShown(count > 0)
        return count > 0 and high + 10 or 0
    end
    local changes = CreateFrame("Frame", nil, done) -- a macro deleted in the game's window makes room
    changes:RegisterEvent("UPDATE_MACROS")
    changes:SetScript("OnEvent", function()
        if done:IsVisible() then
            kit.refresh()
        end
    end)

    kit.control(function()
        local list = castable()
        if not tContains(list, picks.spell) then
            picks.spell = list[1]
        end
        for i, spell in ipairs(spells) do
            spell.id = list[i]
            spell:SetShown(list[i] ~= nil)
            spell.ring:SetShown(list[i] == picks.spell)
            if list[i] then
                spell.icon.art:SetTexture(C_Spell.GetSpellTexture(list[i]))
            end
        end
        for _, part in ipairs({done, first, second}) do
            part:SetShown(picks.spell ~= nil)
        end
        if not picks.spell then
            for _, group in ipairs({people, extras}) do
                for _, tile in ipairs(group) do
                    tile:Hide()
                end
            end
            return
        end
        picks.who = WHO[1]
        for _, who in ipairs({WHO[2], WHO[4], picks.wish}) do -- the mouse is what most make a macro for
            picks.who = fits(who, picks.spell) and who or picks.who
        end

        local y = top + math.max(3, math.ceil(#list / ICONS)) * step + 6
        local mates, shown, place, side = ns.teamWords(), 0, 0, nil
        for _, who in ipairs(WHO) do
            shown = shown + (fits(who, picks.spell) and 1 or 0)
        end
        first:SetShown(shown > 0)
        first:SetPoint("TOPLEFT", 0, -y - 12)
        y = y + (shown > 0 and 42 or 0)
        local function moreOf(who)
            return who.side == "T" and mates[who.number] or who.side == "E" and who.number == ns.saved.enemyHealer and "Enemy healer" or ""
        end
        local high = WHO_HIGH
        for i, tile in ipairs(people) do
            local who = WHO[i]
            local lit = who == picks.who
            tile:SetShown(fits(who, picks.spell))
            if tile:IsShown() then
                if who.side ~= side then -- enemies and mates in a line of their own each
                    y, place, side, high = y + (place > 0 and high + 8 or 0), 0, who.side, WHO_HIGH
                    for _, one in ipairs(WHO) do
                        high = one.side == side and fits(one, picks.spell) and moreOf(one) ~= "" and HEALER_HIGH or high
                    end
                end
                local wide = (whole + 8) / 4
                tile:SetSize(wide - 8, high)
                tile:SetPoint("TOPLEFT", place * wide, -y)
                place = place + 1
                tile.more:SetText(moreOf(who))
                tile.label:SetPoint("TOPLEFT", 32, -6)
                tile.code:SetPoint("BOTTOMLEFT", 32, moreOf(who) == "" and high - 33 or 7)
                tile.tick:SetShown(lit)
                ns.tint(tile.edge, ns.COLORS[lit and "blue" or "edge"])
            end
        end
        y = y + (shown > 0 and high + 8 or 0)

        place = 0
        for i, tile in ipairs(extras) do
            local extra = EXTRAS[i]
            tile:SetShown(extra[4](picks.who, picks.spell) and true or false)
            if tile:IsShown() then
                tile.label:SetText(type(extra[2]) == "string" and extra[2] or extra[2](picks.who, picks.spell))
                tile.label:SetTextColor(unpack(ns.COLORS[picks[extra[1]] and "text" or "soft"]))
                tile.code:SetText(type(extra[5]) == "string" and extra[5] or extra[5](picks.who, picks.spell))
                tile.tick:SetShown(picks[extra[1]] == true)
                tile:SetPoint("TOPLEFT", place % 3 * third, -y - (shown > 0 and 38 or 42) - math.floor(place / 3) * (EXTRA_HIGH + 8))
                place = place + 1
            end
        end
        second:SetShown(place > 0)
        second:SetText(shown > 0 and "3. Extras" or "2. Extras")
        second:SetPoint("TOPLEFT", 0, -y - (shown > 0 and 8 or 12))
        y = y + (place > 0 and 38 + math.ceil(place / 3) * (EXTRA_HIGH + 8) or 0)

        icon.art:SetTexture(C_Spell.GetSpellTexture(picks.spell))
        mark(picks.who)
        local body = bodyOf(picks)
        local room = body and (findMacro(body) and "there" or roomFor() or "none")
        title:SetText(room == "none" and "No room for another macro" or body and "Your macro: drag it onto a bar" or "Drag it onto a bar")
        words:SetText(room == "none" and "You have all the macros the game allows. Type /macro, delete one you no longer use, and this one can be dragged out."
            or sentenceOf(picks) .. (room == "account" and " This character has no room left, so it goes to your general macros." or ""))
        take:SetAlpha(room == "none" and 0.35 or 1)
        local bottom = 32 + words:GetStringHeight() + 7 + writeCode(body)
        filled:SetShown(body ~= nil and picks.who.number ~= nil)
        done:SetHeight(math.max(DONE_HIGH, bottom + (filled:IsShown() and 26 or 10)))
        content:SetHeight(y + done:GetHeight() + 12)
    end)
    on.y = top + rows * step + 6 + 42 + 2 * (WHO_HIGH + 8) + 38 + 2 * (EXTRA_HIGH + 8) + 2 * DONE_HIGH + 12
end

-- In the game's own macro window, where most look first: in the gap between its buttons at the bottom.
function ns.startMacros()
    EventUtil.ContinueOnAddOnLoaded("Blizzard_MacroUI", function()
        local open = CreateFrame("Button", "SlideUIMacroButton", MacroFrame, "UIPanelButtonTemplate")
        open:SetSize(88, 22)
        open:SetPoint("LEFT", MacroDeleteButton, "RIGHT", 2, 0)
        open:SetText("Generator")
        open:SetScript("OnClick", function() ns.openPage("macros") end)
        open:SetScript("OnEnter", function()
            GameTooltip:SetOwner(open, "ANCHOR_TOP")
            GameTooltip:SetText("Macro generator", 1, 1, 1)
            GameTooltip:AddLine("Pick a spell and who it is for, and Slide UI writes the macro.", nil, nil, nil, true)
            GameTooltip:Show()
        end)
        open:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
end

-- {name, small words, whom the spell has to fit, text}. The spell is one of your own.
local EXAMPLES = {
    {"Mouseover", "Your target if nobody is there", "Mouseover", "/cast [@mouseover,exists,nodead][] %s"},
    {"Shift for your focus", "Two on one button", "Focus E", "/cast [mod:shift,@focus,harm,nodead][] %s"},
    {"On the ground", "At once at the mouse", "Cursor", "/cast [@cursor] %s"},
    {"Shift for you", "On you while Shift is held", "You", "/cast [mod:shift,@player][] %s"},
    {"Enemy 1", "In arenas. Outside, your target", "Enemy 1", "#Slide E1\n/cast [@none,exists,nodead][] %s", true},
    {"Enemy healer", "Whatever number it has", "Enemy 1", "#Slide EH\n/cast [@none,exists,nodead][] %s", true},
    {"Your healer", "The same for your team", "Mouseover T", "#Slide H\n/cast [@none,exists,nodead][] %s", true},
}
-- {what is written, what it means}, true: only where numbers are.
local WORDS = {
    {"@mouseover", "who is under the mouse"}, {"@cursor", "on the ground at the mouse"}, {"@player", "you"}, {"@focus", "your focus"},
    {"[]", "otherwise your target"}, {"mod:shift", "while Shift is held"}, {"harm", "only if it is an enemy"}, {"help", "only if it is a friend"},
    {"#Slide E1", "enemy 1, also E2 and E3", true}, {"#Slide EH", "the enemy healer", true},
    {"#Slide T2", "team mate 2, also T1 and T3", true}, {"#Slide H", "your healer", true},
}
local function exampleFor(aim)
    for _, spell in ipairs(castable()) do
        local whom = FITS[aimOf(spell)]
        if aim == "Mouseover T" and whom:find(" T") or aim == "Enemy 1" and whom:find(" E") or whom:find(aim, 1, true) then
            return C_Spell.GetSpellName(spell)
        end
    end
end

function ns.macroHelp(on)
    local kit, content = ns.kit, on.content
    local whole = content:GetWidth()
    kit.button(content, "Back to the generator", 180, 26, function() ns.openPage("macros") end):SetPoint("TOPLEFT")
    on.y = 34
    kit.heading(on, "Syntax")
    local place = 0
    for _, word in ipairs(WORDS) do
        if not (word[3] and ns.forever) then
            local x, y = place % 2 * whole / 2, on.y + math.floor(place / 2) * 28 + 6
            local what, means = ns.text(content, 13, "lightblue"), ns.text(content, 13, "soft")
            what:SetPoint("TOPLEFT", x, -y)
            what:SetText(word[1])
            means:SetPoint("TOPLEFT", x + 108, -y)
            means:SetText(word[2])
            place = place + 1
        end
    end
    on.y = on.y + math.ceil(place / 2) * 28 + 12
    content:SetHeight(on.y)
    if not ns.forever then
        kit.tell(on, "#Slide fills in the first @ of the macro, anew in every arena. For two of them write two words: #Slide E1 E2")
    end
    kit.heading(on, "Examples")
    for _, one in ipairs(EXAMPLES) do
        local spell = not (one[5] and ns.forever) and exampleFor(one[3])
        if spell then
            local body = "#showtooltip\n" .. one[4]:format(spell)
            local frame = kit.row(on, one[1])
            local high = 22 + 15 * select(2, body:gsub("\n", "\n")) + 15
            frame:SetHeight(high + 12)
            on.y = on.y + high + 12 - 42
            local small = ns.text(frame, 12, "soft")
            small:SetPoint("TOPLEFT", 0, -32)
            small:SetWidth(170)
            small:SetJustifyH("LEFT")
            small:SetWordWrap(true)
            small:SetText(one[2])
            local box = ns.box(CreateFrame("Frame", nil, frame), "track")
            box:SetPoint("TOPLEFT", 184, -6)
            box:SetSize(whole - 184 - 76, high)
            local line = 0
            for words in body:gmatch("[^\n]+") do
                local text = ns.text(box, 12, words:find("^#Slide") and "lightblue" or "text")
                text:SetPoint("TOPLEFT", 10, -9 - line * 15)
                text:SetText(words)
                line = line + 1
            end
            kit.button(frame, "Copy", 64, 26, function() ns.copyText(body, 120) end):SetPoint("RIGHT")
        end
    end
    content:SetHeight(on.y)
end

local function start()
    targetPlayers()
    if FrameSortApi then
        return
    end
    ns.sorts = true
    local window
    local function changed()
        drawWindow(window)
        writeMacros()
    end
    window = newWindow(changed)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PVP_MATCH_STATE_CHANGED", "ARENA_PREP_OPPONENT_SPECIALIZATIONS",
            "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_REGEN_ENABLED", "INSPECT_READY", "PLAYER_SPECIALIZATION_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit)
        local states, state = Enum.PvPMatchState, matchState()
        if event == "INSPECT_READY" then
            for _, mate in ipairs({"party1", "party2"}) do
                local name, spec = readable(UnitName(mate)), readable(GetInspectSpecialization(mate))
                if name and spec and spec > 0 then
                    specs[name] = spec
                end
            end
            changed()
            ns.updateFrames()
            return
        elseif event == "PLAYER_SPECIALIZATION_CHANGED" then
            local name = readable(unit) and readable(UnitName(unit))
            if name then
                specs[name] = nil
            end
            return
        elseif event == "PLAYER_ENTERING_WORLD" or event == "PVP_MATCH_STATE_CHANGED" and (state == states.PostRound or state == states.Complete) then
            ns.markedHealer, window.closed, found = nil, nil, nil
        end
        changed()
    end)
    local stood
    C_Timer.NewTicker(1, function()
        askSpecs()
        if markSure(window) then
            changed()
            ns.updateFrames()
        end
        -- Between the rounds of a shuffle the team changes, and the roles may come without an event.
        if not InCombatLockdown() then
            local names = {}
            for _, list in ipairs({ns.team(), select(2, IsInInstance()) == "arena" and ns.enemies() or {}}) do
                for _, entry in ipairs(list) do
                    names[#names + 1] = entry.unit
                end
            end
            local now = table.concat(names, " ")
            if now ~= stood then
                stood = now
                writeMacros()
            end
        end
        drawWindow(window)
    end)
    ns.frameGroups.healer = {update = function() drawWindow(window) end}
    changed()
end

local function page(on)
    ns.orderPage(on, true, true)
    ns.kit.toggle(on, "everydayTab", "Smart Tab targeting", "Tab skips pets and totems in arenas and battlegrounds.")
end

ns.module({key = "sorting", name = "Targeting", text = "Who is number 1, 2 and 3, on frames and in macros. Tab only hits players.", default = false, start = start, page = page})
