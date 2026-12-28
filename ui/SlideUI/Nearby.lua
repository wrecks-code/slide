-- A word for a moment when a player who can attack you comes near, outside of battlegrounds and arenas. Quiet wherever there are
-- many or nobody would fight: in cities and inns, on a flight, and where one after the other comes along.
local _, ns = ...
local readable = ns.readable
local STAY, FADE = 4, 0.6
local FORGET, PAUSE = 600, 30 -- seconds until the same one counts again, and between two alerts
local CROWD, WITHIN, HUSH = 5, 60, 300 -- more than so many new ones in this time are a battle: silence for a while
local WEAK = 8 -- so many levels below you
local anchor, note
local seen, arrivals = {}, {}
local shownAt, count, hushed = -PAUSE, 0, 0

local function isQuiet()
    return IsInInstance() or IsResting() or UnitOnTaxi("player") or UnitIsDeadOrGhost("player") or C_PvP.GetZonePVPInfo() == "sanctuary"
end

local function show(class, level, name, many)
    local color = C_ClassColor.GetClassColor(class)
    note.icon:SetAtlas("classicon-" .. class:lower())
    note.word:SetText(many and many .. " enemies" or ("%s %s"):format(LOCALIZED_CLASS_NAMES_MALE[class] or class, level > 0 and level or "??"))
    note.word:SetTextColor(color:GetRGB())
    note.name:SetText(many and "The last one: " .. name or name)
    note:SetPoint("TOPLEFT", 0, ns.isCounting and ns.isCounting() and -68 or 0) -- below the countdown of a pull
    note:SetAlpha(1)
    note:Show()
end

local function look(unit)
    if ns.isSample("nearby") or isQuiet() or readable(UnitIsPlayer(unit)) ~= true or readable(UnitCanAttack(unit, "player")) ~= true then
        return
    end
    local who, level, class, side = readable(UnitGUID(unit)), readable(UnitLevel(unit)), readable((select(2, UnitClass(unit)))), readable((UnitFactionGroup(unit)))
    local name = ns.fullName(unit)
    if not who or not level or not class or not readable(name) or side == UnitFactionGroup("player") then -- a duel
        return
    end
    local now = GetTime()
    local known = seen[who] and now - seen[who] < FORGET
    seen[who] = now
    if known or not ns.db.nearbyWeak and level > 0 and level <= UnitLevel("player") - WEAK then
        return
    end
    arrivals[#arrivals + 1] = now
    while arrivals[1] < now - WITHIN do
        table.remove(arrivals, 1)
    end
    if #arrivals > CROWD then
        hushed = now + HUSH
    end
    if now < hushed then
        return
    elseif note:IsShown() then
        count = count + 1
        shownAt = now
        show(class, level, name, count)
    elseif now - shownAt >= PAUSE then
        count, shownAt = 1, now
        show(class, level, name)
        if ns.db.nearbySound ~= "none" then
            ns.play(ns.db.nearbySound)
        end
    end
end

local UNITS = {PLAYER_TARGET_CHANGED = "target", UPDATE_MOUSEOVER_UNIT = "mouseover"}
ns.module({key = "nearby", name = "Nearby enemies", text = "Warns you when an enemy player who can attack you is near.", start = function()
    anchor = ns.anchor("nearby", "Nearby enemies", 0, 335, 220, 38, true)
    anchor.label:SetText("Nearby enemies, only in the open world")
    anchor.tag:SetWidth(anchor.label:GetStringWidth() + 14)
    anchor.place()
    anchor.fit()
    note = CreateFrame("Frame", nil, anchor.body)
    note:SetSize(220, 38)
    note:SetPoint("TOPLEFT")
    note:Hide()
    note.icon = note:CreateTexture(nil, "ARTWORK")
    note.icon:SetSize(34, 34)
    note.icon:SetPoint("LEFT", 40, 0)
    note.word = ns.text(note, 17, "text", "OUTLINE")
    note.word:SetPoint("TOPLEFT", note.icon, "TOPRIGHT", 9, 0)
    note.name = ns.text(note, 13, "soft", "OUTLINE")
    note.name:SetPoint("BOTTOMLEFT", note.icon, "BOTTOMRIGHT", 9, 0)
    local sampled = false
    note:SetScript("OnUpdate", function()
        local left = sampled and 1 or shownAt + STAY - GetTime()
        note:SetAlpha(Clamp(left / FADE, 0, 1))
        if left <= 0 then
            note:Hide()
        end
    end)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, unit)
        look(UNITS[event] or unit)
    end)
    local function update()
        local sample = ns.isSample("nearby")
        if sample then
            show("ROGUE", UnitLevel("player"), "Sneaky")
            note:SetPoint("TOPLEFT") -- a countdown may still stand there from the place looked at before
        elseif sampled then
            note:Hide()
        end
        sampled = sample
    end
    ns.frameGroups.nearby = {update = update}
    update()
end, page = function(on)
    local kit = ns.kit
    kit.choice(on, "nearbySound", "Sound", "At most once in 30 seconds.", kit.sounds, ns.play)
    kit.toggle(on, "nearbyWeak", "Also warn about low levels", "Off: ignores players 8 or more levels below you.")
end})
