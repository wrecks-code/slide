-- The dungeon below FPS and time: a visit from the door to the last boss, a reload, a wing, many bosses, the queue below it, and a key.
local FOREVER = W.forever
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "dungeon " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL dungeon " .. tostring(text)) end end
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "dungeon" or module.key == "queue" or module.key == "fps" end
local now, where = 1000000, nil
time = function() return now end
local NAMES, dead = {"Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan"}, {}
GetInstanceInfo = function() if where then return where[1], "party", where[3] or 1, "Normal", 5, 0, false, where[2], 5 end return "Durotar", "none", 0, "", 0, 0, false, 1, 0 end
IsInInstance = function() return where ~= nil, where and "party" or "none" end
GetInstanceLockTimeRemaining = function() if where then return 0, false, #NAMES, 0 end return 0, false, 0, 0 end
GetInstanceLockTimeRemainingEncounter = function(i) return NAMES[i], "", dead[i] == true, false end
local xp, most, money = 100, 1000, 500
UnitXP, UnitXPMax, GetMoney = function() return xp end, function() return most end, function() return money end
GetMoneyString = function(m) return m .. "c" end
LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM = "You receive loot: %s.", "You receive loot: %sx%d.", "%s receives loot: %s."
INSTANCE_RESET_SUCCESS = "%s has been reset."
C_Item.DoesItemExistByID = function() return true end
C_Item.GetItemInfo = function() return "Thing", "", 1, 1, 1, "", "", 20, "", 1, 25 end
Item = {CreateFromItemLink = function() return {ContinueOnItemLoad = function(_, call) call() end} end}
local key, steps, passed, deaths, isDone = nil, {}, 0, 0, nil
C_ChallengeMode = C_ChallengeMode or {}
C_ChallengeMode.IsChallengeModeActive = function() return key ~= nil end
C_ChallengeMode.GetActiveChallengeMapID = function() return 5 end
C_ChallengeMode.GetMapUIInfo = function() return "Ragefire Chasm", 5, 1800 end
C_ChallengeMode.GetActiveKeystoneInfo = function() return key, {9}, true end
C_ChallengeMode.GetDeathCount = function() return deaths, deaths * 15 end
C_ChallengeMode.GetAffixInfo = function() return "Tyrannical" end
C_ChallengeMode.GetChallengeCompletionInfo = function() return isDone and {time = isDone * 1000} end
Enum.WorldElapsedTimerTypes = {None = 0, ChallengeMode = 1}
GetWorldElapsedTimers = function() if key then return 3 end end
GetWorldElapsedTime = function() return 3, passed, 1 end
C_Scenario = C_Scenario or {}
C_Scenario.IsInScenario = function() return #steps > 0 end
C_Scenario.GetStepInfo = function() return "", "", #steps end
C_ScenarioInfo = C_ScenarioInfo or {}
C_ScenarioInfo.GetCriteriaInfo = function(i) return steps[i] end
if not FOREVER then
    local function list(name, high, order)
        local one = CreateFrame("Frame", name, ObjectiveTrackerFrame)
        one:SetSize(250, high) one.high = high
        function one:GetContentsHeight() return self.high end
        return one
    end
    ObjectiveTrackerFrame:ClearAllPoints() ObjectiveTrackerFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -200) ObjectiveTrackerFrame:SetSize(250, 600)
    ScenarioObjectiveTracker, QuestObjectiveTracker = list("ScenarioObjectiveTracker", 200), list("QuestObjectiveTracker", 100)
    ObjectiveTrackerFrame.modules, ObjectiveTrackerFrame.topModulePadding = {ScenarioObjectiveTracker, QuestObjectiveTracker}, 38
    function ObjectiveTrackerFrame:Update()
        ScenarioObjectiveTracker:Show()
        ScenarioObjectiveTracker:ClearAllPoints() ScenarioObjectiveTracker:SetPoint("TOP", 0, -38)
        QuestObjectiveTracker:ClearAllPoints() QuestObjectiveTracker:SetPoint("TOP", ScenarioObjectiveTracker, "BOTTOM", 0, -10)
        self:UpdateHeaderPosition()
    end
    function ObjectiveTrackerFrame:UpdateHeaderPosition() end
