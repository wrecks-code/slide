-- How long a flight takes: on the flight map, below the clock with and without queues, over a reload, and what a real flight teaches.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (W.forever and "Forever " or "") .. "flights " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL flights " .. tostring(text)) end end
-- The map at Ironforge (6): Stormwind (2) straight, Sentinel Hill (4) over Stormwind, and one no table knows.
local NODES = {{6, "Ironforge, Dun Morogh", "CURRENT"}, {2, "Stormwind, Elwynn", "REACHABLE"}, {4, "Sentinel Hill, Westfall", "REACHABLE"}, {99999, "New Camp, Nowhere", "REACHABLE"}, {5, "Lakeshire, Redridge", "UNREACHABLE"}}
local HOPS = {[2] = {{1, 2}}, [3] = {{1, 2}, {2, 3}}, [4] = {{1, 4}}}
function GetTaxiMapID() return 1415 end
C_TaxiMap = {GetAllTaxiNodes = function() local list = {} for i, node in ipairs(NODES) do list[i] = {slotIndex = i, nodeID = node[1], name = node[2]} end return list end}
function NumTaxiNodes() return #NODES end
function TaxiNodeGetType(slot) return NODES[slot][3] end
function TaxiNodeName(slot) return NODES[slot][2] end
function GetNumRoutes(slot) return HOPS[slot] and #HOPS[slot] or 0 end
function TaxiGetNodeSlot(slot, i, from) return HOPS[slot][i][from and 1 or 2] end
function TakeTaxiNode() end
function TaxiRequestEarlyLanding() end
function TaxiNodeOnButtonEnter() end
FlightMap_FlightPointPinMixin = {OnMouseEnter = function() end} -- the live game has a map of its own
W.flies = false
function GetServerTime() return math.floor(GetTime()) end
function UnitOnTaxi() return W.flies end
UnitFactionGroup = UnitFactionGroup or function() return "Alliance" end
W.inst, W.q, W.combat = nil, {}, false
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "fps" or module.key == "queue" or module.key == "flights" end
local function send(event, ...)
    for _, o in ipairs(allobjs) do
        if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("Flights.lua") then o.scripts.OnEvent(o, event, ...) end
    end
