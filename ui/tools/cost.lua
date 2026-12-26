-- What runs all the time and what it costs: every ticker and OnUpdate per second of play, in town and in an arena fight.
-- Only the addon's own Lua counts here, the game's functions cost nothing in the simulator. Good for comparing, not as a number
-- for the real game. luajit tools/sim.lua SlideUI tools/cost.lua
dofile((arg[0]:gsub("[^/]*$", "")) .. "fight.lua")
STRICT_off = true -- the check for blocked calls makes more garbage than the addon
jit.off()
jit.flush()
local FPS, TIMES = 100, 400
local function measure(call)
    collectgarbage()
    collectgarbage("stop")
    local memory, clock = collectgarbage("count"), os.clock()
    for _ = 1, TIMES do
        if not pcall(call) then
            break
        end
    end
    clock, memory = os.clock() - clock, collectgarbage("count") - memory
    collectgarbage("restart")
    return clock / TIMES * 1e6, memory / TIMES
end
local function name(call)
    local info = debug.getinfo(call)
    return info.source:match("([^/]+)$") .. ":" .. info.linedefined
end
local function round(where, inst, combat, state)
    W.inst, W.combat, W.state = inst, combat, state
    pcall(ns.updateCalls)
    local list, time, waste = {}, 0, 0
    local function note(call, perSecond, ...)
        local each, memory = measure(call)
        local key = name(select("#", ...) > 0 and ... or call)
        list[#list + 1] = {key, each * perSecond, memory * perSecond}
        time, waste = time + each * perSecond, waste + memory * perSecond
    end
    local seen = {}
    for call, seconds in pairs(every) do
        if not seen[name(call)] then
            seen[name(call)] = true
            note(call, 1 / seconds)
        end
    end
    for _, frame in ipairs(allobjs) do
        local call = frame.scripts.OnUpdate
        if call and visible(frame) and debug.getinfo(call).source:find("SlideUI") and not seen[name(call)] then
            seen[name(call)] = true
            for _ = 1, 300 do
                pcall(call, frame, 1 / FPS) -- what only finishes something is done by then
            end
            if visible(frame) then
                note(function() call(frame, 1 / FPS) end, FPS, call)
            end
        end
    end
    table.sort(list, function(a, b) return a[3] > b[3] end)
    print(("== %s: %.0f us and %.1f KB of garbage per second"):format(where, time, waste))
    for i = 1, 14 do
        if list[i] then
            print(("%-24s %8.0f us %8.2f KB"):format(unpack(list[i])))
        end
    end
end
round("town", nil, false, 0)
round("arena", "arena", true, 3)
