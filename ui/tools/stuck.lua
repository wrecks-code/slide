-- Whatever only shows something to look at leaves nothing behind: all that is on the screen before and after, compared.
local FOREVER = os.getenv("FOREVER") == "1"
geterrorhandler = function() return function(text) print("FAIL stuck " .. tostring(text)) end end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
MultiBarLeft = MultiBarLeft or CreateFrame("Frame", nil, UIParent)
BARPARTS()
GAMEWINDOW()
SlideUISettings = {welcomed = true, modules = {}, places = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key ~= "map" and module.key ~= "meter" end
W.names = {player = "Tessa", target = "Boar", pet = "Stinker"}
W.inst, W.state = nil, 0
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true)
for _, o in ipairs(allobjs) do if o.parent == UIParent and o.strata == "DIALOG" then o.shown = false end end

local function settle()
    for _ = 1, 4 do
        tick(0.5)
        for _, o in ipairs(allobjs) do
            if o.shown and o.scripts and o.scripts.OnUpdate and visible(o) then
                for _ = 1, 25 do if o.shown and o.scripts.OnUpdate then o.scripts.OnUpdate(o, 0.05) end end
            end
        end
    end
end
local function seen()
    local list = {}
    for _, o in ipairs(allobjs) do
        if (o.kind == "text" and (o.text or "") ~= "" or o.kind == "tex" and (o.file or o.atlas or o.c)) and visible(o) then
            local alpha, up, key = 1, o, "?"
            while up do
                alpha, key, up = alpha * (tonumber(up.alpha) or 1), up.title and up.key or key, up.parent
            end
            if alpha > 0.02 then list[o] = tostring(o.kind == "text" and o.text or o.file or o.atlas or "colour") .. " of " .. key end
        end
    end
    return list
end
local before
local function check(what)
    settle()
    local now, other = seen(), {}
    for o, name in pairs(now) do if not before[o] then other[#other + 1] = "still there: " .. name end end
    for o, name in pairs(before) do if not now[o] then other[#other + 1] = "gone: " .. name end end
    table.sort(other)
    print((#other == 0 and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "stuck after " .. what .. (#other == 0 and "" or ": " .. #other .. ", " .. table.concat(other, "; ", 1, math.min(#other, 6))))
end
local function preview()
    ns.showPreview()
    for _, place in ipairs(ns.PLACES) do
        click(place[2])
        settle()
        for _, many in ipairs((place[1] == "raid" or place[1] == "pvp") and ns.RAID_SIZES or {}) do
            click(tostring(many))
            settle()
        end
    end
end
ns.apply()
settle()
before = seen()
check("nothing at all")
preview() click("Done") check("the preview")
for _, place in ipairs(ns.PLACES) do
    ns.showPreview() click(place[2]) settle() SlideUIStrip:Hide()
    check("Esc in " .. place[2])
end
ns.showPreview() click("Raid") settle() SlideUIStrip.scripts.OnEvent(SlideUIStrip, "PLAYER_REGEN_DISABLED")
check("a fight that ended it")
for _, module in ipairs(ns.modules()) do
    if module.page and not ns.hostOf[module.key] then ns.openPage(module.key) end
    settle()
    if SlideUIWindow then SlideUIWindow:Hide() end
end
check("every page")
for _, place in ipairs(ns.PLACES) do
    ns.setUnlocked(true) ns.setEditPlace(place[1]) settle()
end
ns.setUnlocked(false)
if SlideUIWindow then SlideUIWindow:Hide() end
check("edit mode")
-- A real raid that is over.
local raid, info = IsInRaid, GetRaidRosterInfo
function IsInRaid() return true end
function GetRaidRosterInfo(i) if i <= 12 then return "Tessa" .. i, 0, math.ceil(i / 5) end end
ns.db.raidOutside = true
ns.frameGroups.raid.update()
settle()
if ns.frameGroups.raid.margin then local x, y, w, h = rect(ns.frameGroups.raid.margin) W.mouse = {x + w / 2, y + h / 2} settle() end
local numbers = 0
for o in pairs(seen()) do numbers = numbers + (o.kind == "text" and not before[o] and tostring(o.text):find("^[123]$") and 1 or 0) end
print((numbers >= 3 and "ok\t" or "FAIL\t") .. "stuck a raid has its numbers")
IsInRaid, GetRaidRosterInfo, W.mouse = raid, info, nil
ns.frameGroups.raid.update()
check("a raid")
print("stuck done")
