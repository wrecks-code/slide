-- What a recipe costs, inside the game's own profession window: a price at each material, above them that it is the auction house's and
-- how old it is, below them the sum and what is left when you sell what comes out. Without a scan the window stays as the game made it.
local _, ns = ...
local GRAY, GOLD = {0.73, 0.69, 0.64}, {1, 0.82, 0}
local REACH, EDGE = 361, 27 -- how far to the right of the materials the prices go at most, and what stays free at the edge of the window
local NAME, ROWS, GAP = 46, 4, 5 -- the game's: where the name of a material begins, how many stand below each other, and what is between them
local RISE, LINE, ABOVE = 7, 18, 20 -- a name with its price below it, a row of the sum, what the game leaves below the materials
local page -- everything we draw there

local MERCHANT = {} -- [item] = copper for one, of what every merchant of the trade always has
for id, price in (ns.forever and "159:5 1179:25 2320:10 2321:100 2324:25 2325:1000 2604:50 2605:100 2678:2 2692:40 2880:100 3371:4 3372:40 3466:2000 3713:160 3857:500 4289:50 4291:500 4340:350 4341:500 4342:2500 4399:200 4400:2000 4470:38 6217:124 6260:50 6261:1000 8343:2000 8925:500 10290:2500 11291:4500 14341:5000" or ""):gmatch("(%d+):(%d+)") do
    MERCHANT[tonumber(id)] = tonumber(price)
end

-- The price of one, and whether that is the merchant's.
local function costOf(id)
    local price, merchant = ns.priceOf(id), MERCHANT[id]
    if merchant and merchant <= (price or merchant) then
        return merchant, true
    end
    return price
end

