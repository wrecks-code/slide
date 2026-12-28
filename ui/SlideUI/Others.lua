-- Addons this one doesn't replace, put where they leave everything else free: Zygor's guide and arrow, BigWigs' bars and
-- messages. All of it goes into a profile of its own in either of them, once for each character and again with "Set up and
-- play". Your own profiles stay as they are. BigWigs only in WoW Forever: Retail is made for arenas.
local _, ns = ...
local FONT, BAR, PROFILE = "Slide UI", "Slide UI flat", "Slide UI"

-- Measured from where the party frames and the middle of the screen leave room.
local ZYGOR = {
    frame_anchor = {"RIGHT", nil, "RIGHT", -315, 170}, anchor_arrow = {"TOP", nil, "TOP", -1, -59},
    arrowskin = "Starlight", arrowoutline = true, arrowunit = 2, skin = "default", skinstyle = "stealth", opacitytoggle = true,
    showmapbutton = false, showgreysellbutton = false, gold_tooltips_show = false, spam_levelup = false,
    autoselectitem = true, skipauxsteps = true, poienabled = true, poialphatoggle = true, poialpha = 0.68,
    usernamed = true, autosell = false, autorepair = 1, -- junk and repairs: Everyday.lua
}
local LETTERS = {fontName = FONT, outline = "OUTLINE"}
local BIGWIGS = {
    Bars = {
        fontName = FONT, outline = "OUTLINE", texture = BAR, growup = true, emphasizeGrowup = true, spacing = 3,
        normalWidth = 200, normalHeight = 20, expWidth = 220, expHeight = 24,
        normalPosition = {"CENTER", "CENTER", -460, 205, "UIParent"}, -- above the party
        expPosition = {"CENTER", "CENTER", 300, -30, "UIParent"}, -- above the target
    },
    Messages = {
        fontName = FONT, outline = "OUTLINE", emphFontName = FONT, emphOutline = "OUTLINE", fontSize = 20, emphFontSize = 34,
        normalPosition = {"BOTTOM", "TOP", 0, -145}, emphPosition = {"CENTER", "CENTER", 0, 262},
    },
    Countdown = LETTERS, AltPower = LETTERS, InfoBox = {fontName = FONT, fontOutline = "OUTLINE"},
    BattleRes = {fontName = FONT}, Proximity = {fontName = FONT},
}

local function write(into, values, keep)
    for key, value in pairs(values) do
        if not (keep and type(value) == "table" and into[key]) then -- a place you chose yourself
            into[key] = type(value) == "table" and CopyTable(value) or value
        end
    end
end

-- [addon][character] = the profile it had before.
local function notesOf(addon)
    SlideUIProfiles.placed = SlideUIProfiles.placed or {}
    SlideUIProfiles.placed[addon] = SlideUIProfiles.placed[addon] or {}
    return SlideUIProfiles.placed[addon], UnitGUID("player")
end

local function zygor()
    local it = ZGV
    if it and it.db and it.Frame and it.Pointer and it.Pointer.ArrowFrameCtrl and not it.loading and it.db.profile.usernamed then
        return it
    end
end

-- Zygor gives its menu button and its lower bar the layer 5, which only fits as long as its window lies at the very bottom. Once
-- it was raised and got its look again, the title lies over them and takes their clicks.
local function liftZygor(it)
    local border = it.Frame.Border
    local title = border and border.TitleBar
    for _, part in pairs(title and {border.MenuSettingsButton or false, border.Toolbar or false} or {}) do
        if part and part:GetFrameLevel() <= title:GetFrameLevel() then
            part:SetFrameLevel(title:GetFrameLevel() + 1)
        end
    end
end

-- Under the minimap with the same distance to the edge, its bar of buttons between them. Zygor counts from a small frame that
-- has nothing to do with the size of its window, so this is measured. Only while the guide is where we have put it: aligned = where
-- that was the last time, so it follows a minimap or a screen of another size.
local BAR_ROOM, EDGE = 20 + 39 + 5, 2
local function alignZygor()
    local it = zygor()
    if not it or InCombatLockdown() then
        return
    end
    liftZygor(it)
    local at, last = it.db:GetCurrentProfile() == PROFILE and it.db.profile.frame_anchor, SlideUIProfiles.aligned or {}
    local function isAt(x, y) -- read back from the frame it is no longer exactly the same number
        return x and math.abs(at[4] - x) < 0.5 and math.abs(at[5] - y) < 0.5
    end
    if not at or at[1] ~= "RIGHT" or not isAt(ZYGOR.frame_anchor[4], ZYGOR.frame_anchor[5]) and not isAt(last[1], last[2])
            or not Minimap:IsVisible() or not it.Frame:IsVisible() or IsMouseButtonDown() then
        return
    end
    local mapLeft, mapLow, mapWide = ns.rectOf(Minimap)
    local left, low, wide, high = ns.rectOf(it.Frame)
    if not mapLeft or not left or mapLeft < UIParent:GetWidth() * 0.75 or mapLow < UIParent:GetHeight() / 2 then
        return -- your map is somewhere else
    end
    local master = it.Frame:GetParent()
    local right = math.min(mapLeft + mapWide + EDGE, UIParent:GetWidth() - ns.edgeFree()) -- beside the bars at the edge, if they are there
    local x = at[4] + (right - left - wide) / master:GetScale()
    local top = math.min(mapLow - BAR_ROOM, UIParent:GetHeight() - (ns.edgeTop() or 0)) -- and as high as they are
    local y = at[5] + (top - low - high) / master:GetScale()
    if math.abs(x - at[4]) < 1 and math.abs(y - at[5]) < 1 then
        SlideUIProfiles.aligned = {at[4], at[5]}
        return
    end
    SlideUIProfiles.aligned = {x, y}
    it.db.profile.frame_anchor = {"RIGHT", nil, "RIGHT", x, y}
    master:ClearAllPoints()
    master:SetPoint("RIGHT", UIParent, "RIGHT", x, y)
    local buttons = it.ActionBar
    if buttons and buttons.Frame and buttons.Frame.snapped then
        buttons:SavePosition()
    end
