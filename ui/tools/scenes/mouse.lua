-- The other layout of the bars, blocks of twelve: set here, seen after the reload of the next scene (mouselook).
-- covers: BarBlocks
-- games: forever
Scene(function()
    SlideNS.setBarShape("mouse") keep()
    is("the layout", SlideNS.barShape(), "mouse")
end)
