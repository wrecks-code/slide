-- The shade that runs round icons, switched off and on while the time runs: on an icon of our own and on an action button.
-- covers: Blocks ActionBars
Scene(function()
    local ns = SlideNS
    local icon = ns.flatIcon(UIParent, 64)
    icon:SetPoint("CENTER", 0, 200)
    icon.art:SetTexture(C_Spell.GetSpellTexture(408))
    icon.cooldown:SetCooldown(GetTime(), 8)
    ActionButton1.cooldown:SetCooldown(GetTime(), 8)
    local function look(on)
        ns.saved.swipe = on
        ns.fitSwipes()
        is("own icon", icon.cooldown:GetDrawSwipe(), on)
        is("action button", ActionButton1.cooldown:GetDrawSwipe(), on)
        wait(0.3) shot() wait(0.7)
    end
    wait(3)
    look(true)
    look(false)
    look(true)
    icon:Hide()
end)
