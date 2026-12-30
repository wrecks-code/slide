-- Somebody far above you: two red question marks on the picture of the target, a skull at the nameplate. Azuregos doesn't start a fight.
-- covers: Forever Nameplates Units
-- games: forever
-- server: tele name Slidetest ValleyOfTrials
-- after: .npc add temp 6109
-- after: /target Azuregos
Scene(function()
    till("the target is there", 12, function() return UnitExists("target") end)
    wait(1.5)
    note("level", UnitLevel("target"), "effective", UnitEffectiveLevel("target"))
    is("the game keeps the level to itself", UnitLevel("target"), -1)
    local found = {}
    local function look(frame)
        for _, child in ipairs({frame:GetChildren()}) do
            if not child:IsForbidden() then
                if child.Draw and child.text and child:IsVisible() then found[child.text:GetText() or ""] = true end
                look(child)
            end
        end
    end
    look(UIParent) look(WorldFrame)
    local skull = false
    for text in pairs(found) do skull = skull or text:find("Skull") ~= nil end
    is("two question marks at the target", found["??"], true)
    is("a skull at the nameplate", skull, true)
    shot() wait(0.7)
    server("npc delete") wait(0.5)
end)
