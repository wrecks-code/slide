-- What a scene is made of. Scene(function() ... end) runs once after the reload that brought it.
--   at(seconds, fn)       later, counted from the start of the scene
--   wait(seconds)         the scene goes on after that
--   till(what, seconds, fn)  goes on as soon as fn() is true, a check that fails after so many seconds
--   hand("type /target Mottled Boar")  what only a player may do, done from outside: type ..., click 1016 1040, key f
--   note(what, ...)       a line for the result
--   is(what, got, want)   a check: ok or FAIL
--   MayDie = true         first line of a scene in which you die on purpose, else that is a mistake and you are revived
--   finish(seconds)       ends a fight: looks whom you have as target, kills them, then the next one, until it is over
--   shot()                a picture, and a look at what lies on each other or off the screen (LOOK in the result)
--   apart(what, a, b)     a check: both frames are seen, on the screen, and not on each other
--   SlideNS               what the files of Slide share: SlideNS.setBarShape("mouse"), SlideNS.setView("few")
--   keep()                what this scene has set in Slide stays for the next one, else it is put back
--   press(what, dialog, word)  a click on this word of the band that asks for that window
--   server(command)       a command for the test server, as a game master: server("additem 2589 20")
--   fake(event, ...)      an event of the game as if it had happened, for everybody who listens: chat, loot, invitations
--   stand(name, value)    another answer of a function of the game for this scene: stand("IsResting", function() return true end)
-- "-- say: <line>" is typed into the chat, such as .additem 2589 20. "-- wait: <seconds>" until all that is through.
-- "-- after: <line>" is typed once the scene runs, for what only a player may do: /target, /cast, /startattack.
-- "-- after: click 1016 1040" is a click there, as on a screen of 2560 x 1440. "key f" is a key: f talks to the target
-- in every scene. "pause 5" waits.
-- "-- covers: Map FlightData" at the top names the files of Slide it is for: scenes.sh plays it when one of them has changed.
-- "-- last: 8" how many seconds it takes, if that stands nowhere as at(8, ...).
-- "-- games: forever" if it is only for one of them.
-- "-- server: <command>" lines at the top of a scene are given to the server's console before the reload.
local function quiet() -- the game's own hints lie over what is to be seen
    MainMenuMicroButton_SetAlertsEnabled(false, "slidetest")
    HelpTip:SetHelpTipsEnabled("slidetest", false)
    SetCVar("RenderScale", 0.5) -- the world only, never the interface
    SetCVar("showTutorials", 0) SetCVar("showNPETutorials", 0) SetCVar("hideHelptips", 1)
end
quiet()
-- What is typed into a loading screen reaches the character and makes it run off, so here no key walks.
local function stay_put()
    if InCombatLockdown() then return end
    for _, what in ipairs({"MOVEFORWARD", "MOVEBACKWARD", "TURNLEFT", "TURNRIGHT", "STRAFELEFT", "STRAFERIGHT", "JUMP", "TOGGLEAUTORUN", "TOGGLERUN", "SITORSTAND"}) do
        for _, key in ipairs({GetBindingKey(what)}) do SetBinding(key) end
    end
    SetBinding("F", "INTERACTTARGET")
    SaveBindings(GetCurrentBindingSet())
