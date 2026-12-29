-- A real flight: what the flight map says about a point, and the time below the clock until you land.
-- covers: Flights FlightDataForever FlightData Reminders
-- games: forever
-- server: tele name Slidetest Crossroads
-- say: .cheat taxi on
Scene(function()
    server("npc add temp 3615")
    wait(0.6)
    hand("type /target Devrak")
    for _ = 1, 3 do -- the first time he only teaches you this place
        hand("key f") wait(1.5)
        local options = C_GossipInfo.GetOptions()
        note("options", #options)
        if NumTaxiNodes() > 0 then break end
        if options[1] then C_GossipInfo.SelectOption(options[1].gossipOptionID) wait(1) end
        if NumTaxiNodes() > 0 then break end
        C_GossipInfo.CloseGossip() wait(0.5)
    end
    till("the flight map opens", 8, function() return NumTaxiNodes() > 0 end)
    wait(0.5)
    local at
    for slot = 1, NumTaxiNodes() do
        if TaxiNodeGetType(slot) == "REACHABLE" and TaxiNodeName(slot):find("Orgrimmar") then at = slot end
    end
    note("to", at and TaxiNodeName(at))
    local button = at and (_G["TaxiButton" .. at])
    if not at then return shot() end
    if button and button:GetScript("OnEnter") then button:GetScript("OnEnter")(button) end
    wait(0.4) shot() wait(0.3)
    TakeTaxiNode(at)
    till("in the air", 6, function() return UnitOnTaxi("player") end)
    wait(1) shot() wait(4)
    local flight = SlideNS.flying()
    note("still", flight and flight.left, flight and flight.sure)
    is("a time is known", flight ~= nil and flight.left ~= nil, true)
    shot() wait(0.3)
    server("tele Crossroads") wait(3)
    is("nothing is left over", SlideNS.flying() == nil, true)
    server("cheat taxi off")
end)
