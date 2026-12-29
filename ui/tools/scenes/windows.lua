-- The windows somebody opens on a quiet evening: character, spells, talents, game menu, map, friends, Slide's own settings.
-- covers: Gear Builds TrainerPages Learning Teleports Settings App Windows Theme News Profiles
-- server: tele name Slidetest Crossroads
Scene(function()
    local moment = 0
    local function look(open, close)
        at(moment, open)
        at(moment + 1.2, shot)
        at(moment + 1.5, close or open)
        moment = moment + 2
    end
    look(function() ToggleCharacter("PaperDollFrame") end)
    if PlayerSpellsUtil then
        look(function() PlayerSpellsUtil.ToggleSpellBookFrame() end)
        look(function() PlayerSpellsUtil.ToggleClassTalentFrame() end)
    end
    look(function() ShowUIPanel(GameMenuFrame) end, function() HideUIPanel(GameMenuFrame) end)
    look(function() ToggleFriendsFrame() end)
    look(function() ToggleAllBags() end)
    look(function() SlashCmdList.SLIDEUI("") end)
end)
