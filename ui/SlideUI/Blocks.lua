-- The building blocks every frame of the suite is made of: bar, icon, cast bar and a row of auras, in one flat look.
-- Health, casts and auras are secret in arenas: they may go into a bar, a text or an alpha, but never into an "if" or a sum.
local _, ns = ...
local FOLDER = "Interface\\AddOns\\SlideUI\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function readable(value) -- Reminders.lua, which hands it on, comes later
    return ns.readable(value)
end
local EDGE = 3 -- pixels on the screen
local DARK, RIM = {0.043, 0.047, 0.059}, {0.19, 0.205, 0.235}
ns.RIM = RIM

-- The one frame everything has: a grey rim of two pixels, a dark line, then what it holds. rim is the outer block, back the
-- dark one in it. owner: draws both instead of the frame, for frames of the game that better get no field of ours.
local function back(frame, owner)
    local on = owner or frame
    for i, name in ipairs({"rim", "back"}) do
        frame[name] = on:CreateTexture(nil, "BACKGROUND", nil, i - 9) -- under icons that sit in this layer too
        frame[name]:SetTexture(WHITE)
    end
    frame.rim:SetAllPoints()
    local edge = ns.px(on, 2)
    frame.back:SetPoint("TOPLEFT", frame.rim, edge, -edge)
    frame.back:SetPoint("BOTTOMRIGHT", frame.rim, -edge, edge)
    ns.tint(frame.rim, RIM)
    ns.tint(frame.back, DARK)
end
ns.back = back

-- The frame of a single icon, for buttons and buffs alike: a grey rim, a dark line, then the icon. All on the lowest layer.
function ns.rim(frame, icon)
    local rim = {}
    for i, color in ipairs({RIM, DARK}) do
        rim[i] = frame:CreateTexture(nil, "BACKGROUND", nil, i - 8)
        rim[i]:SetColorTexture(unpack(color))
    end
    -- Two pixels and one pixel on the screen, so it follows the size of the frame.
    function rim.fit()
        for i, pixels in ipairs({3, 1}) do
            local gap = ns.px(frame, pixels)
            rim[i]:SetPoint("TOPLEFT", icon, -gap, gap)
            rim[i]:SetPoint("BOTTOMRIGHT", icon, gap, -gap)
        end
    end
    rim.fit()
    return rim
end

-- The same two lines around nothing: what lies behind stays visible.
function ns.hollow(frame, icon)
    local rim, lines = {}, {}
    for i, color in ipairs({RIM, DARK}) do
        lines[i] = {}
        for side = 1, 4 do
            lines[i][side] = frame:CreateTexture(nil, "BACKGROUND")
            lines[i][side]:SetColorTexture(unpack(color))
        end
    end
    function rim.fit()
        for i, pixels in ipairs({{3, 1}, {1, 0}}) do
            local out, inner = ns.px(frame, pixels[1]), ns.px(frame, pixels[2])
            local top, bottom, left, right = unpack(lines[i])
            top:SetPoint("TOPLEFT", icon, -out, out)
            top:SetPoint("BOTTOMRIGHT", icon, "TOPRIGHT", out, inner)
            bottom:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", -out, -inner)
            bottom:SetPoint("BOTTOMRIGHT", icon, out, -out)
            left:SetPoint("TOPLEFT", icon, -out, inner)
            left:SetPoint("BOTTOMRIGHT", icon, "BOTTOMLEFT", -inner, -inner)
            right:SetPoint("TOPLEFT", icon, "TOPRIGHT", inner, inner)
            right:SetPoint("BOTTOMRIGHT", icon, out, -inner)
        end
    end
    rim.fit()
    return rim
end

local function inset(region, frame)
    local edge = ns.px(frame, EDGE)
    region:SetPoint("TOPLEFT", edge, -edge)
    region:SetPoint("BOTTOMRIGHT", -edge, edge)
end
ns.back, ns.inset = back, inset

-- Two lines side by side with so much room between what they are around: how many pixels each may reach out, so that at least two stay
-- free. On a low screen and with small frames the same room is fewer pixels.
function ns.reach(frame, room, most)
    return math.min(math.max(math.floor((room / ns.px(frame, 1) + 0.01 - 2) / 2), 0), most)
end

-- A line around a frame for "this is the one". The colours of a set, such as "target" and "low", change with it.
function ns.outline(frame, color, out)
    local line = CreateFrame("Frame", nil, frame)
    local parts = {}
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local flat = side == "TOP" or side == "BOTTOM"
        local part = ns.block(line, color or "text", "OVERLAY")
        parts[#parts + 1] = part
        part:SetPoint(flat and side .. "LEFT" or "TOP" .. side)
        part:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side)
        part.flat = flat
    end
    function line.stretch(reach) -- pixels it lies outside. Again whenever the frame has another size on the screen.
        local gap, thick = ns.px(frame, reach or out or 3), ns.px(frame, 3)
        line:SetPoint("TOPLEFT", frame, -gap, gap)
        line:SetPoint("BOTTOMRIGHT", frame, gap, -gap)
        for _, part in ipairs(parts) do
            part[part.flat and "SetHeight" or "SetWidth"](part, thick)
        end
    end
    line.stretch()
    if ns.COLOR_SETS.standard[color] then
        ns.paint(function()
            for _, part in ipairs(parts) do
                part:SetColorTexture(unpack(ns.COLORS[color]))
            end
        end)
    end
    line.parts = parts
    line:Hide()
    return line
end

-- Left counts at once, right when let go, so the menu stays. The other buttons have nothing to do by themselves, they are for click
-- casting: ours, the game's own, or Clique, which finds the frames in ClickCastFrames.
local BUTTONS = {"LeftButtonDown", "RightButtonUp", "MiddleButtonDown"}
for i = 4, 31 do
    BUTTONS[#BUTTONS + 1] = "Button" .. i .. "Down"
end
function ns.allButtons(click)
    if not pcall(click.RegisterForClicks, click, unpack(BUTTONS)) then
        click:RegisterForClicks(unpack(BUTTONS, 1, 5)) -- the first five the game knows for sure
    end
end
-- team: a frame of your own side, where a spell on a click makes sense.
function ns.clickable(click, team)
    ns.allButtons(click)
    ClickCastFrames = ClickCastFrames or {}
    ClickCastFrames[click] = true
    if team then
        ns.teamFrame(click)
    end
end

-- The one of several that is chosen: a thick line around it, brighter, and a tick on a corner of its own. The line lies over the
-- edge, so the mouse going over it takes nothing away.
function ns.chosen(tile, on)
    if not tile.ring then
        tile.ring = ns.outline(tile, "blue", 1)
        tile.ring:SetFrameLevel(tile:GetFrameLevel() + 10)
        tile.wash = ns.block(tile, "blue", "BORDER") -- behind the picture, which keeps its colours
        tile.wash:SetAllPoints()
        tile.wash:SetAlpha(0.16)
        local corner = ns.block(tile.ring, "blue", "OVERLAY")
        corner:SetPoint("TOPRIGHT")
        corner:SetSize(21, 21)
        local over = CreateFrame("Frame", nil, tile.ring)
        over:SetAllPoints()
        tile.tick = ns.sign(over, "check", 17, "text")
        tile.tick:SetPoint("CENTER", corner)
    end
    tile.ring:SetShown(on)
    tile.wash:SetShown(on)
    tile.tick:SetShown(on)
end

-- Four corners around a frame: your focus. Another shape than the full line of the target, so both can be on one frame.
function ns.corners(frame, out)
    local holder = CreateFrame("Frame", nil, frame)
    local gap, thick = ns.px(frame, out or 6), ns.px(frame, 3)
    holder:SetPoint("TOPLEFT", -gap, gap)
    holder:SetPoint("BOTTOMRIGHT", gap, -gap)
    for _, corner in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}) do
        for _, flat in ipairs({true, false}) do
            local part = ns.block(holder, "text", "OVERLAY")
            part:SetPoint(corner)
            part:SetSize(flat and 4 * thick or thick, flat and thick or 4 * thick)
        end
    end
    holder:SetAlpha(0)
    return holder
