-- The action bars as blocks beside each other with a small gap, for a mouse with twelve buttons for instance: the keyboard,
-- the mouse, the mouse with Shift, the mouse with Ctrl. Bars of one block stand on top of each other. Only what can be seen
-- counts for the middle; a bar faded to nothing goes to the right end. Size and rows of a bar stay with the game's edit mode.
-- Or as rows (blocksWay): bars of one block stand beside each other as one long bar, the blocks on top of each other. There a
-- bar faded to nothing goes to the top.
local _, ns = ...
local NAMES = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local FIRST = {MainActionBar = "ActionButton1"}
local BLOCKS = 4

local function gapIn(name)
    local first = FIRST[name] or name .. "Button1"
    local one, two = _G[first], _G[first:sub(1, -2) .. "2"]
    local x, y, width, height = ns.rectOf(one)
    local x2, y2 = ns.rectOf(two)
    if not x or not x2 then
        return 0
    end
    return math.max(math.abs(x2 - x) - width, math.abs(y2 - y) - height, 0)
end

-- [n] = {bars from top to bottom, width, height, hidden}, and where the lowest of them ends now. A bar with nothing on it counts
-- too if its block is seen: it is placed with the others, so without it they would climb a little with every look.
local function read()
    local blocks, bottom, seen, rows = {}, nil, false, ns.saved.blocksWay == "rows"
    for number = 1, BLOCKS do
        local block, lowest = {width = 0, height = 0, hidden = true}, nil
        for _, name in ipairs(NAMES) do
            local bar = _G[name]
            if ns.saved["block" .. name] == number and bar and bar:IsShown() then
                local _, low, width, height = ns.rectOf(bar)
                if low and width > 1 then
                    local gap = #block > 0 and gapIn(name) or 0
                    if rows then
                        block[#block + 1] = {bar = bar, width = width, height = height, along = block.width + gap}
                        block.width, block.height = block.width + gap + width, math.max(block.height, height)
                    else
                        block[#block + 1] = {bar = bar, width = width, height = height, below = block.height + gap}
                        block.width, block.height = math.max(block.width, width), block.height + gap + height
                    end
                    if ns.saved["fade" .. name] ~= 0 then
                        block.hidden = false
                    end
                    lowest = math.min(lowest or low, low)
                end
            end
        end
        if #block > 0 then
            blocks[#blocks + 1] = block
            seen = seen or not block.hidden
            bottom = block.hidden and not rows and bottom or math.min(bottom or lowest, lowest)
        end
    end
    return blocks, seen and bottom
end

-- The game stacks the rows of a bar upwards, so 1 to 4 are below 5 to 8.
local turned = {}
local function turnRows()
    for _, name in ipairs(NAMES) do
        local bar = _G[name]
        local boxes = bar and bar.shownButtonContainers
        if boxes and #boxes > 1 then
            local _, first = ns.rectOf(boxes[1])
            local _, last = ns.rectOf(boxes[#boxes])
            local upwards = first and last and last - first > 1
            local downwards = first and last and first - last > 1
            if ns.saved.blocksDown and upwards or not ns.saved.blocksDown and downwards and turned[bar] then
                local left, bottom = ns.rectOf(bar)
                local scale = boxes[1]:GetEffectiveScale() / UIParent:GetEffectiveScale()
                for _, box in ipairs(boxes) do
                    local x, y = ns.rectOf(box)
                    box:ClearAllPoints()
                    box:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", (x - left) / scale, (first + last - y - bottom) / scale)
                end
                turned[bar] = upwards or nil
            end
        end
    end
end

-- The order for a mouse with twelve buttons has bars with several rows as well when this module is off.
local mouse
function ns.turnBars()
    if mouse and not ns.isOn("blocks") and not InCombatLockdown() and not (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        turnRows()
    end
end
local layout = CreateFrame("Frame")
layout:RegisterEvent("PLAYER_ENTERING_WORLD")
layout:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
layout:SetScript("OnEvent", function()
    mouse = ns.saved ~= nil and ns.barShape() == "mouse" -- the layouts come before our settings
end)

local function move(bar, left, low, unit)
    local nowLeft, nowLow = ns.rectOf(bar)
    if math.abs(nowLeft - left) > unit / 2 or math.abs(nowLow - low) > unit / 2 then
        local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
        -- The game's own way to move a bar would tell its edit mode about it.
        bar:ClearAllPointsBase()
        bar:SetPointBase("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left / scale, low / scale)
    end
end

-- The first row is the upper one, as in the picture.
local function placeRows(blocks, bottom, unit)
    local low = bottom
    for _, hidden in ipairs({false, true}) do
        for i = #blocks, 1, -1 do
            local block = blocks[i]
            if block.hidden == hidden then
                local left = math.floor((UIParent:GetWidth() - block.width) / 2 / unit + 0.5) * unit
                for _, one in ipairs(block) do
                    move(one.bar, left + one.along, low, unit)
                end
                low = low + block.height + ns.saved.rowsGap * unit
            end
        end
    end
end

function ns.placeBlocks()
    if InCombatLockdown() or EditModeManagerFrame and EditModeManagerFrame:IsShown() then
        return
    end
    turnRows()
    local blocks, bottom = read()
    if not bottom then
        return
    end
    local unit = ns.px(UIParent, 1)
    if ns.saved.blocksWay == "rows" then
        placeRows(blocks, bottom, unit)
        return
    end
    local gap, seen, wide = ns.saved.blocksGap * unit, 0, 0
    for _, block in ipairs(blocks) do
        if not block.hidden then
            wide, seen = wide + block.width, seen + 1
        end
    end
    local x = (UIParent:GetWidth() - wide - (seen - 1) * gap) / 2
    for _, hidden in ipairs({false, true}) do
        for _, block in ipairs(blocks) do
            if block.hidden == hidden then
                for _, one in ipairs(block) do
                    local left = math.floor(x / unit + 0.5) * unit
                    local low = bottom + block.height - one.below - one.height
                    move(one.bar, left, low, unit)
                end
                x = x + block.width + gap
            end
        end
    end
end

-- The game puts its bars back whenever one comes or goes, without an event for it.
local function start()
    ns.every(0.5, ns.placeBlocks)
end

-- What stands where, as a picture: a box for each column or row with its bars. A click picks a bar, a pull puts it elsewhere.
-- Plain rows stand where the layout has them, without this module, and are shown as what they are. The first change by hand makes
-- them an order of your own, which the module then keeps.
local HIGH, SPACE, ELSE = 172, 8, 44
local picked = "MainActionBar"
local ROWS = {two = 2, modern = 2, sides = 2, three = 3, classic = 3}
local UPWARDS = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight"}
local plain -- [bar] = its row, while the module has nothing to do
local function readOrder()
    local shape = not ns.isOn("blocks") and ns.barShape()
    plain = shape and shape ~= "mouse" and {} or nil
    for i = 1, plain and ROWS[shape] or 0 do
        plain[UPWARDS[i]] = ROWS[shape] + 1 - i
    end
end
local function takeOver()
    if plain then
        for _, name in ipairs(NAMES) do
            ns.saved["block" .. name] = plain[name] or 0
        end
        ns.saved.blocksWay, plain = "rows", nil
        ns.setOn("blocks", true)
    end
end
local function wayNow()
    return plain and "rows" or ns.saved.blocksWay
end
local function named(name)
    for _, bar in ipairs(ns.FADING) do
        if bar[1] == name then
            return bar[2]
        end
    end
end
local function placeOf(name)
    return plain and (plain[name] or 0) or not plain and ns.saved["block" .. name] or 0
end
local function putInto(name, number)
    if number ~= placeOf(name) then
        takeOver()
        ns.saved["block" .. name] = number
    end
    ns.kit.changed()
end
local function picture(on)
    local wide, boxes, chips, held = on.content:GetWidth(), {}, {}, nil
    local function newBox(number)
        local box = ns.box(CreateFrame("Frame", nil, on.content), "raised")
        box.title = ns.text(box, 12, "soft")
        box.empty = ns.text(box, 12, "soft")
        box.empty:SetPoint("CENTER", 0, number > 0 and -8 or 0)
        box.empty:SetText(number > 0 and "Pull a bar here" or "")
        boxes[number] = box
        return box
    end
    for number = 1, BLOCKS do
        newBox(number)
    end
    local rest = newBox(0)
    rest:SetSize(wide, ELSE)
    rest:SetPoint("TOPLEFT", 0, -on.y - HIGH - SPACE)
    rest.title:SetPoint("LEFT", 10, 0)
    rest.title:SetText("On its own")
    local start = on.y
    on.y = on.y + HIGH + SPACE + ELSE + 6
    on.content:SetHeight(on.y)

    local function boxUnderMouse()
        for number = 0, BLOCKS do
            if ns.readable(boxes[number]:IsMouseOver()) == true then
                return number
            end
        end
    end
    local function newChip(name)
        local chip = ns.button(on.content, "", 60, 24, function()
            picked = name
            ns.kit.refresh()
        end)
        chip:SetFrameLevel(on.content:GetFrameLevel() + 6)
        chip:SetMovable(true)
        chip:RegisterForDrag("LeftButton")
        chip:SetScript("OnDragStart", function()
            if ns.saved["block" .. name] then
                picked, held = name, name
                chip:StartMoving()
            end
        end)
        chip:SetScript("OnDragStop", function()
            if held then
                held = nil
                chip:StopMovingOrSizing()
                putInto(name, boxUnderMouse() or placeOf(name))
            end
        end)
        chips[name] = chip
        return chip
    end
    ns.kit.control(function()
        readOrder()
        local rows, inside = wayNow() == "rows", {[0] = {}, {}, {}, {}, {}}
        for _, bar in ipairs(ns.FADING) do
            local list = inside[placeOf(bar[1])]
            list[#list + 1] = bar[1]
        end
        for number = 0, BLOCKS do
            local box, list = boxes[number], inside[number]
            box.empty:SetShown(#list == 0)
            local across = rows or number == 0
            if number > 0 then
                box:ClearAllPoints()
                box.title:ClearAllPoints()
                box.title:SetText((rows and "Row " or "Column ") .. number)
                if rows then
                    local each = (HIGH + SPACE) / BLOCKS
                    box:SetSize(wide, each - SPACE)
                    box:SetPoint("TOPLEFT", 0, -start - (number - 1) * each)
                    box.title:SetPoint("LEFT", 10, 0)
                    box.empty:SetPoint("CENTER")
                else
                    local each = (wide + SPACE) / BLOCKS
                    box:SetSize(each - SPACE, HIGH)
                    box:SetPoint("TOPLEFT", (number - 1) * each, -start)
                    box.title:SetPoint("TOP", 0, -8)
                    box.empty:SetPoint("CENTER", 0, -8)
                end
            end
            for i, name in ipairs(list) do
                local chip = chips[name] or newChip(name)
                chip:ClearAllPoints()
                if across then
                    local each = math.min((wide - 80) / math.max(#list, 1), 130)
                    chip:SetSize(each - 5, 24)
                    chip:SetPoint("LEFT", box, "LEFT", 76 + (i - 1) * each, 0)
                else
                    local each = math.min(29, (HIGH - 34) / #list)
                    chip:SetSize(box:GetWidth() - 16, each - 4)
                    chip:SetPoint("TOP", box, "TOP", 0, -28 - (i - 1) * each)
                end
                local there, away = ns.barThere(name), ns.saved["fade" .. name] == 0
                local short = named(name):gsub(" bar$", "")
                chip.label:SetText(short .. (chip:GetWidth() > 100 and (not there and " (off)" or away and " (on mouse)") or ""))
                ns.lit(chip, picked == name)
                chip.label:SetAlpha((there and not away or picked == name) and 1 or 0.5)
            end
        end
    end)
end

-- The settings of the bar picked in the picture.
local function oneBar(on)
    local kit = ns.kit
    for _, bar in ipairs(ns.FADING) do
        kit.owns(on, "fade" .. bar[1])
        ns.ranges["fade" .. bar[1]] = {0, 1}
    end
    for _, name in ipairs(NAMES) do
        kit.owns(on, "block" .. name)
        ns.allowed["block" .. name] = {{0}, {1}, {2}, {3}, {4}}
    end
    kit.owns(on, "petBarFight")
    kit.owns(on, "petBarFade")
    local title = kit.heading(on, "Bar 1")
    local hide = kit.row(on, "Show on mouseover", "Hidden until the mouse is on it.")
    kit.switch(hide, function() return ns.saved["fade" .. picked] == 0 end, function(value) ns.saved["fade" .. picked] = value and 0 or 1 end)
    local place = kit.row(on, "Place", "Or drag it in the picture above.", 280)
    for number = 0, BLOCKS do
        local pick = ns.button(place, number == 0 and "On its own" or tostring(number), number == 0 and 82 or 34, 26, function()
            putInto(picked, number)
        end)
        pick:SetPoint("RIGHT", (number - BLOCKS) * 40, 0)
        kit.control(function() ns.lit(pick, placeOf(picked) == number) end)
    end
    local fight = kit.row(on, "In fights and arenas", "Your pet still listens to its keys.", 160)
    fight:SetPoint("TOPLEFT", place)
    on.y = on.y - fight:GetHeight()
    on.content:SetHeight(on.y)
    for i, one in ipairs({{"Show", 1}, {"Hide", 0}}) do
        local pick = ns.button(fight, one[1], 68, 26, function()
            ns.saved.petBarFade, ns.saved.petBarFight = true, one[2]
            kit.changed()
        end)
        pick:SetPoint("RIGHT", (i - 2) * 74, 0)
        kit.control(function() ns.lit(pick, (ns.saved.petBarFade and ns.saved.petBarFight == 0 and 0 or 1) == one[2]) end)
    end
    kit.control(function()
        title:SetText(named(picked))
        hide.note:SetText(ns.barThere(picked) and "Hidden until the mouse is on it." or "This bar is off in the game's options.")
        place:SetShown(ns.saved["block" .. picked] ~= nil)
        fight:SetShown(picked == "PetActionBar")
    end)
end

local function boxesIn(list, width, height)
    return function(frame)
        for _, one in ipairs(list) do
            local bar = ns.block(frame, "soft")
            bar:SetSize(width, height)
            bar:SetPoint("CENTER", one[1], one[2])
        end
    end
end
local function numbers(top)
    return function(frame)
        for i = 1, 8 do
            local box = ns.box(CreateFrame("Frame", nil, frame), "track")
            box:SetSize(20, 20)
            local upper = (i <= 4) == top
            box:SetPoint("CENTER", ((i - 1) % 4 - 1.5) * 23, upper and 11.5 or -11.5)
            local number = ns.text(box, 12)
            number:SetPoint("CENTER")
            number:SetText(i)
        end
    end
end

local function page(on)
    local kit = ns.kit
    ns.barOrders(on)
    picture(on)
    oneBar(on)
    on = kit.sheet(on.page)
    kit.control(function() on.folded = plain ~= nil end) -- all of it is only for bars this module puts together
    kit.heading(on, "All bars")
    kit.pictures(on, "blocksWay", "Order on the screen", "Always centred. How many buttons a bar has is set in the game's edit mode.", {
        {"columns", "Side by side", boxesIn({{-36, 0}, {0, 0}, {36, 0}}, 32, 24)},
        {"rows", "On top of each other", boxesIn({{0, 11}, {0, 0}, {0, -11}}, 104, 9)}})
    kit.pictures(on, "blocksDown", "Where a bar with several rows begins", "The game itself begins at the bottom.", {
        {true, "At the top", numbers(true)}, {false, "At the bottom", numbers(false)}})
    kit.slider(on, "blocksGap", "Space between columns", 0, 80, 1, kit.pixels)
    kit.slider(on, "rowsGap", "Space between rows", 0, 40, 1, kit.pixels)
end

ns.module({key = "blocks", name = "Action bar layout", text = "How your action bars stand, and which of them hide.", default = false, start = start, page = page,
    stands = function() return ns.barShape() ~= nil end})
