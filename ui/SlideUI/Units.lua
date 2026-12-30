-- Player, target and focus outside arenas, in the same block as the arena frames. Inside arenas the party and enemy frames
-- show all of it already, so these stay away there.
local _, ns = ...
local readable = ns.readable
local PIXEL, SMALL, AURA = 2 / 3, 20, 30
local PLACES = {player = {"Player", -300, -105}, target = {"Target", 300, -105}, focus = {"Focus", 300, -200}}
local SAMPLES = {
    target = {name = "Grodan", spec = 70, class = "PALADIN", health = 38, cast = 19750},
    focus = {name = "Selwyn", spec = 257, class = "PRIEST", health = 92},
}
local blocks, bars = {}, {}
local group = {}

local function drawIcon(block)
    local unit = block.unit
    if unit == "player" then
        ns.specIcon(block.icon, unit)
    elseif readable(UnitIsPlayer(unit)) then
        block.icon.art:SetTexture(nil)
        ns.specIcon(block.icon, unit)
    else
        block.icon:Show()
        block.icon.art:SetTexCoord(0.12, 0.88, 0.12, 0.88)
        SetPortraitTexture(block.icon.art, unit)
    end
end

local drawPower = ns.drawPower

local function drawBlock(block)
    if group.sample and block.unit ~= "player" or not UnitExists(block.unit) then
        return
    end
    ns.nameUnit(block.name, block.unit)
    ns.unitColor(block.bar.fill, block.unit)
    drawIcon(block)
    ns.drawHealth(block)
    drawPower(block)
    block.mark:Draw(block.unit)
    if block.pvp then
        block.pvp.draw()
    end
    if block.level then
        block.level:Draw(block.unit)
    end
    if block.unit == "target" then
        ns.drawFocus(block.focus, "target")
    end
end

