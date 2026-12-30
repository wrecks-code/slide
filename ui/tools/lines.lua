-- The thin lines below the bars in Retail: experience, honor in a match, and the reputation you track.
local bad = 0
local function is(what, got, want)
    if got ~= want then bad = bad + 1 print("FAIL lines " .. what .. ": " .. tostring(got) .. " ~= " .. tostring(want)) end
end
SlideUISettings = {modules = {experience = true}}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
local line = ns.elementFrame("experience")
local update = ns.frameGroups.experience.update
local own = {}
for _, frame in ipairs(allobjs) do
    if frame.parent == line.body and frame.fill then own[#own + 1] = frame end
end
local fame, view = own[1], own[2]
local function bars(frame)
    local list = {}
    local function into(parent) for _, one in ipairs(allobjs) do if one.parent == parent and one.v then list[#list + 1] = one into(one) end end end
    into(frame)
    return list
end
local function value() local all = bars(view) return all[#all].v end
local function text(frame)
    local said, add, double = {}, GameTooltip.AddLine, GameTooltip.AddDoubleLine
    GameTooltip.AddLine = function(_, words) said[#said + 1] = words end
    GameTooltip.AddDoubleLine = function(_, a, b) said[#said + 1] = a .. " " .. b end
    frame.scripts.OnEnter(frame)
    GameTooltip.AddLine, GameTooltip.AddDoubleLine = add, double
    return table.concat(said, "|")
end
local function at(place, full) W.inst, W.maxLevel = place, full update() end
at(nil, false)
is("levelling: experience", visible(view) and value(), 5400)
is("its numbers", text(view):find("Level %d+|54%% ") ~= nil and not text(view):find("Honor"), true)
for _, place in ipairs({"pvp", "arena"}) do
    at(place, false)
    is("levelling in " .. place .. ": honor", visible(view) and value(), 3240)
    is("both numbers in " .. place, text(view):find("^Honor level 12|37%% .*Level %d+|54%% ") ~= nil, true)
    at(place, true)
    is("highest level in " .. place .. ": honor", visible(view) and value(), 3240)
    is("only honor in " .. place, text(view):find("Honor level 12") ~= nil and not text(view):find("|Level"), true)
end
at(nil, true)
is("highest level outside: nothing", visible(view), false)
W.asXP = true update()
is("unless you want your honor there", visible(view) and value(), 3240)
W.asXP, W.worldPvp = nil, true update()
is("or fight in the world", visible(view) and value(), 3240)
W.worldPvp = nil update()
is("no reputation, no second line", fame.shown, false)
local function known(want, now, most)
    update()
    local one = bars(fame)[1]
    is(want .. " shows", visible(fame), true)
    is(want, text(fame):find(want, 1, true) ~= nil and one.v .. "/" .. (one.hi or one.max or most), now .. "/" .. most)
end
W.faction = {factionID = 47, name = "Ironforge", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 3693}
known("Ironforge", 693, 6000)
W.renown = {renownLevel = 7, renownReputationEarned = 800, renownLevelThreshold = 2500}
known("Renown 7", 800, 2500)
W.renownFull = true
known("Renown 7", 1, 1)
W.paragon = {23000, 10000, 1, false}
known("Renown 7", 3000, 10000)
W.paragon, W.renown, W.renownFull = {23000, 10000, 1, true}, nil, nil
known("Ironforge", 10000, 10000)
W.paragon, W.friend = nil, {friendshipFactionID = 3, reaction = "Buddy", standing = 1500, reactionThreshold = 1000, nextThreshold = 3000}
known("Buddy", 500, 2000)
W.friend.nextThreshold = nil
known("Buddy", 1, 1)
at("pvp", false)
local _, low, _, high = rect(fame)
local _, above = rect(view)
is("honor above the reputation", visible(view) and visible(fame) and above >= low + high, true)
is("both above the menu", ns.barsBottom() - low < 13.5, true) -- as in WoW Forever
is("and below the bars", above + select(4, rect(view)) <= ns.barsBottom(), true)
print(bad == 0 and "ok lines" or bad .. " wrong")
