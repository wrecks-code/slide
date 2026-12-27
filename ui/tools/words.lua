-- How wide words really are, how the game breaks and cuts them, and what they run into. sim.lua loads this, so every script has it.
-- The widths of the letters come out of the fonts of the addon; Friz Quadrata of the game is narrower.
local widths = {}
local function lettersOf(name)
    local letters = {}
    local file = assert(io.open(arg[1] .. "/" .. name, "rb"))
    local data = file:read("*a")
    file:close()
    local function u16(at) local a, b = data:byte(at + 1, at + 2) return a * 256 + b end
    local function u32(at) return u16(at) * 65536 + u16(at + 2) end
    local place = {}
    for i = 0, u16(4) - 1 do place[data:sub(13 + i * 16, 16 + i * 16)] = u32(20 + i * 16) end
    local em, count, map = u16(place.head + 18), u16(place.hhea + 34), nil
    for i = 0, u16(place.cmap + 2) - 1 do
        local at = place.cmap + u32(place.cmap + 8 + i * 8)
        if u16(at) == 4 then map = at end
    end
    local n = u16(map + 6) / 2
    for i = 0, n - 1 do
        local last, first, step = u16(map + 14 + i * 2), u16(map + 16 + (n + i) * 2), u16(map + 16 + (2 * n + i) * 2)
        local at = map + 16 + (3 * n + i) * 2
        for code = first, math.min(last, 65534) do
            local glyph = u16(at) == 0 and (code + step) % 65536 or u16(at + u16(at) + (code - first) * 2)
            if u16(at) ~= 0 and glyph ~= 0 then glyph = (glyph + step) % 65536 end
            if glyph ~= 0 then letters[code] = u16(place.hmtx + math.min(glyph, count - 1) * 4) / em end
        end
    end
    return letters
end
local plain, painted = lettersOf("Manrope.ttf"), lettersOf("slide-brush.ttf")
function isPainted(file) return type(file) == "string" and file:find("slide-brush", 1, true) ~= nil end

-- Colours count for nothing, icons inside a text as wide as they are said to be.
function wordWidth(text, size, file)
    text = tostring(text)
    local letters, key = isPainted(file) and painted or plain, (isPainted(file) and "painted " or "") .. text
    local known = widths[key]
    if not known then
        local icons, sum = 0, 0
        local function icon(high, wide) icons = icons + tonumber(wide ~= "" and wide or high) return "" end
        local bare = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T[^|]-:(%d+):?(%d*)[^|]*|t", icon):gsub("|A[^|]-:(%d+):(%d+)[^|]*|a", icon)
        for letter in bare:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            local a, b, c = letter:byte(1, 3)
            local code = a < 128 and a or a < 224 and a % 32 * 64 + b % 64 or a < 240 and a % 16 * 4096 + b % 64 * 64 + c % 64 or 0
            if letters == painted and not letters[code] then error(("the painted letters have no %q for %q"):format(letter, text)) end
            sum = sum + (letters[code] or 0.6)
        end
        known = {sum, icons}
        widths[key] = known
    end
    return known[1] * size + known[2]
end

