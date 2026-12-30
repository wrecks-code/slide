-- The auction house with real offers in it: the scan to its end, what a tooltip says afterwards, and one sale with Quick Sell.
-- covers: Auction Bags
-- server: tele name Slidetest Crossroads
-- server: ahbot status
-- say: .additem 2589 20
-- say: .additem 2592 20
-- say: .modify money 100000
Scene(function()
    local ns = SlideNS
    ns.stock().prices, ns.stock().wholeAt, ns.stock().offered = {}, nil, nil
    server("npc add temp 8673")
    hand("type /target Auctioneer Thathung")
    hand("key f")
    till("the auction house opens", 8, function() return AuctionHouseFrame and AuctionHouseFrame:IsVisible() end)
    wait(1.5)
    GameTooltip_SetDefaultAnchor(GameTooltip, UIParent) GameTooltip:SetText("Over the open bags") GameTooltip:Show()
    if SlideUIBags and SlideUIBags:IsVisible() then apart("tooltip and open bags", GameTooltip, SlideUIBags) end
    if SlideUIBags and SlideUIBags.folds then -- the row of the single bags, and still there the next time
        SlideUIBags.folds:Click() wait(0.5) ToggleAllBags() wait(0.5) ToggleAllBags() wait(0.5)
        is("the row of the bags is still open", SlideUIBags.strip:IsVisible(), true)
    end
    shot() GameTooltip:Hide()
    local scan
    for _, one in ipairs({AuctionHouseFrame.SearchBar:GetChildren()}) do
        if one.label and one.label:GetText() == "Scan" then scan = one end
    end
    local function prices()
        local count = 0
        for _, realm in pairs(ns.stock().prices) do
            for _ in pairs(realm.list) do count = count + 1 end
        end
        return count
    end
    for round = 1, ns.forever and 2 or 1 do -- the whole list at once first, page by page after that
        local began, last, back, says, ran = GetTime(), 0, 0, {}, false
        local looks = C_Timer.NewTicker(0.02, function()
            local text = SlideUIAuctionScan.gone and "Scan" or SlideUIAuctionScan.far:GetText() or "Scan"
            local part = tonumber(text:match("^(%d+)%%")) or last
            ran = ran or text ~= "Scan"
            if text ~= "Scan" and part < last then back = back + 1 end
            if #says < 12 and says[#says] ~= text then says[#says + 1] = text end
            last = part
        end)
        scan:Click() wait(0.5) shot()
        local half = false
        while scan.label:GetText() ~= "Scan" and GetTime() - began < 75 do
            if last >= 50 and not half then half = true shot() end
            wait(0.1)
        end
        looks:Cancel()
        is("scan " .. round .. " runs", ran, true)
        is("scan " .. round .. " ends by itself", scan.label:GetText(), "Scan")
        is("scan " .. round .. " never jumps back", back, 0)
        note("scan " .. round, ("%.0f s"):format(GetTime() - began), prices() .. " prices", table.concat(says, " / "))
        wait(1) shot()
    end
    is("there are prices", prices() > 500, true)
    -- Away in the middle of it: said, nothing breaks, and the next one runs.
    scan:Click() wait(0.3) shot() C_AuctionHouse.CloseAuctionHouse() wait(1.5) shot()
    is("closed", AuctionHouseFrame:IsVisible(), false)
    hand("key f")
    till("open again", 8, function() return AuctionHouseFrame:IsVisible() end) wait(1)
    is("the scan can start again", scan.label:GetText(), "Scan")
    note("Linen Cloth costs", ns.priceOf(2589))
    SlideUIAuctionTab:Click() wait(1.5)
    SlideUIAuction.rows[1]:Click() wait(1.5) shot()
    if SlideUIAuction.price:GetText() == "" then -- nobody sells it, so you say
        SlideUIAuction.price:SetText("0.05") wait(0.5) shot()
    end
    local created = false
    local events = CreateFrame("Frame")
    events:RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED")
    events:RegisterEvent("AUCTION_HOUSE_SHOW_ERROR")
    events:RegisterEvent("AUCTION_HOUSE_POST_ERROR")
    events:SetScript("OnEvent", function(_, event, what)
        if event == "AUCTION_HOUSE_AUCTION_CREATED" then created = true else note(event, what) end
    end)
    till("the server takes questions again", 60, C_AuctionHouse.IsThrottledMessageSystemReady) -- so many a minute, and the scans took them
    note("the auction house is ready", C_AuctionHouse.IsThrottledMessageSystemReady(), "the button says", SlideUIAuction.post.label:GetText(), SlideUIAuction.note:GetText())
    hand("key space") wait(1) shot()
    note("ready", C_AuctionHouse.IsThrottledMessageSystemReady(), SlideUIAuction.post.label:GetText(), SlideUIAuction.note:GetText())
    if not created then hand("key space") end -- a price that looks wrong wants a second yes
    till("something is up for sale", 6, function() return created end)
    shot()
end)
