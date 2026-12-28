-- Opens every card on every page of the settings and every place of the edit mode, and says which words
-- run out of their button or window or into anything else (clashes in words.lua). luajit sim.lua <addon> pages.lua
W.ping = 23
W.names = setmetatable({}, {__index = function(_, unit) return unit end})
if os.getenv("LONG") == "1" then SlideUIProfiles = {list = {Default = {}, ["Wommwammwumm - Archimonde, arena and battlegrounds"] = {}, Healer = {}}, used = {}, ready = true} end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
SlideBuilds = {} -- so its page is there too
local bad, looked = 0, 0
local function inside(o, root) while o and o ~= root do o = o.parent end return o == root end
-- What isn't there in WoW Forever has no word on its pages.
local ABSENT = W.forever and {"Shuffle", "specialization", "Spec and", "spec and", "craft next", "what is missing", "Barbed Shot", "Turtle", "always count", "Slide Replay app", "1 silver"} or {}
local function audit(where, root)
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and (o.text or "") ~= "" and o.alpha > 0 and visible(o) and inside(o, root) then
            looked = looked + 1
            for _, word in ipairs(ABSENT) do
                if o.text:find(word, 1, true) then bad = bad + 1 print(("FAIL %s: %q isn't for WoW Forever"):format(where, o.text)) end
            end
        end
    end
    for _, what in ipairs(clashes(root)) do bad = bad + 1 print("FAIL overlap " .. where .. ": " .. what) end
end
SlashCmdList.SLIDEUI("")
local lines, seen = {}, {}
for _, o in ipairs(allobjs) do
    if o.kind == "text" and o.parent.y and o.parent.label == o and o.parent.scripts.OnClick and inside(o, SlideUIWindow) then lines[#lines + 1] = o end
end
assert(#lines > (W.forever and 22 or 28), "the list of pages")
-- Tiles are the parts of one thing and stand below a heading. What works by itself is a row with a switch, never below tiles.
local function mixed(where)
    local all = {}
    for _, o in ipairs(allobjs) do
        local word = o.label and o.label ~= o and o.label.text
        if inside(o, SlideUIWindow) and visible(o) then
            local kind = o.kind == "text" and o.size == 20 and "heading" or word and o.h == 78 and "tile" or (word == "ON" or word == "OFF") and o.w == 42 and "switch"
            if kind then all[#all + 1] = {kind, select(2, rect(o)), o.text or word} end
        end
    end
    table.sort(all, function(a, b) return a[2] > b[2] end)
    local above, tiled = nil, false
    for _, one in ipairs(all) do
        if one[1] == "heading" then above, tiled = one[3], false
        elseif one[1] == "tile" then
            if not above then bad = bad + 1 print(("FAIL %s: the tile %q has no heading"):format(where, one[3])) end
            tiled = true
        elseif tiled then bad = bad + 1 print(("FAIL %s: a switch below the tiles of %q"):format(where, tostring(above))) end
    end
end
for _, line in ipairs(lines) do
    line.parent.scripts.OnClick(line.parent)
    audit(line.text, SlideUIWindow)
    mixed(line.text)
    for _, tab in ipairs({"Target", "Focus", "Friendly players"}) do
        for _, o in ipairs(allobjs) do
            if o.label and o.label ~= o and o.label.text == tab and o.scripts.OnClick and visible(o) and inside(o, SlideUIWindow) then
                o.scripts.OnClick(o, "LeftButton")
                audit(line.text .. ", " .. tab, SlideUIWindow)
                mixed(line.text .. ", " .. tab)
                break
            end
        end
    end
end
for _, name in ipairs({"size", "queue"}) do
    local box for _, o in ipairs(allobjs) do if o.hint and o.hint.text == "Search" then box = o end end
    box:SetText(name) box.scripts.OnTextChanged(box)
    audit("search " .. name, SlideUIWindow)
    box:SetText("") box.scripts.OnTextChanged(box)
end
ns.setUnlocked(true)
for _, place in ipairs({"world", "arena", "pvp"}) do
    ns.setEditPlace(place)
    local keys = {} for key in pairs(ns.elements()) do keys[#keys + 1] = key end table.sort(keys)
    for _, key in ipairs(keys) do ns.select(key) audit("Panel of " .. key, SlideUIEditOne) end
    ns.select(nil)
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and o.text == "Edit mode" and visible(o) and not inside(o, SlideUIWindow) then audit("Edit mode " .. place, o.parent) end
    end
end
print((bad > 0 and "FAIL " or "ok ") .. looked .. " words on the pages looked at, " .. bad .. " bad")
