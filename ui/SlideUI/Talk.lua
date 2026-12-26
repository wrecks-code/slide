-- Talking to somebody without the mouse: the number of an option chooses it, space goes on. Not in fights, where the game
-- lets no addon keep a key to itself.
local _, ns = ...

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

function ns.startTalk()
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
    QuestFrameGreetingPanel:HookScript("OnShow", function()
        for i, button in ipairs(quests()) do
            label(button, i)
        end
    end)
    look()
end
