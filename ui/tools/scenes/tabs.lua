-- The tabs of the chat: the game opens one for a whisper first, then party and guild write. The whisper stands behind them all the same.
-- covers: Chat
Scene(function()
    local function write(event, text, who)
        fake(event, text, who, "", "", who, "", 0, 0, "", 0, 4242, nil, 0, false, false, false, false)
    end
    SlideNS.saved.chatTabs = true -- not only under the mouse
    at(2, function() FCF_OpenTemporaryWindow("WHISPER", "Morrak", ChatFrame1, false) end)
    at(5, function()
        write("CHAT_MSG_PARTY", "omw", "Morrak-Slide")
        write("CHAT_MSG_GUILD", "anyone for Deadmines?", "Tessa-Slide")
    end)
    at(7, function()
        local tabs = {}
        for id = 1, NUM_CHAT_WINDOWS + 5 do
            local frame, tab = _G["ChatFrame" .. id], _G["ChatFrame" .. id .. "Tab"]
            local left = tab and tab:IsVisible() and tab:GetLeft()
            if left and left >= 0 then
                tabs[#tabs + 1] = {left, frame.isTemporary and "Whisper" or GetChatWindowInfo(id)}
            end
        end
        table.sort(tabs, function(a, b) return a[1] < b[1] end)
        for i, one in ipairs(tabs) do tabs[i] = one[2] end
        note("tabs", unpack(tabs))
        is("the whisper is the last", tabs[#tabs], "Whisper")
        is("party before guild", tContains(tabs, "Party") and tContains(tabs, "Guild") and tIndexOf(tabs, "Party") < tIndexOf(tabs, "Guild"), true)
        shot()
    end)
end)
