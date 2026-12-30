-- The arena on the website: the hunter of dressed.lua in the middle of a fight, seen from far enough away. WALK=4 TURN=1 film.sh takes the pictures.
-- Without the pet: with one the test server never lets him into an arena.
-- games: retail
-- server: tele name Slidetest Nagrand
CAMERA = {away = 16, up = 0.055}
Scene(function()
    SetCVar("cameraDistanceMaxZoomFactor", 2.6) SetCVar("cameraSmoothStyle", 0)
    SlideNS.saved.cursorWhen = "never"
    SlideNS.setOn("pet", false) SlideNS.apply()
    battleground({"horde 65", "horde 259"}, {"alliance 105", "alliance 64", "alliance 71"}, "Arena", function()
        SetBinding("W", "MOVEFORWARD") SetBinding("RIGHT", "TURNRIGHT") -- the stage took them away
        while C_PvP.GetActiveMatchState() ~= Enum.PvPMatchState.Engaged do wait(0.1) end
        note("into the fight") -- film.sh walks out of the gate now
        wait(7) bare() -- from here on without a word, it would be seen on the picture
        ResetView(2) SetView(2) SetView(2) wait(1.2) -- it glides there
        CameraZoomOut(CAMERA.away)
        MoveViewUpStart(CAMERA.up) wait(0.5) MoveViewUpStop()
        for _ = 1, 60 do
            wait(1)
            if C_PvP.IsMatchComplete() then break end
        end
    end)
end)
