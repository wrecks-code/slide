-- What a class builds up and spends beside its power: combo points, holy power, shards, runes. A row of small fields below
-- the health near the middle, in arenas and in fights. Each field is a bar over its own step, so a secret amount fills them too.
local _, ns = ...
local readable = ns.readable
local WIDTH, HEIGHT, GAP = 200, 10, 4
local WHITE = "Interface\\Buttons\\WHITE8X8"
local Power = Enum.PowerType
local CAT = 1

-- By spec id, else by class. power: counted by the game. aura: stacks of a buff on you. form: only in this shape.
-- step: how much one field holds. whole: one field for all of it. raw: counts parts of a point.
local KINDS = {
    ROGUE = {power = Power.ComboPoints, color = {0.86, 0.72, 0.32}},
    DRUID = {power = Power.ComboPoints, color = {0.86, 0.72, 0.32}, form = CAT},
    PALADIN = {power = Power.HolyPower, color = {0.92, 0.82, 0.5}},
    WARLOCK = {power = Power.SoulShards, color = {0.64, 0.52, 0.86}},
    EVOKER = {power = Power.Essence, color = {0.36, 0.74, 0.76}},
    DEATHKNIGHT = {runes = true, color = {0.52, 0.72, 0.86}},
    [267] = {power = Power.SoulShards, color = {0.88, 0.56, 0.36}, raw = true}, -- Destruction
    [269] = {power = Power.Chi, color = {0.52, 0.8, 0.66}}, -- Windwalker
    [268] = {stagger = true, color = {0.52, 0.8, 0.66}, whole = true}, -- Brewmaster
    [62] = {power = Power.ArcaneCharges, color = {0.56, 0.62, 0.9}}, -- Arcane
    [64] = {aura = 205473, most = 5, color = {0.6, 0.8, 0.92}}, -- Frost: Icicles
    [263] = {aura = 344179, most = 10, color = {0.45, 0.66, 0.9}}, -- Enhancement: Maelstrom Weapon
    [255] = {aura = 260286, most = 3, color = {0.62, 0.76, 0.46}}, -- Survival: Tip of the Spear
    [1480] = {souls = true, color = {0.66, 0.5, 0.86}, whole = true}, -- Devourer
}
local SOULS, STAR, IN_META = 1225789, 1227702, 1217607
-- The game's own rows for the same.
local THEIRS = {"RogueComboPointBarFrame", "DruidComboPointBarFrame", "PaladinPowerBarFrame", "WarlockPowerFrame", "MonkHarmonyBarFrame",
    "MageArcaneChargesFrame", "EssencePlayerFrame", "RuneFrame"}
local CLASSES = {ROGUE = true, DRUID = true, PALADIN = true, WARLOCK = true, EVOKER = true, DEATHKNIGHT = true, MONK = true, MAGE = true,
    SHAMAN = true, HUNTER = true, DEMONHUNTER = true}

if ns.forever then -- points lie on the target there, and nobody else has such a thing
    KINDS = {ROGUE = KINDS.ROGUE, DRUID = KINDS.DRUID}
    CLASSES = {ROGUE = true, DRUID = true}
end

local function specNow()
    local number = C_SpecializationInfo.GetSpecialization()
    return number and C_SpecializationInfo.GetSpecializationInfo(number) or 0
end

local function kindNow()
    return KINDS[specNow()] or KINDS[ns.class]
end

-- Stacks of a buff on you, nil where the game keeps it to itself. And whether it is there: some have no stacks.
local function stacks(spell)
    if C_Secrets.ShouldSpellAuraBeSecret(spell) then
        return nil
    end
    local fine, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spell)
    if not fine then
        return nil
    end
    return aura and aura.applications or 0, aura ~= nil
end

-- How much there is and how much fits. Both may be secret.
local function amount(kind)
    if ns.forever then
        return GetComboPoints("player", "target"), 5
    elseif kind.power then
        return UnitPower("player", kind.power, kind.raw), UnitPowerMax("player", kind.power, kind.raw)
    elseif kind.aura then
        return stacks(kind.aura), kind.most
    elseif kind.stagger then
        return UnitStagger("player"), UnitHealthMax("player")
    elseif select(2, stacks(IN_META)) then
        return stacks(STAR), GetCollapsingStarCost()
    end
    return stacks(SOULS), C_Spell.GetSpellMaxCumulativeAuraApplications(SOULS)
end

