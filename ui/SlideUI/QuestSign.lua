-- Enemies one of your quests asks for: a sword for those to kill, a bag for those with something to loot, on nameplates
-- and in the tooltip, which also says how many. The game itself knows it: its own tooltip of a creature lists the quests.
local _, ns = ...
local readable = ns.readable
local FOLDER = "Interface\\AddOns\\SlideUI\\"
local SIGNS = {monster = FOLDER .. "quest_kill", item = FOLDER .. "quest_loot", other = FOLDER .. "quest_other"}
local LINES = Enum.TooltipDataLineType

local remembered = {} -- [guid] = {"3/8", "item"}, "" for a quest without a number, false for none
local kinds -- [text of a goal] = "item" or "monster", from the quest log

-- unit: somebody you can't fight wants to be talked to, whatever the log calls it.
local function kindOf(text, unit)
    if readable(UnitCanAttack("player", unit)) == false then
        return "other"
    end
    if not kinds then
        kinds = {}
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local id = readable(C_QuestLog.GetQuestIDForLogIndex(i))
            for _, goal in ipairs(id and id > 0 and C_QuestLog.GetQuestObjectives(id) or {}) do
                local words = readable(goal.text)
                if words and words ~= "" then
                    kinds[words] = readable(goal.type)
                end
            end
        end
    end
    text = strtrim((text:gsub("^%s*%-%s*", "")))
    return SIGNS[kinds[text]] and kinds[text] or "other"
end

local function ask(unit)
    if readable(UnitIsPlayer(unit)) ~= false or readable(C_QuestLog.UnitIsRelatedToActiveQuest(unit)) ~= true then
        return false
    end
    local data, listed, mine = C_TooltipInfo.GetUnit(unit), false, true
    for _, line in ipairs(data and data.lines or {}) do
        local text, kind = readable(line.leftText), readable(line.type)
        if kind == LINES.QuestTitle then
            mine = true
        elseif kind == LINES.QuestPlayer then
            mine = ns.isMe(text) -- in a group everybody has lines of their own
        elseif kind == LINES.QuestObjective and text then
            listed = true
            local have, need = text:match("(%d+)%s*/%s*(%d+)")
            local percent = text:match("(%d+)%%")
            if not mine then
                have, percent = nil, nil
            elseif have and tonumber(have) < tonumber(need) then
                return {have .. "/" .. need, kindOf(text, unit)}
            elseif percent and tonumber(percent) < 100 then
                return {percent .. "%", kindOf(text, unit)}
            elseif not have and not percent and readable(line.completed) ~= true then
                return {"", kindOf(text, unit)}
            end
        end
    end
    return not listed and {"", "other"}
end

-- What a quest still wants from this one: "3/8", "" without a number, false for nothing. And whether to kill or to loot.
function ns.questOf(unit)
    local guid = readable(UnitGUID(unit))
    if not guid then
        return false
    end
    if remembered[guid] == nil then
        remembered[guid] = ask(unit)
    end
    local found = remembered[guid]
    if not found then
        return false
    end
    return found[1], found[2]
end

-- Always there, but without any width while there is no quest: the threat stands beside it.
function ns.questSign(frame)
    local sign = CreateFrame("Frame", nil, frame)
    sign:SetSize(1, 28)
    sign:SetPoint("LEFT", frame.bar, "RIGHT", 0, 0)
    sign.art = sign:CreateTexture(nil, "OVERLAY")
    sign.art:SetSize(28, 28)
    sign.art:SetPoint("LEFT", 6, 0)
    function sign:Sample(kind)
        sign.art:SetShown(kind ~= nil)
        sign.art:SetTexture(SIGNS[kind or "other"])
        sign:SetWidth(kind and 34 or 1)
    end
    function sign:Draw(unit)
        sign:Sample(select(2, ns.questOf(unit)) or nil)
    end
    sign:Sample(nil)
    frame.quest = sign
end

-- The game lists the quests itself, by name and with how far you are. Each goal gets its sign.
local function markGoals(data, unit)
    for i, line in ipairs(data.lines or {}) do
        local shown, text = _G["GameTooltipTextLeft" .. i], readable(line.leftText)
        if readable(line.type) == LINES.QuestObjective and text and shown and readable(shown:GetText()) == text then
            local words = strtrim((text:gsub("^%s*%-%s*", "")))
            shown:SetText(("|T%s:16:16|t %s"):format(SIGNS[kindOf(text, unit)], words))
        end
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
    if tooltip ~= GameTooltip or not tooltip:CanBeAccessedInContext() then
        return
    end
    local guid = readable(data.guid)
    local unit = guid and readable(UnitTokenFromGUID(guid))
    if not unit or not ns.saved then
        return
    end
    local text, kind = ns.questOf(unit)
    if not text then
        return
    end
    local name = readable(GameTooltipTextLeft1:GetText())
    if name and not name:find("quest_", 1, true) then
        GameTooltipTextLeft1:SetText(("|T%s:18:18|t %s"):format(SIGNS[kind], name))
        markGoals(data, unit)
        tooltip:Show() -- fits the box to it
    end
end)

local events = CreateFrame("Frame")
for _, event in ipairs({"QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "PLAYER_ENTERING_WORLD"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function()
    wipe(remembered)
    kinds = nil
end)
