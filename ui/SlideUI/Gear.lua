-- What is on the gear, as small icons next to each slot of the character window and of an inspected player: enchantment,
-- then gems. A missing one is a gold frame with a mark, name and effect come under the mouse. All read from the item's own tooltip.
local _, ns = ...
local readable = ns.readable
local LINES = Enum.TooltipDataLineType
-- [slot] = name, side its icons go to, whether this expansion has an enchantment for it
local SLOTS = {
    [1] = {"Head", "RIGHT", true}, [2] = {"Neck", "RIGHT"}, [3] = {"Shoulder", "RIGHT", true}, [15] = {"Back", "RIGHT"}, [5] = {"Chest", "RIGHT", true},
    [9] = {"Wrist", "RIGHT"}, [10] = {"Hands", "LEFT"}, [6] = {"Waist", "LEFT"}, [7] = {"Legs", "LEFT", true}, [8] = {"Feet", "LEFT", true},
    [11] = {"Finger0", "LEFT", true}, [12] = {"Finger1", "LEFT", true}, [13] = {"Trinket0", "LEFT"}, [14] = {"Trinket1", "LEFT"},
    [16] = {"MainHand", "RIGHT", true, above = true}, [17] = {"SecondaryHand", "RIGHT"},
}
local ENCHANTED = "Interface\\Icons\\Trade_Engraving"
local SIZE, GAP = 27, 11 -- pixels on the screen, the frame of an icon lies in the gap
local views = {} -- [slot button] = its icons
local total

-- A line of the game's text as a search: "Enchanted: %s" finds its name in any language.
local function pattern(text, what)
    return (text:gsub("[%-%.%(%)%[%]%+%*%?%^%$]", "%%%0"):gsub("%%[sd]", what))
end
local ENCHANT = pattern(ENCHANTED_TOOLTIP_LINE, "(.+)")

