-- The order for a mouse with twelve buttons with the last block hidden: gone until the mouse is there, and the experience line only as
-- wide as what is seen. Play mouse before it and mouseback after it.
-- covers: BarBlocks Experience Bars
-- games: forever
-- server: character level Slidetest 19
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local ns = SlideNS
    ns.saved.fadeMultiBarLeft, ns.saved.fadeMultiBarRight = 0, 1
    ns.apply() wait(2)
    is("the layout", ns.barShape(), "mouse")
    is("the blocks are on", ns.isOn("blocks"), true)
    till("the last block is gone", 5, function() return MultiBarLeft:GetAlpha() < 0.01 end)
    local function edges(name)
        local left, right
        for i = 1, 12 do
            local x, _, w = ns.rectOf(_G[name .. i])
            if _G[name .. i]:IsVisible() then left, right = math.min(left or x, x), math.max(right or x + w, x + w) end
        end
        return left, right
    end
    local left = math.min((edges("ActionButton")), (edges("MultiBarBottomLeftButton")), (edges("MultiBarBottomRightButton")), (edges("MultiBarRightButton")))
    local right = math.max(select(2, edges("ActionButton")), select(2, edges("MultiBarBottomLeftButton")), select(2, edges("MultiBarBottomRightButton")), select(2, edges("MultiBarRightButton")))
    server("modify xp 5000") wait(2.5)
    local line = SlideNS.elementFrame("experience").body
    local at, _, wide = ns.rectOf(line)
    is("the line is there", line:IsVisible(), true)
    is("it begins with the bars", math.abs(at - left) < 1, true)
    is("and ends where they are seen no more", math.abs(at + wide - right) < 1, true)
    note("seen bars", left, right, "line", at, at + wide)
    shot() wait(0.4)
    local x, y, w, h = ns.rectOf(MultiBarLeftButton6)
    hand(("move %.0f %.0f"):format((x + w / 2) / UIParent:GetWidth() * 2560, 1440 - (y + h / 2) / UIParent:GetHeight() * 1440))
    till("with the mouse it is there", 4, function() return MultiBarLeft:GetAlpha() > 0.95 end)
    wait(0.3) shot() wait(0.3)
    hand("move 900 2")
    till("and gone again", 5, function() return MultiBarLeft:GetAlpha() < 0.01 end)
    server("levelup " .. 60 - UnitLevel("player")) wait(1)
end)
