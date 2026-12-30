-- The other layout of the bars, blocks of twelve: set here, seen after the reload of the next scene (mouselook).
-- covers: BarBlocks
Scene(function()
    local ns = SlideNS
    note("before", ns.barShape(), ns.viewNow(), ns.saved.fadeMultiBarLeft)
    -- As for somebody who never had it. A test game that was just opened has forgotten what else belongs to its layout.
    SlideUIProfiles.barsKept = nil
    ns.setView("balanced") ns.setBarShape("classic")
    SlideUIProfiles.edge = 2
    ns.setBarShape("mouse") keep()
    is("the layout", ns.barShape(), "mouse")
    is("the last block waits for the mouse", ns.saved.fadeMultiBarLeft, 0)
end)
