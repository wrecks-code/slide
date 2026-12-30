-- Somebody with more than one quest: a number before each, the same number on the keyboard takes it, and the goal on the list.
-- covers: Talk QuestSign Everyday
-- server: tele name Slidetest Orgrimmar
Scene(function()
    SlideNS.db.everydayTalk = false -- else it takes them all by itself
    local id, name = 40131, "Sensiria"
    if select(4, GetBuildInfo()) < 20000 then id, name = 4452, "Kravel Koalbeard" end
    server("npc add temp " .. id)
    hand("type /target " .. name)
    till("somebody with quests", 6, function() return UnitName("target") == name end)
    hand("key f")
    till("he talks", 6, function() return GossipFrame:IsVisible() or QuestFrame:IsVisible() end)
    wait(0.7) shot() wait(0.3)
    note("window", GossipFrame:IsVisible() and "gossip" or QuestFrameGreetingPanel:IsVisible() and "greeting" or "one quest")
    if QuestFrameGreetingPanel:IsVisible() then
        local all = {}
        for button in QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do all[#all + 1] = button:GetText() end
        table.sort(all)
        is("the first has its number", (all[1] or ""):find("1.  ", 1, true) ~= nil, true)
    end
    hand("key 1")
    till("the first one opens", 6, function() return QuestFrameDetailPanel:IsVisible() end)
    local quest = GetQuestID()
    wait(0.5) shot() wait(0.3)
    hand("key space")
    till("space takes it", 6, function() return not QuestFrame:IsVisible() or not QuestFrameDetailPanel:IsVisible() end)
    wait(0.7) is("it is in the log", C_QuestLog.IsOnQuest(quest), true)
    C_QuestLog.SetSelectedQuest(quest) C_QuestLog.SetAbandonQuest() C_QuestLog.AbandonQuest() -- for the next time
    CloseQuest() server("npc delete") wait(0.5)
end)
