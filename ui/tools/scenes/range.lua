-- Items that stand in for a spell without a range: the game has to know them and to answer for an enemy, near and far.
-- covers: Calls ClassCalls
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    server("npc add temp " .. FOE.id) wait(1)
    hand("type /target " .. FOE.name)
    till("somebody to measure", 5, function() return UnitExists("target") end)
    for yards, item in pairs({[6] = 37727, [8] = 35943, [10] = 9606}) do
        C_Item.RequestLoadItemDataByID(item)
        till(yards .. " yards: near enough", 5, function() return C_Item.IsItemInRange(item, "target") == true end)
    end
    server("die")
end)
