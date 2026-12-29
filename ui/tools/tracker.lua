-- The quest list in all it can be: quests, the stage of a dungeon, raid or scenario, headers of delves, a key with its time, proving
-- grounds, quests that come by themselves, timers, spells, items. Built like the game's own (Blizzard_ObjectiveTracker). None of its art
-- may be left, also after the game has changed it again, and every word and icon has to be there. The same goes for the bars and banners
-- of events. SHOTS=<folder>/ draws it.
local FOREVER = os.getenv("FOREVER") == "1"
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. (FOREVER and "Forever " or "") .. "tracker " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL tracker " .. tostring(text)) end end
SlideUISettings = {welcomed = true, modules = {}}
for _, module in ipairs(ns.modules()) do SlideUISettings.modules[module.key] = module.key == "everyday" end

local function frame(kind, parent, w, h) local o = CreateFrame(kind, nil, parent) o:SetSize(w, h) return o end
local function pictures(on, ...)
    for _, key in ipairs({...}) do
        local texture = on:CreateTexture(nil, "BACKGROUND")
        texture:SetAtlas("art") texture:SetAllPoints()
        if key ~= "" then on[key] = texture end
    end
end
local function words(on, key, text, x, y)
    local one = on:CreateFontString() one:SetFont("x", 14) one:SetPoint("TOPLEFT", x, y) one:SetText(text) one:SetTextColor(1, 0.8, 0.4)
    on[key] = one
    return one
end
local function icon(on, key, file, x, y, size)
    local one = on:CreateTexture(nil, "ARTWORK") one:SetTexture(file) one:SetSize(size, size) one:SetPoint("TOPLEFT", x, y)
    on[key] = one
    return one
end
local function bar(on, w, h, ...)
    local one = frame("StatusBar", on, w, h) one:SetStatusBarTexture("art") one:SetMinMaxValues(0, 1) one:SetValue(0.6)
    pictures(one, ...)
    return one
end
local function pool(list) return {EnumerateActive = function() local all = {} for _, one in ipairs(list) do all[one] = true end return pairs(all) end} end
local function dressed(button, w) -- a button with the frame of the game around its icon
    pictures(button, "NormalTexture", "PushedTexture")
    button.GetNormalTexture = function(self) return self.NormalTexture end
    button.GetPushedTexture = function(self) return self.PushedTexture end
end

-- The module for everything that has stages.
local LIST = TRACKER(CreateFrame("Frame", "ScenarioObjectiveTracker", ObjectiveTrackerFrame)) LIST.gname = "ScenarioObjectiveTracker"
LIST:SetSize(260, 600) LIST:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -200) LIST.Header:SetPoint("TOPLEFT") LIST.Header.Text:SetText("Scenario")
local stage = frame("Frame", LIST, 201, 83) LIST.StageBlock = stage stage:SetPoint("TOPLEFT", 0, -34)
pictures(stage, "NormalBG", "ThemeOverlay", "FinalBG", "GlowTexture")
words(stage, "Stage", "Stage 2", 15, -12) words(stage, "Name", "Clear the way to the throne", 15, -34) words(stage, "CompleteLabel", "Stage complete", 15, -30):Hide()
stage.WidgetContainer = frame("Frame", stage, 201, 83) stage.WidgetContainer:SetPoint("TOPLEFT") stage.WidgetContainer.widgetFrames = {}
function stage.WidgetContainer.UpdateWidgetLayout() end
function stage:UpdateStageBlock() self.NormalBG:Show() self.NormalBG:SetAtlas("art") self.Stage:SetTextColor(1, 0.9, 0.6) self.ThemeOverlay:Show() self.ThemeOverlay:SetVertexColor(1, 0, 0) self.ThemeOverlay:SetAlpha(1) end
function stage:UpdateWidgetRegistration() local on = not self.widgets self.Name:SetShown(on) self.Stage:SetShown(on) self.NormalBG:SetShown(on) end

