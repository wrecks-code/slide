-- The wave under the mouse: the micro menu and the teleports beside the Esc menu.
-- covers: Wave Everyday Teleports
Scene(function()
    local function spot(frame)
        local x, y = frame:GetCenter()
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return ("%d %d"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440)
    end
    if not C_Item.GetItemCount or C_Item.GetItemCount(6948) == 0 then server("additem 6948") wait(1) end
    local middle = QuestLogMicroButton or SpellbookMicroButton or CharacterMicroButton
    local function places(what)
        local list, menu = {}, MicroMenu:GetRect()
        for _, one in ipairs({MicroMenu:GetChildren()}) do
            if one:IsVisible() and one:GetNumPoints() > 0 then
                local x, _, w = one:GetRect()
                local s, _, to, _, px = one:GetScale(), one:GetPoint()
                list[#list + 1] = ("%.0f s%.2f %s%.0f"):format((x + w / 2) * s - menu, s, to == MicroMenu and "" or "!", (px or 0) * s)
            end
        end
        note(what, menu, table.concat(list, ", "))
    end
    places("at rest")
    shot()
    hand("move " .. spot(middle))
    till("the micro menu swells", 5, function() return middle:GetScale() > 1.2 end)
    wait(0.5)
    places("swollen")
    shot()
    hand("move 1280 600")
    till("and rests again", 5, function() return middle:GetScale() == 1 end)
    hand("key Escape") -- an addon may not open it
    till("the Esc menu", 5, function() return GameMenuFrame:IsShown() end)
    wait(0.5) shot()
    local tele
    for _, frame in ipairs(SlideNS.teleports) do tele = tele or frame:IsVisible() and frame end
    if tele then
        hand("move " .. spot(tele))
        till("the teleports swell", 5, function() return tele:GetScale() > 1.2 end)
        wait(0.5) shot()
    else
        note("no teleports for this character")
    end
    hand("move 1280 1300") wait(0.5)
    hand("key Escape") wait(0.5)
end)
