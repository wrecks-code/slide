-- What the best players of your spec wear and choose, next to yours: a list of swaps beside the character window, marks and
-- whole builds in the talent window. An addon can't ask the internet, so Slide Replay writes the numbers into the addon SlideBuilds.
local _, ns = ...
local readable = ns.readable
local BRACKETS = {{"2v2", "2v2"}, {"3v3", "3v3"}, {"solo", "Shuffle"}}
local SLOTS = {
    {"Head", {1}, "Head"}, {"Neck", {2}, "Neck"}, {"Shoulders", {3}, "Shoulder"}, {"Back", {15}, "Back"}, {"Chest", {5}, "Chest"},
    {"Wrist", {9}, "Wrist"}, {"Hands", {10}, "Hands"}, {"Waist", {6}, "Waist"}, {"Legs", {7}, "Legs"}, {"Feet", {8}, "Feet"},
    {"Rings", {11, 12}, "Finger"}, {"Trinkets", {13, 14}, "Trinket"}, {"Main Hand", {16}, "MainHand"}, {"Off Hand", {17}, "SecondaryHand"},
}
local SET = {Head = true, Shoulders = true, Chest = true, Hands = true, Legs = true}
-- Midnight Season 2: what puts a socket into a PvP helmet, bracer or belt. Items from dungeons and raids carry the bonus "other"
-- and don't take it. New item and price every season.
local SETTING = {item = 276187, name = "Venomous Jeweler's Setting", slots = {Head = true, Wrist = true, Waist = true}, other = 13657,
    text = "5,000 Honor and 3 Infused Heliotrope from Mirvedon in Silvermoon City."}

local function specID()
    local index = C_SpecializationInfo.GetSpecialization()
    return index and C_SpecializationInfo.GetSpecializationInfo(index)
end

local function numbers()
    local spec = SlideBuilds and SlideBuilds[specID()]
    return spec and spec[ns.db.buildsBracket]
end