end

-- Whether a frame's unit is your focus goes into the alpha of the corners, the answer may be secret.
function ns.drawFocus(corners, unit)
    if not unit or readable(UnitExists("focus")) == false then
        corners:SetAlpha(0)
    elseif ns.sameUnit(unit, "focus") then
        corners:SetAlpha(1)
    else
        ns.alphaFrom(corners, C_Secrets.CanCompareUnitTokens(unit, "focus") and UnitIsUnit(unit, "focus"), 1, 0)
    end
end

-- Skull, cross and the others, half over the upper edge of what it stands on. Which one it is stays secret, the game picks
-- the piece of the picture.
function ns.raidMark(parent, over, size)
    local mark = CreateFrame("Frame", nil, parent)
    mark:SetSize(size, size)
    mark:SetPoint("CENTER", over, "TOP", 0, 0)
    mark:SetFrameLevel(parent:GetFrameLevel() + 12)
    mark.art = mark:CreateTexture(nil, "OVERLAY")
    mark.art:SetAllPoints()
    mark.art:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    mark:Hide()
    function mark:Draw(unit)
        local index
        if unit then
            index = GetRaidTargetIndex(unit)
        end
        local there = type(index) ~= "nil"
        if there then
            mark.art:SetSpriteSheetCell(index, 4, 4)
        end
        mark:SetShown(there)
    end
    return mark
end

