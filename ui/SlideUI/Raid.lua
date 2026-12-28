-- Raid frames: up to 40 small ones, a row for each group. In retail only in battlegrounds. Each button belongs to one raid number for good and
-- the game shows it by itself, so whoever joins in a fight has a frame. Only the places wait for the end of the fight.
local _, ns = ...
local readable, alphaFrom = ns.readable, ns.alphaFrom
local GAP, MOST, ROW, POWER, TEND, DISPEL, FAR = 4, 40, 5, 4, 13, 18, 0.45
local FEW, SMALL, LOW = 3, 64, 28 -- more groups than that are smaller
local EDGE, ABOVE_CHAT = 16, 225
local NUMBER = 12 -- for the number of the group before each row, which stands in the edge the frames keep to the screen
local MANA = {PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true}
local READY = {ready = "Interface\\RaidFrame\\ReadyCheck-Ready", notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting"}
local SAMPLES = {
    {"Dredge", "WARRIOR", 74, aggro = true}, {"Selwyn", "PRIEST", 100, 82}, {"Tessa", "HUNTER", 28}, {"Morrak", "MAGE", 92}, {"Grodan", "PALADIN", 100, 60},
    {"Thessa", "DRUID", 88, 45}, {"Vex", "ROGUE", 0, dead = true}, {"Kael", "WARLOCK", 100}, {"Runa", "SHAMAN", 63, 90}, {"Orin", "WARRIOR", 100, far = true},
}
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
    local heal = CreateFrame("StatusBar", nil, bar.fill)
    heal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    heal:SetStatusBarColor(1, 1, 1, 0.3)
    heal:SetPoint("TOPLEFT", bar.fill:GetStatusBarTexture(), "TOPRIGHT")
    heal:SetPoint("BOTTOMRIGHT", bar.fill)
    heal:SetMinMaxValues(0, 1)
    heal:SetValue(0)
    block.heal = heal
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
    block.name = ns.text(top, 12, "text", "OUTLINE")
    block.name:SetPoint("TOPLEFT", 5, -4)
    block.name:SetJustifyH("LEFT")
    block.state = ns.text(top, 10, "soft", "OUTLINE")
    block.state:SetPoint("BOTTOMRIGHT", -5, 5)
    block.tend = ns.auras(top, TEND, "RIGHT", {{filter = "HELPFUL|PLAYER", count = 3, spells = ns.spells("hots")}})
    block.tend:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 4, 8)
    block.free = ns.auras(top, DISPEL, "LEFT", {{filter = "HARMFUL|RAID_PLAYER_DISPELLABLE", count = 1}})
    block.free:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    if ns.aggroSign then
        block.aggro = ns.aggroSign(view, "!", 11)
        block.aggro:SetPoint("CENTER", bar, "TOPRIGHT", -10, 0)
    end
    block.healer = ns.healerSign(top, 17)
    block.healer:SetPoint("TOPRIGHT", -4, -4)
    block.healer:Hide()
    block.mark = ns.raidMark(view, bar, 16)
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
    return block
end

-- The name ends before the sign in the corner.
local function room(block)
    block.name:SetWidth(group.wide - 10 - (block.healer:IsShown() and block.healer:GetWidth() + 1 or block.aggro and 13 or 0))
end

