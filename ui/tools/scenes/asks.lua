-- The game's questions as a band: invitation, one of the game's own, two at once, one with a word to type, a ready check. Death
-- is in dead.lua, the queue in arena.lua and battle.lua.
-- covers: Asks
-- server: tele name Slidetest Crossroads
Scene(function()
    stand("GetCorpseRecoveryDelay", function() return 0 end)
    StaticPopupDialogs.SLIDE_ONE = {text = "Abandon \"The Hunt\"?", button1 = YES, button2 = NO, timeout = 0, whileDead = 1}
    StaticPopupDialogs.SLIDE_LONG = {text = ("This takes all of your talents back and costs a lot of gold. "):rep(3), button1 = "Take them back", button2 = NO, timeout = 60, showAlert = 1, closeButton = 1}
    StaticPopupDialogs.SLIDE_TYPE = {text = "Type the word", button1 = YES, button2 = NO, hasEditBox = 1, timeout = 0}
    alone()
    server("bot add 1") wait(5)
    local asked = 0
    if till("the invitation is there", 15, function()
        if GetTime() - asked > 4 then asked = GetTime() server("bot invite") end
        return StaticPopup_Visible("PARTY_INVITE") ~= nil
    end) then
        wait(0.6) shot() wait(0.6)
        press("invitation", select(2, StaticPopup_Visible("PARTY_INVITE")), "Decline")
    end
    local dialog = StaticPopup_Show("SLIDE_ONE")
    wait(0.6) shot() wait(0.6)
    press("one of the game's", dialog, YES)
    dialog = StaticPopup_Show("SLIDE_LONG")
    StaticPopup_Show("SLIDE_ONE")
    wait(0.6) shot() wait(0.6)
    StaticPopup_Hide("SLIDE_ONE")
    press("a long one", dialog, NO)
    dialog = StaticPopup_Show("SLIDE_TYPE")
    wait(0.6) shot() wait(0.6)
    press("a word to type", dialog, NO)
    if ReadyCheckListenerFrame then
        ReadyCheckFrame:Show()
        ReadyCheckListenerFrame:Show()
        wait(0.6) shot() wait(0.6)
        ReadyCheckFrame:Hide()
    end
    server("bot gone") wait(1)
end)