end

-- Up to 0.7.1 ours took every flight Zygor suggests by itself. Off once, then it is your choice.
local function noFlights(profile)
    if profile.usernamed and not SlideUIProfiles.flights then
        profile.autotaxi = false
    end
    SlideUIProfiles.flights = true
end

local function fitZygor(again)
    local it, notes, me = zygor(), notesOf("Zygor")
    if it and not InCombatLockdown() and it.db:GetCurrentProfile() == ns.FORMER.name then
        it.db:SetProfile(PROFILE)
        if not it.db.profile.usernamed then
            it.db:CopyProfile(ns.FORMER.name, true)
            it.db.profile.is_default = nil
        end
        it:SetSkin(it.db.profile.skin, it.db.profile.skinstyle)
        it:ProfileSwitch()
    end
    if it and it.db:GetCurrentProfile() == PROFILE then
        noFlights(it.db.profile)
    end
    if not it or InCombatLockdown() or not again and (notes[me] or not ns.hasLook()) then
        return
    end
    local db = it.db
    local before, keep = db:GetCurrentProfile(), not again
    if before ~= PROFILE then
        db:SetProfile(PROFILE)
        noFlights(db.profile)
        if not db.profile.usernamed then
            db:CopyProfile(before, true) -- what else you chose there
            db.profile.is_default = nil -- there is only one for new characters
            keep = false
        end
        notes[me] = before
    end
    notes[me] = notes[me] or PROFILE
    write(db.profile, ZYGOR, keep)
    it:SetSkin(db.profile.skin, db.profile.skinstyle) -- see-through is a skin of its own there, a new profile alone doesn't load it
    it:ProfileSwitch() -- its own way to draw a profile
    return true
end

local function plugin(name)
    local spaces = BigWigs3DB.namespaces or {}
    BigWigs3DB.namespaces = spaces
    name = "BigWigs_Plugins_" .. name
    spaces[name] = spaces[name] or {}
    spaces[name].profiles = spaces[name].profiles or {}
    spaces[name].profiles[PROFILE] = spaces[name].profiles[PROFILE] or {}
    return spaces[name].profiles[PROFILE]
end

-- Everything it kept under the former name of our profile, with the new names of font and bar in it.
local function renamed(value)
    if type(value) == "table" then
        local out = {}
        for key, one in pairs(value) do
            out[key] = renamed(one)
        end
        return out
    end
    return value == ns.FORMER.font and FONT or value == ns.FORMER.bar and BAR or value
end

