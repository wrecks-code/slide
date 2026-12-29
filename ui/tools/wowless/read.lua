-- What a run of wowless found, for run.sh: each error with the lines of ours that led to it.
local dir, game, case = arg[1], arg[2] == "wowf" and "Forever" or "Retail", arg[3]
local name = ("%s/run/out/%s/SavedVariables/ASlideProbe.lua"):format(dir, arg[2])
local read = loadfile(name)
if read then read() end
if not ProbeLog or not ProbeLog.finished then
    print(("FAIL Blizzard's own code, %s, %s: the run broke off"):format(game, case))
    local log = io.open(dir .. "/log.txt")
    print("   " .. (log and log:read("*a") or "no log"):sub(-600))
end
for _, e in ipairs(ProbeLog and ProbeLog.errors or {}) do
    print(("FAIL Blizzard's own code, %s, %s, %s, %dx: %s"):format(game, case, e.step, e.count, (e.message:gsub("\n.*", ""))))
    local n = 0
    for line in e.stack:gmatch("[^\n]+") do
        if line:find("SlideUI", 1, true) and n < 3 then
            n = n + 1
            print("   " .. line:match("^%s*(.*)"))
        end
    end
end
