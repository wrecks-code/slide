-- The thin lines below the bars: experience, honor, a reputation you track, and what the mouse says about them.
-- covers: Experience
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local line, update = SlideNS.elementFrame("experience"), SlideNS.frameGroups.experience.update
    local fame, view = line.body:GetChildren()
    local top, now, most = GameRulesUtil.IsPlayerAtEffectiveMaxLevel, UnitXP, UnitXPMax
    local function look(what, frame)
        update() wait(1.2)
        for _, one in ipairs({fame, view}) do
            if one:IsVisible() then
                apart(what .. ": not on the menu", one, MicroMenu)
                for _, bar in ipairs({"ActionButton1", "MultiBarBottomLeftButton1", "MultiBarBottomRightButton1"}) do
                    if _G[bar]:IsVisible() then apart(what .. ": not on " .. bar, one, _G[bar]) end
                end
            end
        end
        if frame then frame:GetScript("OnEnter")(frame) end
        wait(0.3) shot() wait(0.7)
        GameTooltip:Hide()
    end
    look("highest level")
    is("nothing at the highest level", view:IsShown(), false)
    GameRulesUtil.IsPlayerAtEffectiveMaxLevel = function() return false end
    UnitXP, UnitXPMax = function() return 5400 end, function() return 10000 end
    look("levelling", view)
    C_Reputation.SetWatchedFactionByID(76) wait(1)
    look("levelling with a reputation", fame)
    is("two lines", view:IsVisible() and fame:IsVisible(), true)
    GameRulesUtil.IsPlayerAtEffectiveMaxLevel, UnitXP, UnitXPMax = top, now, most
    SetCVar("showHonorAsExperience", 1)
    look("honor", view)
    SetCVar("showHonorAsExperience", 0)
    C_Reputation.SetWatchedFactionByID(0)
end)
