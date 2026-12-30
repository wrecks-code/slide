-- What Slide takes of each picture the game draws: alone, in a raid of 40, and while that raid fights.
-- covers: Raid Frames Nameplates Bars Reminders Calls Units
-- server: tele name Slidetest ValleyOfTrials
-- say: /console scriptProfile 1
local MOST, LONG = 1, 5 -- milliseconds: of one picture on average, and what one can feel at once
-- In Retail Blizzard's servers switch the game's own measuring on, so there it is the old one, which slows everything down a little itself.
local P, M = C_AddOnProfiler, Enum.AddOnProfilerMetric
if not P or not P.IsEnabled() then MOST = 2 end
local function measure(what)
    local took, more
    if P and P.IsEnabled() then
        local long = P.GetAddOnMetric("SlideUI", M.CountTimeOver5Ms)
        wait(5)
        took, more = P.GetAddOnMetric("SlideUI", M.RecentAverageTime), (", over %d ms: %d times in 5 s"):format(LONG, P.GetAddOnMetric("SlideUI", M.CountTimeOver5Ms) - long)
    else
        local pictures, count = 0, CreateFrame("Frame")
        UpdateAddOnCPUUsage()
        local before = GetAddOnCPUUsage("SlideUI")
        count:SetScript("OnUpdate", function() pictures = pictures + 1 end)
        wait(5)
        count:Hide() UpdateAddOnCPUUsage()
        local all = GetAddOnCPUUsage("SlideUI") - before
        is(what .. ": the game measures", all > 0, true)
        took, more = all / math.max(pictures, 1), ""
    end
    note(what, ("%.2f ms of %.1f"):format(took, 1000 / GetFramerate()) .. more)
    is(what .. ": below " .. MOST .. " ms", took < MOST, true)
end
Scene(function()
    wait(3) measure("alone")
    server("bot add 39") wait(6)
    till("a raid of 40", 40, function() server("bot group") wait(1) return GetNumGroupMembers() == 40 end)
    server("bot hurt") wait(2) measure("a raid of 40")
    server("npc add temp " .. FOE.id) hand("type /target " .. FOE.name) hand("type /startattack") server("bot fight")
    measure("a raid of 40 in a fight")
    UpdateAddOnMemoryUsage() note("memory", math.floor(GetAddOnMemoryUsage("SlideUI")) .. " KB")
    shot()
    hand("type /target " .. FOE.name) server("die") server("bot stop") wait(1)
    server("bot gone") C_PartyInfo.LeaveParty()
    SetCVar("scriptProfile", 0) -- counts from the next reload on
end)
