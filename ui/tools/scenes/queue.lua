-- Queue buttons: without a role the row says so and a click asks for it, afterwards why it doesn't go.
-- covers: Join
-- games: retail
-- server: tele name Slidetest Orgrimmar
-- wait: 6
Scene(function()
    at(0.5, function()
        PVPRoles = GetPVPRoles
        stand("GetPVPRoles", function() return false, false, false end) -- the game takes no role back once there is one
        fake("PVP_ROLE_UPDATE")
        note("can be", UnitGetAvailableRoles("player"))
    end)
    at(1.5, function()
        is("no role: the button joins nothing", SlideUIJoinShuffle:GetAttribute("macrotext"), "")
        SlideUIJoinShuffle:GetScript("PostClick")(SlideUIJoinShuffle)
    end)
    at(2, function() is("it asks", Menu.GetManager():GetOpenMenu() ~= nil, true) shot() end)
    at(3.5, function() Menu.GetManager():CloseMenus() stand("GetPVPRoles", PVPRoles) SetPVPRoles(true, false, false) fake("PVP_ROLE_UPDATE") end)
    at(4.5, function() is("with a role it joins", SlideUIJoinShuffle:GetAttribute("macrotext"):find("ConquestJoinButton") ~= nil, true) end)
end)
