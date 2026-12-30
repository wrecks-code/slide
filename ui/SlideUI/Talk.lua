-- Talking to somebody without the mouse: the number of an option chooses it, space goes on. Not in fights, where the game
-- lets no addon keep a key to itself. What needs no answer of yours goes by itself.
local _, ns = ...
local readable = ns.readable

local function gossip(number)
    local data = GossipFrame.GreetingPanel.ScrollBox:GetDataProvider()
    local found = data and data:FindElementDataByPredicate(function(one) return one.index == number end)
    if not found then
        return false
    end
    if found.buttonType == GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST then
        C_GossipInfo.SelectAvailableQuest(found.info.questID)
    elseif found.buttonType == GOSSIP_BUTTON_TYPE_ACTIVE_QUEST then
        C_GossipInfo.SelectActiveQuest(found.info.questID)
    else
        C_GossipInfo.SelectOptionByIndex(found.info.orderIndex or 0)
    end
    return true
end

-- The quests of somebody who has nothing else to say, from top to bottom.
local function quests()
    local list = {}
    for button in QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do
        list[#list + 1] = button
    end
    table.sort(list, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
    return list
end

local function press(button)
    if button and button:IsVisible() and button:IsEnabled() then
        button:Click()
        return true
    end
    return false
end

-- number: 0 for space. Whether the key was of use.
local function answer(number)
    if GossipFrame:IsShown() then
        return gossip(math.max(number, 1))
    elseif QuestFrameGreetingPanel:IsVisible() then
        return press(quests()[math.max(number, 1)])
    elseif QuestFrameRewardPanel:IsVisible() then
        local choices = GetNumQuestChoices()
        if number > 0 and choices > 1 then
            return number <= choices and press(_G["QuestInfoRewardsFrameQuestInfoItem" .. number])
        end
        return number <= 1 and press(QuestFrameCompleteQuestButton)
    elseif number <= 1 then
        return press(QuestFrameAcceptButton) or press(QuestFrameCompleteButton)
    end
    return false
end

local function numberOf(key)
    if key == "SPACE" then
        return 0
    end
    return tonumber(key:match("^NUMPAD([1-9])$") or key:match("^([1-9])$"))
end

-- The number before each option, or nobody would know.
local function label(button, index)
    local text = index < 10 and button:GetText()
    if text then
        button:SetText(index .. ".  " .. text)
        if button.Resize then
            button:Resize()
        end
    end
end

-- Two pages that lead to each other would never end.
local AGAIN, asked = 2, {}
local function first(key)
    local before = asked[key]
    asked[key] = GetTime()
    return not before or GetTime() - before > AGAIN
end

-- In a raid the only answer often starts the fight.
local function onlyAnswer()
    local options = C_GossipInfo.GetOptions()
    local one = options[1]
    if #options ~= 1 or C_GossipInfo.GetNumAvailableQuests() + C_GossipInfo.GetNumActiveQuests() > 0 or select(2, IsInInstance()) == "raid" then
        return
    end
    local key = readable(one.gossipOptionID) or readable(one.name)
    local byGame = one.selectOptionWhenOnlyOption and not C_GossipInfo.ForceGossip()
    if key and not byGame and readable(one.status) == Enum.GossipOptionStatus.Available and first(key) then
        C_GossipInfo.SelectOptionByIndex(one.orderIndex)
    end
end

local function gossipQuest()
    for _, quest in ipairs(C_GossipInfo.GetActiveQuests()) do
        if quest.isComplete and first("give" .. quest.questID) then
            return C_GossipInfo.SelectActiveQuest(quest.questID)
        end
    end
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests()) do
        if not quest.isIgnored and first("take" .. quest.questID) then
            return C_GossipInfo.SelectAvailableQuest(quest.questID)
        end
    end
end

local function greetingQuest()
    for i = 1, GetNumActiveQuests() do
        local title, complete = GetActiveTitle(i)
        if complete and first("give" .. title) then
            return SelectActiveQuest(i)
        end
    end
    for i = 1, GetNumAvailableQuests() do
        if first("take" .. GetAvailableTitle(i)) then
            return SelectAvailableQuest(i)
        end
    end
end

-- Gold, currencies and things you may want for something else are only handed over by you.
local function costs()
    if GetQuestMoneyToGet() > 0 or GetNumQuestCurrencies() > 0 then
        return true
    end
    for i = 1, GetNumQuestItems() do
        local item = select(6, GetQuestItemInfo("required", i))
        if not item or select(6, C_Item.GetItemInfoInstant(item)) ~= Enum.ItemClass.Questitem then
            return true
        end
    end
    return false
end

local QUESTS = {
    QUEST_DETAIL = function() press(QuestFrameAcceptButton) end,
    QUEST_PROGRESS = function()
        if not costs() then
            press(QuestFrameCompleteButton)
        end
    end,
    QUEST_COMPLETE = function()
        if GetNumQuestChoices() < 2 and GetQuestMoneyToGet() == 0 then
            press(QuestFrameCompleteQuestButton)
        end
    end,
    QUEST_GREETING = greetingQuest,
    GOSSIP_SHOW = gossipQuest,
}

local function goOn()
    local events = CreateFrame("Frame")
    for event in pairs(QUESTS) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if IsModifierKeyDown() then
            return
        end
        C_Timer.After(0, function() -- the game fills its window with the same event
            if ns.db.everydayQuests then
                QUESTS[event]()
            end
            if ns.db.everydayTalk and event == "GOSSIP_SHOW" then
                onlyAnswer()
            end
        end)
    end)
end

function ns.startTalk()
    goOn()
    if C_AddOns.IsAddOnLoaded("DialogKey") or C_AddOns.IsAddOnLoaded("DialogKey_Numy") then
        return
    end
    local keys = CreateFrame("Frame", nil, UIParent)
    keys:Hide()
    keys:EnableKeyboard(true)
    local function pass()
        if not InCombatLockdown() then
            keys:SetPropagateKeyboardInput(true)
        end
    end
    local function look()
        keys:SetShown(not InCombatLockdown() and (GossipFrame:IsShown() or QuestFrame:IsShown()))
    end
    pass()
    keys:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then
            return
        end
        local number = numberOf(key)
        local used = number and not IsModifierKeyDown() and not GetCurrentKeyBoardFocus() and answer(number)
        keys:SetPropagateKeyboardInput(not used)
    end)
    keys:RegisterEvent("PLAYER_REGEN_DISABLED")
    keys:RegisterEvent("PLAYER_REGEN_ENABLED")
    keys:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            pass() -- the last moment for it
            keys:Hide()
        else
            pass()
            look()
        end
    end)
    for _, frame in ipairs({GossipFrame, QuestFrame}) do
        frame:HookScript("OnShow", look)
        frame:HookScript("OnHide", look)
    end
    ScrollUtil.AddInitializedFrameCallback(GossipFrame.GreetingPanel.ScrollBox, function(_, button, data)
        if data.index then
            label(button, data.index)
        end
    end, keys, true)
    local function number()
        for i, button in ipairs(quests()) do
            label(button, i)
        end
    end
    QuestFrameGreetingPanel:HookScript("OnShow", number)
    hooksecurefunc("QuestFrameGreetingPanel_OnShow", number) -- with every change in the quest log the game writes them anew
    look()
end