local key = frame("Frame", LIST, 251, 87) LIST.ChallengeModeBlock = key key:SetPoint("TOPLEFT", 0, -124)
pictures(key, "TimerBGBack", "TimerBG", "")
words(key, "Level", "Level 12", 28, -18) words(key, "TimeLeft", "21:47", 28, -40):SetFont("x", 20)
key.StatusBar = bar(key, 207, 13) key.StatusBar:SetPoint("BOTTOM", 0, 10)
key.DeathCount = frame("Frame", key, 20, 16) key.DeathCount:SetPoint("TOPLEFT", key, "BOTTOMRIGHT", -47, 43) icon(key.DeathCount, "Icon", "skull", 0, 0, 12)
local affixes = {}
key.affixPool = pool(affixes)
function key:SetUpAffixes(list)
    for i = 1, #list do
        if not affixes[i] then
            local one = frame("Frame", key, 22, 22) affixes[i] = one
            one:SetPoint("TOPLEFT", key, "TOPRIGHT", -118 + 26 * (i - 1), -18) one.Portrait = one:CreateTexture() one.Portrait:SetSize(20, 20) one.Portrait:SetPoint("CENTER") one.Portrait:SetTexture("affix")
            pictures(one, "Border")
        end
    end
end

function key:UpdateTime(elapsed) self.TimeLeft:SetText(("%d:%02d"):format((self.timeLimit - elapsed) / 60, (self.timeLimit - elapsed) % 60)) end

local grounds = frame("Frame", LIST, 201, 77) LIST.ProvingGroundsBlock = grounds grounds:SetPoint("TOPLEFT", 0, -218)
pictures(grounds, "BG", "GoldCurlies") icon(grounds, "MedalIcon", "medal", 5, -12, 52) words(grounds, "WaveLabel", "Wave:", 60, -14) words(grounds, "ScoreLabel", "Score:", 60, -30)
grounds.StatusBar = bar(grounds, 130, 15, "") grounds.StatusBar:SetPoint("BOTTOMLEFT", 60, 8)
grounds.CountdownAnimFrame = frame("Frame", grounds, 201, 77) pictures(grounds.CountdownAnimFrame, "BGAnim", "BorderAnim", "Glow")

for i, name in ipairs({"TopWidgetContainerBlock", "BottomWidgetContainerBlock"}) do
    local block = frame("Frame", LIST, 240, 30) LIST[name] = block block:SetPoint("TOPLEFT", 0, -290 - 30 * i)
    block.WidgetContainer = frame("Frame", block, 240, 30) block.WidgetContainer:SetPoint("TOPLEFT") block.WidgetContainer.widgetFrames = {} function block.WidgetContainer.UpdateWidgetLayout() end
end
for _, name in ipairs({"MawBuffsBlock", "TieredEntranceTraitsBlock"}) do
    local block = frame("Frame", LIST, 243, 34) LIST[name] = block block:SetPoint("TOPLEFT", 0, name == "MawBuffsBlock" and -390 or -430)
    local button = frame("Button", block, 243, 34) block.Container = button button:SetPoint("TOPLEFT") dressed(button) pictures(button, "HighlightTexture", "DisabledTexture") words(button, "Text", name == "MawBuffsBlock" and "Anima Powers" or "Challenges", 80, -10)
    button.List = frame("Frame", button, 210, 159) button.List:SetPoint("TOPRIGHT", button, "TOPLEFT", -10, 0) button.List:Hide()
    if name == "MawBuffsBlock" then pictures(button.List, "TopBG", "BottomBG", "MiddleBG")
    else
        pictures(button, "ThemeOverlay") pictures(button.List, "Background") icon(button, "Arrow", "arrow", -8, -10, 12)
        if not FOREVER then
            local stats = frame("Frame", block, 210, 80) block.CharacterStatsBlock = stats stats:Hide() stats:SetPoint("TOPLEFT", 0, -40) pictures(stats, "BG") stats.ScrollShadows = frame("Frame", stats, 210, 80) pictures(stats.ScrollShadows, "TopRule")
        end
    end
