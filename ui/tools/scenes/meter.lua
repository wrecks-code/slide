-- The damage meter: nothing counted, a fight, a second one, and what stays afterwards.
-- covers: Windows Bars
-- server: tele name Slidetest ValleyOfTrials
Scene(function()
    local meter = DamageMeterSessionWindow1
    local function say(what)
        local list = {}
        for _, one in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do list[#list + 1] = tostring(one.sessionID) .. "=" .. tostring(one.name) end
        local function rows(kind) return #C_DamageMeter.GetCombatSessionFromType(kind, Enum.DamageMeterType.DamageDone).combatSources end
        note(what, "alpha", ("%.2f"):format(DamageMeter:GetAlpha()), "chosen", meter:GetSessionType(), meter:GetSessionID(), "saved", table.concat(list, ","),
            "overall", rows(Enum.DamageMeterSessionType.Overall), "current", rows(Enum.DamageMeterSessionType.Current), "seen", meter:GetScrollBox():GetDataProvider() and meter:GetScrollBox():GetDataProvider():GetSize())
    end
    local function fight()
        server("npc add temp " .. FOE.id) wait(1)
        hand("type /target " .. FOE.name) hand("type /startattack")
        till("a fight", 10, InCombatLockdown)
        wait(5) shot()
        hand("type .die") wait(1) hand("type .npc delete") -- else the next one aims at the body
        till("it is over", 12, function() return not InCombatLockdown() end)
        wait(1)
    end
    SetCVar("damageMeterEnabled", 1) wait(1)
    say("before")
    C_DamageMeter.ResetAllCombatSessions() wait(1.5) say("empty") shot()
    is("no title without a fight", DamageMeter:GetAlpha(), 0)
    local over = {DamageMeter:GetScaledRect()}
    local _, _, across, up = UIParent:GetScaledRect()
    hand(("move %d %d"):format((over[1] + over[3] / 2) / across * 2560, 1440 - (over[2] + over[4] / 2) / up * 1440)) wait(1) shot()
    is("with the mouse the title is there", DamageMeter:GetAlpha() > 0.9, true)
    hand("move 900 2")
    fight() fight() say("two fights") shot()
    is("the title stays after a fight", DamageMeter:GetAlpha() > 0, true)
    local list = C_DamageMeter.GetAvailableCombatSessions()
    DamageMeter:SetSessionWindowSessionID(meter, nil, list[2].sessionID) wait(1)
    is("a fight you choose stays chosen", meter:GetSessionID(), list[2].sessionID)
    C_DamageMeter.ResetAllCombatSessions() wait(1) say("deleted")
    is("deleted: on to the newest", meter:GetSessionType(), Enum.DamageMeterSessionType.Current)
    fight() say("the next fight") shot()
    is("which is there", #C_DamageMeter.GetAvailableCombatSessions(), 1)
    DamageMeter:SetSessionWindowSessionID(meter, Enum.DamageMeterSessionType.Overall, nil)
end)
