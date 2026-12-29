-- Chat: say, a channel, a whisper and loot for real, guild and an invitation as if other people had sent them.
-- covers: Chat Clicks Everyday
-- after: /say the rare is at 42, 16
-- after: /1 LFM RFC need tank
-- after: /w Slidetest hi, inv pls
-- after: .additem 2589 2
Scene(function()
    at(10, function()
        fake("CHAT_MSG_GUILD", "anyone for Deadmines?", "Tessa-Slide", "", "", "Tessa-Slide", "", 0, 0, "", 0, 4242, nil, 0, false, false, false, false)
        shot()
    end)
    at(12, function() fake("PARTY_INVITE_REQUEST", "Morrak", false, false, false, false, false, false, "Player-1-00000099", false) end)
    at(13.5, function() is("the invitation is there", StaticPopup_Visible("PARTY_INVITE") ~= nil, true) shot() end)
end)
