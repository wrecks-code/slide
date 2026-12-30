-- Which functions of the addon run: sim.lua loads this when COVER names a folder, cover.sh adds everything up. Each function
-- gets one word at its start that notes it, on the same line, so errors keep their line.
COVERED = {}
local load = loadfile
function loadfile(path)
    local file = path:match("SlideUI/([%w]+)%.lua$")
    if not file then
        return load(path)
    end
    local lines, n = {}, 0
    for line in io.lines(path) do
        n = n + 1
        lines[n] = line:gsub("(%f[%w_]function%f[^%w_]%s*[%w_.:]*%s*%b())", "%1 COVERED['" .. file .. ":" .. n .. "']=true ")
    end
    return loadstring(table.concat(lines, "\n"), "@" .. path) or load(path)
end
local function save()
    local out = io.open((os.tmpname():gsub(".*/", os.getenv("COVER") .. "/")), "w")
    for at in pairs(COVERED) do
        out:write(at, "\n")
    end
    out:close()
end
local exit = os.exit
os.exit = function(...)
    save()
    exit(...)
end
COVEREND = newproxy(true)
getmetatable(COVEREND).__gc = save
