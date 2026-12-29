-- Buffs and debuffs beside the minimap: the same line at the top.
-- covers: Everyday Minimap
-- say: .aura 1459
-- say: .aura 467
-- say: .aura 1243
-- say: .aura 15007
-- wait: 1
Scene(function()
    local function rect(what, frame)
        local x, y, w, h = frame:GetScaledRect()
        note(what, x and ("left %.2f top %.2f wide %.2f high %.2f"):format(x, y + h, w, h) or "nowhere")
    end
    at(1, function()
        note("screen", GetPhysicalScreenSize()) note("scale", UIParent:GetEffectiveScale())
        rect("Minimap", Minimap) rect("MinimapCluster", MinimapCluster) rect("BuffFrame", BuffFrame) rect("DebuffFrame", DebuffFrame)
        for _, holder in ipairs({"BuffFrame", "DebuffFrame"}) do
            for i, one in ipairs(_G[holder].auraFrames or {}) do
                if one:IsVisible() and i <= 3 then rect(holder .. i, one) rect("  icon", one.Icon) note("  scale", one:GetEffectiveScale()) end
            end
        end
        for _, one in ipairs({Minimap:GetParent():GetChildren()}) do if one:IsVisible() and one:GetScaledRect() then rect("beside the map: " .. (one:GetName() or one:GetObjectType()), one) end end
        shot()
    end)
end)
