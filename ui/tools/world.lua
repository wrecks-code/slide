-- Zygor and BigWigs put in their places and back, the quest list that makes room, and keys in the windows of NPCs.
local bad = 0
C_UIWidgetManager = C_UIWidgetManager or {GetTopCenterWidgetSetID = function() return 1 end, GetAllWidgetsBySetID = function() return {} end}
local function is(what, got, want)
    if got ~= want then bad = bad + 1 print("FAIL " .. (W.forever and "Forever " or "Retail ") .. what .. ": " .. tostring(got) .. " ~= " .. tostring(want)) end
end
geterrorhandler = function() return function(text) print("FAIL world " .. tostring(text)) end end
local function frame(parent) local f = CreateFrame("Button", nil, parent or UIParent) f.shown = true return f end
local drawn = 0
local master = frame()
local profile = {usernamed = true, arrowskin = "fancy", frame_anchor = {"TOP", nil, "TOP", 5, 6}}
local function profiles(all, now)
    local db = {all = all, profile = all[now]}
    function db:GetCurrentProfile() return now end
    function db:SetProfile(name) all[name] = all[name] or {} now, self.profile = name, all[name] end
    function db:CopyProfile(name) for k in pairs(self.profile) do self.profile[k] = nil end for k, v in pairs(CopyTable(all[name])) do self.profile[k] = v end end
    return db
end
ZGV = {Frame = frame(master), Pointer = {ArrowFrameCtrl = frame()}, db = profiles({Merl = profile}, "Merl"),
    SetSkin = function(self, _, style) self.seen = self.db.profile.opacitytoggle and style .. "-glass" or style end,
    ProfileSwitch = function() drawn = drawn + 1 end}
BigWigsLoader = {db = profiles({Default = {}}, "Default")}
BigWigs3DB = {namespaces = {BigWigs_Plugins_Bars = {profiles = {Default = {texture = "Mine", icon = false}}}}}
GroupLootContainer, AlertFrame = frame(), frame()
function AlertFrame:AddAlertFrame() end
W.cvars.nameplateShowFriendlyPlayers = "0"
local gossip, quest, greet, reward, detail = frame(), frame(), frame(), frame(), frame()
GossipFrame, QuestFrame, QuestFrameGreetingPanel, QuestFrameRewardPanel = gossip, quest, greet, reward
for _, one in ipairs({gossip, quest, greet, reward, detail}) do one.shown = false end
local said, list, pool, pressed = nil, {}, {}, nil
GOSSIP_BUTTON_TYPE_OPTION, GOSSIP_BUTTON_TYPE_ACTIVE_QUEST, GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST = 3, 4, 5
gossip.GreetingPanel = {ScrollBox = {GetDataProvider = function() return {FindElementDataByPredicate = function(_, test) for _, one in ipairs(list) do if test(one) then return one end end end} end}}
ScrollUtil = {AddInitializedFrameCallback = function() end}
local titles = {"Rocket Car Parts", "Wharfmaster Dizzywig"}
function QuestFrameGreetingPanel_OnShow() -- the game empties its pool and writes them all anew
    for one in pairs(pool) do pool[one] = nil end
    for i, title in ipairs(titles) do
        local one = CreateFrame("Button", nil, greet)
        one.GetTop = function() return 100 - 20 * i end
        one.GetText, one.SetText = function(o) return o.word end, function(o, word) o.word = word end
        one:SetText(title) one.Click = function() pressed = title end one.IsEnabled = function() return true end
        pool[one] = true
    end
end
greet:SetScript("OnShow", QuestFrameGreetingPanel_OnShow)
greet.titleButtonPool = {EnumerateActive = function() return pairs(pool) end}
C_GossipInfo = {SelectOptionByIndex = function(i) said = "option " .. i end, SelectAvailableQuest = function(i) said = "take " .. i end, SelectActiveQuest = function(i) said = "give " .. i end}
IsModifierKeyDown = function() return W.modified == true end
GetCurrentKeyBoardFocus = function() return W.typing end
local choices = 0
GetNumQuestChoices = function() return choices end
local function button(name, parent)
    local b = frame(parent)
    b.Click = function() pressed = name end
    b.IsEnabled = function() return not b.off end
    return b
end
QuestFrameAcceptButton, QuestFrameCompleteButton, QuestFrameCompleteQuestButton = button("accept", detail), button("go on", frame(quest)), button("complete", reward)
QuestFrameCompleteButton.parent.shown = false
QuestInfoRewardsFrameQuestInfoItem1, QuestInfoRewardsFrameQuestInfoItem2 = button("first", reward), button("second", reward)

