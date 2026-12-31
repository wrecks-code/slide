-- The last three seconds on an action button, with a real spell: first with a time anybody may read, then with a secret one as in a fight.
-- covers: ActionBars Blocks
Scene(function()
    local ns = SlideNS
    note("class", select(2, UnitClass("player")), UnitLevel("player"))
    local forced = {}
    for _, one in ipairs(C_Console and C_Console.GetAllCommands() or ConsoleGetAllCommands()) do
        if one.command:lower():find("secret") or one.command:lower():find("restrictionsforced") then forced[#forced + 1] = one.command end
    end
    note("cvars", table.concat(forced, " "))
    for _, name in ipairs(forced) do SetCVar(name, 0) end
    local shown = GetCVar("countdownForCooldowns")
    SetCVar("countdownForCooldowns", 1)
    local spell
    for _, id in ipairs({1953, 122, 186257, 781, 6343, 23920, 2983, 1856, 498, 633, 17, 586, 8143, 1022, 20271, 48792}) do
        if not spell and C_SpellBook.IsSpellKnown(id) then spell = id end
    end
    note("spell", spell, spell and C_Spell.GetSpellName(spell), spell and GetSpellBaseCooldown(spell))
    if not spell or (GetSpellBaseCooldown(spell) or 0) > 30000 then note("no short spell to try") return end
    local kind, id = GetActionInfo(1)
    C_Spell.PickupSpell(spell) PlaceAction(1) ClearCursor()
    local button = ActionButton1
    local function number()
        local list = {}
        local function add(cooldown) local text = cooldown:GetCountdownFontString():GetText() list[#list + 1] = issecretvalue(text) and "(secret)" or tostring(text) end
        add(button.cooldown)
        for _, child in ipairs({button.cooldown:GetChildren()}) do if child.follows then add(child) end end
        return table.concat(list, " / ")
    end
    local function run(what)
        hand("key 1")
        wait(1.5)
        local info = C_ActionBar.GetActionCooldown(1)
        note(what, "secret", issecretvalue(info.startTime), issecretvalue(info.startTime) and "" or info.duration, number())
        shot()
        local base = GetSpellBaseCooldown(spell) / 1000
        wait(math.max(base - 1.5 - 2.6, 0)) for _ = 1, 5 do note(what, number()) shot() wait(0.6) end
        wait(1)
    end
    run("open")
    for _, name in ipairs(forced) do if name:lower():find("cooldown") or name:lower():find("combat") then SetCVar(name, 1) end end
    run("secret")
    for _, name in ipairs(forced) do SetCVar(name, 0) end
    SetCVar("countdownForCooldowns", shown)
end)