local function start()
    local anchor = ns.anchor("resource", "Class resource", 0, -173, WIDTH + 4, HEIGHT + 4)
    anchor.place()
    anchor.fit()
    local fields, count = {}, 0
    local running = {} -- runes on their way back: {when, how long}

    local function field(i)
        if not fields[i] then
            local bar = CreateFrame("StatusBar", nil, anchor.body)
            ns.surface(bar)
            local back = bar:CreateTexture(nil, "BACKGROUND")
            back:SetAllPoints()
            back:SetColorTexture(0.043, 0.047, 0.059, 0.8)
            bar.rim = ns.hollow(bar, bar)
            table.insert(ns.boxes, function() bar.rim.fit() end)
            -- A point that counts more, like Supercharger's.
            bar.mark = ns.block(bar, "text", "OVERLAY")
            bar.mark:SetSize(4, 4)
            bar.mark:SetPoint("CENTER")
            bar.mark:Hide()
            fields[i] = bar
        end
        return fields[i]
    end

    local function layout(kind, wanted)
        if wanted == count and fields.kind == kind then
            return
        end
        count, fields.kind = wanted, kind
        local wide = (WIDTH - (wanted - 1) * GAP) / wanted
        for i = 1, wanted do
            local bar = field(i)
            bar:SetSize(wide, HEIGHT)
            bar:ClearAllPoints()
            bar:SetPoint("LEFT", anchor.body, "LEFT", 2 + (i - 1) * (wide + GAP), 0)
            bar:SetStatusBarColor(unpack(kind.color))
            bar:SetAlpha(1)
            bar.mark:Hide()
            bar:Show()
        end
        for i = wanted + 1, #fields do
            fields[i]:Hide()
        end
    end

    -- Ready ones first, then whichever is back next. One that recovers is fainter until it is full.
    local function drawRunes(kind)
        layout(kind, 6)
        wipe(running)
        local now, ready = GetTime(), 0
        for i = 1, 6 do
            local begun, seconds, isReady = GetRuneCooldown(i)
            if isReady or not begun or seconds == 0 then
                ready = ready + 1
            else
                running[#running + 1] = {begun = begun, seconds = seconds}
            end
        end
        table.sort(running, function(a, b) return a.begun + a.seconds < b.begun + b.seconds end)
        for i = 1, 6 do
            local rune = running[i - ready]
            fields[i]:SetMinMaxValues(0, 1)
            fields[i]:SetValue(rune and math.min(math.max((now - rune.begun) / rune.seconds, 0), 1) or 1)
            fields[i]:SetAlpha(rune and 0.5 or 1)
        end
    end

    local function draw()
        local kind = kindNow()
        if ns.isSample("resource") then
            anchor:SetShown(kind ~= nil)
            if not kind then
                return -- like Beast Mastery
            end
            layout(kind, kind.whole and 1 or kind.runes and 6 or kind.most or 5)
            for i = 1, count do
                fields[i]:SetMinMaxValues(0, 1)
                fields[i]:SetValue(kind.whole and 0.6 or i <= math.ceil(count * 0.6) and 1 or 0)
            end
            return
        end
        local arena = select(2, IsInInstance()) == "arena"
        local on = kind and (arena or UnitAffectingCombat("player")) and not UnitIsDeadOrGhost("player")
            and (not kind.form or GetShapeshiftFormID() == kind.form)
        if on and kind.runes then
            drawRunes(kind)
        elseif on then
            local value, most = amount(kind)
            local known = readable(most)
            on = type(value) ~= "nil" and (kind.whole or (known or count) > 0)
            if on and kind.whole then
                layout(kind, 1)
                fields[1]:SetMinMaxValues(0, most)
                fields[1]:SetValue(value)
            elseif on then
                local step = kind.raw and UnitPowerDisplayMod(kind.power) or 1
                layout(kind, known and math.max(math.floor(known / step + 0.5), 1) or count)
                local charged = kind.power == Power.ComboPoints and readable(GetUnitChargedPowerPoints("player")) or {}
                for i = 1, count do
                    fields[i]:SetMinMaxValues((i - 1) * step, i * step)
                    fields[i]:SetValue(value)
                    fields[i].mark:SetShown(tContains(charged, i))
                end
            end
        end
        anchor:SetShown(on == true)
    end

    for _, name in ipairs(THEIRS) do
        if _G[name] then
            _G[name]:SetAlpha(0)
        end
    end
    if PersonalResourceDisplayFrame then -- the same once more below your character
        PersonalResourceDisplayFrame.ClassFrameContainer:SetAlpha(0)
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_POWER_POINT_CHARGE", "UNIT_AURA"}) do
        events:RegisterUnitEvent(event, "player")
    end
    for _, event in ipairs({"RUNE_POWER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_SHAPESHIFT_FORM",
            "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_DEAD", "PLAYER_UNGHOST"}) do
        events:RegisterEvent(event)
    end
    if ns.forever then
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
        events:RegisterEvent("COMBO_TARGET_CHANGED")
    end
    events:SetScript("OnEvent", function(_, event)
        local kind = kindNow()
        if event ~= "UNIT_AURA" or kind and (kind.aura or kind.souls) then
            draw()
        end
        if event == "PLAYER_REGEN_DISABLED" then
            C_Timer.After(0, draw) -- the fight counts from the next moment on
        end
    end)
    local since = 0
    CreateFrame("Frame", nil, anchor.body):SetScript("OnUpdate", function(_, passed)
        since = since + passed
        if since > 0.05 and not ns.isSample("resource") then
            local kind = kindNow()
            if kind and (kind.runes and #running > 0 or kind.stagger and since > 0.2) then
                draw()
                since = 0
            end
        end
    end)
    ns.frameGroups.resource = {update = draw}
    draw()
end

ns.module({key = "resource", name = "Class resource", text = ns.forever and "Combo points on your target, in fights." or "Shows combo points, holy power, shards or runes near the middle in fights.",
    start = start, wanted = function() return CLASSES[ns.class] == true end})