local look = false
ns.hasLook = function() return look end
SlideUISettings = {modules = {everyday = true, plates = true, others = true}}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(6)
is("nothing without the layout", profile.arrowskin, "fancy")
look = true tick(6)
local ours = ZGV.db.all["Slide UI"] or {}
is("a profile of its own", ZGV.db:GetCurrentProfile(), "Slide UI") is("yours as it was", profile.arrowskin .. profile.frame_anchor[4], "fancy5") is("no flights by itself", ours.autotaxi, nil)
is("the arrow", ours.arrowskin, "Starlight") is("the guide", ours.frame_anchor[4], -315) is("drawn", drawn, 1)
is("see-through at once", ZGV.seen, "stealth-glass") is("it doesn't sell", ours.autosell, false)
is("BigWigs only in Forever", BigWigsLoader.db:GetCurrentProfile(), W.forever and "Slide UI" or "Default")
local bars = BigWigs3DB.namespaces.BigWigs_Plugins_Bars.profiles
is("the bars", (bars["Slide UI"] or {}).texture, W.forever and "Slide UI flat" or nil) is("not in yours", bars.Default.texture, "Mine")
do -- under the minimap
    local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
    local vis, rect, rectOf = Minimap.IsVisible, Minimap.GetRect, ns.rectOf
    local moved, map = 0, 162
    local plank = frame() plank.snapped = true
    ZGV.ActionBar = {Frame = plank, SavePosition = function() moved = moved + 1 end}
    Minimap.IsVisible, ZGV.Frame.IsVisible = function() return true end, function() return true end
    ns.rectOf = function(f)
        if f == Minimap then return wide - 20 - map, high - 20 - map, map, map end
        if f == ZGV.Frame then local at = ours.frame_anchor return wide + at[4] - 20, high / 2 + at[5] - 100, 300, 180 end
        return rectOf(f)
    end
    tick(6)
    local left, low, width, height = ns.rectOf(ZGV.Frame)
    is("guide ends where the minimap does", math.abs(left + width - (wide - 18)) < 0.01, true)
    is("room for its buttons under the map", math.abs(high - 182 - (low + height) - 64) < 0.01, true)
    is("they come along", moved, 1)
    local x = ours.frame_anchor[4] tick(6) is("placed once", ours.frame_anchor[4] == x and moved, 1)
    -- Read back from its frame by Zygor it is no longer the very same number.
    ours.frame_anchor[4] = x + 0.0003
    map = 200 tick(6)
    left, low, width, height = ns.rectOf(ZGV.Frame)
    is("follows a larger minimap", math.abs(high - 220 - (low + height) - 64) < 0.01 and moved, 2)
    map = 162
    local pressed = IsMouseButtonDown
    IsMouseButtonDown = function() return true end tick(6) is("never out of your hand", moved, 2) IsMouseButtonDown = pressed
    tick(6) is("and back", moved, 3)
    -- Raised, and then drawn again by Zygor: its menu button would lie under the title.
    local border = frame(ZGV.Frame)
    ZGV.Frame.Border, border.TitleBar, border.MenuSettingsButton, border.Toolbar = border, frame(border), frame(border), frame(border)
    border.TitleBar:SetFrameLevel(513) border.MenuSettingsButton:SetFrameLevel(5) border.Toolbar:SetFrameLevel(5)
    tick(6)
    is("its menu can be clicked", border.MenuSettingsButton:GetFrameLevel() > 513 and border.Toolbar:GetFrameLevel() > 513, true)
    border.TitleBar:SetFrameLevel(4) border.MenuSettingsButton:SetFrameLevel(5) tick(6)
    is("untouched where it is right", border.MenuSettingsButton:GetFrameLevel(), 5)
    -- With bars at the right edge it stands beside them and begins as high as their first button, wherever that is.
    local keep, first, before = SlideUIProfiles.edge, MultiBarRightButton1, ns.rectOf
    MultiBarRightButton1 = {IsVisible = function() return true end}
    local above = 255
    ns.rectOf = function(f)
        if f == MultiBarRightButton1 then return wide - 40, high - above - 36, 36, 36 end
        return before(f)
    end
    SlideUIProfiles.edge = 2
    for _, one in ipairs({255, 209, 300}) do
        above = one tick(6)
        left, low, width, height = ns.rectOf(ZGV.Frame)
        is("as high as the bars at the edge, but not beside your debuffs, " .. one, math.abs(high - math.max(one, 246) - (low + height)) < 0.01, true)
        is("and beside them, " .. one, math.abs(left + width - (wide - 85.6)) < 0.01, true)
    end
    SlideUIProfiles.edge, MultiBarRightButton1, ns.rectOf = keep, first, before
    tick(6)
    left, low, width, height = ns.rectOf(ZGV.Frame)
    is("back under the minimap without them", math.abs(high - 182 - (low + height) - 64) < 0.01 and math.abs(left + width - (wide - 18)) < 0.01, true)
    Minimap.IsVisible, ns.rectOf, ZGV.Frame.IsVisible = vis, rectOf, nil
