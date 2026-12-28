-- /slide cpu parts: times every script of ours and all that repeats for a minute, puts everything back as it was, and keeps the list.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "measure " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL measure " .. tostring(text)) end end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
SlideUISettings = {welcomed = true} fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

-- Two frames of ours, one of somebody else, one of ours that is protected.
local MT = getmetatable(UIParent).__index
local ran = {tick = 0, event = 0, foreign = 0, guarded = 0, again = 0}
local function newOne(where, guarded) local one = CreateFrame("Frame", nil, UIParent) one.source = "Interface/AddOns/" .. where one.GetObjectType = function() return "Frame" end one.IsProtected = function() return guarded == true end one.IsForbidden = function() return false end return one end
local ours, events, foreign, guarded = newOne("SlideUI/Chat.lua:12"), newOne("SlideUI/Bars.lua]:7"), newOne("Other/Core.lua:3"), newOne("SlideUI/Units.lua:9", true)
local function onUpdate(self, passed) assert(self == ours and passed == 0.5) ran.tick = ran.tick + 1 W.ms = W.ms + 2 end
local function onEvent(self, event, unit) assert(self == events and event == "UNIT_AURA" and unit == "target") ran.event = ran.event + 1 W.ms = W.ms + 6 end
local function other() ran.foreign = ran.foreign + 1 end
local function guard() ran.guarded = ran.guarded + 1 end

-- Pictures that take too long are noted, with whose fault it was.
do
    local watch
    for _, o in ipairs(allobjs) do local call = o.scripts.OnUpdate if call and debug.getinfo(call).source:find("Suite.lua") then for i = 1, 20 do if debug.getupvalue(call, i) == "usual" then watch = o end end end end
    local clock, get = GetTime() + 100, GetTime
    GetTime = function() return clock end
    local function pictures(count, passed) for _ = 1, count do clock = clock + passed watch.scripts.OnUpdate(watch, passed) end watch.scripts.OnUpdate(watch, 0.01) return SlideUIProfiles.hitches and #SlideUIProfiles.hitches or 0 end
    is("smooth: nothing noted", pictures(200, 0.01), 0)
    is("one long picture", pictures(1, 0.18), 1)
    is("says how long and whose", SlideUIProfiles.hitches[1]:find("180 ms, ours ", 1, true) ~= nil and SlideUIProfiles.hitches[1]:find("after a fight", 1, true) == nil, true)
    pictures(200, 0.01) watch.scripts.OnEvent(watch, "PLAYER_REGEN_ENABLED") pictures(150, 0.01) pictures(1, 0.2)
    is("and how long after a fight", SlideUIProfiles.hitches[2]:find("1.7 s after a fight", 1, true) ~= nil, true)
    pictures(200, 0.01) watch.scripts.OnEvent(watch, "LOADING_SCREEN_ENABLED") is("not behind a loading screen", pictures(1, 0.5), 2)
    watch.scripts.OnEvent(watch, "LOADING_SCREEN_DISABLED") is("nor right after it", pictures(1, 0.5), 2)
    pictures(600, 0.01) is("then again", pictures(1, 0.5), 3)
    pictures(200, 0.1) wipe(SlideUIProfiles.hitches) is("few pictures a second are no hitch", pictures(20, 0.12), 0)
    for _ = 1, 70 do pictures(200, 0.01) pictures(1, 0.5) end
    is("only the last of them", #SlideUIProfiles.hitches, 60)
    GetTime = get
end
ours:SetScript("OnUpdate", onUpdate) events:SetScript("OnEvent", onEvent) foreign:SetScript("OnUpdate", other) guarded:SetScript("OnUpdate", guard)
local chain = {ours, events, foreign, guarded}
function EnumerateFrames(last) if not last then return chain[1] end for i, one in ipairs(chain) do if one == last then return chain[i + 1] end end end
W.ms = 0 function debugprofilestop() return W.ms end
ns.repeating = {["Test.lua:5"] = {seconds = 0.5, ticker = {}, call = function() ran.again = ran.again + 1 W.ms = W.ms + 1 end}, ["Gone.lua:1"] = {seconds = 1, ticker = {IsCancelled = function() return true end}, call = function() ran.gone = true end}}
local clock, later, repeats = GetTime(), nil, {}
GetTime = function() return clock end
local After, NewTicker = C_Timer.After, C_Timer.NewTicker
C_Timer.After = function(seconds, call) if seconds == 60 then later = call else return After(seconds, call) end end
C_Timer.NewTicker = function(seconds, call) local one = {seconds = seconds, call = call} repeats[#repeats + 1] = one return {Cancel = function() one.gone = true end} end
C_AddOnProfiler = {IsEnabled = function() return true end, GetAddOnMetric = function() return 0.25 end, GetOverallMetric = function() return 0.5 end, GetApplicationMetric = function() return 8 end}
GetFramerate = function() return 100 end UpdateAddOnMemoryUsage = function() end GetAddOnMemoryUsage = function() return 2048 end

local cards = {} ns.tell = function(head, text) cards[#cards + 1] = head .. ": " .. text end
SlashCmdList.SLIDEUI = SlashCmdList.SLIDEUI
local slash for name, call in pairs(SlashCmdList) do if name:find("SLIDE") then slash = call end end
slash("cpu parts") ns.measureParts()
is("says that it began, once", table.concat(cards, "|"), "Measuring for a minute: Just play on. At the end the game halts for a moment.")
is("others keep their script", foreign:GetScript("OnUpdate") == other and guarded:GetScript("OnUpdate") == guard, true)
for _ = 1, 30 do ours:GetScript("OnUpdate")(ours, 0.5) end
for _ = 1, 60 do events:GetScript("OnEvent")(events, "UNIT_AURA", "target") end
for _, one in ipairs(repeats) do for _ = 1, 20 do one.call() end end
clock = clock + 60 later()
local kept = SlideUIProfiles.costParts
local function line(i) local one = kept.list[i] return one and ("%s %.1f/s %.1f ms"):format(one.part, one.times, one.took) or "" end
is("an event", line(1), "Bars:7 UNIT_AURA 1.0/s 6.0 ms") is("what repeats", line(2), "Test.lua:5 repeats 2.0/s 2.0 ms") is("every frame", line(3), "Chat:12 OnUpdate 0.5/s 1.0 ms") is("nothing else", #kept.list, 3)
is("ten times, and nothing that has ended", ran.again == 10 and not ran.gone, true)
is("the whole of a second", kept.whole, 25) is("the parts of it", kept.parts, 9) is("memory", kept.memory, 2)
is("all is back", ours:GetScript("OnUpdate") == onUpdate and events:GetScript("OnEvent") == onEvent, true)
is("both timers end", repeats[1].gone and repeats[2].gone, true)
is("says it in the chat", cards[2] .. "|" .. cards[3], "Measured: 25.0 ms of each second, 2.0 MB|Bars:7 UNIT_AURA: 6.00 ms, 1 times")
C_Timer.After, C_Timer.NewTicker = After, NewTicker

-- What repeats is known by its line.
debugstack = function() return "[Interface/AddOns/SlideUI/Score.lua]:304: in function <...>" end
ns.every(1, function() end) is("known by its line", ns.repeating["Score:304"] ~= nil, true)
print("measure done")
