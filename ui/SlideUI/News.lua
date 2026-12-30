-- What's new: the handful of things a player wants to know about the coming version, each a few words and the way to it. Only real
-- features, never a fix or another order of something: rather two lines than five. Everything else stands in CHANGELOG.md. Only the
-- newest version. Written for somebody who only plays with it and knows none of our names: what they see and what they get from it.
-- A test compares the version with the change log.
local _, ns = ...
local news = {version = "0.8.6", everything = "https://github.com/wrecks-code/slide/blob/main/ui/CHANGELOG.md", rest = "Bug fixes and improvements"} -- rest: all that is no feature, in one line; nil if there is nothing
ns.news = news

-- {page, name, a few words, its icon if it isn't that of the page, in which game only}
local LIST = {
    {"calls", "Save your team mates", "More alerts for when to stun or fear", nil, "retail"},
    {"needs", "Icons above your character", "Click one to fix what is missing", nil, "forever"},
    {"raid", "Raid frames", "Names are easier to read"},
}

function news.list()
    local list = {}
    for _, one in ipairs(LIST) do
        if one[5] ~= (ns.forever and "retail" or "forever") then
            list[#list + 1] = {page = one[1], name = one[2], text = one[3], sign = one[4] or ns.signOf(one[1])}
        end
    end
    return list
end

function news.unread()
    return SlideUIProfiles.newsRead ~= news.version
end

function news.read()
    SlideUIProfiles.newsRead = news.version
end

function news.go(one)
    ns.openPart(one.page)
end

local WIDE, LINE = 330, 44
local card
local function newCard()
    card = ns.box(CreateFrame("Frame", "SlideUINews", UIParent), "panel")
    card:Hide()
    card:SetFrameStrata("DIALOG")
    card:EnableMouse(true)
    card:SetPoint("TOP", 0, -110)
    table.insert(UISpecialFrames, "SlideUINews")
    ns.brandName(card, 32):SetPoint("TOPLEFT", 16, -14)
    local title = ns.text(card, 14, "soft")
    title:SetPoint("LEFT", card, "TOPLEFT", 146, -35)
    title:SetText("What's new")
    ns.closeSign(ns.button(card, "", 26, 26, function() card:Hide() end)):SetPoint("TOPRIGHT", -10, -10)
    local y = 60
    for _, one in ipairs(news.list()) do
        local line = CreateFrame("Button", nil, card)
        line:SetSize(WIDE - 2, LINE)
        line:SetPoint("TOPLEFT", 1, -y)
        local over = ns.block(line, "raised", "BACKGROUND")
        over:SetAllPoints()
        over:Hide()
        ns.picture(line, one.sign, 24):SetPoint("CENTER", line, "LEFT", 30, 0)
        line.name = ns.text(line, 14)
        line.name:SetPoint("TOPLEFT", 56, -5)
        line.name:SetText(one.name)
        local words = ns.text(line, 12, "soft")
        words:SetPoint("TOPLEFT", 56, -23)
        words:SetText(one.text)
        ns.sign(line, "play", 14, "soft"):SetPoint("RIGHT", -16, 0)
        line:SetScript("OnEnter", function() over:Show() end)
        line:SetScript("OnLeave", function() over:Hide() end)
        line:SetScript("OnClick", function()
            card:Hide()
            news.go(one)
        end)
        y = y + LINE
    end
    if news.rest then
        local rest = ns.text(card, 12, "soft")
        rest:SetPoint("LEFT", card, "TOPLEFT", 57, -y - 17)
        rest:SetText(news.rest)
        ns.picture(card, "errors", 24):SetPoint("CENTER", card, "TOPLEFT", 31, -y - 17)
        y = y + 34
    end
    card:SetSize(WIDE, y + 10)
    ns.appear(card)
    card:RegisterEvent("PLAYER_REGEN_DISABLED")
    card:SetScript("OnEvent", function() card:Hide() end)
    card:HookScript("OnHide", function()
        if not card.pushed then -- else nobody has read it, and the settings still say so
            news.read()
        end
    end)
end

-- Once after an update, on the first character and only where nothing is going on. Whoever is new knows nothing older, so for them
-- there is no news.
function news.pop()
    if SlideUIProfiles.newsTold == news.version or InCombatLockdown() or IsInInstance() then
        return
    elseif not ns.isMiddleFree() then
        C_Timer.After(5, news.pop)
        return
    end
    SlideUIProfiles.newsTold = news.version
    if not ns.saved.welcomed and next(ns.saved.modules) == nil then
        news.read()
    elseif ns.saved.newsPop then
        if not card then
            newCard()
        end
        card:Show()
    end
end
