-- Auction prices in item tooltips, and a page of its own in the auction house, Quick Sell: pick something from the bags, look, post.
-- Beside the game's search a button reads all prices. And the search finds what the tracked recipes still need.
-- The game only posts on a click or key press of the player, so every auction is one of those.
local _, ns = ...
local readable = ns.readable
local COPPER = C_AuctionHouse.SupportsCopperValues() == true -- in Forever, else whole silver only
local STEP, CUT = COPPER and 1 or 100, 0.95 -- the auction house keeps five percent
ns.AFTER_CUT = CUT
local USUAL = 27000 -- prices in a full auction house
local LIST, ROW, PAD, OFFERS = 352, 38, 14, 6
local PRICE = {{sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false}}
local HOURS = {{1, "12 h"}, {2, "24 h"}, {3, "48 h"}}
local panel
local entries, current = {}, nil
local wanted, bought = {}, {} -- of the recipes: [item] = how many the last search was for, [item] = how many are in the mail
local scanner -- the button that reads all prices
local strip -- how far that is, along the lower edge of the window
local offer -- a small window below it that offers that
local PAGE = {"MoneyFrameInset"} -- for the game a page like Buy or Sell. What it names is always there, but other addons only make room for a page that has something on it
local offered -- {key =, price =} of the auction the server has not accepted yet
-- While all prices are read: {pages =, since =, more = true when the next page has to be asked for, first = the search is still to come,
-- whole = the list of everything was asked for, at = how far it is read, of = how long it is, aside = you search for something yourself}
local scan
local OLD = 24 -- hours after which prices are worth a new scan
local PAUSE, WAIT, BUDGET = 15 * 60, 8, 6 -- the game gives that list once in so many seconds, it may take this long, and ms of a frame to read it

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

local function soft(words)
    local shade = ns.COLORS.soft
    return ("|cff%02x%02x%02x%s|r"):format(shade[1] * 255, shade[2] * 255, shade[3] * 255, words)
end
ns.softText = soft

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

-- A line with a price, bright and with a tick if nothing brings more.
function ns.tipPrice(tooltip, sign, name, price, best)
    local quiet, text = ns.COLORS[best and "text" or "soft"], ns.COLORS.text
    tooltip:AddDoubleLine(ns.signText(sign, 14) .. "  " .. name, (best and ns.signText("check", 13, true) .. " " or "") .. price, quiet[1], quiet[2], quiet[3], text[1], text[2], text[3])
end

-- each: the price of one, if there are more.
local priced = {} -- [tooltip] = the line with the last price
local function addPrice(tooltip, data, sign, name, price, each, count)
    local sum = each and soft(("%d x %s  ="):format(count, money(each))) .. "  " or ""
    ns.tipPrice(tooltip, sign, name, sum .. money(price), ns.bestWay and ns.bestWay(tooltip, data) == sign)
    priced[tooltip] = tooltip:NumLines()
end

-- Whether a price is the last thing it says, so another one goes right below.
function ns.endsWithPrice(tooltip)
    return priced[tooltip] == tooltip:NumLines()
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
        addPrice(tooltip, data, "vendor", "Vendor", vendor, stack > 1 and each and each * stack == vendor and each or nil, stack)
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
    addPrice(tooltip, data, "auction", "Auction", price * stack, stack > 1 and price or nil, stack)
end

-- Reading all prices. WoW Forever hands out the whole list at once, all of it in a few seconds, but only every quarter of an hour. Else,
-- and where gear has a price for each item level, it is an empty search, page after page. A search of your own ends that one.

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

-- The part of the whole scan that is done, and the seconds left where that is more than a guess. It has up to three legs: the wait for
-- the whole list, page after page if that doesn't come, and the reading of a list that came late. Each goes on where the last one was.
local WAITED = 0.1 -- the share of the wait
local function progress()
    local part, known
    if scan.of then
        part = scan.at / math.max(scan.of, 1)
    elseif scan.first then
        part = scan.whole and math.min((GetTime() - scan.since) / WAIT, 1) * WAITED or 0
    else
        part = scan.allPages and scan.pages / scan.allPages or scan.count / (scan.allPrices or USUAL)
        known = part > 0 and (scan.allPages or scan.allPrices)
    end
    local leg = scan.of and "list" or scan.first and "wait" or "pages"
    if scan.leg ~= leg then
        scan.leg, scan.from, scan.legSince = leg, scan.part or 0, GetTime()
    end
    if leg ~= "wait" then
        part = scan.from + (1 - scan.from) * math.min(part, 0.99)
    end
    scan.part = math.max(scan.part or 0, part)
    local gone = scan.part - scan.from
    known = known and GetTime() - scan.legSince > 2 -- the first page comes at once and would promise far too much
    return scan.part, known and gone > 0 and math.max(1, math.ceil((GetTime() - scan.legSince) * (1 - scan.part) / gone)) or nil
