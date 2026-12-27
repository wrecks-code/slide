-- Click casting, played through as a priest: the page, what the frames get, wheel and keys over a frame, fights, Clique.
-- SHOTS=<folder>/ draws the page.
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
local MORE = {{"Prayer of Healing", 596}, {"Holy Word: Serenity", 2050}, {"Mind Vision", 2096}, {"Power Infusion", 10060}, {"Prayer of Mending", 33076}, {"Pain Suppression", 33206}, {"Penance", 47540},
    {"Leap of Faith", 73325}, {"Power Word: Radiance", 194509}, {"Levitate", 1706}, {"Greater Heal", 289666}, {"Ultimate Penitence", 421453}, {"Evangelism", 472433}}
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
    is("and there is nothing to set", finds("New click") == nil and finds("Clique is on and does this already, on the frames of Slide UI too.") ~= nil, true)
    print(fails == 0 and "ok" or "")
    return
end
is("only your own side casts", W.wraps[you] ~= nil and W.wraps[CompactPartyFrameMember1] ~= nil and W.wraps[target] == nil, true)

local function picture(name)
    for _, what in ipairs(clashes(SlideUIWindow)) do fails = fails + 1 print("FAIL overlap " .. name .. ": " .. what) end
    if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. name .. ".svg", 1.5) end
end
local function open() if not visible(SlideUIWindow) then SlideUI_Open() end ns.openPage("clicks") ns.refreshSettings() end
open()
local catcher
for _, o in ipairs(allobjs) do
    local act = o.scripts.OnKeyDown
    if act and debug.getinfo(act).source:find("Clicks.lua", 1, true) then catcher = o end
