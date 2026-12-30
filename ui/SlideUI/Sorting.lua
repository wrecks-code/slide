-- Marks the enemy healer with one click before the gates open and writes the order into macros: a macro with the line
-- "#arena1" gets your enemy 1 wherever it says @arena1, "#party1" is your first team mate. FrameSort's "#FrameSort EF1" and "F2" work as
-- well, and "#Slide E1" from before, so no macro has to change. Does nothing while FrameSort itself runs.
local _, ns = ...
local readable = ns.readable
local ICON, QUESTION_MARK = 56, "INV_Misc_QuestionMark"
local LONGEST = 255 -- letters of a macro: the game would cut off the rest for good
local specs, asked = {}, nil -- [name of a mate] = spec

local function matchState()
    return select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState()) or nil
end

local function unitFor(word, enemies, team)
    local kind, number = word:lower():match("^(%a+)(%d*)$")
    number = tonumber(number) or 1
    if kind == "p" then
        for _, entry in ipairs(team) do
            number = number - (entry.unit == "player" and 0 or 1)
            if number == 0 then
                return entry.unit
            end
        end
        return "none"
    end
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

-- [mark] = the word for it, named as the game does. RENAMED: how three of them were called for a while before 0.8.1.
local MARKS = {arena = "e", enemyhealer = "eh", party = "p", friendlyhealer = "h", enemy = "e", mate = "p", healer = "h"}
local RENAMED = {enemy = "arena", mate = "party", healer = "friendlyhealer"}
local function marksOf(body)
    local words = {}
    for line in body:gmatch("[^\n]+") do
        for name, number in (line:find("^#") and line:lower() or ""):gmatch("#(%a+)%s?(%d*)") do
            if MARKS[name] then
                words[#words + 1] = MARKS[name] .. number
            end
        end
    end
    return #words > 0 and words or nil
end

-- Whoever a mark may stand for: only these change, one mark after the other, and the last one for all that are left.
local function isPlace(unit)
    unit = unit:lower()
    return unit == "none" or unit:find("^arena%d$") ~= nil or unit:find("^party%d$") ~= nil
end
local function fill(body, units)
    local at = 0
    return (body:gsub("@([^%s,%]]+)", function(old)
        if isPlace(old) then
            at = at + 1
            local unit = units[math.min(at, #units)]
            return unit ~= "x" and "@" .. unit or nil
        end
    end))
end

-- The new text of a macro, or nil if it carries no mark.
function ns.sortedMacro(body, enemies, team)
    local marks = marksOf(body)
    if marks then
        for i, word in ipairs(marks) do
            local unit = unitFor(word, enemies, team)
            marks[i] = unit == "player" and "none" or unit -- it wouldn't be known as a place any more
        end
        return fill(body, marks)
    end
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
local PARTY = {party1 = "P1", party2 = "P2"}
function ns.markedMacro(body)
    if ns.forever or not body:find("@party[12]") or marksOf(body) or body:find("#[Ss][Ll][Ii][Dd][Ee]") or body:find("#[Ff][Rr][Aa][Mm][Ee][Ss][Oo][Rr][Tt]") or body:find("#[Ff][Ss] ") then
        return nil
    end
    local words, marks, plain = {}, {}, true
    for unit in body:gmatch("@([^%s,%]]+)") do
        words[#words + 1] = PARTY[unit] or "x"
        marks[#marks + 1] = PARTY[unit] and "#party" .. unit:sub(-1) or nil
        plain = plain and (PARTY[unit] ~= nil or not isPlace(unit))
    end
    local mark = (plain and table.concat(marks, " ") or "#Slide " .. table.concat(words, " ")) .. "\n"
    local first = body:match("^#showtooltip[^\n]*\n") or ""
    local new = first .. mark .. body:sub(#first + 1)
    return #new <= LONGEST and new or nil
end

-- Up to 0.8.1 the numbers of the team counted you as well, so your mates were 2 and 3. Also the new name, if it was the number.
function ns.matedMacro(name, body)
    local own, changed = ns.ownPlace(), false
    local new = body:gsub("#[Ss][Ll][Ii][Dd][Ee][^\n]*", function(mark)
        return (mark:gsub("%f[%w][Tt](%d)%f[%W]", function(number)
            local mate = tonumber(number) - (tonumber(number) > own and 1 or 0)
            if tonumber(number) == own or mate < 1 or mate > 2 then
                return
            end
            changed = true
            name = name == number and tostring(mate) or name
            return "P" .. mate
        end))
    end, 1)
    if changed then
        return new, name
    end
end

-- "#Slide x E1" from before as "#arena1", if that means the same.
local NEAT = {e = "#arena", eh = "#enemyhealer", p = "#party", h = "#friendlyhealer"}
function ns.neatMacro(body)
    if marksOf(body) then
        local new = body:gsub("%f[^\n%z]#[^\n]*", function(line)
            return (line:gsub("#(%a+)", function(name)
                return RENAMED[name:lower()] and "#" .. RENAMED[name:lower()]
            end))
        end)
        return new ~= body and new or nil
    end
    local mark = body:match("#[Ss][Ll][Ii][Dd][Ee]([^\n]*)")
    if not mark then
        return nil
    end
    local words, marks = {}, {}
    for word in mark:lower():gmatch("%w+") do
        words[#words + 1] = word
    end
    local at = 0
    for unit in body:gmatch("@([^%s,%]]+)") do
        at = at + 1
        local kind, number = (words[at] or "x"):match("^(%a+)(%d*)$")
        if (kind ~= nil and NEAT[kind] ~= nil) ~= isPlace(unit) then
            return nil
        elseif NEAT[kind] then
            marks[#marks + 1] = NEAT[kind] .. number
        end
    end
    if #marks == 0 or #words > at then
        return nil
    end
    return (body:gsub("#[Ss][Ll][Ii][Dd][Ee][^\n]*", function() return table.concat(marks, " ") end, 1))
end

-- Without us nobody writes the names any more: numbers stand for whom the game calls that, and the mark of markedMacro goes.
local PLAIN = {t1 = "player", t2 = "party1", t3 = "party2", f1 = "player", f2 = "party1", f3 = "party2", p1 = "party1", p2 = "party2"}
for i = 1, 3 do
    for _, word in ipairs({"e", "ef", "enemyframe"}) do
        PLAIN[word .. i] = "arena" .. i
    end
    PLAIN["frame" .. i] = PLAIN["t" .. i]
end
function ns.plainMacro(body)
    local marks = marksOf(body)
    if marks then
        local mates = true
        for i, word in ipairs(marks) do
            marks[i], mates = PLAIN[word] or "x", mates and word:find("^p") ~= nil
        end
        local new = fill(body, marks)
        return mates and new:gsub("#[MmPp][Aa][RrTt][TtEe][^\n]*\n?", "", 1) or new
    end
    local mark, words = body:match("(#[Ss][Ll][Ii][Dd][Ee]([^\n]*)\n?)")
    words = words or body:match("#[Ff][Rr][Aa][Mm][Ee][Ss][Oo][Rr][Tt]([^\n]*)") or body:match("#[Ff][Ss] ([^\n]*)")
    if not words then
        return nil
    end
    local units, own = {}, mark ~= nil
    for word in words:gmatch("%w+") do
        word = word:lower()
        units[#units + 1] = PLAIN[word] or "x"
        own = own and (word == "x" or word == "t2" or word == "t3" or word == "p1" or word == "p2")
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
        if new and new ~= body and strlenutf8(new) <= LONGEST then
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
            SetOverrideBindingClick(partyKeys, false, key, "SlideUIMate" .. i)
        end
    end
end

local function writeMacros()
    if InCombatLockdown() then
        return
    end
    local arena = select(2, IsInInstance()) == "arena"
    local enemies, team, mates = arena and ns.enemies() or {}, ns.team(), ns.mates()
    local account, character = GetNumMacros()
    local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
    -- A new name sorts the list anew, so after each it is looked through from the start.
    local i = 1
    while i <= account + character do
        local index = i <= account and i or first + i - account
        local name, _, body = GetMacroInfo(index)
        local new, called = nil, nil
        if body then
            new, called = ns.matedMacro(name, body)
            local neat = ns.neatMacro(new or body)
            new = neat and strlenutf8(neat) <= LONGEST and neat or new
        end
        i = i + 1
        if new then
            EditMacro(index, called, nil, new)
            i = 1
        end
    end
    for i = 1, account + character do
        local index = i <= account and i or first + i - account
        local _, _, body = GetMacroInfo(index)
        body = body and ns.markedMacro(body) or body
        -- Outside arenas numbers mean nobody, so a macro that knows another way, [], takes the target. Mates too.
        local new = body and ns.sortedMacro(body, enemies, not arena and body:find("[]", 1, true) and {} or team)
        if new and new ~= body and strlenutf8(new) <= LONGEST then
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
    for i = 1, 2 do
        local button = _G["SlideUIMate" .. i] or CreateFrame("Button", "SlideUIMate" .. i, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("type", "target")
        button:SetAttribute("unit", mates[i] and mates[i].unit or "none")
    end
    bindParty()
end

local STEP, HEAD, CHOICE, NONE = 112, 54, 96, 34
-- The specs of the enemies, until one is clicked or the gates open.
local function newWindow(changed)
    local anchor = ns.anchor("healer", "Healer selection", 0, 253 - (HEAD + CHOICE + NONE) / 2, 3 * STEP + 24, HEAD + CHOICE + NONE, true)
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
    title:SetText("Select enemy healer")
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
            if not ns.isSample("healer") then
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
    local sample, state = ns.isSample("healer"), matchState()
    local states = Enum.PvPMatchState
    local known = GetNumArenaOpponentSpecs()
    clearBanners(select(2, IsInInstance()) == "arena" and (C_PvP.IsSoloShuffle() and ns.isOn("match")
        or state ~= states.Engaged and state ~= states.PostRound and state ~= states.Complete))
    window:SetShown(sample or ns.saved.askHealer and not window.closed and known > 0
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

-- The macro builder: a spell, whom it is for, what else it does, and the finished macro to pull out. Sign and number are those
-- the macro has on the bar later. {name, unit, sign, what stands on the page, what it is called in a macro, how the sentence says it}.
local WHO = {
    {name = "Target", mark = "enemies", label = "Your target", word = "normal", said = "on your target"},
    {name = "Mouseover", unit = "mouseover", sign = "mouseover", label = "Under your mouse", word = "mouseover", said = "on whoever is under your mouse"},
    {name = "Focus", unit = "focus", sign = "focus", label = "Your focus", word = "focus", said = "on your focus"},
    {name = "Cursor", unit = "cursor", sign = "cursor", bare = true, label = "At your mouse", word = "cursor", said = "at your mouse"},
    {name = "You", unit = "player", sign = "player", bare = true, label = "Yourself", word = "player", said = "on yourself"},
}
if not ns.forever then -- the numbers follow your healer in arenas
    for i = 1, 3 do
        WHO[#WHO + 1] = {name = "Arena " .. i, unit = PLAIN["e" .. i], side = "E", number = i, said = "on arena " .. i}
    end
    for i = 1, 2 do
        WHO[#WHO + 1] = {name = "Party " .. i, unit = "party" .. i, sign = "team", side = "T", number = i, said = "on party " .. i}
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

ns.aimOf = aimOf

local FITS = {enemy = "Target Mouseover Focus E", friend = "Target Mouseover Focus You T", others = "Target Mouseover Focus T",
    both = "Target Mouseover Focus You E T", ground = "Cursor You", dead = "Target Mouseover", none = ""}
-- What the one has to be. Over a friend an attack then still goes to your target.
local IS = {enemy = "harm,nodead", friend = "help,nodead", others = "help,nodead", both = "exists,nodead", dead = "help,dead"}
local function fits(who, spell)
    return (" " .. FITS[aimOf(spell)] .. " "):find(" " .. (who.side or who.name) .. " ", 1, true) ~= nil
end

-- Your trinket with a use, but never the one that frees you. Its name and its slot.
local function trinket()
    for slot = INVSLOT_TRINKET1, ns.forever and 0 or INVSLOT_TRINKET2 do
        local item = GetInventoryItemID("player", slot)
        local use = item and select(2, C_Item.GetItemSpell(item))
        if use and use ~= 336126 then
            return (C_Item.GetItemInfo(item)), slot
        end
    end
end
local function isBurst(spell)
    local kit = ns.callSpells
    return kit and kit.burst and kit.burst[spell] or ns.spells("burst")[spell] or (" " .. ns.BURSTS .. " "):find(" " .. spell .. " ", 1, true)
end
-- While Shift is held: a second one for the same button.
local function shifted(who, spell)
    local aim = aimOf(spell)
    if aim == "enemy" then
        return who.name ~= "Focus" and "focus"
    end
    return who.name ~= "You" and (" " .. FITS[aim] .. " "):find(" You ", 1, true) and "player"
end

-- What else it does: {key, name, what that means, for which macros}
local EXTRAS = {
    {"target", function(who) return (who.number and "Elsewhere" or "Nobody there") .. ": your target" end, "Without this the button does nothing then.",
        function(who) return who.unit and not who.bare end},
    {"stop", "Stop casting first", "Breaks off what you are casting, so the spell comes at once.",
        function(_, spell) return C_Spell.GetSpellInfo(spell).castTime == 0 end}, -- one with a cast time would only stop itself
    {"shift", function(who, spell) return "Shift: " .. (shifted(who, spell) == "focus" and "your focus" or aimOf(spell) == "ground" and "at your feet" or "yourself") end,
        "A second one on the same button, for while you hold Shift.", shifted},
    {"off", "Press again to end it", "A second press takes the effect off you, so you can act again.",
        function(who, spell) return (aimOf(spell) == "none" or who.name == "You") and (" " .. ns.ENDS .. " "):find(" " .. spell .. " ", 1, true) end},
    {"trinket", "Use your trinket too", "The trinket goes off with the spell. Never the one that frees you.",
        function(_, spell) return isBurst(spell) and trinket() end},
}
-- picks: spell, wish: the one of WHO that was clicked, who: the one it is, picks[key of an extra] = true.
local function has(picks, key)
    for _, extra in ipairs(EXTRAS) do
        if extra[1] == key then
            return picks[key] and extra[4](picks.who, picks.spell) and true or false
        end
    end
end

-- nil where the spell itself does the same. mark: paints what comes from a tick.
local function bodyOf(picks, mark)
    local who, spell, name = picks.who, picks.spell, C_Spell.GetSpellName(picks.spell)
    local target, stop, shift, off, use = has(picks, "target"), has(picks, "stop"), has(picks, "shift"), has(picks, "off"), has(picks, "trinket")
    if not (who.unit or stop or shift or off or use) then
        return nil
    end
    mark = mark or function(words) return words end
    local is, lines, ways = IS[aimOf(spell)], {"#showtooltip"}, ""
    if who.number then
        lines[#lines + 1] = (who.side == "T" and "#party" or "#arena") .. who.number
    end
    if off then
        lines[#lines + 1] = mark("/cancelaura " .. name)
    end
    if stop then
        lines[#lines + 1] = mark("/stopcasting")
    end
    if shift then
        ways = mark(shifted(who, spell) == "focus" and "[mod:shift,@focus," .. is .. "]" or "[mod:shift,@player]")
    end
    if who.unit then
        ways = ways .. "[@" .. who.unit .. (who.bare and "" or "," .. (who.number and "exists,nodead" or is)) .. "]"
    end
    lines[#lines + 1] = "/cast " .. ways .. ((target or shift and not who.unit) and mark("[]") or "") .. ((who.unit or shift) and " " or "") .. name
    if use then
        lines[#lines + 1] = mark("/use " .. trinket())
    end
    return table.concat(lines, "\n")
end

local function heals(who)
    return who.side == "E" and who.number == ns.saved.enemyHealer or who.side == "T" and ns.mateWords()[who.number] == "Your healer"
end

-- What a press does. Second: and what it does with Shift.
local function sentenceOf(picks)
    local who, aim, words = picks.who, aimOf(picks.spell), C_Spell.GetSpellName(picks.spell)
    if FITS[aim] == "" then
        return words, ""
    end
    local feet = aim == "ground" and "at your feet"
    words = words .. " " .. (who.name == "You" and feet or who.said)
    if who.number then
        words = words .. (heals(who) and (who.side == "E" and ", their healer" or ", your healer") or "") .. (has(picks, "target") and "" or ", only in arenas")
    end
    return words .. ".", has(picks, "shift") and " With Shift " .. (shifted(who, picks.spell) == "focus" and "on your focus" or feet or "on yourself") .. "." or ""
end

-- The one there is already, whoever its number stands for at the moment, also one from before the builder told friend from enemy.
local function alike(body)
    body = (ns.neatMacro(body) or body):lower():gsub("#showtooltip[^\n]*\n?", "")
    if marksOf(body) then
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

-- A macro's name has room for 16 bytes, and none may end within a letter.
local function shortName(name)
    local last = 16
    while #name > last and name:byte(last + 1) >= 128 and name:byte(last + 1) < 192 do
        last = last - 1
    end
    return name:sub(1, last)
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
        CreateMacro(number and tostring(number) or shortName(C_Spell.GetSpellName(picks.spell)), QUESTION_MARK, body, room == "character")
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

ns.castable = castable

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

local ICONS, FRAME, BETWEEN, GAP, STEP_HIGH = 16, 32, 5, 18, 38 -- spells in a row, then sizes
-- Made-up players for the small frames: a healer and two who aren't.
local PLAYERS = {E = {{"PRIEST", 257}, {"PALADIN", 70}, {"DRUID", 102}}, T = {{"SHAMAN", 264}, {"DEATHKNIGHT", 251}, {"MAGE", 64}}}

-- One to click for each of WHO. draw(lit, short): short leaves out what it is called in a macro.
local function newWho(content, who, click)
    local tile = CreateFrame("Button", nil, content)
    tile:SetHeight(FRAME)
    tile:SetScript("OnClick", click)
    tile.who = who
    if who.number then -- drawn like the frames in an arena
        local icon, bar = ns.flatIcon(tile, FRAME), ns.bar(tile, 100, FRAME, "enemies")
        icon:SetPoint("LEFT")
        icon:EnableMouse(false)
        icon.cooldown:Hide()
        bar:SetPoint("LEFT", FRAME + 4, 0)
        bar:SetPoint("RIGHT")
        bar.fill:SetValue(1)
        ns.hover(tile, bar)
        ns.hover(tile, icon)
        local over = CreateFrame("Frame", nil, bar)
        over:SetAllPoints()
        over:SetFrameLevel(bar.fill:GetFrameLevel() + 2)
        local healer, label, number = ns.healerSign(over, 20), ns.text(over, 14, "text", "OUTLINE"), ns.text(over, 18, "text", "OUTLINE")
        healer:SetPoint("LEFT", 8, 0)
        number:SetText(who.number)
        function tile.draw(lit)
            ns.chosen(tile, lit)
            number:SetPoint("RIGHT", lit and -28 or -9, 0) -- beside the tick
            local heal = heals(who)
            healer:SetShown(heal)
            label:SetPoint("LEFT", heal and 33 or 10, 0)
            label:SetText(heal and "Healer" or who.side == "E" and "Arena" or "Party")
            local place = heal and 1 or 2
            for i = 1, heal and 0 or who.number - 1 do -- the second of those who don't heal
                local other = who.side == "E" and i == ns.saved.enemyHealer or who.side == "T" and ns.mateWords()[i] ~= ""
                place = place + (other and 0 or 1)
            end
            local player = PLAYERS[who.side][math.min(place, 3)]
            ns.sampleIcon(icon.art, unpack(player))
            bar.fill:SetStatusBarColor(ns.classShade(player[1]))
        end
        return tile
    end
    ns.box(tile, "raised")
    ns.answer(tile)
    local label, word = ns.text(tile, 14), ns.text(tile, 12, "soft")
    ns.whoSign(tile, who, 18):SetPoint("CENTER", tile, "LEFT", 18, 0)
    label:SetPoint("LEFT", 33, 0)
    word:SetText(who.word)
    function tile.draw(lit, short)
        ns.chosen(tile, lit)
        label:SetText(who.name == "You" and tile.ground and "At your feet" or who.label)
        word:SetShown(not short)
        word:SetPoint("RIGHT", lit and -28 or -11, 0)
    end
    return tile
end

-- The sign the macro has on the bar later. The target has none there, so it is a target here.
function ns.whoSign(parent, who, size)
    if not who.sign then
        return ns.sign(parent, who.mark, size)
    end
    local sign = parent:CreateTexture(nil, "ARTWORK")
    sign:SetTexture("Interface\\AddOns\\SlideUI\\sign_" .. who.sign)
    sign:SetSize(size, size)
    return sign
end

-- A small box to tick, with its words beside it.
local function newTick(parent, key, click)
    local tick = CreateFrame("Button", nil, parent)
    tick:SetHeight(24)
    tick:SetScript("OnClick", click)
    tick.key = key
    local box = ns.box(CreateFrame("Frame", nil, tick), "panel")
    box:SetSize(15, 15)
    box:SetPoint("LEFT")
    ns.answer(tick, box.edge)
    tick.tick = ns.sign(box, "check", 14)
    tick.tick:SetPoint("CENTER")
    tick.label = ns.text(tick, 12)
    tick.label:SetPoint("LEFT", 21, 0)
    function tick.draw(words, lit)
        tick.label:SetText(words)
        tick.label:SetTextColor(unpack(ns.COLORS[lit and "text" or "soft"]))
        tick.tick:SetShown(lit)
        ns.tint(box.fill, ns.COLORS[lit and "blue" or "panel"])
        tick:SetWidth(21 + math.ceil(tick.label:GetStringWidth()))
    end
    return tick
end

local TEXT_LEFT, LINE_GAP = 106, 4
function ns.macroPage(on)
    local kit, content = ns.kit, on.content
    local whole = content:GetWidth()
    local picks, spells, people, ticks = {target = true}, {}, {}, {}
    on.y = -14 -- three rows of spells and four to choose from just fit
    kit.heading(on, "1. Pick a spell")
    local top, step = on.y - 2, whole / ICONS
    local rows = math.max(2, math.ceil(#castable() / ICONS))
    for i = 1, (rows + 1) * ICONS do -- one more, another specialization may have more of them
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

    local second, everywhere, arenas = ns.text(content, 20), ns.text(content, 13, "soft"), ns.text(content, 13, "soft")
    second:SetText("2. Who should it hit?")
    for i, who in ipairs(WHO) do
        people[i] = newWho(content, who, function()
            picks.wish = who
            kit.refresh()
        end)
    end

    -- Below the rest, or at the lower edge above it where that is longer than the page: always in sight.
    local last = CreateFrame("Frame", nil, content)
    last:SetFrameLevel(content:GetFrameLevel() + 30)
    last:EnableMouse(true)
    last:SetWidth(whole)
    ns.block(last, "panel", "BACKGROUND"):SetAllPoints()
    local third = ns.text(last, 20)
    third:SetPoint("TOPLEFT", 0, -14)
    -- For those who write their own. Out of the way of everybody else.
    local help = CreateFrame("Button", nil, last)
    help.label = ns.text(help, 13, "soft")
    help.label:SetPoint("RIGHT")
    help.label:SetText("Write your own macros")
    help:SetSize(help.label:GetStringWidth() + 4, 24)
    help:SetPoint("TOPRIGHT", 0, -12)
    help:SetScript("OnClick", function() ns.openPage("macrohelp") end)
    help:SetScript("OnEnter", function() help.label:SetTextColor(unpack(ns.COLORS.lightblue)) end)
    help:SetScript("OnLeave", function() help.label:SetTextColor(unpack(ns.COLORS.soft)) end)
    local done = ns.box(CreateFrame("Frame", nil, last), "raised")
    done:SetWidth(whole)
    done:SetPoint("TOPLEFT", 0, -STEP_HIGH)
    local take = CreateFrame("Button", nil, done)
    ns.shine(take, 68, 68)
    take:SetPoint("TOPLEFT", 19, -20)
    local icon = ns.flatIcon(take.front, 60)
    icon:SetPoint("CENTER")
    icon:EnableMouse(false)
    icon.cooldown:Hide()
    local mark = newMark(icon)
    take:RegisterForDrag("LeftButton")
    take:SetScript("OnDragStart", function() takeMacro(picks) end)
    take:SetScript("OnClick", function() takeMacro(picks) end)
    local pull, title = ns.text(done, 12, "soft"), ns.text(done, 14)
    pull:SetPoint("TOP", take, "BOTTOM", 0, -9)
    pull:SetText("Drag me")
    title:SetPoint("TOPLEFT", TEXT_LEFT, -16)
    title:SetWidth(whole - TEXT_LEFT - 18)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(true)
    -- The macro as it stands in the game, light blue what comes from a tick.
    local paper, lines = ns.box(CreateFrame("Frame", nil, done), "panel"), {}
    paper:SetWidth(whole - TEXT_LEFT - 18)
    paper:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -9)
    for i = 1, 6 do
        lines[i] = ns.text(paper, 12)
        lines[i]:SetWidth(whole - TEXT_LEFT - 18 - 24)
        lines[i]:SetJustifyH("LEFT")
        lines[i]:SetWordWrap(true)
    end
    local swaps = ns.text(paper, 12, "soft")
    local function write(words) -- its height
        local i, y = 0, 9
        for line in words:gmatch("[^\n]+") do
            i = i + 1
            lines[i]:SetText(line)
            lines[i]:SetPoint("TOPLEFT", 12, -y)
            y = y + math.ceil(lines[i]:GetStringHeight()) + LINE_GAP
        end
        swaps:SetShown(picks.who.number ~= nil and words:find("@" .. picks.who.unit, 1, true) ~= nil)
        if swaps:IsShown() then
            swaps:SetPoint("TOPLEFT", 12, -y - 6)
            y = y + 6 + math.ceil(swaps:GetStringHeight()) + LINE_GAP
        end
        for other, text in ipairs(lines) do
            text:SetShown(other <= i)
        end
        return y - LINE_GAP + 9
    end
    local copy = kit.button(paper, "Copy", 48, 22, function() ns.copyText(bodyOf(picks), 120) end)
    copy:SetPoint("TOPRIGHT", -6, -6)
    for i, extra in ipairs(EXTRAS) do
        local tick = newTick(done, extra[1], function()
            picks[extra[1]] = not picks[extra[1]] or nil
            kit.refresh()
        end)
        tick:HookScript("OnEnter", function()
            GameTooltip:SetOwner(tick, "ANCHOR_TOP")
            GameTooltip:SetText(extra[3], 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        tick:HookScript("OnLeave", function() GameTooltip:Hide() end)
        ticks[i] = tick
    end
    local note = ns.text(done, 13, "soft")
    note:SetText("This character has no room left, so it goes to your general macros.")
    local changes = CreateFrame("Frame", nil, done) -- a macro deleted in the game's window makes room
    changes:RegisterEvent("UPDATE_MACROS")
    changes:SetScript("OnEvent", function()
        if done:IsVisible() then
            kit.refresh()
        end
    end)
    local light = ns.COLORS.lightblue
    local blue = ("|cff%02x%02x%02x%%s|r"):format(light[1] * 255 + 0.5, light[2] * 255 + 0.5, light[3] * 255 + 0.5)

    -- "@arena1" reads as if it were always the same one: what Slide fills in anew in every match is golden, and a line below says so.
    local r, g, b = unpack(ns.COLORS.gold)
    local gold = ("|cff%02x%02x%02x%%s|r"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
    local function told(body)
        local who = picks.who
        return body and (who.number and body:gsub("@" .. who.unit, function(words) return gold:format(words) end) or body)
    end

    -- Whom it is for, in columns: everywhere, then the numbers. Where they end.
    local function drawPeople(y)
        local aim, columns, shown = aimOf(picks.spell), {{}, {}, {}}, 0
        for i, tile in ipairs(people) do
            local who = WHO[i]
            local fit = fits(who, picks.spell)
            tile:SetShown(fit)
            if fit then
                table.insert(columns[who.side == "E" and 2 or who.side == "T" and 3 or 1], tile)
                shown = shown + 1
            end
        end
        second:SetShown(shown > 0)
        everywhere:SetShown(shown > 0)
        arenas:SetShown(#columns[2] + #columns[3] > 0)
        if shown == 0 then
            return y
        end
        if aim == "ground" then -- two beside each other
            columns = {{columns[1][1]}, {columns[1][2]}, {}}
        end
        local beside = #columns[3] > 0 and #columns[2] > 0 and 3 or 2
        local wide, most, column = (whole - (beside - 1) * GAP) / beside, 0, 0
        for _, tiles in ipairs(columns) do
            for line, tile in ipairs(tiles) do
                tile.ground = aim == "ground"
                tile:SetWidth(wide)
                tile:SetPoint("TOPLEFT", column * (wide + GAP), -y - STEP_HIGH - 24 - (line - 1) * (FRAME + BETWEEN))
                tile.draw(tile.who == picks.who, beside == 3)
            end
            most = math.max(most, #tiles)
            column = column + (#tiles > 0 and 1 or 0)
        end
        second:SetPoint("TOPLEFT", 0, -y - 14)
        everywhere:SetPoint("TOPLEFT", 0, -y - STEP_HIGH)
        everywhere:SetText(aim == "ground" and "This one goes on the ground." or "Everywhere")
        arenas:SetPoint("TOPLEFT", wide + GAP, -y - STEP_HIGH)
        arenas:SetText(picks.target and "In arenas, elsewhere your target" or "Only in arenas")
        return y + STEP_HIGH + 24 + most * (FRAME + BETWEEN) - BETWEEN
    end

    -- The finished macro. How high all of it is.
    local function drawDone()
        icon.art:SetTexture(C_Spell.GetSpellTexture(picks.spell))
        mark(picks.who)
        local body = bodyOf(picks)
        if picks.who.number then
            swaps:SetText(gold:format("@" .. picks.who.unit) .. (picks.who.side == "T" and " is always your team mate " or " is always your enemy ") .. picks.who.number .. ", whoever that is. Slide UI fills it in.")
        end
        local room = body and (findMacro(body) and "there" or roomFor() or "none")
        local says, more = sentenceOf(picks)
        title:SetText(says .. more)
        if title:GetUnboundedStringWidth() > title:GetWidth() then -- on a second line it would push the ticks away from the mouse, and one of them says it too
            title:SetText(says)
        end
        if room == "none" then
            title:SetText("No room for another macro")
        end
        local all, x, line, inside = {who = picks.who, spell = picks.spell}, 0, 0, whole - TEXT_LEFT - 18
        for i, tick in ipairs(ticks) do
            local key, name, _, fit = unpack(EXTRAS[i])
            all[key] = true
            tick:SetShown(fit(picks.who, picks.spell) and true or false)
            if tick:IsShown() then
                tick.draw(type(name) == "string" and name or name(picks.who, picks.spell), picks[key] == true)
                if x > 0 and x + tick:GetWidth() > inside then
                    x, line = 0, line + 1
                end
                tick:SetPoint("TOPLEFT", paper, "BOTTOMLEFT", x, -9 - line * 26)
                x = x + tick:GetWidth() + 14
            end
        end
        -- As high as with every tick, so none of them moves away from the mouse.
        local high = write(bodyOf(all) or "#showtooltip")
        high = math.max(high, write(room == "none" and "You have all the macros the game allows. Type /macro, delete one you no longer use, and this one can be dragged out."
            or told(bodyOf(picks, function(words) return blue:format(words) end)) or "This is just the spell, it needs no macro."))
        paper:SetHeight(high)
        copy:SetShown(body ~= nil and room ~= "none")
        take:SetAlpha(room == "none" and 0.35 or 1)
        high = 16 + title:GetStringHeight() + 9 + high + (x > 0 and 9 + (line + 1) * 26 or 0) + 10
        note:SetShown(room == "account")
        if room == "account" then
            note:SetPoint("BOTTOMLEFT", TEXT_LEFT, 12)
            high = high + 22
        end
        done:SetHeight(math.max(high, 130))
        return STEP_HIGH + done:GetHeight()
    end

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
        last:SetShown(picks.spell ~= nil)
        if not picks.spell then
            for _, part in ipairs({second, everywhere, arenas, unpack(people)}) do
                part:Hide()
            end
            return
        end
        picks.who = WHO[1]
        for _, who in ipairs({WHO[2], WHO[4], picks.wish}) do -- the mouse is what most make a macro for
            picks.who = fits(who, picks.spell) and who or picks.who
        end
        local start = top + math.max(2, math.ceil(#list / ICONS)) * step
        local y = drawPeople(start)
        third:SetText(y > start and "3. Drag it onto a bar" or "2. Drag it onto a bar")
        local high = drawDone()
        last:SetHeight(high)
        last:ClearAllPoints()
        if y + high > on.page:GetHeight() then
            last:SetPoint("BOTTOMLEFT", on.page)
        else
            last:SetPoint("TOPLEFT", 0, -y)
        end
        content:SetHeight(y + high)
    end)
    on.y = top + rows * step + 2 * STEP_HIGH + 24 + 4 * (FRAME + BETWEEN) + 200
end

-- In the game's own macro window, where most look first: in the gap between its buttons at the bottom.
function ns.startMacros()
    EventUtil.ContinueOnAddOnLoaded("Blizzard_MacroUI", function()
        local open = CreateFrame("Button", "SlideUIMacroButton", MacroFrame, "UIPanelButtonTemplate")
        open:SetSize(88, 22)
        open:SetPoint("LEFT", MacroDeleteButton, "RIGHT", 2, 0)
        open:SetText("Builder")
        open:SetScript("OnClick", function() ns.openPage("macros") end)
        open:SetScript("OnEnter", function()
            GameTooltip:SetOwner(open, "ANCHOR_TOP")
            GameTooltip:SetText("Macro builder", 1, 1, 1)
            GameTooltip:AddLine("Pick a spell and who it should hit, and Slide UI writes the macro.", nil, nil, nil, true)
            GameTooltip:Show()
        end)
        open:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
end

-- {name, small words, whom the spell has to fit, text}. The spell is one of your own.
local EXAMPLES = {
    {"Mouseover", "Otherwise your target", "Mouseover", "/cast [@mouseover,exists,nodead][] %s"},
    {"Shift for your focus", "Two on one button", "Focus E", "/cast [mod:shift,@focus,harm,nodead][] %s"},
    {"On the ground", "At once at the mouse", "Cursor", "/cast [@cursor] %s"},
    {"Shift for you", "On you while Shift is held", "You", "/cast [mod:shift,@player][] %s"},
    {"Arena 1", "In arenas. Outside, your target", "Arena 1", "#arena1\n/cast [@arena1,exists,nodead][] %s", true},
    {"Enemy healer", "Whatever number it has", "Arena 1", "#enemyhealer\n/cast [@none,exists,nodead][] %s", true},
    {"Friendly healer", "The same for your team", "Mouseover T", "#friendlyhealer\n/cast [@none,exists,nodead][] %s", true},
}
-- {what is written, what it means}, true: only where numbers are.
local WORDS = {
    {"@mouseover", "who is under the mouse"}, {"@cursor", "on the ground at the mouse"}, {"@player", "you"}, {"@focus", "your focus"},
    {"[]", "otherwise your target"}, {"mod:shift", "while Shift is held"}, {"harm", "only if it is an enemy"}, {"help", "only if it is a friend"},
    {"#arena1", "enemy 1, also 2 and 3", true}, {"#enemyhealer", "enemy healer", true},
    {"#party1", "team mate 1, also 2", true}, {"#friendlyhealer", "your healer", true},
}
local function exampleFor(aim)
    for _, spell in ipairs(castable()) do
        local whom = FITS[aimOf(spell)]
        if aim == "Mouseover T" and whom:find(" T") or aim == "Arena 1" and whom:find(" E") or whom:find(aim, 1, true) then
            return C_Spell.GetSpellName(spell)
        end
    end
end

function ns.macroHelp(on)
    local kit, content = ns.kit, on.content
    local whole = content:GetWidth()
    kit.button(content, "Back to the macro builder", 180, 26, function() ns.openPage("macros") end):SetPoint("TOPLEFT")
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
        kit.tell(on, "A line like #arena1 keeps @arena1 on the player who is your number 1, in every arena. For two of them write both: #arena1 #arena2")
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
            small:SetWidth(158)
            small:SetJustifyH("LEFT")
            small:SetWordWrap(true)
            small:SetText(one[2])
            local box = ns.box(CreateFrame("Frame", nil, frame), "track")
            box:SetPoint("TOPLEFT", 168, -6)
            box:SetSize(whole - 168 - 76, high)
            local line = 0
            for words in body:gmatch("[^\n]+") do
                local text = ns.text(box, 12, words:find("^#") and words ~= "#showtooltip" and "lightblue" or "text")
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
    ns.every(1, function()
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
    ns.orderPage(on)
    ns.kit.toggle(on, "askHealer", "Healer selection", "Click the enemy healer before the gates open. Only shows if the game doesn't tell.")
    ns.kit.toggle(on, "everydayTab", "Smart Tab targeting", "Tab skips pets and totems in arenas and battlegrounds.")
end

ns.module({key = "sorting", name = "Targeting", text = "Who is number 1, 2 and 3, on frames and in macros. Tab only hits players.", default = false, start = start, page = page})
