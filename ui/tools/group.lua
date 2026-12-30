-- Retail: the group in a dungeon, in the open world and in an arena, and a raid. Which frames show, and when the game's own are back.
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "group " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL group " .. tostring(text)) end end
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "party" or module.key == "raid" or module.key == "enemies" end
local anchors, last = {}, 0
C_UnitAuras.AddPrivateAuraAnchor = function(args) last = last + 1 anchors[last] = args.unitToken return last end
C_UnitAuras.RemovePrivateAuraAnchor = function(id) assert(anchors[id], "no such anchor") anchors[id] = nil end
local function bosses()
    local list = {}
    for _, unit in pairs(anchors) do list[#list + 1] = unit end
    table.sort(list)
    return table.concat(list, " ")
end
for _, name in ipairs({"CompactPartyFrame", "PartyFrame", "CompactRaidFrameManager", "CompactRaidFrameContainer"}) do
    _G[name] = CreateFrame("Frame", name, UIParent)
end
FrameSortApi = nil -- the order is ours
local size, raid = 0, false
IsInGroup, IsInRaid = function() return size > 0 end, function() return raid end
local exists = UnitExists
UnitExists = function(unit)
    local kind, number = unit:match("^(%a+)(%d+)$")
    if kind == "party" then return tonumber(number) < size and not raid end
    if kind == "raid" then return raid and tonumber(number) <= size end
    return exists(unit)
end
GetRaidRosterInfo = function(i) if raid and i <= size then return "raid" .. i, 0, math.ceil(i / 5) end end
UnitName = function(unit) return unit end
W.roles = {party3 = "HEALER", party4 = "TANK"}
local function go(place, many, isRaid)
    W.inst, size, raid, W.five = place, many, isRaid or false, many == 5
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE"}) do
        for _, o in ipairs(allobjs) do
            local hear = o.scripts.OnEvent
            local from = hear and debug.getinfo(hear).source or ""
            if from:find("Raid.lua") or from:find("Frames.lua") then hear(o, event) end
        end
    end
    for _ = 1, 4 do tick(1) end
end
local function rows()
    local list = {}
    for _, block in ipairs(ns.frameGroups.party.blocks) do
        if visible(block.click) then list[#list + 1] = block.unit end
    end
    return table.concat(list, " ")
end
local function theirs(frame) return visible(frame) end
fire("PLAYER_LOGIN")
go(nil, 0)
is("alone", rows(), "")
is("alone: the game's own are where they were", theirs(PartyFrame), true)
local high = {}
for _, place in ipairs({{"party", "dungeon"}, {nil, "outside"}}) do
    go(place[1], 5)
    is(place[2] .. ": everybody but you, in your order", rows(), "party3 party4 party1 party2")
    is(place[2] .. ": without the game's own", theirs(CompactPartyFrame) or theirs(PartyFrame), false)
    CompactRaidFrameManager.collapsed = true tick(0.2)
    is(place[2] .. ": marks and countdowns stay, only hinted at", tostring(theirs(CompactRaidFrameManager)) .. CompactRaidFrameManager:GetAlpha(), "true0.3")
    CompactRaidFrameManager.collapsed = false tick(0.2) is(place[2] .. ": unfolded one sees them", CompactRaidFrameManager:GetAlpha(), 1)
    is(place[2] .. ": no trinket", ns.frameGroups.party.blocks[1].trinket:IsShown(), false)
    is(place[2] .. ": what bosses do", bosses(), "party1 party2 party3 party4")
    local function lows() local list = {} for i, block in ipairs(ns.frameGroups.party.blocks) do if visible(block.click) then list[#list + 1] = math.floor(select(2, rect(block.click)) + 0.5) end end return list end
    local all = lows()
    go(place[1], 2)
    is(place[2] .. ": one alone has the lowest row, right above you", table.concat(lows(), " "), tostring(all[4]))
    go(place[1], 3)
    is(place[2] .. ": two fill it from below", table.concat(lows(), " "), all[3] .. " " .. all[4])
    go(place[1], 5)
    is(place[2] .. ": and all of them as before", table.concat(lows(), " "), table.concat(all, " "))
    is(place[2] .. ": your pet is below your own frame", visible(ns.frameGroups.party.pet.click), false)
    high[1] = select(4, rect(ns.frameGroups.party.holder))
end
go("arena", 3)
is("arena: you among them", rows(), "player party1 party2")
is("arena: from above", select(2, rect(ns.frameGroups.party.holder)) + select(4, rect(ns.frameGroups.party.holder)) - select(2, rect(ns.frameGroups.party.blocks[1].click)) < 40, true)
is("arena: trinkets", ns.frameGroups.party.blocks[1].trinket:IsShown(), true)
is("arena: no boss", bosses(), "")
is("arena: your pet too", ns.frameGroups.party.pet.click.watch, true)
is("arena: a row less", select(4, rect(ns.frameGroups.party.holder)) < high[1], true)
is("arena: without the game's panel", theirs(CompactRaidFrameManager), false)
go("party", 5)
ns.saved.partyOutside = false
ns.apply() tick(1) tick(1)
is("switched off: none", rows(), "")
is("switched off: the game's own", theirs(PartyFrame), true)
go("arena", 3)
is("switched off: arenas have them", rows(), "player party1 party2")
ns.saved.partyOutside = true

local raiders = ns.frameGroups.raid
go("party", 5)
W.combat = true
go("party", 5)
is("in a fight they stay", ns.frameGroups.party.holder:GetAlpha(), 1)
go("raid", 20, true)
is("a raid in the middle of a fight: the party goes out of sight", ns.frameGroups.party.holder:GetAlpha(), 0)
W.combat = false
go("raid", 20, true)
is("a raid", raiders.live, true)
is("the party is back in sight for the next time", ns.frameGroups.party.holder:GetAlpha(), 1)
is("no party in it", rows(), "")
is("without the game's own", theirs(CompactRaidFrameContainer), false)
is("whatever a boss does, to those who come in a fight too", select(2, bosses():gsub("raid", "")), 40)
ns.saved.raidOutside = false
ns.apply() tick(1)
is("switched off", raiders.live, false)
is("the game's own again", theirs(CompactRaidFrameContainer), true)
is("and no boss", bosses(), "")
ns.saved.raidOutside = true
go("arena", 3, true)
is("none in an arena, even where the team counts as a raid", raiders.live, false)
is("nor the game's own", theirs(CompactRaidFrameContainer), false)
ns.saved.raidOutside = false
go("raid", 20, true)
is("the game's own are back afterwards", theirs(CompactRaidFrameContainer), true)
go("pvp", 40, true)
is("battlegrounds have them anyway", raiders.live, true)
is("without bosses", bosses(), "")
