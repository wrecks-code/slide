-- How long a flight takes: on the flight map for the point under the mouse, and below the clock until you land (Reminders.lua draws
-- it there, with the queues). The game tells no times. FlightData.lua has them from the length of each way, and what you have flown
-- once counts instead. Everybody's own, as some fly faster than others.
local _, ns = ...
local readable = ns.readable
local LANDS = 10 -- seconds from the click until you must be in the air
local OTHER = 0.08 -- the same way took that much longer or shorter than before: you fly at another pace now
local ways = {} -- [point on the open flight map] = the way to it: numbers of the points it goes through, names = theirs, map
local clicked, flight -- the way you clicked. The one you are on: way, began, whole = seconds or nil, sure, name; early, again: teaches nothing
local ticker

local function mine()
    SlideUIProfiles.flown = SlideUIProfiles.flown or {}
    local me = UnitGUID("player")
    SlideUIProfiles.flown[me] = SlideUIProfiles.flown[me] or {took = {}, pace = {}}
    return SlideUIProfiles.flown[me]
end

local function key(way, from, to)
    return table.concat(way, ">", from or 1, to or #way)
end

-- From one point to the next as the data has it.
local function hop(way, i)
    local line = ns.FLIGHTS[way[i - 1]]
    return line and tonumber(line:match(" " .. way[i] .. ":(%d+)"))
end

local function written(way)
    local whole = 0
    for i = 2, #way do
        whole = whole and hop(way, i) and whole + hop(way, i)
    end
    return whole
end

-- Seconds up to one of its points, and whether you have flown exactly that before.
local function lasts(way, to)
    local own, whole = mine(), 0
    to = to or #way
    if own.took[key(way, 1, to)] then
        return own.took[key(way, 1, to)], true
    end
    for i = 2, to do
        local part = own.took[key(way, i - 1, i)] or hop(way, i) and hop(way, i) * (own.pace[way.map] or 1)
        if not part then
            return nil, false
        end
        whole = whole + part
    end
    return whole, false
end

local function read()
    wipe(ways)
    local map, numbers = GetTaxiMapID(), {}
    for _, point in ipairs(map and C_TaxiMap.GetAllTaxiNodes(map) or {}) do
        numbers[point.slotIndex] = point.nodeID
    end
    for slot = 1, NumTaxiNodes() do
        if TaxiNodeGetType(slot) == "REACHABLE" then
            local way = {map = map or 0, names = {}}
            for i = 0, GetNumRoutes(slot) do
                local at = TaxiGetNodeSlot(slot, math.max(i, 1), i == 0)
                way[i + 1], way.names[i + 1] = numbers[at] or TaxiNodeName(at), TaxiNodeName(at)
            end
            ways[slot] = #way > 1 and way or nil
        end
    end
end

local function learn(spent)
    local own, way = mine(), flight.way
    if flight.early or flight.again or flight.whole and (spent < flight.whole * 0.6 or spent > flight.whole * 1.6) then
        return -- somebody may have summoned you
    end
    local before, data = own.took[key(way)], written(way)
    if before and math.abs(spent / before - 1) > OTHER then
        wipe(own.took)
        wipe(own.pace)
    end
    own.took[key(way)] = math.floor(spent + 0.5)
    if data and data > 0 then
        own.pace[way.map] = spent / data
    end
end

local function stop()
    ticker:Cancel()
    ticker, clicked, flight = nil, nil, nil
    ns.updateQueue()
end

local function look()
    local flies = readable(UnitOnTaxi("player")) == true
    if flight and not flies then
        learn(GetTime() - flight.began)
        stop()
    elseif flies and not flight then
        local whole, sure = lasts(clicked)
        flight = {way = clicked, began = GetTime(), whole = whole, sure = sure, name = clicked.names[#clicked]}
        ns.updateQueue()
    elseif not flight and GetTime() - clicked.at > LANDS then
        stop()
    end
end

local function watch()
    ticker = ticker or ns.every(0.2, look)
end

-- What stands below the clock, in the words of a queue there.
function ns.flying()
    if not flight or not ns.db.flights then
        return nil
    end
    local spent = GetTime() - flight.began
    local animal = "Interface\\Icons\\Ability_Mount_" .. (UnitFactionGroup("player") == "Horde" and "Wyvern_01" or "Gryphon_01")
    return {name = flight.name:match("^[^,]+"), icon = animal, state = "flight", sure = flight.sure, left = flight.whole and math.max(flight.whole - spent, 0),
        spent = spent, share = flight.whole and math.min(spent / flight.whole, 1)}
end

local function tell(slot)
    local whole, sure = nil, nil
    if ns.db.flights and ways[slot] then
        whole, sure = lasts(ways[slot])
    end
    if whole then
        GameTooltip:AddDoubleLine("Flight time", ("%s%d:%02d"):format(sure and "" or "~", whole / 60, whole % 60), nil, nil, nil, 1, 1, 1)
        GameTooltip:Show()
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "TAXIMAP_OPENED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, _, reloaded)
    if event == "TAXIMAP_OPENED" then
        read()
    elseif event == "PLAYER_LOGOUT" then
        mine().flight = flight and {way = flight.way, spent = GetTime() - flight.began, at = GetServerTime(), whole = flight.whole, sure = flight.sure, name = flight.name, early = flight.early} or nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        local last = mine().flight
        mine().flight = nil
        if last and not flight and readable(UnitOnTaxi("player")) == true then
            -- With a reload you flew on, else you go on where you were.
            last.began, last.again = GetTime() - last.spent - (reloaded and GetServerTime() - last.at or 0), true
            flight = last
            watch()
            ns.updateQueue()
        end
    else
        hooksecurefunc("TakeTaxiNode", function(slot)
            if ways[slot] and not flight then
                clicked = ways[slot]
                clicked.at = GetTime()
                watch()
            end
        end)
        if TaxiRequestEarlyLanding then
            hooksecurefunc("TaxiRequestEarlyLanding", function() -- at the next point on the way
                if not flight or flight.early then
                    return
                end
                local spent, way, to = GetTime() - flight.began, flight.way, #flight.way
                for i = #way, 2, -1 do
                    to = (lasts(way, i) or 0) > spent and i or to
                end
                flight.early, flight.name = true, way.names[to]
                flight.whole, flight.sure = lasts(way, to)
                ns.updateQueue()
            end)
        end
        if TaxiNodeOnButtonEnter then
            hooksecurefunc("TaxiNodeOnButtonEnter", function(button) tell(button:GetID()) end)
        elseif TaxiButtonMixin then
            hooksecurefunc(TaxiButtonMixin, "OnEnter", function(button) tell(button:GetID()) end)
        end
        EventUtil.ContinueOnAddOnLoaded("Blizzard_FlightMap", function()
            hooksecurefunc(FlightMap_FlightPointPinMixin, "OnMouseEnter", function(pin) tell(pin.taxiNodeData.slotIndex) end)
        end)
    end
end)

ns.module({key = "flights", name = "Flights", label = "Flight time", text = "How long a flight takes, on the flight map and below FPS and ping until you land.", switches = {"flights"}})
