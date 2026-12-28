-- Auction prices in item tooltips, and a page of its own in the auction house, Quick Sell: pick something from the bags, look, post.
-- Beside the game's search a button reads all prices. And the search finds what the tracked recipes still need.
-- The game only posts on a click or key press of the player, so every auction is one of those.
local _, ns = ...
local readable = ns.readable
local COPPER = C_AuctionHouse.SupportsCopperValues() == true -- in Forever, else whole silver only
local STEP, CUT = COPPER and 1 or 100, 0.95 -- the auction house keeps five percent
local USUAL = 27000 -- prices in a full auction house
local LIST, ROW, PAD, OFFERS = 352, 38, 14, 6
local PRICE = {{sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false}}
local HOURS = {{1, "12 h"}, {2, "24 h"}, {3, "48 h"}}
local panel
local entries, current = {}, nil
local wanted, bought = {}, {} -- of the recipes: [item] = how many the last search was for, [item] = how many are in the mail
local scanner -- the button that reads all prices
local PAGE = {} -- for the game a page like Buy or Sell, with nothing of its own on it
local offered -- {key =, price =} of the auction the server has not accepted yet
local scan -- while all prices are read: {pages =, since =, more = true when the next page has to be asked for}

-- Prices: [key] = silver, or copper where there is any, for each realm. Gear of each item level has its own.
-- The auction house gives cloth and potions a level too, one that no tooltip knows.