-- Listens only to these units. One frame for every two of them, more the game may not take at once.
function ns.unitEvents(names, units, handler)
    for i = 1, #units, 2 do
        local ears = CreateFrame("Frame")
        for name in pairs(names) do
            ears:RegisterUnitEvent(name, unpack(units, i, math.min(i + 1, #units)))
        end
        ears:SetScript("OnEvent", handler)
    end
end

-- Dims a frame unless the enemy targets the mate. unsure: how visible where the game doesn't let the two be compared.
function ns.showIfTargets(frame, enemy, mate, unsure)
    local target = enemy .. "target"
    if readable(UnitExists(target)) == false then
        frame:SetAlpha(0)
    elseif C_Secrets.CanCompareUnitTokens(target, mate) then
        ns.alphaFrom(frame, UnitIsUnit(target, mate), 1, 0)
    else
        local theirs, ours = ns.fullName(target), ns.fullName(mate)
        frame:SetAlpha(not (theirs and ours) and (unsure or 0) or theirs == ours and 1 or 0)
    end
end

-- fill is the status bar. Class colours can be secret, so they are calmed down by a grey veil instead of by numbers.
-- key: its background is as faint as the setting <key>Back says, without one like the player and target frame.
local seeThrough = {} -- [key] = the backgrounds
function ns.bar(parent, width, height, key)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    back(frame)
    key = key or "units"
    frame.rim:SetAlpha(0)
    local edge = ns.px(frame, 2)
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local flat = side == "TOP" or side == "BOTTOM"
        local line = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        line:SetColorTexture(unpack(RIM))
        line:SetPoint(flat and side .. "LEFT" or "TOP" .. side)
        line:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side)
        line[flat and "SetHeight" or "SetWidth"](line, edge)
    end
    seeThrough[key] = seeThrough[key] or {}
    table.insert(seeThrough[key], frame.back)
    frame.back:SetAlpha(ns.saved.glass)
    frame.fill = CreateFrame("StatusBar", nil, frame)
    inset(frame.fill, frame)
    ns.surface(frame.fill)
    frame.fill:SetMinMaxValues(0, 1)
    local veil = frame.fill:CreateTexture(nil, "ARTWORK", nil, 1)
    veil:SetAllPoints(frame.fill:GetStatusBarTexture())
    veil:SetColorTexture(unpack(ns.VEIL))
    frame.veil = veil
    return frame
end

function ns.fitBacks()
    for key, backs in pairs(seeThrough) do
        for _, texture in ipairs(backs) do
            texture:SetAlpha(ns.saved.glass)
        end
    end
end

-- The shade that runs round an icon while its time passes. Whoever switches it off keeps the number.
local swipes = {}
function ns.swipe(cooldown)
    swipes[#swipes + 1] = cooldown
    cooldown:SetDrawSwipe(ns.saved.swipe)
end

function ns.fitSwipes()
    for _, cooldown in ipairs(swipes) do
        cooldown:SetDrawSwipe(ns.saved.swipe and not cooldown.bare)
    end
end

-- The last three seconds of a number are gold and larger with each one, and each lands: it comes larger and settles. The time is mostly
-- secret, so the game itself picks the text by rules, and as one text has one size, each size has a Cooldown of its own over the first,
-- which is empty by then.
local LANDS = {{2.3, 2.1, 1.95}, {1.95, 1.75, 1.6}, {1.6, 1.4, 1.25}} -- how large with 1, 2 and 3 seconds left, one after the other
local BEAT = 0.05 -- seconds for each but the last
local LAST = {} -- {size, {from, to, number} ...}, the soonest first
do
    local known = {}
    for number, sizes in ipairs(LANDS) do
        for i = #sizes, 1, -1 do
            local size = sizes[i]
            if not known[size] then
                known[size] = {size}
                LAST[#LAST + 1] = known[size]
            end
            table.insert(known[size], {i == #sizes and number - 1 or number - i * BEAT, number - (i - 1) * BEAT, number})
        end
    end
end
local SOON = 1.6 -- the one size there is on an aura
local rules = {}
local function rulesFor(which)
    if rules[which] then
        return rules[which]
    end
    local up, list = Enum.NumericRuleFormatRounding.Up, {{threshold = 0, format = ""}}
    local function add(above, rule)
        rule.threshold, rule.rounding = above + 0.0001, up
        list[#list + 1] = rule
    end
    local gold = ("|cff%02x%02x%02x%%s|r"):format(ns.COLORS.gold[1] * 255, ns.COLORS.gold[2] * 255, ns.COLORS.gold[3] * 255)
    if which == "soon" then
        add(0, {step = 1, format = gold:format("%d")})
        add(#LANDS, {format = ""})
    elseif type(which) == "number" then
        for i = 2, #LAST[which] do
            local from, to, number = unpack(LAST[which][i])
            add(from, {format = gold:format(number)})
            add(to, {format = ""})
        end
    else -- as the game writes them without rules, always rounded up; "short" has no 1:33
        add(#LANDS, {step = 1, format = "%d"})
        if which ~= "short" then
            add(59, {step = 1, format = "%d:%02d", components = {{div = 60, step = 1, rounding = Enum.NumericRuleFormatRounding.Down}, {mod = 60}}})
        end
        for _, unit in ipairs({{which == "short" and 59 or 120, 60, "m"}, {3540, 3600, "h"}, {82800, 86400, "d"}}) do
            add(unit[1], {step = unit[2], format = "%d" .. unit[3], components = {{div = unit[2]}}})
        end
    end
    rules[which] = C_StringUtil.CreateNumericRuleFormatter()
    rules[which]:SetBreakpoints(list)
    return rules[which]
end

local function newLast(cooldown, i)
    local last = CreateFrame("Cooldown", nil, cooldown, "CooldownFrameTemplate")
    last.follows = true -- its size comes from the number, not from the settings
    last:SetAllPoints()
    last:SetDrawSwipe(false)
    last:SetDrawEdge(false)
    last:SetDrawBling(false)
    last:SetHideCountdownNumbers(cooldown:GetHideCountdownNumbers())
    last:SetCountdownFormatter(rulesFor(i))
    last.number = last:GetCountdownFontString()
    return last
end

-- cooldown.shift: how far its number stands from the middle. Returns start(method, ...) for whoever has to give it another time.
function ns.countLast(cooldown, short)
    local lasts
    cooldown:SetCountdownFormatter(rulesFor(short and "short" or "long"))
    local function start(method, ...)
        if not lasts then
            lasts = {}
            for i = 1, #LAST do
                lasts[i] = newLast(cooldown, i)
            end
        end
        local file, size, flags = cooldown:GetCountdownFontString():GetFont()
        for i, last in ipairs(lasts) do
            if last.size ~= size or last.shift ~= cooldown.shift then
                last.size, last.shift = size, cooldown.shift
                last.number:SetFont(file, size * LAST[i][1], flags)
                last.number:ClearAllPoints()
                last.number:SetPoint("CENTER", 0, cooldown.shift or 0)
            end
            last[method](last, ...)
        end
    end
    hooksecurefunc(cooldown, "Clear", function()
        for _, last in ipairs(lasts or {}) do
            last:Clear()
        end
    end)
    hooksecurefunc(cooldown, "SetHideCountdownNumbers", function(_, hide)
        for _, last in ipairs(lasts or {}) do
            last:SetHideCountdownNumbers(hide)
        end
    end)
    return start
end

-- The time of an aura is the game's alone. It fills one number and one text there, so the last seconds have one size.
local function countAura(button, cooldown)
    cooldown:SetCountdownFormatter(rulesFor("long"))
    local file, size, flags = cooldown:GetCountdownFontString():GetFont()
    local top = CreateFrame("Frame", nil, button)
    top:SetAllPoints()
    top:SetFrameLevel(cooldown:GetFrameLevel() + 1)
    local number = top:CreateFontString(nil, "OVERLAY")
    number:SetFont(file, size * SOON, flags)
    number:SetPoint("CENTER")
    local binding = C_DurationUtil.CreateDurationTextBinding()
    binding:SetFormatter(rulesFor("soon"))
    binding:SetZeroDurationText("")
    binding:SetExpiredText("")
    button:SetDurationText(number, {binding = binding})
end

local function newCooldown(parent, size)
    local cooldown = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
    cooldown:SetAllPoints()
    cooldown:SetDrawEdge(false)
    cooldown:SetDrawBling(false)
    cooldown:SetSwipeTexture(WHITE)
    cooldown:SetSwipeColor(0, 0, 0, 0.6)
    ns.swipe(cooldown)
    cooldown:SetReverse(true) -- bright when fresh, darker as it runs out
    cooldown:SetHideCountdownNumbers(false)
    local number = cooldown:GetCountdownFontString()
    number:SetFont(ns.FONT, math.max(size * 0.45, 8), "OUTLINE")
    number:SetTextColor(1, 1, 1)
    return cooldown
end

local function newArt(frame, layer)
    local art = frame:CreateTexture(nil, layer or "ARTWORK")
    inset(art, frame)
    art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return art
end

function ns.flatIcon(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    back(frame)
    frame.art = newArt(frame)
    frame.cooldown = newCooldown(frame, size)
    local start = ns.countLast(frame.cooldown)
    for _, method in ipairs({"SetCooldown", "SetCooldownFromDurationObject"}) do
        hooksecurefunc(frame.cooldown, method, function(_, ...)
            start(method, ...)
        end)
    end
    return frame
end

-- A recipe has the icon of what it makes: in WoW Forever many of their spells only have a placeholder.
local made = {}
local function iconOf(recipe)
    if not made[recipe] then
        local output, info = C_TradeSkillUI.GetRecipeOutputItemData(recipe), C_TradeSkillUI.GetRecipeInfo(recipe)
        made[recipe] = output and output.icon or info and info.icon or nil
    end
    return made[recipe]
end

-- The running cast of a unit: duration, direction, name, texture, whether it can't be kicked, spell. nil without one.
-- Only the info tells whether there is one: the duration of a channel stays after its end.
function ns.castOf(unit)
    local ways = Enum.StatusBarTimerDirection
    local name, _, texture, _, _, crafts, _, fixed, spell = UnitCastingInfo(unit)
    if type(name) ~= "nil" then
        if ns.readable(crafts) and ns.readable(spell) then
            texture = iconOf(spell) or texture
        end
        return UnitCastingDuration(unit), ways.ElapsedTime, name, texture, fixed, spell
    end
    local empowered
    name, _, texture, _, _, _, fixed, spell, empowered = UnitChannelInfo(unit)
    if type(name) ~= "nil" then
        if ns.readable(empowered) then
            return UnitEmpoweredChannelDuration(unit), ways.ElapsedTime, name, texture, fixed, spell
        end
        return UnitChannelDuration(unit), ways.RemainingTime, name, texture, fixed, spell
    end
end

-- A cast bar that follows a unit by itself. Casts that can't be kicked have another colour, dark stripes over the whole bar and a
-- line around it; the icon stays free, it says which cast it is. The bar of an enemy is faint while your own kick isn't ready, and bright again the
-- moment it is; one that can't be kicked never is. For those who want it (<key>Kick), the kick stands behind the bar with the gold
-- edge of a spell to press, once it is ready and reaches that far. Your own is always plain: whether an enemy could kick it is nothing to act on.
local WAITS = 0.4
ns.CAST = 32 -- as high as the cast bars of the frames are
function ns.castBar(parent, width, height, key)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    frame.icon = ns.flatIcon(frame, height)
    frame.icon:SetPoint("LEFT")
    frame.icon.cooldown:Hide()
    local bar = ns.bar(frame, width - height - ns.px(frame, 3), height, key)
    bar:SetPoint("RIGHT")
    bar.veil:Hide()
    frame.bar = bar
    frame.fixed = CreateFrame("Frame", nil, bar)
    frame.fixed:SetAllPoints(bar.fill)
    frame.fixed:SetFrameLevel(bar.fill:GetFrameLevel() + 1)
    local grey = frame.fixed:CreateTexture(nil, "ARTWORK")
    grey:SetAllPoints(bar.fill:GetStatusBarTexture())
    grey:SetTexture(ns.BAR)
    local rest = frame.fixed:CreateTexture(nil, "BORDER") -- the part still to come, so it is clear from the first moment
    rest:SetAllPoints()
    rest:SetAlpha(0.45)
    -- Sizes are secret on a plate, so the stripes go by what they are told. They run past the bar on all sides and are cut off at its
    -- edge, or their ends would show.
    local stripes, window = {}, CreateFrame("Frame", nil, frame.fixed)
    window:SetAllPoints()
    window:SetFrameLevel(frame.fixed:GetFrameLevel() + 1) -- on the same one the colour lies over them
    window:SetClipsChildren(true)
    frame.stripes = window
    local function hatch(wide, high)
        local edge = ns.px(frame, EDGE)
        wide, high = wide - 2 * edge, high - 2 * edge
        local step, past = high * 0.8, high * 0.5
        local count = math.max(0, math.ceil((wide + high) / step) + 1)
        for i = 1, math.max(count, #stripes) do
            local stripe = stripes[i] or window:CreateLine(nil, "ARTWORK", nil, 2)
            stripes[i] = stripe
            stripe:SetColorTexture(0, 0, 0, 0.5)
            stripe:SetThickness(high * 0.26)
            local from = (i - 1) * step - high
            stripe:SetStartPoint("BOTTOMLEFT", bar.fill, from - past, -past)
            stripe:SetEndPoint("BOTTOMLEFT", bar.fill, from + high + past, high + past)
            stripe:SetShown(i <= count)
        end
    end
    hatch(width - height - ns.px(frame, 3), height)
    ns.paint(function()
        ns.tint(grey, ns.COLORS.fixed)
        rest:SetColorTexture(unpack(ns.COLORS.fixed))
        bar.fill:SetStatusBarColor(unpack(frame.color or ns.COLORS.cast))
    end)
    local top = CreateFrame("Frame", nil, frame.fixed)
    top:SetIgnoreParentAlpha(true)
    top:SetAllPoints(bar.fill)
    top:SetFrameLevel(window:GetFrameLevel() + 1)
    frame.name = ns.text(top, math.max(height * 0.6, 8), "text", "OUTLINE")
    frame.name:SetPoint("CENTER")
    frame.name:SetWidth(width - height - 12) -- long names end in dots
    frame.kick = ns.flatIcon(frame, height)
    frame.kick:SetPoint("LEFT", frame, "RIGHT", ns.px(frame, 10), 0)
    frame.kick.cooldown:Hide()
    ns.outline(frame.kick, "gold", 2):Show()
    frame.kick:Hide()
    frame.ask = key and key .. "Kick" -- the setting for that
    -- The name stands in the middle, or with something on its sides (frame.sides = {left, right}) between them from the left on. There
    -- one that is too long gets a little smaller first, before it ends in dots.
    local high, SMALLER = height, {1, 0.93, 0.86}
    function frame:FitName()
        local sides, room = frame.sides, width - (frame.bare and 0 or high) - 12
        frame.name:ClearAllPoints()
        frame.name:SetPoint(sides and "LEFT" or "CENTER", sides and sides[1] or 0, 0)
        frame.name:SetJustifyH(sides and "LEFT" or "CENTER")
        room = sides and room + 12 - sides[1] - sides[2] or room
        for _, part in ipairs(SMALLER) do
            frame.name:SetFont(ns.FONT, high * 0.6 * part, "OUTLINE")
            if not sides or (readable(frame.name:GetUnboundedStringWidth()) or 0) <= room then
                break
            end
        end
        frame.name:SetWidth(room)
    end
    function frame:Fit(newHeight, newWidth)
        width = newWidth or width
        frame:SetWidth(width)
        frame:SetHeight(newHeight)
        frame.icon:SetSize(newHeight, newHeight)
        frame.kick:SetSize(newHeight, newHeight)
        frame.icon:SetShown(not frame.bare)
        bar:SetSize(frame.bare and width or width - newHeight - ns.px(frame, 3), newHeight)
        hatch(frame.bare and width or width - newHeight - ns.px(frame, 3), newHeight)
        high = newHeight
        frame:FitName()
    end
    frame:Hide()

    -- A kicked cast stays for a moment, full and still, and says so.
    local HOLD, SAME = 1, 0.6 -- seconds
    local kicked, by -- when, and by whom if the game tells
    local function drawKick()
        local own = by and (by == UnitGUID("player") or by == UnitGUID("pet")) or not by and ns.kickedAt and math.abs(ns.kickedAt - kicked) < SAME
        frame.name:SetText(own and "Kicked" or "Interrupted")
        bar.fill:SetStatusBarColor(unpack(own and {0.72, 0.54, 0.08} or ns.COLORS.calm))
    end
    local function drawReady()
        local ready, spell
        if frame.unit and frame.unit ~= "player" and readable(UnitCanAttack("player", frame.unit)) ~= false then
            ready, spell = ns.kickReady(frame.unit)
        end
        bar.fill:SetAlpha(ready == false and WAITS or 1)
        frame.kick:SetShown(spell ~= nil and frame.ask ~= nil and ns.db[frame.ask] == true)
        if spell then
            frame.kick.art:SetTexture(C_Spell.GetSpellTexture(spell))
        end
    end
    local function endKick()
        kicked = nil
        bar.fill:SetStatusBarColor(unpack(frame.color or ns.COLORS.cast))
    end

    local function update()
        if kicked then
            endKick()
        end
        local duration, way, name, texture, fixed
        if frame.unit then
            duration, way, name, texture, fixed = ns.castOf(frame.unit)
        end
        if not duration then
            frame:Hide()
            return
        end
        frame.name:SetText(name)
        if frame.sides then
            frame:FitName()
        end
        frame.icon.art:SetTexture(texture)
        bar.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, way)
        if frame.unit == "player" then -- nobody kicks themselves
            frame.fixed:SetAlpha(0)
        else
            ns.alphaFrom(frame.fixed, fixed, 1, 0)
            ns.alphaFrom(frame.kick, fixed, 0, 1)
        end
        drawReady()
        frame:Show()
    end

    local events = CreateFrame("Frame")
    events:SetScript("OnEvent", function(_, event, _, _, _, fourth, fifth)
        local who
        if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
            who = fourth
        elseif event == "UNIT_SPELLCAST_EMPOWER_STOP" then
            who = fifth
        end
        if type(who) ~= "nil" and frame:IsShown() then -- nobody: the caster stopped
            kicked, by = GetTime(), ns.readable(who)
            bar.fill:SetMinMaxValues(0, 1)
            bar.fill:SetValue(1)
            bar.fill:SetAlpha(1)
            frame.fixed:SetAlpha(0)
            frame.kick:Hide()
            drawKick()
        elseif not kicked or event:find("START$") then
            update()
        end
    end)
    -- The end of a cast can come without an event, for instance when its unit goes out of sight.
    local since = 0
    frame:SetScript("OnUpdate", function(_, passed)
        if kicked then
            if GetTime() - kicked < HOLD then
                drawKick()
            else
                update()
            end
            return
        end
        since = since + passed
        if since > 0.2 then
            since = 0
            if frame.unit and not ns.castOf(frame.unit) then
                frame:Hide()
            elseif frame.unit then
                drawReady()
            end
        end
    end)
    function frame:SetUnit(unit)
        frame.unit = unit
        events:UnregisterAllEvents()
        for _, event in ipairs(unit and {"START", "STOP", "DELAYED", "FAILED", "INTERRUPTED", "INTERRUPTIBLE", "NOT_INTERRUPTIBLE",
                "CHANNEL_START", "CHANNEL_STOP", "CHANNEL_UPDATE", "EMPOWER_START", "EMPOWER_STOP", "EMPOWER_UPDATE"} or {}) do
            events:RegisterUnitEvent("UNIT_SPELLCAST_" .. event, unit)
        end
        update()
    end
    function frame:Sample(name, texture, at, fixed)
        if kicked then
            endKick()
        end
        frame.name:SetText(name)
        frame.icon.art:SetTexture(texture)
        bar.fill:SetMinMaxValues(0, 1)
        bar.fill:SetValue(at)
        bar.fill:SetAlpha(1)
        frame.fixed:SetAlpha(fixed and 1 or 0)
        local _, spell = ns.kickReady("player")
        frame.kick:SetShown(spell ~= nil and not fixed and frame.ask ~= nil and ns.db[frame.ask] == true)
        frame.kick:SetAlpha(1)
        if spell then
            frame.kick.art:SetTexture(C_Spell.GetSpellTexture(spell))
        end
        frame:Show()
    end
    return frame
end

-- The glow of every cooldown that is running on someone, protection or burst: a gold rim that fades out. It stands still, as
-- nothing inside an aura button may be started later.
ns.LIT_GAP = 12 -- between two that glow
function ns.runningGlow(frame)
    ns.outline(frame, "gold", 2):Show()
    for i, alpha in ipairs({0.45, 0.2}) do
        local soft = ns.outline(frame, "gold", 2 + i * 2)
        soft:SetAlpha(alpha)
        soft:Show()
    end
end

-- A row of auras, filled by the game. Each group is {filter = "...", count = 3, spells = {[id] = true} or nil}: a spell list
-- only works for debuffs on enemies and buffs on friends, elsewhere it would hide everything. An aura that fits two groups
-- shows twice, so filters exclude each other with "!". Nothing inside may be touched once auras are secret: everything is
-- finished here. A group may have a size of its own, skip = {[id] = true} and be lit. grow: "LEFT", "RIGHT" or "CENTER".
-- gap: pixels between two of them. edge: the colour of a thin line in it. around: no icon but a thick frame around that one, for as
-- long as there is such an aura. What you can remove is light blue on all frames, protections are golden.
-- healer: with the sign for healers on it. A group with a face shows that texture in place of the aura's own, one with stacks their number.
-- tip: where the tooltip stands, "TOP" or "BOTTOM". Only for rows beside what is clicked: an icon takes the mouse from what lies below.
local GROW = {LEFT = {"TOPRIGHT", "Left"}, RIGHT = {"TOPLEFT", "Right"}, CENTER = {"TOPLEFT", "Right"},
    STANDING = {"BOTTOMLEFT", "Right", "Up"}} -- small icons stand on the same line as big ones
function ns.auras(parent, size, grow, groups, tip)
    local row = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    row:Hide()
    row:SetUnit("none")
    row:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
    row:SetFlowLayoutAnchorPoint(GROW[grow][1])
    row:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[GROW[grow][2]], AnchorUtil.FlowDirection[GROW[grow][3] or "Down"])
    for i, group in ipairs(groups) do
        local size, gap = group.size or size, ns.px(parent, group.gap or group.lit and ns.LIT_GAP or 5)
        row:AddAuraGroup("Group" .. i, group.filter, {
            maxFrameCount = group.count or 3,
            candidateFilters = (group.spells or group.skip) and {includeSpellIDs = group.spells, excludeSpellIDs = group.skip} or group.candidates,
            sortMethod = AuraContainerSortMethod.AuraInstanceIDOnly,
            sortDirection = AuraContainerSortDirection.Normal,
            layout = {elementWidth = size, elementHeight = size, elementSpacing = gap, elementSpacingX = gap, layoutIndex = i},
            initializeFrame = function(button)
                button:SetSize(size, size)
                button:EnableMouse(false)
                if group.around then
                    local whole = CreateFrame("Frame", nil, button)
                    whole:SetAllPoints(group.around)
                    ns.outline(whole, "dark", -3):Show()
                    ns.outline(whole, "us", 0):Show()
                    return
                end
                if tip then
                    button:SetMouseMotionEnabled(true) -- clicks still go through
                    button:SetTooltipAnchorPoint("ANCHOR_" .. tip, 0, tip == "TOP" and 6 or -6)
                end
                button:SetFlattensRenderLayers(true)
                back(button)
                button:SetIcon(newArt(button))
                if group.face then
                    local face = newArt(button)
                    face:SetDrawLayer("ARTWORK", 1)
                    face:SetTexture(group.face)
                end
                local cooldown = newCooldown(button, size)
                button:SetDurationCooldown(cooldown)
                countAura(button, cooldown)
                if group.stacks then
                    local top = CreateFrame("Frame", nil, button)
                    top:SetAllPoints()
                    top:SetFrameLevel(cooldown:GetFrameLevel() + 1)
                    local count = ns.text(top, math.max(size * 0.34, 10), "gold", "OUTLINE")
                    count:SetPoint("BOTTOMRIGHT", -2, 2)
                    button:SetApplicationCount(count)
                end
                if group.healer then
                    ns.sitHealer(button, cooldown)
                end
                if group.lit then
                    ns.runningGlow(button)
                end
                if group.edge then
                    ns.outline(button, group.edge, 0):Show()
                end
            end,
        })
    end
    local watched, who
    function row:Watch(unit)
        local guid = unit and ns.readable(UnitGUID(unit))
        local other = guid and unit == watched and guid ~= who
        row:SetUnit(unit or "none")
        row:SetShown(unit ~= nil)
        watched, who = unit, guid
        if other then
            row:Again()
        end
    end
    -- Somebody else goes by the same name now, as after a change of target. The game doesn't notice, and in a fight it leaves
    -- the wish of an addon for later. It only reads at once what comes into view.
    function row:Again()
        if watched then
            row:SetUnit("none")
            row:SetUnit(watched)
            row:UpdateAllAuras()
            if not (InCombatLockdown() and row:IsProtected()) then
                row:Hide()
                row:Show()
            end
        end
    end
    return row
end

-- What the game's own group frames show of a boss, in retail: what is marked for them, and beside it what it tells no addon.
ns.BOSS = "HARMFUL|!CROWD_CONTROL|!RAID_PLAYER_DISPELLABLE|RAID_IN_COMBAT"
function ns.bossDebuffs(parent, size, grow)
    local row = ns.auras(parent, size, grow, {{filter = ns.BOSS, count = 1}})
    row.hidden = ns.hiddenDebuff(parent, size)
    local watch = row.Watch
    function row:Watch(unit)
        watch(row, unit)
        row.hidden:Watch(unit)
    end
    return row
end

-- The game draws it by itself, on this frame.
function ns.hiddenDebuff(parent, size)
    local hidden, watched, anchor = CreateFrame("Frame", nil, parent), nil, nil
    hidden:SetSize(size, size)
    function hidden:Watch(unit)
        if unit == watched then
            return
        end
        watched = unit
        if anchor then
            C_UnitAuras.RemovePrivateAuraAnchor(anchor)
        end
        anchor = unit and C_UnitAuras.AddPrivateAuraAnchor({
            unitToken = unit, auraIndex = 1, parent = hidden, showCooldownFrame = true, showCooldownEdge = false, showCountdownNumbers = false,
            showDispelIcon = false, isContainer = false,
            iconInfo = {iconAnchor = {point = "CENTER", relativeTo = hidden, relativePoint = "CENTER", offsetX = 0, offsetY = 0}, iconWidth = size, iconHeight = size},
        }) or nil
    end
    return hidden
end

-- A sign with a dark rim, so it can be seen over anything.
function ns.boldSign(parent, key, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    for i, way in ipairs({{-1.5, -1.5}, {-1.5, 1.5}, {1.5, -1.5}, {1.5, 1.5}, {0, 0}}) do
        local part = ns.sign(holder, key, size, i < 5 and "dark" or "text")
        part:SetDrawLayer("OVERLAY", i < 5 and 1 or 2)
        part:SetPoint("CENTER", way[1], way[2])
    end
    return holder
end

-- Two crossed lines over a frame: nothing came of it.
function ns.cross(parent, size)
    local cross = CreateFrame("Frame", nil, parent)
    cross:SetAllPoints()
    cross:SetFrameLevel(parent:GetFrameLevel() + 3)
    for i, color in ipairs({"dark", "text"}) do
        for _, way in ipairs({{"TOPLEFT", "BOTTOMRIGHT"}, {"BOTTOMLEFT", "TOPRIGHT"}}) do
            local line = cross:CreateLine(nil, "OVERLAY", nil, i)
            line:SetColorTexture(unpack(ns.COLORS[color]))
            line:SetThickness(size * (i == 1 and 0.18 or 0.09))
            line:SetStartPoint(way[1])
            line:SetEndPoint(way[2])
        end
    end
    return cross
end

-- Lies on the icon of an enemy after the own kick: with the seconds of the lockout, or grey and crossed out for a miss.
function ns.lockIcon(icon, size)
    local lock = ns.flatIcon(icon, size)
    lock:SetAllPoints()
    lock:SetFrameLevel(icon:GetFrameLevel() + 5)
    lock:Hide()
    local cross = ns.cross(lock, size)
    local drawn
    function lock:Draw(unit)
        local found = unit and ns.lockoutOf and ns.lockoutOf(unit) or nil
        if found ~= drawn then
            drawn = found
            if found then
                lock.art:SetTexture(found.texture)
                lock.art:SetDesaturated(found.missed == true)
                cross:SetShown(found.missed == true)
                if found.missed then
                    lock.cooldown:Clear()
                else
                    lock.cooldown:SetCooldown(found.start, found.seconds)
                end
            end
        end
        lock:SetShown(found ~= nil)
    end
    return lock
end

-- An enemy was immune to your spell: for a moment its icon with a shield struck out lies where a failed kick shows too. Without a
-- spell it stays as long as nobody can attack them at all.
local SHOWN, FADES = 1, 0.25
function ns.immuneSign(icon, size)
    local sign = ns.flatIcon(icon, size)
    sign:SetAllPoints()
    sign:SetFrameLevel(icon:GetFrameLevel() + 7)
    sign.cooldown:Hide()
    local dim = sign:CreateTexture(nil, "ARTWORK", nil, 1)
    dim:SetAllPoints(sign.art)
    dim:SetColorTexture(0, 0, 0)
    local shield = ns.boldSign(sign, "auras", size * 0.8)
    local over = CreateFrame("Frame", nil, shield)
    over:SetAllPoints()
    for i, color in ipairs({"dark", "text"}) do
        local line = over:CreateLine(nil, "OVERLAY", nil, i)
        line:SetColorTexture(unpack(ns.COLORS[color]))
        line:SetThickness(size * (i == 1 and 0.2 or 0.09))
        line:SetStartPoint("BOTTOMLEFT", shield, size * 0.02, size * 0.02)
        line:SetEndPoint("TOPRIGHT", shield, -size * 0.02, -size * 0.02)
    end
    -- With a spell in a corner of it, so it can still be seen which one it was. Alone large in the middle.
    local function place(corner)
        shield:SetScale(corner and 0.72 or 1)
        shield:ClearAllPoints()
        shield:SetPoint(corner and "BOTTOMRIGHT" or "CENTER")
        dim:SetAlpha(corner and 0.2 or 0.45)
    end
    place(false)
    local ends, held = 0, false
    function sign:Flash(texture)
        ends = GetTime() + SHOWN
        sign.art:SetTexture(texture)
        place(true)
        sign:SetAlpha(1)
        sign:Show()
    end
    function sign:Hold(on)
        if on == held then
            return
        end
        held = on
        if on then
            sign.art:SetTexture(nil)
            place(false)
            sign:SetAlpha(1)
            sign:Show()
        else
            ends = GetTime() + FADES
        end
    end
    sign:SetScript("OnUpdate", function()
        local left = ends - GetTime()
        if held then
            return
        elseif left <= 0 then
            sign:Hide()
        else
            sign:SetAlpha(math.min(1, left / FADES))
        end
    end)
    sign:Hide()
    return sign
end

-- An enemy in an arena nobody can attack right now, such as a burrowed shaman: the game marks Burrow in no way an addon could ask
-- for on enemies. Whoever is out of sight can't be attacked either and doesn't count. How often the game said so is noted.
local since = {}
function ns.untouchable(unit)
    local is = select(2, IsInInstance()) == "arena" and readable(C_PvP.GetActiveMatchState()) == Enum.PvPMatchState.Engaged
        and readable(UnitExists(unit)) and readable(UnitIsVisible(unit)) and readable(UnitCanAttack("player", unit)) == false
        and readable(UnitIsDeadOrGhost(unit)) ~= true or false
    if is and not since[unit] then
        SlideUIProfiles.untouchable = (SlideUIProfiles.untouchable or 0) + 1
    end
    since[unit] = is or nil
    return is
end

-- show(is, texture) is called once an enemy was immune, is(unit) tells whether that one is it. The game doesn't say whose hit it
-- was, so it only counts right after your own cast at this enemy. A trap or whatever else lands on the ground goes at nobody by
-- name and may take a while: it counts for longer and for every enemy, but only if it is crowd control. In arenas the game keeps
-- secret whom you aimed at. Then crowd control and kicks may have gone at anybody, everything else at the target.
local HIT, LAID, PAUSE, LOST = 0.5, 3, 2, 15 -- seconds
local immune = {}
local grounds
function ns.isGround(spell)
    if not grounds then
        grounds = {}
        for one in (ns.AIMS.ground or ""):gmatch("%d+") do
            grounds[tonumber(one)] = true
        end
    end
    return grounds[spell] == true
end
function ns.onImmune(show)
    immune[#immune + 1] = show
    if #immune > 1 then
        return
    end
    local sent, casts, last = {}, {}, {}
    local anybody = {}
    for _, list in ipairs({"kick", "lock", "follow", "peel"}) do
        for _, spell in ipairs(ns.callSpells and ns.callSpells[list] or {}) do
            anybody[spell] = true
        end
    end
    local function who(unit)
        local name = ns.fullName(unit)
        return {id = readable(UnitGUID(unit)), name = name and ns.nameKey(name)}
    end
    local function same(one, other)
        if one.id and other.id then
            return one.id == other.id
        end
        return one.name ~= nil and one.name == other.name
    end
    local function aimedAt(name)
        for _, unit in ipairs({"target", "mouseover", "focus", "arena1", "arena2", "arena3"}) do
            local full = readable(UnitExists(unit)) and ns.fullName(unit)
            if full and (ns.nameKey(full) == ns.nameKey(name) or readable((UnitName(unit))) == name) then
                return unit
            end
        end
        return "target"
    end
    local function forget(now)
        for i = #casts, 1, -1 do
            if now > casts[i].ends then
                table.remove(casts, i)
            end
        end
    end
    ns.unitEvents({UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_SUCCEEDED = true}, {"player"}, function(_, event, _, one, two, three)
        local now = GetTime()
        if event == "UNIT_SPELLCAST_SENT" then
            local name, cast, spell = readable(one), readable(two), readable(three)
            local hidden = issecretvalue(one)
            for other, was in pairs(sent) do
                sent[other] = now - was.at < LOST and was or nil
            end
            if not (ns.db.enemiesImmune or ns.db.platesImmune) or not cast or not spell then
                return
            elseif name and name ~= "" then
                local unit = aimedAt(name)
                if readable(UnitExists(unit)) and readable(UnitCanAttack("player", unit)) ~= false then
                    sent[cast] = {at = now, spell = spell, enemy = who(unit)}
                end
            elseif hidden and not ns.isGround(spell) then
                sent[cast] = {at = now, spell = spell, enemy = not anybody[spell] and not ns.returnWords(spell) and who("target") or nil}
            elseif ns.returnWords(spell) then
                sent[cast] = {at = now, spell = spell, laid = true}
            end
            return
        end
        local cast = readable(one)
        local landed = cast and sent[cast]
        if landed then
            sent[cast] = nil
            landed.ends = now + (landed.laid and LAID or HIT)
            forget(now)
            table.insert(casts, 1, landed)
        end
    end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("UNIT_COMBAT")
    events:SetScript("OnEvent", function(_, _, unit, action)
        unit = readable(unit)
        if not casts[1] or not unit or readable(action) ~= "IMMUNE" or readable(UnitCanAttack("player", unit)) == false then
            return
        end
        local now, enemy = GetTime(), who(unit)
        forget(now)
        local key = enemy.name or enemy.id
        for _, cast in ipairs(casts) do -- the latest first
            if key and (not cast.enemy or same(cast.enemy, enemy)) then
                if now - (last[key] or -PAUSE) >= PAUSE then
                    last[key] = now
                    for _, tell in ipairs(immune) do
                        tell(function(other) return same(enemy, who(other)) end, C_Spell.GetSpellTexture(cast.spell))
                    end
                end
                return
            end
        end
    end)
end

-- Precognition on the icon of who has it: for its seconds nothing can stop their casts, so the kick stays where it is. Only
-- where the game lets an addon ask for it.
local PRECOGNITION = 377362
function ns.precognition(icon, size)
    local sign = ns.flatIcon(icon, size)
    sign:SetAllPoints()
    sign:SetFrameLevel(icon:GetFrameLevel() + 4)
    sign.art:SetTexture(C_Spell.GetSpellTexture(PRECOGNITION))
    ns.outline(sign, "gold", 2):Show()
    sign:Hide()
    local ends
    function sign:Draw(unit)
        local aura = unit and not ns.forever and not C_Secrets.ShouldSpellAuraBeSecret(PRECOGNITION) and C_UnitAuras.GetUnitAuraBySpellID(unit, PRECOGNITION) or nil
        local till = aura and ns.readable(aura.expirationTime)
        sign:SetShown(till ~= nil)
        if till and till ~= ends then
            sign.cooldown:SetCooldown(till - aura.duration, aura.duration)
        end
        ends = till
    end
    return sign
end

-- On every health bar: frames, nameplates and raid frames.
function ns.addShield(block, bar)
    -- Shields fill the missing health, hatched.
    local shield = CreateFrame("StatusBar", nil, bar.fill)
    shield:SetStatusBarTexture("Interface\\RaidFrame\\Shield-Overlay")
    shield:GetStatusBarTexture():SetTexture("Interface\\RaidFrame\\Shield-Overlay", "REPEAT", "REPEAT")
    shield:GetStatusBarTexture():SetHorizTile(true)
    shield:GetStatusBarTexture():SetVertTile(true)
    shield:SetPoint("TOPLEFT", bar.fill:GetStatusBarTexture(), "TOPRIGHT")
    shield:SetPoint("BOTTOMRIGHT", bar.fill)
    shield:SetMinMaxValues(0, 1)
    shield:SetValue(0)
    shield:SetFrameLevel(bar.fill:GetFrameLevel() + 2)
    block.shield = shield
    -- A dark line in front of it, or it could be taken for health on a light class.
    local front = ns.block(shield, "dark", "OVERLAY")
    front:SetPoint("TOPLEFT")
    front:SetPoint("BOTTOMLEFT")
    front:SetWidth(ns.px(bar, 2))
    -- More shield than missing health: a bright edge at the end of the bar.
    block.over = bar.fill:CreateTexture(nil, "OVERLAY")
    block.over:SetPoint("TOPRIGHT")
    block.over:SetPoint("BOTTOMRIGHT")
    block.over:SetWidth(ns.px(bar, 6))
    block.over:SetColorTexture(1, 1, 1)
    block.over:SetAlpha(0)
    block.prediction = CreateUnitHealPredictionCalculator()
    block.prediction:SetDamageAbsorbClampMode(Enum.UnitDamageAbsorbClampMode.MissingHealth)
end

function ns.addHeals(block, bar)
    -- What is being healed right now, faint behind the health, and what swallows healing, dark over its end.
    local heal = CreateFrame("StatusBar", nil, bar.fill)
    heal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    heal:SetStatusBarColor(1, 1, 1, 0.3)
    heal:SetPoint("TOPLEFT", bar.fill:GetStatusBarTexture(), "TOPRIGHT")
    heal:SetPoint("BOTTOMRIGHT", bar.fill)
    heal:SetMinMaxValues(0, 1)
    heal:SetValue(0)
    block.heal = heal
    local eaten = CreateFrame("StatusBar", nil, bar.fill)
    eaten:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    eaten:SetStatusBarColor(0.043, 0.047, 0.059, 0.7)
    eaten:SetReverseFill(true)
    eaten:SetAllPoints(bar.fill:GetStatusBarTexture())
    eaten:SetMinMaxValues(0, 1)
    eaten:SetValue(0)
    block.eaten = eaten
end

function ns.drawShield(block, unit)
    UnitGetDetailedHealPrediction(unit, nil, block.prediction)
    block.shield:SetMinMaxValues(0, block.prediction:GetMissingHealth())
    local amount, more = block.prediction:GetDamageAbsorbs()
    block.shield:SetValue(amount)
    ns.alphaFrom(block.over, more, 1, 0)
end

-- The one sign for healers, everywhere the same: a shield with a cross.
function ns.healerSign(parent, size)
    local sign = CreateFrame("Frame", nil, parent)
    sign:SetSize(size, size)
    ns.picture(sign, "healer", size):SetAllPoints()
    return sign
end

-- Somebody who hasn't answered yet, as in the game's own ready check. A cross would say no.
function ns.openSign(parent, size)
    local sign = ns.text(parent, size, "gold", "OUTLINE")
    sign:SetPoint("CENTER")
    sign:SetText("?")
    return sign
end

-- What stands without a box around it: larger under the mouse, pressed it gives way.
function ns.grows(button, grow)
    local over, down, now = false, false, 1
    local function point(on)
        over, down = on, false
    end
    button:HookScript("OnEnter", function() point(true) end)
    button:HookScript("OnLeave", function() point(false) end)
    button:HookScript("OnMouseDown", function() down = true end)
    button:HookScript("OnMouseUp", function() down = false end)
    button:HookScript("OnHide", function()
        point(false)
        now = 1
        grow(1)
    end)
    button:HookScript("OnUpdate", function(_, passed)
        local goal = down and 0.94 or over and 1.1 or 1
        if now ~= goal then
            now = math.abs(goal - now) < 0.005 and goal or now + (goal - now) * math.min(1, passed * 18)
            grow(now)
        end
    end)
end

-- The ring around it while the mouse is there.
function ns.ring(frame, size)
    local ring = frame:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(FOLDER .. "circle_big")
    ring:SetPoint("CENTER")
    ring:SetSize(size, size)
    ring:Hide()
    return ring
end

-- The same for a bare sign: art grows and gets that ring, with a dark edge. Returns keep(on): the ring stays, in light blue.
function ns.ringed(button, art, size, grow)
    local under, ring = ns.ring(art, size + 4), ns.ring(art, size + 2)
    under:SetDrawLayer("BORDER")
    ns.tint(under, ns.COLORS.dark)
    local over, kept = false, false
    local function light()
        under:SetShown(over or kept)
        ring:SetShown(over or kept)
        ns.tint(ring, ns.COLORS[over and "text" or "lightblue"])
    end
    for event, on in pairs({OnEnter = true, OnLeave = false, OnHide = false}) do
        button:HookScript(event, function()
            over = on
            light()
        end)
    end
    ns.grows(button, grow or function(scale) art:SetScale(scale) end)
    return function(on)
        kept = on
        light()
    end
end

-- A round icon to pick, without a box around it. It stands in a place of its own size, so it grows from its middle.
function ns.pickIcon(button, size)
    local place = CreateFrame("Frame", nil, button)
    place:SetSize(size, size)
    local icon = ns.flatIcon(place, size)
    icon:SetPoint("CENTER")
    icon:EnableMouse(false)
    icon.cooldown:Hide()
    ns.tint(icon.rim, DARK)
    ns.rounded({icon.rim, icon.back, icon.art}, true)
    icon.ring = ns.ring(icon, size * 1.16)
    -- The word below goes along with it: quiet like the others, bright and larger under the mouse or chosen.
    local word = CreateFrame("Frame", nil, button)
    word:SetSize(1, 1)
    word:SetPoint("TOP", place, "BOTTOM", 0, -11)
    icon.word = ns.text(word, 14, "soft", "OUTLINE")
    icon.word:SetPoint("TOP")
    local over = false
    -- Both stay while the mouse is there, however often the window is drawn anew.
    local function light()
        local lit = over or icon.chosen or false
        icon.ring:SetShown(lit)
        icon.word:SetTextColor(unpack(ns.COLORS[lit and "text" or "soft"]))
    end
    local function point(on)
        over = on
        light()
    end
    function icon.choose(on)
        icon.chosen = on
        light()
    end
    button:HookScript("OnEnter", function() point(true) end)
    button:HookScript("OnLeave", function() point(false) end)
    button:HookScript("OnHide", function() point(false) end)
    ns.grows(button, function(scale)
        icon:SetScale(scale)
        word:SetScale(1 + (scale - 1) * 1.6) -- small letters need more of it to be seen
    end)
    icon.place = place
    return icon
end

-- Names and signs of the small frames of a big battle, so more of a name has room beside the sign. The game's own are as small.
function ns.fitName(name, sign, small)
    name:SetFont(ns.FONT, small and 10 or 12, "OUTLINE")
    sign:SetSize(small and 13 or 17, small and 13 or 17)
end

-- On the corner of an icon, above its clock.
function ns.sitHealer(icon, cooldown)
    local sign = ns.healerSign(icon, 28)
    sign:SetPoint("CENTER", icon, "BOTTOMRIGHT", -4, 4)
    sign:SetFrameLevel(cooldown:GetFrameLevel() + 2)
end

-- 0 for a power that is full, empty or not there at all, else 1: not worth a bar. The amount is secret almost everywhere, so
-- the game turns it into the alpha.
local restCurve
function ns.powerAlpha(unit, kind)
    if ns.readable(UnitPowerMax(unit, kind)) == 0 then
        return 0
    end
    if not restCurve then
        restCurve = C_CurveUtil.CreateCurve()
        restCurve:SetType(Enum.LuaCurveType.Linear)
        for _, point in ipairs({{0, 0}, {0.004, 0}, {0.005, 1}, {0.994, 1}, {0.995, 0}, {1, 0}}) do
            restCurve:AddPoint(point[1], point[2])
        end
    end
    return UnitPowerPercent(unit, kind, false, restCurve)
end

-- 1 while somebody's trinket is gone, or while it is there, else 0. As long as the game hasn't told of one it is neither.
-- It only tells of one it was asked for, and the frames that ask can be off.
local askedAt = {}
function ns.askTrinket(unit)
    if type((C_PvP.GetArenaCrowdControlInfo(unit))) == "nil" and GetTime() - (askedAt[unit] or -5) >= 5 then
        askedAt[unit] = GetTime()
        C_PvP.RequestCrowdControlSpell(unit)
    end
end

local trinketCurves = {}
function ns.trinketAlpha(unit, gone)
    ns.askTrinket(unit)
    local duration = C_PvP.GetArenaCrowdControlDuration(unit)
    if not duration or type((C_PvP.GetArenaCrowdControlInfo(unit))) == "nil" then
        return 0
    end
    local curve = trinketCurves[gone]
    if not curve then
        curve = C_CurveUtil.CreateCurve()
        curve:SetType(Enum.LuaCurveType.Linear)
        local before, after = gone and 0 or 1, gone and 1 or 0
        for _, point in ipairs({{0, before}, {0.05, before}, {0.06, after}, {1000, after}}) do
            curve:AddPoint(point[1], point[2])
        end
        trinketCurves[gone] = curve
    end
    return duration:EvaluateRemainingDuration(curve)
end

-- Value may be secret.
function ns.alphaFrom(frame, value, yes, no)
    if issecretvalue(value) then
        frame:SetAlphaFromBoolean(value, yes, no)
    else
        frame:SetAlpha(value and yes or no)
    end
end

-- Something of the game that stands elsewhere for as long as wanted() says so: seat() puts it there. Where the game wants it
-- meanwhile is remembered, and there it goes back. Gives a function to call when the answer may have changed.
function ns.borrow(frame, wanted, seat)
    local place, moving, held = {frame:GetPoint(1)}, false, false
    local function follow()
        local on = wanted() == true
        if moving or not on and not held then
            return
        end
        held, moving = on, true
        frame:ClearAllPoints()
        if on then
            seat()
        elseif place[1] then
            frame:SetPoint(unpack(place))
        end
        moving = false
    end
    hooksecurefunc(frame, "SetPoint", function(_, ...)
        if not moving then
            place, held = {...}, false
            follow()
        end
    end)
    return follow
end

-- In WoW Forever names have two parts, and the second one comes where the realm is in Retail.
local SPLIT = ns.forever and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or "-"

-- "Name-Realm" as the scoreboard writes it, or "Name Surname", nil while it is secret. The game's own GetUnitName fails on
-- secret names.
function ns.fullName(unit)
    local name, realm = UnitName(unit)
    name, realm = ns.readable(name), ns.readable(realm)
    return name and (realm and realm ~= "" and name .. SPLIT .. realm or name)
end

-- The same for every way the game writes a name: links have a hyphen between first and last name.
function ns.nameKey(name)
    return ns.forever and name and (name:gsub("[%s%-]+", " ")) or name
end

-- Whether a name from the chat or a tooltip is yours.
function ns.isMe(name)
    if not ns.forever then
        return name ~= nil and Ambiguate(name, "none") == UnitName("player")
    end
    return name ~= nil and (name == UnitName("player") or ns.nameKey(name) == ns.nameKey(ns.fullName("player")))
end

-- Whether two unit names mean the same player, as far as the game tells.
function ns.sameUnit(unit, other)
    if C_Secrets.CanCompareUnitTokens(unit, other) and ns.readable(UnitIsUnit(unit, other)) then
        return true
    end
    if ns.readable(UnitIsPlayer(unit)) == false then -- many creatures share a name
        return false
    end
    local name, realm = UnitName(unit)
    local otherName, otherRealm = UnitName(other)
    name, realm = ns.readable(name), ns.readable(realm)
    return name ~= nil and name == ns.readable(otherName) and realm == ns.readable(otherRealm)
end

function ns.classColor(fill, unit)
    local class = UnitClassBase(unit)
    if issecretvalue(class) or class then
        fill:SetStatusBarColor(ns.classShade(class))
    else
        fill:SetStatusBarColor(ns.shade(0.72, 0.74, 0.78))
    end
end

-- What a unit spends. The game's own blue is too dark on black, and no power may look like the health of its class.
local MANA, DEEP, ORANGE = {0.2, 0.9, 1}, {0.1, 0.35, 0.95}, {1, 0.5, 0.1}
function ns.powerColor(token, class)
    if token == "ENERGY" and class == "ROGUE" then
        return unpack(ORANGE)
    end
    local color = PowerBarColor[token or "MANA"]
    if not color or (token or "MANA") == "MANA" then
        return unpack(class == "MAGE" and DEEP or MANA)
    end
    return color.r, color.g, color.b
end

-- Players in their class colour, others by how they stand to you: blue friend, yellow for those that leave you alone, red for those that attack or already do.
function ns.unitColor(fill, unit)
    local player = UnitIsPlayer(unit)
    if issecretvalue(player) or player then
        ns.classColor(fill, unit)
        return
    end
    if ns.forever and ns.readable(UnitIsTapDenied(unit)) then -- somebody else gets the loot
        fill:SetStatusBarColor(unpack(ns.COLORS.calm))
        return
    end
    local reaction = ns.readable(UnitReaction(unit, "player")) or 4
    if reaction == 4 and ns.readable(UnitThreatSituation("player", unit)) then
        reaction = 2
    end
    fill:SetStatusBarColor(ns.shade(unpack(ns.COLORS[reaction > 4 and "us" or reaction == 4 and "gold" or "hostile"])))
end

-- Square or round. A mask cuts each layer, so the frame looks the same around a circle.
function ns.rounded(textures, on)
    for _, texture in ipairs(textures) do
        if on and not texture.slideUIMask then
            local mask = texture:GetParent():CreateMaskTexture()
            mask:SetAtlas("CircleMaskScalable")
            mask:SetAllPoints(texture)
            texture.slideUIMask = mask
        end
        if on and not texture.slideUIRound then
            texture:AddMaskTexture(texture.slideUIMask)
        elseif not on and texture.slideUIRound then
            texture:RemoveMaskTexture(texture.slideUIMask)
        end
        texture.slideUIRound = on
    end
end

-- icon.class: always the class, even when the spec is known.
function ns.noSpec(icon)
    if icon.spec then
        icon.spec:SetAlpha(0)
        icon.art:SetAlpha(1)
    end
end

-- The name may be secret.
function ns.nameUnit(text, unit)
    local name, surname = UnitName(unit)
    if ns.forever and (issecretvalue(surname) or surname and surname ~= "") then
        text:SetFormattedText("%s %s", name, surname)
    else
        text:SetText(name)
    end
end

-- For previews: the icon of a spec, in WoW Forever of the class.
function ns.sampleIcon(art, class, spec)
    if ns.forever then
        art:SetAtlas("classicon-" .. class:lower())
    else
        art:SetTexture((select(4, GetSpecializationInfoByID(spec))))
    end
end

-- Spec if known, else class. index: the arena number of an enemy. In arenas both are secret, and so is whether the game knows
-- the spec at all: joining late it doesn't. So the class lies below and the spec on top, as visible as it is known.
function ns.specIcon(icon, unit, index)
    local texture
    if index then
        local info = UnitFrameUtil.GetArenaOpponentSpecDisplayInfo(index)
        if not icon.spec then
            icon.spec = newArt(icon, "OVERLAY")
        end
        icon.spec:SetTexture(info.specIcon)
        -- Only one of them: on a faint frame the lower one would shine through.
        ns.alphaFrom(icon.spec, info.hasSpec, 1, 0)
        ns.alphaFrom(icon.art, info.hasSpec, 0, 1)
    else
        ns.noSpec(icon)
    end
    if icon.class or ns.forever then
        texture = nil
    elseif unit == "player" then
        texture = select(4, C_SpecializationInfo.GetSpecializationInfo(C_SpecializationInfo.GetSpecialization()))
    elseif unit:find("^party") then
        local spec = ns.partySpec and ns.partySpec(unit) or FrameSortApi and FrameSortApi.v3 and FrameSortApi.v3.Inspector:GetUnitSpecId(unit)
        texture = spec and spec > 0 and select(4, GetSpecializationInfoByID(spec))
    end
    if texture then
        icon.art:SetTexture(texture)
        icon.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:Show()
        return
    end
    local class = UnitClassBase(unit)
    local known = type(class) ~= "nil"
    if known then
        icon.art:SetAtlas(("classicon-%s"):format(issecretvalue(class) and class or class:lower()))
    else
        icon.art:SetTexture(nil)
    end
    icon:SetShown(known or index ~= nil and GetNumArenaOpponentSpecs() >= index)
end