end
ours.frame_anchor[4] = 77 tick(6)
is("your own change stays", ours.frame_anchor[4], 77)
ns.fitOthers(true) is("until you reset it", ours.frame_anchor[4], -315)
is("the game's quests are gone", ObjectiveTrackerFrame.shown ~= false and ObjectiveTrackerFrame.alpha ~= 0, false)
W.combat = true ZGV.Frame.shown = false tick(1)
is("back in a fight", ObjectiveTrackerFrame.alpha, 1)
W.combat = false tick(1) is("and all of it after", ObjectiveTrackerFrame.shown ~= false, true)
ZGV.Frame.shown = true
local inside = IsInInstance
IsInInstance = function() return true, "pvp" end tick(1) is("no guide in battlegrounds", master.shown, false) is("no arrow", ZGV.Pointer.ArrowFrameCtrl.alpha, 0)
IsInInstance = inside tick(1) is("the guide is back", master.shown, true)
local plank = frame() ZGV.ActionBar = {Frame = plank, SavePosition = function() end}
for _, kind in ipairs({"party", "raid"}) do
    IsInInstance = function() return true, kind end tick(1) is("no guide in a " .. kind, master.shown, false) is("no arrow in a " .. kind, ZGV.Pointer.ArrowFrameCtrl.alpha, 0)
    plank:Show() is("no buttons, though Zygor shows them", visible(plank), false)
    ns.db.othersDungeons = false tick(1) is("unless you want it", master.shown, true) ns.db.othersDungeons = true tick(1)
    IsInInstance = inside tick(1) is("back outside", master.shown and ZGV.Pointer.ArrowFrameCtrl.alpha, 1) is("and the buttons", visible(plank), true)
end
if W.forever then
local loader = BigWigsLoader BigWigsLoader = nil bars["Slide UI"].normalPosition[3] = 9
ns.fitOthers(true) BigWigsLoader = loader loader.db:SetProfile("Default") tick(6)
is("the one that was off follows", loader.db:GetCurrentProfile() .. bars["Slide UI"].normalPosition[3], "Slide UI-460")
bars["Slide UI"].normalPosition[3] = 9 tick(6) is("only once", bars["Slide UI"].normalPosition[3], 9)
end
ns.freeOthers() is("back to yours", ZGV.db:GetCurrentProfile() .. BigWigsLoader.db:GetCurrentProfile(), "MerlDefault")
local function trade() for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and debug.getinfo(call).source:find("/Everyday.lua") and debug.getinfo(call).nparams == 0 then call(o, "MERCHANT_SHOW") end end end
W.loot = {} W.junked, W.repaired, W.repair = nil, nil, 500
GetMoney = function() return 100 end GetMoneyString = tostring
W.bags = {[0] = {size = 2, [1] = {id = 1, name = "Tooth", quality = 0, count = 3}, [2] = {id = 2, name = "Bread", quality = 1}}}
trade() is("junk is sold", W.junked, 1) is("too expensive", W.repaired, nil)
GetMoney = function() return 1000 end trade() is("repaired", W.repaired, 500)
local alone = {} C_Container.UseContainerItem = function(b, s) alone[#alone + 1] = b .. "_" .. s end
W.junked = nil W.bags = {[0] = {size = 2, [1] = {id = 1, name = "Tooth", quality = 0}, [2] = {id = 2, name = "Old hat", quality = 0, set = true}}, [1] = {size = 1, [1] = {id = 3, name = "Bone", quality = 0}}}
trade() is("what a gear set needs is not junk", W.junked == nil and table.concat(alone, " "), "0_1 1_1")
alone, W.spared = {}, 1 trade() is("nor is what the bag keeps", table.concat(alone, " "), "0_1") W.spared = nil
W.junked = nil W.bags = {} trade() is("nothing to sell", W.junked, nil)
is("plates stay solid", W.cvars.nameplateMinAlpha, "1")

-- Loot is rolled for beside the action bars, however the game lines it up.
GroupLootContainer:ClearAllPoints() GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 60)
for _, one in ipairs({GroupLootContainer, AlertFrame}) do
    local x, y, wide = rect(one.pts.BOTTOM[1])
    is("loot is beside the bars", x > UIParent:GetWidth() / 2 + 246 and math.abs(y - ns.barsBottom()) < 1, true)
    is("and left of the damage meter", x + wide < UIParent:GetWidth() - 270, true)
