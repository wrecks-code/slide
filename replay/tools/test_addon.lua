-- Runs the addon outside WoW: luajit tools/test_addon.lua from the repository's folder.
local failed = false
local function is(name, a, b)
    failed = failed or a ~= b
    print(a == b and "ok" or "FAIL", name, a == b and "" or tostring(a) .. " ~= " .. tostring(b))
end
local frames, W = {}, {cvars = {}}
local M = {}
M.__index = function(_, key) return M[key] end
local function new(kind, parent)
    local o = setmetatable({kind = kind, parent = parent, shown = true, scripts = {}, events = {}}, M)
    frames[#frames + 1] = o
    return o
end
for _, name in ipairs({"SetSize", "SetPoint", "SetTexture", "SetFrameStrata", "SetFrameLevel", "SetScale", "SetBackdrop", "SetBackdropColor",
        "SetBackdropBorderColor", "EnableMouse", "SetMovable", "SetClampedToScreen", "RegisterForDrag", "StartMoving", "StopMovingOrSizing"}) do
    M[name] = function() end
end
function M:SetScript(name, f) self.scripts[name] = f end
function M:RegisterEvent(event) self.events[event] = true end
function M:Show()
    if not self.shown then
        self.shown = true
        for _, o in ipairs(frames) do
            if (o == self or o.parent == self) and o.scripts.OnShow then o.scripts.OnShow(o) end
        end
    end
end
function M:Hide() self.shown = false end
function M:SetShown(on) if on then self:Show() else self:Hide() end end
function M:IsShown() return self.shown end
function M:SetText(text) self.text = text end
function M:CreateTexture() return new("texture", self) end
function M:CreateFontString() return new("text", self) end
function M:SetColorTexture(r, _, _, a) self.color = a > 0 and r or nil end
CreateFrame = function(kind, name, parent)
    local o = new(kind, parent)
    if name then _G[name] = o end
    return o
end
UIParent, Minimap, UISpecialFrames, SlashCmdList = new("Frame"), new("Frame"), {}, {}
GetInstanceInfo = function() return "", W.inst end
C_Timer = {After = function(wait, f) if wait == 2 then W.later = f end end}
UnitGUID = function() return "Player-1-02" end
C_CVar = {GetCVar = function(n) return W.cvars[n] end, SetCVar = function(n, v) W.cvars[n] = v end}
InCombatLockdown = function() return false end
LoggingCombat = function(on)
    if W.stuck then return false end
    if on ~= nil then W.log = on end
    return W.log == true
end
issecretvalue = function() return false end
time = os.time
Enum = {PvPMatchState = {Engaged = 3}}
C_PvP = {GetActiveMatchState = function() return W.state end, IsRatedArena = function() return true end, IsRatedSoloShuffle = function() return false end,
    GetScoreInfo = function(i) return {guid = "Player-1-0" .. i, rating = 2000 + i, ratingChange = -i, prematchMMR = 1900} end}
GetNumBattlefieldScores = function() return 2 end
RequestBattlefieldScoreData = function() end
GetMaxBattlefieldID = function() return 1 end
GetBattlefieldStatus = function() return W.queue and "confirm" or "none", nil, nil, nil, nil, W.queue end
GetBattlefieldPortExpiration = function() return 38 end
GetPhysicalScreenSize = function() return 2560, 1440 end
Screenshot = function() end

SlideReplayDB = {"1700000000|Player-1-0A:1:2:3"}
SlideReplayOptions = {phone = false, recording = true}
for file in io.lines("addon/SlideReplay/SlideReplay.toc") do
    if file:find("%.lua") then
        assert(loadfile("addon/SlideReplay/" .. file))("SlideReplay", {})
    end
end
local function fire(event, ...)
    for _, o in ipairs(frames) do
        if o.events[event] then o.scripts.OnEvent(o, event, ...) end
    end
end
local on, sign = SlideReplay, SlideReplay.sign
fire("ADDON_LOADED", "Other") 
fire("ADDON_LOADED", "SlideReplay") fire("PLAYER_LOGIN")
is("phone stays off as it was", on.IsOn("phone"), false)
is("recording stays on", on.IsOn("recording"), true)
on.SetOn("phone", true) fire("ADDON_LOADED", "SlideReplay") is("switches stay", on.IsOn("phone"), true)
W.inst = "arena" fire("PLAYER_ENTERING_WORLD")
is("combat log on in arenas", W.log, true) is("with details", W.cvars.advancedCombatLogging, "1") is("no sign while it writes", sign.shown, false)
W.stuck = true fire("PLAYER_ENTERING_WORLD") fire("PLAYER_ENTERING_WORLD") is("sign warns", sign.shown, true)
W.state = 3 fire("PLAYER_ENTERING_WORLD") is("not during a match", sign.shown, false)
W.state, W.stuck, W.log = nil, nil, nil
on.SetOn("recording", false) fire("PLAYER_ENTERING_WORLD") is("off writes no log", W.log, nil)
fire("PVP_MATCH_COMPLETE") fire("UPDATE_BATTLEFIELD_SCORE") is("off writes no ratings", #SlideReplayDB, 1)
on.SetOn("recording", true) fire("UPDATE_BATTLEFIELD_SCORE") fire("UPDATE_BATTLEFIELD_SCORE")
is("one line per match", #SlideReplayDB, 2)
is("the format the app reads", SlideReplayDB[2]:match("^%d%d%d%d%d%d%d%d%d+|(.*)$"), "Player-1-01:2001:-1:1900,Player-1-02:2002:-2:1900")
local function bits()
    local s = ""
    for _, o in ipairs(frames) do s = s .. (o.color or "") end
    return s
end
W.later() is("rating change, -2", bits(), "110100" .. "1000000000010" .. "0111111111101")
W.later = nil fire("UPDATE_BATTLEFIELD_SCORE") is("told once", W.later, nil)
W.queue = "RATEDSHUFFLE" fire("UPDATE_BATTLEFIELD_STATUS") is("queue pop, Solo Shuffle, 38 seconds", bits(), "100110" .. "010100110" .. "101011001")
W.queue = nil fire("UPDATE_BATTLEFIELD_STATUS")
on.SetOn("phone", false) W.queue = "ARENA" fire("UPDATE_BATTLEFIELD_STATUS") is("no alert, still a marker", bits(), "100110" .. "000100110" .. "111011001")
is("short command", SLASH_SLIDEREPLAY1, "/slidereplay") SlashCmdList.SLIDEREPLAY("") is("own window", SlideReplayWindow.shown, true)
local switch
for _, o in ipairs(frames) do if o.label and o.label.text == "OFF" then switch = o end end
switch.scripts.OnClick() is("switch", on.IsOn("phone") and switch.label.text, "ON")
-- The same file inside Slide UI: quiet until switched on, idle beside the small addon.
assert(loadfile("addon/SlideReplay/Replay.lua"))("SlideUI", {}) is("idle beside the small addon", SlideReplay, on)
SlideReplay, frames = nil, {}
assert(loadfile("addon/SlideReplay/Replay.lua"))("SlideUI", {}) on = SlideReplay
fire("ADDON_LOADED", "SlideUI") fire("PLAYER_LOGIN")
W.queue = nil fire("UPDATE_BATTLEFIELD_STATUS") W.queue = "ARENA" fire("UPDATE_BATTLEFIELD_STATUS")
is("without the app: no picture", bits(), "") is("and no recording", on.IsOn("recording"), false)
on.SetOn("phone", true) W.queue = nil fire("UPDATE_BATTLEFIELD_STATUS") W.queue = "ARENA" fire("UPDATE_BATTLEFIELD_STATUS")
is("switched on: marker", bits(), "100110" .. "100100110" .. "011011001")
on.SetOn("recording", true) fire("PVP_MATCH_COMPLETE") fire("UPDATE_BATTLEFIELD_SCORE")
is("ratings in its own file", #SlideUIDB == 1 and #SlideReplayDB, 2)
-- Slide UI brings the same file along. It lies beside this folder in the shared repository.
local function read(path) local file = io.open(path) return file and file:read("*a") end
local theirs = read("../ui/SlideUI/Replay.lua")
if theirs then is("Slide UI has the same file", theirs == read("addon/SlideReplay/Replay.lua"), true) end
os.exit(failed and 1 or 0)
