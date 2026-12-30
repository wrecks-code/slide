-- Killed by somebody, then Recap in the question: what killed you, in the game's window.
-- covers: Asks Windows Everyday
-- server: tele name Slidetest Crossroads
MayDie = true
Scene(function()
    server("bot add 6 alliance") wait(6)
    if not UnitIsPVP("player") then hand("type /pvp") end
    server("bot fight")
    till("they fight", 15, function() return InCombatLockdown() or UnitIsDead("player") end)
    for _ = 1, 6 do if not UnitIsDead("player") then server("modify hp 1") wait(2) end end -- healing comes in between
    if not till("dead", 25, function() return UnitIsDead("player") end) then return end
    local dialog
    till("the game asks", 5, function() dialog = StaticPopup_FindVisible("DEATH") return dialog ~= nil end) wait(0.5) shot()
    local band
    for _, one in ipairs(SlideNS.bands) do if one.owner == dialog then band = one end end
    note("recap events", C_DeathRecap.HasRecapEvents())
    for _, answer in ipairs(band and band.answers or {}) do
        if answer.word:IsShown() and answer.word:GetText() == "Recap" then
            local scale = answer.word:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local x, y = answer.word:GetCenter()
            hand(("click %.0f %.0f"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440))
        end
    end
    till("the recap is open", 4, function() return DeathRecapFrame and DeathRecapFrame:IsVisible() end)
    hand("move 900 2") wait(0.5) shot()
    is("the question is still there", dialog:IsVisible() and band:IsVisible(), true)
    if DeathRecapFrame then
        note("recap at", DeathRecapFrame:GetRect()) note("strata", DeathRecapFrame:GetFrameStrata(), DeathRecapFrame:GetFrameLevel(), "band", band:GetFrameStrata(), band:GetFrameLevel())
        apart("the recap and the question", DeathRecapFrame, band)
        hand("key Escape") wait(0.5)
        note("escape closes it", not DeathRecapFrame:IsVisible())
        DeathRecapFrame:Hide()
    end
    server("bot stop") StaticPopup_Hide("DEATH")
    local soon = StaticPopup_Show("AREA_SPIRIT_HEAL") -- as in a battleground
    if soon then soon.timeleft = 23 wait(0.6) shot() StaticPopup_Hide("AREA_SPIRIT_HEAL") end
    server("bot gone") server("revive") wait(1)
end)
