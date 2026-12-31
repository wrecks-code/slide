-- Colours, font, bars, sounds, a profile per specialization and who is too far away.
local failed = false
local function is(name, got, want)
    if got ~= want then failed = true end
    print((got == want and "ok\t" or "FAIL\t") .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
local spec, asked, reloads, played = 1, nil, 0, {}
SlideUISettings = {modules = {enemies = true, party = true, middle = true, plates = true}, font = "manrope", barLook = "soft", colorSet = "redgreen", colors = {low = {0.1, 0.2, 0.3}}}
C_SpecializationInfo.GetSpecialization = function() return spec end
C_SpecializationInfo.GetSpecializationInfo = function(i) return 250 + i, "Spec", "", 1, "DAMAGER" end
GAMERELOAD = function() reloads = reloads + 1 end
PlaySound = function(id) played[#played + 1] = id end
UnitExists = function() return true end
W.inst = "arena"
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

is("font", ns.FONT, ns.FONTS.manrope) is("bars", ns.BAR, ns.BARS.soft)
is("nothing to reload", ns.needsReload(), false) ns.saved.font = "game" is("another font needs one", ns.needsReload(), true) ns.saved.font = "manrope"
ns.saved.barLook = "flat" is("another bar too", ns.needsReload(), true) ns.saved.barLook = "soft"
is("colour of the set", ns.COLORS.cast[3], 1) is("own colour first", ns.COLORS.low[1], 0.1)
local seen ns.paint(function() seen = ns.COLORS.cast[1] end) ns.saved.colorSet = "strong" ns.saved.colors = {} ns.applyColors() is("changes at once", seen, 1) is("own one gone", ns.COLORS.low[2], 0.95)
ns.saved.colorSet = "nonsense" ns.applyColors() is("unknown set: standard", ns.COLORS.cast[2], 0.627)

local mate, foe = ns.frameGroups.party.blocks, ns.frameGroups.enemies.blocks
local function alpha(unit)
    for _, blocks in ipairs({mate, foe}) do
        for _, block in ipairs(blocks) do
            if block.unit == unit then return block.view.alpha end
        end
    end
end
tick(1) is("all near", alpha("party1") == 1 and alpha("arena1") == 1, true)
W.state = 3 W.near.party1, W.range.arena1 = false, false tick(1)
is("mate too far", alpha("party1"), 0.6) is("enemy too far", alpha("arena1"), 0.6) is("others not", alpha("party2") == 1 and alpha("arena2") == 1 and alpha("player") == 1, true)
W.near.party1 = W.SECRET is("secret answer", pcall(tick, 1), true)
local old = UnitInRange UnitInRange = function() return false, false end tick(1) is("nobody asked: near", alpha("party1"), 1) UnitInRange = old
W.near.party1, W.range.arena1 = nil, nil

local function send(file, event, ...)
    for _, o in ipairs(allobjs) do
        if o.scripts.OnEvent and debug.getinfo(o.scripts.OnEvent).source:find(file) and (file == "Profiles.lua" or event:find("REGEN") or o.events and o.events[event]) then o.scripts.OnEvent(o, event, ...) end
    end
end
ns.saved.controlSound, ns.saved.kickSound = "alarm", "none" W.loc = {displayType = 2, displayText = "Stunned", iconTexture = 1}
send("Middle.lua", "LOSS_OF_CONTROL_ADDED") is("sound for crowd control", #played, 1) send("Middle.lua", "LOSS_OF_CONTROL_ADDED") is("not for the next one in it", #played, 1)
W.loc = nil send("Middle.lua", "LOSS_OF_CONTROL_UPDATE") played = {}
-- The game calls a protection loss of control too, as you can't attack in it. It stands beside it already, among your defensives.
do
    local function word(want) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text == want and visible(o) then return true end end return false end
    local bubble, stun = {displayType = 2, locType = "INVULNERABILITY", displayText = "Invulnerable", iconTexture = 1, spellID = 1022}, {displayType = 2, locType = "STUN", displayText = "Stunned", iconTexture = 1, spellID = 408}
    W.loc = {bubble} send("Middle.lua", "LOSS_OF_CONTROL_ADDED") is("a protection isn't crowd control", tostring(word("Invulnerable")) .. #played, "false0")
    W.loc = {bubble, stun} send("Middle.lua", "LOSS_OF_CONTROL_ADDED") is("a stun during it is", tostring(word("Stunned")) .. #played, "true1")
    W.loc = nil send("Middle.lua", "LOSS_OF_CONTROL_UPDATE") is("over", word("Stunned"), false) played = {}
end
send("Calls.lua", "UNIT_SPELLCAST_START", "target") is("kick sound off", #played, 0) ns.saved.kickSound = "ready"
send("Calls.lua", "UNIT_SPELLCAST_START", "target") is("kick sound", #played, 1) W.range.target = false send("Calls.lua", "UNIT_SPELLCAST_START", "target") is("not out of reach", #played, 1) W.range.target = nil

local function word(fighting) for _, o in ipairs(allobjs) do if o.fighting == fighting and visible(o) then return true end end return false end
send("Middle.lua", "PLAYER_REGEN_DISABLED") is("a word when the fight starts", word(true), true)
send("Middle.lua", "PLAYER_REGEN_ENABLED") is("and when it is over", word(false) and not word(true), true)

is("one profile for all", ns.perSpec(), false) ns.ask = function(asks) asked = asks.title return {asks = asks, Hide = function() asked = nil end} end
W.inst, W.combat = nil, false
spec = 2 send("Profiles.lua", "PLAYER_SPECIALIZATION_CHANGED", "player") is("nobody asks", asked, nil)
spec = 1 ns.setPerSpec(true) is("still the same", ns.profile(), "Default") ns.addProfile("Heal") is("this one now", ns.profile(), "Heal")
spec = 2 send("Profiles.lua", "PLAYER_SPECIALIZATION_CHANGED", "player") is("the other has the old one", asked ~= nil and asked:find("Default") ~= nil, true) is("loaded stays until then", ns.profile(), "Heal")
spec = 1 send("Profiles.lua", "PLAYER_SPECIALIZATION_CHANGED", "player") is("back: no question", asked, nil)
W.combat = true spec = 2 send("Profiles.lua", "PLAYER_SPECIALIZATION_CHANGED", "player") is("not in a fight", asked, nil) W.combat = false send("Profiles.lua", "PLAYER_REGEN_ENABLED") is("but after it", asked ~= nil, true)
is("next login: the right one", ns.openProfile({}) == SlideUIProfiles.list.Default and ns.profile(), "Default")
spec = 1 ns.openProfile({}) ns.setPerSpec(false) spec = 2 ns.openProfile({}) is("one for all again", ns.profile(), "Heal")
-- The shade round icons goes and comes at once; where only the number belongs it never does.
local icon, bare = ns.flatIcon(UIParent, 40), ns.flatIcon(UIParent, 40)
bare.cooldown.bare = true
ns.fitSwipes() is("shade from the start", icon.cooldown.swiped, true) is("none where only the number belongs", bare.cooldown.swiped, false)
ns.saved.swipe = false ns.fitSwipes() is("switched off", icon.cooldown.swiped, false) is("also on what comes later", ns.flatIcon(UIParent, 40).cooldown.swiped, false)
ns.saved.swipe = true ns.fitSwipes() is("on again", icon.cooldown.swiped, true) is("still none there", bare.cooldown.swiped, false)
-- The number: as the game writes it, and in the last three seconds gold, larger each time, never two at once.
local count = ns.flatIcon(UIParent, 40).cooldown
local function said(cooldown, left) return cooldown.formatter:Text(left) end
for left, want in pairs({[3.5] = "4", [59] = "59", [59.5] = "1:00", [89] = "1:29", [119.2] = "2:00", [121] = "3m", [3500] = "59m", [3599] = "1h", [3650] = "2h", [86000] = "1d", [90000] = "2d"}) do is("long " .. left, said(count, left), want) end
local lasts, short = {}, CreateFrame("Cooldown", nil, UIParent)
short:GetCountdownFontString():SetFont(ns.FONT, 10) ns.countLast(short, true)
is("short", said(short, 59.5) .. " " .. said(short, 61) .. " " .. said(short, 59), "1m 2m 59")
count:SetCooldown(GetTime(), 6)
for _, o in ipairs(allobjs) do if o.parent == count and o.follows then lasts[#lasts + 1] = o end end
local function sized(left) for _, last in ipairs(lasts) do if said(last, left) ~= "" then return math.floor(last.number.size / count:GetCountdownFontString().size * 100 + 0.5) end end end
is("larger each time", sized(2.5) .. " " .. sized(1.5) .. " " .. sized(0.5), "125 160 195")
is("each lands", sized(2.98) .. " " .. sized(2.93) .. " " .. sized(2.88) .. ", " .. sized(0.98) .. " " .. sized(0.93) .. " " .. sized(0.88), "160 140 125, 230 210 195")
for _, left in ipairs({0.2, 0.92, 0.97, 1, 1.2, 1.93, 1.99, 2, 2.7, 2.91, 2.96, 3, 3.2, 30}) do
    local seen = {said(count, left)}
    for _, last in ipairs(lasts) do seen[#seen + 1] = said(last, left) end
    is("only one number with " .. left, (table.concat(seen):gsub("|c%x%x%x%x%x%x%x%x", "!"):gsub("|r", "")), (left <= 3 and "!" or "") .. math.ceil(left))
end
is("running", lasts[1].running, true) count:Clear() is("gone with it", lasts[1].running, false)
local old = ns.saved
local taken = {modules = {middle = true, everyday = false, bars = false}} ns.openSettings(taken) local m = taken.modules
is("split pages keep their switch", m.match == true and m.combat == true and m.auras == false and m.macros == false, true)
m.match = false m.middle = true m.auras = nil ns.openSettings(taken) is("only once", m.match == false and m.auras == nil, true)
local fresh = {modules = {}} ns.openSettings(fresh) is("nothing chosen, nothing taken", next(fresh.modules), nil) ns.openSettings(old)
os.exit(failed and 1 or 0)
