-- A tab of its own for each channel you joined, such as "World": from when on, what it does to General, and that it doesn't nag.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "channels " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL channels " .. tostring(text)) end end
local shots = os.getenv("SHOTS")
C_ChatInfo = C_ChatInfo or {} C_ChatInfo.InChatMessagingLockdown = function() return false end
C_Map.GetMapInfo = function(id) return {name = "Elwynn Forest", mapType = 3, mapID = id, parentMapID = 0} end C_Map.CanSetUserWaypointOnMap = function() return true end
Enum.UIMapType = {Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6}
W.joined.World = 5
W.wins[1].channels = {"General", 1, "Trade", 2, "LFG", 26, "World", 0, "Community:12:3", 0, "Mine", 0}
W.wins[3].channels, W.wins[3].docked, W.wins[3].shown, W.wins[3].name = {"Mine", 0}, 3, true, "Friends"
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.setOn("chat", true) ns.startModules() tick(1)
ns.saved.chatTabs = true
local told = {} local tell = ns.tell ns.tell = function(title, text) told[#told + 1] = title .. " " .. text return tell(title, text) end
local function own() return SlideUIProfiles.chatTabs[UnitGUID("player")] end
local function keys() local all = {} for key in pairs(own()) do if key:sub(1, 1) == "#" then all[#all + 1] = key end end table.sort(all) return table.concat(all, " ") end
local function heard(i) local all, l = {}, W.wins[i].channels or {} for k = 1, #l, 2 do all[#all + 1] = l[k] end return table.concat(all, " ") end
ns.fitChat()
is("only what you joined yourself, and has no window yet", keys(), "#World")
local id = own()["#World"]
is("a window that hears it and nothing else", W.wins[id].name .. "|" .. heard(id) .. "|" .. #W.wins[id].list, "World|World|0")
is("no longer in General", heard(1), "General Trade LFG Community:12:3 Mine")
ns.saved.chatJoined = "both" ns.fitChat() is("in both", tostring(heard(1):find("World") ~= nil) .. heard(id), "trueWorld")
ns.saved.chatJoined = "general" ns.fitChat() is("only in General", keys() .. tostring(heard(1):find("World") ~= nil) .. tostring(W.wins[id].shown), "truefalse")
ns.saved.chatJoined = "own" ns.fitChat() id = own()["#World"]
is("and back", tostring(id ~= nil) .. heard(id), "trueWorld")
W.wins[1].channels = {"General", 1} ns.fitChat() is("not joined yet at login: the window stays", keys(), "#World")

-- After the reload the game has built it.
for i = 4, id do CHAT(i) end
local frame, tab = _G["ChatFrame" .. id], _G["ChatFrame" .. id .. "Tab"]
for i = 4, id do _G["ChatFrame" .. i].isDocked, _G["ChatFrame" .. i].shown = nil, true end
tab.Text.text = "World"
FCF_OpenTemporaryWindow()
for _, module in ipairs(ns.modules()) do if module.key == "chat" then module.stop() end end
ns.fitChat() ns.startModules() tick(1)
local talk
for _, o in ipairs(allobjs) do
    local f = o.scripts.OnEvent
    if f and debug.getinfo(f).source:find("/Chat.lua") then
        for i = 1, 20 do if debug.getupvalue(f, i) == "noteChannel" then talk = o end end
    end
end
is("hears the channels", talk ~= nil, true)
local function run() for _ = 1, 20 do for _, o in ipairs(allobjs) do local up = o.scripts.OnUpdate if up and debug.getinfo(up).source:find("/Chat.lua") then up(o, 0.05) end end end end
local function say(who, text, name, zone) talk.scripts.OnEvent(talk, "CHAT_MSG_CHANNEL", text, who, "", "5. World", "", "", zone or 0, 5, name or "World") run() end
local function away() return (rect(tab)) < 0 end
local function window() for _, o in ipairs(allobjs) do local f = o.scripts.OnUpdate if f and debug.getinfo(f).source:find("/Chat.lua") then for i = 1, 30 do local n, v = debug.getupvalue(f, i) if n == "windows" then return v[frame] end end end end for i = 1, 60 do local n, v = debug.getupvalue(talk.scripts.OnEvent, i) if n == "noteChannel" then for k = 1, 20 do local m, w = debug.getupvalue(v, k) if m == "windows" then return w[frame] end end end end end
run() is("no tab before somebody writes", away(), true)
say("Bob", "WTS Boots", "Trade - City", 2) is("Trade is not ours", away(), true)
say("Bob", "anyone for Jadefire Run?") is("the tab opens", away(), false)
local w = window()
local calls = false w.call.say = (function(real) return function(on) calls = on return real(on) end end)(w.call.say)
say("Ela", "layer 3 pls") is("new, but it doesn't call", w.news .. tostring(calls), "2false")
is("its name is brighter", w.name.c and w.name.c[1] == ns.COLORS.text[1], true)
say("Ela", "ask " .. UnitName("player"):match("^%S+") .. ", they know") is("somebody names you: now it does", tostring(calls), "true")
tab.scripts.OnClick(tab, "LeftButton") run() is("a click shows it", (rect(frame)) == (rect(ChatFrame1)), true) is("and it is read", w.news .. tostring(calls), "0false")
frame:Say("|Hchannel:channel:5|h[5. World]|h |Hplayer:Old-Spike:5:CHANNEL:5|h[Old Spike]|h: anyone?", "CHAT_MSG_CHANNEL") frame:Draw()
is("no [5] in front, the tab says it", frame.visibleLines[1].text:find("Spike", 1, true) ~= nil and frame.visibleLines[1].text:find("World", 1, true), nil)
ChatFrame1:Say("|Hchannel:channel:4|h[4. LFG]|h |Hplayer:Old-Spike:5:CHANNEL:4|h[Old Spike]|h: LF1M", "CHAT_MSG_CHANNEL") ChatFrame1:Draw()
is("in General it stays", ChatFrame1.visibleLines[1].text:find("LFG", 1, true) ~= nil or ChatFrame1.visibleLines[1].text:find("4", 1, true) ~= nil, true)
if shots then ns.saved.chatFades = false for _, line in ipairs({{"Ela-Salmon", "layer 3 pls"}, {"Hakke-Atshi", "omw"}}) do frame:Say("|Hchannel:channel:5|h[5. World]|h |Hplayer:" .. line[1] .. ":5:CHANNEL:5|h[" .. line[1]:gsub("-", " ") .. "]|h: " .. line[2], "CHAT_MSG_CHANNEL") end run() svg(shots .. "channel.svg", 2) end
local person = CHAT(9) or _G.ChatFrame9
_G.ChatFrame9Tab.Text.text, person.isTemporary, person.isDocked, person.chatType = "Tessa", true, true, "WHISPER"
table.insert(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES, person) FCF_OpenTemporaryWindow() run()
is("a whisper stands behind the channels, though the game had it first", (rect(_G.ChatFrame9Tab)) >= (rect(tab)) + tab.w - 1, true)
table.remove(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES) person.isDocked = nil run()
tab.scripts.OnMouseUp(tab, "RightButton") run() is("right click closes it", away(), true)
say("Bob", "hello?") is("and it stays closed, whoever writes", away(), true)

-- Another one while you play.
W.wins[1].channels = {"General", 1, "Raiders", 0} W.joined.Raiders = 6 told = {}
local after = C_Timer.After C_Timer.After = function(_, f) f() end
tick(4)
talk.scripts.OnEvent(talk, "CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "6. Raiders", "", "", 0, 6, "Raiders")
is("joined now: a window, and it says how it comes", keys() .. " " .. tostring(told[1]), '#Raiders #World One more /reload Then "Raiders" has a tab of its own.')
told = {} talk.scripts.OnEvent(talk, "CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "6. Raiders", "", "", 0, 6, "Raiders") is("said once", #told, 0)
talk.scripts.OnEvent(talk, "CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT", "", "", "6. Raiders", "", "", 0, 6, "Raiders") is("left and joined again at once: stays", keys(), "#Raiders #World")
W.joined.Raiders = nil talk.scripts.OnEvent(talk, "CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT", "", "", "6. Raiders", "", "", 0, 6, "Raiders") is("left: the window is free again", keys(), "#World")
C_Timer.After = after
W.wins[1].channels = {"General", 1}
ns.chatBack() is("switched off: back in General, no window left", heard(1) .. "|" .. keys() .. "|" .. tostring(W.wins[id].shown), "General World||false")