local function newBlock(key)
    local title, x, y = unpack(PLACES[key])
    local anchor = ns.anchor(key, title, x, y, 221, 37)
    anchor.place()
    anchor.fit()
    local holder = CreateFrame("Frame", nil, anchor.body)
    holder:SetPoint("CENTER")
    holder:SetScale(PIXEL)
    anchor.grid = holder
    anchor.snap()
    local block = ns.unitBlock("SlideUI" .. title, holder, key == "player", key)
    block.unit, block.holder, block.anchor = key, holder, anchor
    block.click:SetPoint("CENTER")
    local WIDTH, HEIGHT = ns.frameSize(key)
    function block.resize()
        local width = ns.saved[key .. "Long"]
        local wide = HEIGHT + 5 + width
        block.name:SetShown(ns.saved[key .. "Name"])
        holder:SetSize(wide, HEIGHT)
        anchor.fit(math.floor(wide * PIXEL + 0.5), math.floor(HEIGHT * PIXEL + 0.5))
        block.fit()
        if block.cast then
            local below = ns.forever and ns.saved[key .. "Icon"] == false -- the level stands there
            block.cast:Fit(ns.CAST, below and width or wide)
            block.cast:ClearAllPoints()
            block.cast:SetPoint("TOPLEFT", block.icon, below and "BOTTOMRIGHT" or "BOTTOMLEFT", below and 5 or 0, below and -4 or -3) -- as in the arena
        end
    end
    block.click:SetAttribute("unit", key)
    block.click:SetAttribute("*type2", "togglemenu")
    block.click:SetAttribute("toggleForVehicle", true)
    block.healer:Hide()
    block.mana:Show()
    if key ~= "player" then
        block.cast = ns.castBar(block.view, HEIGHT + 5 + WIDTH, ns.CAST, "units")
        block.cast.ask = key .. "Kick"
        block.cast:SetUnit(key)
        block.auras = ns.auras(block.view, AURA, "RIGHT", ns.forever and {
            {filter = "HARMFUL|PLAYER", count = 5},
            {filter = "HELPFUL", count = 4}, -- nothing is marked as important there
        } or {
            {filter = "HARMFUL|PLAYER", count = 5},
            {filter = "HELPFUL|BIG_DEFENSIVE", count = 2, lit = true},
            {filter = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE", count = 2, lit = true},
        }, "TOP")
        block.auras:SetPoint("BOTTOMLEFT", block.bar, "TOPLEFT", 0, 5)
        block.auras:Watch(key)
        ns.dotLine(block.bar, 60, 24):Set(key)
    end
    if key == "player" then -- crossed swords where others have their name, on the icon if you want yours too
        block.fight = CreateFrame("Frame", "SlideUIFight", block.name:GetParent())
        block.fight:SetSize(30, 30)
        block.fight:SetPoint("LEFT", 9, 0)
        for _, way in ipairs({{-1, -1}, {-1, 1}, {1, -1}, {1, 1}, {0, -2}}) do
            local rim = ns.sign(block.fight, "all_pvp", 30, "dark")
            rim:SetDrawLayer("BACKGROUND")
            rim:SetPoint("CENTER", way[1], way[2])
        end
        ns.sign(block.fight, "all_pvp", 30):SetPoint("CENTER")
        block.fight:SetFrameLevel(block.icon:GetFrameLevel() + 6)
        function block.fight.draw()
            local named, crest = ns.saved.playerName, block.pvp
            local x = crest and crest:IsShown() and crest.ends + 5 or 9 -- beside the crest
            block.fight:ClearAllPoints()
            block.fight:SetPoint(named and "CENTER" or "LEFT", named and block.icon or block.name:GetParent(), named and "TOPRIGHT" or "LEFT", named and -4 or x, named and -4 or 0)
            block.fight:SetScale(named and 0.8 or 1)
            block.fight:SetShown(ns.saved.playerFight and (ns.isSample("units") or readable(UnitAffectingCombat("player")) == true))
        end
        block.fight.draw()
        if ns.forever then -- others may attack you: the crest of your side, where healers in the group have their sign. The game's own pictures
            local words = block.name:GetParent()
            local crest = CreateFrame("Frame", nil, words)
            crest.art = crest:CreateTexture(nil, "OVERLAY")
            crest.art:SetAllPoints()
            local scale = math.min((HEIGHT - 10) / 38, 1)
            function crest.draw()
                local alone, mark = readable(UnitIsPVPFreeForAll("player")) == true, block.mark
                local shown = ns.isSample("units") or not IsInInstance() and (alone or readable(UnitIsPVP("player")) == true)
                crest.art:SetAtlas(alone and "UI-HUD-UnitFrame-Player-PVP-FFAIcon"
                    or "UI-HUD-UnitFrame-SmallCircle-" .. (UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"))
                local wide = (alone and 24 or 32) * scale
                crest:SetSize(wide, (alone and 38 or 36) * scale)
                crest:SetPoint("LEFT", 9, 0)
                crest:SetShown(shown)
                crest.ends = 9 + wide
                mark:ClearAllPoints()
                if shown then -- a raid mark stands beside it then: on the edge it would lie on the crest
                    mark:SetPoint("LEFT", words, crest.ends + 5, 0)
                    crest.ends = crest.ends + (mark:IsShown() and 5 + mark:GetWidth() or 0)
                else
                    mark:SetPoint("CENTER", block.bar, "TOPLEFT", 10, 0)
                end
                block.nameAfter(shown and crest.ends + 6 - 13 or 0)
                block.fight.draw()
            end
            block.pvp = crest
            crest.draw()
        end
    end
    if key == "player" and ns.forever then
        block.focus:Hide() -- lit up there without a focus, and yourself as focus says nothing in the open world
    elseif key == "focus" then
        block.focus:SetAlpha(1) -- says what this one is
    end
    block.resize()
    blocks[key] = block
    return block
end

local function newLine(name, unit, block, width)
    bars[unit] = ns.unitLine(name, unit, block.holder, width, SMALL, block.unit)
    block.anchor.lines = {bars[unit].click}
    return bars[unit].click
end

-- The target's target stands beside it, shorter where the quests or the edge of the screen are near. Without enough room for a name it
-- goes above the buffs, as wide as ever: below the cast bar begins what your focus has.
local LONG, SHORT, HANGS = 130, 90, 14 -- HANGS: how far the pictures of the quests reach out of their list, and a little air
local stands
local function putTargetTarget()
    local target, line = blocks.target, bars.targettarget
    local left, low, wide, high = ns.rectOf(target.bar)
    if not left or InCombatLockdown() then
        return
    end
    local free = UIParent:GetWidth() - 4
    local x, y, _, tall = ns.rectOf(ObjectiveTrackerFrame)
    if x and left < x and low < y + tall and y < low + high then
        free = math.min(free, x - HANGS)
    end
    local room = math.floor((free - left - wide) * target.bar:GetWidth() / wide) - 8
    local now = room < SHORT and 0 or math.min(room, LONG)
    if now == stands then
        return
    end
    stands = now
    line.long(now == 0 and LONG or now)
    line.click:ClearAllPoints()
    if now == 0 then
        line.click:SetPoint("BOTTOMRIGHT", target.bar, "TOPRIGHT", 0, 5 + AURA + 5)
    else
        line.click:SetPoint("LEFT", target.bar, "RIGHT", 8, 0)
    end
end

local function drawSample()
    for key, data in pairs(SAMPLES) do
        local block = blocks[key]
        block.name:SetText(data.name)
        block.icon:Show()
        ns.sampleIcon(block.icon.art, data.class, data.spec)
        block.bar.fill:SetStatusBarColor(ns.classShade(data.class))
        block.bar.fill:SetValue(data.health)
        ns.healthText(block, key, nil, data.health)
        block.dead:Hide()
        for _, line in ipairs(blocks.player.targets) do
            line:SetAlpha(0)
        end
        block.setPower(1)
        block.mana:SetStatusBarColor(ns.powerColor("MANA", data.class))
        block.mana:SetValue(80)
        block.shield:SetValue(0)
        block.mark:Draw(nil)
        if block.level then
            block.level:Sample("24")
        end
        block.auras:Watch(nil)
        block.cast:SetUnit(nil)
        if data.cast then
            block.cast:Sample(C_Spell.GetSpellName(data.cast) or "", C_Spell.GetSpellTexture(data.cast), 0.55)
        end
    end
end

-- A creature turns red once it fights you.
local function drawColor(block)
    if block.unit ~= "player" then
        ns.unitColor(block.bar.fill, block.unit)
    end
end

-- Only out of combat: units that come and go are shown by the game itself, except in the preview.
function group.update()
    blocks.player.fight.draw()
    if InCombatLockdown() then
        return
    end
    local sample, arena = ns.isSample("units"), select(2, IsInInstance()) == "arena"
    for _, bar in pairs(bars) do
        bar.click:EnableMouse(not sample)
    end
    for key, block in pairs(blocks) do
        block.resize()
        block.holder:SetShown(sample or not arena)
        block.click:EnableMouse(not sample)
        if key ~= "player" and sample ~= group.sample then
            if sample then
                UnregisterUnitWatch(block.click)
                block.click:Show()
            else
                RegisterUnitWatch(block.click)
                block.auras:Watch(key)
                block.cast:SetUnit(key)
            end
        end
    end
    bars.pet.long(ns.forever and ns.saved.playerLong or blocks.player.bar:GetWidth()) -- the level stands beside it
    putTargetTarget()
    group.sample = sample
    if sample then
        drawSample()
    elseif arena then
        return
    end
    for _, block in pairs(blocks) do
        drawBlock(block)
    end
    if not sample then
        ns.drawTarget(blocks.player)
    end
    for _, bar in pairs(bars) do
        bar.draw()
    end
end

local EVENTS = {
    UNIT_HEALTH = ns.drawHealth, UNIT_MAXHEALTH = ns.drawHealth, UNIT_ABSORB_AMOUNT_CHANGED = ns.drawHealth,
    UNIT_HEAL_PREDICTION = ns.drawHealth, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = ns.drawHealth,
    UNIT_POWER_FREQUENT = drawPower, UNIT_MAXPOWER = drawPower, UNIT_DISPLAYPOWER = drawPower,
    UNIT_NAME_UPDATE = drawBlock, UNIT_LEVEL = drawBlock, UNIT_FACTION = drawBlock, UNIT_THREAT_LIST_UPDATE = drawColor, UNIT_THREAT_SITUATION_UPDATE = drawColor, UNIT_PORTRAIT_UPDATE = drawIcon,
}

local function start()
    local player, target, focus = newBlock("player"), newBlock("target"), newBlock("focus")
    newLine("SlideUIPet", "pet", player, ns.saved.playerLong):SetPoint("TOPLEFT", player.bar, "BOTTOMLEFT", 0, -4)
    newLine("SlideUITargetTarget", "targettarget", target, LONG)
    putTargetTarget()
    ns.every(1, putTargetTarget) -- both can be moved
    player.click:Show()
    for _, bar in pairs(bars) do
        RegisterUnitWatch(bar.click)
    end
    local attic = CreateFrame("Frame")
    attic:Hide()
    -- Combo points and the like hang on the game's player frame, so they move over to ours.
    -- With Class resource on, only totems are left in there. The game puts it back whenever it lays its frame out anew.
    local extras, busy = PlayerBottomManagedFrameContainer, false
    local function moveExtras()
        if not extras or busy or InCombatLockdown() then
            return
        end
        busy = true
        extras:SetParent(player.view)
        extras:ClearAllPoints()
        extras:SetPoint("TOP", player.bar, "BOTTOM", 0, -30)
        busy = false
    end
    if extras then
        hooksecurefunc(extras, "SetPoint", moveExtras)
        moveExtras()
    end
    for _, frame in ipairs({PlayerFrame, TargetFrame, FocusFrame, PetFrame}) do
        frame:SetParent(attic)
    end
    -- The game lines the pet up below its player frame again, after a loading screen for one.
    local function keepPet()
        if PetFrame:GetParent() == attic then
            return
        elseif InCombatLockdown() then
            PetFrame:SetAlpha(0)
        else
            PetFrame:SetAlpha(1)
            PetFrame:SetParent(attic)
        end
    end
    hooksecurefunc(PetFrame, "SetParent", keepPet)
    local function hear(_, event, unit)
        unit = readable(unit)
        if EVENTS[event] then
            local block = unit and blocks[unit]
            if block and (unit == "player" or not group.sample) and UnitExists(unit) then
                EVENTS[event](block)
            end
            if unit and bars[unit] then
                bars[unit].draw()
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            if not group.sample then
                target.cast:SetUnit("target")
                target.auras:Again()
                drawBlock(target)
                ns.drawTarget(player) -- as in the arena
            end
            bars.targettarget.draw()
        elseif event == "PLAYER_FOCUS_CHANGED" then
            if not group.sample then
                focus.cast:SetUnit("focus")
                focus.auras:Again()
                drawBlock(focus)
                drawBlock(target)
            end
        elseif event == "RAID_TARGET_UPDATE" then
            for _, block in pairs(blocks) do
                block.mark:Draw(not group.sample and UnitExists(block.unit) and block.unit or nil)
            end
            if player.pvp then
                player.pvp.draw()
            end
        elseif event == "UNIT_PET" or event == "UNIT_TARGET" then
            bars.pet.draw()
            bars.targettarget.draw()
        else
            if event == "PLAYER_REGEN_ENABLED" then
                moveExtras()
                keepPet()
            end
            group.update()
        end
    end
    ns.unitEvents(EVENTS, {"player", "target", "focus", "pet"}, hear)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
            "PLAYER_SPECIALIZATION_CHANGED", "RAID_TARGET_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:RegisterUnitEvent("UNIT_PET", "player")
    events:RegisterUnitEvent("UNIT_TARGET", "target")
    events:SetScript("OnEvent", hear)
    -- The target's target sends no events of its own, and the pet's percentage goes with the fight.
    ns.every(0.25, function()
        bars.targettarget.draw()
        bars.pet.draw()
    end)
    ns.frameGroups.units = group
    group.update()
end

ns.module({key = "units", name = "Player and target", text = "Your own frame and those of your target, pet and focus." .. (ns.forever and "" or " Not in arenas."), default = false, start = start, page = function(on)
    local kit = ns.kit
    kit.each(on)
    kit.eachSlider(on, "Long", "Width", 180, 400, 10, kit.pixels)
    kit.eachSlider(on, "High", "Height", 40, 72, 2, kit.pixels, "Changes after you reload the interface.")
    kit.heading(on, "What it shows")
    kit.eachTiles(on, {{"Icon", "units", "Icon", ns.forever and "Class of a player, face of a creature." or "Spec or class of a player, face of a creature."}, {"Name", "names", "Name"},
        {"Kick", "castbar", ns.KICK[1], ns.KICK[2], {target = true, focus = true}},
        {"Fight", "all_pvp", "In a fight", "Crossed swords as long as you are in a fight.", {player = true}}})
    kit.eachChoice(on, "Health", unpack(ns.HEALTH))
end})
