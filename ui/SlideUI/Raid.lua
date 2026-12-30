-- Raid frames: up to 40 small ones, a row for each group. Each button belongs to one raid number for good and
-- the game shows it by itself, so whoever joins in a fight has a frame. Only the places wait for the end of the fight.
local _, ns = ...
local readable, alphaFrom = ns.readable, ns.alphaFrom
local GAP, MOST, ROW, POWER = 4, 40, 5, 4
local TEND, SIDE, CORNER = 11, 13, 14 -- icons: your own heals, the two on the right, and in the corner
local FEW, SMALL, LOW = 3, 64, 32 -- more groups than that are smaller
local LEAST = 7.5 -- a long name is written smaller, down to this: twelve letters, the most a name has, fit then
local EDGE, ABOVE_CHAT, CHAT = 16, 225, 178 -- the last: how high our layout puts its text
local NUMBER = 12 -- for the number of the group before each row, which stands in the edge the frames keep to the screen
local MANA = {PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true}
local READY = {ready = "Interface\\RaidFrame\\ReadyCheck-Ready", notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting"}
-- For the preview: up to 40 made-up ones, the first ten with something to see. tended: how many of your heals, side: what stands on
-- the right, "free" is a debuff you can remove.
local SAMPLES = {
    {"Dredge", "WARRIOR", 74, tank = true, aggro = true, tended = 2, side = {871}}, {"Selwyn", "PRIEST", 100, 82, healer = true}, {"Tessa", "HUNTER", 28, tended = 3, target = true},
    {"Morrak", "MAGE", 92, side = {"free"}}, {"Grodan", "PALADIN", 100, 60, healer = true},
    {"Thessa", "DRUID", 88, 45, healer = true, tended = 1}, {"Vex", "ROGUE", 0, state = "Dead"}, {"Kael", "WARLOCK", 100, mark = 8}, {"Runa", "SHAMAN", 63, 90, healer = true, side = {"free", 1022}},
    {"Orin", "WARRIOR", 100, tank = true, far = true},
}
local CLASSES = {"PRIEST", "WARRIOR", "HUNTER", "MAGE", "ROGUE", "PALADIN", "WARLOCK", "DRUID", "HUNTER", "SHAMAN", "MAGE", "WARRIOR"}
for name in ("Bram Ilya Sorn Maeve Tarkas Wilda Fenn Lyra Hask Odra Pell Quill Rook Sable Tamsin Ulric Vane Wren Yorin Zara Aldo Brisa Corin Dara Edda Falk Gwen Hale Isolde Jorn"):gmatch("%a+") do
    local i = #SAMPLES
    local class = CLASSES[i % #CLASSES + 1]
    SAMPLES[i + 1] = {name, class, i % 7 == 0 and 41 or i % 4 == 0 and 83 or 100, (class == "PRIEST" or class == "PALADIN" and i % 5 ~= 0) and 40 + i or nil, far = i % 11 == 0}
    SAMPLES[i + 1].healer = SAMPLES[i + 1][4] ~= nil
    SAMPLES[i + 1].side = i % 9 == 3 and {i % 2 == 0 and 871 or 1022} or nil
    SAMPLES[i + 1].tended = i % 5 == 1 and 1 + i % 3 or nil
end
SAMPLES[13].state, SAMPLES[13][3], SAMPLES[22].state = "Rezzing", 0, "Offline"
local OFFLINE = {0.3, 0.31, 0.34}
local SUMMONS = {[1] = "Summon", [2] = "Accepted", [3] = "Declined"}
local REMOVABLE = "HARMFUL|RAID_PLAYER_DISPELLABLE"
local group = {blocks = {}, numbers = {}}
local anchor, holder

local function newBlock(index)
    local wide, high = group.wide, group.high
    local click = CreateFrame("Button", "SlideUIRaid" .. index, holder, "SecureUnitButtonTemplate")
    click:SetSize(wide, high)
    ns.clickable(click, true)
    click:SetAttribute("unit", "raid" .. index)
    click:SetAttribute("*type1", "target")
    click:SetAttribute("*type2", "togglemenu")
    click:Hide()
    local view = CreateFrame("Frame", nil, click)
    view:SetAllPoints()
    view:EnableMouse(false)
    local bar = ns.bar(view, wide, high, "raid")
    bar:SetAllPoints()
    bar.fill:SetMinMaxValues(0, 100)
    local block = {click = click, view = view, bar = bar, unit = "raid" .. index}
    ns.addHeals(block, bar)
    ns.addShield(block, bar)
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints()
    top:SetFrameLevel(block.shield:GetFrameLevel() + 2)
    block.mana = CreateFrame("StatusBar", nil, top)
    block.mana:SetPoint("BOTTOMLEFT", 2, 2)
    block.mana:SetPoint("BOTTOMRIGHT", -2, 2)
    block.mana:SetHeight(POWER)
    ns.surface(block.mana)
    block.mana:SetStatusBarColor(ns.powerColor())
    local back = block.mana:CreateTexture(nil, "BACKGROUND")
    back:SetColorTexture(0.07, 0.08, 0.1)
    back:SetPoint("BOTTOMLEFT")
    back:SetPoint("TOPRIGHT", 0, 2)
    block.mana:SetMinMaxValues(0, 100)
    -- The name has the whole line, a long one is written smaller (fitName). What is too long even then ends at the edge without dots.
    block.line = CreateFrame("Frame", nil, top)
    block.line:SetClipsChildren(true)
    block.line:SetPoint("TOPLEFT", 3, -1)
    block.name = ns.text(block.line, 12, "text", "OUTLINE")
    block.name:SetPoint("TOPLEFT", 2, -2)
    block.name:SetJustifyH("LEFT")
    block.state = ns.text(top, 10, "soft", "OUTLINE")
    -- Everything has its own place: your heals below the name, on the right of them the two most important others (what comes after
    -- those is cut off), and a raid mark in the corner beside the name. The sign of a tank or healer stands at the bottom right with
    -- one icon beside it. Only a second one covers it, there is no room for more.
    for _, part in ipairs({"left", "right", "corner"}) do
        block[part] = CreateFrame("Frame", nil, top)
    end
    block.left:SetSize(3 * TEND + 4, TEND)
    block.right:SetSize(2 * SIDE + 2, SIDE)
    block.right:SetClipsChildren(true)
    block.corner:SetSize(CORNER, CORNER)
    block.tend = ns.auras(block.left, TEND, "RIGHT", {{filter = "HELPFUL|PLAYER", count = 3, gap = 2, spells = ns.spells("hots")}})
    block.tend:SetPoint("BOTTOMLEFT")
    block.side = ns.auras(block.right, SIDE, "LEFT", ns.forever and {{filter = REMOVABLE, count = 1, gap = 3, edge = "us"}, {filter = "HELPFUL", count = 1, gap = 3, spells = ns.spells("friends"), edge = "gold"}}
        or {{filter = REMOVABLE, count = 1, gap = 3, edge = "us"}, {filter = "HELPFUL|BIG_DEFENSIVE", count = 1, gap = 3, edge = "gold"},
            {filter = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE", count = 1, gap = 3, edge = "gold"}, {filter = ns.BOSS, count = 1, gap = 3}})
    block.side:SetPoint("BOTTOMRIGHT")
    block.free = ns.auras(top, 1, "RIGHT", {{filter = REMOVABLE, count = 1, around = bar}})
    block.free:SetPoint("CENTER", bar)
    block.role = CreateFrame("Frame", nil, block.right)
    block.role:SetSize(SIDE, SIDE)
    block.role:SetPoint("BOTTOMRIGHT")
    block.role:SetFrameLevel(block.right:GetFrameLevel())
    block.side:SetFrameLevel(block.right:GetFrameLevel() + 2)
    block.role.art = ns.picture(block.role, "healer", SIDE)
    block.role.art:SetAllPoints()
    block.role:Hide()
    block.mark = ns.raidMark(block.corner, block.corner, CORNER)
    block.mark:ClearAllPoints()
    block.mark:SetPoint("TOPRIGHT")
    if ns.forever then
        block.aggro = ns.attackedLine(bar, block.shield:GetFrameLevel() + 1)
    end
    if not ns.forever then
        block.hidden = ns.hiddenDebuff(block.corner, CORNER)
        block.hidden:SetPoint("CENTER")
        block.hidden:SetFrameLevel(block.corner:GetFrameLevel() + 14)
    end
    block.ready = CreateFrame("Frame", nil, top)
    block.ready:SetSize(20, 20)
    block.ready:SetPoint("CENTER")
    block.ready.art = block.ready:CreateTexture(nil, "OVERLAY")
    block.ready.art:SetAllPoints()
    block.ready:Hide()
    block.target = ns.outline(bar, "target", 2)
    block.target:Show()
    block.target:SetAlpha(0)
    ns.hover(click, bar)
    ns.unitTip(click, true) -- names are often cut off
    return block
end

local function fitName(block)
    local most, wide = block.small and 10 or 12, block.line:GetWidth() - 2
    local words = readable(block.name:GetText())
    if words and words == block.fitted and wide == block.fittedTo and most == block.fittedFrom then
        return
    end
    block.fitted, block.fittedTo, block.fittedFrom = words, wide, most
    block.name:SetFont(ns.FONT, most, "OUTLINE")
    local long = readable(block.name:GetStringWidth())
    if long and long > wide then
        block.name:SetFont(ns.FONT, math.max(LEAST, math.floor(most * wide / long * 2) / 2), "OUTLINE")
    end
end

-- The name ends before a mark in the corner.
local function room(block)
    block.line:SetSize(group.wide - 5 - (block.mark:IsShown() and (CORNER + 1) * block.scale or 0), (block.small and 10 or 12) + 5)
    fitName(block)
    block.state:SetPoint("BOTTOMRIGHT", -5 - (block.role:IsShown() and (SIDE + 1) * block.scale or 0), 5)
end

-- The icons stand above the mana.
local function seat(block)
    local low = block.mana:IsShown() and 6.5 or 4
    if block.low ~= low and not InCombatLockdown() then
        block.low = low
        for part, at in pairs({left = {"BOTTOMLEFT", 4, low}, right = {"BOTTOMRIGHT", -4, low}, corner = {"TOPRIGHT", -4, -3}}) do
            block[part]:ClearAllPoints()
            block[part]:SetPoint(at[1], at[2] / block.scale, at[3] / block.scale)
        end
    end
end

-- Beside a sign the first icon starts left of it and the second one goes on to the right.
local function growFrom(block, sign)
    if block.beside ~= sign and not InCombatLockdown() then
        block.beside = sign
        local side = sign and "LEFT" or "RIGHT"
        block.side:SetFlowLayoutAnchorPoint("BOTTOM" .. side)
        block.side:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[sign and "Right" or "Left"], AnchorUtil.FlowDirection.Down)
        block.side:ClearAllPoints()
        block.side:SetPoint("BOTTOM" .. side)
    end
end

local function drawRole(block, role)
    block.role:SetShown(ns.saved.raidRoles and role ~= nil)
    if role then
        ns.setSign(block.role.art, role)
    end
    growFrom(block, block.role:IsShown())
    room(block)
end

local function roleOf(unit)
    local role = readable(UnitGroupRolesAssigned(unit))
    return role == "HEALER" and "healer" or (role == "TANK" or GetPartyAssignment and readable(GetPartyAssignment("MAINTANK", unit)) == true) and "tank" or nil
end

-- What keeps somebody from playing along, and whether auras say nothing about them then.
local function stateOf(block)
    local unit = block.unit
    if readable(UnitIsConnected(unit)) == false then
        return "Offline", true
    elseif readable(UnitIsDeadOrGhost(unit)) == true then
        return UnitHasIncomingResurrection and readable(UnitHasIncomingResurrection(unit)) and "Rezzing" or readable(UnitIsGhost(unit)) and "Ghost" or "Dead", true
    elseif block.away then
        if C_IncomingSummon and readable(C_IncomingSummon.HasIncomingSummon(unit)) then
            return SUMMONS[readable(C_IncomingSummon.IncomingSummonStatus(unit)) or 0] or "", false
        end
        return UnitPhaseReason and type(readable(UnitPhaseReason(unit))) ~= "nil" and "Phased" or "", false
    end
    return "", false
end

local watch, drawMana
local function drawHealth(block)
    local unit = block.unit
    local state, still = stateOf(block)
    block.bar.fill:SetValue(UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
    block.state:SetText(state)
    if state == "Offline" then
        block.bar.fill:SetStatusBarColor(unpack(OFFLINE))
    end
    if still ~= block.still then
        block.still = still
        watch(block, true)
        drawMana(block)
    end
    ns.drawShield(block, unit)
    block.heal:SetMinMaxValues(0, block.prediction:GetMissingHealth())
    block.heal:SetValue((block.prediction:GetIncomingHeals()))
    block.eaten:SetMinMaxValues(0, block.prediction:GetCurrentHealth())
    block.eaten:SetValue((block.prediction:GetHealAbsorbs()))
end

function drawMana(block)
    local role = roleOf(block.unit)
    local on = ns.saved.raidMana and not block.still and (role == "healer" or ns.forever and MANA[readable(UnitClassBase(block.unit)) or ""] == true)
    drawRole(block, role)
    block.mana:SetShown(on)
    seat(block)
    if on then
        block.mana:SetStatusBarColor(ns.powerColor("MANA", readable(UnitClassBase(block.unit))))
        block.mana:SetValue(UnitPowerPercent(block.unit, Enum.PowerType.Mana, false, CurveConstants.ScaleTo100))
    end
end

-- What changes without an event of its own.
local function drawView(block)
    local unit = block.unit
    if block.aggro then
        block.aggro:Draw(unit)
    end
    alphaFrom(block.target, C_Secrets.CanCompareUnitTokens(unit, "target") and UnitIsUnit(unit, "target") or false, 1, 0)
    if not ns.sameUnit(unit, "player") then
        local near, asked = UnitInRange(unit)
        if issecretvalue(asked) or asked then
            alphaFrom(block.view, near, 1, ns.saved.raidFar)
            return
        end
    end
    block.view:SetAlpha(1)
end

local function drawBlock(block)
    local unit = block.unit
    if not UnitExists(unit) then
        return
    end
    ns.nameUnit(block.name, unit)
    fitName(block)
    ns.classColor(block.bar.fill, unit)
    block.mark:Draw(unit)
    drawHealth(block)
    drawMana(block)
    drawView(block)
end

local function each(call)
    if group.live then
        for _, block in ipairs(group.blocks) do
            if UnitExists(block.unit) then
                call(block)
            end
        end
    end
end

local function byRole()
    return ns.saved.raidOrder == "role"
end

local function margin()
    return ns.saved.raidNumbers and not byRole() and NUMBER or 0
end

local function put(block, row, column)
    block.click:ClearAllPoints()
    block.click:SetPoint("TOPLEFT", holder, "TOPLEFT", margin() + (column - 1) * (group.wide + GAP), -(row - 1) * (group.high + GAP))
end

-- Sorted by role: tanks, healers, then everybody else, each in the order of the groups. The rows are full then and have no numbers.
local RANKS = {tank = 1, healer = 2}
local function sorted(list) -- of {index, role, team}
    table.sort(list, function(a, b)
        local one, two = RANKS[a.role] or 3, RANKS[b.role] or 3
        if one ~= two then
            return one < two
        elseif a.team ~= b.team then
            return a.team < b.team
        end
        return a.index < b.index
    end)
    return list
end

-- Which group stands in which row, yours brighter than the others. They come with the mouse: read once in a raid, and in the way
-- for the rest of it. The preview shows them.
local function drawNumbers()
    if group.margin then
        ns.come(group.margin, ns.saved.raidNumbers and not byRole() and (ns.isSample("raid") or group.live and holder:IsMouseOver()) or false)
    end
end

local function number(rows, mine)
    for row = 1, MOST / ROW do
        local text = group.numbers[row]
        if not text then
            group.margin = group.margin or CreateFrame("Frame", nil, holder)
            group.margin:SetAllPoints()
            text = ns.text(group.margin, 13, "soft", "OUTLINE")
            group.numbers[row] = text
        end
        text:SetPoint("CENTER", holder, "TOPLEFT", (NUMBER - GAP) / 2, -(row - 1) * (group.high + GAP) - group.high / 2)
        text:SetText(rows[row] or "")
        text:SetTextColor(unpack(ns.COLORS[rows[row] == mine and "text" or "soft"]))
        text:SetShown(rows[row] ~= nil)
    end
    drawNumbers()
end

-- Groups without anybody take no room. Numbers nobody has yet get the free places, for whoever comes during a fight.
local function place()
    local people, all, rows, shown, mine = {}, {}, {}, {}, nil
    for index = 1, MOST do
        local name, _, team = GetRaidRosterInfo(index)
        if name and team then
            all[#all + 1] = {index = index, role = roleOf("raid" .. index), team = team}
            mine = ns.sameUnit("raid" .. index, "player") and team or mine
        end
    end
    for i, one in ipairs(byRole() and sorted(all) or all) do
        local team = byRole() and math.ceil(i / ROW) or one.team
        people[team] = people[team] or {}
        table.insert(people[team], one.index)
    end
    local free, row = {}, 0
    for team = 1, MOST / ROW do
        if people[team] then
            row = row + 1
            shown[row] = team
            for column = 1, ROW do
                local index = people[team][column]
                if index then
                    rows[index] = true
                    put(group.blocks[index], row, column)
                else
                    free[#free + 1] = {row, column}
                end
            end
        end
    end
    for more = row + 1, MOST / ROW do
        for column = 1, ROW do
            free[#free + 1] = {more, column}
        end
    end
    for index = 1, MOST do
        if not rows[index] then
            put(group.blocks[index], unpack(table.remove(free, 1)))
        end
    end
    number(shown, mine)
end

local function groups()
    local seen, count = {}, 0
    for index = 1, MOST do
        local name, _, number = GetRaidRosterInfo(index)
        if name and number and not seen[number] then
            seen[number], count = true, count + 1
        end
    end
    return math.max(byRole() and math.ceil(GetNumGroupMembers() / ROW) or count, 1)
end

local function size(rows)
    local small = rows > FEW
    group.wide, group.high = ns.saved.raidLong, ns.saved.raidHigh
    if small then
        group.wide, group.high = math.min(group.wide, SMALL), math.min(group.high, LOW)
    end
    -- Icons as large as the line below the name, as five of them fit beside each other, and as the sign in the corner fits above.
    local scale = math.min((group.wide - 8) / 65, (group.high - (small and 21 or 23)) / SIDE, (group.high - 9.5) / (CORNER + SIDE))
    scale = math.max(0.7, math.min(scale, 1.8))
    for _, block in ipairs(group.blocks) do
        block.click:SetSize(group.wide, group.high)
        if block.small ~= small or block.scale ~= scale then
            block.small, block.scale, block.low = small, scale, nil
            for _, part in ipairs({"left", "right", "corner"}) do
                block[part]:SetScale(scale)
            end
        end
        seat(block)
        room(block)
    end
end

local function fit(rows)
    local wide, high = margin() + ROW * (group.wide + GAP) - GAP, rows * (group.high + GAP) - GAP
    holder:SetSize(wide, high)
    anchor.fit(wide, high)
    anchor.place()
    if ns.placeCalls then
        ns.placeCalls() -- they stand above
    end
end

local function inBattle()
    return select(2, IsInInstance()) == "pvp"
end

function watch(block, on)
    block.away = on and block.unit ~= nil and readable(UnitIsVisible(block.unit)) == false -- as in the party frames
    local unit = on and not block.away and not block.still and block.unit or nil
    local saved, boss = ns.saved, not ns.forever and ns.saved.raidBoss and not inBattle()
    if not InCombatLockdown() then
        for i, shown in ipairs(ns.forever and {saved.raidFree, saved.raidSaves} or {saved.raidFree, saved.raidSaves, saved.raidSaves, boss}) do
            block.side:SetAuraGroupEnabled("Group" .. i, shown)
        end
    end
    block.tend:Watch(saved.raidTend and unit or nil)
    block.free:Watch(saved.raidFree and unit or nil)
    block.side:Watch((saved.raidFree or saved.raidSaves or boss) and unit or nil)
    if block.hidden then
        block.hidden:Watch(boss and unit or nil)
    end
end

-- How many the preview shows: what is usual there, until you choose. {players, ...}
local SIZES, chosen = {10, 25, 40}, {}
ns.RAID_SIZES = SIZES
function ns.raidSize(value)
    local at = ns.editPlace()
    if value then
        chosen[at] = value
        group.update()
    end
    return chosen[at] or at == "raid" and SIZES[2] or SIZES[1]
end

-- The icons of somebody in the preview.
local function drawIcons(block, data)
    if not block.samples then
        block.samples = {tend = {}, side = {}, free = CreateFrame("Frame", nil, block.free:GetParent())}
        block.samples.free:SetAllPoints(block.bar)
        ns.outline(block.samples.free, "dark", -3):Show()
        ns.outline(block.samples.free, "us", 0):Show()
        for i = 1, 3 do
            block.samples.tend[i] = ns.flatIcon(block.left, TEND)
            block.samples.tend[i]:SetPoint("BOTTOMLEFT", (i - 1) * (TEND + 1.3), 0)
        end
        for i = 1, 2 do
            local icon = ns.flatIcon(block.right, SIDE)
            icon.edges = {gold = ns.outline(icon, "gold", 0), us = ns.outline(icon, "us", 0)}
            block.samples.side[i] = icon
        end
    end
    local spells, saved = ns.TENDED[ns.class], ns.saved
    for i, icon in ipairs(block.samples.tend) do
        icon:SetShown(data ~= nil and saved.raidTend and spells ~= nil and i <= (data.tended or 0))
        icon.art:SetTexture(spells and C_Spell.GetSpellTexture(spells[(i - 1) % 2 + 1]))
    end
    local side, free = {}, false
    for _, what in ipairs(data and data.side or {}) do
        if what == "free" then
            free = saved.raidFree
        end
        if what == "free" and saved.raidFree or what ~= "free" and saved.raidSaves then
            side[#side + 1] = what
        end
    end
    block.samples.free:SetShown(free)
    for i, icon in ipairs(block.samples.side) do
        icon:SetPoint("BOTTOMRIGHT", (block.role:IsShown() and i - 2 or 1 - i) * (SIDE + 2), 0)
        icon:SetShown(side[i] ~= nil)
        icon.edges.gold:SetShown(side[i] ~= "free")
        icon.edges.us:SetShown(side[i] == "free")
        icon.art:SetTexture(side[i] and C_Spell.GetSpellTexture(side[i] == "free" and 589 or side[i]))
    end
end

local function drawSamples()
    local many = ns.raidSize()
    local rows = math.ceil(many / ROW)
    size(rows)
    local places = {}
    for index = 1, many do
        local data = SAMPLES[index]
        places[index] = {index = index, role = data.healer and "healer" or data.tank and "tank" or nil, team = math.ceil(index / ROW)}
    end
    for place, one in ipairs(byRole() and sorted(places) or places) do
        put(group.blocks[one.index], math.ceil(place / ROW), (place - 1) % ROW + 1)
    end
    for index, block in ipairs(group.blocks) do
        local data = index <= many and SAMPLES[index] or nil
        block.click:SetShown(data ~= nil)
        if data then
            block.name:SetText(data[1])
            fitName(block)
            if data.state == "Offline" then
                block.bar.fill:SetStatusBarColor(unpack(OFFLINE))
            else
                block.bar.fill:SetStatusBarColor(ns.classShade(data[2]))
            end
            block.bar.fill:SetValue(data[3])
            block.heal:SetValue(0)
            block.eaten:SetValue(0)
            block.mana:SetShown(data[4] ~= nil and not data.state and ns.saved.raidMana)
            block.mana:SetValue(data[4] or 0)
            block.state:SetText(data.state or "")
            if block.aggro then
                block.aggro:SetShown(data.aggro == true and ns.saved.partyThreat)
            end
            block.mark:SetShown(data.mark ~= nil)
            if data.mark then
                block.mark.art:SetSpriteSheetCell(data.mark, 4, 4)
            end
            seat(block)
            drawRole(block, data.healer and "healer" or data.tank and "tank" or nil)
            drawIcons(block, not data.state and data or nil)
            block.ready:Hide()
            block.target:SetAlpha(data.target and 1 or 0)
            block.view:SetAlpha(data.far and ns.saved.raidFar or 1)
        end
    end
    local teams = {}
    for row = 1, rows do
        teams[row] = row
    end
    number(teams, 1)
    fit(rows)
end

-- The game's own raid frames go to a hidden parent. Its panel at the edge of the screen stays: marks and ready check are there.
local attic, home = CreateFrame("Frame"), nil
attic:Hide()
local function hideOld(on)
    local old = CompactRaidFrameContainer
    if old and on and old:GetParent() ~= attic then
        home = old:GetParent()
        old:SetParent(attic)
    elseif old and not on and home then
        old:SetParent(home)
        home = nil
    end
end

local function update()
    if InCombatLockdown() then
        group.late = true
        return
    end
    group.late = nil
    local sample = ns.isSample("raid")
    local live = IsInRaid() and select(2, IsInInstance()) ~= "arena" and not sample and (ns.forever or ns.saved.raidOutside or inBattle())
    if (live or sample) and #group.blocks == 0 then
        for index = 1, MOST do
            group.blocks[index] = newBlock(index)
        end
    end
    for _, block in ipairs(group.blocks) do
        if live and not group.live then
            RegisterUnitWatch(block.click)
        elseif not live then
            if group.live then
                UnregisterUnitWatch(block.click)
            end
            block.click:Hide() -- those of the preview too
        end
        block.click:EnableMouse(not sample)
        watch(block, live)
        if block.samples and not sample then
            drawIcons(block, nil)
        end
    end
    group.live = live
    hideOld(live)
    if live then
        local rows = groups()
        size(rows)
        place()
        fit(rows)
        each(drawBlock)
    elseif sample then
        drawSamples()
    else
        number({})
    end
end
group.update = update

local function drawReady(event)
    each(function(block)
        local status = event ~= "gone" and readable(GetReadyCheckStatus(block.unit)) or nil
        block.ready:SetShown(status ~= nil)
        if status then
            block.ready.art:SetTexture(READY[status == "waiting" and event == "READY_CHECK_FINISHED" and "notready" or status])
        end
    end)
    if event == "READY_CHECK_FINISHED" then
        C_Timer.After(6, function() drawReady("gone") end)
    end
end

local UNIT_EVENTS = {
    UNIT_HEALTH = drawHealth, UNIT_MAXHEALTH = drawHealth, UNIT_HEAL_PREDICTION = drawHealth, UNIT_ABSORB_AMOUNT_CHANGED = drawHealth, UNIT_CONNECTION = drawBlock,
    UNIT_POWER_FREQUENT = drawMana, UNIT_MAXPOWER = drawMana, UNIT_NAME_UPDATE = drawBlock,
}

function ns.aboveChat()
    return math.max(ABOVE_CHAT, ns.chatTabs and CHAT + ns.chatTabs() + 8 or 0)
end

local BOSSES = 451 -- how far from the top the game's boss frames reach, where the layout in Windows.lua puts them
local function start()
    group.wide, group.high = ns.saved.raidLong, ns.saved.raidHigh
    anchor = ns.anchor("raid", "Raid frames", 0, 0, margin() + ROW * (group.wide + GAP) - GAP, 2 * (group.high + GAP) - GAP)
    -- As high as your own frame, its middle at the same line, but never on the chat or the boss frames. The bars begin where the
    -- chat's shade does, the numbers stand further out. Where the screen is too narrow for both it is above your own frame.
    function anchor.home()
        local left, low, _, high = nil, nil, nil, nil
        if SlideUIPlayer and ns.isOn("units") and not ns.db.places.player then
            left, low, _, high = ns.rectOf(SlideUIPlayer)
        end
        local width, height = anchor:GetSize()
        local edge = math.max(ns.chatEdge() or EDGE, margin())
        if left and left < edge - margin() + width then
            edge = EDGE -- a little further out there is still room beside it
        end
        local above = ns.metersAbove(ns.aboveChat(), edge + width)
        local narrow = left and left < edge - margin() + width
        local over = narrow and low < above + 1.5 * height
        if left and not narrow then
            above = math.max(above, math.floor(math.min(low + high / 2 - height / 2, UIParent:GetHeight() - BOSSES - height) + 0.5))
        end
        return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", edge - margin(), over and low + high + 12 or above
    end
    ns.raidAnchor = anchor
    ns.overBags(anchor, function() return group.live end)
    anchor.place()
    anchor.fit()
    holder = CreateFrame("Frame", nil, anchor.body)
    holder:SetPoint("TOPLEFT")
    anchor.grid = holder
    local units, blockOf = {}, {}
    for index = 1, MOST do
        units[index], blockOf["raid" .. index] = "raid" .. index, index
    end
    ns.unitEvents(UNIT_EVENTS, units, function(_, event, unit)
        local block = group.live and group.blocks[blockOf[readable(unit) or ""]]
        if block and UnitExists(block.unit) then
            UNIT_EVENTS[event](block)
        end
    end)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_ROLES_ASSIGNED", "RAID_TARGET_UPDATE", "PLAYER_TARGET_CHANGED",
            "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event:find("^READY") then
            drawReady(event)
        elseif event == "RAID_TARGET_UPDATE" then
            each(function(block)
                block.mark:Draw(block.unit)
                room(block)
            end)
        elseif event:find("^INCOMING") then
            each(drawHealth)
        elseif event == "PLAYER_TARGET_CHANGED" then
            each(drawView)
        elseif event ~= "PLAYER_REGEN_ENABLED" or group.late then
            update()
            each(function(block) -- in a fight the numbers can move on to somebody else
                drawBlock(block)
                watch(block, true)
            end)
        end
    end)
    ns.every(0.1, drawNumbers)
    ns.fadeTab()
    ns.every(0.25, function()
        each(function(block)
            drawView(block)
            if (readable(UnitIsVisible(block.unit)) == false) ~= block.away then
                watch(block, true)
                drawHealth(block)
            end
        end)
    end)
    ns.frameGroups.raid = group
    update()
end

ns.module({key = "raid", name = "Raid frames", text = ns.forever and "Compact frames for raids of up to 40 players." or "Compact frames for battlegrounds and raids of up to 40 players.", default = ns.forever or false, start = start, page = function(on)
    local kit = ns.kit
    if not ns.forever then
        kit.toggle(on, "raidOutside", "Also in raids", "Off: the game's own frames there. Battlegrounds always have these.")
    end
    local try = kit.row(on, "Try a size", "The samples on your screen, with this many players.", 160)
    for i, many in ipairs(SIZES) do
        local pick = kit.button(try, tostring(many), 44, 26, function()
            ns.raidSize(many)
            kit.refresh()
        end)
        pick:SetPoint("RIGHT", (i - #SIZES) * 50, 0)
        kit.control(function() ns.lit(pick, ns.raidSize() == many) end)
    end
    kit.choice(on, "raidOrder", "Order", "Role: tanks first, then healers.", {{"group", "Group"}, {"role", "Role"}})
    kit.slider(on, "raidLong", "Width", 60, 140, 2, kit.pixels, "Narrower with four or more groups.")
    kit.slider(on, "raidHigh", "Height", 32, 60, 2, kit.pixels)
    kit.slider(on, "raidFar", "Out of range", 0.2, 1, 0.05, kit.percent, "How visible they stay.")
    kit.heading(on, "What it shows")
    local shows = {{"raidFree", "crowd", "Dispel", "Debuffs you can remove, with a light blue frame around the player."},
        {"raidSaves", "guard", "Defensives", "Such as Divine Shield, with a golden edge."},
        {"raidTend", "healer", "Your heals", "Up to three of your own heals and shields."}}
    if not ns.forever then
        shows[4] = {"raidBoss", "dots", "Boss debuffs", "What the boss put on them. Not in battlegrounds."}
    end
    tAppendAll(shows, {{"raidRoles", "tank", "Roles", "A sign for tanks and healers."}, {"raidMana", "resource", "Mana", ns.forever and "Of everybody who can heal." or "Of healers."},
        {"raidNumbers", "number", "Group numbers", "Before each row, with the mouse on the frames."}})
    kit.tiles(on, shows)
    kit.elsewhere(on, "Which heals and defensives", "The same ones as on the party frames.", "party")
end})