end

local function left(seconds)
    return seconds < 60 and seconds .. " s" or math.ceil(seconds / 60) .. " min"
end

-- "30 h" or "9 days", and whether that is old.
function ns.priceAge(at)
    local hours = (time() - at) / 3600
    return hours < 48 and ("%d h"):format(hours) or ("%d days"):format(hours / 24), hours >= OLD
end

local function isOld()
    local at = book().at
    return not C_AddOns.IsAddOnLoaded("Auctionator") and (at == nil or select(2, ns.priceAge(at))) -- that one scans for itself
end

local function showScan()
    if not scanner then
        return
    end
    scanner.light:SetShown(not scan and isOld())
    if offer and scan then
        offer:Hide()
    end
    local part, seconds
    if scan then
        part, seconds = progress()
    end
    scanner.label:SetText(scan and "Stop" or "Scan")
    if scan then
        strip:Show()
        strip:SetAlpha(1)
        strip.gone = nil
        strip.text:SetText("Reading all prices")
        strip.far:SetText(("%d%%"):format(part * 100) .. (seconds and ", " .. left(seconds) or ""))
        strip.bar:SetWidth(math.max(1, strip:GetWidth() * part))
        strip.bar:Show()
    elseif strip.gone == nil then
        strip:Hide()
    end
end

-- When all prices were read: here, else on the realm that was scanned last, as materials cost the same on all of them.
function ns.pricesRead()
    local at = book().at or 0
    for _, prices in pairs(at == 0 and ns.stock().prices or {}) do
        at = math.max(at, prices.at or 0)
    end
    return at > 0 and at or nil
end

local function ageOfPrices()
    local at = book().at
    return not at and "No prices yet." or time() - at < 3600 and "Prices are fresh." or ("Prices are %s old."):format((ns.priceAge(at)))
end

-- why: what ended it, if it wasn't the end of the list.
local function endScan(done, why)
    local count, took = scan.count, math.max(1, math.floor(GetTime() - scan.since + 0.5))
    done = done and count > 0 -- nothing came: the old prices stay as old as they are
    if done then
        book().at, book().pages = time(), scan.pages > 0 and not scan.of and scan.pages or book().pages
        ns.tell("Auction scan done", ("%s prices in %s, now in your tooltips"):format(BreakUpLargeNumbers(count), left(took)))
        PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE)
    else
        ns.tell("Auction scan stopped", (why and why .. ", " or "") .. (count > 0 and ("%s prices read, they stay"):format(BreakUpLargeNumbers(count))
            or why and "nothing was read yet" or "No prices came, try it again later"))
    end
    scan = nil
    if scanner then -- it says how it went before it goes
        strip.gone = GetTime() + 6
        strip.bar:SetShown(done)
        strip.bar:SetWidth(strip:GetWidth())
        strip.text:SetText(done and ns.signText("check", 13, true) .. " All prices are fresh" or "Stopped, what was read stays")
        strip.far:SetText(done and BreakUpLargeNumbers(count) or "")
    end
    showScan()
    ns.updateCraft()
    if done and scanner then
        ns.finish(scanner, 3)
    end
end

local asking = false
local function nextPage()
    if not scan or scan.of or scan.aside or not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    if scan.first and GetTime() - scan.since >= (scan.whole and WAIT - 0.1 or 0) then
        scan.first, asking = nil, true
        C_AuctionHouse.SendBrowseQuery({searchString = "", sorts = {}, filters = {}, itemClassFilters = {}})
        asking = false
        showScan()
    elseif scan.more then
        scan.more = false
        C_AuctionHouse.RequestMoreBrowseResults()
    end
end

local function onPage(results)
    learn(results)
    if not scan or scan.first or scan.of or scan.aside then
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