end
local spells = {}
LIST.spellFramePool = pool(spells)
function LIST:AddSpells()
    local one = frame("Frame", LIST, 216, 34) spells[1] = one one:SetPoint("TOPLEFT", 0, -470) words(one, "SpellName", "Throw the net", 52, -9)
    one.SpellButton = frame("Button", one, 26, 26) one.SpellButton:SetPoint("TOPLEFT", 20, -4) dressed(one.SpellButton) icon(one.SpellButton, "Icon", "net", 0, 0, 26)
end
ObjectiveTrackerFrame.modules = {TRACKED, LIST}

-- What every kind of quest can have, on a list of its own.
local QUESTS = TRACKER(CreateFrame("Frame", "QuestObjectiveTracker", ObjectiveTrackerFrame)) QUESTS.gname = "QuestObjectiveTracker"
QUESTS:SetSize(260, 300) QUESTS:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -760) QUESTS.Header:SetPoint("TOPLEFT")
function QUESTS:GetTimerBar(k)
    self.usedTimerBars = self.usedTimerBars or {}
    local one = frame("Frame", self, 192, 20) one:SetPoint("TOPLEFT", 10, -110) words(one, "Label", "0:42", 0, -3)
    one.Bar = bar(one, 128, 10, "BorderLeft", "BorderRight", "BorderMid", "") one.Bar:SetPoint("RIGHT", -4, 0)
    self.usedTimerBars[k] = one
end
function QUESTS:GetRightEdgeFrame(_, k)
    self.usedRightEdgeFrames = self.usedRightEdgeFrames or {}
    local item = frame("Button", self, 26, 26) item:SetPoint("TOPRIGHT", -4, -110) dressed(item) pictures(item, "Glow") item.Glow:Hide() icon(item, "icon", "bomb", 0, 0, 26)
    local eye = frame("Button", self, 26, 26) eye:SetPoint("TOPRIGHT", -40, -110) icon(eye, "Icon", "eye", 0, 0, 26) function eye:GetNormalTexture() end
    self.usedRightEdgeFrames[k], self.usedRightEdgeFrames[k .. "eye"] = item, eye
end
function QUESTS:LayoutBlock(block) block:Show() return true end
ObjectiveTrackerFrame:AddModule(QUESTS)

local toasts = {}
ObjectiveTrackerManager = {rewardsToastPool = pool(toasts), ShowRewardsToast = function() local one = frame("Frame", UIParent, 168, 128) toasts[1] = one one:SetPoint("CENTER") pictures(one, "RewardsTop", "HeaderTop", "RewardsBottom", "RewardsShadow", "HeaderGlow") words(one, "Header", "Rewards", 40, 0) end}
ScenarioRewardsFrame = frame("Frame", UIParent, 168, 128) pictures(ScenarioRewardsFrame, "RewardsTop", "HeaderTop", "RewardsBottom", "RewardsShadow", "HeaderGlow")
if FOREVER then
    QuestTimerFrame = frame("Frame", ObjectiveTrackerFrame, 158, 72) QuestTimerFrame:SetPoint("TOP", UIParent, 300, -300)
    QuestTimerFrame.Border = frame("Frame", QuestTimerFrame, 158, 72) pictures(QuestTimerFrame.Border, "Bg")
    QuestTimerFrame.Header = frame("Frame", QuestTimerFrame, 158, 39) QuestTimerFrame.Header:SetPoint("TOP", 0, 11) pictures(QuestTimerFrame.Header, "LeftBG", "RightBG", "CenterBG") words(QuestTimerFrame.Header, "Text", "Quest Timers", 40, -13)
end

-- What events show: bars at the top, below the minimap and above your buttons, the banner of a world quest, the lines of a new level.
local function place(name, x, y)
    local one = _G[name] or CreateFrame("Frame", name, UIParent) _G[name] = one
    one:SetSize(260, 60) one:ClearAllPoints() one:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y) one.widgetFrames = {} function one.UpdateWidgetLayout() end
    return one
