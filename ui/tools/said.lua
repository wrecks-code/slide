-- What people write, to click: who is invited, which numbers are a place, who is looking for somebody. And what must stay plain text.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "said " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL said " .. tostring(text)) end end
Enum.UIMapType = {Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6}
local MAPS = {[947] = {name = "Azeroth", mapType = 1, parentMapID = 0}, [37] = {name = "Elwynn Forest", mapType = 3, parentMapID = 947},
    [40] = {name = "Fargodeep Mine", mapType = 5, parentMapID = 37}, [52] = {name = "Westfall", mapType = 3, parentMapID = 947}, [600] = {name = "Deadmines", mapType = 4, parentMapID = 947}}
for id, info in pairs(MAPS) do info.mapID = id end
C_Map.GetMapInfo = function(id) return MAPS[id] end
C_Map.GetFallbackWorldMapID = function() return 947 end
C_Map.GetMapChildrenInfo = function() return {MAPS[37], MAPS[52]} end
C_Map.CanSetUserWaypointOnMap = function(id) return MAPS[id].mapType == 3 end
UiMapPoint = {CreateFromCoordinates = function(map, x, y) return ("%d %.3f %.3f"):format(map, x, y) end}
C_SuperTrack = C_SuperTrack or {}
C_SuperTrack.SetSuperTrackedUserWaypoint = function(on) W.tracked = on end
C_Map.SetUserWaypoint = function(point) W.point = point return true end
C_PartyInfo, C_BattleNet = C_PartyInfo or {}, C_BattleNet or {}
C_PartyInfo.InviteUnit = function(name) W.invited = name end
C_BattleNet.InviteFriend = function(id) W.invited = id end
ChatFrameUtil = ChatFrameUtil or {}
ChatFrameUtil.SendTellWithMessage = function(name, text) W.tell = name .. ": " .. text end
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.InChatMessagingLockdown = function() return W.locked == true end
IsInGroup = function() return W.grouped == true end
UnitIsGroupLeader = function() return W.leads == true end
UnitIsGroupAssistant = function() return false end
UnitInParty = function(name) return name == "Mate" end
BNET_CLIENT_WOW, WOW_PROJECT_ID = "WoW", WOW_PROJECT_ID or 1
C_BattleNet.GetAccountInfoByID = function(id)
    return {gameAccountInfo = {clientProgram = id == 7 and "WoW" or "Hero", wowProjectID = WOW_PROJECT_ID, gameAccountID = 70 + id, characterName = "Bobbo"}}
end
W.map = 40
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.setOn("chat", true) ns.startModules() tick(1)

local function go(map) W.map = map for _, o in ipairs(allobjs) do if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("/Words.lua") then o.scripts.OnEvent(o) end end end
go(false) -- right after the login the game doesn't know yet
W.map = 40
-- Every link as <what it does|what is seen>.
local function say(text, kind, name, when)
    local line = ns.chatWords("|Hplayer:" .. (name or "Ann-Lee") .. ":5:X|hAnn|h: " .. text, "CHAT_MSG_" .. (kind or "GUILD"), when or GetTime())
    return (line:gsub("^.-|h.-|h: ", ""):gsub("|cff6fb1ff|Haddon:SlideUI:(.-)|h%[(.-)%]|h|r", "<%1|%2>"))
end
local INV = "invite:Ann-Lee"
for _, one in ipairs({{"inv", "<@|inv>"}, {"hey, inv pls", "hey, <@|inv> pls"}, {"can I get an INVITE?", "can I get an <@|INVITE>?"}, {"(inv)", "(<@|inv>)"}, {"inv!!", "<@|inv>!!"},
    {"inv me, or reinv", "<@|inv> me, or <@|reinv>"}, {"+inv", "+<@|inv>"}, {"invisible inventory", "invisible inventory"}, {"discord.gg/inv", "discord.gg/inv"}, {"inv-tab", "inv-tab"},
    {"see |Hitem:1|h[inv]|h", "see |Hitem:1|h[inv]|h"}, {"Einladung inv bitte", "Einladung <@|inv> bitte"}}) do
    is(one[1], say(one[1]), (one[2]:gsub("@", INV)))
end
local HERE = "way:37:"
for _, one in ipairs({{"rare up at 42, 16, hurry", "rare up at <@42:16|42, 16>, hurry"}, {"42,16", "<@42:16|42,16>"}, {"37.4 85.1", "<@37.4:85.1|37.4 85.1>"}, {"(37.4, 85.1)", "(<@37.4:85.1|37.4, 85.1>)"},
    {"37,4 85,1.", "<@37.4:85.1|37,4 85,1>."}, {"37.4/85.1", "<@37.4:85.1|37.4/85.1>"}, {"chest at 42 16", "chest at <@42:16|42 16>"}, {"coords: 7 63", "coords: <@7:63|7 63>"},
    {"I am at /way 37.4 85.1", "I am at <@37.4:85.1|/way 37.4 85.1>"}, {"/way 37 85 the cave", "<@37:85|/way 37 85> the cave"}, {"/way Westfall 42.1, 16.2 boss", "<way:52:42.1:16.2|/way Westfall 42.1, 16.2> boss"},
    {"/way #52 42.1 16.2", "<way:52:42.1:16.2|/way #52 42.1 16.2>"}, {"/way Nowhere 42.1 16.2", "/way Nowhere 42.1 16.2"}, {"42, 16 and 50, 60", "<@42:16|42, 16> and <@50:60|50, 60>"},
    {"LFW Tailoring, 5/5", "LFW Tailoring, 5/5"}, {"raid at 20:00", "raid at 20:00"}, {"10,15 g each", "10,15 g each"}, {"10,15g", "10,15g"}, {"20, 25, 30", "20, 25, 30"}, {"we are at 38/40", "we are at 38/40"},
    {"142, 16", "142, 16"}, {"42, 160", "42, 160"}, {"patch 12.0.5", "patch 12.0.5"}, {"12.5k 13.5k", "12.5k 13.5k"}, {"I have 20 30 slot bags", "I have 20 30 slot bags"}, {"5, 6 or 7 people", "5, 6 or 7 people"}}) do
    is(one[1], say(one[1]), (one[2]:gsub("@", HERE)))
