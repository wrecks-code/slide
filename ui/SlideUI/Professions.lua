-- Professions in WoW Forever: how far each one is and when the next step can be learned, and a window that disenchants or picks locks, one item with each click or press of a key.
local _, ns = ...
local readable = ns.readable
local DISENCHANT, PICK = 13262, 1804
local GATHERING = {[182] = true, [186] = true, [393] = true}
local BOOKS = {[129] = true, [185] = true, [356] = true} -- first aid, cooking, fishing
-- [where it ends now] = {from this skill on, at this level}
local STEPS = {[75] = {50, 10}, [150] = {125, 20}, [225] = {200, 35}}

-- All of yours: {name, icon, line, skill, most, step = what teaches the next one, once it can be learned}.
function ns.professions()
    local list = {}
    for _, index in pairs({GetProfessions()}) do
        local name, icon, skill, most, _, _, line = GetProfessionInfo(index)
        local one = {name = name, icon = icon, line = line, skill = skill, most = most}
        local step = STEPS[most]
        if step then
            local from, level = unpack(step)
            local how = "at your trainer"
            if BOOKS[line] then
                level = most == 225 and level or 0
                from = most == 225 and 225 or from
                how = most == 75 and how or most == 150 and "in a book" or "with a quest"
            elseif GATHERING[line] then
                level = 0
            end
            one.step = skill >= from and UnitLevel("player") >= level and how or nil
        end
        list[#list + 1] = one
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function ns.professionLines(tooltip)
    local list = ns.isOn("professions") and ns.saved.profSteps and ns.professions() or {}
    if #list == 0 then
        return
    end
    tooltip:AddLine(" ")
    tooltip:AddLine("Professions", 1, 1, 1)
    for _, one in ipairs(list) do
        tooltip:AddDoubleLine(one.name, ("%d / %d"):format(one.skill, one.most))
        if one.step then
            tooltip:AddLine("Next step " .. one.step, unpack(ns.COLORS.gold))
        end
    end
end

-- Once when a step can be learned and once when the points run out, also over logins.
local function noteSteps()
    if not ns.saved.profSteps then
        return
    end
    local all, me = SlideUIProfiles.steps or {}, UnitGUID("player")
    SlideUIProfiles.steps = all
    all[me] = all[me] or {}
    for _, one in ipairs(ns.professions()) do
        local full = one.skill >= one.most
        local note = full and one.most + 1 or one.most
        if one.step and (all[me][one.line] or 0) < note then
            all[me][one.line] = note
            ns.tell(one.name .. " " .. one.skill .. "/" .. one.most, (full and "No more points until you learn the next step " or "The next step waits ") .. one.step)
        end
    end
end

-- One item after the other.
local WIDE, PAD, LINE, LINES, HEAD, GO, LOW = 300, 14, 34, 8, 54, 42, 26
local window, rows, refused = nil, {}, {}
local through, pressed = {}, nil -- [item] = done with, {guid =, at =} of the last press
local busy = false -- while one is being cast on
local ACTS = {"type", "spell", "target-bag", "target-slot"}

local function spells()
    return ns.known(DISENCHANT) and C_Spell.GetSpellName(DISENCHANT), ns.class == "ROGUE" and ns.known(PICK) and C_Spell.GetSpellName(PICK)
end

function ns.canTakeApart()
    local disenchant, pick = spells()
    return ns.isOn("professions") and ns.saved.profApart and (disenchant or pick) and true or false
end

local function isLocked(bag, slot)
    local about = C_TooltipInfo.GetBagItem(bag, slot)
    for _, line in ipairs(about and about.lines or {}) do
        if readable(line.leftText) == LOCKED then
            return true
        end
    end
    return false
end

-- What an enchanter can use: green weapons and armour, blue ones if you want. Never what is part of an equipment set.
local WORN = {INVTYPE_BODY = true, INVTYPE_TABARD = true}
local function material()
    local list, disenchant, pick = {}, spells()
    local sets = ns.gearSets()
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            if item and not refused[item.itemID] then
                local _, _, _, place, _, class = C_Item.GetItemInfoInstant(item.itemID) -- the other one knows nothing at first
                local level = select(4, C_Item.GetItemInfo(item.itemID))
                local guid = C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
                local spell
                if disenchant and (class == Enum.ItemClass.Weapon or class == Enum.ItemClass.Armor) and not WORN[place] and not (sets[bag] and sets[bag][slot])
                        and (item.quality == Enum.ItemQuality.Uncommon or item.quality == Enum.ItemQuality.Rare and ns.saved.apartRare) then
                    spell = disenchant
                elseif pick and item.quality and item.quality > Enum.ItemQuality.Poor and class ~= Enum.ItemClass.Weapon and class ~= Enum.ItemClass.Armor and isLocked(bag, slot) then
                    spell = pick
                end
                if spell and not through[guid] then
                    list[#list + 1] = {bag = bag, slot = slot, id = item.itemID, guid = guid,
                        name = item.itemName, icon = item.iconFileID, quality = item.quality, level = level or 0, spell = spell}
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.quality ~= b.quality then
            return a.quality < b.quality
        elseif a.level ~= b.level then
            return a.level < b.level
        end
        return a.guid < b.guid
    end)
    return list