end
do -- experience, honor and reputation have lines of their own; without those your honor stays away in a match
    local kinds, inside, on = StatusTrackingBarInfo, IsInInstance, ns.isOn
    StatusTrackingBarInfo = {BarsEnum = {Reputation = 1, Honor = 2, Experience = 4, HouseFavor = 5}}
    for _, lines in ipairs({true, false}) do
        ns.isOn = function(key) if key == "experience" then return lines end return on(key) end
        for place, match in pairs({pvp = true, arena = true, none = false, party = false}) do
            IsInInstance = function() return place ~= "none", place end
            is("honor is away: " .. place, ns.ownExperience({shownBarIndex = 2}), lines or match)
            is("a reputation in " .. place, ns.ownExperience({shownBarIndex = 1}), lines)
            is("your house in " .. place, ns.ownExperience({shownBarIndex = 5}), false)
            is("no bar at all in " .. place, ns.ownExperience({}), false)
        end
    end
    StatusTrackingBarInfo, IsInInstance, ns.isOn = kinds, inside, on
end
do -- a wide damage meter at the right: loot goes above it
    local meter = DamageMeterSessionWindow1
    local wide = frame() wide:SetSize(560, 150) wide:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 45)
    DamageMeterSessionWindow1 = wide
    local alpha = DamageMeter and DamageMeter.GetAlpha
    DamageMeter = DamageMeter or frame()
    GroupLootContainer:ClearAllPoints() GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 60)
    local _, low = rect(GroupLootContainer.pts.BOTTOM[1])
    is("loot is above a wide damage meter", low >= 45 + 150, true)
    DamageMeterSessionWindow1 = meter
    GroupLootContainer:ClearAllPoints() GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 60)
end
do
    local popup = frame() popup:SetSize(276, 96) AlertFrame:AddAlertFrame(popup)
    local _, y = rect(AlertFrame.pts.BOTTOM[1])
    is("four popups stay below the target", y + 4 * (96 + 10) * popup:GetScale() < 960 / 2 - 105 - 17, true)
end
do -- plates of friends
    local cvar, events = "nameplateShowFriendlyPlayers"
    for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and debug.getinfo(call).source:find("/Nameplates.lua") then events = o end end
    local function go(kind) IsInInstance = function() return kind ~= nil, kind or "none" end events.scripts.OnEvent(events, "PLAYER_ENTERING_WORLD") return W.cvars[cvar] end
    is("friends have signs", W.cvars[cvar], "1")
    is("not in dungeons", go("party"), "0") is("not in raids", go("raid"), "0") is("in battlegrounds", go("pvp"), "1") is("outside", go(), "1")
    W.cvars[cvar] = "0" events.scripts.OnEvent(events, "CVAR_UPDATE", cvar, "0")
    is("the game's key counts", ns.db.platesFriends, false) is("and stays", go(), "0")
    ns.db.platesFriends = true ns.updatePlates() is("on again", W.cvars[cvar], "1")
    ns.db.platesFriends = false ns.updatePlates() is("off is as before", W.cvars[cvar], "0")
    ns.db.platesFriends = true ns.updatePlates() IsInInstance = inside
end

