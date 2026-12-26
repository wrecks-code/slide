-- Pages in the game's spellbook of WoW Forever with all there is still to learn. They lie on top of the game's own pages, on
-- the same paper, and nothing of the game is changed or hidden: it would not like that in a fight.
local _, ns = ...
local TOP, LEFT, RIGHT = 95, 85, 50 -- where the game's own pages begin
local COLUMN, LINE, LINES, ICON = 224, 63, 8, 40
local INDENT = 10 -- the flourish of an icon hangs out to the left
local HEAD = 66 -- the row with the tabs stays free
local TAB, TAB_ICON = 44, "Interface\\Icons\\INV_Misc_Book_11"
local page, tab, cover
local spread = 1

local function ink(text)
    text:SetTextColor(SPELLBOOK_FONT_COLOR:GetRGB())
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

-- Drawn like a spell of the game's own pages, with its sizes.
local function newCell()
    local cell = CreateFrame("Frame", nil, page.paper)
    cell:SetSize(COLUMN - 8, 60)
    cell:EnableMouse(true)
    local function art(atlas, layer, level, real)
        local one = cell:CreateTexture(nil, layer, nil, level)
        if atlas then
            one:SetAtlas(atlas, real)
        end
        return one
    end
    cell.plate = art("spellbook-item-backplate", "BACKGROUND", 0, true)
    cell.plate:SetPoint("CENTER", 5, -5)
    local spot = CreateFrame("Frame", nil, cell)
    spot:SetSize(ICON, ICON)
    spot:SetPoint("LEFT")
    cell.icon = art(nil, "ARTWORK", -1)
    cell.icon:SetSize(ICON - 4, ICON - 4)
    cell.icon:SetPoint("CENTER", spot)
    cell.mask = cell:CreateMaskTexture()
    cell.mask:SetAllPoints(cell.icon)
    cell.icon:AddMaskTexture(cell.mask)
    cell.shadow = art("spellbook-item-iconframe-shadow", "ARTWORK", 1)
    cell.shadow:SetPoint("TOPLEFT", spot, -12, 3)
    cell.shadow:SetPoint("BOTTOMRIGHT", spot, 2, -8)
    cell.border = art(nil, "OVERLAY", 1)
    cell.light = art(nil, "OVERLAY", 2)
    cell.light:SetAllPoints(spot)
    cell.light:SetBlendMode("ADD")
    cell.light:SetAlpha(0.35)
    cell.spot = spot
    cell.name = ink(cell:CreateFontString(nil, "ARTWORK", "SystemFont_Large"))
    cell.name:SetPoint("BOTTOMLEFT", spot, "RIGHT", 10, 0)
    cell.name:SetWidth(COLUMN - ICON - 20)
    cell.note = ink(cell:CreateFontString(nil, "ARTWORK", "SystemFont_Med1"))
    cell.note:SetPoint("TOPLEFT", spot, "RIGHT", 10, -2)
    cell.note:SetWidth(COLUMN - ICON - 20)
    local function hover(on)
        cell.light:SetShown(on)
        cell.plate:SetAlpha(on and 1 or 0.25)
    end
    hover(false)
    cell:SetScript("OnEnter", function()
        hover(true)
        GameTooltip:SetOwner(spot, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(cell.one.spell)
        GameTooltip:Show()
    end)
    cell:SetScript("OnLeave", function()
        hover(false)
        GameTooltip:Hide()
    end)
    cell:SetScript("OnHide", function() hover(false) end)
    return cell
end

-- What is always active has a round icon there.
local function dress(cell)
    local round = C_Spell.IsSpellPassive(cell.one.spell)
    cell.mask:SetAtlas(round and "talents-node-circle-mask" or "spellbook-item-spellicon-mask")
    cell.light:SetAtlas(round and "spellbook-item-iconframe-passive-hover" or "spellbook-item-iconframe-hover")
    cell.border:SetAtlas(round and "talents-node-circle-gray" or "spellbook-item-iconframe")
    cell.shadow:SetShown(not round)
    cell.border:ClearAllPoints()
    cell.border:SetPoint("TOPLEFT", cell.spot, round and 0 or -11, round and 0 or 1)
    cell.border:SetPoint("BOTTOMRIGHT", cell.spot, round and 0 or 1, round and 0 or -7)
end

local function newHead()
    local head = CreateFrame("Frame", nil, page.paper)
    head:SetSize(COLUMN * 2, 50)
    head.name = ink(head:CreateFontString(nil, "ARTWORK", "SystemFont_Huge2"))
    head.name:SetPoint("LEFT", 0, 2)
    head.note = ink(head:CreateFontString(nil, "ARTWORK", "SystemFont_Med1"))
    head.note:SetPoint("LEFT", head.name, "RIGHT", 12, -1)
    head.line = head:CreateTexture(nil, "ARTWORK")
    head.line:SetAtlas("spellbook-divider")
    head.line:SetHeight(11)
    head.line:SetPoint("BOTTOMLEFT", -20, 0)
    head.line:SetPoint("BOTTOMRIGHT")
    return head
end

local function cities(one)
    local names = {}
    for id in one.cities:gmatch("%d+") do
        names[#names + 1] = C_Map.GetAreaInfo(tonumber(id))
    end
    return table.concat(names, ", ")
end

local function noteOf(one, titled)
    local words, rank = {}, C_Spell.GetSpellSubtext(one.spell)
    if one.pet then
        words[1] = one.pet == "Succubus" and "Succubus, Incubus" or one.pet
    end
    if not titled and one.level > 1 then
        words[#words + 1] = "Level " .. one.level
    end
    if rank and rank ~= "" then
        words[#words + 1] = rank
    end
    words[#words + 1] = ns.learnPrice(one)
    if one.cities then
        words[#words + 1] = cities(one)
    end
    return table.concat(words, ", ")
end

-- A head takes a whole line and never stands alone at the foot of a page.
local function layOut()
    local placed, line, column = {}, 0, 0
    local function put(what, whole)
        placed[#placed + 1] = {what = what, whole = whole, side = math.floor(line / LINES), line = line % LINES, column = column}
    end
    for _, group in ipairs(ns.allToLearn(UnitLevel("player"))) do
        if column > 0 then
            line, column = line + 1, 0
        end
        if line % LINES == LINES - 1 then
            line = line + 1
        end
        put(group, true)
        line = line + 1
        local titled = group.title:find("^Level") ~= nil or group.title:find("^Ready") ~= nil
        for _, one in ipairs(group.list) do
            one.titled = titled
            put(one)
            line, column = line + column, 1 - column
        end
    end
    return placed, math.floor((line + column - 1) / LINES) + 1
end

local function draw()
    if not page:IsShown() then
        return
    end
    local small = page.book:GetWidth() < 800
    for _, part in ipairs(page.wide) do
        part:SetShown(not small)
    end
    page.narrow:SetShown(small)
    local placed, sides = layOut()
    local each = small and 1 or 2
    local all = math.max(math.ceil(sides / each), 1)
    spread = math.min(math.max(spread, 1), all)
    local cells, heads = 0, 0
    for _, spot in ipairs(placed) do
        local side = spot.side - (spread - 1) * each
        if side >= 0 and side < each then
            local frame
            if spot.whole then
                heads = heads + 1
                page.heads[heads] = page.heads[heads] or newHead()
                frame = page.heads[heads]
                frame.name:SetText(spot.what.title)
                frame.note:SetText(spot.what.note or "")
            else
                cells = cells + 1
                page.cells[cells] = page.cells[cells] or newCell()
                frame = page.cells[cells]
                frame.one = spot.what
                dress(frame)
                frame.icon:SetTexture(C_Spell.GetSpellTexture(spot.what.spell))
                frame.name:SetText(C_Spell.GetSpellName(spot.what.spell) or "...")
                frame.note:SetText(noteOf(spot.what, spot.what.titled))
            end
            local x = spot.column * COLUMN + (spot.whole and 0 or INDENT)
            frame:ClearAllPoints()
            if side == 0 then
                frame:SetPoint("TOPLEFT", page.paper, "TOPLEFT", LEFT + x, -TOP - spot.line * LINE)
            else
                frame:SetPoint("TOPLEFT", page.paper, "TOPRIGHT", -RIGHT - COLUMN * 2 + x, -TOP - spot.line * LINE)
            end
            frame:Show()
        end
    end
    for i = cells + 1, #page.cells do
        page.cells[i]:Hide()
    end
    for i = heads + 1, #page.heads do
        page.heads[i]:Hide()
    end
    page.empty:SetShown(#placed == 0)
    page.count:SetText(("Page %d / %d"):format(spread, all))
    page.back:SetEnabled(spread > 1)
    page.on:SetEnabled(spread < all)
    page.cheaper:SetWidth(small and 230 or 440)
    local names = ns.cheaperAt()
    local foot = {ns.petHint()}
    if #names > 0 then
        foot[#foot + 1] = "10% less in " .. table.concat(names, ", ")
    end
    page.cheaper:SetText(table.concat(foot, "\n"))
end

local function turn(by)
    spread = spread + by
    draw()
end

local function arrow(way, by)
    local one = CreateFrame("Button", nil, page.paper)
    one:SetSize(32, 32)
    local file = "Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-"
    one:SetNormalTexture(file .. "Up")
    one:SetPushedTexture(file .. "Down")
    one:SetDisabledTexture(file .. "Disabled")
    one:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    one:SetScript("OnClick", function() turn(by) end)
    return one
end

local function show(on)
    page:SetShown(on)
    tab.Light(on)
    local open
    for _, one in ipairs(page.book.CategoryTabSystem.tabs) do
        open = on and one:IsShown() and one.isSelected and one or open
    end
    cover:SetShown(open ~= nil)
    if open then
        cover:SetAllPoints(open)
        cover.icon:SetTexture(open.Icon:GetTexture())
    end
    if on then
        spread = 1
        draw()
    end
end

-- Drawn like the game's tabs with an icon.
local function newTab(book, click)
    local one = CreateFrame("Button", nil, book)
    one:SetSize(TAB, 32)
    one:SetFrameLevel(book:GetFrameLevel() + 310)
    one.icon = one:CreateTexture(nil, "ARTWORK")
    one.icon:SetSize(36, 35)
    one.icon:SetPoint("BOTTOM")
    local mask = one:CreateMaskTexture()
    mask:SetAtlas("SquareMask")
    mask:SetPoint("TOPLEFT", one.icon, 0, -2)
    mask:SetPoint("BOTTOMRIGHT", one.icon, -2, 0)
    one.icon:AddMaskTexture(mask)
    local function rim(atlas, y)
        local art = one:CreateTexture(nil, "ARTWORK", nil, 1)
        art:SetAtlas(atlas, true)
        art:SetPoint("BOTTOM", 0, y)
        return art
    end
    local plain, lit, glow = rim("spellbook-Tab-Frame-C60", 1), rim("spellbook-Tab-Frame-Glow-C60", 1), rim("spellbook-Tab-Frame-glow-gradient-C60", 0)
    function one.Light(on)
        plain:SetShown(not on)
        lit:SetShown(on)
        glow:SetShown(on)
    end
    one.Light(false)
    one:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        click()
    end)
    return one
end

-- Behind the last tab of the game. The search gives way, there is little room when only one page is open.
local function placeTab(book)
    local last
    for _, one in ipairs(book.CategoryTabSystem.tabs) do
        last = one:IsShown() and one or last
    end
    if not last then
        return
    end
    tab:ClearAllPoints()
    tab:SetPoint("BOTTOMLEFT", last, "BOTTOMRIGHT", 1, 0)
    local from, to = tab:GetRight(), book.SearchBox:GetRight()
    if from and to and to - from - 10 < book.SearchBox:GetWidth() then
        book.SearchBox:SetWidth(math.max(to - from - 10, 60))
    end
end

local function build(book)
    page = CreateFrame("Frame", nil, book)
    page:Hide()
    page.book, page.cells, page.heads = book, {}, {}
    page:SetPoint("TOPLEFT", 0, -HEAD)
    page:SetPoint("BOTTOMRIGHT")
    page:SetFrameLevel(book:GetFrameLevel() + 300) -- above the spells, below the window's border
    page:SetClipsChildren(true)
    page:EnableMouse(true)
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, way) turn(-way) end)
    -- As large as the whole book, so the paper goes on exactly where the game's stops.
    page.paper = CreateFrame("Frame", nil, page)
    page.paper:SetPoint("TOPLEFT", book)
    page.paper:SetPoint("BOTTOMRIGHT", book)
    local function sheet(atlas, from, to)
        local art = page.paper:CreateTexture(nil, "BACKGROUND")
        art:SetAtlas(atlas)
        art:SetPoint("TOPLEFT", page.paper, from)
        art:SetPoint("BOTTOMRIGHT", page.paper, to)
        return art
    end
    page.wide = {sheet("spellbook-Page-Left-C60", "TOPLEFT", "BOTTOM"), sheet("spellbook-Page-Right-C60", "TOP", "BOTTOMRIGHT")}
    page.narrow = sheet("spellbook-Page-Right-C60", "TOPLEFT", "BOTTOMRIGHT")
    page.on = arrow("Next", 1)
    page.on:SetPoint("BOTTOMRIGHT", -75, 40)
    page.back = arrow("Prev", -1)
    page.back:SetPoint("RIGHT", page.on, "LEFT", -8, 0)
    page.count = ink(page.paper:CreateFontString(nil, "ARTWORK", "SystemFont_Med3"))
    page.count:SetPoint("RIGHT", page.back, "LEFT", -8, 0)
    page.cheaper = ink(page.paper:CreateFontString(nil, "ARTWORK", "SystemFont_Med1"))
    page.cheaper:SetPoint("BOTTOMLEFT", LEFT, 50)
    page.empty = ink(page.paper:CreateFontString(nil, "ARTWORK", "SystemFont_Huge2"))
    page.empty:SetPoint("TOPLEFT", LEFT, -TOP - 12)
    page.empty:SetText("You know everything.")

    tab = newTab(book, function() show(true) end)
    tab.icon:SetTexture(TAB_ICON)
    tab:SetScript("OnEnter", function()
        GameTooltip:SetOwner(tab, "ANCHOR_RIGHT", -12, -6)
        GameTooltip:SetText("To learn")
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- The game's own tab still counts as open below our page and takes no click, so this one lies over it.
    cover = newTab(book, function() show(false) end)
    cover:Hide()
    placeTab(book)
    book.CategoryTabSystem:HookScript("OnSizeChanged", function() placeTab(book) end)
    hooksecurefunc(book, "ResizeSearchBox", function() placeTab(book) end)
    -- The game's tabs call this one whichever way they are changed. Their own SetTab they remember from before our hook.
    hooksecurefunc(book.CategoryTabSystem, "SetTabVisuallySelected", function()
        placeTab(book)
        show(false)
    end)
    book.SearchBox:HookScript("OnTextChanged", function(_, typed)
        if typed then
            show(false)
        end
    end)
    book:HookScript("OnHide", function() show(false) end)
    book:HookScript("OnSizeChanged", draw)
end

function ns.trainerPages()
    local events, waiting = CreateFrame("Frame"), false
    local function ready()
        if not page and PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame then
            build(PlayerSpellsFrame.SpellBookFrame)
            events:UnregisterEvent("ADDON_LOADED")
        end
    end
    for _, event in ipairs({"ADDON_LOADED", "SPELLS_CHANGED", "SPELL_DATA_LOAD_RESULT", "PLAYER_LEVEL_UP"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" then
            ready()
        elseif page and page:IsShown() and not waiting then
            waiting = true
            C_Timer.After(0.2, function() -- many of these come at once
                waiting = false
                draw()
            end)
        end
    end)
    ready()
end
