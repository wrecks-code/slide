-- The level in the corner of the class icon, short and long, and who is too far above you to have one.
-- covers: Forever Units Frames
-- games: forever
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local function look(id, name)
        server("npc add temp " .. id)
        wait(0.6)
        hand("type /target " .. name)
        till(name, 6, function() return UnitName("target") == name end)
        note(name, UnitLevel("target"), UnitClassification("target"), SlideNS.levelText("target"))
        wait(0.4) shot() wait(0.3)
        server("npc delete") wait(0.3)
    end
    look(3098, "Mottled Boar")
    look(5822, "Felweaver Scornn")
    look(1748, "Highlord Bolvar Fordragon")
end)