-- item:id:enchant:gem:gem:gem:gem:...:number of bonus ids:bonus ids
local function read(slot)
    local link = readable(GetInventoryItemLink("player", slot))
    local fields = {}
    for field in ((link or ""):match("item:([%d:%-]*)") or ""):gmatch("([^:]*):?") do
        fields[#fields + 1] = tonumber(field) or 0
    end
    if (fields[1] or 0) == 0 then
        return nil
    end
    local item = {id = fields[1], enchant = fields[2] or 0, gems = {}, bonus = {}, free = 0, sockets = 0}
    for i = 3, 6 do
        if (fields[i] or 0) > 0 then
            table.insert(item.gems, fields[i])
        end
    end
    for i = 14, 13 + (fields[13] or 0) do
        item.bonus[fields[i] or 0] = true
    end
    local gear = ns.readGear("player", slot)
    for _, gem in ipairs(gear and gear.gems or {}) do
        item.sockets = item.sockets + 1
        item.free = item.free + (gem.icon and 0 or 1)
    end
    return item
end

-- The class set an item belongs to. nil while the game hasn't loaded the item.
local function setOf(id)
    if not C_Item.GetItemInfo(id) then
        ns.loadItem(id)
        return nil
    end
    return select(16, C_Item.GetItemInfo(id)) or 0
end

-- Items to swap: what at least half of the best wear, and twice as many as wear yours. Four pieces of the class set stay four.
local function wearInstead(best, worn, swaps)
    local set, pieces = 0, 0
    for name in pairs(SET) do
        local first = best.gear[name] and best.gear[name][1]
        local of = first and setOf(first[1])
        set = of and of > 0 and of or set
    end
    local function inSet(name, id)
        return SET[name] and set > 0 and setOf(id) == set
    end
    for _, slot in ipairs(SLOTS) do
        local item = worn[slot[2][1]]
        pieces = pieces + (item and inSet(slot[1], item.id) and 1 or 0)
    end
    for _, slot in ipairs(SLOTS) do
        local name, list, wears = slot[1], best.gear[slot[1]] or {}, {}
        for _, at in ipairs(slot[2]) do
            wears[at] = worn[at] and worn[at].id
        end
        for _, at in ipairs(slot[2]) do
            local id = wears[at]
            local had = id and inSet(name, id)
            local mine, first, other = 0, nil, slot[2][at == slot[2][1] and 2 or 1]
            for _, row in ipairs(list) do
                mine = row[1] == id and row[3] or mine
                -- Two of a kind only where the best wear two.
                local taken = other and wears[other] == row[1] and row[3] < best.players * 1.5
                if not first and not taken and not (inSet(name, row[1]) and not had and pieces >= 4) then
                    first = row
                end
            end
            local gets = first and inSet(name, first[1])
            if id and first and first[1] ~= id and first[3] * 2 >= best.players and first[3] >= mine * 2 and not (had and not gets and pieces <= 4) then
                wears[at] = first[1]
                pieces = pieces + (gets and 1 or 0) - (had and 1 or 0)
                table.insert(swaps, {slot = at, order = 2, kind = "wear", item = first[1], name = first[2], link = first[4], share = math.min(1, first[3] / best.players), mine = math.min(1, mine / best.players)})
            end
        end
    end
end

local function enchantInstead(best, name, places, item, at, swaps)
    local list = best.enchants[name] or {}
    local first, mine = list[1], 0
    if not first or first.count * 2 < best.players * places then
        return
    end
    for _, row in ipairs(list) do
        if tContains(row.ids, item.enchant) then
            mine = row.count
        end
    end
    local share = math.min(1, first.count / best.players / places)
    if item.enchant == 0 then
        table.insert(swaps, {slot = at, order = 1, kind = "enchant", item = first.item, name = first.name, share = share})
    elseif #first.ids > 0 and not tContains(first.ids, item.enchant) and share >= 0.6 and mine * 2 < first.count then
        table.insert(swaps, {slot = at, order = 3, kind = "enchant", item = first.item, name = first.name, share = share, mine = math.min(1, mine / best.players / places)})
    end
end

local function gemsInstead(best, worn, swaps)
    local total, count, have = 0, {}, {}
    for _, gem in ipairs(best.gems) do
        total = total + gem[3]
        count[gem[1]] = gem[3]
    end
    if total == 0 then
        return
    end
    for _, item in pairs(worn) do
        for _, gem in ipairs(item.gems) do
            have[gem] = true
        end
    end
    -- One most of them wear once comes first, then the one they fill the rest with.
    local function pick()
        for _, gem in ipairs(best.gems) do
            if gem[3] * 2 >= best.players and gem[3] <= best.players and not have[gem[1]] then
                have[gem[1]] = true
                return gem, gem[3] / best.players
            end
        end
        return best.gems[1], best.gems[1][3] / total
    end
    for _, slot in ipairs(SLOTS) do
        for _, at in ipairs(slot[2]) do
            local item = worn[at]
            if item then
                if SETTING.slots[slot[1]] and item.sockets == 0 and #item.gems == 0 and not item.bonus[SETTING.other] then
                    table.insert(swaps, {slot = at, order = 4, kind = "socket", item = SETTING.item, name = SETTING.name, text = SETTING.text})
                end
                for _ = 1, item.free do
                    local gem, share = pick()
                    table.insert(swaps, {slot = at, order = 1, kind = "gem", item = gem[1], name = gem[2], share = share})
                end
                for _, own in ipairs(item.gems) do
                    if (count[own] or 0) < total * 0.05 then
                        local gem, share = pick()
                        if gem[1] ~= own then
                            table.insert(swaps, {slot = at, order = 3, kind = "gem", item = gem[1], name = gem[2], share = share, mine = (count[own] or 0) / total, instead = C_Item.GetItemNameByID(own)})
                        end
                    end
                end
            end
        end
    end
end

-- What to change, the most urgent first: what is missing, then items, then other enchantments and gems, then sockets.
function ns.gearSwaps()
    local best, worn, swaps = numbers(), {}, {}
    if not best then
        return swaps
    end
    for _, slot in ipairs(SLOTS) do
        for _, at in ipairs(slot[2]) do
            worn[at] = read(at)
        end
    end
    wearInstead(best, worn, swaps)
    for _, slot in ipairs(SLOTS) do
        for _, at in ipairs(slot[2]) do
            if worn[at] then
                enchantInstead(best, slot[1], #slot[2], worn[at], at, swaps)
            end
        end
    end
    gemsInstead(best, worn, swaps)
    for i, swap in ipairs(swaps) do
        swap.at = i
    end
    table.sort(swaps, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        elseif (a.share or 0) ~= (b.share or 0) then
            return (a.share or 0) > (b.share or 0)
        end
        return a.at < b.at
    end)
    return swaps
end

local function percent(share)
    return ("%d%%"):format(share * 100 + 0.5)
end

local function bracketChoice(parent, width, picked)
    return ns.gameChoice(parent, width, BRACKETS, function() return ns.db.buildsBracket end, function(bracket)
        ns.db.buildsBracket = bracket
        picked()
    end)
end

-- Whose numbers these are and from when.
local function source(best)
    return best and ("%s, %d players, %d to %d rating"):format(date("%d %b", best.at):gsub("^0", ""), best.players, best.rating[1], best.rating[2]) or "No numbers for this spec yet."
end

local WIDTH, LINE, HEAD = 170, 52, 70
local NAMES = {}
for _, slot in ipairs(SLOTS) do
    for i, at in ipairs(slot[2]) do
        NAMES[at] = {slot[2][2] and slot[1]:sub(1, -2) .. " " .. i or slot[1], "Character" .. slot[3] .. (slot[2][2] and i - 1 or "") .. "Slot"}
    end
end
local VERBS = {enchant = "enchant", gem = "gem", socket = "add a socket"}
local list, tab, marks = nil, nil, {}

local function newLine(i)
    local line = CreateFrame("Frame", nil, list.content)
    line:SetSize(WIDTH, LINE)
    line:SetPoint("TOPLEFT", 0, -(i - 1) * LINE)
    line.art = line:CreateTexture(nil, "ARTWORK")
    line.art:SetSize(32, 32)
    line.art:SetPoint("TOPLEFT", 3, -5)
    line.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    line.rim = line:CreateTexture(nil, "ARTWORK", nil, 1)
    line.rim:SetAtlas("UI-HUD-ActionBar-IconFrame")
    line.rim:SetPoint("TOPLEFT", line.art)
    line.rim:SetSize(33, 32)
    line.over = line:CreateTexture(nil, "BACKGROUND")
    line.over:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    line.over:SetBlendMode("ADD")
    line.over:SetAlpha(0.4)
    line.over:SetAllPoints()
    line.over:Hide()
    line.number = ns.gameText(line, "NumberFontNormalYellow")
    line.number:SetPoint("TOPLEFT", line.art, 1, -1)
    line.number:SetText(i)
    line.name = ns.gameText(line, "GameFontNormalSmall")
    line.name:SetPoint("TOPLEFT", 42, -5)
    line.name:SetWidth(WIDTH - 44)
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(true)
    line.name:SetMaxLines(2)
    line.note = ns.gameText(line, "GameFontHighlightSmall")
    line.note:SetPoint("TOPLEFT", line.name, "BOTTOMLEFT", 0, -3)
    line:EnableMouse(true)
    line:SetScript("OnEnter", function()
        local swap = line.swap
        line.over:Show()
        GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
        if swap.link then -- the way most of them wear it, with its stats, enchantment and gem
            GameTooltip:SetHyperlink(swap.link)
        elseif (swap.item or 0) > 0 then
            GameTooltip:SetItemByID(swap.item)
        else
            GameTooltip:SetText(swap.name)
        end
        if swap.share then
            GameTooltip:AddLine(swap.kind == "gem" and swap.share < 0.5 and percent(swap.share) .. " of all gems the best players use"
                or percent(swap.share) .. " of the best players use this", 1, 1, 1, true)
        end
        if swap.mine then
            GameTooltip:AddLine((swap.instead or "Yours") .. ": " .. percent(swap.mine), 1, 1, 1, true)
        end
        if (swap.item or 0) > 0 and C_Item.GetItemCount(swap.item, true) > 0 then
            GameTooltip:AddLine("You have it.", 1, 1, 1)
        end
        if swap.text then
            GameTooltip:AddLine(swap.text, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function()
        line.over:Hide()
        GameTooltip:Hide()
    end)
    return line
end

-- The number of the first line about a slot, on the slot itself.
local function mark(at, number)
    local button = _G[NAMES[at][2]]
    if not button then
        return
    end
    local sign = marks[at]
    if not sign then
        if not number then
            return
        end
        sign = CreateFrame("Frame", nil, button)
        marks[at] = sign
        sign:SetSize(17, 17)
        sign:SetPoint("TOPLEFT", 1, -1)
        sign:SetFrameLevel(button:GetFrameLevel() + 6)
        sign.text = ns.gameText(sign, "NumberFontNormalYellow")
        sign.text:SetPoint("TOPLEFT", 1, -1)
    end
    sign:SetShown(number ~= nil)
    sign.text:SetText(number or "")
end

-- The tabs beside the character: the game's three make room for ours, all four in the middle.
local TAB = "Interface\\PaperDollInfoFrame\\PaperDollSidebarTabs"
local function lightTab(other, on)
    other.Hider:SetShown(not on)
    other.Highlight:SetShown(not on)
    other.TabBg:SetTexCoord(0.015625, 0.796875, on and 0.7890625 or 0.61328125, on and 0.95703125 or 0.78125)
end

local function seatTabs(usable)
    if tab:IsShown() == usable then
        return
    end
    tab:SetShown(usable)
    local last = _G["PaperDollSidebarTab" .. #PAPERDOLL_SIDEBARS]
    last:ClearAllPoints()
    if usable then
        last:SetPoint("RIGHT", tab, "LEFT", -4, 0)
    else
        last:SetPoint("BOTTOMRIGHT", -30, 0)
        if list:IsShown() then
            PaperDollFrame_SetSidebar(PaperDollSidebarTabs, 1)
        end
    end
    PaperDollSidebarTabs.DecorLeft:SetShown(not usable)
    PaperDollSidebarTabs.DecorRight:SetShown(not usable)
end

local function drawList()
    if not list then
        return
    end
    local best = numbers()
    local usable = SlideBuilds[specID()] ~= nil
    local swaps, first = usable and ns.gearSwaps() or {}, {}
    seatTabs(usable)
    tab.count:SetText(#swaps > 0 and #swaps or "")
    list.choice.follow()
    list.source:SetText(source(best))
    for i = 1, math.max(#list.lines, #swaps) do
        local line, swap = list.lines[i] or newLine(i), swaps[i]
        list.lines[i] = line
        line:SetShown(swap ~= nil)
        if swap then
            line.swap = swap
            first[swap.slot] = first[swap.slot] or i
            line.art:SetTexture((swap.item or 0) > 0 and C_Item.GetItemIconByID(swap.item) or "Interface\\Icons\\Trade_Engraving")
            line.name:SetText(swap.name)
            local parts = {NAMES[swap.slot][1], VERBS[swap.kind]}
            parts[#parts + 1] = swap.share and percent(swap.share)
            line.note:SetText(table.concat(parts, ", "))
        end
    end
    list.content:SetHeight(math.max(#swaps * LINE, 1))
    list.rest:SetText(#swaps == 0 and best and "Nothing to change." or "")
    for at in pairs(NAMES) do
        mark(at, first[at])
    end
end

local function newTab()
    tab = CreateFrame("Button", nil, PaperDollSidebarTabs)
    tab:SetSize(33, 35)
    tab:SetPoint("BOTTOMRIGHT", -23, 0)
    tab.TabBg = tab:CreateTexture(nil, "BACKGROUND")
    tab.TabBg:SetTexture(TAB)
    tab.TabBg:SetSize(50, 43)
    tab.TabBg:SetPoint("BOTTOMLEFT", -9, -2)
    tab.Icon = tab:CreateTexture(nil, "ARTWORK")
    tab.Icon:SetTexture("Interface\\Icons\\Achievement_FeatsOfStrength_Gladiator_01")
    tab.Icon:SetTexCoord(0.08, 0.92, 0.06, 0.96)
    tab.Icon:SetSize(29, 31)
    tab.Icon:SetPoint("BOTTOM", 1, 0)
    tab.Hider = tab:CreateTexture(nil, "OVERLAY")
    tab.Hider:SetTexture(TAB)
    tab.Hider:SetSize(34, 19)
    tab.Hider:SetPoint("BOTTOM")
    tab.Hider:SetTexCoord(0.015625, 0.546875, 0.11328125, 0.1875)
    tab.Highlight = tab:CreateTexture(nil, "HIGHLIGHT")
    tab.Highlight:SetTexture(TAB)
    tab.Highlight:SetSize(31, 31)
    tab.Highlight:SetPoint("TOPLEFT", 2, -3)
    tab.Highlight:SetTexCoord(0.015625, 0.5, 0.1953125, 0.31640625)
    tab.count = ns.gameText(tab, "NumberFontNormalYellow")
    tab.count:SetPoint("BOTTOMRIGHT", -2, 3)
    tab:SetScript("OnEnter", function()
        GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
        GameTooltip:SetText("Best gear", 1, 1, 1)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- The game's own way to change the tab only knows its three.
    tab:SetScript("OnClick", function()
        if list:IsShown() then
            return
        end
        for i = 1, #PAPERDOLL_SIDEBARS do
            GetPaperDollSideBarFrame(i):Hide()
            lightTab(_G["PaperDollSidebarTab" .. i], false)
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        list:Show()
        lightTab(tab, true)
        drawList()
    end)
    hooksecurefunc("PaperDollFrame_SetSidebar", function()
        list:Hide()
        lightTab(tab, false)
    end)
    tab:Hide()
    lightTab(tab, false)
end

local function newList()
    list = CreateFrame("Frame", nil, PaperDollSidebarTabs)
    list:SetPoint("TOPLEFT", CharacterFrameInsetRight, 4, -4)
    list:SetPoint("BOTTOMRIGHT", CharacterFrameInsetRight, -4, 4)
    list:Hide()
    list.choice = bracketChoice(list, 186, function() drawList() end)
    list.choice:SetPoint("TOP", 0, -4)
    list.source = ns.gameText(list, "GameFontDisableSmall")
    list.source:SetPoint("TOPLEFT", 5, -36)
    list.source:SetWidth(184)
    list.source:SetJustifyH("LEFT")
    list.source:SetWordWrap(true)
    list.rest = ns.gameText(list, "GameFontHighlightSmall")
    list.rest:SetPoint("TOPLEFT", 5, -HEAD)
    local scroll = CreateFrame("ScrollFrame", nil, list, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -HEAD)
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    scroll.ScrollBar:SetHideIfUnscrollable(true)
    list.content = CreateFrame("Frame", nil, scroll)
    list.content:SetSize(WIDTH, 1)
    scroll:SetScrollChild(list.content)
    list.lines = {}
    newTab()
end

-- The talents. Yours by node: the spell chosen there, and which of them are hero talents.
local function chosen(config)
    local mine, hero, tree = {}, {}, nil
    for _, id in ipairs(C_Traits.GetTreeNodes(C_Traits.GetConfigInfo(config).treeIDs[1])) do
        local node = C_Traits.GetNodeInfo(config, id)
        if node and node.activeEntry and (node.ranksPurchased or 0) > 0 and (not node.subTreeID or node.subTreeActive) then
            local entry = C_Traits.GetEntryInfo(config, node.activeEntry.entryID)
            local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
            if definition and definition.spellID then
                mine[id], hero[id] = definition.spellID, node.subTreeID ~= nil
                tree = node.subTreeID or tree
            end
        end
    end
    return mine, tree, hero
end

-- What differs from a build: {[node] = {share, true: to take, false: to drop}}. Only where most agree. The talents of
-- another hero tree are no mistake one by one.
function ns.talentSwaps(build, mine, hero)
    local found, count = {}, 0
    for node, row in pairs(build.nodes) do -- spell, percent, spell, percent, most chosen first
        if row[2] >= 50 and mine[node] ~= row[1] then
            found[node], count = {row[2], true}, count + 1
        end
    end
    for node, spell in pairs(mine) do
        local row, share = build.nodes[node], 0
        for i = 1, row and #row or 0, 2 do
            share = row[i] == spell and row[i + 1] or share
        end
        if share < 50 and not found[node] and (row or not hero[node]) then
            found[node], count = {share, false}, count + 1
        end
    end
    return found, count
end

local panel, over
local signs = {}

local function drawTalents()
    if not panel then
        return
    end
    local frame, best = PlayerSpellsFrame.TalentsFrame, numbers()
    local usable = not frame:IsInspecting() and SlideBuilds[specID()] ~= nil
    panel.open:SetShown(usable)
    if not usable then
        panel:Hide()
    end
    for _, sign in ipairs(signs) do
        sign:Hide()
    end
    if not panel:IsShown() then
        return
    end
    panel.choice.follow()
    panel.source:SetText(source(best))
    local config = C_ClassTalents.GetActiveConfigID()
    local mine, tree, hero = {}, nil, {}
    if config then
        mine, tree, hero = chosen(config)
    end
    local own = tree and C_Traits.GetSubTreeInfo(config, tree)
    local builds = best and best.builds or {}
    local pick
    for _, build in ipairs(builds) do
        if build.tree == (panel.tree or own and own.name) then
            pick = build
        end
    end
    pick = pick or builds[1]
    for i, line in ipairs(panel.lines) do
        local build = builds[i]
        line:SetShown(build ~= nil)
        if build then
            local _, count = ns.talentSwaps(build, mine, hero)
            line.build = build
            line.pick:SetChecked(build == pick)
            line.name:SetText(build.tree)
            line.note:SetText(("%s, %s"):format(percent(build.count / build.of), count == 0 and "same as yours" or count .. " different"))
        end
    end
    local pvp, own = pick and pick.pvp or {}, {}
    for _, id in ipairs(C_SpecializationInfo.GetAllSelectedPvpTalentIDs()) do
        own[select(6, GetPvpTalentInfoByID(id)) or 0] = true
    end
    local top = 54 + math.max(#builds, 1) * 30
    panel.pvp:SetText(#builds == 0 and "No builds here yet." or #pvp > 0 and "PvP talents" or "")
    panel.pvp:SetPoint("TOPLEFT", 12, #builds == 0 and -54 or -top)
    for i, cell in ipairs(panel.cells) do
        local talent = pvp[i]
        cell:SetShown(talent ~= nil)
        if talent then
            cell.spell = talent[1]
            cell:SetPoint("TOPLEFT", 12 + (i - 1) % 2 * 190, -top - 20 - math.floor((i - 1) / 2) * 36)
            cell.icon.art:SetTexture(C_Spell.GetSpellTexture(talent[1]))
            cell.name:SetText(talent[2])
            cell.share:SetText(talent[3] .. "%" .. (own[talent[1]] and ", you have it" or ""))
        end
    end
    panel:SetHeight(#pvp > 0 and top + 20 + math.ceil(math.min(#pvp, 4) / 2) * 36 + 6 or top)
    if not pick then
        return
    end
    local used = 0
    for node, swap in pairs((ns.talentSwaps(pick, mine, hero))) do
        local button = frame:GetTalentButtonByNodeID(node)
        if button and button:IsVisible() then
            used = used + 1
            local sign = signs[used]
            if not sign then
                sign = CreateFrame("Frame", nil, over)
                sign:SetSize(46, 18)
                sign.back = sign:CreateTexture(nil, "BACKGROUND")
                sign.back:SetColorTexture(0, 0, 0, 0.75)
                sign.back:SetAllPoints()
                sign.text = ns.gameText(sign, "NumberFontNormalSmall")
                sign.text:SetPoint("CENTER")
                signs[used] = sign
            end
            sign:ClearAllPoints()
            sign:SetPoint("CENTER", button, "BOTTOM", 0, 0)
            sign.text:SetText((swap[2] and "+ " or "- ") .. swap[1] .. "%")
            sign.text:SetFontObject(swap[2] and NumberFontNormalSmall or NumberFontNormalSmallGray)
            sign:Show()
        end
    end
end

-- The game's own window for it, filled in: what happens then is the game's doing.
local function import(build)
    panel:Hide()
    drawTalents()
    local dialog = ClassTalentLoadoutImportDialog
    dialog:ShowDialog()
    dialog.ImportControl:SetText(build.code)
    dialog.NameControl:SetText(("%s %s"):format(ns.db.buildsBracket == "solo" and "Shuffle" or ns.db.buildsBracket, build.tree):sub(1, 30))
end

local function newTalents()
    local frame = PlayerSpellsFrame.TalentsFrame
    over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints()
    over:SetFrameLevel(1500)
    panel = CreateFrame("Frame", nil, frame)
    panel:SetWidth(400)
    panel:SetFrameStrata("DIALOG") -- the border of the game's panel has a fixed level, below the talents
    panel:SetFrameLevel(2100)
    panel:EnableMouse(true)
    ns.gamePanel(panel, "Top builds")
    panel:Hide()
    panel.open = ns.gameButton(frame, "Top builds", 110, 22, function()
        panel:SetShown(not panel:IsShown())
        drawTalents()
    end)
    panel.open:SetFrameLevel(2100)
    panel.open:SetPoint("LEFT", frame.SearchBox, "RIGHT", 18, 0)
    panel:SetPoint("BOTTOMLEFT", panel.open, "TOPLEFT", 0, 16)
    panel.choice = bracketChoice(panel, 110, function() drawTalents() end)
    panel.choice:SetPoint("TOPLEFT", 10, -10)
    panel.source = ns.gameText(panel, "GameFontDisableSmall")
    panel.source:SetPoint("LEFT", panel.choice, "RIGHT", 10, 0)
    panel.lines = {}
    for i = 1, 2 do -- there are two hero trees for a spec
        local line = CreateFrame("Frame", nil, panel)
        line:SetSize(380, 26)
        line:SetPoint("TOPLEFT", 10, -46 - (i - 1) * 30)
        line.pick = CreateFrame("CheckButton", nil, line, "UIRadioButtonTemplate")
        line.pick:SetPoint("LEFT")
        line.pick:SetHitRectInsets(0, -120, -4, -4)
        line.pick:SetScript("OnClick", function()
            panel.tree = line.build.tree
            drawTalents()
        end)
        line.name = ns.gameText(line, "GameFontNormal")
        line.name:SetPoint("LEFT", 22, 0)
        line.note = ns.gameText(line, "GameFontHighlightSmall")
        line.note:SetPoint("LEFT", 132, 0)
        local use = ns.gameButton(line, "Import", 62, 22, function() import(line.build) end)
        use:SetPoint("RIGHT")
        ns.gameButton(line, "Copy", 54, 22, function() ns.copyText(line.build.code, 120) end):SetPoint("RIGHT", use, "LEFT", -2, 0)
        panel.lines[i] = line
    end
    panel.pvp = ns.gameText(panel, "GameFontNormalSmall")
    panel.cells = {}
    for i = 1, 4 do
        local cell = CreateFrame("Frame", nil, panel)
        cell:SetSize(184, 30)
        cell.icon = ns.flatIcon(cell, 28)
        ns.gameRim(cell.icon, 28)
        cell.icon:SetPoint("LEFT")
        cell.name = ns.gameText(cell, "GameFontHighlightSmall")
        cell.name:SetPoint("TOPLEFT", 36, -2)
        cell.name:SetWidth(146)
        cell.name:SetJustifyH("LEFT")
        cell.share = ns.gameText(cell, "GameFontDisableSmall")
        cell.share:SetPoint("BOTTOMLEFT", 36, 2)
        cell:SetScript("OnEnter", function()
            GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
            GameTooltip:SetSpellByID(cell.spell)
            GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        panel.cells[i] = cell
    end
    -- Out of the way of the game's bar while it changes the talents.
    hooksecurefunc(frame, "SetCommitCastBarActive", function(_, active)
        if active and panel:IsShown() then
            panel:Hide()
            drawTalents()
        end
    end)
    frame:HookScript("OnShow", drawTalents)
end

-- How many of the best have a PvP talent. Of each hero tree only the six most chosen are known. nil: no numbers.
local function pvpShare(best, spell)
    local having, all = 0, 0
    for _, build in ipairs(best and best.builds or {}) do
        all = all + build.count
        for _, talent in ipairs(build.pvp or {}) do
            having = having + (talent[1] == spell and build.count * talent[3] / 100 or 0)
        end
    end
    return all > 0 and having / all or nil
end

local function pvpTip(tooltip, id, inspecting)
    local spec = not inspecting and SlideBuilds[specID()]
    local spell = spec and select(6, GetPvpTalentInfoByID(id))
    local titled = false
    for _, bracket in ipairs(spell and BRACKETS or {}) do
        local share = pvpShare(spec[bracket[1]], spell)
        if share then
            if not titled then
                titled = true
                tooltip:AddLine(" ")
                tooltip:AddLine("Top players with it")
            end
            tooltip:AddDoubleLine(bracket[2], share > 0 and percent(share) or "hardly any", 1, 1, 1, 1, 1, 1)
        end
    end
    if titled then
        tooltip:Show()
    end
end

local function start()
    if not SlideBuilds then
        return
    end
    hooksecurefunc(GameTooltip, "SetPvpTalent", pvpTip)
    newList()
    PaperDollItemsFrame:HookScript("OnShow", drawList)
    local waiting = false
    local function later() -- many of these come at once
        if not waiting then
            waiting = true
            C_Timer.After(0.2, function()
                waiting = false
                if PaperDollItemsFrame:IsVisible() then
                    drawList()
                end
                if panel and panel:GetParent():IsVisible() then
                    drawTalents()
                end
            end)
        end
    end
    local events = CreateFrame("Frame")
    local function ready()
        if PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame and not panel then
            events:UnregisterEvent("ADDON_LOADED")
            newTalents()
        end
    end
    for _, event in ipairs({"ADDON_LOADED", "PLAYER_EQUIPMENT_CHANGED", "SOCKET_INFO_SUCCESS", "ENCHANT_SPELL_COMPLETED", "ITEM_DATA_LOAD_RESULT", "BAG_UPDATE_DELAYED",
            "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_NODE_CHANGED", "TRAIT_CONFIG_UPDATED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, id)
        if event == "ADDON_LOADED" then
            ready()
        elseif event ~= "ITEM_DATA_LOAD_RESULT" or ns.itemCame(id) then
            later()
        end
    end)
    ready()
    ns.frameGroups.builds = {update = later}
    if PaperDollItemsFrame:IsVisible() then
        drawList()
    end
end

ns.module({key = "builds", name = "Best players", text = "Gear and talents of the top rated players of your spec, next to yours.",
    wanted = function() return SlideBuilds ~= nil end, start = start, hidden = true})