end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD", true, false) send("PLAYER_LOGIN") send("PLAYER_ENTERING_WORLD", true, false) tick(1)
local queue
for _, frame in ipairs(allobjs) do if frame.place and frame.key == "queue" then queue = frame end end
local tips = {}
local plain = GameTooltip.AddDoubleLine
function GameTooltip:AddDoubleLine(one, two, ...) if one == "Flight time" then tips[#tips + 1] = two end return plain(self, one, two, ...) end
local function tip(slot) tips = {} TaxiNodeOnButtonEnter({GetID = function() return slot end}) return table.concat(tips, " ") end
-- What the lines say from the top, each with its place.
local function lines()
    ns.updateQueue()
    local list = {}
    for _, o in ipairs(allobjs) do
        if o.track and o.time and o.name and type(o.name) == "table" and o:IsVisible() and not o.leaving then
            local _, y = ns.rectOf(o)
            list[#list + 1] = {y, (o.name:GetText() or "") .. " " .. (o.time:GetText() or "")}
        end
    end
    table.sort(list, function(a, b) return a[1] > b[1] end)
    for i, one in ipairs(list) do list[i] = one[2] end
    return table.concat(list, " | ")
end
local function settle() for _ = 1, 6 do tick(0.2) for _, o in ipairs(allobjs) do if o.goal and o.scripts.OnUpdate then for _ = 1, 20 do o.scripts.OnUpdate(o, 0.02) end end end end end
local function fly(seconds) for _ = 1, seconds * 5 do tick(0.2) end end

local first, second = ns.FLIGHTS[6]:match(" 2:(%d+)"), ns.FLIGHTS[2]:match(" 4:(%d+)")
local function clock(all, about) return ("%s%d:%02d"):format(about and "~" or "", all / 60, all % 60) end
local function said(all, about) return ("%s%dmin %dsec"):format(about and "~" or "", all / 60, all % 60) end
send("TAXIMAP_OPENED", 0)
is("on the map, from the length of the way", tip(2), clock(first, true))
is("over a stop both ways count", tip(3), clock(first + second, true))
is("nothing where no table knows it", tip(4) .. tip(1) .. tip(5), "")
is("the same on the map of the live game", (function() tips = {} FlightMap_FlightPointPinMixin.OnMouseEnter({taxiNodeData = {slotIndex = 2}}) return tips[1] end)(), clock(first, true))
is("nothing below the clock before", lines(), "")

TakeTaxiNode(2) tick(0.2) is("clicked, not yet in the air", lines(), "")
W.flies = true tick(0.2)
local text = lines()
is("in the air", text == "Stormwind " .. said(first, true) or text == "Stormwind " .. said(first - 1, true), true)
is("the button of the queue isn't there for it", QueueStatusButton.mouse ~= true, true)
-- A queue comes: it stands above, the flight below it, and nothing lies on anything.
W.q[1] = {"queued", "Warsong Gulch", false, "BATTLEGROUND"} ns.updateQueue() settle()
do
    is("a queue stands above it", lines():match("^Warsong Gulch .* | Stormwind ~") ~= nil, true)
    is("with room for both", queue:GetHeight(), 64)
end
W.q[1] = nil ns.updateQueue() settle()
is("alone again it moves up", queue:GetHeight() .. " " .. tostring(lines():find("^Stormwind ~") ~= nil), "32 true")
ns.db.flights = false is("switched off", lines() .. tip(2), "") ns.db.flights = true

-- It lands ten seconds before the table says: from then on that counts, and others are guessed by it.
local spent = first - 10
SlideUIProfiles.flown[UnitGUID("player")].took = {}
local now = GetTime()
W.flies = false tick(0.2) settle()
is("landed", lines(), "")
is("a flight broken off early teaches nothing", tip(2), clock(first, true))
TakeTaxiNode(2) W.flies = true tick(0.2)
local began = GetTime()
while GetTime() - began < spent do tick(0.2) end
W.flies = false tick(0.2)
local own = SlideUIProfiles.flown[UnitGUID("player")]
is("what it took is kept", math.abs((own.took["6>2"] or 0) - spent) <= 1, true)
is("and stands on the map without ~", tip(2), clock(own.took["6>2"]))
is("the next leg is guessed at your pace", tip(3), clock(own.took["6>2"] + second * own.pace[1415], true))

-- Over a reload the time goes on, and lands early where you say so.
TakeTaxiNode(3) W.flies = true tick(0.2)
fly(20)
local left = ns.flying().left
send("PLAYER_LOGOUT")
is("kept for the reload", own.flight ~= nil and own.flight.name, "Sentinel Hill, Westfall")
TaxiRequestEarlyLanding()
is("landing early: the next stop", ns.flying().name .. " " .. tostring(ns.flying().left < left), "Stormwind true")
W.flies = false tick(0.2)
is("which teaches nothing", own.took["6>2>4"], nil)
W.flies = true send("PLAYER_ENTERING_WORLD", false, true) tick(0.2)
is("after a reload it goes on", ns.flying() ~= nil and math.abs(ns.flying().left - left) < 5, true)
W.flies = false tick(0.2) is("and ends", ns.flying(), nil)

-- One no table knows: how long you are up, and the time from then on.
TakeTaxiNode(4) W.flies = true tick(0.2) fly(65)
is("unknown: how long already", lines(), "New Camp 1min 5sec")
W.flies = false tick(0.2) is("known the next time", tip(4), "1:05")
-- You fly faster than before: what was learned at the old pace is forgotten.
TakeTaxiNode(2) W.flies = true tick(0.2) began = GetTime()
while GetTime() - began < own.took["6>2"] * 0.8 and W.flies do tick(0.2) end
W.flies = false tick(0.2)
is("another pace", tostring(own.took["6>99999"]) .. " " .. tostring(own.took["6>2"] < spent * 0.85), "nil true")
-- As a panel of its own it is a row there.
ns.saved.queueSmall = false ns.db.queueSmall = false
TakeTaxiNode(2) W.flies = true tick(0.2) ns.updateQueue()
local row
for _, o in ipairs(allobjs) do if o.note and o.track and o.bar and o:IsVisible() and o.name:GetText() == "Stormwind" then row = o.note:GetText() end end
is("in the bigger panel", row, "Until you land")
