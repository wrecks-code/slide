-- The game's bars for experience, honor and reputation at the top: with honor alone, and with a reputation beside it.
-- covers: Everyday Windows
-- games: retail
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local function look(what)
        for _, name in ipairs({"MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer"}) do
            local bar = _G[name]
            local x, y, w, h = bar:GetRect()
            note(what, name, "shown", bar:IsShown(), "alpha", ("%.2f"):format(bar:GetAlpha()), "holds", bar.shownBarIndex, x and ("%.0f %.0f %.0f %.0f of %.0f"):format(x, y, w, h, UIParent:GetHeight()))
        end
    end
    note("hide corners", SlideNS.db.everydayCorners, "fade", SlideNS.saved.fadeWhen, SlideNS.saved.fadeTo)
    look("before")
    SetWatchingHonorAsXP(true) StatusTrackingBarManager:UpdateBarsShown() wait(2)
    look("honor") shot() wait(0.3)
    C_Reputation.SetWatchedFactionByID(76) wait(2)
    look("honor and reputation") shot() wait(0.3)
    is("the second bar is below the first", (select(2, SecondaryStatusTrackingBarContainer:GetRect())) < (select(2, MainStatusTrackingBarContainer:GetRect())) - 10, true)
    SetWatchingHonorAsXP(false) C_Reputation.SetWatchedFactionByID(0) StatusTrackingBarManager:UpdateBarsShown() wait(1)
    look("after")
end)
