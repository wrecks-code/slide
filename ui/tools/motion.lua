-- How alerts come and go: softly and quickly, once, never on top of each other, and nothing stays behind. Needs MOTION=1.
local FOREVER = os.getenv("FOREVER")
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "motion " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL motion " .. tostring(text)) end end
boot()
W.inst = "arena"
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
is("a short fade from the start", ns.saved.alertMotion, "fade")
local db = ns.saved
local function run(seconds, look) -- picture by picture
    for _ = 1, math.floor(seconds / 0.01 + 0.5) do
        for _, mover in ipairs(MOVERS) do
            if mover.shown then mover.scripts.OnUpdate(mover, 0.01) end
        end
        if look then look() end
    end
end
local function resting()
    for _, mover in ipairs(MOVERS) do
        if mover.shown then return false end
    end
    return true
end

-- One frame.
do
    local one = CreateFrame("Frame", nil, UIParent)
    ns.come(one, false)
    is("what never was there is gone at once", one.shown, false)
    ns.come(one, true)
    is("it comes: shown, not seen yet", tostring(one.shown) .. one.alpha, "true0")
    local last, steps = 0, 0
    run(0.05, function() if one.alpha > last and one.alpha - last < 0.11 then steps = steps + 1 end last = one.alpha end)
    is("in small steps", steps, 5)
    ns.come(one, true)
    is("asked for again it goes on", one.alpha > 0.4, true)
    run(0.06)
    is("there after a tenth of a second", one.alpha, 1)
    is("then nothing runs", resting(), true)
    ns.come(one, true)
    is("asked for once more: no second entrance", tostring(resting()) .. one.alpha, "true1")
    ns.come(one, false)
    is("it leaves: still seen", tostring(one.shown) .. one.alpha, "true1")
    run(0.08)
    local half = one.alpha
    is("half gone", half > 0.3 and half < 0.6, true)
    ns.come(one, true)
    is("wanted again: from where it is", one.alpha, half)
    run(0.1)
    ns.come(one, false)
    run(0.2)
    is("gone, and ready for the next time", tostring(one.shown) .. one.alpha, "false1")
    ns.come(one, true) run(0.2)
    ns.come(one, false, true)
    is("at once if it has to be", one.shown, false)
    ns.come(one, true) run(0.2)
    local parent = CreateFrame("Frame", nil, UIParent)
    one:SetParent(parent)
    parent:Hide()
    ns.come(one, false)
    is("nobody sees it: no need to fade", one.shown, false)
    parent:Show()
    local plays = function() return one.popping and one.popping.playing or false end
    is("no pop with a fade", plays(), false)
    db.alertMotion = "pop" ns.come(one, true)
    is("with a pop, all there at once: what is hidden plays nothing", tostring(plays()) .. one.alpha, "true1")
    run(0.2) db.alertMotion = "off" ns.come(one, false)
    is("off: gone at once", one.shown, false)
    ns.come(one, true)
    is("off: there at once", tostring(one.shown) .. one.alpha, "true1")
    db.alertMotion = "fade"
end