end
-- Slide's setup switches off addons it doesn't know, and this is one.
local stay = CreateFrame("Frame")
stay:RegisterEvent("PLAYER_LOGOUT")
local kept = {}
stay:SetScript("OnEvent", function()
    C_AddOns.EnableAddOn("ASlideProbe", UnitGUID("player"))
    for name, was in pairs(kept) do _G[name] = was end -- the next scene finds Slide's settings as this one did
end)
SceneLog = {}
local log = {notes = {}, errors = {}}
local function text(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local one = select(i, ...)
        parts[i] = issecretvalue and issecretvalue(one) and "(secret)" or tostring(one)
    end
    return table.concat(parts, " | ")
end
local old = geterrorhandler()
seterrorhandler(function(message)
    log.errors[#log.errors + 1] = tostring(message) .. "  <  " .. (debugstack(3) or ""):gsub("\n", " < "):sub(1, 300)
    return old(message)
end)
local blocked = CreateFrame("Frame")
for _, event in ipairs({"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN"}) do blocked:RegisterEvent(event) end
blocked:SetScript("OnEvent", function(_, event, addon, what) log.errors[#log.errors + 1] = text(event, addon, what) end)
-- "Interface action failed because of an AddOn": the game doesn't always say in an event whose it was, but where it happened shows.
hooksecurefunc("DisplayInterfaceActionBlockedMessage", function()
    log.errors[#log.errors + 1] = "blocked  <  " .. (debugstack(2) or ""):gsub("\n", " < "):sub(1, 400)
end)
local progress -- says at once where the scene stands
local function add(line) log.notes[#log.notes + 1] = line progress("log " .. line) end
function note(what, ...) add(what .. ": " .. text(...)) end
function is(what, got, want) add((got == want and "ok   " or "FAIL ") .. what .. (got == want and "" or ": " .. text(got) .. " instead of " .. text(want))) end
function at(seconds, fn) log.last = math.max(log.last or 0, seconds) C_Timer.After(seconds, function() xpcall(fn, geterrorhandler()) end) end
function fake(event, ...)
    for _, frame in ipairs({GetFramesRegisteredForEvent(event)}) do
        local handler = not frame:IsForbidden() and frame:GetScript("OnEvent")
        if handler then xpcall(handler, geterrorhandler(), frame, event, ...) end
    end
end
function stand(name, value)
    local at = _G
    for part in name:gmatch("([^.]+)%.") do at = at[part] end
    at[name:match("[^.]+$")] = value
end
function keep() wipe(kept) end
function server(command) C_ChatInfo.SendChatMessage("." .. command, "WHISPER", nil, UnitName("player")) end
local function place(frame)
    if not frame or not frame:IsVisible() then return end
    local x, y, w, h = frame:GetScaledRect()
    return x and not (issecretvalue and issecretvalue(x)) and {x, y, x + w, y + h} or nil
end
function apart(what, a, b)
    local one, two, wide, high = place(a), place(b), UIParent:GetScaledRect() and select(3, UIParent:GetScaledRect()), select(4, UIParent:GetScaledRect())
    if not one or not two then return note("FAIL " .. what, one and "" or "the first isn't seen", two and "" or "the second isn't seen") end
    is(what, one[1] >= -1 and one[2] >= -1 and one[3] <= wide + 1 and one[4] <= high + 1
        and (one[3] <= two[1] + 1 or two[3] <= one[1] + 1 or one[4] <= two[2] + 1 or two[4] <= one[2] + 1), true)
end
-- With every picture: what lies on something else, and what reaches off the screen. Each is said once in a scene.
local function open_value(...) for i = 1, select("#", ...) do if issecretvalue and issecretvalue((select(i, ...))) then return false end end return true end
local function ink(frame, box, depth) -- what can be seen of it, not the size of the frame
    if depth > 9 or frame:IsForbidden() then return end
    for _, region in ipairs({frame:GetRegions()}) do
        local alpha, around = region:GetAlpha(), frame:GetEffectiveAlpha()
        local seen = open_value(alpha, around, region:IsVisible()) and region:IsVisible() and alpha * around > 0.15
        if seen and region:IsObjectType("FontString") then
            local said = region:GetText()
            seen = said ~= nil and (not open_value(said) or said:gsub("|T.-|t", "i") ~= "")
        elseif seen and region:IsObjectType("Texture") then
            seen = region:GetTexture() ~= nil or region:GetAtlas() ~= nil
        else
            seen = false
        end
        if seen then
            local x, y, w, h = region:GetScaledRect()
            if x and open_value(x, y, w, h) and w > 0.5 and h > 0.5 then
                box[1], box[2] = math.min(box[1] or x, x), math.min(box[2] or y, y)
                box[3], box[4] = math.max(box[3] or x + w, x + w), math.max(box[4] or y + h, y + h)
            end
        end
    end
    for _, child in ipairs({frame:GetChildren()}) do
        if not child:IsForbidden() and open_value(child:IsVisible()) and child:IsVisible() then ink(child, box, depth + 1) end
    end
end
-- Over everything on purpose, or part of what it lies on.
local FREE = {StatusTrackingBarManager = true, MicroMenuContainer = true, BagsBar = true, MainActionBar = true, GameTooltip = true, SlideUICursor = true, SlideUIStrip = true, UIErrorsFrame = true, ActionStatus = true, RaidWarningFrame = true, RaidBossEmoteFrame = true}
local WINDOWS = {HIGH = true, DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true}
local said = {}
local function once(...)
    local line = text(...)
    if not said[line] then said[line] = true log.notes[#log.notes + 1] = line end
end
local function look()
    local _, _, wide, high = UIParent:GetScaledRect()
    local list = {}
    for _, frame in ipairs({UIParent:GetChildren()}) do
        if not frame:IsForbidden() and select(2, pcall(frame.IsVisible, frame)) == true then
            local name, box = frame.title or frame:GetName(), {}
            name = type(name) == "string" and name or nil
            if not (name and FREE[name]) then pcall(ink, frame, box, 0) end
            if box[1] and (box[3] - box[1]) * (box[4] - box[2]) < wide * high * 0.5 then
                box.name, box.window = name or frame:GetDebugName(), UIPanelWindows[name or 0] ~= nil or WINDOWS[frame:GetFrameStrata()] or false
                box.popup = name and name:find("^StaticPopup") or name == "EventToastManagerFrame"
                list[#list + 1] = box
            end
        end
    end
    for i, one in ipairs(list) do
        if one[1] < -3 or one[2] < -3 or one[3] > wide + 3 or one[4] > high + 3 then once("LOOK off the screen", one.name) end
        for j = i + 1, #list do
            local two = list[j]
            local w, h = math.min(one[3], two[3]) - math.max(one[1], two[1]), math.min(one[4], two[4]) - math.max(one[2], two[2])
            if w > 4 and h > 4 and (one.window == two.window or one.popup or two.popup) then once("LOOK on each other", one.name, two.name) end
        end
    end
end
-- The bars count with their empty places, which can hardly be seen. Blocks of twelve over plain rows pull them apart like that.
local BARS = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft"}
local function bars()
    for _, name in ipairs(BARS) do
        local at = place(_G[name])
        for _, other in ipairs(at and {"DamageMeterSessionWindow1", "ObjectiveTrackerFrame", "MinimapCluster", "SlideUIBag"} or {}) do
            local two = place(_G[other])
            if two and math.min(at[3], two[3]) - math.max(at[1], two[1]) > 4 and math.min(at[4], two[4]) - math.max(at[2], two[2]) > 4 then
                once("FAIL a bar lies on something", name, other)
            end
        end
    end
    for _, name in ipairs(SlideNS.saved.blocksDown and SlideNS.barShape() == "mouse" and BARS or {}) do -- 1 stands in the upper row
        local boxes = _G[name] and _G[name]:IsVisible() and _G[name].shownButtonContainers or {}
        local one, last = place(boxes[1]), place(boxes[#boxes])
        if one and last and last[2] - one[2] > 4 then once("FAIL a bar begins at the bottom", name) end
    end
    if SlideNS.isOn("blocks") and SlideNS.barShape() == "own" then once("FAIL blocks of bars over a layout they don't belong to") end
end
-- Edges that nearly line up have to line up: a few pixels apart is a finding.
local EDGES = {[1] = {"SlideUIRaid1", "DamageMeterSessionWindow2", "DamageMeterSessionWindow3", "the chat"}, [3] = {"DamageMeterSessionWindow1", "SlideUIBag", "MinimapCluster"}}
local function edges()
    for side, names in pairs(EDGES) do
        local at = {}
        for _, name in ipairs(names) do
            local box = _G[name] and _G[name]:IsVisible() and place(_G[name])
            local x = box and box[side]
            if name == "the chat" then
                x = SlideNS.chatEdge()
                x = x and x * UIParent:GetEffectiveScale()
            end
            at[#at + 1] = x and {name, x} or nil
        end
        for i, one in ipairs(at) do
            for j = i + 1, #at do
                local off = math.abs(one[2] - at[j][2]) / UIParent:GetEffectiveScale()
                if off > 1 and off < 10 then once("LOOK nearly in line", one[1], at[j][1], ("%.1f apart"):format(off)) end
            end
        end
    end
end
-- What Slide takes the place of has to be gone while that part is on.
local GONE = {units = {"PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame"}, party = {"PartyFrame", "CompactPartyFrame"}, raid = {"CompactRaidFrameContainer"},
    castbar = {"PlayerCastingBarFrame"}, bags = {"ContainerFrameCombinedBags", "ContainerFrame1"}, resource = {"RuneFrame", "MageArcaneChargesFrame"}}
local function leftovers()
    for key, names in pairs(GONE) do
        for _, name in ipairs(SlideNS.isOn(key) and names or {}) do
            local frame, box = _G[name], {}
            if frame and not frame:IsForbidden() and open_value(frame:IsVisible()) and frame:IsVisible() then ink(frame, box, 0) end
            if box[1] and box[3] - box[1] > 8 and box[4] - box[2] > 8 then once("FAIL still there beside ours", name) end
        end
    end
end
-- The same words from us and from the game at once. Names of players stand in many places, and what somebody said stands in the chat.
local NAMED = {"player", "target", "focus", "pet", "mouseover", "targettarget"}
for i = 1, 40 do NAMED[#NAMED + 1] = "raid" .. i end
for i = 1, 4 do NAMED[#NAMED + 1] = "party" .. i end
local TALKS = {"^ChatFrame", "^BossBanner", "^EventToast", "^WorldMapFrame", "^PVPMatchResults", "^GeneralDockManager", "Tooltip", "^StaticPopup", "^DamageMeter", "^UIErrorsFrame", "^MicroMenu"}
local function words(frame, found, depth)
    local fine, there = pcall(frame.IsVisible, frame) -- some say no to IsForbidden and are
    if depth > 12 or not fine or not open_value(there) or not there or frame:IsForbidden() then return end
    local name = frame:GetName()
    for _, talk in ipairs(name and TALKS or {}) do if name:find(talk) then return end end
    for _, region in ipairs({frame:GetRegions()}) do
        if not region:IsForbidden() and region:IsObjectType("FontString") and open_value(region:IsVisible(), region:GetText(), region:GetAlpha(), frame:GetEffectiveAlpha()) and region:IsVisible()
            and region:GetAlpha() * frame:GetEffectiveAlpha() > 0.15 then
            local said = strtrim(((region:GetText() or ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
            local from = region.GetSourceLocation and region:GetSourceLocation() or frame.GetSourceLocation and frame:GetSourceLocation() or ""
            if #said > 4 and not tonumber(said) then
                found[tostring(from):find("SlideUI") and "ours" or "game"][said] = frame:GetDebugName()
            end
        end
    end
    for _, child in ipairs({frame:GetChildren()}) do words(child, found, depth + 1) end
end
local function twice()
    local found, known = {ours = {}, game = {}}, {}
    for _, unit in ipairs(NAMED) do
        local name = UnitName(unit)
        if open_value(name) and name then known[name] = true end
    end
    words(UIParent, found, 0)
    for said, where in pairs(found.ours) do
        if found.game[said] and not known[said] then once("LOOK said twice", said, where, found.game[said]) end
    end
end
local looks = {leftovers, twice}
function shot() Screenshot() for _, one in ipairs(looks) do xpcall(one, function(wrong) once("LOOK broke", wrong) end) end xpcall(edges, function(wrong) once("LOOK broke", wrong) end) xpcall(bars, function(wrong) once("LOOK broke", wrong) end) xpcall(look, function(wrong) once("LOOK broke", wrong) end)
    if coroutine.running() then wait(0.2) end -- it is taken with one of the next frames, and what comes next must not be on it
end
-- Says something to the scripts outside: that the game can be typed into again after a loading screen or a jump, or what they are to do.
-- In a match of Retail an addon may not write to anybody: there the line stands in the upper left corner as a strip of colours, three
-- letters to a square of four pixels, and scene.sh reads it from a picture (strip.py).
local strip = CreateFrame("Frame", nil, UIParent)
strip:SetFrameStrata("TOOLTIP") strip:SetPoint("TOPLEFT") strip:SetSize(1, 1) strip:Hide()
local squares, turn = {}, 0
local function paint(what)
    turn = turn % 9 + 1
    what = ("SL%d%s"):format(turn, what:sub(1, 237)) .. "\n"
    local _, high = GetPhysicalScreenSize()
    local size = 4 * 768 / high / strip:GetEffectiveScale()
    for i = 1, math.max(#squares, math.ceil(#what / 3)) do
        local square = squares[i] or strip:CreateTexture(nil, "OVERLAY")
        squares[i] = square
        square:SetSize(size, size)
        square:SetPoint("TOPLEFT", (i - 1) * size, 0)
        local r, g, b = what:byte(i * 3 - 2, i * 3)
        square:SetColorTexture((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
    end
    strip:Show()
end
local waiting = {}
local function muted() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() end
local function tell(what) waiting[#waiting + 1] = what:gsub("[|\n]", "/") end
local quietUntil = 0
C_Timer.NewTicker(0.25, function() -- several at once, a line each would be flood
    if not waiting[1] or GetTime() < quietUntil then return end
    local lines, long = {}, 0
    while waiting[1] and (long == 0 or long + #waiting[1] < 200) do
        long = long + #waiting[1] + 1
        lines[#lines + 1] = table.remove(waiting, 1):sub(1, 200)
    end
    if muted() then
        paint(table.concat(lines, "~"))
        quietUntil = GetTime() + 2 -- until somebody has seen it
    else
        strip:Hide()
        server("bot ready " .. table.concat(lines, "~"))
    end
end)
local function ready(what) C_Timer.After(0.3, function() tell(what) end) end
progress = tell
Walked = tell -- places.lua, the walk of check.sh
local loads = CreateFrame("Frame")
loads:RegisterEvent("LOADING_SCREEN_DISABLED")
loads:SetScript("OnEvent", function() ready("world") end)
local told, carded
local wasX, wasY
C_Timer.NewTicker(0.2, function()
    if not told and SlideUIStage and SlideUIStage:IsVisible() and SlideUIStage:GetAlpha() > 0.9 then
        told = true
        local x, y = SlideUIStage.go:GetCenter()
        local scale = SlideUIStage.go:GetEffectiveScale() / UIParent:GetEffectiveScale()
        ready(("setup %.0f %.0f"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440))
    end
    if SlideUICard and SlideUICard:IsVisible() and GetTime() > (carded or 0) then
        if carded then SlideUICard:Hide() end
        carded = carded and nil or GetTime() + 3 -- long enough for a picture of it
    end
    local x, y = UnitPosition("player")
    if x and wasX and math.abs(x - wasX) + math.abs(y - wasY) > 60 then ready("world") end
    wasX, wasY = x, y
end)
local walked, speed
local function watch(began)
    local now = GetUnitSpeed("player")
    if not walked and not (issecretvalue and issecretvalue(now)) and now > 0 then walked, speed = ("%.1f s after the reload"):format(GetTime() - began), now end
end
-- Your own death in a scene that isn't about it: said, and undone, else the rest goes on with a corpse. MayDie = true where it belongs.
local deaths = CreateFrame("Frame")
deaths:RegisterEvent("PLAYER_DEAD")
deaths:SetScript("OnEvent", function()
    local _, kind = IsInInstance()
    if not MayDie and kind ~= "pvp" and kind ~= "arena" then
        note("FAIL you died in the middle of it", UnitName("target") or "no target")
        C_Timer.After(1, function() if UnitIsDeadOrGhost("player") then server("revive") end end)
    end
end)
local running
local function go()
    local fine, wrong = coroutine.resume(running)
    if not fine then log.errors[#log.errors + 1] = text(wrong) end
end
-- Somebody to hit who stays on their feet: in Retail a monk falls at the first blow.
FOE = select(4, GetBuildInfo()) < 20000 and {id = 4540, name = "Scarlet Monk"} or {id = 31146, name = "Raider's Training Dummy"}
function wait(seconds) C_Timer.After(seconds, go) coroutine.yield() end
function till(what, seconds, fn)
    local till = GetTime() + seconds
    progress(("log ... %s, %d s at most"):format(what, seconds))
    while not fn() and GetTime() < till do wait(0.1) end
    local done = not not fn()
    is(what, done, true)
    return done
end
local function foe() -- somebody alive to hit, in the target right now
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end
local function soon(seconds, fn)
    local stop = GetTime() + seconds
    while not fn() and GetTime() < stop do wait(0.2) end
end
-- Into a fight with somebody who stays on their feet. What is typed can go astray while the group still loads, so it is done again.
function attack()
    for _ = 1, 3 do
        server("npc add temp " .. FOE.id)
        hand("type /target " .. FOE.name) soon(3, foe)
        hand("type /startattack") soon(5, InCombatLockdown)
        if InCombatLockdown() then break end
    end
    return is("they fight", InCombatLockdown(), true)
end
function finish(seconds)
    local stop = GetTime() + seconds
    while InCombatLockdown() and GetTime() < stop do
        if not foe() then
            hand("type /targetenemy") soon(3, foe)
        end
        if foe() then
            hand("type .die") soon(3, function() return not foe() end)
        else
            wait(0.5)
        end
    end
    is("the fight is over", not InCombatLockdown(), true)
end
function hand(what) progress(what) wait((muted() and 4 or 1.4) + #what * 0.03) end
-- A click on a word of the band (Asks.lua) that stands for this window of the game, as a player does it.
function press(what, dialog, word)
    local band
    for _, one in ipairs(SlideNS.bands) do if one.owner == dialog then band = one end end
    is(what .. ": the band is there", band ~= nil and band:IsVisible(), true)
    for _, answer in ipairs(band and band.answers or {}) do
        if answer.word:IsShown() and answer.word:GetText() == word then
            local scale = answer.word:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local x, y = answer.word:GetCenter()
            hand(("click %.0f %.0f"):format(x * scale / UIParent:GetWidth() * 2560, 1440 - y * scale / UIParent:GetHeight() * 1440))
            return till(what .. ": a click on " .. word .. " answers", 4, function() return not dialog:IsShown() end)
        end
    end
    is(what .. ": the word " .. word, false, true)
end
-- A battleground for real, queue to score, with bots on both sides. button: which of Slide's buttons is pressed (Join.lua, BRACKETS).
function alone() -- a group left over from the scene before lets nobody queue or be invited
    if GetNumGroupMembers() == 0 then return end
    C_PartyInfo.LeaveParty()
    till("alone again", 10, function() return GetNumGroupMembers() == 0 end)
end
function battleground(friends, foes, button)
    SetPVPRoles(false, false, true)
    alone()
    if type(friends) == "table" then
        for _, side in ipairs({friends, foes}) do
            for _, who in ipairs(side) do server("bot add 1 " .. who) end
        end
        friends, foes = #friends, #foes
    else
        server("bot add " .. friends) server("bot add " .. foes .. " alliance")
    end
    server("bot war")
    if IsInInstance() then hand("type .tele orgrimmar") end -- an earlier scene has ended badly
    if not till("out of the last match", 20, function() return not IsInInstance() end)
        or not till("no queue is left over", 30, function() return GetBattlefieldStatus(1) == "none" and GetBattlefieldStatus(2) == "none" end) then shot() return end
    PVEFrame_ShowFrame("PVPUIFrame") wait(1.2)
    shot()
    if button == "Arena" then -- rated, as the server knows no skirmish
        wait(5) -- until all of them have logged in
        till("a team", 15, function() server("bot group") wait(1) return GetNumGroupMembers() == friends + 1 end)
        server("bot arena") wait(2)
    elseif button == "Epic" then -- it knows no random one either: the Isle of Conquest
        server("bot queue 30") wait(1)
    else
        hand("type /click SlideUIJoin" .. button)
    end
    if not till("queued", 5, function() return GetBattlefieldStatus(1) ~= "none" end) then shot() return end
    PVEFrame:Hide()
    if not till("the window asks", 40, function() return PVPReadyDialog:IsShown() or GetBattlefieldStatus(1) == "confirm" end) then shot() return end
    wait(0.5) shot()
    press("the queue", PVPReadyDialog, "Enter")
    if not till("inside", 20, function() return (IsInInstance()) end) then shot() return end
    if not till("the countdown", 20, function() return SlideNS.isCounting and SlideNS.isCounting() end) then shot() hand("type .tele orgrimmar") return end -- in a match that was already going on
    if button == "Arena" then till("the question for the healer", 10, function() return SlideNS.healerWindow and SlideNS.healerWindow:IsShown() end) end
    till("the game's banner with the name of the place", 6, function() return PvPObjectiveBannerFrame:IsShown() end)
    local function name() ZoneTextString:SetText(GetZoneText()) FadingFrame_Show(ZoneTextFrame) end
    name() wait(0.5) shot()
    is("the name of the place is said once", ZoneTextFrame:IsShown(), false)
    note("banner, seconds since it went, name still for", PvPObjectiveBannerFrame:IsShown(), GetTime() - SlideNS.nameSaid, ZoneTextFrame:IsShown() and FadingFrame_GetRemainingTime(ZoneTextFrame) or 0)
    till("the banner is through", 15, function() return not PvPObjectiveBannerFrame:IsShown() end)
    SlideNS.nameSaid = -60 -- as if it came much later
    name()
    UIErrorsFrame:AddMessage("Discovered: " .. GetZoneText(), 1, 1, 0)
    wait(1)
    for _, one in ipairs({SlideNS.elementFrame("countdown"), button == "Arena" and SlideNS.healerWindow or nil}) do
        if one:IsVisible() then apart("the name of the place and " .. (one.key or "the question"), ZoneTextString, one) end
    end
    do
        local _, low = SlideNS.elementFrame("countdown").body:GetChildren():GetScaledRect()
        local _, bottom, _, high = UIErrorsFrame:GetScaledRect()
        is("messages stand below the countdown", bottom + high <= low + 1, true)
        for _, one in ipairs(SlideNS.elementFrame("countdown").below or {}) do
            if one:IsVisible() then apart("messages are not on who is ready", UIErrorsFrame, one) end
        end
        apart("messages and the name of the place", UIErrorsFrame, ZoneTextString)
        is("the game's bar for honor is away", MainStatusTrackingBarContainer:GetAlpha(), 0)
        is("honor has a line below the bars", SlideNS.elementFrame("experience").body:GetNumChildren() >= 2 and SlideNS.elementFrame("experience"):IsVisible(), true)
    end
    shot()
    wait(4) shot()
    note("players", GetNumBattlefieldScores())
    if button == "Arena" then
        is("the other side is named before the gates open", GetNumArenaOpponentSpecs(), foes)
    end
    TogglePVPScoreboardOrResults() wait(3) shot() TogglePVPScoreboardOrResults()
    till("they fight", 40, InCombatLockdown)
    if button == "Arena" then -- the bots see to it that it comes to an end
        local seen = 0
        for _ = 1, 14 do
            wait(4) shot()
            for i = 1, foes do seen = math.max(seen, UnitExists("arena" .. i) and i or 0) end
            note("round", _, "arena1", UnitExists("arena1"), "arena2", UnitExists("arena2"), "arena3", UnitExists("arena3"), "plates", #C_NamePlate.GetNamePlates())
            if C_PvP.GetActiveMatchState() == Enum.PvPMatchState.PostRound or C_PvP.IsMatchComplete() then break end
        end
        is("all of the other side were seen", seen, foes)
        till("it is over", 15, C_PvP.IsMatchComplete) wait(2) shot()
    else
        for _ = 1, 4 do wait(4) shot() end
    end
    if C_PvP.IsMatchComplete() then LeaveBattlefield() else hand("type .tele orgrimmar") end -- in a match only a click may leave, and only what is typed reaches the server
    till("outside again", 20, function() return not IsInInstance() end)
    wait(2) server("bot gone") alone()
end
function Scene(fn)
    local events = CreateFrame("Frame")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent", function(_, event)
        SceneLog = log
        if event == "PLAYER_ENTERING_WORLD" then
            events:UnregisterAllEvents()
            quiet() stay_put()
            local began = GetTime()
            C_Timer.NewTicker(0.1, function() watch(began) end)
            C_Timer.After(1.5, function()
                if SlideUIStage and SlideUIStage:IsVisible() then return end -- the setup comes first, and a reload after it
                local start = GetTime()
                for _, name in ipairs({"SlideUISettings", "SlideUIProfiles", "SlideUIStock", "SlideUIOptions", "SlideUIDB"}) do
                    kept[name] = _G[name] and CopyTable(_G[name])
                end
                running = coroutine.create(fn)
                go()
                local over
                over = C_Timer.NewTicker(0.1, function()
                    if coroutine.status(running) ~= "dead" or GetTime() < start + (log.last or 0) + 0.7 then return end
                    over:Cancel()
                    if walked then note("walked by itself", walked, "at", ("%.0f"):format(speed)) end
                    log.finished = true
                    ready("scene")
                end)
            end)
        end
    end)
end