end
local ABOVE, BELOW, OWN = place("UIWidgetTopCenterContainerFrame", 700, -10), place("UIWidgetBelowMinimapContainerFrame", 350, -20), place("UIWidgetPowerBarContainerFrame", 700, -700)
local banner = frame("Frame", UIParent, 330, 128) ObjectiveTrackerTopBannerFrame = banner banner:SetPoint("TOP", 0, -170)
pictures(banner, "DownLineGlow", "UpLineGlow", "FiligreeGlow", "Spark", "Filigree")
for key, y in pairs({UpLine = 37, DownLine = -37}) do banner[key] = banner:CreateTexture(nil, "BORDER") banner[key]:SetAtlas("line") banner[key]:SetSize(300, 2) banner[key]:SetPoint("CENTER", 0, y) end
banner.BlackBar = banner:CreateTexture(nil, "BACKGROUND") banner.BlackBar:SetAtlas("dark") banner.BlackBar:SetSize(330, 75) banner.BlackBar:SetPoint("CENTER")
words(banner, "Title", "Swarm of the Deep", 70, -40) words(banner, "Subtitle", "World Quest", 110, -64)
for _, key in ipairs({"GLine", "GLine2"}) do local line = EventToastManagerFrame:CreateTexture() line:SetAtlas("line") line:SetSize(300, 2) line:SetPoint("CENTER") EventToastManagerFrame[key] = line end

-- The game lays the lists out one below the other, under a headline for all of them.
local ALL, PAD = ObjectiveTrackerFrame, 38
ALL:SetSize(260, 700) ALL:ClearAllPoints() ALL:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -200) ALL.topModulePadding = PAD
ALL.Header:SetSize(260, 32) ALL.Header:SetPoint("TOPLEFT") ALL.Header.Text:SetText("All Objectives")
local high = {[TRACKED] = 0, [LIST] = 0, [QUESTS] = 200}
for list in pairs(high) do function list:GetContentsHeight() return ALL.isCollapsed and 0 or high[list] end end
function ALL:HasAnyModules() return true end
function ALL:UpdateHeaderPosition() self.Header:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0) end
local function layOut()
    local before
    for _, list in ipairs(ALL.modules) do
        if list:GetContentsHeight() > 0 then
            list:ClearAllPoints()
            if before then list:SetPoint("TOP", before, "BOTTOM", 0, -10) else list:SetPoint("TOP", 0, -PAD) end
            before = list
        end
    end
    ALL:UpdateHeaderPosition()
end

fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
do
    local places = {}
    for list in pairs(high) do places[list] = list.pts end
    local function heads() -- which headlines are seen, and how far below the top the first list begins
        layOut()
        local seen = {}
        for _, list in ipairs({ALL, LIST, QUESTS}) do
            if (list == ALL or list:GetContentsHeight() > 0) and list.Header.alpha ~= 0 then seen[#seen + 1] = list == ALL and "all" or list == LIST and "scenario" or "quests" end
        end
        local first = LIST:GetContentsHeight() > 0 and LIST or QUESTS
        local _, top, _, tall = rect(ALL) local _, y, _, h = rect(first)
        return table.concat(seen, " ") .. " " .. math.floor(top + tall - y - h + 0.5)
    end
    is("only quests: one headline, at the top", heads(), "quests 2")
    is("the hidden one takes no clicks", ALL.Header.MinimizeButton.mouse, false)
    high[LIST] = 100 is("more than quests: one for all of it above", heads(), "all scenario quests 38")
    is("and it can be folded", ALL.Header.MinimizeButton.mouse ~= false, true)
    high[QUESTS] = 0 is("only a scenario", heads(), "scenario 2")
    high[QUESTS] = 200 high[LIST] = 0 ALL.isCollapsed = true layOut() is("folded: it stays, to unfold it again", ALL.Header.alpha ~= 0, true)
    ALL.isCollapsed = false is("and back", heads(), "quests 2")
    for list, pts in pairs(places) do list.pts = pts end
    MOVES = (MOVES or 0) + 1
end

local function under(o, root) while o and o ~= root do o = o.parent end return o == root end
-- What is left of the game's art on a frame and below, also on what is not open right now.
local function art(root)
    local left = {}
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and (o.atlas == "art" or o.file == "art") and under(o, root) then
            local at, there = o, o.shown ~= false
            while at do there = there and at.alpha ~= 0 at = at ~= root and at.parent or nil end
            if there then
                local name = "?"
                for k, v in pairs(o.parent) do if v == o then name = tostring(k) end end
                left[#left + 1] = name
            end
        end
    end
    return table.concat(left, " ")
end
-- Every word and every icon of it can still be seen.
local function all(root)
    local gone = {}
    for _, o in ipairs(allobjs) do
        if under(o, root) and o.shown ~= false and (o.kind == "text" and (o.text or "") ~= "" or o.kind == "tex" and ({skull = 1, affix = 1, medal = 1, net = 1, bomb = 1, eye = 1, arrow = 1})[o.file]) and o.alpha == 0 then gone[#gone + 1] = o.text or o.file end
    end
    return table.concat(gone, " ")
end
local function shaded(root) -- the dark behind the words, and that it lies behind
    for _, o in ipairs(allobjs) do
        if o.kind == "tex" and o.grad and under(o, root) and visible(o) then return o.parent:GetFrameLevel() <= root:GetFrameLevel() end
    end
    return false
end
local function look(what, root)
    is(what .. ": no art", art(root), "") is(what .. ": words and icons are there", all(root), "")
end

stage:UpdateStageBlock()
look("a stage", stage) is("a stage: dark behind it", shaded(stage), true)
is("a stage: words in our colours", stage.Stage.c[1] == ns.COLORS.text[1] and stage.Name.c[1] == ns.COLORS.text[1], true)
-- A delve: the game's own header takes the place of the stage, and is filled anew all the time.
local head = frame("Frame", stage.WidgetContainer, 240, 80) head:SetPoint("TOPLEFT") pictures(head, "Frame", "ThemeOverlay", "DecorationBottomLeft") words(head, "HeaderText", "Fungal Folly", 24, -16)
head.TimerBar = bar(head, 233, 9) head.TimerBar:SetPoint("BOTTOM", 0, 4)
function head:Setup() self.Frame:SetAtlas("art") self.ThemeOverlay:SetAlpha(1) self.HeaderText:SetTextColor(1, 0.9, 0.5) self.TimerBar:SetStatusBarTexture("art") end
stage.widgets = true stage:UpdateWidgetRegistration() stage.WidgetContainer.widgetFrames[1] = head stage.WidgetContainer:UpdateWidgetLayout()
is("a delve: the shade of the stage goes", (function() local n = 0 for _, o in ipairs(allobjs) do if o.grad and under(o, stage) and visible(o) then n = n + 1 end end return n end)(), 1)
head:Setup() look("a delve", head) is("a delve: its words", head.HeaderText.c[1], ns.COLORS.text[1])
stage.WidgetContainer.widgetFrames = {} head:Hide() stage.widgets = nil stage:UpdateWidgetRegistration() is("back to a stage", shaded(stage), true)

key:SetUpAffixes({1, 2, 3}) key:SetUpAffixes({1, 2, 3})
look("a key", key) is("a key: dark behind it", shaded(key), true) is("a key: three affixes", #affixes, 3) is("a key: the time is ours", key.StatusBar.barfile ~= "art" and key.StatusBar.v, 0.6)
do -- a key of 33 minutes: +3 until 19:48, +2 until 26:24
    local function chest(elapsed) key.timeLimit = 1980 key:UpdateTime(elapsed) for _, o in ipairs(allobjs) do if o.kind == "text" and o.parent == key and o.text and o.text:find("^%+") then return o.text, o end end return "" end
    is("a key: at its start", (chest(0)), "+3  19:48") is("a key: the last second for +3", (chest(1188)), "+3  0:00") is("a key: then +2", (chest(1189)), "+2  6:35") is("a key: too late for both", (chest(1585)), "")
    local _, text = chest(673)
    local x, y, w, h = rect(text) local ax, ay, aw, ah = rect(affixes[1]) local dx = rect(key.DeathCount)
    is("a key: the goal lies free", x + w <= dx and y + h <= ay, true) local _, by, _, bh = rect(key.StatusBar) is("a key: above its bar", y >= by + bh, true)
    local marks = {} local bx, _, bw = rect(key.StatusBar) for _, o in ipairs(allobjs) do if o.kind == "tex" and o.parent.parent == key.StatusBar then local mx, _, mw = rect(o) marks[#marks + 1] = math.floor((mx + mw / 2 - bx) / bw * 100 + 0.5) end end
    is("a key: marks on its bar", table.concat(marks, " "), "40 20")
end
look("proving grounds", grounds)
-- A bar of the game's own kind, which it needs elsewhere again.
local holder = LIST.BottomWidgetContainerBlock.WidgetContainer
local widget = frame("Frame", holder, 230, 30) widget:SetPoint("TOPLEFT") widget.Bar = bar(widget, 215, 15, "BGLeft", "BGRight", "BGCenter", "BorderLeft", "BorderRight", "BorderCenter") widget.Bar:SetPoint("TOP", 0, -8) widget.Bar:SetStatusBarTexture("fill")
function widget:OnReset() end
holder.widgetFrames[1] = widget holder:UpdateWidgetLayout() holder:UpdateWidgetLayout() look("a bar", widget) is("a bar: what fills it stays the game's", widget.Bar.barfile or widget.Bar.texture or "fill", "fill")
widget:OnReset() is("a bar given back is whole", art(widget), "BGLeft BGRight BGCenter BorderLeft BorderRight BorderCenter") holder:UpdateWidgetLayout() is("and flat again here", art(widget), "")
LIST:AddSpells() look("spells", spells[1])
for _, name in ipairs({"MawBuffsBlock", "TieredEntranceTraitsBlock"}) do
    local button = LIST[name].Container button.List:Show() look(name, LIST[name])
    if button.ThemeOverlay then button.ThemeOverlay:SetAlpha(1) button.ThemeOverlay:SetVertexColor(1, 0, 0) is(name .. ": also in the colour of a week", art(button), "") end
    if LIST[name].CharacterStatsBlock then LIST[name].CharacterStatsBlock:Show() is("your numbers in a delve", art(LIST[name].CharacterStatsBlock), "") LIST[name].CharacterStatsBlock:Hide() end
    button.List:Hide()
end
QUESTS:GetTimerBar(1) look("a timer", QUESTS.usedTimerBars[1])
QUESTS:GetRightEdgeFrame(nil, 1) look("the item of a quest", QUESTS.usedRightEdgeFrames[1]) look("the eye for a group", QUESTS.usedRightEdgeFrames["1eye"])
local block = frame("Frame", QUESTS, 236, 68) block:SetPoint("TOPLEFT", 0, -34) block.Contents = frame("Frame", block, 236, 68) block.Contents:SetPoint("TOPLEFT")
pictures(block.Contents, "", "Bg", "BorderTopLeft", "BorderTopRight", "BorderBotLeft", "BorderBotRight", "BorderLeft", "BorderRight", "BorderTop", "BorderBottom", "QuestIconBg", "QuestIconBadgeBorder")
words(block.Contents, "TopText", "Quest Discovered!", 60, -10) words(block.Contents, "QuestName", "The Lost Expedition", 60, -28) icon(block.Contents, "Exclamation", "bomb", 27, -18, 19) icon(block.Contents, "QuestionMark", "bomb", 27, -18, 19):Hide()
QUESTS:LayoutBlock(block) QUESTS:LayoutBlock(block) look("a quest by itself", block) is("a quest by itself: dark behind it", shaded(block), true)
ObjectiveTrackerManager:ShowRewardsToast() look("rewards", toasts[1]) is("rewards of a scenario", art(ScenarioRewardsFrame), "") toasts[1]:Hide()
if FOREVER then look("quests that run out of time", QuestTimerFrame) end

-- Events. A bar goes from one place to the next, so each is its own again when it is given back.
local PARTS = {"BGLeft", "BGRight", "BGCenter", "BorderLeft", "BorderRight", "BorderCenter"}
local function show(what, container, one, whole)
    function one:OnReset() end
    container.widgetFrames = {one} container:UpdateWidgetLayout() container:UpdateWidgetLayout()
    look(what, one)
    one:OnReset() is(what .. ": given back whole", art(one), whole) container:UpdateWidgetLayout() is(what .. ": and flat again", art(one), "")
end
local function event(parent, w, h) local one = frame("Frame", parent, w, h) one:SetPoint("TOPLEFT") return one end
for i, at in ipairs({ABOVE, OWN}) do
    local one = event(at, 231, 50) words(one, "Label", i == 1 and "Storm passes in 2:14" or "Heat", 60, 0) one.Bar = bar(one, 215, 15, unpack(PARTS)) one.Bar:SetPoint("TOP", 0, -24) one.Bar:SetStatusBarTexture("fill")
    show(i == 1 and "an event with a time" or "a bar of your own", at, one, table.concat(PARTS, " "))
    is("what fills it stays", one.Bar.barfile or "fill", "fill")
end
local both = event(ABOVE, 380, 30) both:SetPoint("TOPLEFT", 0, -60)
for i, key in ipairs({"LeftBar", "RightBar"}) do
    local one = bar(both, 160, 14, "BG", "BorderLeft", "BorderRight", "BorderCenter") both[key] = one one:SetPoint(i == 1 and "LEFT" or "RIGHT") one:SetStatusBarTexture("fill") one:SetStatusBarColor(unpack(i == 1 and {0.2, 0.5, 1} or {0.9, 0.2, 0.2})) words(one, "Label", i == 1 and "1040" or "880", 60, 1)
end
show("the points of two sides", ABOVE, both, "BG BorderLeft BorderRight BorderCenter BG BorderLeft BorderRight BorderCenter")
local base = event(BELOW, 173, 26)
for key, one in pairs({LeftBar = {"LEFT", 26, 60, 0.2, 0.5, 1}, RightBar = {"RIGHT", -26, 60, 0.9, 0.2, 0.2}, NeutralBar = {"CENTER", 0, 24, 1, 1, 1}}) do base[key] = base:CreateTexture(nil, "BACKGROUND") base[key]:SetColorTexture(1, 1, 1) base[key]:SetVertexColor(one[4], one[5], one[6]) base[key]:SetSize(one[3], 9) base[key]:SetPoint(one[1], one[2], 0) end
pictures(base, "BarBackground", "LeftLine", "RightLine")
show("a base being taken", BELOW, base, "BarBackground LeftLine RightLine")
do -- its frame goes round the bar and not round the whole
    local rim for _, o in ipairs(allobjs) do if o.parent == base and o.kind == "tex" and o.layer == "BACKGROUND" and (o.sub or 0) == -8 then rim = o end end
    local x, _, w = rect(base) local rx, _, rw = rect(rim) is("a base: the frame lies on its bar", math.floor(rx - x + 0.5) .. " " .. math.floor(rw + 0.5), "24 125")
end
look("a world quest", banner) is("a world quest: blue lines", banner.UpLine.c[1] == ns.COLORS.lightblue[1] and banner.DownLine.c[3] == ns.COLORS.lightblue[3], true)
local toast = EventToastManagerFrame
toast.GLine:SetVertexColor(1, 1, 1) is("a new level: a blue line", toast.GLine.c[1], ns.COLORS.lightblue[1]) toast.GLine2:SetVertexColor(1, 0.2, 0.2) is("a line with a colour of its own keeps it", toast.GLine2.c[2], 0.2)

for _, list in ipairs({LIST, QUESTS}) do is("headline of " .. list.gname, art(list.Header), "") end
if os.getenv("SHOTS") then svg(os.getenv("SHOTS") .. "tracker" .. (FOREVER and "_forever" or "") .. ".svg", 3) end
print("tracker done")
