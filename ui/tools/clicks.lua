-- Click casting, played through as a priest: the page, what the frames get, wheel and keys over a frame, fights, Clique.
local fails = 0
local function is(what, got, want)
    if got ~= want then
        fails = fails + 1
        print("FAIL\t" .. what .. ": " .. tostring(got) .. " ~= " .. tostring(want))
    end
end
SlideUISettings = {}
W.inst = "arena"
W.state = 3
W.book = {{"General", 1}, {"Flash Heal", 2061}, {"Power Word: Shield", 17}, {"Purify", 527}, {"Renew", 139}, {"Resurrection", 2006}, {"Smite", 585}}
local NAMES = {[2050] = "Flash Heal"} -- an older rank of it in WoW Forever
for _, spell in ipairs(W.book) do NAMES[spell[2]] = spell[1] end
C_Spell.GetSpellName = function(id) return NAMES[id] or "Unknown " .. tostring(id) end
C_SpellBook.GetNumSpellBookSkillLines = function() return 2 end
C_SpellBook.GetSpellBookSkillLineInfo = function(i)
    return i == 1 and {itemIndexOffset = 0, numSpellBookItems = 1} or {itemIndexOffset = 1, numSpellBookItems = #W.book - 1}
end
CompactPartyFrameMember1 = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
is("off until it is wanted", ns.isOn("clicks"), false)
ns.setOn("units", true) ns.setOn("raid", true)
local CLIQUE = os.getenv("CLIQUE")
if CLIQUE then W.loaded.Clique = true end
ns.setOn("clicks", true)
ns.startModules() ns.apply() tick(1)
local you, target = SlideUIPlayer, SlideUITarget
is("Clique and the game find every frame", ClickCastFrames[you] and ClickCastFrames[target], true)
if CLIQUE then
    SlideUI_Open() ns.openPage("clicks") ns.refreshSettings()
    is("Clique does it", next(W.wraps) == nil and visible(SlideUIWindow), true)
    print(fails == 0 and "ok" or "")
    return
end
is("only your own side casts", W.wraps[you] ~= nil and W.wraps[CompactPartyFrameMember1] ~= nil and W.wraps[target] == nil, true)

local function open() if not visible(SlideUIWindow) then SlideUI_Open() end ns.openPage("clicks") ns.refreshSettings() end
open()
local function tile(name)
    for _, o in ipairs(allobjs) do
        if o.off and o.what and visible(o) and (type(o.what) == "number" and C_Spell.GetSpellName(o.what) or o.what) == name then return o end
    end
end
local function event(name)
    for _, o in ipairs(allobjs) do
        local act = o.scripts.OnEvent
        if act and debug.getinfo(act).source:find("Clicks.lua", 1, true) and debug.getinfo(act).linedefined < 260 then act(o, name) end
    end
    tick(1)
end
local function press(name, button) local o = tile(name) o.scripts.OnMouseDown(o, button) end
local function key(name, button) local o = tile(name) o.scripts.OnEnter(o) o.scripts.OnKeyDown(o, button) o.scripts.OnLeave(o) end
local function words(name) return (tile(name).words.text:gsub("\n", " ")) end
is("nothing for attacks", tile("Smite"), nil)
is("as it is by itself", words("target") .. words("menu") .. words("Renew"), "LeftRight")

press("Flash Heal", "MiddleButton")
is("on the middle button", you.attr.type3 .. " " .. you.attr.spell3, "spell Flash Heal")
is("on the game's frames too", CompactPartyFrameMember1.attr.spell3, "Flash Heal")
is("left still targets", you.attr["*type1"] .. tostring(you.attr.type1), "targetnil")
W.shift = true press("Purify", "RightButton") W.shift = false
is("with Shift", you.attr["shift-spell2"] .. " " .. words("Purify"), "Purify Shift Right")
press("Renew", "MiddleButton")
is("a button does one thing", you.attr.spell3 .. words("Flash Heal"), "Renew")
press("Renew", "Button4")
is("and a spell has one", tostring(you.attr.spell3) .. you.attr.spell4, "nilRenew")
press("Flash Heal", "LeftButton")
is("a heal instead of the target", you.attr.spell1 .. words("target"), "Flash Heal")
W.ctrl = true press("target", "LeftButton") W.ctrl = false
local click = you.attr["ctrl-clickbutton1"]
is("the target on another one", you.attr["ctrl-type1"] .. click.attr["*type*"] .. tostring(click.attr["useparent-unit"]), "clicktargettrue")
is("no key for the menu", (function() key("menu", "F") return words("menu") end)(), "Right")
press("target", "LeftButton")
is("back to how it was", tostring(you.attr.type1) .. tostring(you.attr["ctrl-type1"]) .. words("Flash Heal"), "nilnil")

key("Flash Heal", "E") key("Purify", "LSHIFT") key("Purify", "ESCAPE")
is("keys, but not Shift alone or Escape", words("Flash Heal") .. " " .. words("Purify"), "E Shift Right")
W.alt = true tile("Power Word: Shield").scripts.OnMouseWheel(tile("Power Word: Shield"), -1) W.alt = false
is("the wheel", words("Power Word: Shield"), "Alt Wheel down")
is("bound nowhere yet", next(W.bound), nil)
W.combat = true
W.point(you)
is("over the frame, in a fight too", W.bound.E .. W.bound["ALT-MOUSEWHEELDOWN"], "Flash HealPower Word: Shield")
W.point(you, true)
is("and free again", next(W.bound), nil)
is("cast on who is under the mouse, when pressed", SlideUIClickPress.attr.unit .. tostring(SlideUIClickPress.attr.useOnKeyDown), "mouseovertrue")
press("Renew", "Button5")
is("nothing changes in a fight", words("Renew"), "Button 4")
CompactRaidFrame1 = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
event("GROUP_ROSTER_UPDATE")
is("somebody joined, that waits", W.wraps[CompactRaidFrame1], nil)
W.combat = false
event("PLAYER_REGEN_ENABLED")
is("until it is over", CompactRaidFrame1.attr.spell4, "Renew")

local book = W.book
W.book = {{"General", 1}, {"Flash Heal", 2050}, {"Smite", 585}}
event("SPELLS_CHANGED")
is("what you can't cast leaves its button alone", you.attr.type4, nil)
W.point(you) is("a new rank keeps its key", W.bound.E, "Flash Heal") W.point(you, true)
W.book = book
event("SPELLS_CHANGED")
is("and it comes back", you.attr.spell4, "Renew")

open()
local o = tile("Renew")
W.over = o o.scripts.OnEnter(o)
is("a cross to take it away", o.off.shown ~= false, true)
o.off.scripts.OnClick(o.off)
is("taken away", tostring(you.attr.type4) .. words("Renew"), "nilPress")
W.over = nil o.scripts.OnLeave(o)
local text = ns.exportProfile and ns.exportProfile() or ns.writeProfile and ns.writeProfile()
if text then
    local spec = next(ns.saved.clicks)
    is("goes along with a profile", ns.readProfile(text).clicks[spec].E, 2061)
end
print(fails == 0 and "ok" or "")