local function drawHealth(block)
    local unit = block.unit
    local gone = readable(UnitIsConnected(unit)) == false
    local dead = not gone and readable(UnitIsDeadOrGhost(unit)) == true
    block.bar.fill:SetValue(UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
    block.state:SetText(gone and "Offline" or dead and "Dead" or "")
    ns.drawShield(block, unit)
    block.heal:SetMinMaxValues(0, block.prediction:GetMissingHealth())
    block.heal:SetValue((block.prediction:GetIncomingHeals()))
end

local function drawMana(block)
    local healer = readable(UnitGroupRolesAssigned(block.unit)) == "HEALER"
    local on = healer or ns.forever and MANA[readable(UnitClassBase(block.unit)) or ""] == true
    block.healer:SetShown(healer)
    room(block)
    block.mana:SetShown(on)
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
            alphaFrom(block.view, near, 1, FAR)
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

local function margin()
    return ns.saved.raidNumbers and NUMBER or 0
end

local function put(block, row, column)
    block.click:ClearAllPoints()
    block.click:SetPoint("TOPLEFT", holder, "TOPLEFT", margin() + (column - 1) * (group.wide + GAP), -(row - 1) * (group.high + GAP))
end

-- Which group stands in which row, yours brighter than the others.
local function number(rows, mine)
    for row = 1, MOST / ROW do
        local text = group.numbers[row]
        if not text then
            text = ns.text(holder, 13, "soft", "OUTLINE")
            group.numbers[row] = text
        end
        text:SetPoint("CENTER", holder, "TOPLEFT", (NUMBER - GAP) / 2, -(row - 1) * (group.high + GAP) - group.high / 2)
        text:SetText(rows[row] or "")
        text:SetTextColor(unpack(ns.COLORS[rows[row] == mine and "text" or "soft"]))
        text:SetShown(ns.saved.raidNumbers and rows[row] ~= nil)
    end
end

-- Groups without anybody take no room. Numbers nobody has yet get the free places, for whoever comes during a fight.
local function place()
    local people, rows, shown, mine = {}, {}, {}, nil
    for index = 1, MOST do
        local name, _, team = GetRaidRosterInfo(index)
        if name and team then
            people[team] = people[team] or {}
            table.insert(people[team], index)
            mine = ns.sameUnit("raid" .. index, "player") and team or mine
        end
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
    return math.max(count, 1)
end

local function size(rows)
    local small = rows > FEW
    group.wide, group.high = ns.saved.raidLong, ns.saved.raidHigh
    if small then
        group.wide, group.high = math.min(group.wide, SMALL), math.min(group.high, LOW)
    end
    for _, block in ipairs(group.blocks) do
        block.click:SetSize(group.wide, group.high)
        if block.small ~= small then
            block.small = small
            ns.fitName(block.name, block.healer, small)
        end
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

local function watch(block, on)
    block.away = on and block.unit ~= nil and readable(UnitIsVisible(block.unit)) == false -- as in the party frames
    local unit = on and not block.away and block.unit or nil
    block.tend:Watch(unit)
    block.free:Watch(unit)
end

local function drawSamples()
    size(math.ceil(#SAMPLES / ROW))
    for index, block in ipairs(group.blocks) do
        local data = SAMPLES[index]
        block.click:SetShown(data ~= nil)
        if data then
            put(block, math.ceil(index / ROW), (index - 1) % ROW + 1)
            block.name:SetText(data[1])
            block.bar.fill:SetStatusBarColor(ns.classShade(data[2]))
            block.bar.fill:SetValue(data[3])
            block.heal:SetValue(0)
            block.mana:SetShown(data[4] ~= nil)
            block.mana:SetValue(data[4] or 0)
            block.state:SetText(data.dead and "Dead" or "")
            if block.aggro then
                block.aggro:SetShown(data.aggro == true and ns.saved.partyThreat)
            end
            block.healer:SetShown(data[4] ~= nil)
            room(block)
            block.mark:Draw(nil)
            block.ready:Hide()
            block.target:SetAlpha(index == 3 and 1 or 0)
            block.view:SetAlpha(data.far and FAR or 1)
        end
    end
    number({1, 2}, 1)
    fit(math.ceil(#SAMPLES / ROW))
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
    local live = IsInRaid() and not sample and (ns.forever or select(2, IsInInstance()) == "pvp")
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

local function start()
    group.wide, group.high = ns.saved.raidLong, ns.saved.raidHigh
    anchor = ns.anchor("raid", "Raid frames", 0, 0, margin() + ROW * (group.wide + GAP) - GAP, 2 * (group.high + GAP) - GAP)
    function anchor.home() -- above the chat, and it grows upwards; where the screen is too narrow for both, above your own frame
        local left, low, _, high = nil, nil, nil, nil
        if SlideUIPlayer and ns.isOn("units") and not ns.db.places.player then
            left, low, _, high = ns.rectOf(SlideUIPlayer)
        end
        local width, height = anchor:GetSize()
        local over = left and left < EDGE - margin() + width and low < ABOVE_CHAT + 1.5 * height
        return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", EDGE - margin(), over and low + high + 12 or ABOVE_CHAT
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
    for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "RAID_TARGET_UPDATE", "PLAYER_TARGET_CHANGED",
            "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event:find("^READY") then
            drawReady(event)
        elseif event == "RAID_TARGET_UPDATE" then
            each(function(block) block.mark:Draw(block.unit) end)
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
    C_Timer.NewTicker(0.25, function()
        each(function(block)
            drawView(block)
            if (readable(UnitIsVisible(block.unit)) == false) ~= block.away then
                watch(block, true)
            end
        end)
    end)
    ns.frameGroups.raid = group
    update()
end

ns.module({key = "raid", name = "Raid frames", text = ns.forever and "Compact frames for raids of up to 40 players." or "Compact frames of your whole team in battlegrounds.", default = ns.forever or false, start = start, page = function(on)
    local kit = ns.kit
    kit.slider(on, "raidLong", "Width", 60, 140, 2, kit.pixels, "Narrower with four or more groups.")
    kit.slider(on, "raidHigh", "Height", 28, 60, 2, kit.pixels)
    kit.toggle(on, "raidNumbers", "Group numbers", "Before each row. Your own group is brighter.")
end})
