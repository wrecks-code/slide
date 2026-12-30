-- Into a dungeon with four others: what Slide shows there, a boss that dies, a pull of three elites, the map, and the way out.
-- covers: Dungeon Game Windows Middle Nameplates Units Frames Rounds Everyday Calls Raid
-- server: tele name Slidetest Orgrimmar
Scene(function()
    server("bot add 4") wait(5)
    till("a group of five", 20, function() server("bot group") wait(1) return GetNumGroupMembers() == 5 end)
    server("tele SlideDungeon")
    till("in a dungeon", 25, function() return select(2, IsInInstance()) == "party" end)
    wait(2) server("bot here") wait(5) shot()
    till("the others are here", 8, function() return UnitIsVisible("party1") end)
    local info = SlideNS.elementFrame("dungeon")
    is("the dungeon stands below the clock", info:IsVisible() and info.waits, true)
    is("all four bosses", select(3, GetInstanceLockTimeRemaining()), 4)
    local party = SlideNS.elementFrame("party")
    if party and party:IsVisible() then apart("the dungeon and your group", info, party) end
    for _ = 1, 3 do server("npc add temp 4540") end
    hand("type /target Scarlet Monk")
    server("bot fight") -- in there an addon cannot say anything once the fight is on
    hand("type /startattack")
    till("they fight", 10, InCombatLockdown)
    wait(1.5) shot() wait(3) shot()
    for _ = 1, 8 do -- they are strong for a group in WoW Forever
        if InCombatLockdown() then hand("type /targetenemy") hand("type .die") end
    end
    till("the fight is over", 15, function() return not InCombatLockdown() end)
    shot()
    -- The mouse on the clock and on the dungeon: nothing unfolds over it in there, only a tooltip beside it.
    local _, _, across, up = UIParent:GetScaledRect()
    local function rests(frame) local x, y, w, h = frame:GetScaledRect() return ("move %d %d"):format((x + w / 2) / across * 2560, 1440 - (y + h / 2) / up * 1440) end
    local holder
    for name, one in pairs(_G) do
        if type(name) == "string" and name:find("^SlideUIJoin") and type(one) == "table" and one.GetParent then holder = one:GetParent() end
    end
    hand(rests(SlideNS.elementFrame("fps"))) wait(1)
    is("no buttons in a dungeon", holder ~= nil and holder:IsVisible(), false)
    hand(rests(info)) wait(1) shot()
    is("the mouse on it: a tooltip", GameTooltip:IsShown(), true)
    apart("the tooltip and the dungeon", GameTooltip, info)
    hand("move 900 2")
    local run, boss = SlideUIProfiles.dungeons[UnitGUID("player")], SlideNS.forever and {11517, "Oggleflint"} or {61408, "Adarogg"}
    server("go creature id " .. boss[1]) wait(2.5)
    hand("type /target " .. boss[2]) wait(0.5) hand("type .die")
    if till("the game says that a boss is dead", 6, function() return run.dead[boss[2]] end) then wait(1.2) shot() end
    if not InCombatLockdown() then ToggleWorldMap() wait(3) shot() ToggleWorldMap() end
    server("bot gone") C_PartyInfo.LeaveParty() wait(1)
    server("tele Orgrimmar") wait(3)
end)
