-- Makes a hunter who looks like somebody on a picture: armour, a pet, full bars. Once, before website.lua. who.sh retail HUNTER comes first.
-- games: retail
-- server: tele name Slidetest Nagrand
Scene(function()
    local index = 1 -- Beast Mastery
    if C_SpecializationInfo.GetSpecialization() ~= index then C_SpecializationInfo.SetSpecialization(index) wait(7) end
    note("specialization", C_SpecializationInfo.GetSpecialization())
    for _, id in ipairs({16935, 16936, 16937, 16938, 16939, 16940, 16941, 16942, 17102, 18713}) do server("additem " .. id) wait(0.15) end
    wait(1.5)
    for _, id in ipairs({16935, 16936, 16937, 16938, 16939, 16940, 16941, 16942, 17102, 18713}) do C_Item.EquipItemByName(id) wait(0.5) end
    local spells = {
        34026, 217200, 193455, 19574, 2643, 53351, 359844, 147362, 19577, 187650, 187698, 109248,
        781, 186265, 186257, 109304, 5384, 136, 257284, 5116, 1543, 53480, 19801, 264735,
        34477, 199483, 186387, 213691, 236776, 375891, 162488, 185358, 56641, 212431, 120360, 131894, 321530, 201430, 208652, 356719}
    for _, id in ipairs(spells) do if not C_SpellBook.IsSpellKnown(id) then server("learn " .. id) wait(0.12) end end
    wait(2)
    while GetNumMacros() > 0 do DeleteMacro(1) end
    local macros = {}
    for _, one in ipairs({{147362, "Kick"}, {19577, "Stun"}, {187650, "Trap"}, {213691, "Scatter"}}) do
        for i = 1, 3 do
            macros[#macros + 1] = CreateMacro(one[2] .. i, "INV_MISC_QUESTIONMARK", ("#showtooltip\n/cast [@arena%d] %s"):format(i, C_Spell.GetSpellName(one[1]) or "Attack"))
        end
    end
    local slots, at = {}, 0
    for i = 1, 180 do if i <= 12 or i >= 25 and i <= 72 then slots[#slots + 1] = i end end
    local order = {}
    for _, id in ipairs(spells) do if C_Spell.GetSpellName(id) then order[#order + 1] = {spell = id} end end
    for i, macro in ipairs(macros) do table.insert(order, math.min(#order + 1, 12 + i), {macro = macro}) end
    for i, slot in ipairs(slots) do
        local one = order[i]
        PickupAction(slot) ClearCursor()
        if one then
            if one.spell then C_Spell.PickupSpell(one.spell) else PickupMacro(one.macro) end
            if GetCursorInfo() then PlaceAction(slot) at = at + 1 end
            ClearCursor()
        end
    end
    note("on the bars", at, "of", #order)
    if not UnitExists("pet") then
        server("npc add temp 3098") wait(1) -- a mottled boar
        hand("type /target Mottled Boar") hand("type .pet create")
        till("a pet", 5, function() return UnitExists("pet") end)
    end
    shot()
end)