-- "Enchanted: Enchant Boots - Farstrider" with a mark for its rank: only the last part is news.
local function shorten(text)
    text = text:gsub("|A.-|a", ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    text = text:match(ENCHANT) or text
    return strtrim(text:match("^.* %- (.+)$") or text:gsub("^Enchant ", ""))
end

-- The gear only names its enchantment. What it does stands on the scroll it comes from: [enchantment] = item.
local SCROLLS = {[7948] = 243378, [7949] = 243377, [8688] = 273071, [8689] = 273072}
for enchant = 7956, 8041 do
    SCROLLS[enchant] = enchant + 235990
end
local USE = "^" .. pattern(ITEM_SPELL_TRIGGER_ONUSE, "") .. "%s*"

local function effectOf(scroll)
    local data = C_TooltipInfo.GetItemByID(scroll)
    for _, line in ipairs(data and data.lines or {}) do
        local text = readable(line.leftText)
        if text and text:find(USE) then
            return text:gsub(USE, ""):match("^[^\r\n]+")
        end
    end
end

-- The game answers with an event, also for an item it already has: each is asked for once, and only if it isn't there.
local asked = {} -- [item] = true until its answer came
function ns.loadItem(id)
    if asked[id] == nil and not C_Item.IsItemDataCachedByID(id) then
        asked[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

-- Whether the answer about an item is the one we wait for.
function ns.itemCame(id)
    local ours = asked[id]
    if ours then
        asked[id] = false
    end
    return ours
end

function ns.readGear(unit, slot)
    local data = C_TooltipInfo.GetInventoryItem(unit, slot)
    if not data then
        return nil
    end
    local gear, ids = {gems = {}}, {}
    local link = readable(GetInventoryItemLink(unit, slot))
    for id in ((link or ""):match("item:%d*:([%d:]*)") or ""):gmatch("(%d*):?") do
        ids[#ids + 1] = tonumber(id) or 0 -- the enchantment, then up to four gems
    end
    gear.scroll = SCROLLS[ids[1]]
    if gear.scroll then
        ns.loadItem(gear.scroll)
    end
    for _, line in ipairs(data.lines) do
        local text = readable(line.leftText)
        if line.type == LINES.GemSocket then
            -- The line of a gem is its effect.
            local id = ids[#gear.gems + 2] or 0
            local name = line.gemIcon and id > 0 and C_Item.GetItemNameByID(id)
            table.insert(gear.gems, {icon = line.gemIcon, name = name or line.gemIcon and text or "No gem", effect = name and text ~= name and text})
        elseif text and line.type == LINES.ItemEnchantmentPermanent then
            gear.enchant = shorten(text)
        end
    end
    return gear
end

local function newIcon(view)
    local icon = CreateFrame("Frame", nil, view)
    icon.art = icon:CreateTexture(nil, "ARTWORK")
    icon.art:SetAllPoints()
    icon.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.rim = ns.rim(icon, icon.art)
    icon.mark = ns.text(icon, 14, "gold")
    icon.mark:SetPoint("CENTER")
    icon.mark:SetText("!")
    icon:EnableMouse(true)
    icon:SetScript("OnEnter", function()
        GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
        GameTooltip:SetText(icon.name)
        local effect = icon.effect or icon.scroll and effectOf(icon.scroll)
        if effect then
            GameTooltip:AddLine(effect, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return icon
end

-- The slots lie between pixels, which would make the lines of a frame uneven.
local function put(icon, point, view, to, x, y)
    icon:ClearAllPoints()
    icon:SetPoint(point, view, to, x, y)
    local left, bottom = icon:GetRect()
    if left and bottom then
        local unit = ns.px(icon, 1)
        icon:SetPoint(point, view, to, x + math.floor(left / unit + 0.5) * unit - left, y + math.floor(bottom / unit + 0.5) * unit - bottom)
    end
end

local function newView(button)
    local view = CreateFrame("Frame", nil, button)
    view:SetAllPoints()
    view:SetFrameLevel(button:GetFrameLevel() + 5)
    view.icons = {}
    views[button] = view
    return view
end

local function isWeapon(unit, slot)
    local id = GetInventoryItemID(unit, slot)
    return id ~= nil and select(6, C_Item.GetItemInfoInstant(id)) == Enum.ItemClass.Weapon
end

local function draw(unit, prefix, slot)
    local name, side, enchantable = unpack(SLOTS[slot])
    local button = _G[prefix .. name .. "Slot"]
    if not button then
        return
    end
    local view, gear, list = views[button] or newView(button), ns.readGear(unit, slot), {}
    -- While levelling nothing is missing, the next piece comes soon.
    local grown = (readable(UnitLevel(unit)) or 0) >= GetMaxLevelForPlayerExpansion()
    for _, gem in ipairs(gear and gear.gems or {}) do
        if gem.icon or grown then
            list[#list + 1] = gem
        end
    end
    if gear and (gear.enchant or grown and not ns.forever and (enchantable or slot == 17 and isWeapon(unit, slot))) then
        table.insert(list, 1, {icon = gear.enchant and ENCHANTED, name = gear.enchant or "No enchant", scroll = gear.enchant and gear.scroll})
    end
    local size, step = ns.px(view, SIZE), ns.px(view, SIZE + GAP)
    for i = 1, math.max(#list, #view.icons) do
        local icon, item = view.icons[i] or newIcon(view), list[i]
        view.icons[i] = icon
        icon:SetShown(item ~= nil)
        if item then
            local away = ns.px(view, 15) + (i - 1) * step
            icon:SetSize(size, size)
            if SLOTS[slot].above then -- beside it is the wrist
                put(icon, "BOTTOMLEFT", view, "TOPLEFT", ns.px(view, 3) + (i - 1) * step, ns.px(view, 15))
            elseif side == "RIGHT" then
                put(icon, "LEFT", view, "RIGHT", away, 0)
            else
                put(icon, "RIGHT", view, "LEFT", -away, 0)
            end
            icon.rim.fit()
            icon.name, icon.effect, icon.scroll = item.name, item.effect, item.scroll
            icon.art:SetShown(item.icon ~= nil and item.icon ~= false)
            icon.art:SetTexture(item.icon or nil)
            icon.mark:SetShown(not item.icon)
            icon.rim[1]:SetColorTexture(unpack(item.icon and ns.RIM or ns.COLORS.gold))
        end
    end
end

local function drawAll(unit, prefix)
    for slot in pairs(SLOTS) do
        draw(unit, prefix, slot)
    end
end

local function drawOwn()
    drawAll("player", "Character")
    local _, equipped, pvp = GetAverageItemLevel()
    local soft = CreateColor(unpack(ns.COLORS.soft))
    total:SetText(("%d %s     %d %s"):format(pvp, soft:WrapTextInColorCode("PvP"), equipped, soft:WrapTextInColorCode("World")))
end

local function drawInspected()
    local unit = InspectFrame and InspectFrame:IsVisible() and readable(InspectFrame.unit)
    if unit then
        drawAll(unit, "Inspect")
    end
end

-- Many of these come at once, and items the game hasn't loaded yet come a moment later.
local waiting = false
local function later()
    if waiting then
        return
    end
    waiting = true
    C_Timer.After(0.1, function()
        waiting = false
        if PaperDollItemsFrame:IsVisible() then
            drawOwn()
        end
        drawInspected()
    end)
end

local function start()
    -- Both item levels in one line, instead of the game's single one.
    total = ns.text(CharacterStatsPane.ItemLevelFrame, 17)
    total:SetPoint("CENTER")
    CharacterStatsPane.ItemLevelFrame.Value:SetAlpha(0)
    PaperDollItemsFrame:HookScript("OnShow", later)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_EQUIPMENT_CHANGED", "SOCKET_INFO_SUCCESS", "ENCHANT_SPELL_COMPLETED", "TOOLTIP_DATA_UPDATE", "INSPECT_READY"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function()
        if PaperDollItemsFrame:IsVisible() or InspectFrame and InspectFrame:IsVisible() then
            later()
        end
    end)
end

ns.module({key = "gear", name = "Gear check", text = ns.forever and "Shows enchants next to your gear." or "Shows enchants and gems next to your gear, and marks what is missing.", default = false, start = start})
