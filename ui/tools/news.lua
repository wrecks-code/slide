-- What's new: a small window once after an update, the page behind it, and that it belongs to the version the change log is at.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(name, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "news " .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL news " .. tostring(text)) end end
C_AddOns.LoadAddOn = C_AddOns.LoadAddOn or function() end
SlideUISettings = {welcomed = true, modules = {bags = true}, places = {}}
SlideUIProfiles = nil
fire("PLAYER_LOGIN")
local log = io.open((debug.getinfo(1, "S").source:gsub("^@", ""):gsub("tools/news.lua$", "")) .. "CHANGELOG.md"):read("*a")
is("of the coming version", ns.news.version, log:match("\n## (%S+)"))
local list = ns.news.list()
is("not more than anybody reads", #list <= 5 and #list > 0, true)

for _, one in ipairs(list) do
    is(one.name .. ": fits before the arrow", #one.text <= 38, true)
end

local place, inside = IsInInstance, true
IsInInstance = function() return inside, inside and "party" or "none" end
ns.news.pop()
is("not in a dungeon", SlideUINews, nil)
inside = false
ns.openPage("raid")
ns.news.pop()
is("waits while the settings are open", SlideUINews and SlideUINews.shown or false, false)
SlideUIWindow:Hide()
for _ = 1, 8 do tick(1) end
if not (SlideUINews and SlideUINews.shown) then ns.news.pop() end
is("a small window", visible(SlideUINews), true)
ns.openPage("raid")
is("goes when the settings open", SlideUINews.shown, false)
is("and is still unread then", ns.news.unread(), true)
SlideUIWindow:Hide()
SlideUINews:Show()
checkPicture("the small window")
if os.getenv("PIC") then
    local hidden = {}
    for _, o in ipairs(allobjs) do if o.parent == UIParent and o ~= SlideUINews and o.shown then o.shown = false hidden[#hidden + 1] = o end end
    for _ = 1, 20 do tick(0.05) end
    SlideUINews.alpha = 1
    svg(os.getenv("PIC") .. (FOREVER and "newspop_forever" or "newspop") .. ".svg", 2)
    for _, o in ipairs(hidden) do o.shown = true end
end
is("Esc closes it", tContains(UISpecialFrames, "SlideUINews"), true)
is("still unread", ns.news.unread(), true)
SlideUINews.scripts.OnEvent(SlideUINews, "PLAYER_REGEN_DISABLED")
is("gone for a fight", SlideUINews.shown, false)
ns.news.pop()
is("and only once", SlideUINews.shown, false)
IsInInstance = place
SlideUINews:Show()
for _, o in ipairs(allobjs) do if o.parent == SlideUINews and o.name and o.name.text == "Raid frames" then o.scripts.OnClick(o) break end end
is("a line leads to its page", visible(SlideUIWindow) and ns.page, "raid")
is("and closes it", SlideUINews.shown, false)
SlideUIProfiles.newsRead = nil
SlashCmdList.SLIDEUI("new")
is("the page", visible(SlideUIWindow) and ns.page, "news")
is("read", ns.news.unread(), false)
checkPicture("the page What's new")
if os.getenv("PIC") then svg(os.getenv("PIC") .. (FOREVER and "news_forever" or "news") .. ".svg", 1.5) end

-- Every line leads somewhere.
for i, one in ipairs(list) do
    ns.openPage("news")
    local go
    for _, o in ipairs(allobjs) do
        if o.kind == "text" and o.text == one.name and visible(o) and o.parent.note then go = o.parent end
    end
    for _, o in ipairs(allobjs) do if go and o.parent == go and o.label and o.scripts.OnClick then go = o break end end
    go.scripts.OnClick(go)
    is(one.name .. " leads to its page", visible(SlideUIWindow) and ns.page == (ns.hostOf[one.page] or one.page), true)
    is(one.name .. " can be switched there", SlideUIWindow.title.text ~= "What's new", true)
end
SlideUIWindow:Hide()

SlideUIProfiles.newsTold, SlideUIProfiles.newsRead, ns.saved.newsPop = "0.1", "0.1", false
ns.news.pop()
is("no window if you don't want it", SlideUINews.shown, false)
is("the dot in the settings is still there", ns.news.unread(), true)
SlideUIProfiles.newsTold, SlideUIProfiles.newsRead, ns.saved.newsPop = nil, nil, true
ns.saved.welcomed, ns.saved.modules = nil, {}
ns.news.pop()
is("nothing for somebody new", SlideUINews.shown or ns.news.unread(), false)

-- Whoever skips versions sees what came in between, and no more than that.
local function after(read, version)
    ns.news.version = version or log:match("\n## (%S+)")
    SlideUIProfiles.newsFor, SlideUIProfiles.newsSince, SlideUIProfiles.newsRead = nil, nil, read
    local names = {}
    for _, one in ipairs(ns.news.list()) do names[#names + 1] = one.name end
    return table.concat(names, ", ")
end
local newest = FOREVER and "Icons above your character, Raid frames" or "Save your team mates, Raid frames"
is("from the version before", after("0.8.5", "0.8.6"), newest)
is("two versions skipped", after("0.8.3", "0.8.6"), newest .. ", Dungeons, Settings open?")
is("far behind or never read: all of it", after("0.8.2", "0.8.6") == after(nil, "0.8.6") and #ns.news.list(), 5)
ns.news.read()
is("the page stays full after reading", #ns.news.list(), 5)
is("0.8.10 is newer than 0.8.9", after("0.8.10", "0.8.11"), "")
SlideUIProfiles.newsTold, SlideUIProfiles.newsRead, SlideUIProfiles.newsFor = "0.8.6", "0.8.6", "0.8.6"
ns.news.version, ns.saved.welcomed, ns.saved.newsPop = "0.8.7", true, true
SlideUINews:Hide()
ns.news.pop()
is("no window for nothing but fixes", SlideUINews.shown or ns.news.unread(), false)
