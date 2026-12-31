-- What a player sees all the time: rims of empty bars, the number of the page from page 2 on, buttons while dead, gaps in the bags.
-- covers: ActionBars Bars Bags
-- server: tele name Slidetest ValleyOfTrials
MayDie = true
Scene(function()
    local page = MainActionBar.ActionBarPageNumber
    local function seen() return page:IsVisible() and page:GetAlpha() > 0 end
    is("page 1: no number", seen(), false)
    shot() wait(0.3)
    C_ActionBar.SetActionBarPage(2) wait(0.6)
    is("page 2: the number", seen(), true)
    shot() wait(0.3)
    C_ActionBar.SetActionBarPage(1) wait(0.6)
    is("back on page 1", seen(), false)

    ToggleAllBags() wait(1) shot() wait(0.3)
    local free
    for slot = 1, 16 do -- something from the middle is gone
        local item = C_Container.GetContainerItemInfo(0, slot)
        if item and not free then free = slot server("additem " .. item.itemID .. " -" .. item.stackCount) end
    end
    server("additem 2589 5") wait(2) shot() wait(0.3)
    note("mouse on the bags", SlideUIBags and SlideUIBags:IsMouseOver())
    ToggleAllBags() wait(0.5)

    hand("type /target " .. UnitName("player")) wait(1)
    server("die") till("dead", 5, function() return UnitIsDeadOrGhost("player") end) wait(1)
    local colors = {}
    for i = 1, 12 do
        local button = _G["ActionButton" .. i]
        if C_ActionBar.HasAction(button.action) then colors[("%.1f"):format((button.icon:GetVertexColor()))] = true end
    end
    local several = next(colors) and next(colors, next(colors))
    is("every button the same grey", next(colors) == "0.4" and not several, true)
    shot() wait(0.3)
    server("revive") till("alive", 5, function() return not UnitIsDeadOrGhost("player") end) wait(1) shot()
end)