end
function catcher:SetPropagateKeyboardInput(on) self.passes = on end
-- The rows as they are read, and one of them. A row is what has a box, a tile what has a name and stands in the panel.
local function rows()
    local list = {}
    for _, o in ipairs(allobjs) do if o.box and o.hint and o.off and visible(o) then list[#list + 1] = o end end
    table.sort(list, function(a, b) return select(2, rect(a)) > select(2, rect(b)) end)
    return list
end
local function row(words) for _, o in ipairs(rows()) do if o.words.text == words then return o end end return nil end
local function read()
    local list = {}
    for _, o in ipairs(rows()) do list[#list + 1] = o.words.text .. " = " .. (o.name.text ~= "" and o.name.text or o.hint.text) .. (visible(o.off) and " x" or "") end
    return table.concat(list, ", ")
end
local function does(words) local o = row(words) return o and o.name.text end
local function tile(what) for _, o in ipairs(allobjs) do if o.what == what and o.icon and not o.box and visible(o) then return o end end return nil end
local function push(o, script, ...) assert(visible(o), "nothing to click") o.scripts[script or "OnClick"](o, ...) end
local function start() push(buttonOf(finds("New click"))) end
local function press(button) push(catcher, "OnMouseDown", button) push(catcher, "OnMouseUp", button) end
local function key(name) W.over = catcher push(catcher, "OnKeyDown", name) W.over = nil end
local function new(button, what) start() press(button) push(tile(what)) end
local function event(name)
    for _, o in ipairs(allobjs) do
        local act = o.scripts.OnEvent
        if act and o ~= catcher and debug.getinfo(act).source:find("Clicks.lua", 1, true) then act(o, name) end
    end
    tick(1)
end
local FLASH, SHIELD, PURIFY, RENEW, SMITE = 2061, 17, 527, 139, 585
local USUAL = "Left click = Target, Right click = Menu"
is("as it is by itself", read(), USUAL)
is("no panel before a click", tile("target") or tile(FLASH), nil)

start()
is("it waits", read(), USUAL .. ", Press it now ... = A mouse button, the wheel or a key. Also with Shift, Ctrl or Alt. x")
is("one at a time", finds("New click"), nil)
catcher.scripts.OnMouseUp(catcher, "LeftButton")
is("the click on the button itself doesn't count", visible(catcher), true)
push(catcher, "OnMouseDown", "MiddleButton")
is("not before it is let go", visible(catcher), true)
push(catcher, "OnMouseUp", "MiddleButton")
is("then the question", read(), USUAL .. ", Middle click = What should it do? x")
is("everything to choose from, nothing for attacks", tile("target") and tile("menu") and tile(FLASH) and tile(2006) and tile(SMITE), nil)
is("nothing chosen yet, nothing changed", tostring(tile(FLASH).ring.shown) .. tostring(you.attr.type3), "falsenil")
push(tile(FLASH))
is("chosen", read(), USUAL .. ", Middle click = Flash Heal x")
is("the panel is gone and the button is back", tile(FLASH) == nil and finds("New click") ~= nil, true)
is("on the middle button", you.attr.type3 .. " " .. you.attr.spell3, "spell Flash Heal")
is("on the game's frames too", CompactPartyFrameMember1.attr.spell3, "Flash Heal")
is("left still targets", you.attr["*type1"] .. tostring(you.attr.type1), "targetnil")
W.shift = true start() push(catcher, "OnMouseDown", "RightButton") W.shift = false push(catcher, "OnMouseUp", "RightButton") push(tile(PURIFY))
is("with Shift", you.attr["shift-spell2"] .. " " .. tostring(does("Shift + Right click")), "Purify Purify")

push(row("Middle click"))
is("the present choice stands out", tostring(tile(FLASH).ring.shown) .. tostring(tile(RENEW).ring.shown), "truefalse")
local add, line = GameTooltip.AddLine, nil
GameTooltip.AddLine = function(_, words) line = words end
push(tile(FLASH), "OnEnter") is("nothing more to say about it", line, nil)
push(tile(PURIFY), "OnEnter") is("where a spell is taken away from", line, "Now on Shift + Right click. Choosing it here moves it.")
push(tile("target"), "OnEnter") is("what target means", line, "Makes who you click your target.")
for _, what in ipairs({FLASH, PURIFY, "target"}) do push(tile(what), "OnLeave") end
push(row("Middle click").off, "OnEnter") push(row("Middle click").off, "OnLeave")
GameTooltip.AddLine = add
push(row("Middle click"))
is("clicked again it closes", tile(FLASH), nil)
push(row("Middle click")) push(tile(RENEW))
is("a row is changed", you.attr.spell3 .. " " .. read(), "Renew " .. USUAL .. ", Shift + Right click = Purify x, Middle click = Renew x")
start() press("MiddleButton")
is("a click there is opens its row", #rows() .. tostring(tile(RENEW).ring.shown), "4true")
push(tile(FLASH))
is("a button does one thing", you.attr.spell3, "Flash Heal")
new("Button4", FLASH)
is("and a spell has one", tostring(you.attr.spell3) .. you.attr.spell4 .. tostring(does("Middle click")) .. does("Button 4"), "nilFlash HealnilFlash Heal")
push(row("Left click")) push(tile(FLASH))
is("a heal instead of the target", you.attr.spell1 .. " " .. read(), "Flash Heal Left click = Flash Heal x, Right click = Menu, Shift + Right click = Purify x")
W.ctrl = true new("LeftButton", "target") W.ctrl = false
local click = you.attr["ctrl-clickbutton1"]
is("the target on another one", you.attr["ctrl-type1"] .. click.attr["*type*"] .. tostring(click.attr["useparent-unit"]) .. does("Ctrl + Left click"), "clicktargettrueTarget")
new("Button5", RENEW)
is("which stays the same with the next change", you.attr["ctrl-clickbutton1"] == click, true)
push(row("Button 5").off)
push(row("Left click").off)
is("the cross brings the target back", tostring(you.attr.type1) .. " " .. read(), "nil Left click = Target, Right click = Menu, Ctrl + Left click = Target x, Shift + Right click = Purify x")
push(row("Ctrl + Left click").off)
is("taken away", tostring(you.attr["ctrl-type1"]) .. tostring(row("Ctrl + Left click")), "nilnil")

start() key("LSHIFT")
is("Shift alone is no key", visible(catcher) and catcher.passes, true)
push(catcher, "OnKeyDown", "E")
is("nor one while the mouse is elsewhere", visible(catcher) and catcher.passes, true)
key("ESCAPE")
is("Escape cancels and does nothing else", tostring(visible(catcher)) .. tostring(catcher.passes) .. #rows(), "falsefalse3")
start() push(rows()[#rows()].off)
is("so does the cross", tostring(visible(catcher)) .. #rows(), "false3")
start() key("E")
is("a key is for spells only", tostring(tile("target")) .. tostring(tile("menu")) .. tostring(tile(FLASH) ~= nil) .. tostring(catcher.passes), "nilniltruefalse")
push(rows()[#rows()].off)
is("no key without a spell", #rows() .. tostring(next(W.bound)), "3nil")
start() key("E") push(tile(FLASH))
W.alt = true start() push(catcher, "OnMouseWheel", -1) W.alt = false
is("the wheel too", tostring(tile("target")) .. tostring(tile(SHIELD) ~= nil), "niltrue")
push(tile(SHIELD))
is("all in the list", read(), USUAL .. ", Shift + Right click = Purify x, Alt + Wheel down = Power Word: Shield x, E = Flash Heal x")
is("bound nowhere yet", next(W.bound), nil)
new("Button4", RENEW)

W.combat = true
W.point(you)
is("over the frame, in a fight too", W.bound.E .. W.bound["ALT-MOUSEWHEELDOWN"], "Flash HealPower Word: Shield")
W.point(you, true)
is("and free again", next(W.bound), nil)
is("cast on who is under the mouse, when pressed", SlideUIClickPress.attr.unit .. tostring(SlideUIClickPress.attr.useOnKeyDown), "mouseovertrue")
local before, told = read(), 0
local tell = ns.tell
ns.tell = function(...) told = told + 1 return tell(...) end
start() push(row("E").off) push(row("E")) push(tile(RENEW))
is("nothing changes in a fight, and it says so", told .. tostring(visible(catcher)) .. read(), "3false" .. before)
push(row("E"))
ns.tell = tell
CompactRaidFrame1 = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
event("GROUP_ROSTER_UPDATE")
is("somebody joined, that waits", W.wraps[CompactRaidFrame1], nil)
W.combat = false
event("PLAYER_REGEN_ENABLED")
is("until it is over", CompactRaidFrame1.attr.spell4, "Renew")
start() catcher.scripts.OnEvent(catcher, "PLAYER_REGEN_DISABLED")
is("a fight takes the keys away", tostring(visible(catcher)) .. read(), "false" .. before)
start() catcher.parent:Hide() for _, sheet in ipairs(catcher.parent.sheets) do sheet.content.scripts.OnHide(sheet.content) end open()
is("so does another page", tostring(visible(catcher)) .. read(), "false" .. before)

local book = W.book
W.book = {{"General", 1}, {"Flash Heal", 2050}, {"Smite", 585}}
event("SPELLS_CHANGED") ns.refreshSettings()
is("what you can't cast leaves its button alone", tostring(you.attr.type4) .. " " .. does("Button 4"), "nil Renew, not learned")
W.point(you) is("a new rank keeps its key", W.bound.E .. does("E"), "Flash HealFlash Heal") W.point(you, true)
push(row("E")) is("and is the one chosen", tile(2050).ring.shown, true) push(row("E"))
W.book = {{"General", 1}, {"Smite", 585}}
start() key("F")
is("no spell at all", finds("You have no spell for a teammate.") ~= nil, true)
push(row("F").off)
W.book = book
event("SPELLS_CHANGED")
is("and it comes back", you.attr.spell4, "Renew")

local OFF = "Click casting is off. Switch it on in the list on the left."
is("on", finds(OFF), nil)
ns.setOn("clicks", false) ns.refreshSettings()
is("off, and it says so", finds(OFF) ~= nil, true)
picture("clicksoff")
ns.setOn("clicks", true) ns.refreshSettings()
local text = ns.exportProfile and ns.exportProfile() or ns.writeProfile and ns.writeProfile()
if text then
    local spec = next(ns.saved.clicks)
    is("goes along with a profile", ns.readProfile(text).clicks[spec].E, FLASH)
end

-- Many of both: what one is at stays in sight.
for _, spell in ipairs(MORE) do NAMES[spell[2]] = spell[1] W.book[#W.book + 1] = spell end
event("SPELLS_CHANGED")
for _, words in ipairs({"Alt + Wheel down", "E", "Button 4", "Shift + Right click"}) do push(row(words).off) end
is("empty again", read(), USUAL)
W.shift = true new("LeftButton", FLASH) W.shift = false
new("MiddleButton", PURIFY)
picture("clicks")
start()
picture("clickswait")
W.shift = true press("RightButton") W.shift = false
picture("clicksnew")
push(row("Shift + Right click").off)
push(row("Middle click"))
picture("clickschange")
push(row("Middle click"))
W.alt, W.ctrl, W.shift = true, true, true
new("MiddleButton", SHIELD) W.ctrl = false
for i, button in ipairs({"LeftButton", "RightButton", "MiddleButton", "Button4", "Button5", "Button6", "Button7", "Button8"}) do
    start() press(button) push(tile(MORE[i][2]) or tile(FLASH)) -- not all of them are in WoW Forever
end
W.alt, W.shift = false, false
start()
local scroll = catcher.parent
local function seen(o) local _, y, _, h = rect(o) local _, low, _, high = rect(scroll) return y >= low - 1 and y + h <= low + high + 1 end
is("in sight in a long list", seen(rows()[#rows()]), true)
picture("clickslong")
press("LeftButton")
is("what there is already too", seen(row("Left click")) and tile("target").ring.shown, true)
push(tile("target"))
print(fails == 0 and "ok" or "")