local GEAR = {[Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true, [Enum.ItemClass.Profession or -1] = true}
local function isGear(id)
    return GEAR[select(6, C_Item.GetItemInfoInstant(id))] == true
end

local function keyOf(itemKey)
    if (itemKey.battlePetSpeciesID or 0) > 0 then
        return "p" .. itemKey.battlePetSpeciesID
    end
    return not ns.forever and (itemKey.itemLevel or 0) > 0 and isGear(itemKey.itemID) and itemKey.itemID .. ":" .. itemKey.itemLevel or itemKey.itemID
end

local function book()
    local prices, realm = ns.stock().prices, ns.forever and "Forever" or GetRealmName() -- one world there, and it tells no name
    prices[realm] = prices[realm] or {list = {}, plain = true}
    return prices[realm]
end

-- Until 26 December everything was kept with its level.
local function dropLevels()
    for _, prices in pairs(ns.stock().prices) do
        if not prices.plain then
            local list = {}
            for key, price in pairs(prices.list) do
                local id = type(key) == "string" and tonumber(key:match("^(%d+):"))
                key = id and not isGear(id) and id or key
                list[key] = math.min(list[key] or price, price)
            end
            prices.list, prices.plain = list, true
        end
    end
end

local function learn(results)
    local list, seen = book().list, scan and scan.seen or {}
    for _, result in ipairs(results or {}) do
        if result.minPrice and result.minPrice > 0 and result.totalQuantity > 0 then
            local key, price = keyOf(result.itemKey), math.floor(result.minPrice / STEP)
            list[key] = seen[key] and math.min(seen[key], price) or price -- the cheapest of all its kinds
            if scan and not seen[key] then
                scan.count = scan.count + 1
            end
            seen[key] = list[key]
        end
    end
end

-- What stacks is sold to the whole region, so there the price of another realm is as good. The newest counts.
local function priceOf(id, level)
    local own = book().list
    local price = level and own[id .. ":" .. level] or own[id]
    if not price and (C_Item.GetItemMaxStackSizeByID(id) or 1) > 1 then
        local newest = -1
        for _, prices in pairs(ns.stock().prices) do
            if prices.list[id] and (prices.at or 0) > newest then
                price, newest = prices.list[id], prices.at or 0
            end
        end
    end
    return price and price * STEP or nil
end
ns.priceOf = priceOf

local function money(amount)
    return GetMoneyString(math.floor(amount), true)
end

local function ours(tooltip)
    return ns.db.auctionTips and not C_AddOns.IsAddOnLoaded("Auctionator") and (tooltip == GameTooltip or tooltip == ItemRefTooltip) and tooltip:CanBeAccessedInContext()
end

-- What a merchant pays stands beside the auction price, so the game's own line for it is left out.
local pays = {} -- [tooltip] = what that line says, false while there was none
local function onSellPrice(tooltip, line)
    local price = readable(line.price)
    if pays[tooltip] == false and price and price > 0 and (readable(line.maxPrice) or 0) < 1 and not tooltip.isShopping then
        pays[tooltip] = price
        return true
    end
end

-- each: the price of one, if there are more.
local function addPrice(tooltip, sign, name, price, each, count)
    local soft, text = ns.COLORS.soft, ns.COLORS.text
    local sum = each and ("|cff%02x%02x%02x%d x %s  =|r  "):format(soft[1] * 255, soft[2] * 255, soft[3] * 255, count, money(each)) or ""
    tooltip:AddDoubleLine(ns.signText(sign, 14) .. "  " .. name, sum .. money(price), soft[1], soft[2], soft[3], text[1], text[2], text[3])
end

local function onItem(tooltip, data)
    local vendor = pays[tooltip]
    pays[tooltip] = nil
    if not ours(tooltip) then
        return
    end
    local id = readable(data.id)
    local item = id and (readable(data.hyperlink) or id)
    local stack = readable(data.guid) and C_Item.GetItemLocation(data.guid)
    stack = stack and stack:IsValid() and C_Item.GetStackCount(stack) or 1
    if vendor then
        local each = item and select(11, C_Item.GetItemInfo(item))
        if stack == 1 and each and each > 0 and vendor % each == 0 then
            stack = vendor / each -- what a recipe or a quest names in the plural has the price of all of them
        end
        tooltip:AddLine(" ")
        addPrice(tooltip, "vendor", "Vendor", vendor, stack > 1 and each and each * stack == vendor and each or nil, stack)
    end
    if not id then
        return
    end
    local place = readable(data.guid) and C_Item.GetItemLocation(data.guid)
    place = place and place:IsValid() and place or nil
    if place and C_Item.IsBound(place) then
        return
    end
    local link = readable(data.hyperlink)
    local price = priceOf(id, link and C_Item.GetDetailedItemLevelInfo(link) or nil)
    if not price then
        return
    end
    if not vendor then
        tooltip:AddLine(" ")
    end
    addPrice(tooltip, "auction", "Auction", price * stack, stack > 1 and price or nil, stack)
end

-- Reading all prices: an empty search, page after page. Any search of your own ends it.

-- How much there is nobody says, but the last full scan tells: its pages, or how many prices it left. Before the first one a usual auction house has to do.
local function expect(prices)
    if prices.pages then
        scan.allPages = prices.pages
    elseif prices.at then
        local count = 0
        for _ in pairs(prices.list) do
            count = count + 1
        end
        scan.allPrices = count > 0 and count or nil
    end
    return scan.allPages or scan.allPrices
end

local function expectAll()
    if expect(book()) then
        return
    end
    for _, prices in pairs(ns.stock().prices) do
        if expect(prices) then
            return
        end
    end
end

-- The part that is read, and the seconds left where that is more than a guess.
local function progress()
    local part = scan.allPages and scan.pages / scan.allPages or scan.count / (scan.allPrices or USUAL)
    part = math.min(part, 0.99)
    local known = part > 0 and (scan.allPages or scan.allPrices)
    return part, known and math.max(1, math.ceil((GetTime() - scan.since) * (1 - part) / part)) or nil
end

local function left(seconds)
    return seconds < 60 and seconds .. " s" or math.ceil(seconds / 60) .. " min"
end

local function showScan()
    if not scanner then
        return
    end
    local part, seconds
    if scan then
        part, seconds = progress()
    end
    scanner.label:SetText(not scan and "Scan" or ("%d%%"):format(part * 100) .. (seconds and ", " .. left(seconds) or ""))
    scanner.bar:SetShown(scan ~= nil)
    scanner.bar:SetWidth(math.max(1, (scanner:GetWidth() - 8) * (part or 0)))
end

local function ageOfPrices()
    local at = book().at
    local hours = at and (time() - at) / 3600
    return not at and "No prices yet." or hours < 1 and "Prices are fresh." or hours < 48 and ("Prices are %d h old."):format(hours)
        or ("Prices are %d days old."):format(hours / 24)
end

local function endScan(done)
    local count, took = scan.count, math.max(1, math.floor(GetTime() - scan.since + 0.5))
    if done then
        book().at, book().pages = time(), scan.pages
        ns.tell("Auction scan done", ("%s prices in %s, now in your tooltips"):format(BreakUpLargeNumbers(count), left(took)))
        PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE)
    else
        ns.tell("Auction scan stopped", ("%s prices read, they stay"):format(BreakUpLargeNumbers(count)))
    end
    scan = nil
    showScan()
    if done and scanner then
        ns.finish(scanner, 3)
    end
end

local function nextPage()
    if scan and scan.more and C_AuctionHouse.IsThrottledMessageSystemReady() then
        scan.more = false
        C_AuctionHouse.RequestMoreBrowseResults()
    end
end

local function onPage(results)
    learn(results)
    if not scan then
        return
    end
    scan.pages = scan.pages + 1
    if C_AuctionHouse.HasFullBrowseResults() or #(results or {}) == 0 then
        endScan(true)
        return
    end
    scan.more = true
    showScan()
    nextPage()
end

local asking = false
local function startScan()
    if scan then
        endScan(false)
    elseif C_AuctionHouse.IsThrottledMessageSystemReady() then
        ns.endFinish(scanner)
        scan = {pages = 0, since = GetTime(), count = 0, seen = {}}
        expectAll()
        asking = true
        C_AuctionHouse.SendBrowseQuery({searchString = "", sorts = {}, filters = {}, itemClassFilters = {}})
        asking = false
        showScan()
    end
end

-- Selling.

local function own(location)
    return location and location:IsValid() and C_Item.DoesItemExist(location)
end

