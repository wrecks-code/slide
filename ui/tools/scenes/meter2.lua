-- Opens a second and a third damage meter. The game has to build them itself with a reload, so they are looked at in meters, played next.
-- covers: Windows
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    SetCVar("damageMeterEnabled", 1) C_DamageMeter.ResetAllCombatSessions() wait(1) -- what the game hides breaks a window an addon opens
    for i = 2, 3 do
        if not (_G["DamageMeterSessionWindow" .. i] and _G["DamageMeterSessionWindow" .. i]:IsVisible()) then DamageMeter:ShowNewSecondarySessionWindow() wait(0.5) end
    end
    is("three meters", DamageMeterSessionWindow2:IsVisible() and DamageMeterSessionWindow3:IsVisible(), true)
end)
