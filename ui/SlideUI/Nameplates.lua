-- Nameplates in arenas, battlegrounds and the open world, not in dungeons. Friends: only a big spec icon with a cross for healers. Enemies: spec icon, health in class colour, the arena number, one row on top for what holds or protects them: crowd control and
-- defensives big, a slow small at its end. Other debuffs below. What a debuff list holds is in Spells.lua. The game's plate stays underneath, invisible, because it takes the clicks.
-- Sizes are pixels on a 1440p screen. Plates are finished before they go onto a unit: inside a plate sizes are secret.
local _, ns = ...
local readable = ns.readable
local SLOW, DEBUFF, MATE, CAST = 32, 38, 52, 28
local SWEEP = 0.2
local NEW_FOR, WHO, PARTS = 3, 5, 10 -- sweeps: how long a plate is new, how often who it is gets looked at, how often all its parts
local OVER = 100 -- frame levels between what is summoned and the players

local spare = {player = {}, pet = {}, mate = {}, mine = {}, none = {}}
local attached = {} -- [the game's plate] = {frame, unit, kind}
local plateOf = {} -- [unit] = the game's plate
local hidden = {} -- [frame on a plate that isn't ours] = its alpha before
local loose = {} -- [part of a hidden frame that ignored its alpha] = that frame
local ignoring = setmetatable({}, {__mode = "k"}) -- [frame of the game's plate] = {[part that ever ignored its alpha] = true}
local hooked = {}
local known = {} -- [the game's plate that once had ours] = true
local samples

local function look()
    return ("%d/%d/%d/%d/%d/%s"):format(ns.db.platesLong, ns.db.platesTop, ns.db.platesHigh, CAST, ns.db.platesMineSize, tostring(ns.db.platesMine))
end

local function newRoot(width, height)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetIgnoreParentScale(true)
    frame:SetScale(768 / 1440)
    frame:SetSize(width, height)
    frame.bar = ns.bar(frame, width, height, "plates")
    frame.bar:SetPoint("CENTER")
    frame.bar.fill:SetMinMaxValues(0, 100)
    frame.target = ns.outline(frame.bar, "target")
    frame.focus = ns.corners(frame.bar, 6)
    return frame
end

-- Sap needs an enemy who is not in combat.
local SAP = 6770
local function wantsCalm()
    local when = ns.db.platesCalm
    return when == "always" or when == "rogue" and ns.class == "ROGUE"
end
local function drawCalm(frame, unit)
    local on = wantsCalm() and readable(UnitIsPlayer(unit)) == true and readable(UnitIsDeadOrGhost(unit)) ~= true
    frame.calm:SetShown(on)
    if on then
        ns.alphaFrom(frame.calm, UnitAffectingCombat(unit), 0, 1)
    end
end

-- Both arrows stand equally close to what is next to them: level, icon or number, else the line around the bar. Leaving room on the
-- right for a level that only stands on the left looked like a mistake. Without arrows only their place is gone.
local ARROW, GAP, BESIDE = 34, 4, 8 -- BESIDE: between icon and bar
local function placeArrows(frame)
    local left, right = unpack(frame.arrows)
    local level = frame.level and frame.level:IsShown() and frame.level
    local look = ns.db.platesTarget
    local arrows, line = look == "both" or look == "arrows", look == "both" or look == "line"
    local reach = ns.reach(frame.bar, BESIDE, 3)
    local around = line and ns.px(frame.bar, reach) or 0
    local first = level or frame.icon:IsShown() and ns.db.platesSpec and frame.icon or frame.bar
    local beside = first == level and 0 or around
    for _, icon in ipairs(frame.returns) do
        if icon:IsShown() then
            icon:ClearAllPoints()
            icon:SetPoint("RIGHT", first, "LEFT", -BESIDE - beside, 0)
            first, beside = icon, 0
        end
    end
    local last = frame.calm:IsShown() and frame.calm or frame.number:GetStringWidth() > 0 and frame.number or frame.bar
    left:ClearAllPoints()
    left:SetPoint("RIGHT", first, "LEFT", -GAP - beside, 0)
    right:ClearAllPoints()
    right:SetPoint("LEFT", last, "RIGHT", GAP + (last == frame.bar and around or 0), 0)
    for _, arrow in ipairs(frame.arrows) do
        arrow:SetWidth(arrows and ARROW or 1)
        for _, part in ipairs(arrow.parts) do
            part:SetShown(arrows)
        end
    end
    for _, around in ipairs({frame.target, frame.around}) do
        around.stretch(reach)
        for _, part in ipairs(around.parts) do
            part:SetShown(line)
        end
    end
end

-- Without the picture what stands on it stays: a lockout, immunity and Precognition beside the arrow, healer and raid mark on the bar.
local function dressPlayer(frame)
    local icon, on = frame.icon, ns.db.platesSpec
    for _, part in ipairs({icon.rim, icon.back, icon.art, icon.spec}) do
        part:SetShown(on)
    end
    icon:ClearAllPoints()
    icon:SetPoint("RIGHT", frame.bar, "LEFT", on and -BESIDE or -2 * GAP - ARROW, 0)
    frame.healer:ClearAllPoints()
    frame.healer:SetPoint("CENTER", on and icon or frame.bar, on and "BOTTOMRIGHT" or "BOTTOMLEFT", on and -3 or 0, on and 3 or 0)
    frame.mark:SetPoint("CENTER", on and icon or frame.bar, on and "TOP" or "TOPLEFT")
    frame.around:SetShown(on and icon:IsShown())
end

local opponent -- says which of the three somebody is, see below

-- The moment to kill, beside your target: it is low, its trinket is gone and something holds its healer. Then the same icon as for
-- crowd control on your own healer, lit. All three are secret, so each is an alpha or a container inside the one before.
local OPENING = 60 -- percent. In 108 rounds not used to choose it a target died in 25 % of such moments, by health alone in 6 %.
local function newOpening(frame, size)
    local opening = CreateFrame("Frame", nil, frame.target)
    opening:SetSize(size, size)
    opening:SetPoint("LEFT", frame.arrows[2], "RIGHT", 8, 0)
    local gone = CreateFrame("Frame", nil, opening)
    gone:SetAllPoints()
    local row = ns.auras(gone, size, "RIGHT", {{filter = "HARMFUL|CROWD_CONTROL", count = 1, healer = true, lit = true}})
    row:SetPoint("TOPLEFT")
    row:SetSize(size, size)
    local watched
    function opening:Draw(unit)
        local healer
        local index = unit and frame.target:IsShown() and ns.db.opening and select(2, IsInInstance()) == "arena" and opponent(unit)
        for _, enemy in ipairs(index and ns.enemies() or {}) do
            if enemy.healer and enemy.unit ~= "arena" .. index then
                healer = enemy.unit
            end
        end
        if healer ~= watched then
            watched = healer
            row:Watch(healer)
        end
        if healer then
            opening:SetAlpha(ns.lowAlpha(unit, OPENING))
            gone:SetAlpha(ns.trinketAlpha("arena" .. index, true))
        end
    end
    function opening:Sample(on)
        if on and not opening.picture then
            opening.picture = ns.flatIcon(opening, size)
            opening.picture:SetPoint("CENTER")
            opening.picture.art:SetTexture(C_Spell.GetSpellTexture(118))
            opening.picture.count = ns.text(opening.picture, size * 0.45, "text", "OUTLINE")
            opening.picture.count:SetPoint("CENTER")
            opening.picture.count:SetText("4")
            ns.sitHealer(opening.picture, opening.picture.cooldown)
            ns.runningGlow(opening.picture)
        end
        if opening.picture then
            opening.picture:SetShown(on)
        end
    end
    return opening
end

local function newPlayer(sample)
    local width, aura, height, cast = ns.db.platesLong, ns.db.platesTop, ns.db.platesHigh, CAST
    local frame = newRoot(width, height)
    local bar = frame.bar
    frame.icon = ns.flatIcon(frame, height + 10)
    frame.icon.cooldown:Hide()
    frame.mark = ns.raidMark(frame, frame.icon, 26)
    local around = ns.outline(frame.icon, "target")
    around:SetParent(frame.target)
    around:Show()
    frame.around = around
    frame.lock = ns.lockIcon(frame.icon, height + 10)
    frame.immune = ns.immuneSign(frame.icon, height + 10)
    frame.sure = ns.precognition(frame.icon, height + 10)
    frame.healer = ns.healerSign(frame.icon, 24)
    frame.healer:SetFrameLevel(around:GetFrameLevel() + 2) -- the line of the target would cut through the cross
    frame.number = ns.text(frame, 30, "text", "OUTLINE")
    frame.number:SetPoint("LEFT", bar, "RIGHT", 9, 0)
    ns.addShield(frame, bar)
    local over = CreateFrame("Frame", nil, bar.fill)
    over:SetAllPoints()
    over:SetFrameLevel(frame.shield:GetFrameLevel() + 2)
    frame.name = ns.text(over, 16, "text", "OUTLINE")
    frame.name:SetPoint("LEFT", bar.fill, 6, 0)
    frame.name:SetWidth(width - 14)
    frame.name:SetJustifyH("LEFT")
    if ns.forever then
        frame.level = ns.levelBox(frame, 18)
    end
    ns.questSign(frame)
    frame.calm = ns.flatIcon(frame, height)
    frame.calm:SetPoint("LEFT", frame.number, "RIGHT", 8, 0)
    frame.calm.art:SetTexture(C_Spell.GetSpellTexture(SAP))
    frame.calm:Hide()
    frame.returns = {}
    for i = 1, 4 do
        frame.returns[i] = ns.newReturn(frame, height + 10)
    end
    -- Your target: two arrows point at it from the sides, so it is found again in a crowd. placeArrows says where.
    frame.arrows = {}
    for i = 1, 2 do
        local arrow = CreateFrame("Frame", nil, frame.target)
        arrow:SetSize(ARROW, ARROW)
        arrow.parts = {}
        for _, way in ipairs({{-2, 0}, {2, 0}, {0, 2}, {0, -2}, {0, 0}}) do
            local part = ns.sign(arrow, "play", ARROW, way[1] == way[2] and "text" or "dark")
            arrow.parts[#arrow.parts + 1] = part
            part:SetDrawLayer(way[1] == way[2] and "OVERLAY" or "ARTWORK")
            ns.setArrow(part, false, i == 2)
            part:SetPoint("CENTER", way[1], way[2])
            if way[1] == way[2] then
                ns.paint(function() ns.tint(part, ns.COLORS.target) end)
            end
        end
        frame.arrows[i] = arrow
    end
    if not ns.forever then
        frame.opening = newOpening(frame, height + 14)
    end
    local function placeQuest() -- and what follows it: behind the arrow
        frame.quest:SetPoint("LEFT", frame.target:IsShown() and frame.arrows[2] or bar, "RIGHT")
    end
    frame.target:HookScript("OnShow", placeQuest)
    frame.target:HookScript("OnHide", placeQuest)
    placeQuest()
    if ns.forever and ns.class == "HUNTER" then
        frame.near = ns.nearSign(frame.target, height)
        frame.near:SetPoint("RIGHT", frame.arrows[1], "LEFT", -2, 0)
    end
    frame.dots = ns.dotLine(bar, 2, 20)
    frame.name:SetParent(frame.dots.over)
    if ns.forever then
        ns.threatSigns(frame)
    end
    frame.cast = ns.castBar(frame, width, cast, "plates")
    frame.cast:SetPoint("TOP", bar, "BOTTOM", 0, -4)
    -- Debuffs hang on this, so they move down while a cast runs.
    local below = CreateFrame("Frame", nil, frame)
    below:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
    below:SetSize(1, 4)
    frame.cast:HookScript("OnShow", function() below:SetHeight(cast + 8) end)
    frame.cast:HookScript("OnHide", function() below:SetHeight(4) end)
    if sample then
        frame.big = ns.flatIcon(frame, aura)
        frame.big:SetPoint("BOTTOM", bar, "TOP", -(SLOW + 5) / 2, 8)
        ns.runningGlow(frame.big)
        frame.big.count = ns.text(frame.big, aura * 0.45, "text", "OUTLINE")
        frame.big.count:SetPoint("CENTER")
        frame.slow = ns.flatIcon(frame.big, SLOW)
        frame.slow:SetPoint("BOTTOMLEFT", frame.big, "BOTTOMRIGHT", 5, 0)
        frame.slow.art:SetTexture(C_Spell.GetSpellTexture(5116))
        frame.small = ns.flatIcon(frame, DEBUFF)
        frame.small:SetPoint("TOPLEFT", below, "BOTTOMLEFT")
        frame.small.art:SetTexture(C_Spell.GetSpellTexture(ns.forever and 3034 or 356723))
        for i, spell in ipairs(ns.db.platesMine and (ns.forever and {1978, 589} or {271788, 131894}) or {}) do
            local size = ns.db.platesMineSize
            local mine = ns.flatIcon(frame.small, size)
            mine:SetPoint("TOPLEFT", frame.small, "TOPRIGHT", 5 + (i - 1) * (size + 5), 0)
            mine.art:SetTexture(C_Spell.GetSpellTexture(spell))
        end
        return frame
    end
    frame.top = ns.auras(frame, aura, "STANDING", {
        {filter = "HARMFUL|CROWD_CONTROL", count = 2},
        {filter = "HARMFUL|!CROWD_CONTROL", count = 1, spells = ns.spells("control")},
        {filter = "HELPFUL|BIG_DEFENSIVE", count = 2, lit = true},
        {filter = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE", count = 1, lit = true},
        {filter = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", count = 2, lit = true},
        {filter = "HARMFUL|!CROWD_CONTROL", count = 1, size = SLOW, spells = ns.spells("slows")},
    })
    frame.top:SetPoint("BOTTOM", bar, "TOP", 0, 8)
    local groups = {
        {filter = "HARMFUL|!CROWD_CONTROL", count = 2, spells = ns.spells("debuffs")},
    }
    -- Your own, small, without those that already show big.
    if ns.db.platesMine then
        local big = {}
        for _, list in ipairs({"control", "debuffs", "slows"}) do
            for spell in pairs(ns.spells(list)) do
                big[spell] = true
            end
        end
        groups[2] = {filter = "HARMFUL|PLAYER|!CROWD_CONTROL|INCLUDE_NAME_PLATE_ONLY", count = 4, size = ns.db.platesMineSize, skip = big}
    end
    frame.debuffs = ns.auras(frame, DEBUFF, "RIGHT", groups)
    frame.debuffs:SetPoint("TOPLEFT", below, "BOTTOMLEFT")
    frame.look = look()
    return frame
end

local FAINT, ICON, KILL, LONG, THIN = 0.65, 26, 46, 88, 12
local function newPicture(card, size, edge, texture)
    local rim, art = ns.block(card, edge == 1 and "dark" or "them", "BACKGROUND"), card:CreateTexture(nil, "ARTWORK")
    rim:SetPoint("TOP", 0, -1)
    rim:SetSize(size, size)
    local dark = ns.block(card, "dark", "BORDER")
    dark:SetPoint("CENTER", rim)
    dark:SetSize(size - 2 * edge, size - 2 * edge)
    art:SetPoint("CENTER", rim)
    art:SetSize(size - 2 * edge - 3, size - 2 * edge - 3)
    art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    art:SetTexture(texture)
end

local function newLine(card, color, alpha)
    local back = CreateFrame("Frame", nil, card)
    back:SetPoint("BOTTOM", 0, 1)
    back:SetSize(LONG, THIN)
    back:SetAlpha(alpha)
    ns.block(back, "dark", "BACKGROUND"):SetAllPoints()
    local health = CreateFrame("StatusBar", nil, back)
    health:SetPoint("CENTER")
    health:SetSize(LONG - 4, THIN - 4)
    health:SetStatusBarTexture(ns.BAR)
    health:SetStatusBarColor(unpack(color))
    health:SetMinMaxValues(0, 100)
    return health
end

-- Which creature it is may be secret, but its number may go into a bar. Every known one has a bar that is empty below its number,
-- half full at it and full above it. Its card hangs on the end of the fill: in the window at exactly this number, beside it at any other.
local known = {} -- [creature] = true
local function newCards(frame, list, size, edge, color, alpha)
    local width, height = LONG + 4, THIN + 3 + size + 2
    local window = CreateFrame("Frame", nil, frame)
    window:SetSize(width, height)
    window:SetPoint("BOTTOM", frame.bar, "BOTTOM", 0, -1)
    window:SetClipsChildren(true)
    for spell, creatures in pairs(list) do
        for _, creature in ipairs(creatures) do
            known[creature] = true
            local bar = CreateFrame("StatusBar", nil, window)
            bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
            bar:SetStatusBarColor(0, 0, 0, 0)
            bar:SetSize(2 * width, height)
            bar:SetPoint("LEFT")
            bar:SetMinMaxValues(creature - 1, creature + 1)
            local card = CreateFrame("Frame", nil, bar)
            card:SetSize(width, height)
            card:SetPoint("RIGHT", bar:GetStatusBarTexture(), "RIGHT")
            newPicture(card, size, edge, C_Spell.GetSpellTexture(spell))
            bar.health = newLine(card, color, alpha)
            window[#window + 1] = bar
        end
    end
    function window:Set(id)
        for _, bar in ipairs(window) do
            bar:SetValue(id)
        end
    end
    function window:SetHealth(health)
        for _, bar in ipairs(window) do
            bar.health:SetValue(health)
        end
    end
    return window
end

-- Pets and everything summoned: a thin, faint bar behind the players. Its name only shows on your target and under the mouse, as
-- five of them would cover each other and the players. What is known has its icon instead. The ones to kill at once have a big
-- one with a thick, bright edge and a bright bar, in front of everybody.
local GREY = {0.72, 0.74, 0.78}
local function newPet()
    local frame = newRoot(LONG, THIN)
    frame:SetFixedFrameLevel(true)
    frame.bar.fill:SetStatusBarColor(unpack(GREY))
    frame.icons = newCards(frame, ns.TOTEMS.others, ICON, 1, GREY, FAINT)
    frame.big = newCards(frame, ns.TOTEMS.kill, KILL, 4, ns.COLORS.text, 1)
    frame.big:SetFixedFrameLevel(true)
    frame.big:SetFrameLevel(2 * OVER)
    -- Where the game doesn't even hand out a hidden number: what it draws itself, so it is never the wrong one.
    frame.face = ns.flatIcon(frame, ICON)
    frame.face:SetPoint("BOTTOM", frame.bar, "TOP", 0, 3)
    frame.face.cooldown:Hide()
    frame.face:SetAlpha(FAINT)
    frame.name = ns.text(frame, 18, "text", "OUTLINE")
    frame.name:SetPoint("TOP", frame.bar, "BOTTOM", 0, -3)
    frame.mark = ns.raidMark(frame, frame.bar, 26)
    frame.mark:ClearAllPoints()
    frame.mark:SetPoint("RIGHT", frame.bar, "LEFT", -5, 0)
    frame.quest = ns.questSign(frame, true)
    return frame
end

-- A friend: no bar, just who it is.
local function newMate()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetIgnoreParentScale(true)
    frame:SetScale(768 / 1440)
    frame:SetSize(MATE, MATE)
    frame.target = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.target:SetTexture("Interface\\Buttons\\WHITE8X8")
    ns.paint(function() ns.tint(frame.target, ns.COLORS.target) end)
    frame.target:SetPoint("TOPLEFT", -3, 3)
    frame.target:SetPoint("BOTTOMRIGHT", 3, -3)
    frame.target:Hide()
    frame.icon = ns.flatIcon(frame, MATE)
    frame.icon:SetPoint("CENTER")
    frame.icon.cooldown:Hide()
    frame.healer = ns.healerSign(frame.icon, 26)
    frame.healer:SetPoint("CENTER", frame.icon, "BOTTOMRIGHT", -4, 4)
    -- Somebody from your friends list.
    frame.star = ns.picture(frame.healer:GetParent(), "friend", 28)
    frame.star:SetDrawLayer("OVERLAY", 7)
    frame.star:SetPoint("CENTER", frame.icon, "TOPRIGHT", -4, -4)
    frame.star:Hide()
    frame.focus = ns.corners(frame.icon, 6)
    frame.mark = ns.raidMark(frame, frame.icon, 26)
    frame.name = ns.text(frame, 20, "text", "OUTLINE")
    frame.name:SetPoint("TOP", frame.icon, "BOTTOM", 0, -11) -- clear of the cross of a healer
    frame.look = ""
    return frame
end

local function dressMate(frame)
    local icon = frame.icon
    icon.class = ns.db.platesIcon == "class"
    frame.name:SetShown(ns.db.platesMateName)
    ns.rounded({frame.target, icon.rim, icon.back, icon.art}, ns.db.platesShape == "round")
end

-- Over your own pet the same sign as over friends, with its icon.
local function newMine()
    local frame = newMate()
    frame.healer:Hide()
    return frame
end

-- [creature] = the spell that calls it. The game only knows the icons of a hunter's pets.
local CALLED = {[416] = 688, [1860] = 697, [1863] = 712, [184600] = 712, [417] = 691, [17252] = 30146, -- warlock
    [26125] = 46584, [510] = 31687, [78116] = 31687} -- ghoul, water elemental
local function drawPet(texture)
    local icon = ns.class == "HUNTER" and GetPetIcon and GetPetIcon()
    local creature = not icon and tonumber((readable(UnitGUID("pet")) or ""):match("%-(%d+)%-%x+$"))
    icon = icon or CALLED[creature] and C_Spell.GetSpellTexture(CALLED[creature])
    if icon or ns.class == "HUNTER" or not UnitExists("pet") then
        texture:SetTexture(icon or "Interface\\Icons\\Ability_Hunter_BeastCall")
    else
        SetPortraitTexture(texture, "pet")
    end
end

local function drawMine(frame)
    ns.rounded({frame.target, frame.icon.rim, frame.icon.back, frame.icon.art}, ns.db.platesShape == "round")
    frame.icon:Show()
    drawPet(frame.icon.art)
end

-- For what has a plate only because your pet needs one: nothing to see.
local function newNone()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(1, 1)
    frame.target, frame.focus = frame:CreateTexture(), frame:CreateTexture()
    frame.look = ""
    return frame
end

local NEW = {player = newPlayer, pet = newPet, mate = newMate, mine = newMine, none = newNone}
local function take(kind)
    local list = spare[kind]
    while #list > 0 do
        local frame = table.remove(list)
        if kind ~= "player" or frame.look == look() then
            return frame
        end
    end
    return NEW[kind]()
end

function opponent(unit)
    for i = 1, 3 do
        if UnitExists("arena" .. i) and ns.sameUnit(unit, "arena" .. i) then
            return i
        end
    end
end

local function kindOf(unit)
    local world = not IsInInstance()
    local place = select(2, IsInInstance())
    if place == "arena" and opponent(unit) then
        return "player" -- also while nobody can attack them, such as a burrowed shaman
    elseif readable(UnitCanAttack("player", unit)) == false then
        local mate = readable(UnitIsPlayer(unit)) and not ns.sameUnit(unit, "player")
        if mate then
            -- Somebody of the other side who can't be fought right now is no mate and does nothing.
            local side = ns.forever and not UnitInParty(unit) and readable((UnitFactionGroup(unit)))
            return side and side ~= UnitFactionGroup("player") and "none" or "mate"
        elseif ns.db.platesPet and ns.sameUnit(unit, "pet") then
            return "mine"
        end
        -- Whatever else belongs to a player came with the plate of your own pet, and not all of it counts as pet or minion.
        local others = place ~= "party" and place ~= "raid" and not ns.sameUnit(unit, "player") and (readable(UnitIsOtherPlayersPet(unit))
            or readable(UnitIsMinion(unit)) or readable(UnitPlayerControlled(unit)) ~= false)
        return others and "none" or nil
    end
    if not world and not ns.forever and place ~= "arena" and place ~= "pvp" then
        return nil
    end
    local player = UnitIsPlayer(unit)
    if issecretvalue(player) or player then
        return "player"
    elseif readable(UnitIsOtherPlayersPet(unit)) or readable(UnitIsMinion(unit)) then
        return "pet"
    end
    return (world or ns.forever) and "player" or nil
end

local function isFriend(unit)
    local guid = readable(UnitGUID(unit))
    if not guid then
        return false
    end
    local account = C_BattleNet.GetAccountInfoByGUID(guid)
    return readable(C_FriendList.IsFriend(guid)) == true or account ~= nil and readable(account.isFriend) == true
end

-- Until the gates open everybody stands in one spot, right behind the countdown and "Select enemy healer".
local function isWaiting()
    local state = select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState())
    return state and state ~= Enum.PvPMatchState.Engaged or false
end

local ALONE = {}
local function identifyMate(entry)
    local frame, unit = entry.frame, entry.unit
    frame:SetShown(not isWaiting())
    if entry.friend == nil then
        entry.friend = isFriend(unit)
    end
    frame.star:SetShown(entry.friend and ns.db.platesStar)
    local healer = readable(UnitGroupRolesAssigned(unit)) == "HEALER"
    for _, mate in ipairs(GetNumGroupMembers() > 0 and ns.team() or ALONE) do
        if mate.unit ~= "player" and ns.sameUnit(unit, mate.unit) then
            unit, healer = mate.unit, healer or mate.healer == true
            local spec = ns.partySpec and ns.partySpec(unit)
            healer = healer or spec ~= nil and select(5, GetSpecializationInfoByID(spec)) == "HEALER"
        end
    end
    frame.healer:SetShown(healer)
    dressMate(frame)
    ns.nameUnit(frame.name, unit)
    ns.specIcon(frame.icon, unit)
end

local function nameSummoned(entry)
    local frame, unit = entry.frame, entry.unit
    local id = UnitCreatureID and UnitCreatureID(unit)
    local told, pet = type(id) ~= "nil", readable(UnitIsOtherPlayersPet(unit)) == true
    frame.icons:SetShown(told)
    frame.big:SetShown(told)
    if told then
        frame.icons:Set(id)
        frame.big:Set(id)
    end
    entry.known, entry.told, entry.pet = known[readable(id) or 0], told, pet
    frame.face:SetShown(not told and not pet)
    if not told and not pet then
        SetPortraitTexture(frame.face.art, unit, true)
    end
end

-- What the game holds at the edge of the screen in arenas is there for the players. Anything else behind you would only pile up.
local function drawSummoned(entry)
    local frame, unit = entry.frame, entry.unit
    local target, place = frame.target:IsShown(), select(2, IsInInstance())
    local meant = target or C_Secrets.CanCompareUnitTokens(unit, "mouseover") and UnitIsUnit(unit, "mouseover")
    -- Against players what isn't known shows nothing at all. As the number may be secret, only its icon with the bar below it tells.
    local silent = entry.told and not (entry.pet and C_CVar.GetCVar("nameplateShowEnemyPets") == "1") and (place == "arena" or place == "pvp")
    ns.alphaFrom(frame.name, meant, entry.known and 0 or 1, 0)
    ns.alphaFrom(frame.bar, meant, 1, (silent or entry.known) and 0 or FAINT)
    frame:SetFrameLevel(target and 2 * OVER or 1)
    frame:SetShown(target or readable(C_NamePlateManager.IsNamePlateUnitBehindCamera(unit)) ~= true)
end

-- What can change within a moment. The rest of identify() stays as it is for longer.
local function follow(entry)
    local frame, unit = entry.frame, entry.unit
    if entry.kind == "pet" then
        drawSummoned(entry)
    elseif entry.kind == "player" then
        frame.lock:Draw(ns.sameUnit(unit, "target") and "target" or nil)
        if readable(UnitIsPlayer(unit)) == false then
            ns.unitColor(frame.bar.fill, unit) -- it may have turned on you
        end
        frame.sure:Draw(unit)
        local calm = frame.calm:IsShown()
        drawCalm(frame, unit)
        if calm ~= frame.calm:IsShown() then
            placeArrows(frame)
        end
        if ns.forever then
            ns.drawThreat(frame, unit)
        end
    end
end

local function drawReturns(entry, index)
    local frame = entry.frame
    local running = ns.db.platesReturns and (index and ns.returnsOf("arena" .. index) or not index and ns.ownReturns(entry.unit)) or {}
    local many = ns.drawReturns(frame.returns, running)
    if many ~= frame.returns.many then
        frame.returns.many = many
        placeArrows(frame)
    end
end

local function identify(entry)
    local frame, unit = entry.frame, entry.unit
    if entry.kind == "none" then
        return
    elseif entry.kind == "pet" then
        entry.looks = (entry.looks or 0) + 1
        if entry.looks < 4 then -- a portrait may take a moment
            nameSummoned(entry)
        end
        drawSummoned(entry)
        return
    elseif entry.kind == "mine" then
        drawMine(frame)
        return
    elseif entry.kind == "mate" then
        identifyMate(entry)
        return
    end
    local index = opponent(unit)
    local number, healer
    if index then
        number, healer = ns.numberOf("arena" .. index)
    end
    frame.number:SetText(ns.db.platesNumber and number or "")
    frame.lock:Draw(index and "arena" .. index or ns.sameUnit(unit, "target") and "target" or nil)
    frame.healer:SetShown(healer == true)
    -- Creatures have a class too, but nobody cares.
    if readable(UnitIsPlayer(unit)) == false then
        frame.icon:Hide()
        ns.unitColor(frame.bar.fill, unit)
    else
        ns.specIcon(frame.icon, unit, index)
    end
    dressPlayer(frame)
    frame.sure:Draw(unit)
    if frame.level then
        frame.level:ClearAllPoints()
        frame.level:SetPoint("RIGHT", frame.icon:IsShown() and ns.db.platesSpec and frame.icon or frame.bar, "LEFT", -8, 0)
        frame.level:Draw(unit)
    end
    frame.quest:Draw(unit)
    drawCalm(frame, unit)
    drawReturns(entry, index)
    placeArrows(frame)
    if ns.forever then
        ns.drawThreat(frame, unit)
    end
end

-- How near to the top edge a health bar came, in shares of the screen: whether the game keeps to what we asked for.
local function noteTop(entry)
    local notes = SlideUIProfiles.topInset
    if notes and select(2, IsInInstance()) == "arena" then
        local fine, _, low, _, high = pcall(ns.rectOf, entry.frame.bar)
        low, high = readable(low), readable(high)
        if fine and low and high and low > 0 then
            notes.nearest = math.min(notes.nearest or 1, math.floor((1 - (low + high) / UIParent:GetHeight()) * 1000 + 0.5) / 1000)
        end
    end
end

local function drawHealth(entry)
    local health = UnitHealthPercent(entry.unit, true, CurveConstants.ScaleTo100)
    entry.frame.bar.fill:SetValue(health)
    if entry.frame.shield then
        ns.drawShield(entry.frame, entry.unit)
    end
    if entry.kind == "pet" then
        entry.frame.icons:SetHealth(health)
        entry.frame.big:SetHealth(health)
    end
end

local SIZES = {mate = "platesMate", mine = "platesPetSize", player = "platesScale"}
local function drawTarget(new) -- new: only this one
    local target, focus = C_NamePlate.GetNamePlateForUnit("target"), C_NamePlate.GetNamePlateForUnit("focus")
    for plate, entry in pairs(new or attached) do
        entry.frame.target:SetShown(plate == target)
        entry.frame.focus:SetAlpha(plate == focus and 1 or 0)
        if entry.frame.around then
            entry.frame.around:SetShown(entry.frame.icon:IsShown() and ns.db.platesSpec) -- no empty box where there is no icon
        end
        local size = SIZES[entry.kind] and 768 / 1440 * ns.db[SIZES[entry.kind]] * (plate == target and ns.db.platesGrow and 1.25 or 1)
        if size and size ~= entry.size then -- all its words are drawn anew with every size
            entry.size = size
            entry.frame:SetScale(size)
        end
        if entry.kind == "pet" then
            drawSummoned(entry)
        end
    end
end

local function drawUnit(entry)
    local frame, unit = entry.frame, entry.unit
    if entry.kind == "none" then
        return
    end
    frame.mark:Draw(unit)
    if entry.kind == "mine" then
        drawMine(frame)
        return
    elseif entry.kind == "mate" then
        identifyMate(entry)
        return
    end
    drawHealth(entry)
    if entry.kind == "pet" then
        frame.name:SetText((UnitName(unit)))
        nameSummoned(entry)
        drawSummoned(entry)
        return
    end
    ns.unitColor(frame.bar.fill, unit)
    frame.name:SetShown(ns.db.platesName or readable(UnitIsPlayer(unit)) == false)
    ns.nameUnit(frame.name, unit)
    identify(entry)
end

-- Some parts of the game's plate ignore the alpha of the whole. Aura containers are left alone, their buttons are off limits.
-- Going through all parts is the most expensive thing here (measured: a third of the whole addon), so that is only done now and
-- then. Which ones ignored it is remembered for the next time the game uses that plate.
local function tieOne(part, owner)
    if readable(part:IsIgnoringParentAlpha()) then
        loose[part], ignoring[owner][part] = owner, true
        part:SetIgnoreParentAlpha(false)
    end
end
local function tieRegions(owner, ...)
    for i = 1, select("#", ...) do
        tieOne(select(i, ...), owner)
    end
end
local tieChildren
local function tieDown(frame, owner, depth)
    tieRegions(owner, frame:GetRegions())
    tieChildren(owner, depth, frame:GetChildren())
end
function tieChildren(owner, depth, ...)
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if part ~= owner.HitTestFrame and part:CanBeAccessedInContext() and part:GetObjectType() ~= "AuraContainer" then
            tieOne(part, owner)
            if depth > 1 then
                tieDown(part, owner, depth - 1)
            end
        end
    end
end

-- Everything on the plate that isn't ours: the game's own and what other addons put there.
local function quietAll(plate, entry, all, ...)
    for i = 1, select("#", ...) do
        local frame = select(i, ...)
        if frame ~= entry.frame and frame:CanBeAccessedInContext() then
            if hidden[frame] == nil then
                hidden[frame] = readable(frame:GetAlpha()) or 1
            end
            if frame == plate.UnitFrame then
                if not hooked[frame] then
                    hooked[frame] = true
                    local busy
                    hooksecurefunc(frame, "SetAlpha", function()
                        if hidden[frame] and not busy then
                            busy = true
                            frame:SetAlpha(0)
                            busy = false
                        end
                    end)
                end
                if all or not ignoring[frame] then
                    ignoring[frame] = ignoring[frame] or {}
                    pcall(tieDown, frame, frame, 3)
                else
                    for part in pairs(ignoring[frame]) do
                        tieOne(part, frame)
                    end
                end
            end
            frame:SetAlpha(0)
        end
    end
end
-- As its addon wants it, for our own plates hide it.
function ns.plateAlpha(frame)
    return hidden[frame] or frame:GetAlpha()
end
local function quiet(plate, entry, all)
    known[plate] = true
    quietAll(plate, entry, all, plate:GetChildren())
end

-- Leaving an arena, the game may keep plates whose unit is gone: they stand still in the middle of the screen, with an empty bar.
-- So what is hidden only comes back once somebody is there.
local function isUsed(plate, frame)
    local unit = readable(plate.unitToken or plate.namePlateUnitToken)
    return unit and readable(UnitExists(unit)) ~= false and (not hooked[frame] or plate.UnitFrame == frame)
end
local function giveBack()
    for frame, alpha in pairs(hidden) do
        local plate = frame:GetParent()
        if not attached[plate] and (not known[plate] or isUsed(plate, frame)) then
            hidden[frame] = nil
            frame:SetAlpha(alpha)
            for part, owner in pairs(loose) do
                if owner == frame then
                    loose[part] = nil
                    part:SetIgnoreParentAlpha(true)
                end
            end
        end
    end
end

local function remove(unit)
    local plate = plateOf[unit]
    local entry = plate and attached[plate]
    plateOf[unit] = nil
    if not entry then
        return
    end
    attached[plate] = nil
    local frame = entry.frame
    frame:Hide()
    if entry.kind == "player" then
        frame.cast:SetUnit(nil)
        frame.top:Watch(nil)
        frame.debuffs:Watch(nil)
        frame.dots:Set(nil)
        frame.immune:Hold(false)
        if frame.opening then
            frame.opening:Draw(nil)
        end
        frame.immune:Hide()
    end
    frame:ClearAllPoints()
    frame:SetParent(UIParent)
    table.insert(spare[entry.kind], frame)
    giveBack()
end

local turn = 0 -- the slow looks at the plates are spread, so they never fall into one frame
local function add(unit)
    remove(unit)
    local plate, kind = C_NamePlate.GetNamePlateForUnit(unit), kindOf(unit)
    if not plate or not kind then
        giveBack()
        return
    end
    local frame = take(kind)
    turn = turn + 1
    local entry = {frame = frame, unit = unit, kind = kind, turn = turn, sweeps = 0}
    plateOf[unit], attached[plate] = plate, entry
    frame:SetScale(768 / 1440 * ns.db[kind == "mate" and "platesMate" or kind == "mine" and "platesPetSize" or "platesScale"])
    frame:SetParent(plate)
    local parts = plate.UnitFrame
    frame:SetPoint("CENTER", parts and parts.HealthBarsContainer or plate, "CENTER")
    if kind ~= "pet" then
        frame:SetFrameLevel(plate:GetFrameLevel() + OVER)
    end
    if kind == "player" then
        frame.cast:SetUnit(unit)
        frame.top:Watch(unit)
        frame.debuffs:Watch(unit)
        frame.dots:Set(unit)
    end
    quiet(plate, entry) -- first, so whatever goes wrong below never leaves the game's bar in the picture
    frame:Show()
    xpcall(drawUnit, geterrorhandler(), entry)
    drawTarget({[plate] = entry})
end

-- Right after an arena the game still calls strangers enemies, so what a unit is gets checked again and again.
-- In turns, what is new each time.
local there = {}
local function recheck()
    wipe(there)
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = readable(plate.unitToken or plate.namePlateUnitToken)
        if unit then
            there[plate] = true
            local entry = attached[plate]
            local due = not entry or entry.unit ~= unit or entry.sweeps < NEW_FOR or (entry.sweeps + entry.turn) % 2 == 0
            if due and ((entry and entry.kind) ~= kindOf(unit) or entry and entry.unit ~= unit) then
                if entry then
                    remove(entry.unit)
                end
                add(unit)
            end
        end
    end
    for plate, entry in pairs(attached) do
        if not there[plate] then
            remove(entry.unit)
        end
    end
end

local function refresh()
    local units = {}
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = readable(plate.unitToken or plate.namePlateUnitToken)
        if unit then
            units[#units + 1] = unit
        end
    end
    for _, unit in ipairs(units) do
        add(unit)
    end
end

function ns.plateSample(i)
    return samples and samples[i]
end

local function drawSamples()
    if not ns.isSample() or ns.isUnlocked() then -- nothing to move here, so not in edit mode
        if samples then
            samples[1]:Hide()
            samples[2]:Hide()
            samples.mate:Hide()
            samples.mine:Hide()
        end
        return
    end
    if not samples or samples.look ~= look() then
        for _, frame in ipairs(samples or {}) do
            frame:Hide()
        end
        samples = {newPlayer(true), newPlayer(true), look = look(), mate = samples and samples.mate or newMate(), mine = samples and samples.mine or newMine()}
    end
    local up = ns.forever and 75 or 0 -- the party frames are one higher there
    local right = ns.isShowing() and 230 or 0 -- beside the dungeon and the queue, on the page beside the settings
    for i, frame in ipairs(samples) do
        frame.bar.fill:SetStatusBarColor(ns.classShade(i == 1 and "PALADIN" or "PRIEST"))
        frame.bar.fill:SetValue(i == 1 and 16 or 80)
        ns.sampleIcon(frame.icon.art, i == 1 and "PALADIN" or "PRIEST", i == 1 and 70 or 257)
        frame.healer:SetShown(i == 2)
        frame.number:SetText((ns.forever or not ns.db.platesNumber) and "" or i == 1 and 2 or 1)
        frame.shield:SetValue(i == 2 and 0.6 or 0)
        frame.name:SetText(i == 1 and "Grodan" or "Selwyn")
        dressPlayer(frame)
        if frame.level then
            frame.level:SetPoint("RIGHT", ns.db.platesSpec and frame.icon or frame.bar, "LEFT", -8, 0)
            frame.level:Sample(i == 1 and "24" or "26+")
        end
        frame.quest:Sample(ns.forever and (i == 1 and "monster" or "item") or nil)
        frame.calm:SetShown(i == 2 and wantsCalm())
        ns.sampleReturns(frame.returns, ns.db.platesReturns and (i == 1 and {{"Stun", false}} or {{"Incapacitate", false}, {"Stun", true}}))
        placeArrows(frame)
        if frame.opening then
            frame.opening:Sample(i == 1 and ns.db.opening)
        end
        frame.name:SetShown(ns.db.platesName)
        frame.target:SetShown(i == 1)
        frame.focus:SetAlpha(i == 2 and 1 or 0)
        frame.big:SetShown(i == 1)
        frame.big.art:SetTexture(C_Spell.GetSpellTexture(642))
        frame.big.count:SetText("5")
        frame.small:SetShown(i == 1)
        -- One that can't be kicked and one that can.
        frame.cast:Sample(i == 1 and "Flash of Light" or "Mind Control", C_Spell.GetSpellTexture(i == 1 and 19750 or 605), 0.6, i == 1)
        frame:SetScale(768 / 1440 * ns.db.platesScale)
        frame:ClearAllPoints()
        -- Offsets count in the frame's own scale.
        frame:SetPoint("CENTER", UIParent, "CENTER", (right - 620) / ns.db.platesScale, ((i == 1 and 440 or 300) + up) / ns.db.platesScale)
        frame:SetShown(i == 1 or not ns.isShowing()) -- in the made-up fight only your target, on the page also what can be kicked
    end
    local mate = samples.mate
    dressMate(mate)
    if mate.icon.class or ns.forever then
        mate.icon.art:SetAtlas("classicon-paladin")
    else
        ns.sampleIcon(mate.icon.art, "PALADIN", 65)
        mate.icon.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    mate.name:SetText("Thessa")
    mate:SetScale(768 / 1440 * ns.db.platesMate)
    mate:ClearAllPoints()
    mate:SetPoint("CENTER", UIParent, "CENTER", (right - 860) / ns.db.platesMate, (370 + up) / ns.db.platesMate)
    mate:Show()
    local mine, size = samples.mine, ns.db.platesPetSize
    drawMine(mine)
    mine:SetScale(768 / 1440 * size)
    mine:ClearAllPoints()
    mine:SetPoint("CENTER", UIParent, "CENTER", (right - 930) / size, (370 + up) / size)
    mine:SetShown(ns.db.platesPet)
end

-- Hyperframe turns plates off in cities, which takes the signs of friends along.
local function keepShown()
    if not InCombatLockdown() and C_CVar.GetCVar("nameplateShowAll") ~= "1" then
        ns.setCVar("plates", "nameplateShowAll", "1")
    end
end

-- No addon learns where a mate stands in an arena. But the game itself can hold plates at the edge of the screen, on the side
-- where their owner is: normally only for the target, here for all in the fight. Outside arenas it is as it was.
-- They stay above your action bars, or an enemy behind you would be half hidden there: as the game comes it holds the middle of a
-- health bar at HELD of the height of the screen (measured in recordings), and its inset is raised by what is missing.
local EDGE = {nameplateTargetRadialPosition = "2", nameplateShowOffscreen = "1", nameplateTargetBehindMaxDistance = "60"}
local INSET, HELD, BELOW = "nameplateBottomInset", 0.19, 8 + DEBUFF -- below the bar of an enemy are its debuffs
local BUTTONS = {MainActionBar = "ActionButton", PetActionBar = "PetActionButton", StanceBar = "StanceButton"}
local function aboveBars(before)
    local top, width, height = 0, UIParent:GetSize()
    for _, bar in ipairs(ns.FADING) do
        for i = 1, ns.saved["fade" .. bar[1]] ~= 0 and 12 or 0 do -- a bar you hide doesn't count
            local button = _G[(BUTTONS[bar[1]] or bar[1] .. "Button") .. i]
            if button and button:IsVisible() then
                local left, low, wide, high = ns.rectOf(button)
                -- One that stands at a side of the screen or far up is no reason.
                if left and math.abs(left + wide / 2 - width / 2) < width / 4 and low < height / 3 then
                    top = math.max(top, low + high)
                end
            end
        end
    end
    local wanted = top / height + (ns.db.platesHigh / 2 + BELOW) * ns.db.platesScale / 1440
    return top > 0 and wanted > HELD and ("%.3f"):format(before + wanted - HELD) or before
end
local function holdAtEdge()
    if InCombatLockdown() then
        return
    end
    local before = ns.saved.edgeBefore
    if select(2, IsInInstance()) == "arena" then
        if not before then
            before = {[INSET] = C_CVar.GetCVar(INSET)}
            for cvar in pairs(EDGE) do
                before[cvar] = C_CVar.GetCVar(cvar)
            end
            ns.saved.edgeBefore = before
        end
        for cvar in pairs(before) do
            local value = EDGE[cvar] or aboveBars(before[INSET])
            if C_CVar.GetCVar(cvar) ~= value then
                C_CVar.SetCVar(cvar, value)
            end
        end
    elseif before then
        for cvar, value in pairs(before) do
            C_CVar.SetCVar(cvar, value)
        end
        ns.saved.edgeBefore = nil
    end
end

-- The game gives your own pet a plate only together with the pets of all friends. In dungeons and raids no addon may touch the
-- plates of friends, so there it stays as it was.
local PETS, OWNERS = "nameplateShowFriendlyPlayerPets", {HUNTER = true, WARLOCK = true, DEATHKNIGHT = true, MAGE = not ns.forever}
local function showPet()
    if InCombatLockdown() then
        return
    end
    local place = select(2, IsInInstance())
    if ns.db.platesPet and OWNERS[ns.class] and place ~= "party" and place ~= "raid" then
        ns.saved.petBefore = ns.saved.petBefore or C_CVar.GetCVar(PETS)
        if ns.saved.petBefore and C_CVar.GetCVar(PETS) ~= "1" then
            C_CVar.SetCVar(PETS, "1")
        end
    elseif ns.saved.petBefore then
        C_CVar.SetCVar(PETS, ns.saved.petBefore)
        ns.saved.petBefore = nil
    end
end

-- Without them your friends have no sign. In dungeons and raids it would only be the game's own plates, so there it stays as it was.
local FRIENDS, writing = "nameplateShowFriendlyPlayers", false
local function outside()
    local place = select(2, IsInInstance())
    return place ~= "party" and place ~= "raid"
end
local function showFriends()
    if InCombatLockdown() then
        return
    end
    writing = true
    if not ns.db.platesFriends or not outside() then
        ns.restoreCVars("plates", FRIENDS)
    elseif C_CVar.GetCVar(FRIENDS) ~= "1" then
        ns.setCVar("plates", FRIENDS, "1")
    end
    writing = false
end

-- The game has a key and an option for it, and those count too.
local function adoptFriends()
    local on = C_CVar.GetCVar(FRIENDS) == "1"
    if not writing and outside() and on ~= ns.db.platesFriends then
        ns.db.platesFriends = on
        ns.forgetCVar(FRIENDS)
        ns.refreshSettings()
    end
end

-- The game's own fading has nothing to do with the range of spells. Behind walls they still fade.
local function keepSolid()
    if InCombatLockdown() then
        return
    end
    ns.setCVar("plates", "nameplateMinAlpha", "1")
end

local function start()
    for _ = 1, 3 do
        table.insert(spare.player, newPlayer())
        table.insert(spare.pet, newPet())
    end
    ns.onImmune(function(is, texture)
        for _, entry in pairs(attached) do
            if ns.db.platesImmune and entry.kind == "player" and is(entry.unit) then
                entry.frame.immune:Flash(texture)
            end
        end
    end)
    function ns.plateReturns(index)
        for _, entry in pairs(attached) do
            if entry.kind == "player" and opponent(entry.unit) == index then
                drawReturns(entry, index)
            end
        end
    end
    ns.watchOwnReturns(function(unit)
        for _, entry in pairs(attached) do
            if entry.kind == "player" and (not unit or entry.unit == unit) then
                drawReturns(entry, opponent(entry.unit))
            end
        end
    end)
    ns.every(0.5, ns.hearReturns)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "UNIT_FACTION",
            "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_NAME_UPDATE", "UNIT_FLAGS", "ARENA_OPPONENT_UPDATE", "PLAYER_ENTERING_WORLD",
            "CVAR_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_FOCUS_CHANGED", "RAID_TARGET_UPDATE", "UPDATE_MOUSEOVER_UNIT",
            "NAME_PLATE_UNIT_BEHIND_CAMERA_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "CVAR_UPDATE" or event == "PLAYER_REGEN_ENABLED" then
            if event == "PLAYER_REGEN_ENABLED" then
                keepSolid()
                holdAtEdge()
                showPet()
                showFriends()
            elseif type(unit) == "string" and unit:lower() == FRIENDS:lower() then
                adoptFriends()
            end
            if event == "PLAYER_REGEN_ENABLED" or unit == "nameplateShowAll" then
                C_Timer.After(0, keepShown)
            end
            return
        end
        unit = readable(unit)
        local entry = unit and attached[plateOf[unit]]
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_ABSORB_AMOUNT_CHANGED" then
            if entry and entry.frame.bar then
                drawHealth(entry)
            end
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            add(unit)
            if unit and not plateOf[unit] then
                C_Timer.After(0, recheck) -- what was just summoned has no side yet
            end
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            remove(unit)
        elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
            drawTarget()
        elseif event == "UPDATE_MOUSEOVER_UNIT" or event == "NAME_PLATE_UNIT_BEHIND_CAMERA_CHANGED" then
            for _, other in pairs(attached) do
                if other.kind == "pet" then
                    drawSummoned(other)
                end
            end
        elseif event == "RAID_TARGET_UPDATE" then
            for _, other in pairs(attached) do
                if other.frame.mark then
                    other.frame.mark:Draw(other.unit)
                end
            end
        elseif event == "UNIT_FACTION" then
            if unit and unit:find("^nameplate") then
                add(unit)
            end
        elseif event == "UNIT_FLAGS" then
            if entry and entry.frame.calm then
                drawCalm(entry.frame, unit)
            end
        elseif event == "UNIT_NAME_UPDATE" then
            if entry then
                drawUnit(entry)
            end
        elseif event == "PLAYER_ENTERING_WORLD" then
            refresh()
            keepShown()
            keepSolid()
            holdAtEdge()
            C_Timer.After(3, holdAtEdge) -- the bars find their place a moment later
            showPet()
            showFriends()
        else
            for _, other in pairs(attached) do
                identify(other)
            end
        end
    end)
    -- Other addons draw onto a plate whenever they like, and FrameSort may change the order.
    -- New plates are looked at whole each time, the others in turns, in arenas more often.
    ns.every(SWEEP, function()
        xpcall(recheck, geterrorhandler())
        local arena = select(2, IsInInstance()) == "arena"
        for plate, entry in pairs(attached) do -- one that fails must not keep the others from it
            entry.sweeps = entry.sweeps + 1
            local new, place = entry.sweeps <= NEW_FOR, entry.sweeps + entry.turn
            xpcall(quiet, geterrorhandler(), plate, entry, new or place % PARTS == 0)
            xpcall((new or place % (arena and 2 or WHO) == 0) and identify or follow, geterrorhandler(), entry)
        end
        giveBack()
    end)
    ns.every(0.2, function()
        for _, entry in pairs(attached) do
            if entry.kind == "player" then
                entry.frame.immune:Hold(ns.db.platesImmune and ns.untouchable(entry.unit))
                noteTop(entry)
                if entry.frame.opening then
                    entry.frame.opening:Draw(entry.unit)
                end
            end
        end
    end)
    if ns.forever and ns.class == "HUNTER" then
        ns.every(0.2, function()
            local target = C_NamePlate.GetNamePlateForUnit("target")
            for plate, entry in pairs(attached) do
                if entry.frame.near then
                    entry.frame.near:SetShown(plate == target and readable(UnitIsDead(entry.unit)) == false and ns.isTooNear(entry.unit))
                end
            end
        end)
    end
    function ns.updatePlates()
        showPet()
        showFriends()
        keepSolid()
        refresh()
        holdAtEdge()
        drawSamples()
    end
    ns.updatePlates()
end

-- Switched off, the game's own settings are as before.
local function stop()
    if InCombatLockdown() then
        return
    end
    if ns.saved.platesBefore then
        C_CVar.SetCVar("nameplateShowAll", ns.saved.platesBefore)
        ns.saved.platesBefore = nil
    end
    for cvar, value in pairs(ns.saved.edgeBefore or {}) do
        C_CVar.SetCVar(cvar, value)
    end
    ns.saved.edgeBefore = nil
    if ns.saved.petBefore then
        C_CVar.SetCVar(PETS, ns.saved.petBefore)
        ns.saved.petBefore = nil
    end
end

-- Two team mates and your pet as they are in the world now, in their real size.
local function mateStage(on)
    local stage = CreateFrame("Frame", nil, on.content)
    stage:SetSize(on.content:GetWidth(), 150)
    stage:SetPoint("TOPLEFT", 0, -on.y - 10)
    stage:SetClipsChildren(true)
    ns.back(stage)
    on.y = on.y + 170
    on.content:SetHeight(on.y)
    local healer, fighter, mine = newMate(), newMate(), newMine()
    healer.icon.art:SetAtlas("classicon-paladin")
    fighter.icon.art:SetAtlas("classicon-warrior")
    healer.name:SetText("Thessa")
    fighter.name:SetText("Morrak")
    fighter.healer:Hide()
    for _, frame in ipairs({healer, fighter, mine}) do
        frame:SetParent(stage)
    end
    local none = ns.text(stage, 14, "soft")
    none:SetPoint("CENTER")
    none:SetText("Nothing over friendly players")
    ns.kit.control(function()
        local db = ns.db
        local many = (db.platesFriends and 2 or 0) + (db.platesPet and 1 or 0)
        local at = 0
        local function put(frame, shown, size)
            frame:SetShown(shown)
            if shown then
                local scale = 768 / 1440 * size
                frame:SetScale(scale)
                frame:ClearAllPoints()
                frame:SetPoint("CENTER", stage, "CENTER", (at - (many - 1) / 2) * 150 / scale * UIParent:GetEffectiveScale(), 12 / scale * UIParent:GetEffectiveScale())
                at = at + 1
            end
        end
        put(healer, db.platesFriends, db.platesMate)
        put(fighter, db.platesFriends, db.platesMate)
        put(mine, db.platesPet, db.platesPetSize)
        healer.star:SetShown(db.platesStar)
        dressMate(healer)
        dressMate(fighter)
        drawMine(mine)
        none:SetShown(many == 0)
    end)
end

local function page(on)
    local kit, friendly = ns.kit, nil
    on, friendly = kit.views(on, {"Enemies", "Friendly players"})
    kit.slider(on, "platesScale", "Size", 0.6, 1.6, 0.05, kit.percent)
    kit.slider(on, "platesLong", "Width", 160, 360, 10, kit.pixels)
    kit.slider(on, "platesHigh", "Height", 18, 46, 1, kit.pixels)
    local function target(arrows, line)
        return function(frame)
            local bar = CreateFrame("Frame", nil, frame)
            bar:SetSize(44, 11)
            bar:SetPoint("CENTER")
            ns.block(bar, "calm"):SetAllPoints()
            if line then
                ns.outline(bar, "target", 4):Show()
            end
            for i = 1, arrows and 2 or 0 do
                local arrow = ns.sign(frame, "play", 20)
                ns.setArrow(arrow, false, i == 2)
                arrow:SetPoint("CENTER", bar, i == 1 and "LEFT" or "RIGHT", i == 1 and -15 or 15, 0)
                ns.paint(function() ns.tint(arrow, ns.COLORS.target) end)
            end
        end
    end
    kit.pictures(on, "platesTarget", "Your target", nil,
        {{"both", "Line and arrows", target(true, true)}, {"line", "Line", target(false, true)}, {"arrows", "Arrows", target(true, false)}, {"none", "Nothing", target(false, false)}}, 34)
    kit.toggle(on, "platesGrow", "Larger health bar for your target")
    local shows = {{"platesName", "names", "Names"}, {"platesSpec", "units", ns.forever and "Class icon" or "Spec icon", "Beside the health bar of enemy players. The cross of a healer stays."}}
    if not ns.forever then
        shows[#shows + 1] = {"platesNumber", "number", "Arena number", "1, 2 or 3 beside an enemy, the same as on frames and in macros."}
    end
    tAppendAll(shows, {{"platesMine", "dots", "Your debuffs", "Below the health bar of an enemy."}, {"platesImmune", "guard", "Immune", "A crossed out shield on their icon."}, {"platesReturns", "running", "DRs", "Which crowd control lasts shorter on an enemy. Outside arenas only your own counts."}, {"platesKick", "castbar", unpack(ns.KICK)}})
    if ns.forever then
        shows[#shows + 1] = {"platesThreat", "crowd", "Threat", "In groups: whether enemies attack you. Tanks see which ones they lost."}
    else
        shows[#shows + 1] = {"opening", "crowd", "Kill chance", "In arenas, beside your target: it is low, its trinket is gone and its healer can't act."}
    end
    kit.heading(on, "What it shows")
    kit.tiles(on, shows)
    kit.slider(on, "platesMineSize", "Debuff size", 20, 50, 1, kit.pixels)
    kit.choice(on, "platesCalm", "Enemy is out of combat", "Shows the Sap icon beside enemy players you could sap.", {{"rogue", "As rogue"}, {"always", "Always"}, {"never", "Never"}})
    if ns.forever then
        kit.choice(on, "threatRole", "Your role", "Auto detects it from role, stance and form.",
            {{"auto", "Auto"}, {"tank", "Tank"}, {"other", "Other"}})
    end
    kit.elsewhere(on, "Which crowd control", "The list is on the page Crowd control.", "control")
    kit.spells(on, "debuffs", "Which debuffs")
    kit.spells(on, "slows", "Which slows", "One at a time, small, at the end of the row on top.")
    on = friendly
    mateStage(on)
    kit.heading(on, "What it shows")
    kit.tiles(on, {{"platesFriends", "party", "Class icon", "Over friendly players. Not in dungeons."}, {"platesMateName", "names", "Names", "Below the class icon."}, {"platesStar", "friend", "Star for friends", "Over players from your friends list, in game or on Battle.net."},
        {"platesPet", "pet", "Your pet", "An icon over your pet, so you find it quickly. Not in dungeons."}})
    kit.slider(on, "platesMate", "Size of the class icon", 0.6, 2, 0.05, kit.percent)
    kit.slider(on, "platesPetSize", "Size of the pet icon", 0.4, 2, 0.05, kit.percent)
    local function sample(round, class)
        return function(frame)
            local icon = ns.flatIcon(frame, 40)
            icon:SetPoint("CENTER")
            if class then
                icon.art:SetAtlas("classicon-" .. ns.class:lower())
            else
                icon.art:SetTexture((select(4, C_SpecializationInfo.GetSpecializationInfo(C_SpecializationInfo.GetSpecialization() or 1))))
            end
            ns.rounded({icon.rim, icon.back, icon.art}, round)
        end
    end
    kit.pictures(on, "platesShape", "Shape", nil, {{"square", "Square", sample(false, true)}, {"round", "Round", sample(true, true)}})
    if not ns.forever then
        kit.pictures(on, "platesIcon", "Icon", "Shows the class until the spec is known.", {{"spec", "Spec", sample(false, false)}, {"class", "Class", sample(false, true)}})
    end
end

ns.module({key = "plates", name = "Nameplates", text = "Health bars over enemies, and signs over team mates." .. (ns.forever and "" or " Not in dungeons."), default = false, start = start, stop = stop, page = page})