-- The whole list, a bit of it in every frame, so the game doesn't stand still.
local reader
local function readOn()
    if not scan or not scan.of then
        reader:Hide()
        return
    end
    local list, seen, ending = book().list, scan.seen, debugprofilestop() + BUDGET
    while scan.at < scan.of and debugprofilestop() < ending do
        for index = scan.at, math.min(scan.at + 99, scan.of - 1) do
            local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, sold, id = C_AuctionHouse.GetReplicateItemInfo(index)
            if id and count > 0 and buyout > 0 and sold ~= 1 then
                local price = math.max(1, math.floor(buyout / count / STEP))
                scan.count = scan.count + (seen[id] and 0 or 1)
                list[id] = seen[id] and math.min(seen[id], price) or price
                seen[id] = list[id]
            end
        end
        scan.at = math.min(scan.at + 100, scan.of)
    end
    if scan.at >= scan.of then
        reader:Hide()
        endScan(true)
    else
        showScan()
    end
end

local function onWhole()
    local count = scan and scan.whole and not scan.of and C_AuctionHouse.GetNumReplicateItems() or 0
    if count > 0 then
        scan.at, scan.of, scan.count, scan.seen = 0, count, 0, {}
        reader = reader or CreateFrame("Frame")
        reader:SetScript("OnUpdate", readOn)
        reader:Show()
    end
end

local function startScan()
    if scan then
        endScan(false, "You stopped it")
    else -- if the auction house is still busy, the first page is asked for as soon as it isn't
        ns.endFinish(scanner)
        local stock = ns.stock()
        scan = {pages = 0, since = GetTime(), count = 0, seen = {}, first = true}
        scan.whole = ns.forever and time() - (stock.wholeAt or 0) >= PAUSE
        expectAll()
        if scan.whole then
            stock.wholeAt = time()
            C_AuctionHouse.ReplicateItems()
            local this = scan
            C_Timer.After(WAIT, function()
                if scan == this then -- not one that was started since
                    nextPage()
                end
            end)
        end
        nextPage()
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
    local broke = deposit and deposit > GetMoney()
    panel.note:SetText(broke and "You can't pay the deposit" or against or "")
    local wait = current.wait and not C_AuctionHouse.IsThrottledMessageSystemReady()
    panel.post:SetEnabled(price ~= nil and not current.busy and not broke and not wait)
    panel.post.label:SetText(current.busy and "Posting" or wait and "One moment" or (current.pending or current.sure) and "Sure? Post" or "Post")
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
    if not current or current.wait or not C_AuctionHouse.IsThrottledMessageSystemReady() then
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
    if not price or not panel.post:IsEnabled() or not own(current.location) or C_Item.GetItemID(current.location) ~= current.id then
        return
    end
    current.wait = not C_AuctionHouse.IsThrottledMessageSystemReady() or nil -- your next press goes before our own questions
    if current.wait then
        drawCurrent()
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
-- Other addons hang their tabs on the same place, some of them late, so ours goes behind the last one.
local heard = {}
local function placeTab()
    local house, tab, last = AuctionHouseFrame, panel.tab, nil
    local _, low, _, high = ns.rectOf(house.AuctionsTab)
    local function look(parent, deeper)
        for _, one in ipairs({parent:GetChildren()}) do
            if one ~= tab and one ~= panel and not one:IsForbidden() and one:IsVisible() then
                local left, bottom, wide, tall = ns.rectOf(one)
                if one:GetObjectType() == "Button" and left and math.abs(bottom + tall - low - high) < 6 and tall < 2 * high then
                    last = math.max(last or 0, left + wide)
                    if not heard[one] then
                        heard[one] = true
                        one:HookScript("OnClick", function() -- some open their page without a word to the auction house
                            if panel:IsShown() and house.displayMode == PAGE then
                                house.displayMode = nil
                                panel:Hide()
                                PanelTemplates_DeselectTab(tab)
                            end
                        end)
                    end
                elseif deeper then
                    look(one)
                end
            end
        end
    end
    look(house, true)
    local left, _, wide = ns.rectOf(house.AuctionsTab)
    local ratio = UIParent:GetEffectiveScale() / house:GetEffectiveScale()
    tab:SetPoint("LEFT", house.AuctionsTab, "RIGHT", math.max(0, (last or 0) - left - wide) * ratio + 3, 0)
end

local function addTab()
    local house = AuctionHouseFrame
    local tab = CreateFrame("Button", "SlideUIAuctionTab", house, "PanelTabButtonTemplate")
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

