-- The buttons into a queue and what tells how long you wait: below FPS and time the queue, below that the buttons, with the same
-- sign for the same thing. FOREVER=1: only the group finder has a button there, but everything you wait for is shown.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (W.forever and "Forever " or "") .. "queues " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL queues " .. tostring(text)) end end
local FOREVER = W.forever
local group, leads = 0, true
function GetNumGroupMembers() return group end
function IsInRaid() return false end
function UnitIsGroupLeader() return leads end
GameRulesUtil = GameRulesUtil or {}
function GameRulesUtil.IsPlayerAtEffectiveMaxLevel() return true end
if not FOREVER then
    C_AddOns.LoadAddOn = function()
        ConquestFrame = {RatedSoloShuffle = {}, Arena2v2 = {}, Arena3v3 = {}, RatedBGBlitz = {}}
        HonorFrame = {type = "bonus", BonusFrame = {Arena1Button = {arenaID = 4}, RandomBGButton = {canQueue = true},
            RandomEpicBGButton = {canQueue = true}, BrawlButton = {}}}
        function HonorFrame_SetTypeInternal(what) HonorFrame.type = what end
        function C_PvP.GetSkirmishInfo() return {minPlayers = 0, maxPlayers = 3} end
    end
end
function ns.glide(region, goal) region:SetAlpha(goal) end
-- Which sign a picture shows.
local edged = ns.edgedPicture
function ns.edgedPicture(parent, key, size)
    local frame = edged(parent, key, size)
    frame.is = key
    local say = frame.say
    function frame.say(other) frame.is = other return say(other) end
    return frame
