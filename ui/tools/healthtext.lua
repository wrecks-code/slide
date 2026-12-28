-- The health in words on the unit frames: off, only while hurt, always in percent, the exact number, or both. FOREVER=1 for the other game.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "health text " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL health text " .. tostring(text)) end end
SlideUISettings = {welcomed = true, modules = {units = true, party = true}, places = {}}
W.inst, W.target = nil, true
W.names = {player = "Tessa", target = "Grodan of the very long name", party1 = "Selwyn", pet = "Rook"}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.updateFrames()
W.exact = 412000
local health = UnitHealth
UnitHealth = function(unit) return W.exact end
AbbreviateNumbers = function(number) return issecretvalue(number) and "secret" or number >= 1000 and math.floor(number / 1000) .. "K" or tostring(number) end
local function under(o, top) while o do if o == top then return true end o = o.parent end return false end
local function draw() for _, o in ipairs(allobjs) do if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find("Units.lua") then o.scripts.OnEvent(o, "UNIT_HEALTH", "target") o.scripts.OnEvent(o, "PLAYER_TARGET_CHANGED") end end end
local function texts()
    local number, exact, name
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and under(o, SlideUITarget) then
            if o.size == 25 then number = o elseif o.size == 15 and o.pts and o.pts.RIGHT and o.pts.RIGHT[1] and o.pts.RIGHT[1].size == 25 then exact = o elseif o.size == 19 and o.text ~= "Dead" then name = name or o end
        end
    end
    return number, exact, name
end
local number, exact, name = texts()
local function says()
    draw()
    return (exact.shown and exact.text .. " " or "") .. (number.alpha > 0 and number.text or "-")
end
local function set(how) ns.db.targetHealth = how ns.apply() draw() end

W.mate = 0.86
for how, want in pairs({off = "-", hurt = "86", percent = "86", number = "412K", both = "412K 86"}) do
    set(how) is(how .. ", hurt", says(), want)
end
W.mate = 1
for how, want in pairs({off = "-", hurt = "-", percent = "100", number = "412K", both = "412K 100"}) do
    set(how) is(how .. ", at full health", says(), want)
end
for how, want in pairs({off = "412K", hurt = "412K", percent = "412K", number = "412K", both = "412K 100"}) do
    set(how) SlideUITarget.scripts.OnEnter(SlideUITarget) is(how .. ", under the mouse", says(), want)
    SlideUITarget.scripts.OnLeave(SlideUITarget)
end
for how in pairs({hurt = 1, percent = 1, number = 1, both = 1}) do
    set(how)
    local x, _, w = rect(name)
    is(how .. ": the name ends in front of it", x + w <= (rect(how == "both" and exact or number)), true)
end
local dead = UnitIsDeadOrGhost
set("both")
UnitIsDeadOrGhost = function() return true end
set("both") is("dead: no number", says(), "-")
UnitIsDeadOrGhost = dead
W.exact = W.SECRET
for _, how in ipairs({"off", "hurt", "percent", "number", "both"}) do is("secret health is no error: " .. how, pcall(set, how), true) end
W.exact = 412000

-- Each frame has its own, on the page and in the small window of edit mode.
local function press(text) for _, o in ipairs(allobjs) do if o.label and o.label ~= o and o.label.text == text and visible(o) and o.scripts.OnClick then o.scripts.OnClick(o, "LeftButton") return true end end end
set("hurt") ns.openPage("units") ns.refreshSettings() press("Target") press("Both")
is("the page changes the chosen frame", ns.saved.targetHealth .. " " .. ns.saved.playerHealth, "both hurt")
press("Player") press("412K")
is("and then the other", ns.saved.targetHealth .. " " .. ns.saved.playerHealth, "both number")
SlideUIWindow:Hide()
ns.saved.editPlace = "world" ns.setPreview(true)
is("the preview shows it", says():find("K 38", 1, true) ~= nil, true)
for _, key in ipairs({"player", "target", "focus", "party", "enemies"}) do ns.db[key .. "Health"] = "both" end
ns.db.targetHealth = "number" ns.apply() tick(1)
if os.getenv("SHOTS") then
    svg(os.getenv("SHOTS") .. "world.svg", 1.5)
    ns.setPreview(false) ns.saved.editPlace = "arena" ns.setPreview(true) tick(1) svg(os.getenv("SHOTS") .. "arena.svg", 1.5)
    ns.setPreview(false) ns.openPage("units") ns.refreshSettings() svg(os.getenv("SHOTS") .. "page.svg", 1.5)
end
