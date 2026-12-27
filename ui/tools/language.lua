-- The game's sentences in languages that put name and number the other way round, or begin with what is filled in.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "language " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL language " .. tostring(text)) end end
FACTION_STANDING_INCREASED = "+%2$d Ruf bei %1$s."
ERR_SKILL_UP_SI = "Wert %2$d in %1$s erreicht."
COMBATLOG_XPGAIN_FIRSTPERSON = "%s stirbt, Ihr bekommt %d Erfahrung."
VOICE_CHAT_ERROR_CODE_FORMATTER = "%d: Sprachfehler"
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
is("reputation", ns.chatText("+75 Ruf bei Sturmwind."), "Sturmwind +75")
is("a skill", ns.chatText("Wert 12 in Kochkunst erreicht."), "Kochkunst 12")
is("in the usual order", ns.chatText("Wolf stirbt, Ihr bekommt 40 Erfahrung."), "+ 40 XP  Wolf")
ns.setOn("chat", true) ns.startModules() tick(1)
ns.db.chatReminders = true
ns.updateChat() tick(6)
