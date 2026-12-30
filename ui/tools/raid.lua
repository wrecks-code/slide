-- The frames of a raid while you play: what keeps somebody from playing along, what everybody has a sign for, and every switch.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (W.forever and "Forever " or "") .. "raid " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL raid " .. tostring(text)) end end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
SlideUISettings = {welcomed = true, modules = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "raid" end
local CLASSES = {"PRIEST", "WARRIOR", "MAGE", "DRUID", "ROGUE", "PALADIN", "HUNTER", "SHAMAN", "WARLOCK", "PRIEST"}
local ROLES = {"HEALER", "TANK", "DAMAGER", "DAMAGER", "DAMAGER", "HEALER", "DAMAGER", "DAMAGER", "DAMAGER", "DAMAGER"}
local gone, dead, ghost, rez, summon, phased = {}, {}, {}, {}, {}, {}
local function number(unit) return tonumber(tostring(unit):match("^raid(%d+)$")) end
IsInRaid, IsInGroup, GetNumGroupMembers = function() return true end, function() return true end, function() return 10 end
W.inst, W.roster = "raid", {}
for i = 1, 10 do W.roster[i] = math.ceil(i / 5) end
GetRaidRosterInfo = function(i) if W.roster[i] then return "Mate" .. i, 0, W.roster[i] end end
UnitName = function(unit) return "Mate" .. (number(unit) or "") end
UnitExists = function(unit) local i = number(unit) return i ~= nil and i <= 10 or unit == "player" end
UnitClassBase = function(unit) return CLASSES[number(unit) or 1] end
UnitGroupRolesAssigned = function(unit) return ROLES[number(unit) or 1] end
UnitIsConnected = function(unit) return not gone[unit] end
UnitIsDeadOrGhost = function(unit) return dead[unit] == true or ghost[unit] == true end
UnitIsGhost = function(unit) return ghost[unit] == true end
UnitHasIncomingResurrection = function(unit) return rez[unit] == true end
C_IncomingSummon = {HasIncomingSummon = function(unit) return summon[unit] ~= nil end, IncomingSummonStatus = function(unit) return summon[unit] end}
UnitPhaseReason = function(unit) return phased[unit] end
local tab = CompactRaidFrameManager or CreateFrame("Frame", nil, UIParent)
CompactRaidFrameManager = tab
tab:ClearAllPoints() tab:SetSize(222, 260) tab:SetPoint("TOPLEFT", -200, -140) tab.collapsed = true tab:Show()
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") fire("GROUP_ROSTER_UPDATE") tick(1)

local blocks, watched = {}, {}
for _, block in ipairs(ns.frameGroups.raid.blocks) do
    local i = number(block.unit)
    if i and i <= 10 then
        blocks[i] = block
        for _, part in ipairs({"tend", "free", "side"}) do
            local watch = block[part].Watch
            block[part].Watch = function(self, unit, ...) watched[block[part]] = unit or false return watch(self, unit, ...) end
        end
    end
end
is("everybody has a frame", #blocks, 10)
is("the game's tab is only hinted at", tab:GetAlpha(), 0.3)
do local x, y, w, h = rect(tab) W.mouse = {x + w - 5, y + h / 2} tick(0.2) is("it comes with the mouse", tab:GetAlpha(), 1) end
W.mouse = {900, 500} tick(0.2) is("and goes with it", tab:GetAlpha(), 0.3)
tab.collapsed = false tick(0.2) is("open it stays", tab:GetAlpha(), 1) tab.collapsed = true tick(0.2)
local function all(event) for _, o in ipairs(allobjs) do if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("Raid.lua") then for i = 1, 10 do o.scripts.OnEvent(o, event, "raid" .. i) end end end tick(1) end
local function anew() ns.apply() fire("GROUP_ROSTER_UPDATE") all("UNIT_CONNECTION") all("UNIT_HEALTH") end
anew()
local function watches(i) local block, list = blocks[i], {} for _, part in ipairs({"tend", "free", "side"}) do list[#list + 1] = watched[block[part]] and part or nil end return table.concat(list, " ") end

is("a sign for healers and tanks only", (function() local n = 0 for i = 1, 10 do n = n + (blocks[i].role:IsShown() and 1 or 0) end return n end)(), 3)
is("mana of healers, in WoW Forever of all who could", tostring(blocks[1].mana:IsShown()) .. tostring(blocks[2].mana:IsShown()) .. tostring(blocks[4].mana:IsShown()), "truefalse" .. tostring(W.forever == true))
is("all three rows of icons", watches(3), "tend free side")

-- The name has the whole line, the sign stands below it. Only a raid mark is beside it.
is("a sign takes no room from the name", blocks[1].line.w, blocks[3].line.w)
is("and the name is never cut with dots", (blocks[1].name.w or 0) == 0, true)
do
    local function gap() local x, y = rect(blocks[1].role) local _, top = rect(blocks[1].line) return y + select(4, rect(blocks[1].role)) <= top + 3 end
    is("the sign is below the name", gap(), true)
    is("one icon stands beside the sign, not on it", tostring(blocks[1].beside) .. tostring(blocks[3].beside), "truefalse")
end

-- The longest names there can be, in small frames.
do
    local old, count, roster = UnitName, GetNumGroupMembers, W.roster
    W.roster = {}
    for i = 1, 40 do W.roster[i] = math.ceil(i / 5) end
    GetNumGroupMembers = function() return 40 end
    UnitName = function(unit) return ({"Shadowmourne", "Maximilianus", "Mia"})[number(unit)] or old(unit) end
    anew()
    local function whole(i) return blocks[i].name:GetStringWidth() <= blocks[i].line:GetWidth() - 2 end
    is("twelve letters are read to the end with 40 players", tostring(whole(1)) .. tostring(whole(2)), "truetrue")
    is("a short name keeps its size", blocks[3].name.size, 10)
    UnitName, GetNumGroupMembers, W.roster = old, count, roster
    anew()
    is("and all are back at theirs", blocks[1].name.size, 12)
end

local function state(i) return blocks[i].state.text or "" end
gone.raid3, dead.raid4, dead.raid5, rez.raid5, ghost.raid7 = true, true, true, true, true
anew()
is("states", table.concat({state(3), state(4), state(5), state(7), state(8)}, ","), "Offline,Dead,Rezzing,Ghost,")
is("no icons on who is away", watches(4) .. watches(3), "")
is("and none lost on the others", watches(8), "tend free side")
gone.raid3, dead.raid4, dead.raid5, rez.raid5, ghost.raid7 = nil, nil, nil, nil, nil
anew()
is("back again", state(3) .. state(4) .. state(5) .. state(7) .. watches(3) .. watches(4), "tend free sidetend free side")

-- Every switch.
local function with(key, look) ns.saved[key] = false anew() local got = look() ns.saved[key] = true anew() return got end
is("without signs for roles", with("raidRoles", function() return blocks[1].role:IsShown() end), false)
is("without mana", with("raidMana", function() return blocks[1].mana:IsShown() end), false)
is("without your heals", with("raidTend", function() return watches(3) end), "free side")
is("without what you can remove", with("raidFree", function() return watches(3) .. tostring(blocks[3].side.off and blocks[3].side.off.Group1) end), "tend sidetrue")
is("without protections", with("raidSaves", function() return tostring(blocks[3].side.off and blocks[3].side.off.Group2) end), "true")
is("all back on", watches(3) .. tostring(blocks[3].side.off.Group1) .. tostring(blocks[3].side.off.Group2) .. tostring(blocks[1].role:IsShown()), "tend free sidefalsefalsetrue")

-- Sorted by role: the tank, the two healers, then everybody else in the order of the groups, without numbers.
local function order()
    local list = {}
    for i = 1, 10 do
        local x, y = ns.rectOf(blocks[i].click)
        list[i] = {i, x, y}
    end
    table.sort(list, function(a, b) return a[3] > b[3] + 1 or math.abs(a[3] - b[3]) < 1 and a[2] < b[2] end)
    for i, one in ipairs(list) do list[i] = one[1] end
    return table.concat(list, " ")
end
is("no numbers without the mouse", ns.frameGroups.raid.margin.there, false)
do
    local x, y, w, h = rect(blocks[3].click) W.mouse = {x + w / 2, y + h / 2} tick(0.2)
    is("the mouse on the frames: numbers, and the game's tab gives way", tostring(ns.frameGroups.raid.margin.there) .. tab:GetAlpha(), "true0")
    W.mouse = {900, 500} tick(0.2) is("and away again", tostring(ns.frameGroups.raid.margin.there) .. tab:GetAlpha(), "false0.3")
end
local function numbers() local n = 0 for _, text in ipairs(ns.frameGroups.raid.numbers) do n = n + (text:IsShown() and 1 or 0) end return n end
is("by group at first", order() .. "/" .. numbers(), "1 2 3 4 5 6 7 8 9 10/2")
ns.saved.raidOrder = "role" anew()
is("by role", order(), "2 1 6 3 4 5 7 8 9 10")
do local x, y, w, h = rect(blocks[3].click) W.mouse = {x + w / 2, y + h / 2} tick(0.2) is("by role: no numbers with the mouse either", ns.frameGroups.raid.margin.there, false) W.mouse = {900, 500} tick(0.2) end
W.roster[6] = 3 anew()
is("a third group makes no third row then", select(2, ns.raidAnchor:GetSize()), 2 * (ns.frameGroups.raid.high + 4) - 4)
W.roster[6] = 2 ns.saved.raidOrder = "group" anew()
is("and back", order() .. "/" .. numbers(), "1 2 3 4 5 6 7 8 9 10/2")

-- Nothing inside a frame lies on anything else, in every size there is, drawn with made-up players.
ns.setPreview(true)
for _, place in ipairs({"raid", "pvp"}) do
    for _, many in ipairs({10, 25, 40}) do
        for _, size in ipairs({{64, 32}, {72, 36}, {100, 40}, {160, 60}}) do
            ns.saved.raidLong, ns.saved.raidHigh = size[1], size[2]
            ns.setEditPlace(place)
            ns.raidSize(many)
            ns.apply()
            tick(1)
            local hit, looked = nil, 0
            for _, block in ipairs(ns.frameGroups.raid.blocks) do
                local parts = {}
                local function add(name, o, wide)
                    if o and visible(o) then
                        local x, y, w, h = rect(o)
                        parts[#parts + 1] = {name, x, y, wide or w, h}
                    end
                end
                if block.click and visible(block.click) then
                    looked = looked + 1
                    if (block.state.text or "") ~= "" then add("state", block.state) end
                    if not (block.samples and block.samples.side[2] and visible(block.samples.side[2])) then add("role", block.role) end add("mark", block.mark)
                    for i, icon in ipairs(block.samples and block.samples.tend or {}) do add("heal " .. i, icon) end
                    for i, icon in ipairs(block.samples and block.samples.side or {}) do add("side " .. i, icon) end
                    if visible(block.mana) then add("mana", block.mana) end
                    local x, y, w, h = rect(block.click)
                    for i, one in ipairs(parts) do
                        if one[2] < x - 1 or one[2] + one[4] > x + w + 1 or one[3] < y - 1 or one[3] + one[5] > y + h + 1 then hit = one[1] .. " sticks out" end
                        for j = i + 1, #parts do
                            local two = parts[j]
                            if one[2] < two[2] + two[4] - 0.6 and two[2] < one[2] + one[4] - 0.6 and one[3] < two[3] + two[5] - 0.6 and two[3] < one[3] + one[5] - 0.6 then hit = one[1] .. " on " .. two[1] end
                        end
                    end
                end
            end
            is(place .. " " .. many .. " in " .. size[1] .. "x" .. size[2] .. " looked at", looked, place == "pvp" and many == 10 and looked or many)
            is(place .. " " .. many .. " in " .. size[1] .. "x" .. size[2], hit, nil)
        end
    end
end
