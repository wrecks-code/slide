-- The settings opened: everything that can be clicked on the screen lights up once, then goes out again. And the three ways to
-- show the enemies of a large battleground.
-- covers: Suite Settings Versus
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local before = SlideNS.saved.versusMany
    SlideUI_Open() wait(0.8) shot() wait(3) shot()
    SlideNS.openPage("foes") SlideUIWindow:ClearAllPoints() SlideUIWindow:SetPoint("LEFT", 20, 0) -- the list is at the right edge
    for _, way in ipairs({"near", "healers", "number"}) do
        SlideNS.saved.versusMany = way
        SlideNS.apply() SlideNS.kit.refresh() wait(1) shot()
    end
    SlideNS.saved.versusMany = before
    SlideUIWindow:Hide() wait(0.5)
    is("nothing is left of it", SlideNS.page == nil or not SlideUIWindow:IsVisible(), true)
end)