end
for _, one in ipairs({{"LFM Scholo, need tank", "<@|LFM> Scholo, need tank"}, {"LF1M DPS Jadefire Run", "<@|LF1M DPS> Jadefire Run"}, {"lf2m", "<@|lf2m>"}, {"LF tank and heal", "<@|LF tank> and heal"}, {"LF 2 dps", "<@|LF 2 dps>"},
    {"LFW Tailoring", "LFW Tailoring"}, {"LFG Scholo", "LFG Scholo"}, {"LF enchanter", "LF enchanter"}, {"self made", "self made"}}) do
    is(one[1], say(one[1], "CHANNEL"), (one[2]:gsub("@", "answer:Ann-Lee")))
end

-- Who and where
is("in your group nobody has to be invited", say("inv at 42, 16", "PARTY"), "inv at <way:37:42:16|42, 16>")
is("nor yourself", say("inv LFM", "GUILD", UnitName("player")), "inv LFM")
is("nor who is with you already", say("inv", "WHISPER", "Mate"), "inv")
is("not what you wrote to somebody", say("inv", "WHISPER_INFORM"), "inv")
is("nor what the game says", say("inv", "SYSTEM"), "inv")
W.grouped = true is("only where you may invite", say("inv"), "inv")
W.leads = true is("the leader may", say("inv"), "<" .. INV .. "|inv>") W.grouped, W.leads = nil, nil
W.locked = true is("no answer while chat is locked", say("LFM"), "LFM") W.locked = nil
local bn = "|HBNplayer:|Kq1|k:%d:9:BN_WHISPER:|Kq1|k|h|Kq1|k|h: inv"
is("a Battle.net friend in this game", ns.chatWords(bn:format(7), "CHAT_MSG_BN_WHISPER", 0):match("SlideUI:(.-)|h"), "friend:7")
is("not in another one", ns.chatWords(bn:format(8), "CHAT_MSG_BN_WHISPER", 0):match("SlideUI:(.-)|h"), nil)
local before = GetTime() tick(5) go(52) tick(5)
is("another zone since: it counts where you were", say("42, 16", nil, nil, before), "<way:37:42:16|42, 16>") is("and here from now on", say("42, 16"), "<way:52:42:16|42, 16>")
go(600) is("no map to mark: plain text", say("42, 16"), "42, 16") go(52)
ns.db.chatWords = false is("switched off", say("inv 42, 16 LFM"), "inv 42, 16 LFM") ns.db.chatWords = true

-- In a real line, with colours and names, beside a web address.
local whole = ns.chatText("|Hchannel:channel:4|h[4. LookingForGroup]|h |Hplayer:Ann-Lee:5:CHANNEL:4|h[|cffff7c0aAnn|r]|h: LF1M at 42, 16 www.a.de", false, "CHAT_MSG_CHANNEL", GetTime())
is("all in one line", select(2, whole:gsub("|Haddon:SlideUI:", "")), 3)
is("the name stays a name", whole:find("|Hplayer:Ann-Lee:5:CHANNEL:4|h", 1, true) ~= nil, true)

-- The mouse
GameTooltip.AddLine = function(self, text) self.lines[#self.lines + 1] = text end
local function tip(link, done) GameTooltip.lines = {} local ours = ns.tipWord(ChatFrame1, link, done) return ours and table.concat(GameTooltip.lines, " / "):gsub("|T.-|t", "+") or "none" end
is("says who", tip("addon:SlideUI:invite:Ann"), "Invite Ann / Click: into your group")
is("says which friend", tip("addon:SlideUI:friend:7"), "Invite Bobbo / Click: into your group")
is("says where", tip("addon:SlideUI:way:52:42:16"), "42, 16  Westfall / Click: mark it on the map")
is("says whom to answer", tip("addon:SlideUI:answer:Ann"), "Answer Ann / Click: writes it for you, you send it")
is("not for web addresses", tip("addon:SlideUI:url:a.de/b"), "none") is("nor for items", tip("item:5"), "none")
ns.clickWord("addon:SlideUI:invite:Ann-Lee") is("invites", W.invited, "Ann-Lee")
ns.clickWord("addon:SlideUI:friend:7") is("invites the friend's character", W.invited, 77)
ns.clickWord("addon:SlideUI:way:52:42.5:16") is("marks", W.point .. tostring(W.tracked), "52 0.425 0.160true")
ns.clickWord("addon:SlideUI:answer:Ann-Lee") is("writes, and only that", W.tell and W.tell:find("^Ann%-Lee: .+, inv%?$") ~= nil, true)
print("said, the answer: " .. ns.introduce())