-- The lines a text has in a field so wide, as the game breaks them, and whether something was cut off.
function wordLines(o, wide)
    local size, rows, cut = o.size or 12, {}, false
    local function wordWidth(words) return _G.wordWidth(words, size, o.fontfile) end
    for part in (tostring(o.text or "") .. "\n"):gmatch("(.-)\n") do
        if not wide or o.wrap == false or wordWidth(part, size) <= wide + 0.5 then
            rows[#rows + 1] = part
        else
            local row = ""
            for word in part:gmatch("%S+") do
                local new = row == "" and word or row .. " " .. word
                if row ~= "" and wordWidth(new, size) > wide + 0.5 then
                    rows[#rows + 1] = row
                    row = word
                else
                    row = new
                end
            end
            rows[#rows + 1] = row
        end
    end
    local most = o.most and o.most > 0 and o.most or nil
    if o.h and o.wrap ~= false and not most then most = math.max(1, math.floor(o.h / size / 1.1)) end
    if most and #rows > most then
        cut = true
        for i = #rows, most + 1, -1 do rows[i] = nil end
        rows[most] = rows[most] .. "..."
    end
    for i, row in ipairs(rows) do
        if wide and wordWidth(row, size) > wide + 0.5 then
            cut = true
            while row ~= "" and wordWidth(row .. "...", size) > wide do row = row:gsub("[%z\1-\127\194-\244][\128-\191]*$", "") end
            rows[i] = row .. "..."
        end
    end
    return rows, cut
end

-- Each line where it stands on the screen: {text, x, y, w, h, size}, y from below. Second: whether something was cut off.
function wordRows(o)
    local s, x, y, w, h = o:Local(), rect(o)
    local field = (o.w or (o.pts.LEFT or o.pts.TOPLEFT or o.pts.BOTTOMLEFT) and (o.pts.RIGHT or o.pts.TOPRIGHT or o.pts.BOTTOMRIGHT)) and w or nil
    local lines, cut = wordLines(o, field and field / s)
    local size = (o.size or 12) * s
    local high, rows = size * 1.2, {}
    local all = #lines * high
    local top = o.h and y + h / 2 + all / 2 or (o.pts.BOTTOM or o.pts.BOTTOMLEFT or o.pts.BOTTOMRIGHT) and y + all or (o.pts.TOP or o.pts.TOPLEFT or o.pts.TOPRIGHT) and y + h or y + h / 2 + all / 2
    for i, line in ipairs(lines) do
        local wide = wordWidth(line, o.size or 12, o.fontfile) * s
        local left = not field and #lines == 1 and x or o.just == "LEFT" and x or o.just == "RIGHT" and x + w - wide or x + (w - wide) / 2
        rows[i] = {text = line, x = left, y = top - i * high, w = wide, h = high, size = size}
    end
    return rows, cut
end

local function under(o, root) while o and o ~= root do o = o.parent end return o == root end
local function seen(o, root) local a = 1 while o and o ~= root do a = a * (o.alpha ~= W.SECRET and o.alpha or 1) if o.ignore then break end o = o.parent end return a end

local function look(root, mayCut, loose, below)
    local found, words, things = {}, {}, {}
    local rx, ry, rw, rh = rect(root)
    local function say(...) found[#found + 1] = string.format(...) end
    for _, o in ipairs(below or allobjs) do
        if below or o ~= root and visible(o) and under(o, root) and seen(o, root) > 0.05 then
            if o.kind == "text" and (o.text or "") ~= "" and not (loose and root.tag == o.parent) then
                local rows, cut = wordRows(o)
                if cut and not (mayCut and mayCut(o.text)) then say("%q is cut off: %q", o.text, rows[#rows].text) end
                for _, row in ipairs(rows) do
                    -- Only the letters, not the air above and below them.
                    words[#words + 1] = {o = o, text = row.text, x = row.x, y = row.y + row.h * 0.2, w = row.w, h = row.h * 0.6, clip = clip(o), real = not loose or row.text:find("%a%a%a") ~= nil}
                end
            elseif o.kind ~= "text" then
                local boxed = o.kind ~= "tex" and rawget(o, "fill") and rawget(o, "edge") and o.parent.handle ~= o -- not the outline of the edit mode
                local icon = o.kind == "tex" and (o.file or o.atlas) and not o.solid and not o.grad and o.parent ~= root
                if boxed or icon then
                    local x, y, w, h = rect(o)
                    if w > 1 and h > 1 and (boxed or w <= 80 and h <= 80) then things[#things + 1] = {o = o, x = x, y = y, w = w, h = h, clip = clip(o), icon = icon} end
                end
            end
        end
    end
    local function part(a) -- what of it is in sight
        if not a.clip then return a end
        local x, y, w, h = rect(a.clip)
        local left, low = math.max(a.x, x), math.max(a.y, y)
        return {x = left, y = low, w = math.min(a.x + a.w, x + w) - left, h = math.min(a.y + a.h, y + h) - low}
    end
    local function meet(a, b)
        if a.clip ~= b.clip then a, b = part(a), part(b) end
        return math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x), math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
    end
    for i, a in ipairs(words) do
        if not loose and (a.x < rx - 1 or a.x + a.w > rx + rw + 1) then say("%q runs out of the window by %d", a.text, math.max(rx - a.x, a.x + a.w - rx - rw)) end
        for j = i + 1, #words do
            local b = words[j]
            local across, up = meet(a, b)
            local twice = a.text == b.text and a.x == b.x and a.y == b.y -- a module started again here leaves its old one behind
            if a.o ~= b.o and not twice and (a.real or b.real) and across > 1 and up > 1 then say("%q lies on %q (%d x %d)", a.text, b.text, across, up) end
        end
        for _, b in ipairs(things) do
            local across, up = meet(a, b)
            local holds = a.x >= b.x - 1 and a.x + a.w <= b.x + b.w + 1
            if a.real and across > 1 and up > 1 and not holds then
                local what = b.icon and "an icon" or b.o.label and b.o.label.text and ("the button %q"):format(b.o.label.text) or "a box"
                say(under(a.o, b.o) and "%q is too long for %s by %d" or "%q runs into %s (%d wide)", a.text, what, under(a.o, b.o) and a.w - b.w or across)
            end
        end
    end
    return found
end

-- Everything in root that runs into something else, as sentences. mayCut(text): names of others may end in three dots (foreign),
-- our own words never. Looks at what is out of sight in a list as well. loose: for what lies on the screen without a window around it,
-- there numbers may lie on icons, and words may stand beside their frame.
function clashes(root, mayCut, loose, below)
    local all, known = rect, {} -- nothing moves meanwhile, so everything is measured once
    rect = function(o, deep)
        local at = known[o]
        if not at then
            at = {all(o, deep)}
            known[o] = at
        end
        return at[1], at[2], at[3], at[4]
    end
    local ok, found = pcall(look, root, mayCut or foreign, loose, below)
    rect = all
    return ok and found or error(found)
end

-- After every picture that is drawn and every few ticks (sim.lua): each window and each element of ours on the screen. With
-- LONG=1 everybody and everything has the longest name there is. Such names may end in three dots, but never run into anything.
local LONG = {unit = "Wommwammwumm", spell = "Invoke Chi-Ji, the Red Crane", item = "Vicious Gladiator's Plate Helmet of the Fireflash", zone = "Temple of the Jade Serpent", addon = "Details! Damage Meter, Vicious Gladiator Edition", queue = "Random Epic Battleground"}
local made = {[LONG.unit] = true} -- also what a secret name is written as
function foreign(text)
    for long in pairs(made) do
        if text:find(long, 1, true) then return true end
    end
    return false
end
-- The first letters stay, so nobody has the name of somebody else.
local stretching = os.getenv("LONG") == "1"
local function long(known, like)
    if not stretching or type(known) ~= "string" or known == "" or #known >= #like then
        if type(known) == "string" and known ~= "" then made[known] = true end
        return known
    end
    local new = known .. (like == LONG.unit and like:sub(#known + 1) or " " .. like)
    made[new:gsub("|c%x+", ""):gsub("|r", "")] = true
    return new
end
local function stretch(home, name, like, field)
    local ask = home[name]
    if not ask then return end
    home[name] = function(...)
        local all = {ask(...)}
        if type(all[1]) == "table" and field then all[1][field] = long(all[1][field], like) else all[1] = long(all[1], like) end
        return unpack(all, 1, 20)
    end
end
function longNames()
    stretch(_G, "UnitName", LONG.unit)
    stretch(_G, "GetRaidRosterInfo", LONG.unit)
    stretch(C_PvP, "GetScoreInfo", LONG.unit, "name")
    stretch(C_Spell, "GetSpellName", LONG.spell)
    stretch(C_Spell, "GetSpellInfo", LONG.spell, "name")
    stretch(C_Item, "GetItemInfo", LONG.item)
    stretch(C_Item, "GetItemNameByID", LONG.item)
    stretch(C_Container, "GetContainerItemInfo", LONG.item, "itemName")
    local meta = C_AddOns.GetAddOnMetadata
    C_AddOns.GetAddOnMetadata = function(addon, field)
        local known = meta(addon, field)
        return field == "Title" and long(known or addon, LONG.addon) or known
    end
    if stretching then
        W.zone = LONG.zone
        for name in pairs(SlideUIProfiles and SlideUIProfiles.list or {}) do made[name] = true end
    end
    made[W.zone] = true
end
local told = {}
local function boxed(o) return o.kind ~= "tex" and o.kind ~= "text" and rawget(o, "fill") and rawget(o, "edge") end
-- On the screen without a window around it: an element of the edit mode or a nameplate.
local function free(o) return rawget(o, "fit") and rawget(o, "nudge") or rawget(o, "bar") and rawget(o, "target") and rawget(o, "focus") end
function checkPicture(name)
    local homes, order, below, glass = {}, {}, {}, {}
    for _, o in ipairs(allobjs) do -- windows with their back in a frame of its own (ns.glassBehind)
        if boxed(o) and o.pts.ALL == nil and o.parent and o.parent ~= UIParent and o.w == nil then
            local _, _, w, h = rect(o)
            local _, _, wide, high = rect(o.parent)
            if w == wide and h == high then glass[o.parent] = true end
        end
    end
    -- The outermost window or element something belongs to, false for what belongs to the game.
    local function home(o)
        if not o then return false end
        local at = homes[o]
        if at == nil then
            at = home(o.parent)
            local window = at == false and (glass[o] or boxed(o) or o.called and o.called:find("^Slide"))
            if window then
                local _, _, w, h = rect(o)
                window = w > 150 and h > 80
            end
            if at == false and (window or free(o)) then
                at = o
                order[#order + 1] = o
                below[o] = {}
            end
            homes[o] = at
        end
        return at
    end
    for _, o in ipairs(allobjs) do
        if (o.kind == "text" or o.kind == "tex" or boxed(o)) and visible(o) then
            local at = home(o)
            if at and at ~= o and seen(o) > 0.05 then table.insert(below[at], o) end
        end
    end
    for _, root in ipairs(order) do
        for _, what in ipairs(clashes(root, foreign, free(root) and true, below[root])) do
            local line = (root.called or type(root.title) == "string" and root.title or "window") .. ": " .. what
            if not told[line] then
                told[line] = true
                print("FAIL overlap " .. name .. ": " .. line)
            end
        end
    end
end