end
W.pvpRoles, W.canBe, W.pvpLevel, W.least = {false, false, true}, {true, false, true}, 700, 0
function GetPVPRoles() return unpack(W.pvpRoles, 1, 3) end
function SetPVPRoles(...) W.pvpRoles = {...} end
function UnitGetAvailableRoles() return unpack(W.canBe, 1, 3) end
function GetAverageItemLevel() return 700, 700, W.pvpLevel end
C_PvP.GetRatedSoloShuffleMinItemLevel = function() return W.least end
C_PvP.GetRatedSoloRBGMinItemLevel = function() return W.least end
W.menu = {}
MenuUtil = MenuUtil or {}
MenuUtil.CreateContextMenu = function(_, build)
    W.menu = {}
    build(nil, {CreateTitle = function() end, CreateButton = function(_, name, call) W.menu[#W.menu + 1] = name W.menu[name] = call end})
end
local function joinButton() return {IsEnabled = function() return W.joins ~= false end} end
ConquestJoinButton, HonorFrameQueueButton = joinButton(), joinButton()
W.inst, W.q, W.combat = nil, {}, false
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do
    SlideUISettings.modules[module.key] = module.key == "fps" or module.key == "queue" or module.key == "join"
end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

local fps, queue
for _, frame in ipairs(allobjs) do
    if frame.place then
        if frame.key == "fps" then fps = frame elseif frame.key == "queue" then queue = frame end
    end
end
local pointed = false
function fps:IsMouseOver() return pointed end
local holder
local function slide() -- what makes room gets there
    for _ = 1, 14 do
        tick(0.2)
        for _, one in ipairs(allobjs) do
            local step = one.shown and one.scripts.OnUpdate
            local from = step and debug.getinfo(step).source
            if from and (from:find("Join.lua") or from:find("Reminders.lua") and not one.parent) then
                for _ = 1, 10 do if one.shown then step(one, 0.02) end end
            end
        end
    end
end
local function point(on)
    pointed = on
    slide()
end
local function run(frame, times) for _ = 1, times or 20 do if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, 0.05) end end end
local function send(event) -- to the buttons, that is a frame of their own
    for _, one in ipairs(allobjs) do
        if one.scripts.OnEvent and debug.getinfo(one.scripts.OnEvent).source:find("Join.lua") then one.scripts.OnEvent(one, event) end
    end
end
local function button(key) return _G["SlideUIJoin" .. key] end
local function there(key) return button(key) ~= nil and visible(button(key)) end
holder = button("Finder").parent
local function words()
    local out = {}
    for _, text in ipairs(allobjs) do
        if text.kind == "text" and text.parent and text.parent.parent == holder and text.parent.note and text.parent.alpha ~= 0 and visible(text) and (text.text or "") ~= "" then
            out[#out + 1] = text.text
        end
    end
    return table.concat(out, ", ")
end
local function signIn(frame)
    for _, one in ipairs(allobjs) do
        local up = one.is and one
        while up and up ~= frame do up = up.parent end
        if up then return one.is end
    end
end
-- The lines of the queue: name and what is on the right, and the sign in front.
local function lines()
    tick(1)
    local out = {}
    for _, line in ipairs(allobjs) do
        if line.track and line.time and line.name and visible(line) then
            out[#out + 1] = ("%s:%s:%s"):format(signIn(line), line.name.text, line.time.text)
        end
    end
    return table.concat(out, " | ")
end
local function apart(a, b)
    local x, y, w, h = rect(a)
    local x2, y2, w2, h2 = rect(b)
    return x + w <= x2 + 0.01 or x2 + w2 <= x + 0.01 or y + h <= y2 + 0.01 or y2 + h2 <= y + 0.01
end

is("nothing by itself", visible(holder), false)
point(true)
is("the finder is there", there("Finder"), true)
is("it opens the finder", button("Finder").attr.macrotext, "/click LFDMicroButton")
is("the row is below the clock", apart(holder, fps), true)
is("and on the screen", rect(holder) >= 0, true)
button("Finder").scripts.OnEnter(button("Finder"))
is("it says what it is", words(), "Group Finder, Opens the window")
button("Finder").scripts.OnLeave(button("Finder"))
is("bare signs", words(), "")

if FOREVER then
    is("no button that would do nothing", button("Dungeon") or button("Shuffle") or button("Battle"), nil)
else
    is("PvP", there("Shuffle") and there("Skirmish") and there("Blitz") and there("Battle"), true)
    is("PvE", there("Dungeon") and there("Raid"), true)
    is("not what is off", there("Epic") or there("Brawl") or there("Three"), false)
    is("alone: no teams", there("Two"), false)
    is("the row, then join", button("Shuffle").attr.macrotext, "/click SlideUIPickShuffle\n/click ConquestJoinButton")
    is("the right row", SlideUIPickShuffle.attr.clickbutton, ConquestFrame.RatedSoloShuffle)
    is("casual has its own page", button("Battle").attr.macrotext, "/click SlideUIPickBattle\n/click HonorFrameQueueButton")
    is("with its own row", SlideUIPickBattle.attr.clickbutton, HonorFrame.BonusFrame.RandomBGButton)
    is("a dungeon", button("Dungeon").attr.macrotext, "/click LFDQueueFrameFindGroupButton")
    is("a raid", button("Raid").attr.macrotext, "/click RaidFinderFrameFindRaidButton")
    local row = {}
    for _, key in ipairs({"Shuffle", "Skirmish", "Blitz", "Battle", "Dungeon", "Raid", "Finder"}) do row[#row + 1] = button(key) end
    for i = 2, #row do
        local x, _, w = rect(row[i - 1])
        is("side by side " .. i, rect(row[i]) >= x + w, true)
    end
    is("PvE stands apart", rect(button("Dungeon")) - rect(button("Battle")) > rect(button("Battle")) - rect(button("Blitz")), true)
    -- each says its name
    local b = button("Shuffle")
    W.ratings = {[7] = {2240}}
    b.scripts.OnEnter(b)
    is("name and rating", words(), "Shuffle, 2240")
    local function rings(of)
        local count, art = 0, nil
        for _, one in ipairs(allobjs) do
            if type(one.file) == "string" and one.file:find("circle_big") and visible(one) then
                local up = one.parent
                while up and up ~= of do up = up.parent end
                if up then count, art = count + 1, one.parent end
            end
        end
        return count, art
    end
    local _, art = rings(b)
    is("a ring around it", rings(b), 2)
    run(b) is("it grows", art.scale, 1.1)
    b.scripts.OnMouseDown(b) run(b) is("pressed it gives way", art.scale, 0.94)
    b.scripts.OnMouseUp(b) b.scripts.OnLeave(b)
    -- why it doesn't go: a role for PvP, too low an item level, whatever the game says on its own button
    local told
    local tell = ns.tell
    ns.tell = function(title, detail) told = title .. ": " .. detail end
    W.pvpRoles = {false, false, false} send("PVP_ROLE_UPDATE") b.scripts.OnEnter(b)
    is("no role for PvP: says so", words(), "Shuffle, Choose your role first")
    is("and doesn't join", b.attr.macrotext, "")
    b.scripts.PostClick(b)
    is("a click asks for it, only what you can be", table.concat(W.menu, " "), "Tank Damage")
    W.menu.Damage()
    is("chosen", W.pvpRoles[3] and not W.pvpRoles[1], true)
    is("and the next click joins", b.attr.macrotext, "/click SlideUIPickShuffle\n/click ConquestJoinButton")
    W.pvpRoles, W.canBe = {false, false, false}, {false, false, true} send("PVP_ROLE_UPDATE")
    is("one role only: nobody asks", W.pvpRoles[3], true)
    b.scripts.PostClick(b) is("all is well: not a word", told, nil)
    W.pvpLevel, W.least = 612.4, 640 b.scripts.OnEnter(b)
    is("too low", words(), "Shuffle, PvP item level 612, it takes 640")
    b.scripts.PostClick(b) is("and after a click", told, "Can't queue for Solo Shuffle: PvP item level 612, it takes 640")
    W.least, W.joins, ConquestJoinButton.tooltip, told = 0, false, "You are listed", nil
    b.scripts.PostClick(b) is("what the game says", told, "Can't queue for Solo Shuffle: You are listed")
    ConquestJoinButton.tooltip = "You need 1 more" button("Two").scripts.PostClick(button("Two"))
    is("the key for a team, alone", told, "Can't queue for Arena 2v2: You need 1 more")
    group, leads = 2, false send("GROUP_ROSTER_UPDATE") button("Battle").scripts.PostClick(button("Battle"))
    is("not the leader", told, "Can't queue for Battleground: Only the leader queues")
    group, leads = 0, true send("GROUP_ROSTER_UPDATE")
    W.joins, ConquestJoinButton.tooltip, ns.tell = nil, nil, tell
    b.scripts.OnLeave(b)
    button("Dungeon").scripts.OnEnter(button("Dungeon"))
    is("which dungeon", words(), "Dungeon, Random Heroic Dungeon")
    W.roles = {false, false, false, false} point(false) point(true)
    button("Dungeon").scripts.OnEnter(button("Dungeon"))
    is("no role yet", words(), "Dungeon, Choose your role first")
    is("so it opens the window", button("Dungeon").attr.macrotext, "/click LFDMicroButton")
    button("Dungeon").scripts.OnLeave(button("Dungeon"))
    W.roles = nil
    W.finderLocked = true point(false) point(true)
    is("not before the game allows it", there("Dungeon") or there("Raid"), false)
    W.finderLocked = nil point(false) point(true)
    HonorFrame_SetTypeInternal("specific")
    is("never the battleground picked in the list", there("Skirmish") or there("Battle") or button("Battle").attr.macrotext ~= "", false)
    HonorFrame_SetTypeInternal("bonus")

    -- clicked
    b.scripts.OnEnter(b)
    local left = rect(button("Skirmish"))
    W.q = {{"queued", "Solo Shuffle", false, "RATEDSHUFFLE"}} send("UPDATE_BATTLEFIELD_STATUS") tick(1)
    is("queued: says so", words(), "Shuffle, In queue")
    is("nothing slides under the mouse", there("Skirmish") and rect(button("Skirmish")), left)
    is("a second click does nothing", b.attr.macrotext, "")
    b.scripts.OnLeave(b)
    is("it keeps a ring", rings(b), 2)
    is("the others have none", rings(button("Skirmish")), 0)
    slide()
    is("the queue has its line at once", lines(), "shuffle:Solo Shuffle:3min 12sec")
    is("and the buttons are below it", select(2, rect(holder)) + select(4, rect(holder)) <= select(2, rect(queue)), true)
    point(false) is("gone with the mouse", visible(holder), false)
    function queue:IsMouseOver() return true end
    slide() is("pointing at the queue opens them too", visible(holder), true)
    is("and say how to leave", words(), "Right click: leave the queue")
    is("without the game's window", QueueStatusFrame.alpha, 0)
    is("whose menu still opens", QueueStatusButton.mouse and QueueStatusButton.shown ~= nil, true)
    queue.IsMouseOver = nil slide() is("and lets them go", visible(holder), false)
    is("the same sign in the line", signIn(b) .. " " .. lines(), "shuffle shuffle:Solo Shuffle:3min 12sec")
    point(true) is("still there with its ring", there("Shuffle") and rings(b), 2)
    point(false)
    W.q = {{"active", "Solo Shuffle"}} point(true) is("a match left early stops nothing", there("Shuffle"), true)
    W.q = {} W.lfg = "queued" point(false) point(true)
    is("a second click would leave the queue", there("Dungeon") and button("Dungeon").attr.macrotext, "")
    point(false)
    is("the dungeon in the line", lines():match("^dungeon:Random Dungeon:") ~= nil, true)
    W.lfg = "rolecheck" is("while they choose", lines(), "dungeon:Dungeon:role check")
    W.lfg = "suspended" is("held up", lines(), "dungeon:Dungeon:paused")
    W.lfg, W.lfgAt = "queued", 3 is("the raid", lines():match("^raid:") ~= nil, true)
    W.lfg, W.lfgAt = nil, nil

    group = 2 point(false) point(true)
    is("two: 2v2 too", there("Two"), true)
    leads = false point(false) point(true)
    is("led by another: only what is open to you", there("Two") or there("Blitz") or there("Battle") or there("Dungeon"), false)
    group, leads = 0, true
end

-- Every queue has its line, with the sign of its button.
point(false)
W.q = {{"queued", "Warsong Gulch", false, "BATTLEGROUND"}} is("a battleground", lines():match("^score:Warsong Gulch:") ~= nil, true)
W.q = {{"queued", RANDOM_EPIC_BATTLEGROUND, false, "BATTLEGROUND"}} is("an epic one", lines():match("^epic:") ~= nil, true)
W.q = {{"queued", "Brawl: Deep Six", false, "BRAWLSOLORBG"}} is("a brawl", lines():match("^brawl:") ~= nil, true)
W.q = {{"queued", "2v2", false, "ARENA", 2}} is("2v2", lines():match("^two:") ~= nil, true)
W.q = {}
W.listed = {5} is("your group in the list", lines(), "dungeon:Activity 5:listed")
W.listed = {5, 6, 7} is("for several", lines(), "dungeon:Activity 5 +2:listed")
W.category = 114 is("a raid", lines():match("^raid:") ~= nil, true) W.category, W.listed = nil, nil
W.applied = {8} is("a group you asked", lines(), "dungeon:Activity 8:asked")
W.applied = {8, 9} is("two of them", lines(), "dungeon:Activity 8:2 groups asked") W.applied = nil
W.petq = {"queued", 60, GetTime() - 5} is("pets", lines():match("^pet:Pet Battle:%d+sec of ~1min") ~= nil, true) W.petq = nil
is("nothing: nothing", lines(), "")

-- Nothing may lie on anything: clock, buttons, queue, wherever the clock stands.
W.ratings = {[7] = {2240}, [1] = {1810}, [2] = {1755}, [9] = {2010}}
W.q = {{"queued", "Warsong Gulch", false, "BATTLEGROUND"}}
for _, place in ipairs({{"TOPLEFT", 20, -20}, {"TOPRIGHT", -20, -20}, {"BOTTOMLEFT", 20, 20}, {"BOTTOMRIGHT", -20, 20}, {"TOPLEFT", 500, -300}}) do
    ns.db.places.fps = {place[1], place[1], place[2], place[3]}
    fps.place()
    point(false) point(true)
    local at = " at " .. place[1] .. " " .. place[2]
    is("the buttons are there" .. at, visible(holder), true)
    is("clock and buttons" .. at, apart(fps, holder), true)
    is("buttons and queue" .. at, visible(queue.body) and apart(holder, queue), true)
    is("clock and queue" .. at, apart(fps, queue), true)
    for _, frame in ipairs({holder, queue}) do
        local x, y, w, h = rect(frame)
        is("on the screen" .. at, x >= 0 and y >= 0 and x + w <= UW and y + h <= UH, true)
    end
    point(false)
    is("the queue is back at the clock" .. at, (function()
        local _, low, _, high = rect(queue)
        local _, low2, _, high2 = rect(fps)
        return math.min(math.abs(low2 - low - high - 12), math.abs(low - low2 - high2 - 12)) < 0.01
    end)(), true)
end
-- What the game itself has below the clock: seats of a vehicle and bosses. The buttons step beside them.
do
    ns.db.places.fps = nil fps.place()
    local boss, seats = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
    Boss1TargetFrame, VehicleSeatIndicator = boss, seats
    boss:SetSize(149, 80) boss:SetPoint("TOPLEFT", 1, -122)
    seats:SetSize(128, 128) seats:SetPoint("TOPLEFT", 200, -140)
    point(false) point(true)
    is("beside the frames of the game", visible(holder) and apart(holder, boss) and apart(holder, seats), true)
    is("still on the screen", rect(holder) + select(3, rect(holder)) <= UW, true)
    boss:Hide() seats:Hide() point(false) point(true)
    is("without them at the clock", math.abs(rect(holder) - 16.5) < 0.01, true)
    point(false) Boss1TargetFrame, VehicleSeatIndicator = nil, nil
end
-- all buttons there are, and a dungeon with a long name: no wider than the queue
if not FOREVER then
    ns.db.places.fps = nil fps.place()
    HonorFrame.BonusFrame.BrawlButton.canQueue = true
    group = 2
    for _, key in ipairs({"Three", "Epic", "Brawl"}) do ns.db["join" .. key] = true end
    local name = GetLFGDungeonInfo
    function GetLFGDungeonInfo() return "Random Timewalking Dungeon of all the expansions there have ever been" end
    point(false) point(true)
    is("all but 3v3", there("Epic") and there("Brawl") and there("Two") and not there("Three"), true)
    local dungeon = button("Dungeon")
    dungeon.scripts.OnEnter(dungeon)
    local right = 0
    for _, one in ipairs(allobjs) do
        local up = visible(one) and one or nil
        while up and up ~= holder do up = up.parent end
        if up then local x, _, w = rect(one) right = math.max(right, x + w) end
    end
    is("as wide as the queue at most", select(3, rect(holder)) <= 326.5 and right < UW / 2, true)
    is("the words centred below the sign", (function()
        local x, _, w = rect(dungeon)
        local middle = x + w / 2
        for _, text in ipairs(allobjs) do
            if text.kind == "text" and text.parent and text.parent.note and text.parent.parent == holder and visible(text) then
                local left, low, wide, high = rect(text)
                if math.abs(left + wide / 2 - middle) > 0.6 then return "beside it" end
                if low + high > select(2, rect(dungeon)) - 6 then return "too close" end
            end
        end
        return "good"
    end)(), "good")
    dungeon.scripts.OnLeave(dungeon)
    GetLFGDungeonInfo, group = name, 0
end
-- moved elsewhere the queue has nothing to give way to
ns.db.places.fps, ns.db.places.queue = nil, {"BOTTOMLEFT", "BOTTOMLEFT", 900, 300} fps.place() queue.place()
point(true) is("a queue you moved stays", visible(queue.body) and visible(holder), true) point(false)
ns.db.places.queue = nil queue.place()

-- It goes the way it came, one after the other, and to another place it glides without coming anew.
do
    ns.db.places.fps = nil fps.place() W.q = {} tick(1) slide()
    local first, last = button("Finder"), button("Finder")
    if not FOREVER then first = button("Shuffle") end
    local function step(times) for _ = 1, times do holder.scripts.OnUpdate(holder, 0.02) end end
    local function art(of) for _, one in ipairs(allobjs) do if one.parent == of and one.kind ~= "tex" and one.kind ~= "text" and one.w == of.w then return one end end end
    local function shows(of) return math.floor(art(of).alpha * 100 + 0.5) end
    local function top() local _, y, _, h = rect(holder) return math.floor(y + h + 0.5) end
    pointed = true tick(0.1) is("they come", visible(holder) and shows(last), 0) step(30) is("and are there", shows(first) .. " " .. shows(last), "100 100")
    pointed = false for _ = 1, 4 do tick(0.1) end is("the mouse gone: still whole", visible(holder) and shows(last), 100)
    step(4) is("the last goes first", shows(last) < 100 and (FOREVER or shows(first) == 100), true)
    local half = shows(last) pointed = true tick(0.1) step(1) is("back with the mouse: from where they are", shows(last) >= half, true) step(30)
    pointed = false for _ = 1, 4 do tick(0.1) end step(30) is("then they are gone", visible(holder), false)
    -- into a queue and out again
    pointed = true tick(0.1) step(30) local high = top()
    W.q = {{"queued", "Warsong Gulch", false, "BATTLEGROUND"}} ns.updateQueue() tick(0.1)
    is("queued: at first where it was", top(), high) step(5) local between = top() step(30) local low = top()
    is("then it glides down", between < high and between > low and shows(first) == 100, true)
    pointed = false W.menus = nil Menu.GetManager():OpenMenu(holder) for _ = 1, 20 do tick(0.1) end step(30) is("the menu of the queue is open: it stays", visible(holder) and shows(last), 100)
    Menu.GetManager().GetOpenMenu = function() end W.q = {} ns.updateQueue() tick(0.1)
    is("out of the queue: nothing jumps", top() .. " " .. shows(first), low .. " 100") step(3) is("the line goes first", top(), low)
    local least = 100 for _ = 1, 30 do step(1) least = math.min(least, shows(first), shows(last)) end
    is("it glides up, all the time there", top() .. " " .. least, high .. " 100")
    for _ = 1, 12 do tick(0.1) end step(30) is("and goes", visible(holder), false)
    W.menus = nil
    -- the mouse leaves just as the queue ends: the row gets to its place first
    pointed = true tick(0.1) step(30) W.q = {{"queued", "Warsong Gulch", false, "BATTLEGROUND"}} ns.updateQueue() tick(0.1) step(30)
    pointed = false W.q = {} ns.updateQueue() for _ = 1, 5 do tick(0.1) step(3) end
    is("first to its place, then away", visible(holder) and shows(first) .. " " .. shows(last), "100 100")
    for _ = 1, 12 do tick(0.1) end step(30) is("then away", visible(holder), false)
end
-- never in a fight or in edit mode
ns.db.places.fps = nil fps.place()
point(true) send("PLAYER_REGEN_DISABLED") is("gone in fights", visible(holder), false)
W.combat = true tick(1) is("and stays away", visible(holder), false) W.combat = false
point(false) ns.setUnlocked(true) point(true) is("not in edit mode", visible(holder), false) ns.setUnlocked(false)
print("queues done")
