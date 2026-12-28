-- What went wrong in the real game: errors of this addon that it noted itself. install.sh shows them. luajit noted.lua <SavedVariables/SlideUI.lua> ...
for _, path in ipairs(arg) do
    SlideUIProfiles = nil
    local read = loadfile(path)
    if read then
        pcall(read)
    end
    for _, one in ipairs(SlideUIProfiles and SlideUIProfiles.errors or {}) do
        local all = (one.message or "") .. "\n" .. (one.stack or "")
        if all:find("AddOns/SlideUI/", 1, true) then
            print(("Noted in the game, %s, %dx: %s"):format(os.date("%d.%m. %H:%M", one.time), one.count or 1, (one.message or ""):gsub("Interface/AddOns/", "")))
        end
    end
end
