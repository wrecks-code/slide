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
is("a profile of its own", ZGV.db:GetCurrentProfile(), "Slide UI") is("yours as it was", profile.arrowskin .. profile.frame_anchor[4], "fancy5")
is("the arrow", ours.arrowskin, "Starlight") is("the guide", ours.frame_anchor[4], -315) is("drawn", drawn, 1)
is("see-through at once", ZGV.seen, "stealth-glass") is("it doesn't sell", ours.autosell, false)
is("BigWigs only in Forever", BigWigsLoader.db:GetCurrentProfile(), W.forever and "Slide UI" or "Default")
local bars = BigWigs3DB.namespaces.BigWigs_Plugins_Bars.profiles
is("the bars", (bars["Slide UI"] or {}).texture, W.forever and "Slide UI flat" or nil) is("not in yours", bars.Default.texture, "Mine")
do -- under the minimap
    local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
    local vis, rect, rectOf = Minimap.IsVisible, Minimap.GetRect, ns.rectOf
    local moved = 0
    local plank = frame() plank.snapped = true
    ZGV.ActionBar = {Frame = plank, SavePosition = function() moved = moved + 1 end}
    Minimap.IsVisible, ZGV.Frame.IsVisible = function() return true end, function() return true end
    ns.rectOf = function(f)
        if f == Minimap then return wide - 182, high - 182, 162, 162 end
        if f == ZGV.Frame then local at = ours.frame_anchor return wide + at[4] - 20, high / 2 + at[5] - 100, 300, 180 end
        return rectOf(f)
    end
    tick(6)
    local left, low, width, height = ns.rectOf(ZGV.Frame)
    is("guide ends where the minimap does", math.abs(left + width - (wide - 18)) < 0.01, true)
    is("room for its buttons under the map", math.abs(high - 182 - (low + height) - 64) < 0.01, true)
    is("they come along", moved, 1)
    local x = ours.frame_anchor[4] tick(6) is("placed once", ours.frame_anchor[4] == x and moved, 1)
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
keys.scripts.OnEvent(keys, "PLAYER_REGEN_DISABLED") is("a fight begins", keys.shown, false) is("and all keys are free", passed, true)
local fakes = {}
for b, name in ipairs({"MainActionBar", "MultiBarBottomLeft", "MultiBarRight"}) do
    fakes[name] = _G[name] or false _G[name] = frame()
    for i = 1, 12 do
        local key = (b == 1 and "ActionButton" or name .. "Button") .. i
        fakes[key] = _G[key] or false _G[key] = {action = b * 100 + i}
    end
end
local has, filled = C_ActionBar.HasAction, {[101] = true}
C_ActionBar.HasAction = function(slot) return filled[slot] == true end
ns.setOn("blocks", true)
is("a bar with a spell", ns.barEmpty("MainActionBar"), false) is("the empty one below shows too", ns.barEmpty("MultiBarBottomLeft"), false) is("and so does an empty block", ns.barEmpty("MultiBarRight"), false)
ns.setOn("blocks", false) is("without blocks each by itself", ns.barEmpty("MultiBarBottomLeft"), true)
C_ActionBar.HasAction = has for key, was in pairs(fakes) do _G[key] = was or nil end
print(bad == 0 and "ok world" or bad .. " wrong")
