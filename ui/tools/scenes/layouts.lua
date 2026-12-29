-- What the setup offers: both layouts of the bars, how much you see, and the preview of every place in each of them.
-- covers: Suite Settings Windows ActionBars BarBlocks Profiles Raid Versus Score
-- server: tele name Slidetest Crossroads
-- last: 32
Scene(function()
    local ns, moment = SlideNS, 0
    local before = ns.barShape()
    local function step(seconds, fn) moment = moment + seconds at(moment, fn) end
    for _, shape in ipairs({"classic", "mouse"}) do
        step(0.5, function() ns.setBarShape(shape) end)
        step(1.5, function() is("the layout is " .. shape, ns.barShape(), shape) ns.showPreview() end)
        for _, place in ipairs(ns.PLACES) do
            step(0.3, function() ns.setEditPlace(place[1]) end)
            step(1.2, shot)
        end
        step(0.5, function() SlideUIStrip:Hide() end)
        for _, view in ipairs({"all", "few"}) do
            step(0.5, function() ns.setView(view) end)
            step(1.5, shot)
        end
    end
    step(0.5, function() ns.setBarShape(before) end)
end)
