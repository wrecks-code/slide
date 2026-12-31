-- Ways home and to dungeons beside the game menu (Esc): only what this character has, one click each.
local _, ns = ...
local readable = ns.readable
local SIZE, GAP = 32, 4
-- Hearthstone, Garrison and Dalaran, then the travel spells of the classes.
local STONES = {{"item", 6948}, {"toy", 110560}, {"toy", 140192}}
local SPELLS = {556, 50977, 126892, 193753}
-- The game's own lists: teleports and portals of mages, dungeon teleports from the newest expansion to the oldest.
local LISTS = {1, 8, 11, 12, 246, 242, 232, 231, 227, 222, 220, 223, 224, 96, 84, 230}
if ns.forever then
    SPELLS = {556, 18960, 3561, 3562, 3563, 3565, 3566, 3567, 10059, 11416, 11417, 11418, 11419, 11420}
    LISTS = {}
end
local panel, wave
local buttons, homes = {}, {}
ns.teleports = buttons

local function ways()
    local list = {}
    for _, stone in ipairs(STONES) do
        local kind, id = stone[1], stone[2]
        if kind == "toy" and PlayerHasToy(id) or kind == "item" and C_Item.GetItemCount(id) > 0 then
            list[#list + 1] = {kind = kind, id = id, icon = C_Item.GetItemIconByID(id)}
        end
    end
    for _, home in ipairs(homes) do
        list[#list + 1] = {kind = "teleporthome", home = home, atlas = "dashboard-panel-homestone-teleport-button"}
    end
    for _, spell in ipairs(SPELLS) do
        if C_SpellBook.IsSpellKnown(spell) then
            list[#list + 1] = {kind = "spell", id = spell, icon = C_Spell.GetSpellTexture(spell)}
        end
    end
    for _, id in ipairs(LISTS) do
        local _, _, count, known = GetFlyoutInfo(id)
        for i = 1, known and count or 0 do
            local spell, override, has = GetFlyoutSlotInfo(id, i)
            if has then
                spell = override or spell
                list[#list + 1] = {kind = "spell", id = spell, icon = C_Spell.GetSpellTexture(spell)}
            end
        end
    end
    return list
end

local function hint(button)
    local way = button.way
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    if way.kind == "spell" then
        GameTooltip:SetSpellByID(way.id)
    elseif way.kind == "toy" then
        GameTooltip:SetToyByItemID(way.id)
    elseif way.kind == "item" then
        GameTooltip:SetItemByID(way.id)
    else
        GameTooltip:SetText(readable(way.home.houseName) or "Your house")
        GameTooltip:Show()
    end
end

local function newButton(i)
    local button = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
    button:SetSize(SIZE, SIZE)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button.icon = ns.flatIcon(button, SIZE)
    button.icon:SetAllPoints()
    button.icon.cooldown:SetReverse(false)
    button.line = ns.gameRim(button.icon, SIZE).over
    button:SetScript("OnEnter", function()
        button.line:Show()
        hint(button)
        wave.come()
    end)
    button:SetScript("OnLeave", function()
        button.line:Hide()
        GameTooltip:Hide()
    end)
    buttons[i] = button
    return button
end

local function drawCooldown(button)
    local way, cooldown = button.way, button.icon.cooldown
    cooldown:Clear()
    if way.kind == "spell" then
        local duration = C_Spell.GetSpellCooldownDuration(way.id)
        if duration then
            cooldown:SetCooldownFromDurationObject(duration)
        end
    elseif way.id then
        local start, lasts = C_Item.GetItemCooldown(way.id)
        if readable(start) and readable(lasts) then
            cooldown:SetCooldown(start, lasts)
        end
    end
end

local function setWay(button, way)
    button.way = way
    local art = button.icon.art
    if way.atlas then
        art:SetAtlas(way.atlas)
    else
        art:SetTexture(way.icon)
        art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    button:SetAttribute("type", way.kind)
    if way.home then
        button:SetAttribute("house-neighborhood-guid", way.home.neighborhoodGUID)
        button:SetAttribute("house-guid", way.home.houseGUID)
        button:SetAttribute("house-plot-id", way.home.plotID)
    else
        button:SetAttribute(way.kind, way.kind == "item" and "item:" .. way.id or way.id)
    end
    drawCooldown(button)
end

-- Beside the menu but not hung on it: that would make the menu untouchable in fights. One icon level with each button of
-- the menu, and another column only for those with more.
local function place()
    if InCombatLockdown() or not panel:IsShown() then
        return
    end
    wave.fresh()
    local left = ns.rectOf(GameMenuFrame)
    local rows = {}
    local function add(button)
        local _, bottom, _, height = ns.rectOf(button)
        if bottom and button:IsShown() then
            rows[#rows + 1] = bottom + height / 2
        end
    end
    for button in GameMenuFrame.buttonPool:EnumerateActive() do
        add(button)
    end
    add(ns.menuButton)
    if not left or #rows == 0 then
        return
    end
    table.sort(rows, function(a, b) return a > b end)
    for i, button in ipairs(buttons) do
        local column, row = math.floor((i - 1) / #rows), (i - 1) % #rows + 1
        button:ClearAllPoints()
        button:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", left - GAP - column * (SIZE + GAP), rows[row])
    end
end

-- Clickable buttons can't be changed in combat, so the menu comes without them there.
local function open()
    if InCombatLockdown() then
        return
    end
    local list = ways()
    for i, way in ipairs(list) do
        local button = buttons[i] or newButton(i)
        setWay(button, way)
        button:Show()
    end
    for i = #list + 1, #buttons do
        buttons[i]:Hide()
    end
    panel:SetShown(#list > 0)
    place()
    C_Timer.After(0, place) -- the menu may still be arranging itself
end

-- They swell like a dock, away from the menu.
local function newWave()
    return ns.wave({along = "y", away = "left", on = panel, inside = panel, rest = place, may = function() return not InCombatLockdown() end, read = function()
        local list = {}
        for _, button in ipairs(buttons) do
            if button:IsShown() then
                local x, y, wide, high = ns.rectOf(button)
                list[#list + 1] = {frame = button, x = x + wide / 2, y = y + high / 2, wide = wide, high = high}
            end
        end
        return list
    end})
end

local function start()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:SetAllPoints()
    panel:Hide()
    wave = newWave()
    GameMenuFrame:HookScript("OnShow", open)
    GameMenuFrame:HookScript("OnSizeChanged", place)
    GameMenuFrame:HookScript("OnHide", function()
        if not InCombatLockdown() then
            panel:Hide()
        end
    end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_DISABLED") -- comes just before the lock
    if not ns.forever then
        events:RegisterEvent("PLAYER_HOUSE_LIST_UPDATED")
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
    events:SetScript("OnEvent", function(_, event, houses)
        if event == "PLAYER_HOUSE_LIST_UPDATED" then
            homes = houses or {}
        elseif event == "PLAYER_REGEN_DISABLED" then
            wave.stop()
            panel:Hide()
        elseif panel:IsShown() and not InCombatLockdown() then
            HideUIPanel(GameMenuFrame) -- on the way
        end
    end)
    if not ns.forever then
        C_Housing.GetPlayerOwnedHouses()
    end
end

ns.module({key = "teleports", name = "Teleports", text = "Shows your hearthstone and teleports next to the game menu (Esc).", default = false, start = start})