end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1.1)

local frame = ns.elementFrame("dungeon")
local all = fire
local function fire(event, ...)
    if event == "PLAYER_ENTERING_WORLD" then all(event, ...) end
    for _, o in ipairs(allobjs) do
        local heard = o.scripts and o.scripts.OnEvent
        if heard and debug.getinfo(heard).source:find("Dungeon.lua") then heard(o, event, ...) end
    end
end
-- What stands there from top to bottom, and from left to right.
local function reads()
    local all = {}
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and (o.text or "") ~= "" and visible(o) then
            local q = o.parent while q and q ~= frame.body do q = q.parent end
            if q then local x, y, _, h = rect(o) all[#all + 1] = {math.floor((y + h / 2) / 9 + 0.5), x, tostring(o.text)} end
        end
    end
    table.sort(all, function(a, b) if a[1] ~= b[1] then return a[1] > b[1] end return a[2] < b[2] end)
    local out = {} for _, one in ipairs(all) do out[#out + 1] = one[3] end
    return table.concat(out, "|")
end
local function wait(seconds) now = now + seconds passed = passed + seconds tick(1.1) end
is("nothing outside", reads(), "")
where = {"Ragefire Chasm", 389} fire("PLAYER_ENTERING_WORLD") wait(6)
is("name, time and all bosses", reads(), "Ragefire Chasm|0:06|Oggleflint|Taragaman the Hungerer|Jergosh the Invoker|Bazzalan")
wait(366) fire("BOSS_KILL", 2732, "Oggleflint") wait(20)
is("a dead one with its time", reads(), "Ragefire Chasm|6:32|Oggleflint|6:12|Taragaman the Hungerer|Jergosh the Invoker|Bazzalan")
xp = 400 fire("PLAYER_XP_UPDATE", "player") xp, most = 50, 1200 fire("PLAYER_XP_UPDATE", "player")
money = 700 fire("PLAYER_MONEY") money = 600 fire("PLAYER_MONEY")
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:2589::::|h[Linen]|h|r.")
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:2589::::|h[Linen]|h|rx4.")
fire("CHAT_MSG_LOOT", "Anna receives loot: |cff9d9d9d|Hitem:2589::::|h[Linen]|h|r.")
fire("CHAT_MSG_LOOT", W.SECRET) tick(1.1)
is("XP over a new level, money and your own loot", reads():match("6:32|(.-)|Ogg"), "950|325c")
fire("BOSS_KILL", 1, W.SECRET) fire("BOSS_KILL", 2, "Somebody Rare") tick(1.1)
is("one the list doesn't know stands at its end", reads():match("Bazzalan|(.+)$"), "Somebody Rare|6:32")
is("the visit is stored", SlideUIProfiles.dungeons[UnitGUID("player")].dead.Oggleflint, 372)
where = nil fire("PLAYER_ENTERING_WORLD") wait(60)
is("gone outside", reads(), "")
where = {"Ragefire Chasm", 389} fire("PLAYER_ENTERING_WORLD") wait(8)
is("back from the graveyard it goes on", reads():match("^Ragefire Chasm|(.-)|"), "7:40")
where = nil fire("PLAYER_ENTERING_WORLD") wait(10) fire("CHAT_MSG_SYSTEM", "Ragefire Chasm has been reset.")
where = {"Ragefire Chasm", 389} fire("PLAYER_ENTERING_WORLD") wait(6)
is("reset: from the start", reads(), "Ragefire Chasm|0:06|Oggleflint|Taragaman the Hungerer|Jergosh the Invoker|Bazzalan")
where = nil fire("PLAYER_ENTERING_WORLD") wait(4000)
where, dead[1] = {"Ragefire Chasm", 389}, true fire("PLAYER_ENTERING_WORLD") tick(1.1) wait(10)
is("dead before you came: a tick without a time", reads(), "Ragefire Chasm|0:10|Oggleflint|Taragaman the Hungerer|Jergosh the Invoker|Bazzalan")
is("grey, the others bright", finds("Oggleflint"):GetTextColor() < finds("Bazzalan"):GetTextColor(), true)
wait(4000) is("over an hour", reads():match("|(.-)|"), "1:06:50")

-- The queue and what belongs to it stand below.
local queue = ns.elementFrame("queue")
W.q = {{"queued", "Warsong Gulch", false, "BATTLEGROUND"}} ns.updateQueue() tick(1.1)
local _, low = rect(frame) local _, y, _, h = rect(queue)
is("a queue is below it", queue:IsVisible() and y + h <= low - 5, true)
local _, _, below = ns.belowClock(100, 30)
is("the buttons below both", below <= y, true)
-- The game shows bosses and seats in the same place: the list goes, the queue steps aside, and both come back.
local boss = CreateFrame("Frame", nil, UIParent) boss:SetSize(144, 325) boss:SetPoint("TOPLEFT", 31, -122) boss:Hide()
local own = Boss1TargetFrame
Boss1TargetFrame = boss boss:Show() tick(1.1) tick(1.1)
local function apart(one, two)
    local x, y, w, h = rect(one) local a, b, c, d = rect(two)
    return x + w <= a or a + c <= x or y + h <= b or b + d <= y
end
is("a boss: only the name and the time", reads(), "Ragefire Chasm|1:06:50")
is("not on its frames", apart(frame, boss) and apart(queue, boss), true)
boss:Hide() tick(1.1) tick(1.1)
is("dead: all bosses again", reads():find("Bazzalan", 1, true) ~= nil and select(2, rect(queue)) == y, true)
Boss1TargetFrame = own
SlideUISettings.places.dungeon = {"CENTER", "CENTER", 0, 0} frame.place() ns.updateQueue() tick(1.1)
local _, y2, _, h2 = rect(queue)
is("pulled elsewhere, the queue goes back up", y2 + h2 > y + h + 50, true)
SlideUISettings.places.dungeon = nil frame.place() W.q = {} ns.updateQueue() tick(1.1)

local kept = NAMES
NAMES, dead = {}, {} for i = 1, 20 do NAMES[i] = "Boss " .. i dead[i] = i <= 13 end
where = {"Blackrock Depths", 230} fire("PLAYER_ENTERING_WORLD") wait(10)
is("many bosses: the dead ones share a line", reads(), "Blackrock Depths|0:10|13 / 20|Boss 14|Boss 15|Boss 16|Boss 17|Boss 18|Boss 19|Boss 20")
for i = 1, 20 do dead[i] = i <= 2 end where = {"Blackrock Depths", 231} fire("PLAYER_ENTERING_WORLD") wait(10)
is("never more than ten lines", select(2, reads():gsub("Boss", "")), 9)
NAMES, dead = kept, {}

for _, one in ipairs({{"dungeonBosses", "Oggleflint"}, {"dungeonXP", "300"}, {"dungeonLoot", "50c"}}) do
    where = {"Ragefire Chasm", 900} fire("PLAYER_ENTERING_WORLD")
    if one[1] == "dungeonBosses" then xp = xp + 300 fire("PLAYER_XP_UPDATE", "player") money = money + 50 fire("PLAYER_MONEY") end
    ns.saved[one[1]] = true ns.apply() tick(1.1) local with = reads():find(one[2], 1, true) ~= nil
    ns.saved[one[1]] = false ns.apply() tick(1.1) local without = reads():find(one[2], 1, true) ~= nil
    is("switch " .. one[1], tostring(with) .. tostring(without), "truefalse") ns.saved[one[1]] = true ns.apply()
end

if not FOREVER then
    local function step(text, done, ago) return {description = text, completed = done == true, elapsed = ago or 0, quantityString = "", totalQuantity = 1} end
    steps = {step("Jergosh the Invoker defeated"), step("Bazzalan defeated"), step("Free the prisoners")}
    where = {"Ragefire Chasm", 389, 1} SlideUIProfiles.dungeons = {} fire("PLAYER_ENTERING_WORLD") wait(30) steps[2] = step("Bazzalan defeated", true, 4) tick(1.1)
    is("a wing shows only its own bosses", reads(), "Ragefire Chasm|0:30|Jergosh the Invoker|Bazzalan|0:26|Free the prisoners")
    steps[3].quantity, steps[3].totalQuantity = 1, 3 steps[4] = step("The Council defeated") steps[4].criteriaType = 165 tick(1.1)
    is("what else there is to do, and no boss twice", reads():match("0:26|(.*)$"), "Free the prisoners 1/3")
    -- A key.
    local function top(list) local _, y, _, h = rect(list) local _, b, _, c = rect(ObjectiveTrackerFrame) return b + c - y - h end
    ObjectiveTrackerFrame:Update() is("no key: the game's block is away as well", tostring(ScenarioObjectiveTracker:IsShown()) .. top(QuestObjectiveTracker), "false38")
    ns.saved.dungeonBosses = false ns.apply() tick(1.1) ObjectiveTrackerFrame:Update() is("without our bosses it is there", ScenarioObjectiveTracker:IsShown(), true)
    ns.saved.dungeonBosses = true ns.apply() tick(1.1) ObjectiveTrackerFrame:Update() is("and away again", ScenarioObjectiveTracker:IsShown(), false)
    local forces = {description = "Enemy Forces", isWeightedProgress = true, quantityString = "0%", totalQuantity = 460, completed = false}
    steps = {step("Oggleflint defeated"), step("Bazzalan defeated"), step("Something Else defeated"), forces}
    where[3], key, passed = 8, 12, 0 fire("PLAYER_ENTERING_WORLD") fire("CHALLENGE_MODE_START", 5) wait(10) ObjectiveTrackerFrame:Update()
    is("a key", reads(), "+12|29:50|+3  17:50|0%|Oggleflint|Bazzalan|Something Else defeated")
    is("the game's block is away", ScenarioObjectiveTracker:IsShown(), false)
    is("the quests are at the top", top(QuestObjectiveTracker), 38)
    steps[1] = step("Oggleflint defeated", true, 2) forces.quantityString, deaths = "361%", 3 wait(1251)
    is("into it", reads(), "+12|8:59|+2  2:59|78.4%|3  +0:45|Oggleflint|20:59|Bazzalan|Something Else defeated")
    wait(400) is("only in time", reads():match("^(.-)|78"), "+12|2:19")
    wait(234) is("over the time", reads():match("^(.-)|78"), "+12|-1:35")
    ns.saved.dungeonKey = false ns.apply() tick(1.1) ObjectiveTrackerFrame:Update()
    is("switched off: the game's block again", ScenarioObjectiveTracker:IsShown() and top(QuestObjectiveTracker) > 200, true)
    ns.saved.dungeonKey = true ns.apply() tick(1.1) ObjectiveTrackerFrame:Update()
    is("and on again", ScenarioObjectiveTracker:IsShown(), false)
    fire("PLAYER_ENTERING_WORLD") tick(1.1) is("a reload keeps the times", reads():match("Oggleflint|(.-)|"), "20:59")
    passed = 1000 tick(1.1) key, isDone, steps = nil, 1003.4, {} wait(30)
    is("done: what was left stays", reads():match("^(.-)|78"), "+12|13:16|+3")
    is("with the bosses", reads():find("Oggleflint", 1, true) ~= nil, true)
    key, isDone, passed, deaths, steps = 13, nil, 0, 0, {step("Oggleflint defeated"), forces} forces.quantityString = "0%" fire("CHALLENGE_MODE_START", 5) wait(5)
    is("the next key begins anew", reads(), "+13|29:55|+3  17:55|0%|Oggleflint")
    local panel for _, o in ipairs(allobjs) do if o.parent == frame.body and o.scripts.OnEnter then panel = o end end
    panel.scripts.OnEnter(panel) is("the mouse brings a tooltip", GameTooltip:IsShown(), true) panel.scripts.OnLeave(panel)
    key, steps = nil, {}
end
where = nil fire("PLAYER_ENTERING_WORLD") tick(1.1)
is("nothing left outside", reads(), "")
if not FOREVER then ObjectiveTrackerFrame:Update() is("outside the game's block is back", ScenarioObjectiveTracker:IsShown(), true) end
print("dungeon done")
