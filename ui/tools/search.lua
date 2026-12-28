-- The search of the settings finds what players type, not only the words we wrote. Each line: what is typed = what has to be among the
-- first three. ASK="words" shows what comes for that.
local FOREVER = os.getenv("FOREVER")
SlideUISettings = {welcomed = true, modules = {everyday = true, auction = true}}
boot()
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
SlashCmdList.SLIDEUI("")
local box
for _, o in ipairs(allobjs) do if o.hint and o.hint.text == "Search" then box = o end end
local function ask(typed)
    box:SetText(typed)
    box.scripts.OnTextChanged(box)
    local lines = {}
    for _, o in ipairs(allobjs) do
        if o.entry and o.where and visible(o) then lines[#lines + 1] = o.name.text .. " (" .. o.where.text .. ")" end
    end
    return lines
end
if os.getenv("ASK") then
    for typed in os.getenv("ASK"):gmatch("[^,]+") do
        local lines = ask(typed)
        print("ASK " .. typed .. " [" .. SlideUIWindow.note.text .. "] " .. table.concat(lines, "; ", 1, math.min(#lines, 5)))
    end
    return
end
local WANTED = [[
animation = Alert animation
animations = Alert animation
anim = Alert animation
animaton = Alert animation
alert animation = Alert animation
proc animation = Alert animation
pop = Alert animation
effects = Alert animation | Spell effects
fade = Fade things
fading = Fade things | Fade old messages
alerts = Ability alerts | Procs
weakauras = Ability alerts | Procs
small text = Show as small text
texture = Look of bars
theme = Look | Colour set
color = Colour set | Look
colors = Colour set | Look
transparency = Panel background | How visible they stay | Opacity
dark = Panel background
font = Font
font size = Text size everywhere | Font
text size = Text size everywhere | Text size
hotkeys = Keybinds on the buttons
keybinds = Keybinds on the buttons
macro names = Names of macros
xp bar = Hide bag bar and experience
micro menu = Slide UI look for the rest
quest tracker = Slide UI look for the rest
bar layout = Action bar layout | Order of the bars
three rows = Order of the bars
health text = Health text
hp = Health text | Health bar | Health
percent = Health text
portrait = Icon
party size = Party frames | Size | Width
move party = Position
raid frames = Raid frames
vuhdo = Raid frames | Click casting
healbot = Click casting
out of range = Out of range
cleanse = Dispel
threat = Who attacks a team mate | Threat
nameplates = Nameplates
plater = Nameplates
friendly nameplates = Class icon | Nameplates | Names
dots = Your debuffs | Which debuffs
diminishing returns = DR icons | DR
dr = DR icons | DR
kick = Which interrupts | A cast to interrupt
interrupt = Which interrupts | A cast to interrupt
castbar = Cast bar
latency = Latency
ping = Adjust spell queue to your ping | FPS, time and queues
dps = Damage meter
details = Damage meter
timestamps = Show the time
whispers = Whispers go to
chat tabs = Always show the tabs | Close group tabs when you leave
loot spam = Shorter and calmer
clock = Show the time
minimap = Minimap
rotate map = Rotate minimap
coordinates = Show coordinates
coords = Show coordinates
addon buttons = Show buttons
sell junk = Sell junk
vendor = Sell junk | Auto repair
repair = Auto repair
autoloot = Faster loot
cutscene = Skip cinematics
invite = Auto accept
error messages = Hide errors | Addon errors
camera = Camera distance
max zoom = Camera distance
graphics = Render scale | Spell effects
combat text = Damage numbers | Combat start and end
floating combat text = Damage numbers
music = Music
sound = Sound
queue sound = Sound
cursor = Cursor ring
find mouse = Cursor ring | Show it when you shake the mouse
bag columns = Bag slots per row
sort bags = Sort bags automatically
auction price = Auction prices
item level = Spec and item level | Item level
ilvl = Spec and item level | Gear check | Item level
alts = Show who has it | Forget all characters
color blind = Look | Colour set
colorblind = Look | Colour set
import = Export and import
profile = Profiles
uninstall = Turn off Slide UI | About
setup = Run the setup again
tooltip background = Background
tooltips = Tooltips
namplates = Nameplates
minmap = Minimap
how to move the party frames = Position
how do i change the font = Font
]]
local EXTRA = FOREVER and "" or [[
tab target = Smart Tab targeting
solo shuffle = Solo Shuffle | Show last Solo Shuffle round
spec profile = One per specialization
trinket = Party frames | Arena frames | Stunned and in danger
flag = Flag carriers
fc = Flag carriers
clean arena = Clean arenas
]]
local bad = 0
for typed, wanted in (WANTED .. EXTRA):gmatch("(.-) = (.-)\n") do
    local lines, there = ask(typed), false
    for i = 1, math.min(#lines, 3) do
        for one in (wanted .. " | "):gmatch("(.-) | ") do
            there = there or lines[i]:find(one .. " (", 1, true) == 1
        end
    end
    if there then
        print("ok\tsearch " .. typed)
    else
        bad = bad + 1
        print("FAIL\tsearch " .. typed .. " [" .. SlideUIWindow.note.text .. "] " .. table.concat(lines, "; ", 1, math.min(#lines, 4)))
    end
end
print((#ask("xyzzy") == 0 and SlideUIWindow.note.text == "Nothing found.") and "ok\tsearch nothing" or "FAIL\tsearch nothing")
ask("animation of the banana")
print(SlideUIWindow.note.text:find("closest", 1, true) and "ok\tsearch the closest" or "FAIL\tsearch the closest")
