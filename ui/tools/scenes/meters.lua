-- Three damage meters as the setup puts them, and a group beside them: nothing on each other, the icon of a specialization in the row.
-- covers: Windows Frames Raid
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    if not till("three meters, play meter2 before it", 2, function() return DamageMeterSessionWindow3 and DamageMeterSessionWindow3:IsVisible() end) then return end
    SlideUIProfiles.metersWait = {[UnitGUID("player")] = true}
    SlideNS.seatOtherMeters()
    server("bot add 4") wait(5)
    till("a group of five", 20, function() server("bot group") wait(1) return GetNumGroupMembers() == 5 end)
    server("bot here") server("npc add temp " .. FOE.id) wait(1)
    hand("type /target " .. FOE.name) hand("type /startattack")
    till("they fight", 10, InCombatLockdown) server("bot fight") wait(4) shot()
    note("party", SlideNS.rectOf(SlideNS.frameGroups.party.holder))
    for i = 2, 3 do note("meter " .. i, SlideNS.rectOf(_G["DamageMeterSessionWindow" .. i])) end
    for i = 2, 3 do
        for k, block in ipairs(SlideNS.frameGroups.party.blocks) do
            if block.click:IsVisible() then apart("party frame " .. k .. " and meter " .. i, block.click, _G["DamageMeterSessionWindow" .. i]) end
        end
    end
    server("bot stop") finish(15) wait(1) shot()
    server("bot gone") C_PartyInfo.LeaveParty()
    for i = 3, 2, -1 do DamageMeter:HideSessionWindow(_G["DamageMeterSessionWindow" .. i]) end
end)
