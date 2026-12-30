-- The search for herbs goes out with a death, and a reminder says so. And a summon waits for your answer.
-- covers: Needs Everyday Asks
-- games: forever
-- server: tele name Slidetest ValleyOfTrials
MayDie = true
Scene(function()
    local function says(frame)
        for _, one in ipairs({frame:GetRegions()}) do
            if one:IsObjectType("FontString") and one:IsVisible() and one:GetText() == "Search" then return true end
        end
        for _, one in ipairs({frame:GetChildren()}) do
            if one:IsVisible() and says(one) then return true end
        end
        return false
    end
    local function reminder() return says(SlideNS.elementFrame("needs")) end
    local function kinds()
        local list = {}
        for i = 1, C_Minimap.GetNumTrackingTypes() do
            local one = C_Minimap.GetTrackingInfo(i)
            list[#list + 1] = ("%s/%s/%s/%s"):format(one.name, one.type, tostring(one.active), tostring(one.spellID))
        end
        return table.concat(list, ", ")
    end
    StaticPopup_Hide("CONFIRM_SUMMON") -- left over from before: while something is asked no reminder shows
    hand("type /target " .. UnitName("player")) wait(0.5)
    server("learn 2383") wait(1.5)
    note("known, not on", kinds())
    till("it reminds", 4, reminder) shot()
    hand("type /cast " .. C_Spell.GetSpellName(2383)) wait(2)
    note("on", kinds())
    till("quiet while it searches", 4, function() return not reminder() end) shot()
    server("die") till("dead", 5, function() return UnitIsDeadOrGhost("player") end) wait(1)
    server("revive") till("alive", 6, function() return not UnitIsDeadOrGhost("player") end) wait(1.5)
    note("after the death", kinds())
    till("it reminds again", 4, reminder) shot()
    server("bot add 1") wait(4)
    local asked = 0
    if till("somebody summons you", 20, function()
        if GetTime() - asked > 5 then asked = GetTime() server("bot group") server("bot summon") end
        return StaticPopup_Visible("CONFIRM_SUMMON") ~= nil
    end) then
        wait(2) shot() wait(0.6) -- the picture is only taken with the next frame
        is("it waits for you", StaticPopup_Visible("CONFIRM_SUMMON") ~= nil, true)
        StaticPopup_Hide("CONFIRM_SUMMON")
    end
    hand("type /target " .. UnitName("player")) wait(0.5)
    server("unlearn 2383") wait(2)
    server("bot gone") wait(1)
end)