-- {cost =, unknown = how many materials have no price, parts = {[number of the game's slot] = {name, count, price, shop}}, kinds = how many,
-- gross = what comes out sells for, worth = what is left of that, how = "auction" or "vendor", count = how many come out}
-- What you make is worth the better of auction house, after its share, and merchant. Of materials in several qualities the cheapest counts.
function ns.recipePrice(recipe, link)
    local schematic = ProfessionsUtil.GetRecipeSchematic(recipe, false)
    local sum = {cost = 0, unknown = 0, kinds = 0, parts = {}, count = math.max(1, ((schematic.quantityMin or 1) + (schematic.quantityMax or 1)) / 2)}
    for index, slot in ipairs(schematic.reagentSlotSchematics) do
        if slot.required and slot.reagents[1] and slot.reagents[1].itemID then
            local best, shop
            for _, reagent in ipairs(slot.reagents) do
                local price, merchant = nil, nil
                if reagent.itemID then
                    price, merchant = costOf(reagent.itemID)
                end
                if price and price < (best or math.huge) then
                    best, shop = price, merchant
                end
            end
            sum.kinds = sum.kinds + 1
            sum.parts[slot.slotIndex or index] = {count = slot.quantityRequired, price = best, shop = shop}
            sum.cost = sum.cost + (best or 0) * slot.quantityRequired
            sum.unknown = sum.unknown + (best and 0 or 1)
        end
    end
    local id = link and C_Item.GetItemInfoInstant(link)
    if id then
        local _, _, _, _, _, _, _, _, _, _, sells, _, _, bind = C_Item.GetItemInfo(link)
        local price = bind ~= Enum.ItemBind.OnAcquire and ns.priceOf(id, C_Item.GetDetailedItemLevelInfo(link)) or 0
        sells = sells or 0
        if math.max(price, sells) > 0 then
            local auction = price * ns.AFTER_CUT >= sells
            sum.how, sum.gross = auction and "auction" or "vendor", (auction and price or sells) * sum.count
            sum.worth = auction and sum.gross * ns.AFTER_CUT or sum.gross
        end
    end
    return sum
end

-- Shorter with every step: first without copper beside gold, then without silver beside a lot of gold.
local function money(amount, step)
    local unit = (step or 0) == 0 and 1 or step > 1 and amount >= 100000 and 10000 or amount >= 10000 and 100 or 1
    return GetMoneyString(math.floor(amount / unit + 0.5) * unit, true)
end

local function shop(on)
    return on and ns.signText("vendor", 13, true) .. " " or ""
end

local function write(font, color)
    local text = ns.gameText(page, font)
    text:SetTextColor(unpack(color or {1, 1, 1}))
    return text
end

local function newPage(form)
    page = CreateFrame("Frame", nil, form)
    page:SetAllPoints()
    page:SetFrameLevel(form.Reagents:GetFrameLevel() + 5)
    page.tags, page.rows = {}, {}
    local head = CreateFrame("Frame", nil, page)
    head:SetHeight(20)
    head.words = write("GameFontHighlightSmall")
    head.words:SetPoint("RIGHT", head)
    head.sign = ns.sign(page, "auction", 14)
    head.sign:SetPoint("RIGHT", head.words, "LEFT", -5, 0)
    head:SetScript("OnEnter", function()
        GameTooltip:SetOwner(head, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("Auction house prices")
        GameTooltip:AddLine("From your last scan. The button \"Scan\" in the auction house reads them again.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    head:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page.head = head
    page.sells = write("GameFontHighlightSmall")
    page.line = page:CreateTexture(nil, "ARTWORK")
    page.line:SetColorTexture(1, 1, 1)
    page.line:SetGradient("HORIZONTAL", CreateColor(1, 0.82, 0, 0), CreateColor(1, 0.82, 0, 0.45))
    page.line:SetHeight(1)
end

local function tagOf(index)
    page.tags[index] = page.tags[index] or {price = write(), each = write("GameFontHighlightSmall", GRAY)}
    return page.tags[index]
end

local function rowOf(index)
    if not page.rows[index] then
        page.rows[index] = {name = write("GameFontHighlight", GRAY), note = write("GameFontHighlightSmall", GRAY), price = write()}
        page.rows[index].note:SetPoint("LEFT", page.rows[index].name, "RIGHT", 6, 0)
    end
    return page.rows[index]
end

-- One column of materials has all the room to its right. In two the price goes below the name, and gets shorter until it fits.
local function tagSlot(tag, slot, part, two, reach, wide)
    local name, count = slot.Name, part.count
    name:SetPoint("LEFT", NAME, two and RISE or 0)
    tag.price:ClearAllPoints()
    tag.each:ClearAllPoints()
    tag.price:SetTextColor(unpack(part.price and {1, 1, 1} or GRAY))
    if not part.price then
        tag.price:SetText("no price")
        tag.each:SetText("")
    end
    for step = 0, part.price and 3 or -1 do
        tag.price:SetText(shop(part.shop) .. money(part.price * count, step))
        tag.each:SetText(count > 1 and step < 3 and ("%d x %s"):format(count, money(part.price, step)) or "")
        if not two or tag.price:GetStringWidth() + 5 + tag.each:GetStringWidth() <= wide then
            break
        end
    end
    if two then
        tag.price:SetPoint("TOPLEFT", slot, "LEFT", NAME, RISE - name:GetStringHeight() / 2 - 2)
        tag.each:SetPoint("LEFT", tag.price, "RIGHT", 5, 0)
    else
        local both = part.price and count > 1
        tag.price:SetPoint("RIGHT", slot, "LEFT", reach - 1, both and 8 or 0)
        tag.each:SetPoint("RIGHT", slot, "LEFT", reach - 1, -8)
    end
end

-- What is left for the sum before it runs into the lower edge, or in the small window of Retail into the details there.
local function hasRoom(form, more)
    local last = form.OptionalReagents:IsShown() and form.OptionalReagents or form.Reagents
    local low, floor = last:GetBottom(), form:GetBottom()
    local details = ProfessionsUtil.IsCraftingMinimized() and form.Details
    floor = details and details:IsShown() and details:GetTop() or floor and floor + 36
    return not low or not floor or low - more >= floor
end

-- "Sells for" stands below the name of the recipe, or first in the sum where the game has too much there itself.
local function placeSells(form, words)
    local tools = form.RequiredTools:IsShown() and form.RequiredTools
    local high = form.OutputText:GetStringHeight() + (tools and tools:GetStringHeight() + 4 or 0)
    local fits = words ~= nil and high <= 46 and not form.Stars:IsShown() and not form.OutputSubText:IsShown()
    page.sells:SetShown(fits)
    if fits then
        page.sells:SetText(words)
        page.sells:ClearAllPoints()
        page.sells:SetPoint("TOPLEFT", tools or form.OutputText, "TOPLEFT", 0, -4 - (tools or form.OutputText):GetStringHeight())
    end
    return fits
end

local hooked, waiting = {}, false
local function drawSoon()
    if not waiting then
        waiting = true
        C_Timer.After(0, function()
            waiting = false
            ns.updateCraft()
        end)
    end
end

local function leave(form)
    page:Hide()
    for slot in pairs(hooked) do
        slot.Name:SetPoint("LEFT", NAME, 0)
    end
    form.OptionalReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -ABOVE)
end

function ns.updateCraft()
    local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
    local info = form and form:IsVisible() and form:GetRecipeInfo()
    local read, sum = ns.pricesRead(), nil
    if info and read and ns.db.auctionCraft and not info.isRecraft and not (form.transaction and form.transaction:IsRecraft()) and not info.isDummyRecipe and not info.isGatheringRecipe then
        local out = C_TradeSkillUI.GetRecipeOutputItemData(info.recipeID)
        sum = ns.recipePrice(info.recipeID, out and out.itemID and (out.hyperlink or "item:" .. out.itemID))
    end
    if not sum or sum.cost == 0 then
        if page then
            leave(form or page:GetParent())
        end
        return
    end
    if not page then
        newPage(form)
    end
    page:Show()
    local left, right = form.Reagents:GetLeft(), math.min(form:GetRight() or 0, ProfessionsFrame:GetRight() or 0)
    local reach = left and right > 0 and math.min(REACH, right - EDGE - left) or REACH

    local head = page.head
    local age, old = ns.priceAge(read)
    local color = old and GOLD or GRAY
    head.words:SetText(old and ("Auction house, %s old"):format(age) or time() - read < 3600 and "Auction house, just now" or ("Auction house, %s ago"):format(age))
    head.words:SetTextColor(unpack(color))
    ns.tint(head.sign, color)
    head:SetWidth(head.words:GetStringWidth() + 20)
    head:SetPoint("TOPRIGHT", form.Reagents, "TOPLEFT", reach, 0)

    local slots = form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic) or {}
    local shown = 0
    for i, slot in ipairs(slots) do
        if not hooked[slot] then
            hooked[slot] = true
            hooksecurefunc(slot, "Update", drawSoon) -- the name comes late, and with it how high it is
        end
        local part = sum.parts[slot:GetSlotIndex()]
        if part then
            shown = shown + 1
            local column, wide = math.floor((i - 1) / ROWS), slot:GetWidth() + GAP
            tagSlot(tagOf(shown), slot, part, #slots > ROWS, reach, column == 1 and reach - 1 - wide - NAME or wide - NAME - 4)
        end
    end
    for i, tag in ipairs(page.tags) do
        tag.price:SetShown(i <= shown)
        tag.each:SetShown(i <= shown)
    end

    local rows = {}
    local each = sum.count > 1 and ("%s x %s"):format(tostring(sum.count), money((sum.gross or 0) / sum.count)) or nil
    local value = sum.gross and shop(sum.how == "vendor") .. money(sum.gross)
    if sum.unknown == 0 and sum.kinds > 1 then
        rows[1] = {"All materials", nil, money(sum.cost)}
    end
    if not placeSells(form, value and ("|cffffd100Sells for|r %s%s"):format(value, each and ("  |cffbab0a3%s|r"):format(each) or "")) and value then
        rows[#rows + 1] = {"Sells for", each, value}
    end
    if sum.unknown == 0 and value then -- without one of the prices it would be wrong
        local gain = sum.worth - sum.cost
        rows[#rows + 1] = {gain < 0 and "Loss" or "Profit", sum.how == "auction" and "after the 5% fee" or nil, money(math.abs(gain))}
    end
    local function high() return #rows > 0 and 15 + #rows * LINE or ABOVE end
    form.OptionalReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -ABOVE)
    while #rows > 0 and not hasRoom(form, high() - (form.OptionalReagents:IsShown() and ABOVE or 0)) do
        table.remove(rows)
    end
    form.OptionalReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -high())
    if form.FinishingReagents:IsShown() and not form.OptionalReagents:IsShown() then
        form.FinishingReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -high())
    end
    page.line:SetShown(#rows > 0)
    page.line:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -4)
    page.line:SetWidth(reach)
    for i = 1, math.max(#rows, #page.rows) do
        local row, words = rowOf(i), rows[i]
        for k, key in ipairs({"name", "note", "price"}) do
            row[key]:SetText(words and words[k] or "")
        end
        local y = -9 - (i - 0.5) * LINE
        row.name:SetPoint("LEFT", form.Reagents, "BOTTOMLEFT", NAME + 1, y)
        row.price:SetPoint("RIGHT", form.Reagents, "BOTTOMLEFT", reach, y)
    end
end

function ns.watchRecipes()
    local form = ProfessionsFrame.CraftingPage.SchematicForm
    hooksecurefunc(form, "Init", function() -- at once, so the last recipe's prices are never seen on this one, and when the names are there
        ns.updateCraft()
        drawSoon()
    end)
    hooksecurefunc(form, "UpdateOutputItem", drawSoon)
    form:HookScript("OnShow", drawSoon)
    ns.updateCraft()
end