-- A row: whatever comes and goes, in any order and at any moment, none lies on another.
do
    local WIDE, STEP = 40, 46
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(400, 40) parent:SetPoint("CENTER")
    local row = ns.symbols(function()
        local frame = CreateFrame("Frame", nil, parent)
        frame:SetSize(WIDE, 40)
        return frame
    end, STEP, "CENTER")
    local where = {}
    local function draw(...)
        where = row.draw({...}, function(i, count) return (i - (count + 1) / 2) * STEP end, function(frame, name, new) frame.name = name if new then frame.fresh = (frame.fresh or 0) + 1 end end)
    end
    local function find(name)
        for _, frame in ipairs(row.frames) do
            if frame.there and frame.name == name then return frame, frame.pts.CENTER[3] end
        end
    end
    local worst, jump, last = 0, 0, {}
    local function look()
        for i, frame in ipairs(row.frames) do
            local x = frame.shown and frame.pts.CENTER[3]
            if x and last[frame] and frame.alpha > 0 then jump = math.max(jump, math.abs(x - last[frame])) end
            last[frame] = x or nil
            for k = i + 1, #row.frames do
                local other = row.frames[k]
                if x and other.shown and math.abs(x - other.pts.CENTER[3]) > 0.01 then -- in the same place one takes over from the other
                    local on = WIDE - math.abs(x - other.pts.CENTER[3])
                    if on > 0 and math.min(frame.alpha, other.alpha) > 0.01 then worst = math.max(worst, on) end
                end
            end
        end
    end
    draw("a") run(0.5, look)
    local first = find("a")
    is("one alone stands in the middle", select(2, find("a")), 0)
    draw("a", "b") run(0.03, look)
    is("a second one: seen at once", find("b").alpha > 0.2, true)
    run(0.5, look)
    is("both around the middle", select(2, find("a")) .. " " .. select(2, find("b")), "-23 23")
    is("it kept its frame", find("a") == first, true)
    draw("b", "a") run(0.5, look)
    is("another order changes nothing", table.concat(where, " "), "a b")
    draw("b") run(0.5, look)
    is("the other one closes up", select(2, find("b")), 0)
    is("nothing overlaps", worst, 0)
    is("nothing jumps", jump < 6, true)
    math.randomseed(4)
    local names = {"a", "b", "c", "d"}
    for _ = 1, 400 do
        local list = {}
        for _, name in ipairs(names) do
            if math.random() < 0.5 and #list < 3 then list[#list + 1] = name end
        end
        draw(unpack(list))
        run(0.35, look)
    end
    is("400 changes: nothing overlaps", worst, 0)
    draw() run(0.5)
    local left = 0
    for _, frame in ipairs(row.frames) do left = left + (frame.shown and 1 or 0) end
    is("nothing stays behind", left, 0)
    is("and they don't pile up", #row.frames <= 7, true)
    is("nothing runs on", resting(), true)
    for _ = 1, 400 do -- faster than they can come and go
        local list = {}
        for _, name in ipairs(names) do
            if math.random() < 0.5 and #list < 3 then list[#list + 1] = name end
        end
        draw(unpack(list))
        run(0.03)
    end
    draw("c") run(1)
    left = 0
    for _, frame in ipairs(row.frames) do left = left + (frame.shown and 1 or 0) end
    is("after a wild time only what is wanted, in its place", left .. " " .. select(2, find("c")), "1 0")
end

-- The real ones: everything on, shown and taken away again.
for _, motion in ipairs({"fade", "pop", "off"}) do
    db.alertMotion = motion
    for _, key in ipairs({"pet", "procs", "setup", "kick", "peel", "defend", "tranq", "cleanse", "lastStand", "stillReady"}) do db[key] = true end
    for _, key in ipairs({"control", "denied", "combat", FOREVER and "needs"}) do ns.setOn(key, true) end
    ns.startModules()
    ns.setPreview(true) tick(0.5) tick(0.5)
    local on = 0
    for _, o in ipairs(allobjs) do
        if o.there and visible(o) then
            on = on + 1
            if (o.alpha or 1) ~= 1 then is(motion .. ": all there", o.alpha, 1) end
        end
    end
    is(motion .. ": the preview shows them", on >= (FOREVER and 4 or 8), true)
    ns.setPreview(false)
    for _ = 1, 8 do tick(0.5) end
    for _, o in ipairs(allobjs) do
        if o.there == false and o.shown then is(motion .. ": what is over is gone", true, false) end
    end
    is(motion .. ": at rest", resting(), true)
end

-- None of them just appears: in each place of the preview something is there by way of ns.come.
do
    local function moves(key)
        for _, o in ipairs(allobjs) do
            local at = o.there and visible(o) and o
            while at do
                if at.key == key and at.title then return true end
                at = at.parent
            end
        end
        return false
    end
    db.alertMotion = "fade"
    local places = FOREVER and {"control", "denied", "procs"} or {"setup", "kick", "peel", "pet", "procs", "control", "denied"}
    ns.setPreview(true) tick(0.5)
    for _, key in ipairs(places) do is("comes softly: " .. key, moves(key), true) end
    ns.setPreview(false) tick(1)
    if not FOREVER then
        db.setup = false
        ns.setPreview(true) tick(0.5)
        is("comes softly: defend", moves("setup"), true)
        ns.setPreview(false) tick(1)
    end
end
