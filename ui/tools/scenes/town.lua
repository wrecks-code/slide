-- A merchant and the auction house, each beside the bags.
-- covers: Bags Auction Needs Windows
-- server: tele name Slidetest Crossroads
-- say: .additem 2589 20
-- say: .additem 2592 20
-- say: .additem 774 5
-- after: .npc add temp 3313
-- after: /target Trak'gen
-- after: key f
-- after: pause 4
-- after: key Escape
-- after: .npc add temp 8673
-- after: /target Auctioneer Thathung
-- after: key f
-- last: 26
Scene(function()
    local function when(frame, what)
        local seen
        C_Timer.NewTicker(0.5, function()
            local window = _G[frame]
            if not seen and window and window:IsVisible() then
                seen = true
                is(what, true, true)
                C_Timer.After(1.5, shot)
            end
        end)
        at(25, function() if not seen then is(what, false, true) end end)
    end
    when("MerchantFrame", "the merchant opens")
    when("AuctionHouseFrame", "the auction house opens")
end)
