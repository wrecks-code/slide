-- A Mythic+ key: the time below the clock with a boss dead and with both marks gone, three deaths, and over the time. The game's own
-- block in the quest list is away, and back when the timer is switched off. The test server knows no keys, so the answers are made up.
-- covers: Dungeon Everyday Minimap Windows
-- games: retail
-- server: tele name Slidetest Orgrimmar
Scene(function()
    server("tele SlideDungeon")
    till("in a dungeon", 25, function() return select(2, IsInInstance()) == "party" end)
    wait(1)
    local map, name, limit, _
    for id = 600, 200, -1 do -- the newest one, as the test server has no season
        name, _, limit = C_ChallengeMode.GetMapUIInfo(id)
        if name and limit and limit > 0 then map = id break end
    end
    local began, passed, bosses, forces, deaths = GetTime(), 0, 0, 0, 0
    local place = {GetInstanceInfo()}
    place[3], place[4] = 8, "Mythic Keystone"
    stand("GetInstanceInfo", function() return unpack(place, 1, 12) end)
    stand("C_ChallengeMode.GetActiveChallengeMapID", function() return map end)
    stand("C_ChallengeMode.GetActiveKeystoneInfo", function() return 12, {9, 10, 147}, true end)
    stand("C_ChallengeMode.IsChallengeModeActive", function() return true end)
    stand("C_ChallengeMode.GetDeathCount", function() return deaths, deaths * 15 end)
    stand("GetWorldElapsedTime", function() return 1, passed + GetTime() - began, Enum.WorldElapsedTimerTypes.ChallengeMode end)
    stand("GetWorldElapsedTimers", function() return 1 end)
    stand("C_Scenario.IsInScenario", function() return true end)
    stand("C_Scenario.GetInfo", function() return name, 1, 1, 0, false, false, false, 0, 0, LE_SCENARIO_TYPE_CHALLENGE_MODE, "", nil, 1 end)
    stand("C_Scenario.GetStepInfo", function() return name, "", 5, false, false, false, false, 0, {}, nil, 0, nil end)
    stand("C_ScenarioInfo.GetCriteriaInfo", function(i)
        if i < 5 then
            return {description = ("Boss number %d defeated"):format(i), criteriaType = 165, completed = i <= bosses, quantity = i <= bosses and 1 or 0, totalQuantity = 1,
                flags = 0, assetID = i, criteriaID = i, duration = 0, elapsed = 0, failed = false, isWeightedProgress = false, isFormatted = false, quantityString = ""}
        end
        return {description = "Enemy Forces", criteriaType = 0, completed = forces >= 100, quantity = forces, totalQuantity = 460, flags = 0, assetID = 9, criteriaID = 9,
            duration = 0, elapsed = 0, failed = false, isWeightedProgress = true, isFormatted = false, quantityString = math.floor(forces * 4.6) .. "%"}
    end)
    local block = ScenarioObjectiveTracker.ChallengeModeBlock
    local function look(what, seconds, dead, part, died)
        passed, began, bosses, forces, deaths = seconds, GetTime(), dead, part, died
        ScenarioTimerFrame:CheckTimers(1)
        ScenarioObjectiveTracker:MarkDirty()
        fake("CHALLENGE_MODE_START", map) fake("CHALLENGE_MODE_DEATH_COUNT_UPDATED")
        wait(1.2)
        is(what .. ": the timer is there", SlideNS.elementFrame("dungeon"):IsVisible() and SlideNS.leadsDungeon(), true)
        is(what .. ": the game's is not", block:IsVisible(), false)
        note(what, block.TimeLeft:GetText(), "of", limit)
        shot() wait(0.5)
    end
    note("key", name, limit)
    look("just begun", 5, 0, 0, 0)
    look("one boss dead", limit * 0.3, 1, 31, 0)
    look("too late for +3", limit * 0.7, 3, 78, 3)
    look("too late for the key", limit + 95, 4, 96, 11)
    SlideNS.saved.dungeonKey = false SlideNS.apply() ScenarioObjectiveTracker:MarkDirty() wait(1.5) shot()
    is("switched off: the game's own is back", block:IsVisible(), true)
    SlideNS.saved.dungeonKey = true SlideNS.apply()
    server("tele Orgrimmar") wait(3)
end)