-- Behind the button, for as long as the prices are old: a gold rim whose light swells and fades.
local function newLight(parent, button)
    local light = CreateFrame("Frame", nil, parent)
    light:SetFrameLevel(button:GetFrameLevel() - 1)
    light:SetAllPoints(button)
    for i, alpha in ipairs({0.9, 0.35, 0.18}) do
        local rim = ns.block(light, "gold", "BACKGROUND")
        rim:SetPoint("TOPLEFT", -2 * i + 1, 2 * i - 1)
        rim:SetPoint("BOTTOMRIGHT", 2 * i - 1, -2 * i + 1)
        rim:SetAlpha(alpha)
    end
    local pulse = light:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.9)
    fade:SetSmoothing("IN_OUT")
    light:SetScript("OnShow", function() pulse:Play() end)
    pulse:Play()
    return light
end

-- Prices that are old or missing: a scan is offered, once a day at most, or it starts by itself if you ticked that. The light around the
-- button stays whatever you click here.
local function newOffer()
    offer = ns.box(CreateFrame("Frame", nil, scanner), "panel", "gold")
    offer:SetSize(320, 132)
    offer:SetPoint("TOP", scanner, "BOTTOM", 0, -14)
    offer:SetFrameStrata("DIALOG")
    offer:EnableMouse(true)
    for i, color in ipairs({"gold", "panel"}) do
        local tip = ns.sign(offer, "play", 30, color)
        ns.setArrow(tip, false, false, true)
        tip:SetDrawLayer("ARTWORK", i)
        tip:SetPoint("CENTER", offer, "TOP", 0, i == 1 and 3 or 0)
    end
    offer.title = ns.text(offer, 15)
    offer.title:SetPoint("TOPLEFT", 16, -13)
    local why = ns.text(offer, 12, "soft")
    why:SetPoint("TOPLEFT", 16, -33)
    why:SetText(ns.forever and "A scan takes a few seconds." or "A scan reads them all, for tooltips and recipes.")
    ns.closeSign(ns.kit.button(offer, "", 24, 24, function() offer:Hide() end)):SetPoint("TOPRIGHT", -8, -8)
    ns.gameButton(offer, "Scan now", 138, 26, startScan):SetPoint("TOPLEFT", 14, -57)
    ns.gameButton(offer, "Don't show again", 146, 26, function()
        ns.saved.auctionOffer = false
        offer:Hide()
    end):SetPoint("TOPRIGHT", -14, -57)
    local always = CreateFrame("CheckButton", nil, offer, "UICheckButtonTemplate")
    always:SetSize(24, 24)
    always:SetPoint("TOPLEFT", 14, -95)
    always:SetHitRectInsets(0, -230, 0, 0)
    always:SetScript("OnClick", function()
        ns.saved.auctionAlone = always:GetChecked() == true
    end)
    local words = ns.text(offer, 13)
    words:SetPoint("LEFT", always, "RIGHT", 5, 0)
    words:SetText("Always do this when they are old")
    offer.always = always
    ns.appear(offer)
end

-- The game searches for your favourites first, so this waits until it may ask.
local function scanAlone(tries)
    if scan or not isOld() or not AuctionHouseFrame:IsShown() then
        return
    end
    startScan()
    if not scan and tries > 0 then
        C_Timer.After(1, function() scanAlone(tries - 1) end)
    end
end

local function offerScan()
    if offer then
        offer:Hide()
    end
    if scan or not isOld() then
        return
    elseif ns.db.auctionAlone then
        C_Timer.After(1, function() scanAlone(10) end)
    elseif ns.db.auctionOffer and time() - (ns.stock().offered or 0) >= OLD * 3600 then
        ns.stock().offered = time()
        if not offer then
            newOffer()
        end
        local at = book().at
        offer.title:SetText(at and ("Your prices are %s old"):format((ns.priceAge(at))) or "No auction prices yet")
        offer.always:SetChecked(false)
        offer:Show()
    end
end

