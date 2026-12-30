-- The open world on the website: the hunter of dressed.lua with a pet against a windroc in Nagrand, quests, a queue, buffs. film.sh takes the pictures.
-- games: retail
-- server: tele name Slidetest Nagrand
Scene(function()
    SetCVar("cameraDistanceMaxZoomFactor", 2.6) SetCVar("cameraSmoothStyle", 0)
    SlideNS.saved.cursorWhen = "never" SlideNS.apply()
    for _, id in ipairs({9854, 9857, 9789}) do server("quest add " .. id) wait(0.3) end
    if not UnitExists("pet") then
        server("npc add temp 17131") wait(1)
        hand("type /target Talbuk Thorngrazer") hand("type .pet create") wait(1.5)
    end
    note("pet", UnitExists("pet") and UnitName("pet"))
    if GetBattlefieldStatus(1) == "none" then server("bot queue 30") wait(1) end
    hand("type /cleartarget")
    for _, id in ipairs({21562, 1459, 1126, 6673, 381748, 462854}) do server("aura " .. id) wait(0.3) end -- what a group gives
    server("npc add temp 17129") wait(0.5)
    server("go offset -15 0 2") wait(3) -- he looks where he looked, at the trees
    ResetView(2) SetView(2) SetView(2) wait(1.6) -- it glides there
    CameraZoomOut(14)
    MoveViewUpStart(0.012) wait(0.5) MoveViewUpStop()
    hand("type /target Greater Windroc") hand("type /petattack") hand("type /startattack")
    note("into the fight")
    wait(1.5) bare()
    for _ = 1, 45 do wait(1) end
end)
