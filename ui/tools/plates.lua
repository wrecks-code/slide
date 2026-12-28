-- What the nameplates look at again and again: enough to keep the game's plate out of sight, and no more than needed. FOREVER=1 too.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "plates " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL plates " .. tostring(text)) end end
SlideUISettings = {welcomed = true, modules = {}, places = {}}
W.inst, W.target = nil, false
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
local sweep
local ticker = C_Timer.NewTicker
C_Timer.NewTicker = function(seconds, call, times)
    for i = 1, 20 do if debug.getupvalue(call, i) == "recheck" then sweep = call end end
    return ticker(seconds, call, times)
end
ns.setOn("plates", true) ns.startModules()
local ears for _, o in ipairs(allobjs) do local f = o.scripts.OnEvent if f and not o.parent and debug.getinfo(f).source:find("Nameplates.lua") then ears = o end end
local plates = {}
for i = 1, 4 do
    plates[i] = PLATE("nameplate" .. i, {name = "Selwyn" .. i, class = "MAGE", player = true})
    plates[i].UnitFrame.deep = CreateFrame("Frame", nil, plates[i].UnitFrame.HealthBarsContainer)
    ears.scripts.OnEvent(ears, "NAME_PLATE_UNIT_ADDED", "nameplate" .. i)
end
local first = plates[1].UnitFrame
is("the game's plate is out of sight", first.alpha, 0)

-- A part that starts to ignore it once the plate has been there for a while.
for _ = 1, 20 do sweep() end
first.deep.ignore = true
local runs = 0
while first.deep.ignore and runs < 50 do sweep() runs = runs + 1 end
is("a part that shines through is found within two seconds", runs <= 10, true)
first.deep.ignore = true sweep()
is("the next time at once", first.deep.ignore, false)
first.alpha = 1 sweep()
is("and the whole plate each time", first.alpha, 0)
local late = CreateFrame("Frame", nil, plates[2]) sweep()
is("what another addon puts there too", late.alpha, 0)

-- How much is looked at.
local looks = 0
for i = 1, 4 do
    local part = plates[i].UnitFrame.deep
    local was = part.IsIgnoringParentAlpha
    rawset(part, "IsIgnoringParentAlpha", function(self) looks = looks + 1 return was(self) end)
end
looks = 0
local most = 0
for _ = 1, 20 do
    local before = looks sweep() most = math.max(most, looks - before)
end
is("not all parts each time", looks <= 4 * 2 + 20, true) -- the one known to shine through is looked at each time
is("and never all plates at once", most <= 3, true)

-- The next one on the same plate.
ears.scripts.OnEvent(ears, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
is("gone: ignores it again as the game wants", first.deep.ignore, true)
ears.scripts.OnEvent(ears, "NAME_PLATE_UNIT_ADDED", "nameplate1")
is("back: out of sight at once", first.deep.ignore == false and first.alpha == 0, true)

-- Its size is only set when it is another one.
local ours for _, o in ipairs(allobjs) do if o.parent == plates[2] and o.arrows then ours = o end end
local sizes, set = 0, ours.SetScale
rawset(ours, "SetScale", function(self, value) sizes = sizes + 1 return set(self, value) end)
ears.scripts.OnEvent(ears, "PLAYER_TARGET_CHANGED") ears.scripts.OnEvent(ears, "PLAYER_TARGET_CHANGED")
is("the size is not set anew", sizes, 0)
W.targetPlate = "nameplate2" ears.scripts.OnEvent(ears, "PLAYER_TARGET_CHANGED")
is("but for the target", sizes, 1)
W.targetPlate = nil ears.scripts.OnEvent(ears, "PLAYER_TARGET_CHANGED")
is("and back", sizes, 2)

-- Who somebody is.
W.plates.nameplate3.class = "PRIEST"
local other for _, o in ipairs(allobjs) do if o.parent == plates[3] and o.arrows then other = o end end
for _ = 1, 5 do sweep() end
is("another class is noticed within a second", tostring(other.icon.art.file or other.icon.art.atlas):lower():find("priest") ~= nil, true)
