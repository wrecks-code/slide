-- The last three seconds of a number: gold and larger each time, on icons of ours, action buttons and auras. And long times as the game writes them.
-- covers: Blocks ActionBars
Scene(function()
    local ns = SlideNS
    local icons, plain = {}, {}
    for i, size in ipairs({64, 40, 28}) do
        local icon = ns.flatIcon(UIParent, size)
        icon:SetPoint("CENTER", i * 76 - 152, 200)
        icon.art:SetTexture(C_Spell.GetSpellTexture(408))
        icons[i] = icon
    end
    for _, left in ipairs({3.6, 58.5, 59.5, 89, 119, 121, 3500, 3599, 3650, 86000, 90000}) do
        for _, short in ipairs({false, true}) do
            local ours = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
            ours:GetCountdownFontString():SetFont(ns.FONT, 10, "OUTLINE")
            local theirs = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
            ns.countLast(ours, short)
            theirs:SetCountdownAbbrevThreshold(short and 0 or 120)
            for _, one in ipairs({ours, theirs}) do one:SetPoint("CENTER", 0, -100) one:SetSize(1, 1) one:SetAlpha(0) one:SetCooldown(GetTime() - 10, left + 10) end
            plain[#plain + 1] = {left, short, ours, theirs}
        end
    end
    wait(0.2)
    for _, row in ipairs(plain) do
        is(row[1] .. (row[2] and " short" or ""), row[3]:GetCountdownFontString():GetText(), row[4]:GetCountdownFontString():GetText())
        row[3]:Hide() row[4]:Hide()
    end
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(GetTime(), 5)
    icons[1].cooldown:SetCooldownFromDurationObject(duration)
    icons[2].cooldown:SetCooldown(GetTime(), 5) icons[3].cooldown:SetCooldown(GetTime(), 5)
    for i = 1, 4 do _G["ActionButton" .. i].cooldown:SetCooldown(GetTime(), 5) end
    wait(1.5) shot() wait(0.7) shot() wait(0.7) shot() wait(0.7) shot() wait(0.5) shot()
    -- The same on an aura, whose time only the game knows: a stun of six seconds.
    local row = ns.auras(UIParent, 40, "RIGHT", {{filter = "HARMFUL", count = 2}})
    row:SetPoint("CENTER", 0, 200) row:SetSize(84, 40) row:SetUnit("player") row:Show()
    hand("type .aura 853")
    for _ = 1, 7 do wait(1) shot() end
    row:Hide()
end)