local function addScanner()
    local bar = AuctionHouseFrame.SearchBar
    scanner = ns.gameButton(bar, "Scan", 92, 22, startScan)
    scanner:SetPoint("LEFT", bar.SearchBox, "RIGHT", 5, 0)
    scanner:SetFrameLevel(bar:GetFrameLevel() + 3)
    scanner.light = newLight(bar, scanner)
    -- In the empty lower edge of the window, beside your money.
    strip = CreateFrame("Frame", "SlideUIAuctionScan", AuctionHouseFrame)
    strip:SetPoint("BOTTOMLEFT", 190, 6)
    strip:SetPoint("BOTTOMRIGHT", -30, 6)
    strip:SetHeight(18)
    strip:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 20)
    strip.bar = strip:CreateTexture(nil, "ARTWORK")
    strip.bar:SetColorTexture(1, 0.82, 0)
    strip.bar:SetHeight(2)
    strip.bar:SetPoint("BOTTOMLEFT")
    strip.text = ns.text(strip, 12)
    strip.text:SetPoint("LEFT", 0, 1)
    strip.far = ns.text(strip, 12)
    strip.far:SetPoint("RIGHT", 0, 1)
    strip:Hide()
    strip:SetScript("OnUpdate", function()
        if scan and scan.first and not scan.of then
            showScan()
        elseif strip.gone and GetTime() > strip.gone then
            local alpha = 1 - (GetTime() - strip.gone) / 0.4
            strip:SetAlpha(math.max(alpha, 0))
            if alpha <= 0 then
                strip.gone = nil
                strip:Hide()
            end
        end
    end)
    scanner:SetScript("OnEnter", function()
        GameTooltip:SetOwner(scanner, "ANCHOR_TOP")
        GameTooltip:AddLine(scan and "Click to stop" or "Read all prices")
        GameTooltip:AddLine(scan and "What is read already stays." or ageOfPrices(), 1, 1, 1)
        if scan and not scan.whole then
            GameTooltip:AddLine("A search of your own ends it too.", 1, 1, 1)
        end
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
        for _, seconds in ipairs({0, 0.3, 1}) do
            C_Timer.After(seconds, placeTab)
        end
    end
    wanted, bought = {}, {}
    showScan()
    offerScan()
    if ns.auctionFind then
        ns.auctionFind:Show()
    end
end

local function start()
    dropLevels()
    EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", ns.watchRecipes)
    TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Item, function(tooltip)
        pays[tooltip], priced[tooltip] = nil, nil
        if ours(tooltip) then
            pays[tooltip] = false
        end
    end)
    TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.SellPrice, onSellPrice)
    ns.onItemTip(1, onItem)
    for _, search in ipairs({"SendBrowseQuery", "SearchForFavorites"}) do -- the field and the star
        hooksecurefunc(C_AuctionHouse, search, function()
            if offer and not asking and search == "SendBrowseQuery" then
                offer:Hide() -- you have something else to do
            end
            if scan and not asking then
                if scan.whole and not scan.aside then
                    scan.aside = true -- the whole list comes all the same
                    C_Timer.After(60, function()
                        if scan and scan.aside and not scan.of then
                            endScan(false)
                        end
                    end)
                elseif not scan.aside then
                    endScan(false, "You searched for something")
                end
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
            "COMMODITY_PURCHASE_SUCCEEDED", "REPLICATE_ITEM_LIST_UPDATE", "AUCTION_MULTISELL_START", "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE", "PLAYER_MONEY"}) do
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
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            onWhole()
        elseif event == "PLAYER_MONEY" then
            if panel and panel:IsVisible() then
                drawCurrent()
            end
        elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
            if scan and scan.pages == 0 and not scan.whole then
                endScan(false)
            elseif scan then -- the same page once more
                scan.first, scan.more = scan.pages == 0, true
                C_Timer.After(1, nextPage)
            end
        elseif event == "AUCTION_HOUSE_SHOW" then
            C_Timer.After(0, opened) -- the game builds its window with the same event
        elseif event == "AUCTION_HOUSE_CLOSED" then
            if scan and not scan.of then
                endScan(false, "You left")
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
                if current and current.wait then
                    drawCurrent()
                end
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
    kit.heading(on, "Prices elsewhere")
    kit.toggle(on, "auctionCraft", "Prices of a recipe", "What the materials cost and what it sells for, in the profession window.", ns.updateCraft)
    kit.toggle(on, "auctionOffer", "Offer a scan", "When your prices are over a day old, once a day at most.")
    kit.toggle(on, "auctionAlone", "Scan by itself", "When you open the auction house and your prices are that old.")
end

ns.module({key = "auction", name = "Auction house", text = "Faster selling and a search for recipe materials.", default = false, start = start, page = page})