local keys for _, o in ipairs(allobjs) do if o.scripts.OnKeyDown and debug.getinfo(o.scripts.OnKeyDown).source:find("/Talk.lua") then keys = o end end
local passed
keys.SetPropagateKeyboardInput = function(_, on) passed = on end
local function key(k) said, pressed = nil, nil keys.scripts.OnKeyDown(keys, k) return said or pressed end
is("no keys without a window", keys.shown, false)
list = {{buttonType = 5, index = 1, info = {questID = 11}}, {buttonType = 4, index = 2, info = {questID = 12}}, {buttonType = 3, index = 3, info = {orderIndex = 0}}}
gossip:Show()
is("keys with a window", keys.shown, true)
is("one", key("1"), "take 11") is("kept", passed, false) is("two", key("NUMPAD2"), "give 12") is("three", key("3"), "option 0") is("space", key("SPACE"), "take 11")
is("four", key("4"), nil) is("goes to the game", passed, true) is("W", key("W"), nil) is("walks", passed, true)
W.modified = true is("with shift", key("1"), nil) W.modified = nil W.typing = {} is("while typing", key("1"), nil) W.typing = nil
W.combat = true is("in a fight", key("1"), nil) W.combat = false
gossip:Hide() is("closed", keys.shown, false)
quest:Show() detail.shown = true is("accept", key("SPACE"), "accept") detail.shown = false
QuestFrameCompleteButton.parent.shown = true is("go on", key("1"), "go on") QuestFrameCompleteButton.off = true is("not yet", key("1"), nil) QuestFrameCompleteButton.parent.shown = false
reward.shown = true is("complete", key("1"), "complete") choices = 2 is("choose", key("2"), "second") is("then space", key("SPACE"), "complete") reward.shown = false
local function named() local all = {} for one in pairs(pool) do all[#all + 1] = one:GetText() end table.sort(all) return table.concat(all, ", ") end
quest:Show() greet:Show() greet.scripts.OnShow(greet)
is("a number before each quest", named(), "1.  Rocket Car Parts, 2.  Wharfmaster Dizzywig")
QuestFrameGreetingPanel_OnShow() is("still there after a change in the log", named(), "1.  Rocket Car Parts, 2.  Wharfmaster Dizzywig")
is("the second quest", key("2"), "Wharfmaster Dizzywig")
greet:Hide() quest:Hide()
-- What goes by itself: the only answer, quests, films and the word before something is deleted.
do
    local kept = {after = C_Timer.After, clock = GetTime, inst = IsInInstance, info = C_Item.GetItemInfoInstant}
    local clock, options, active, open, place, needs, items = 100, {}, {}, {}, "none", {money = 0, coins = 0}, {}
    GetTime = function() return clock end
    C_Timer.After = function(_, run) run() end
    IsInInstance = function() return place ~= "none", place end
    Enum.GossipOptionStatus = {Available = 0, Unavailable = 1}
    Enum.ItemClass = Enum.ItemClass or {} Enum.ItemClass.Questitem = 12
    C_GossipInfo.GetOptions = function() return options end
    C_GossipInfo.GetActiveQuests, C_GossipInfo.GetAvailableQuests = function() return active end, function() return open end
    C_GossipInfo.GetNumActiveQuests, C_GossipInfo.GetNumAvailableQuests = function() return #active end, function() return #open end
    C_GossipInfo.ForceGossip = function() return false end
    GetQuestMoneyToGet, GetNumQuestCurrencies, GetNumQuestItems = function() return needs.money end, function() return needs.coins end, function() return #items end
    GetQuestItemInfo = function(_, i) return "it", 1, 1, 1, true, items[i] end
    C_Item.GetItemInfoInstant = function(item) return item, "", "", "", 1, item end -- the number of an item is its class here
    local function listens(file, name) -- the frame whose events reach that function or table
        for _, o in ipairs(allobjs) do
            local run = o.scripts.OnEvent
            for i = 1, run and debug.getinfo(run).source:find(file, 1, true) and 60 or 0 do
                if debug.getupvalue(run, i) == name then return o end
            end
        end
    end
    local talk, watch = listens("/Talk.lua", "QUESTS"), listens("/Everyday.lua", "noFilm")
    local function event(name) clock, said, pressed = clock + 5, nil, nil talk.scripts.OnEvent(talk, name) return said or pressed end
    local one = {gossipOptionID = 7, name = "Go on", status = 0, orderIndex = 0}
    options = {one} is("the only answer", event("GOSSIP_SHOW"), "option 0")
    talk.scripts.OnEvent(talk, "GOSSIP_SHOW") said = nil talk.scripts.OnEvent(talk, "GOSSIP_SHOW") is("not round and round", said, nil)
    W.modified = true is("not with Shift", event("GOSSIP_SHOW"), nil) W.modified = nil
    place = "raid" is("not in a raid", event("GOSSIP_SHOW"), nil) place = "none"
    one.selectOptionWhenOnlyOption = true is("not what the game does itself", event("GOSSIP_SHOW"), nil) one.selectOptionWhenOnlyOption = nil
    one.status = 1 is("not what is locked", event("GOSSIP_SHOW"), nil) one.status = 0
    options = {one, {gossipOptionID = 8, name = "No", status = 0, orderIndex = 1}} is("two answers are yours", event("GOSSIP_SHOW"), nil)
    options, open = {one}, {{questID = 5}} is("a quest is not passed over", event("GOSSIP_SHOW"), nil)
    ns.db.everydayTalk = false open = {} is("switched off", event("GOSSIP_SHOW"), nil) ns.db.everydayTalk = true
    quest:Show() detail.shown = true is("quests are yours at first", event("QUEST_DETAIL"), nil)
    ns.db.everydayQuests = true is("accepts", event("QUEST_DETAIL"), "accept") detail.shown = false
    active, open = {{questID = 3}, {questID = 4, isComplete = true}}, {{questID = 5}}
    is("hands in what is done", event("GOSSIP_SHOW"), "give 4") active = {{questID = 3}} is("then takes the next", event("GOSSIP_SHOW"), "take 5")
    open = {{questID = 6, isIgnored = true}} is("not an ignored one", event("GOSSIP_SHOW"), nil) active, open, options = {}, {}, {}
    QuestFrameCompleteButton.off, QuestFrameCompleteButton.parent.shown = nil, true
    items = {12, 12} is("what was gathered for it", event("QUEST_PROGRESS"), "go on") items = {12, 7} is("nothing else of yours", event("QUEST_PROGRESS"), nil) items = {}
    needs.money = 5 is("no gold", event("QUEST_PROGRESS"), nil) needs.money, needs.coins = 0, 1 is("no currency", event("QUEST_PROGRESS"), nil) needs.coins = 0
    QuestFrameCompleteButton.parent.shown, reward.shown = false, true
    choices = 1 is("one reward", event("QUEST_COMPLETE"), "complete") choices = 2 is("you choose", event("QUEST_COMPLETE"), nil) choices = 0
    reward.shown = false quest:Hide()

    local ends, tick, visible, shift = 0, C_Timer.NewTicker, StaticPopup_Visible, IsShiftKeyDown
    C_Timer.NewTicker = function(_, run, times) local on = {Cancel = function(it) it.off = true end} for _ = 1, times do if not on.off then run(on) end end return on end
    MovieFrame = {shown = true, IsShown = function(it) return it.shown end, FinishMovie = function(it) it.shown, ends = false, ends + 1 end}
    local function film() MovieFrame.shown, ends = true, 0 watch.scripts.OnEvent(watch, "PLAY_MOVIE", 1) return ends end
    is("films are shown at first", film(), 0) ns.db.everydayFilms = true is("a film ends, once", film(), 1)
    IsShiftKeyDown = function() return true end is("Shift watches it", film(), 0) IsShiftKeyDown = shift ns.db.everydayFilms = false
    MovieFrame = nil C_Timer.NewTicker = tick
    local box = {text = "", SetText = function(it, text) it.text = text end, ClearFocus = function(it) it.free = true end}
    DELETE_ITEM_CONFIRM_STRING = "DELETE"
    StaticPopup_Visible = function(which) if which == "DELETE_GOOD_ITEM" then return which, {GetEditBox = function() return box end} end end
    ns.db.everydayDelete = false watch.scripts.OnEvent(watch, "DELETE_ITEM_CONFIRM") is("you type it", box.text, "")
    ns.db.everydayDelete = true watch.scripts.OnEvent(watch, "DELETE_ITEM_CONFIRM") is("it is there", box.text, "DELETE") is("Enter doesn't press it", box.free, true)
    StaticPopup_Visible = visible
    W.cvars.ffxGlow = "1" ns.db.everydayCalm = true ns.frameGroups.everyday.update() is("no glow", W.cvars.ffxGlow, "0")
    ns.db.everydayCalm = false ns.frameGroups.everyday.update() is("as it was", W.cvars.ffxGlow, "1")
    ns.db.everydayQuests = false
    C_Timer.After, GetTime, IsInInstance, C_Item.GetItemInfoInstant = kept.after, kept.clock, kept.inst, kept.info
end
keys.scripts.OnEvent(keys, "PLAYER_REGEN_DISABLED") is("a fight begins", keys.shown, false) is("and all keys are free", passed, true)
print(bad == 0 and "ok world" or bad .. " wrong")