local function fitBigWigs(again)
    local db, notes, me = BigWigsLoader and BigWigsLoader.db, notesOf("BigWigs")
    if db and type(BigWigs3DB) == "table" and not InCombatLockdown() and db:GetCurrentProfile() == ns.FORMER.name then
        local parts = {BigWigs3DB}
        for _, part in pairs(BigWigs3DB.namespaces or {}) do
            parts[#parts + 1] = part
        end
        for _, part in ipairs(parts) do
            local profiles = part.profiles or {}
            profiles[PROFILE] = profiles[PROFILE] or profiles[ns.FORMER.name] and renamed(profiles[ns.FORMER.name])
        end
        db:SetProfile(PROFILE)
    end
    if not db or type(BigWigs3DB) ~= "table" or InCombatLockdown() or not again and (notes[me] or not ns.hasLook()) then
        return
    end
    for name, values in pairs(BIGWIGS) do
        write(plugin(name), values, not again)
    end
    notes[me] = notes[me] or db:GetCurrentProfile()
    if db:GetCurrentProfile() ~= PROFILE then
        db:SetProfile(PROFILE)
    end
    return true
end

-- Setup may have switched one on just now, so it only runs after the reload: refit remembers that it is still to be done.
function ns.fitOthers(again)
    if not ns.isOn("others") then
        return
    end
    local me = UnitGUID("player")
    SlideUIProfiles.refit = SlideUIProfiles.refit or {}
    for addon, fit in pairs({Zygor = fitZygor, BigWigs = ns.forever and fitBigWigs or nil}) do
        local key = addon .. me
        SlideUIProfiles.refit[key] = again or SlideUIProfiles.refit[key]
        local _, done = xpcall(fit, geterrorhandler(), SlideUIProfiles.refit[key])
        if done then
            SlideUIProfiles.refit[key] = nil
        end
    end
end

function ns.freeOthers()
    for addon, it in pairs({Zygor = zygor() or false, BigWigs = BigWigsLoader or false}) do
        local notes, me = notesOf(addon)
        if it and notes[me] and notes[me] ~= PROFILE and it.db:GetCurrentProfile() == PROFILE then
            it.db:SetProfile(notes[me])
        end
        notes[me] = not it and notes[me] or nil
    end
    SlideUIProfiles.refit = nil
end

-- Bars and a message as in a boss fight.
local function testBigWigs()
    if not BigWigsAPI then
        ns.tell("BigWigs is not running")
        return
    end
    for _, bar in ipairs({{"Big hit", 132154, 8}, {"Adds", 136116, 15}, {"Move out", 135826, 24}}) do
        BigWigsAPI.CreateBarFromAddon("Slide UI", bar[1], bar[2], bar[3])
    end
    C_Timer.After(1, function()
        BigWigsLoader:SendMessage("BigWigs_Message", nil, nil, "A message", "yellow", 135826, false)
        BigWigsLoader:SendMessage("BigWigs_Message", nil, nil, "A big one", "red", 135826, true)
    end)
end

-- In battlegrounds and arenas the score, the flags and the enemies are where Zygor stands, and there is nothing to guide.
-- In dungeons and raids it is your choice, as Zygor has guides for them. Its own option would tell you about it every time.
local away = false
-- Its bar of buttons doesn't belong to the window and is shown again by Zygor at any time, so it moves into a frame of ours.
local shelf
local function shelve(bar, gone)
    if not shelf then
        shelf = CreateFrame("Frame", nil, UIParent)
        shelf:SetAllPoints()
    end
    if bar:GetParent() ~= shelf then
        local strata, level = bar:GetFrameStrata(), bar:GetFrameLevel()
        bar:SetParent(shelf)
        bar:SetFrameStrata(strata)
        bar:SetFrameLevel(level)
    end
    shelf:SetShown(not gone)
end

local function clearZygor()
    local it = zygor()
    if not it or InCombatLockdown() then
        return
    end
    local group = ns.db.othersDungeons
    local gone = ({pvp = true, arena = true, party = group, raid = group})[select(2, IsInInstance())] == true
    if gone ~= away then
        away = gone
        it.Frame:GetParent():SetShown(not gone)
        it.Pointer.ArrowFrameCtrl:SetAlpha(gone and 0 or 1)
        if it.ActionBar and it.ActionBar.Frame then
            shelve(it.ActionBar.Frame, gone)
        end
    end
end

-- Zygor lists the quests itself.
local function clearQuests()
    local it = zygor()
    local editing = EditModeManagerFrame and EditModeManagerFrame:IsShown()
    ns.hideQuests("zygor", ns.db.othersQuests and it ~= nil and it.Frame:IsVisible() and not editing)
end

local function start()
    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    if media then
        media:Register("font", FONT, ns.FONT)
        media:Register("statusbar", BAR, "Interface\\AddOns\\SlideUI\\flat")
    end
    SlideUIProfiles.fitted, SlideUIProfiles.othersKnown = nil, nil -- from the first day of this
    ns.every(0.5, function()
        clearZygor()
        clearQuests()
    end)
    ns.every(5, function()
        ns.fitOthers()
        alignZygor()
    end)
end

ns.module({key = "others", name = ns.forever and "Zygor and BigWigs" or "Zygor", text = ns.forever and "Places Zygor and BigWigs so they don't cover anything." or "Places Zygor so it doesn't cover anything.", start = start,
    wanted = function() return ZGV ~= nil or ns.forever and BigWigsLoader ~= nil end, page = function(on)
    ns.kit.toggle(on, "othersQuests", "Only Zygor's quest list", "Hides the game's quest list while a guide is open.")
    ns.kit.toggle(on, "othersDungeons", "Hide Zygor in dungeons", "Also in raids. It comes back when you leave.")
    local row = ns.kit.row(on, "Places and look", ns.forever and "Puts both back as after the first setup." or "Puts Zygor back as after the first setup.")
    ns.kit.button(row, "Reset", 68, 26, function(button)
        ns.fitOthers(true)
        ns.finish(button)
    end):SetPoint("RIGHT", 0, 0)
    if ns.forever then
        row = ns.kit.row(on, "Try BigWigs", "Shows sample bars and messages.")
        ns.kit.button(row, "Test", 68, 26, testBigWigs):SetPoint("RIGHT", 0, 0)
    end
end})