local function typed()
    local text = panel.price:GetText():gsub(",", ".")
    local gold = tonumber((text))
    if not gold then -- 1g 20s 5c
        for unit, worth in pairs({g = 1, s = 0.01, c = 0.0001}) do
            local count = tonumber(text:lower():match("(%d+)%s*" .. unit))
            gold = count and (gold or 0) + count * worth or gold
        end
    end
    return gold and gold > 0 and math.max(STEP, math.floor(gold * 10000 / STEP + 0.5) * STEP) or nil
end

local function amount()
    return math.max(1, math.min(current.count, math.floor(tonumber(panel.count:GetText()) or 1)))
end

-- What speaks against the price, or nil. Then it takes a second click.
local function doubt(price)
    if current.vendor > 0 and current.vendor >= price * CUT then
        return "A vendor pays more: " .. money(current.vendor)
    elseif current.before and price < current.before / 2 then
        return "Last seen at " .. money(current.before)
    elseif current.second and price < current.second / 2 then
        return "The next one costs " .. money(current.second)
    end
end

local function colorName(text, entry)
    local r, g, b = C_Item.GetItemQualityColor(entry.quality)
    text:SetTextColor(r, g, b)
end

local function drawOffers()
    local offers = current.offers or {}
    for i = 1, OFFERS do
        local line, offer = panel.offers[i], offers[i]
        line:SetShown(offer ~= nil)
        if offer then
            line.offer = offer
            line.price:SetText(money(offer.price))
            line.count:SetText(offer.count .. (offer.ours and "  yours" or ""))
        end
    end
    panel.onSale:SetText(#offers > 0 and "On sale now. Click a price to take it." or current.answered and "Nobody sells this right now." or "Looking for offers ...")
end

local function drawCurrent()
    panel.sale:SetShown(current ~= nil)
    panel.empty:SetShown(current == nil)
    panel.empty:SetText(#entries == 0 and "Nothing in your bags can be sold here." or "Pick something on the left.")
    if not current then
        return
    end
    panel.icon.art:SetTexture(current.icon)
    panel.name:SetText(current.name)
    colorName(panel.name, current)
    panel.have:SetText(current.count .. " in your bags" .. (current.count == 1 and "" or current.commodity and ". Buyers take as many as they want."
        or ". Each one sells on its own."))
    drawOffers()
    local price = typed()
    local against = price and doubt(price)
    local count, hours = amount(), ns.db.auctionHours
    local deposit
    if current.commodity then
        deposit = C_AuctionHouse.CalculateCommodityDeposit(current.id, hours, count)
    elseif own(current.location) then
        deposit = C_AuctionHouse.CalculateItemDeposit(current.location, hours, count)
    end
    panel.gain:SetText(price and "You get " .. money(price * count * CUT) .. (count > 1 and (" if all %d sell"):format(count) or "") or "Type a price")
    panel.deposit:SetText(deposit and "Deposit " .. money(deposit) or "")
    panel.note:SetText(against or "")
    panel.post:SetEnabled(price ~= nil and not current.busy)
    panel.post.label:SetText(current.busy and "Posting" or (current.pending or current.sure) and "Sure? Post" or "Post")
end

local function setPrice(price)
    if price and COPPER then
        local text = ""
        for _, part in ipairs({{math.floor(price / 10000), "g"}, {math.floor(price / 100) % 100, "s"}, {math.floor(price) % 100, "c"}}) do
            text = part[1] > 0 and text .. (text ~= "" and " " or "") .. part[1] .. part[2] or text
        end
        panel.price:SetText(text)
        return
    end
    panel.price:SetText(price and ("%.2f"):format(price / 10000) or "")
end

local function undercut(lowest, ours)
    if ours then
        return lowest
    end
    local percent = ns.db.auctionCut
    local price = percent > 0 and lowest * (1 - percent / 100) or lowest - STEP
    return math.max(STEP, math.floor(price / STEP) * STEP)
end

-- While you look at one, the next is asked for already, so you can post one after the other without a wait.
local AHEAD = 60 -- seconds such an answer counts
local looked, looking = {}, nil -- [kind] = {at, offers}. looking: the entry asked for ahead
local ask

-- offers: {price, count, ours}, the cheapest first.
local function answer(entry, offers)
    local lowest, ours = offers[1] and offers[1].price, offers[1] and offers[1].ours
    if lowest then
        book().list[entry.key] = math.floor(lowest / STEP)
    end
    for _, row in ipairs(panel.rows) do
        if row.entry and row.entry.kind == entry.kind and lowest then
            row.price:SetText(money(lowest))
        end
    end
    if entry ~= current then
        looked[entry.kind], looking = {at = GetTime(), offers = offers}, nil
        return
    end
    current.answered, current.offers, current.second = true, offers, offers[2] and offers[2].price
    if not current.edited then
        setPrice(lowest and undercut(lowest, ours) or current.before)
    end
    drawCurrent()
    ask()
end

-- What others want for the chosen item. Gear is asked for by its id alone, else the game only finds its own level.
local function query(entry)
    local itemKey = entry.itemKey
    local info = C_AuctionHouse.GetItemKeyInfo(itemKey)
    if not info then
        return -- comes with ITEM_KEY_ITEM_INFO_RECEIVED
    end
    entry.asked = true
    if info.isEquipment then
        entry.level = itemKey.itemLevel
        entry.search = C_AuctionHouse.MakeItemKey(itemKey.itemID)
        C_AuctionHouse.SendSellSearchQuery(entry.search, PRICE, false)
    else
        entry.search = itemKey
        C_AuctionHouse.SendSearchQuery(itemKey, PRICE, false)
    end
end

function ask()
    if not current or not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    elseif not current.asked then
        query(current)
    elseif current.answered and not current.busy and not (looking and GetTime() - looking.at < 5) then
        for i, entry in ipairs(entries) do
            local after = entry == current and (entries[i + 1] or entries[i - 1])
            if after and not (looked[after.kind] and GetTime() - looked[after.kind].at < AHEAD) then
                query(after)
                after.at, looking = GetTime(), after.asked and after or nil
            end
        end
    end
end

-- Which one an answer is for.
local function askedFor(id, commodity)
    for _, entry in ipairs({current or false, looking or false}) do
        if entry and entry.asked and not entry.answered and entry.id == id and (entry.commodity or false) == commodity then
            return entry
        end
    end
end

local function onCommodity(id)
    local entry = askedFor(id, true)
    if entry then
        local offers = {}
        for i = 1, math.min(OFFERS, C_AuctionHouse.GetNumCommoditySearchResults(id)) do
            local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
            if result then
                offers[#offers + 1] = {price = result.unitPrice, count = result.quantity, ours = result.containsOwnerItem}
            end
        end
        answer(entry, offers)
    end
end

local function onListing(itemKey)
    local entry = itemKey and askedFor(itemKey.itemID, false)
    if not entry then
        return
    end
    local offers = {}
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(entry.search) do
        local result = C_AuctionHouse.GetItemSearchResultInfo(entry.search, i)
        local price = result and result.buyoutAmount
        if price and price > 0 and (not entry.level or result.itemKey.itemLevel == entry.level) then
            offers[#offers + 1] = {price = price, count = result.quantity or 1, ours = result.containsOwnerItem}
        end
    end
    table.sort(offers, function(a, b) return a.price < b.price end)
    answer(entry, offers)
end

local function choose(entry)
    current = entry
    if entry then
        entry.asked, entry.answered, entry.edited, entry.sure, entry.pending, entry.busy = nil, nil, nil, nil, nil, nil
        entry.offers, entry.second = nil, nil
        entry.before = entry.level and priceOf(entry.id, entry.level) or priceOf(entry.id)
        setPrice(entry.before)
        panel.count:SetText(entry.count)
        local ahead = looked[entry.kind]
        looked[entry.kind] = nil
        if looking and looking.kind == entry.kind then -- its answer is on the way
            entry.asked, entry.level, entry.search, looking = true, looking.level, looking.search, nil
        elseif ahead and GetTime() - ahead.at < AHEAD then
            entry.asked = true
            answer(entry, ahead.offers)
        else
            ask()
        end
    end
    for _, row in ipairs(panel.rows) do
        row.mark:SetShown(entry ~= nil and row.entry == entry)
    end
    drawCurrent()
end

-- One line for each kind of item in the bags that may be sold.
local function collect()
    entries = {}
    local seen = {}
    for _, bag in ipairs(ns.ownBags()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local location = info and not info.isBound and ItemLocation:CreateFromBagAndSlot(bag, slot)
            if location and C_AuctionHouse.IsSellItemValid(location, false) then
                local commodity = C_AuctionHouse.GetItemCommodityStatus(location) == Enum.ItemCommodityStatus.Commodity
                local kind = commodity and info.itemID or info.hyperlink
                if not seen[kind] then
                    local itemKey = C_AuctionHouse.GetItemKeyFromItem(location)
                    seen[kind] = {kind = kind, id = info.itemID, icon = info.iconFileID, name = info.itemName, quality = info.quality or 1,
                        location = location, commodity = commodity, itemKey = itemKey, key = keyOf(itemKey),
                        level = itemKey.itemLevel > 0 and itemKey.itemLevel or nil,
                        count = math.max(1, C_AuctionHouse.GetAvailablePostCount(location)),
                        vendor = select(11, C_Item.GetItemInfo(info.hyperlink)) or 0}
                    entries[#entries + 1] = seen[kind]
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.quality ~= b.quality then
            return a.quality > b.quality
        end
        return a.name < b.name
    end)
end

-- What the tracked recipes still need. Reagents of several qualities get a line for each.
local function reagents()
    local slots, order = {}, {}
    for _, recraft in ipairs({true, false}) do
        for _, recipe in ipairs(C_TradeSkillUI.GetRecipesTracked(recraft)) do
            for _, slot in ipairs(ProfessionsUtil.GetRecipeSchematic(recipe, recraft).reagentSlotSchematics) do
                local first = slot.reagents[1]
                if slot.required and first and first.itemID then
                    if not slots[first.itemID] then
                        slots[first.itemID] = {need = 0, reagents = slot.reagents}
                        order[#order + 1] = slots[first.itemID]
                    end
                    slots[first.itemID].need = slots[first.itemID].need + slot:GetQuantityRequired(first)
                end
            end
        end
    end
    local list = {}
    for _, slot in ipairs(order) do
        local missing = slot.need - ProfessionsUtil.AccumulateReagentsInPossession(slot.reagents)
        for _, reagent in ipairs(slot.reagents) do
            missing = missing - (bought[reagent.itemID] or 0)
        end
        for _, reagent in ipairs(missing > 0 and slot.reagents or {}) do
            local id = reagent.itemID
            if select(14, C_Item.GetItemInfo(id)) ~= Enum.ItemBind.OnAcquire then
                list[#list + 1] = {id = id, needed = missing}
            end
        end
    end
    return list
end

-- All of them in one search, in the game's own list. Whoever opens one there finds the number filled in.
local function search()
    local keys = {}
    wanted = {}
    for _, entry in ipairs(reagents()) do
        if not wanted[entry.id] then
            keys[#keys + 1] = C_AuctionHouse.MakeItemKey(entry.id)
        end
        wanted[entry.id] = math.max(wanted[entry.id] or 0, entry.needed)
    end
    if #keys == 0 then
        ns.tell("Nothing to buy", "You have all your tracked recipes need.")
        return
    end
    if scan then
        endScan(false)
    end
    AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
    C_AuctionHouse.SearchForItemKeys(keys, PRICE)
end

local function onOpened(_, result)
    local info = wanted[result.itemKey.itemID] and C_AuctionHouse.GetItemKeyInfo(result.itemKey)
    if info and info.isCommodity then
        AuctionHouseFrame:TriggerEvent(AuctionHouseFrameMixin.Event.CommoditiesQuantitySelectionChanged, wanted[result.itemKey.itemID])
    end
end

local function newRow(i)
    local row = CreateFrame("Button", nil, panel.content)
    row:SetSize(LIST - 24, ROW)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
    row.mark = row:CreateTexture(nil, "BACKGROUND")
    row.mark:SetAllPoints()
    row.mark:SetAtlas("auctionhouse-ui-row-select")
    row.over = row:CreateTexture(nil, "BACKGROUND")
    row.over:SetAllPoints()
    row.over:SetAtlas("auctionhouse-ui-row-highlight")
    row.over:Hide()
    row.icon = ns.flatIcon(row, 30)
    ns.gameRim(row.icon, 30)
    row.icon:SetPoint("LEFT", 5, 0)
    row.price = ns.gameText(row)
    row.price:SetPoint("RIGHT", -8, 0)
    row.name = ns.gameText(row)
    row.name:SetPoint("LEFT", 43, 0)
    row.name:SetPoint("RIGHT", row.price, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        choose(row.entry)
    end)
    row:SetScript("OnEnter", function()
        row.over:Show()
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(row.entry.location:GetBagAndSlot())
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        row.over:Hide()
        GameTooltip:Hide()
    end)
    panel.rows[i] = row
    return row
end

local function fillRow(i, entry)
    local row, price = panel.rows[i] or newRow(i), priceOf(entry.id, entry.level)
    row.entry = entry
    row.icon.art:SetTexture(entry.icon)
    row.name:SetText(entry.count > 1 and entry.name .. " x" .. entry.count or entry.name)
    colorName(row.name, entry)
    row.price:SetText(price and money(price) or "")
    row:Show()
end

-- goOn: start anew with what was just sold, or with what now stands in its place.
local function refresh(goOn)
    local kind, place = current and current.kind, 1
    for i, entry in ipairs(entries) do
        place = entry == current and i or place
    end
    local before = current
    collect()
    local same
    for i, entry in ipairs(entries) do
        fillRow(i, entry)
        same = same or entry.kind == kind and entry or nil
    end
    for i = #entries + 1, #panel.rows do
        panel.rows[i]:Hide()
    end
    panel.content:SetSize(LIST - 24, math.max(1, #entries * ROW))
    if goOn then
        choose(same or entries[math.min(place, #entries)])
    elseif same and before then
        -- The same as before in a new list: what you typed and what the search said stays.
        before.location, before.count = same.location, same.count
        for i, entry in ipairs(entries) do
            if entry == same then
                entries[i], panel.rows[i].entry = before, before
                panel.rows[i].mark:Show()
            else
                panel.rows[i].mark:Hide()
            end
        end
        drawCurrent()
    else
        choose(before and entries[math.min(place, #entries)])
    end
end

-- All of it went up: on to the next at once, the bags follow a moment later.
local function goOn()
    for i, entry in ipairs(entries) do
        if entry == current then
            table.remove(entries, i)
            for at, other in ipairs(entries) do
                fillRow(at, other)
            end
            panel.rows[#entries + 1]:Hide()
            choose(entries[math.min(i, #entries)])
            return
        end
    end
end

local function post()
    local price = current and typed()
    if not price or current.busy or not own(current.location) or C_Item.GetItemID(current.location) ~= current.id
        or not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    if doubt(price) and not current.sure and not current.pending then
        current.sure = true
        drawCurrent()
        return
    end
    local hours, count, needs = ns.db.auctionHours, amount(), nil
    if current.commodity then
        needs = C_AuctionHouse[current.pending and "ConfirmPostCommodity" or "PostCommodity"](current.location, hours, count, price)
    else
        needs = C_AuctionHouse[current.pending and "ConfirmPostItem" or "PostItem"](current.location, hours, count, nil, price)
    end
    current.sent = {count = count, price = price}
    -- Before a big update the game wants to be asked twice.
    current.pending = needs and not current.pending or nil
    current.busy = not current.pending
    if current.busy then
        offered = {key = current.key, price = math.floor(price / STEP)}
    end
    drawCurrent()
end

local function newField(label, width, x)
    local edit = CreateFrame("EditBox", nil, panel.sale, "InputBoxTemplate")
    edit:SetSize(width - 6, 24)
    edit:SetPoint("TOPLEFT", x + 6, -262)
    local hint = ns.gameText(panel.sale, "GameFontNormalSmall")
    hint:SetPoint("BOTTOMLEFT", edit, "TOPLEFT", -6, 4)
    hint:SetText(label)
    edit:SetAutoFocus(false)
    edit:SetScript("OnTextChanged", function(_, byHand) -- comes a frame after SetText
        if current and byHand then
            current.edited, current.sure, current.pending = true, nil, nil
        end
        if current then
            drawCurrent()
        end
    end)
    edit:SetScript("OnEscapePressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    return edit
end

local function newOffer(i)
    local line = CreateFrame("Button", nil, panel.sale)
    line:SetHeight(22)
    line:SetPoint("TOPLEFT", 0, -84 - (i - 1) * 23)
    line:SetPoint("TOPRIGHT", 0, -84 - (i - 1) * 23)
    local back = line:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetAtlas(i % 2 == 0 and "auctionhouse-rowstripe-1" or "auctionhouse-rowstripe-2")
    local over = line:CreateTexture(nil, "BORDER")
    over:SetAllPoints()
    over:SetAtlas("auctionhouse-ui-row-highlight")
    over:Hide()
    line:SetScript("OnEnter", function() over:Show() end)
    line:SetScript("OnLeave", function() over:Hide() end)
    line.price = ns.gameText(line)
    line.price:SetPoint("LEFT", 8, 0)
    line.count = ns.gameText(line)
    line.count:SetPoint("RIGHT", -8, 0)
    line:SetScript("OnClick", function()
        current.edited, current.sure, current.pending = true, nil, nil
        setPrice(line.offer.price)
        drawCurrent()
    end)
    panel.offers[i] = line
end

-- A pane with the game's thin rim.
local function pane(left, right)
    local frame = CreateFrame("Frame", nil, panel, "InsetFrameTemplate")
    frame:SetPoint("TOPLEFT", left, 0)
    frame:SetPoint("BOTTOMRIGHT", panel, right and "BOTTOMRIGHT" or "BOTTOMLEFT", right or left + LIST, 0)
    return frame
end

local function build()
    panel = CreateFrame("Frame", "SlideUIAuction", AuctionHouseFrame)
    panel:SetPoint("TOPLEFT", 5, -64)
    panel:SetPoint("BOTTOMRIGHT", -6, 29)
    panel:EnableMouse(true)
    panel:Hide()
    panel.rows, panel.offers = {}, {}

    local bags, sale = pane(0), pane(LIST + 4, 0)
    local title = ns.gameText(bags, "GameFontNormal")
    title:SetPoint("BOTTOMLEFT", bags, "TOPLEFT", 60, 9) -- beside the portrait
    title:SetText("From your bags")
    local scroll = CreateFrame("ScrollFrame", nil, bags, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -5)
    scroll:SetPoint("BOTTOMRIGHT", -24, 5)
    scroll.ScrollBar:SetHideIfUnscrollable(true)
    panel.scroll, panel.content = scroll, CreateFrame("Frame", nil, scroll)
    panel.content:SetSize(LIST - 24, 1)
    scroll:SetScrollChild(panel.content)

    panel.empty = ns.gameText(sale, "GameFontDisable")
    panel.empty:SetPoint("CENTER")
    panel.sale = CreateFrame("Frame", nil, sale)
    panel.sale:SetPoint("TOPLEFT", PAD, -PAD)
    panel.sale:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    panel.icon = ns.flatIcon(panel.sale, 46)
    ns.gameRim(panel.icon, 46)
    panel.icon:SetPoint("TOPLEFT")
    panel.name = ns.gameText(panel.sale, "GameFontHighlightLarge")
    panel.name:SetPoint("TOPLEFT", 58, -5)
    panel.name:SetWidth(320)
    panel.name:SetJustifyH("LEFT")
    panel.have = ns.gameText(panel.sale, "GameFontNormalSmall")
    panel.have:SetPoint("TOPLEFT", 58, -28)
    panel.onSale = ns.gameText(panel.sale, "GameFontNormalSmall")
    panel.onSale:SetPoint("TOPLEFT", 0, -64)
    for i = 1, OFFERS do
        newOffer(i)
    end
    panel.price = newField(COPPER and "Price for each" or "Gold for each", 130, 0)
    panel.count = newField("How many", 70, 144)
    ns.gameButton(panel.sale, "All", 44, 24, function()
        if current then
            current.sure, current.pending = nil, nil
            panel.count:SetText(current.count)
        end
    end):SetPoint("TOPLEFT", 218, -262)
    panel.hours = ns.gameChoice(panel.sale, 100, HOURS, function() return ns.db.auctionHours end, function(value)
        ns.saved.auctionHours = value
        if current then
            drawCurrent()
        end
    end)
    panel.hours:SetPoint("TOPRIGHT", 0, -262)
    panel.gain = ns.gameText(panel.sale, "GameFontHighlight")
    panel.gain:SetPoint("TOPLEFT", 0, -304)
    panel.deposit = ns.gameText(panel.sale, "GameFontDisableSmall")
    panel.deposit:SetPoint("TOPRIGHT", 0, -305)
    panel.note = ns.gameText(panel.sale, "GameFontNormal")
    panel.note:SetPoint("BOTTOM", 0, 48)
    panel.done = ns.gameText(panel.sale, "GameFontDisableSmall")
    panel.done:SetPoint("BOTTOM", 0, 66)
    panel.post = ns.gameButton(panel.sale, "Post", 220, 32, post)
    panel.post:SetPoint("BOTTOM", 0, 6)

    -- Space posts as long as there is something to post, else it is the key it always was.
    panel:EnableKeyboard(true)
    panel:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then
            return
        end
        local ours = key == "SPACE" and ns.db.auctionSpace and current ~= nil and typed() ~= nil
        panel:SetPropagateKeyboardInput(not ours)
        if ours then
            post()
        end
    end)
end

-- The fourth tab. The game counts three and leaves this one alone, so it is lit and dimmed from here.
local function addTab()
    local house = AuctionHouseFrame
    local tab = CreateFrame("Button", "SlideUIAuctionTab", house, "PanelTabButtonTemplate")
    tab:SetPoint("LEFT", house.AuctionsTab, "RIGHT", 3, 0)
    tab:SetText("Quick Sell")
    PanelTemplates_TabResize(tab, 20, nil, 70)
    PanelTemplates_DeselectTab(tab)
    tab:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        house:SetDisplayMode(PAGE)
    end)
    panel.tab = tab
    hooksecurefunc(house, "SetDisplayMode", function(_, mode)
        local ours = mode == PAGE
        if ours == panel:IsShown() then
            return
        end
        panel:SetShown(ours)
        if ours then
            for _, other in ipairs({house.BuyTab, house.SellTab, house.AuctionsTab}) do
                PanelTemplates_DeselectTab(other)
            end
            PanelTemplates_SelectTab(tab)
            house:SetTitle("Quick Sell")
            panel.hours.follow()
            current = nil
            refresh()
        else
            PanelTemplates_DeselectTab(tab)
        end
    end)
end

local function addScanner()
    local bar = AuctionHouseFrame.SearchBar
    scanner = ns.gameButton(bar, "Scan", 92, 22, startScan)
    scanner:SetPoint("LEFT", bar.SearchBox, "RIGHT", 5, 0)
    scanner.bar = scanner:CreateTexture(nil, "OVERLAY")
    scanner.bar:SetColorTexture(1, 0.82, 0)
    scanner.bar:SetHeight(2)
    scanner.bar:SetPoint("BOTTOMLEFT", 4, 3)
    scanner.bar:Hide()
    scanner:SetScript("OnEnter", function()
        GameTooltip:SetOwner(scanner, "ANCHOR_TOP")
        GameTooltip:AddLine(scan and "Click to stop" or "Read all prices")
        GameTooltip:AddLine(scan and "What is read already stays." or ageOfPrices(), 1, 1, 1)
        GameTooltip:Show()
    end)
    scanner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function opened()
    if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
        return
    end
    if ns.db.auctionSell and not panel and not InCombatLockdown() then -- made in a fight it would keep every key to itself
        build()
        addTab()
    end
    if not scanner then
        addScanner()
        hooksecurefunc(AuctionHouseFrame, "SelectBrowseResult", onOpened)
    end
    if panel then
        panel.tab:SetShown(ns.db.auctionSell)
    end
    wanted, bought = {}, {}
    showScan()
    if ns.auctionFind then
        ns.auctionFind:Show()
    end
end

local function start()
    dropLevels()
    TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Item, function(tooltip)
        pays[tooltip] = nil
        if ours(tooltip) then
            pays[tooltip] = false
        end
    end)
    TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.SellPrice, onSellPrice)
    ns.onItemTip(1, onItem)
    for _, search in ipairs({"SendBrowseQuery", "SearchForFavorites"}) do -- the field and the star
        hooksecurefunc(C_AuctionHouse, search, function()
            if scan and not asking then
                endScan(false)
            end
        end)
    end
    -- The button the recipe list on the right had from Auctionator.
    if not C_AddOns.IsAddOnLoaded("Auctionator") then
        local header = ProfessionsRecipeTracker.Header
        local find = ns.gameButton(header, "Search", 68, 22, search)
        find:SetPoint("RIGHT", header, -30, 0)
        find:Hide()
        ns.auctionFind = find
    end
    local amountBought = {}
    hooksecurefunc(C_AuctionHouse, "StartCommoditiesPurchase", function(id, count)
        amountBought = {id = id, count = count}
    end)
    local selling = false -- several of one kind go up one after the other
    local function sold(failed)
        if not (panel and panel:IsShown() and current and current.busy and not selling) then
            return
        end
        local sent = current.sent
        if not failed then -- said beside the button, never on it: you may be posting the next one already
            panel.done:SetText(("%s %s%s for %s"):format(ns.signText("check", 14, true), current.name, sent.count > 1 and " x" .. sent.count or "", money(sent.price)))
            panel.done:SetAlpha(0.2)
            C_Timer.After(0.12, function() panel.done:SetAlpha(1) end)
            if sent.count >= current.count then
                goOn()
                return
            end
        end
        C_Timer.After(0.3, function()
            if current and current.busy and not selling then
                refresh(true)
            end
        end)
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
            "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_KEY_ITEM_INFO_RECEIVED",
            "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_POST_ERROR", "AUCTION_HOUSE_POST_WARNING", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED",
            "COMMODITY_PURCHASE_SUCCEEDED", "AUCTION_MULTISELL_START", "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, first, second)
        if offered and event == "AUCTION_HOUSE_AUCTION_CREATED" then
            book().list[offered.key] = offered.price
            offered = nil
        elseif event == "AUCTION_HOUSE_SHOW_ERROR" or event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_HOUSE_CLOSED" then
            offered = nil
        end
        if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
            onPage(C_AuctionHouse.GetBrowseResults())
        elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
            onPage(first)
        elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
            if scan and scan.pages == 0 then
                endScan(false)
            elseif scan then -- the same page once more
                scan.more = true
                C_Timer.After(1, nextPage)
            end
        elseif event == "AUCTION_HOUSE_SHOW" then
            C_Timer.After(0, opened) -- the game builds its window with the same event
        elseif event == "AUCTION_HOUSE_CLOSED" then
            if scan then
                endScan(false)
            end
            current, selling, looking = nil, false, nil
            wipe(looked)
            if panel then
                panel.done:SetText("")
            end
            if ns.auctionFind then
                ns.auctionFind:Hide()
            end
        elseif event == "PLAYER_REGEN_DISABLED" then
            if panel then
                panel:SetPropagateKeyboardInput(true) -- the last moment for it
            end
        elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
            if amountBought.id then -- comes by mail, so the bags don't tell
                bought[amountBought.id] = (bought[amountBought.id] or 0) + amountBought.count
                amountBought = {}
            end
        elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
            nextPage()
            if panel and panel:IsShown() then
                ask()
            end
        elseif not panel or not panel:IsShown() then
            return
        elseif event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
            ask()
        elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
            onCommodity(first)
        elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
            onListing(first)
        elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
            sold()
        elseif event == "AUCTION_MULTISELL_START" then
            selling = true
        elseif event == "AUCTION_MULTISELL_FAILURE" or event == "AUCTION_MULTISELL_UPDATE" and first == second then
            selling = false
            sold(event == "AUCTION_MULTISELL_FAILURE")
        elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
            if current then
                current.busy, current.pending = nil, nil
                drawCurrent()
            end
        elseif event == "AUCTION_HOUSE_POST_WARNING" then
            C_Timer.After(0, function() -- its button doesn't know of our sale
                if current and current.pending then
                    StaticPopup_Hide("AUCTION_HOUSE_POST_WARNING")
                end
            end)
        elseif event == "BAG_UPDATE_DELAYED" then
            if not (current and current.busy) then
                refresh(false)
            end
        end
    end)
end

local function cut(value)
    return value == 0 and (COPPER and "1 copper" or "1 silver") or ("%d%%"):format(value)
end

local function page(on)
    local kit = ns.kit
    kit.toggle(on, "auctionSell", "Quick Sell", "Adds a tab to the auction house to sell items quickly.")
    kit.toggle(on, "auctionSpace", "Post with the space bar", "Works on the Quick Sell tab.")
    kit.slider(on, "auctionCut", "Undercut by", 0, 10, 1, cut)
    kit.choice(on, "auctionHours", "Auction duration", nil, HOURS)
end

ns.module({key = "auction", name = "Auction house", text = "Faster selling and a search for recipe materials.", default = false, start = start, page = page})
