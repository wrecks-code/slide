-- The mouse over everything and off again, on every page and in every window: what only runs under the mouse breaks here, not with a player.
-- luajit sim.lua <addon> touch.lua
local FOREVER = os.getenv("FOREVER") == "1"
local bad, touched, wrong = 0, 0, {}
local function off(where, o, script, ...)
    local run = o.scripts[script]
    if type(run) ~= "function" then return end
    local from = debug.getinfo(run, "S").source:match("SlideUI/([%w]+%.lua)$")
    touched = touched + 1
    local fine, text = xpcall(run, function(text) return tostring(text) .. "  <  " .. debug.traceback("", 2):match("SlideUI/[%w]+%.lua:%d+[^\n]*") end, o, ...)
    if not fine and not wrong[text] then
        wrong[text] = true
        bad = bad + 1
        print(("FAIL %stouch %s, %s of %s: %s"):format(FOREVER and "Forever " or "", where, script, from or "?", text))
    end
end
BARPARTS() GAMEWINDOW()
W.names = setmetatable({}, {__index = function(_, unit) return unit end})
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
SlideBuilds = {}
local function all(where)
    for i = 1, #allobjs do
        local o = allobjs[i]
        if visible(o) and o.scripts then
            off(where, o, "OnEnter")
            off(where, o, "OnLeave")
            off(where, o, "OnEscapePressed")
        end
    end
end
all("the screen")
SlashCmdList.SLIDEUI("")
local lines = {}
for _, o in ipairs(allobjs) do
    if o.kind == "text" and o.parent.y and o.parent.label == o and o.parent.scripts.OnClick then lines[#lines + 1] = o end
end
for _, line in ipairs(lines) do
    line.parent.scripts.OnClick(line.parent)
    all(line.text)
end
ns.setUnlocked(true) all("edit mode") ns.setUnlocked(false)
print((bad == 0 and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "touch " .. touched .. " times the mouse on something, " .. bad .. " broke")
