-- Full bags: the bag says so, and the open window deletes what is worth the least.
-- covers: Bags Everyday
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local pack, AXE, FANG = MainMenuBarBackpackButton, 37, 7073 -- a white axe, and a grey fang that comes in stacks
    local function spot(frame)
        local x, y = frame:GetCenter()
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return ("%d %d"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440)
    end
    local free = C_Container.CalculateTotalNumberOfFreeBagSlots
    local room, had = free(), C_Item.GetItemCount(AXE)
    if room == 0 then server("additem " .. AXE .. " -1") server("additem 4865 -5") wait(2) room, had = free(), C_Item.GetItemCount(AXE) end
    note("free", room)
    shot()
    if room > 5 then
        is("room enough: no warning", pack.mark:IsShown(), false)
        server("additem " .. AXE .. " " .. room - 5)
        till("five left: it warns", 8, function() return free() == 5 and pack.mark:IsShown() end)
        is("with the number", pack.mark.label:GetText(), "5")
        wait(0.5) shot()
        room = free()
    end
    server("additem " .. FANG .. " 1")
    if room > 1 then server("additem " .. AXE .. " " .. room - 1) end
    wait(2)
    if free() > 0 then server("additem " .. AXE .. " " .. free()) end -- the fang lay on others
    till("the bags are full", 10, function() return free() == 0 end)
    wait(1.5)
    is("the bag stays in sight", BagsBar:GetAlpha(), 1)
    is("and warns", pack.mark:IsShown() and pack.mark.label:GetText(), "!")
    shot()
    hand("move " .. spot(pack)) wait(1) shot()
    ToggleAllBags() wait(1)
    local offer = SlideUIBags.offer
    is("something can go", offer:IsShown(), true)
    note("the first", offer.name:GetText(), offer.one and offer.one.info.quality)
    shot()
    for _ = 1, 2 do
        local item, white = offer.one.info.itemID, offer.one.info.quality > 0
        local before = C_Item.GetItemCount(item)
        hand("click " .. spot(offer.sell)) wait(0.8)
        if white then
            is("white: it asks", offer.sell.label:GetText(), "Sure?")
            is("and nothing is gone", C_Item.GetItemCount(item), before)
            shot()
            hand("click " .. spot(offer.sell))
        end
        till("gone: " .. item, 5, function() return C_Item.GetItemCount(item) < before end)
        local before = free()
        till("the next one stands there", 5, function() return offer:IsShown() and offer.one ~= nil end)
        note("next", offer.name:GetText(), "free", before)
        wait(0.6)
    end
    shot()
    ToggleAllBags() wait(0.5) ToggleAllBags() wait(0.5)
    is("closed and open again: gone", offer:IsShown(), false)
    ToggleAllBags()
    server("additem " .. AXE .. " -" .. C_Item.GetItemCount(AXE) - had)
    till("room again", 8, function() return free() > 0 end)
    hand("move 1280 700") wait(1.5) shot()
end)