end

local function kept()
    SlideUIProfiles.kept_items = SlideUIProfiles.kept_items or {}
    return SlideUIProfiles.kept_items
end

local function clear()
    for _, name in ipairs(ACTS) do
        window.go:SetAttribute(name, nil)
    end
    window.due, window.guid = nil, nil
end

-- First what goes, then what you keep.
local function draw()
    if InCombatLockdown() then
        return
    end
    clear()
    if not window:IsShown() then
        return
    end
    local stay, list, keeps = kept(), {}, {}
    for _, one in ipairs(material()) do
        table.insert(stay[one.guid] and keeps or list, one)
    end
    local due, count = list[1], #list
    tAppendAll(list, keeps)
    for i, row in ipairs(rows) do
        local one = list[i]
        row.one = one
        row:SetShown(one ~= nil)
        if one then
            local keep = i > count
            row.icon.art:SetTexture(one.icon)
            row.icon.art:SetDesaturated(keep)
            row.name:SetText(one.name)
            row.name:SetTextColor(C_Item.GetItemQualityColor(one.quality))
            row.note:SetText(keep and "Kept" or i == 1 and "Next" or "")
            row:SetAlpha(keep and 0.5 or 1)
        end
        if GameTooltip:IsOwned(row) then
            if one then
                row:GetScript("OnEnter")(row)
            else
                GameTooltip:Hide()
            end
        end
    end
    local shown = math.min(#list, LINES)
    window.more:SetText(#list == 0 and "Nothing in your bags" or #list > LINES and #list - LINES .. " more" or "Click what you want to keep")
    window.more:SetPoint("TOP", 0, -HEAD - shown * LINE - 6)
    -- Never smaller while it is open, and it stands on its lower edge: the button stays under the mouse.
    window.most = math.max(window.most or 0, shown)
    window:SetHeight(HEAD + window.most * LINE + 42 + GO + LOW)
    window.go:SetAlpha(due and not busy and 1 or 0.35)
    local label = window.go.label
    label:SetText(busy and "Working" or due and due.spell or "Done")
    label:SetWidth(0)
    label:SetWidth(math.min(label:GetStringWidth() + 1, WIDE - 120))
    if due and not busy then -- a press during the cast would come after it, at an item that is gone
        window.due, window.guid = due.id, due.guid
        window.go:SetAttribute("type", "spell")
        window.go:SetAttribute("spell", due.spell)
        window.go:SetAttribute("target-bag", due.bag)
        window.go:SetAttribute("target-slot", due.slot)
    end
end

local function newRow(i)
    local row = CreateFrame("Button", nil, window)
    row:SetSize(WIDE - 2 * PAD, LINE - 4)
    row:SetPoint("TOP", 0, -HEAD - (i - 1) * LINE)
    row.icon = ns.flatIcon(row, LINE - 6)
    row.icon:SetPoint("LEFT")
    row.icon.cooldown:Hide()
    row.note = ns.text(row, 12, "soft")
    row.note:SetPoint("RIGHT", -2, 0)
    row.name = ns.text(row, 13)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 9, 0)
    row.name:SetPoint("RIGHT", -44, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnClick", function()
        local stay = kept()
        stay[row.one.guid] = not stay[row.one.guid] or nil
        draw()
    end)
    row:SetScript("OnEnter", function()
        GameTooltip:SetOwner(row, "ANCHOR_LEFT", -PAD, 0)
        GameTooltip:SetBagItem(row.one.bag, row.one.slot)
        GameTooltip:AddLine(kept()[row.one.guid] and "Click: no longer keep it" or "Click: keep it", unpack(ns.COLORS.soft))
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

-- By numbers beside the bags: hung on them, they could no longer be closed in a fight.
local function place()
    window:ClearAllPoints()
    local bags = SlideUIBags
    local left, low
    if bags and bags:IsVisible() then
        left, low = ns.rectOf(bags)
    end
    if left and left > WIDE + 10 then
        window:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", left - 8, low)
    else
        window:SetPoint("BOTTOM", UIParent, "CENTER", 0, -120)
    end
end

function ns.takeApart()
    if InCombatLockdown() then
        return
    end
    window:SetShown(not window:IsShown() and ns.canTakeApart())
end

local function build()
    window = ns.box(CreateFrame("Frame", "SlideUIApart", UIParent))
    window:Hide()
    window:SetSize(WIDE, 200)
    window:SetFrameStrata("HIGH")
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    ns.appear(window)
    table.insert(UISpecialFrames, "SlideUIApart")
    ns.topLight(window, 90)
    local sign = ns.picture(window, "apart", 22)
    sign:SetPoint("TOPLEFT", PAD, -15)
    local title = ns.text(window, 18)
    title:SetPoint("LEFT", sign, "RIGHT", 8, 0)
    title:SetText("One by one")
    local close = ns.kit.button(window, "", 26, 26, ns.takeApart)
    close:SetPoint("TOPRIGHT", -PAD, -13)
    ns.sign(close, "close", 18):SetPoint("CENTER")
    window.more = ns.text(window, 12, "soft")
    for i = 1, LINES do
        rows[i] = newRow(i)
    end
    local go = CreateFrame("Button", "SlideUITakeApart", window, "SecureActionButtonTemplate")
    ns.shine(go, WIDE - 60, GO)
    go:SetPoint("BOTTOM", 0, LOW)
    go:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    go:SetAttribute("useOnKeyDown", false) -- once for each press, by mouse and by key
    go:SetScript("PreClick", function()
        pressed = window.guid and {guid = window.guid, at = GetTime()} or nil
    end)
    go.label:SetPoint("CENTER", 12, 0)
    go.label:SetWordWrap(false)
    go.sign = ns.sign(go.front, "apart", 20)
    go.sign:SetPoint("RIGHT", go.label, "LEFT", -5, 0)
    window.go = go
    -- Its key opens the window first, so nothing is gone that you have not seen.
    go:HookScript("OnClick", function(_, _, down)
        if not down and not window:IsShown() then
            ns.takeApart()
        end
    end)
    window:SetScript("OnShow", function()
        window.most = nil
        place()
        draw()
    end)
    window:SetScript("OnHide", draw)
end

local function start()
    build()
    if ProfessionMicroButton then
        ProfessionMicroButton:HookScript("OnEnter", function()
            if GameTooltip:IsOwned(ProfessionMicroButton) then
                ns.professionLines(GameTooltip)
                GameTooltip:Show()
            end
        end)
    end
    local waiting = false
    local events = CreateFrame("Frame")
    for _, event in ipairs({"SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED", "UI_ERROR_MESSAGE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, _, message)
        if event == "PLAYER_REGEN_DISABLED" then
            window:Hide() -- the last moment it can be
        elseif event == "BAG_UPDATE_DELAYED" then
            if window:IsShown() then
                draw()
            end
        elseif event == "UI_ERROR_MESSAGE" then
            message = readable(message)
            if window.due and message and (message == SPELL_FAILED_CANT_BE_DISENCHANTED or message == SPELL_FAILED_CANT_BE_DISENCHANTED_SKILL) then
                refused[window.due] = true -- until the next login, your skill may have grown by then
                draw()
            end
        elseif not waiting then
            waiting = true
            C_Timer.After(2, function()
                waiting = false
                noteSteps()
            end)
        end
    end)
    local mine = {[DISENCHANT] = true, [PICK] = true}
    ns.unitEvents({UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_SUCCEEDED = true}, {"player"}, function(_, event, _, _, spell)
        if not mine[readable(spell) or 0] then
            return
        elseif event == "UNIT_SPELLCAST_START" then
            busy = true
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            if pressed and GetTime() - pressed.at < 15 then
                through[pressed.guid] = true -- the bags follow a moment later
            end
            busy, pressed = false, nil
        else
            busy = false
        end
        draw()
    end)
    ns.frameGroups.professions = {update = function()
        if window:IsShown() and not InCombatLockdown() then
            if ns.canTakeApart() then
                draw()
            else
                window:Hide()
            end
        end
    end}
end

ns.module({key = "professions", name = "Professions", text = "Shows how far your professions are, and tells you when to learn the next step.", start = start, page = function(on)
    local kit = ns.kit
    kit.toggle(on, "profSteps", "Tell me the next step", "A chat message. Point at the professions button to see all skills.")
    kit.heading(on, "Disenchant and pick locks")
    kit.toggle(on, "profApart", "Work through items one by one", "Open it from the bags, or set a key in the game's keybindings.")
    kit.toggle(on, "apartRare", "Blue items too", "Off: only green items. Click an item to keep it.")
end})
