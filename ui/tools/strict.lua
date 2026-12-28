-- What the real game refuses: in a fight, addon code may not touch a protected frame. Protected are secure frames, whatever
-- holds one, and whatever one is hung on. The real game does nothing then and reports a blocked action; here it is a FAIL.
local DIR = arg[1]
local secure, dirty, guarded = {}, true, {}
local blocked = {}

function STRICT_secure(frame)
    secure[frame], dirty = true, true
end

-- The game's own frames that can't be touched in fights, by name.
local OWN = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6",
    "MultiBar7", "StanceBar", "PetActionBar", "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "CompactPartyFrame",
    "CompactArenaFrame", "MainMenuBarVehicleLeaveButton", "ExtraAbilityContainer"}
local known = {}

local function isGuarded(frame)
    for _, name in ipairs(OWN) do
        if known[name] ~= _G[name] then
            if known[name] then
                secure[known[name]] = nil
            end
            known[name] = _G[name]
            if known[name] then
                secure[known[name]] = true
            end
            dirty = true
        end
    end
    if dirty then
        dirty, guarded = false, {}
        local function mark(one)
            while type(one) == "table" and one ~= UIParent and not guarded[one] do
                guarded[one] = true
                for _, point in pairs(one.pts or {}) do
                    mark(point[1])
                end
                one = one.parent
            end
        end
        for frame in pairs(secure) do
            mark(frame)
        end
    end
    return guarded[frame] == true
end
STRICT_isGuarded = isGuarded

-- Only what the addon itself calls counts, not the game or a test.
local function caller()
    local info = debug.getinfo(3, "Sl")
    if info and info.source:find("strict.lua", 1, true) then
        info = debug.getinfo(4, "Sl")
    end
    local file = info and info.source:match("([^/]+%.lua)$")
    return info and info.source:find(DIR, 1, true) and file and file .. ":" .. info.currentline or nil
end
local function refuse(where, what)
    local text = where .. " " .. what
    if not blocked[text] then
        blocked[text] = true
        print("FAIL blocked in a fight: " .. text .. (os.getenv("TRACE") and debug.traceback() or ""))
    end
end

for _, name in ipairs({"Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight",
        "SetScale", "SetParent", "SetAttribute", "EnableMouse", "EnableMouseWheel", "SetFrameStrata", "SetFrameLevel",
        "RegisterForClicks", "SetHitRectInsets", "SetPointBase", "ClearAllPointsBase"}) do
    local real = M[name] or function() end
    M[name] = function(self, ...)
        local where = W.combat and not STRICT_off and caller()
        if where and isGuarded(self) then
            return refuse(where, name)
        end
        if name:find("Point") or name == "SetParent" then
            dirty = dirty or guarded[self] or secure[self]
        end
        return real(self, ...)
    end
end
function M:IsProtected()
    return W.prot or isGuarded(self)
end

local create = CreateFrame
function CreateFrame(kind, name, parent, template, ...)
    local frame = create(kind, name, parent, template, ...)
    if parent and guarded[parent] then
        dirty = true
    end
    if template and template:find("Secure") then
        if W.combat and not STRICT_off and caller() then
            refuse(caller(), "CreateFrame " .. template)
        end
        STRICT_secure(frame)
    end
    return frame
end

for _, name in ipairs({"HideUIPanel", "ShowUIPanel", "RegisterUnitWatch", "UnregisterUnitWatch", "ReloadUI", "SetBinding",
        "SetBindingClick", "SetOverrideBindingClick", "ClearOverrideBindings"}) do
    local real = _G[name]
    if real then
        _G[name] = function(...)
            if W.combat and not STRICT_off and caller() then
                return refuse(caller(), name)
            end
            return real(...)
        end
    end
end

-- Hung on nothing means hung on the whole screen.
for _, name in ipairs({"SetPoint", "SetAllPoints"}) do
    local real = M[name]
    M[name] = function(self, ...)
        local at = name == "SetPoint" and 2 or 1
        if select("#", ...) >= at and select(at, ...) == nil and self.kind ~= "mask" then
            local info = debug.getinfo(2, "Sl")
            if info.source:find(DIR, 1, true) then
                print("FAIL fills the screen: " .. info.source:match("[^/]+$") .. ":" .. info.currentline .. " " .. name)
            end
        end
        local result = real(self, ...)
        return result
    end
end

-- Who listens to what, for fight.lua.
local listen = M.RegisterEvent
function M:RegisterEvent(event, ...)
    self.heard = self.heard or {}
    self.heard[event] = true
    return listen and listen(self, event, ...)
end

-- A secret value can be passed on, nothing else.
local function no()
    error("a secret value was used", 2)
end
setmetatable(W.SECRET, {__add = no, __sub = no, __mul = no, __div = no, __mod = no, __unm = no, __concat = no, __lt = no, __le = no,
    __index = no, __newindex = no, __call = no})

-- What ns.come lets come and go belongs to it alone: another alpha would be gone with the next picture (and a secret one lost), and
-- whoever hides or shows it by hand gets a frame that never comes again.
for _, name in ipairs({"SetAlpha", "SetAlphaFromBoolean", "Show", "Hide"}) do
    local real = M[name]
    M[name] = function(self, ...)
        if self.there ~= nil then
            local from = debug.getinfo(2, "Sl")
            if from.source:find("sim.lua") then -- through SetShown
                from = debug.getinfo(3, "Sl")
            end
            if from and from.source:find("SlideUI/") and not from.source:find("Theme.lua") then
                print(("FAIL\t%s by hand on what ns.come moves: %s:%d"):format(name, from.source:match("[^/]+$"), from.currentline))
            end
        end
        return real(self, ...)
    end
end
