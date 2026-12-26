-- The best players' gear and talents next to one's own.
local failed = false
local function is(name, got, want)
    if got ~= want then failed = true end
    print((got == want and "ok\t" or "FAIL\t") .. name .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
UIWidgetTopCenterContainerFrame.widgetFrames = {}
GAMEWINDOW()
C_SpecializationInfo.GetSpecialization = function() return 1 end
C_SpecializationInfo.GetSpecializationInfo = function() return 253, "Beast Mastery", "", 1, "DAMAGER" end
local function rows(...) return {...} end
SlideBuilds = {[253] = {["2v2"] = {players = 50, rating = {2400, 2900}, at = 1798200000,
    gear = {Head = rows({101, "Set Helm", 50}), Shoulders = rows({103, "Set Shoulders", 45}, {203, "Loose Shoulders", 5}), Chest = rows({105, "Set Chest", 48}), Hands = rows({210, "Loose Gloves", 26}, {110, "Set Gloves", 22}),
        Legs = rows({107, "Set Legs", 38}), Neck = rows({302, "Good Neck", 39, "item:302::501"}, {303, "Old Neck", 10}), Rings = rows({311, "Good Ring", 89}, {312, "Other Ring", 9}), Trinkets = rows({313, "Insignia", 49}, {314, "Medallion", 48})},
    enchants = {Head = rows({name = "Big Hex", count = 47, ids = {8001}, item = 9101}, {name = "Small Hex", count = 1, ids = {8002}, item = 9102}), Legs = rows({name = "Armor Kit", count = 49, ids = {8010, 8011}, item = 9110}),
        Rings = rows({name = "Mastery", count = 85, ids = {8020}, item = 9120}), Hands = rows({name = "Rare", count = 6, ids = {8030}, item = 9130})},
    gems = rows({501, "Main Gem", 200}, {502, "Unique Gem", 49}, {503, "Rare Gem", 4}),
    builds = {{tree = "Pack Leader", count = 34, of = 35, code = "C0PAxyz", pvp = {{1, "Survival Tactics", 100}, {2, "Scatter Shot", 76}}, nodes = {[1] = {11, 96, 12, 4}, [2] = {21, 60}, [3] = {31, 30}, [5] = {51, 100}}}}}}}
local sets = {[101] = 7, [103] = 7, [105] = 7, [110] = 7, [107] = 7}
local loaded = true
C_Item.GetItemInfo = function(id) if loaded then return "Item " .. id, nil, 4, 1, 1, "", "", 1, "", 1, 1, 1, 1, 1, 1, sets[id] end end
C_Item.IsItemDataCachedByID = function() return loaded end
C_Item.GetItemNameByID = function(id) return "Item " .. id end
C_Item.GetItemCount = function(id) return id == 302 and 1 or 0 end
local worn = {}
GetInventoryItemLink = function(_, slot) return worn[slot] end
local function item(id, enchant, gems, bonus)
    gems = gems or {}
    return ("|cffa335ee|Hitem:%d:%s:%s:%s:::::80:253:::%s|h[x]|h|r"):format(id, enchant or "", gems[1] or "", gems[2] or "", bonus and "1:" .. bonus or "")
end
-- Sockets come from the tooltip, one line each.
local function sockets(slot, filled, empty)
    W.gear[slot] = {}
    for _ = 1, filled do table.insert(W.gear[slot], {type = 3, gemIcon = "gem", leftText = "x"}) end
    for _ = 1, empty do table.insert(W.gear[slot], {type = 3}) end
end
for slot in pairs(W.gear) do sockets(slot, 0, 0) end
SlideUISettings = {modules = {gear = true}}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

local function says()
    local l = {}
    for _, swap in ipairs(ns.gearSwaps()) do l[#l + 1] = swap.slot .. ":" .. swap.kind .. ":" .. swap.name .. (swap.share and "@" .. math.floor(swap.share * 100 + .5) or "") end
    return table.concat(l, " ")
end
is("nothing worn, nothing to say", says(), "")
worn[2] = item(303) is("the neck most wear", says(), "2:wear:Good Neck@78")
worn[2] = item(302) is("already worn", says(), "")
worn[2] = nil worn[11] = item(311, 8020) worn[12] = item(312, 8020) is("two of the same ring", says(), "12:wear:Good Ring@100")
worn[11], worn[12] = nil, nil worn[13] = item(313) worn[14] = item(999) is("the other trinket", says(), "14:wear:Medallion@96")
worn[13] = item(314) worn[14] = item(313) is("either way round", says(), "") worn[13], worn[14] = nil, nil
worn[7] = item(107) is("no enchantment", says(), "7:enchant:Armor Kit@98") worn[7] = item(107, 8011) is("another rank is fine", says(), "")
worn[7] = item(107, 8999) is("another one", says(), "7:enchant:Armor Kit@98") worn[7] = nil
worn[10] = item(210) is("a rare enchantment is no must", says(), "") worn[10] = nil
sockets(2, 1, 1) worn[2] = item(302, nil, {999}) is("an empty socket, and a gem nobody uses", says(), "2:gem:Unique Gem@98 2:gem:Main Gem@79")
worn[2] = item(302, nil, {502, 501}) sockets(2, 2, 0) is("gems as they should be", says(), "") worn[2] = nil
worn[1] = item(101, 8001) is("room for a socket", says(), "1:socket:Venomous Jeweler's Setting") worn[1] = item(101, 8001, nil, 13657) is("not on one from a dungeon", says(), "")
worn[1], worn[3], worn[5], worn[7], worn[10] = item(101, 8001, nil, 13657), item(103), item(105), item(107, 8010), item(110) is("five pieces: one may go", says(), "")
SlideBuilds[253]["2v2"].gear.Hands[1][3] = 46 is("once most do", says(), "10:wear:Loose Gloves@92")
worn[7] = item(777, 8010) is("four pieces stay, the fifth is not forced", says(), "")
worn[5] = item(778) is("the set comes first", says(), "5:wear:Set Chest@96") loaded = false is("waits for the game's data", says() ~= nil and W.asked ~= nil, true) loaded = true
ns.db.buildsBracket = "3v3" is("no numbers for this", says(), "") ns.db.buildsBracket = "2v2"

worn[2] = item(303)
CharacterFrame:Show() PaperDollItemsFrame.scripts.OnShow(PaperDollItemsFrame) tick(.4)
local function find(text) for _, o in ipairs(allobjs) do if o.kind == "text" and o.text == text and visible(o) then return o end end end
local tab for _, o in ipairs(allobjs) do if o.count and o.parent == PaperDollSidebarTabs then tab = o end end
is("closed at first", find("Good Neck"), nil) is("the tab counts", tab.count.text, "2") is("the others make room", (select(1, rect(PaperDollSidebarTab2))) < (select(1, rect(tab))), true)
tab.scripts.OnClick(tab) is("the game's list goes", visible(CharacterStatsPane), false) is("this tab is lit", tab.Hider.shown == false and PaperDollSidebarTab1.Hider.shown, true)
PaperDollFrame_SetSidebar(nil, 1) is("another tab, ours goes", find("Good Neck"), nil) is("and is dark", tab.Hider.shown, true) tab.scripts.OnClick(tab)
is("in the list", find("Good Neck") ~= nil and find("Neck, 78%") ~= nil, true)
is("when, with the name of the month", find(date("%d %b", 1798200000):gsub("^0", "") .. ", 50 players, 2400 to 2900 rating") ~= nil, true)
local shows GameTooltip.SetHyperlink = function(_, link) shows = link end GameTooltip.SetItemByID = function(_, id) shows = id end
for _, o in ipairs(allobjs) do if o.swap and o.swap.kind == "wear" and visible(o) then o.scripts.OnEnter(o) end end is("the finished item, not the plain one", shows, "item:302::501")
local sign = CharacterNeckSlot for _, o in ipairs(allobjs) do if o.kind == "Frame" and o.parent == CharacterNeckSlot and o.text and o.text.text then sign = o end end
is("its number on the slot", sign.text.text, "2") is("shown", visible(sign), true)

-- The game answers every question at once, also one about an item it has.
do local bf, request, cached, drawn = nil, C_Item.RequestLoadItemDataByID, C_Item.IsItemDataCachedByID, 0
for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and debug.getinfo(call).source:find("Builds.lua") then bf = function(...) call(o, ...) end end end
local swaps, have = ns.gearSwaps, {} ns.gearSwaps = function() drawn = drawn + 1 return swaps() end
C_Item.RequestLoadItemDataByID = function(id) have[id] = id ~= 243377 bf("ITEM_DATA_LOAD_RESULT", id, have[id]) end C_Item.IsItemDataCachedByID = function(id) return have[id] == true end
local neck = worn[2] worn[2] = item(303, 7948) CharacterFrame:Hide() CharacterFrame:Show() PaperDollItemsFrame.scripts.OnShow(PaperDollItemsFrame) tick(5) is("the list comes to rest", drawn <= 2, true)
worn[2], drawn = item(303, 7949), 0 PaperDollItemsFrame.scripts.OnShow(PaperDollItemsFrame) tick(5) is("also with an item the game can't load", drawn <= 2, true) drawn = 0 bf("ITEM_DATA_LOAD_RESULT", 12345, true) tick(1) is("what others ask for is not ours", drawn, 0) bf("BAG_UPDATE_DELAYED") tick(1) is("new things in the bags are", drawn, 1)
worn[2], ns.gearSwaps, C_Item.RequestLoadItemDataByID, C_Item.IsItemDataCachedByID = neck, swaps, request, cached PaperDollItemsFrame.scripts.OnShow(PaperDollItemsFrame) end

local build = SlideBuilds[253]["2v2"].builds[1]
local function talents(mine, hero)
    local found, count = ns.talentSwaps(build, mine, hero or {})
    local l = {}
    for node, swap in pairs(found) do l[#l + 1] = node .. (swap[2] and "+" or "-") .. swap[1] end
    table.sort(l)
    return count .. " " .. table.concat(l, " ")
end
is("same talents", talents({[1] = 11, [2] = 21, [5] = 51}), "0 ") is("one missing", talents({[1] = 11, [2] = 21}), "1 5+100")
is("the other side of a choice", talents({[1] = 12, [2] = 21, [5] = 51}), "1 1+96") is("few take it", talents({[1] = 11, [2] = 21, [3] = 31, [5] = 51}), "1 3-30")
is("nobody takes it", talents({[1] = 11, [2] = 21, [5] = 51, [9] = 91}), "1 9-0") is("of another hero tree", talents({[1] = 11, [2] = 21, [5] = 51, [9] = 91}, {[9] = true}), "0 ")

-- The talent window comes later, from an addon of its own.
local frame = CreateFrame("Frame", nil, UIParent) frame:SetSize(1612, 856) frame:SetPoint("CENTER") frame:Hide()
frame.SearchBox = CreateFrame("Frame", nil, frame) frame.SearchBox:SetSize(184, 30) frame.SearchBox:SetPoint("BOTTOMLEFT", 268, 20)
frame.IsInspecting = function() return false end
local nodes = {}
for i = 1, 9 do nodes[i] = CreateFrame("Button", nil, frame) nodes[i]:SetSize(44, 44) nodes[i]:SetPoint("TOPLEFT", 120 + i * 90, -240) end
frame.GetTalentButtonByNodeID = function(_, node) return nodes[node] end
frame.SetCommitCastBarActive = function() end C_SpecializationInfo = C_SpecializationInfo or {} C_SpecializationInfo.GetAllSelectedPvpTalentIDs = function() return {7} end GetPvpTalentInfoByID = function(id) return id, "Scatter Shot", 1, true, true, 213691, true end PlayerSpellsFrame = {TalentsFrame = frame}
C_ClassTalents = C_ClassTalents or {} C_ClassTalents.GetActiveConfigID = function() return 1 end
C_Traits.GetTreeNodes = function() return {1, 2, 3, 5, 8, 9} end
local mine = {[1] = 11, [2] = 21, [3] = 31, [8] = 81, [9] = 91}
C_Traits.GetNodeInfo = function(_, id) return {activeEntry = mine[id] and {entryID = mine[id]}, ranksPurchased = mine[id] and 1 or 0, subTreeID = id >= 8 and id or nil, subTreeActive = id == 9} end
C_Traits.GetEntryInfo = function(_, id) return {definitionID = id} end C_Traits.GetDefinitionInfo = function(id) return {spellID = id} end
C_Traits.GetSubTreeInfo = function() return {name = "Dark Ranger"} end
local copied, filled ns.copyText = function(text) copied = text end
local function control(key) return {SetText = function(_, text) filled = (filled or "") .. key .. text .. " " end} end
ClassTalentLoadoutImportDialog = {ShowDialog = function() filled = "" end, ImportControl = control("code:"), NameControl = control("name:")}
for _, o in ipairs(allobjs) do local call = o.scripts.OnEvent if call and debug.getinfo(call).source:find("Builds.lua") then call(o, "ADDON_LOADED") end end frame:Show()
local function press(label) for _, o in ipairs(allobjs) do if o.label and o.label.text == label and o.scripts.OnClick and visible(o) then o.scripts.OnClick(o) return true end end end
is("closed at first", find("Copy"), nil) is("opens", press("Top builds") and find("Copy") ~= nil, true)
is("how different", find("97%, 2 different") ~= nil, true) is("marks", find("+ 100%") ~= nil and find("- 30%") ~= nil and find("- 0%") == nil, true)
do local add, lines = GameTooltip.AddDoubleLine, {} GameTooltip.AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " " .. b end local info = GetPvpTalentInfoByID
GetPvpTalentInfoByID = function(id) return id, "", 1, true, true, id, true end GameTooltip:SetPvpTalent(2) is("how many have a PvP talent", lines[1], "2v2 76%") GameTooltip:SetPvpTalent(99) is("one nobody takes", lines[2], "2v2 hardly any") local n = #lines GameTooltip:SetPvpTalent(2, true) is("not on others", #lines, n) GetPvpTalentInfoByID, GameTooltip.AddDoubleLine = info, add end
press("Copy") is("the code", copied, "C0PAxyz") press("Import") is("the game's window, filled in", filled, "code:C0PAxyz name:2v2 Pack Leader ") is("out of the way of the game's window", find("Copy"), nil) press("Top builds") frame:SetCommitCastBarActive(true) is("and of its bar", find("Copy"), nil) press("Top builds")
ns.db.buildsBracket = "3v3" frame:Hide() frame:Show() is("no builds", find("No builds here yet.") ~= nil and find("+ 100%") == nil, true) ns.db.buildsBracket = "2v2"
frame.IsInspecting = function() return true end frame:Hide() frame:Show() is("not on others", find("Top builds"), nil) frame.IsInspecting = function() return false end
-- The game's windows: moved by the title, scaled at the corner.
frame:Hide() CharacterFrame.gname = "CharacterFrame" CharacterFrame.GetName = function() return "CharacterFrame" end UpdateUIPanelPositions(CharacterFrame) ShowUIPanel(CharacterFrame)
local strip, grip for _, o in ipairs(allobjs) do if o.parent == CharacterFrame then strip = o.scripts.OnDragStart and o or strip grip = o.scripts.OnMouseDown and o or grip end end
is("a title to pull and a corner", strip ~= nil and grip ~= nil, true)
local function top() local x, y, w, h = rect(CharacterFrame) return math.floor(x + .5) .. "," .. math.floor(y + h + .5) .. "," .. math.floor(w + .5) end
local home = top() is("stays where the game puts it", ns.saved.windows, nil)
strip.scripts.OnDragStart(strip) CharacterFrame.pts = {} CharacterFrame:SetPointBase("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 700) strip.scripts.OnDragStop(strip)
is("where it was let go", top(), "500,700,540") UpdateUIPanelPositions(CharacterFrame) is("the game can't take it back", top(), "500,700,540")
local cursor = GetCursorPosition GetCursorPosition = function() return (500 + 810) * UIParent:GetEffectiveScale(), 0 end
grip.scripts.OnMouseDown(grip, "LeftButton") grip.scripts.OnUpdate(grip) grip.scripts.OnMouseUp(grip) is("half as large again, the corner stays", top(), "500,700,810") is("no more pulling", grip.scripts.OnUpdate, nil)
GetCursorPosition = function() return 99999, 0 end grip.scripts.OnMouseDown(grip, "LeftButton") grip.scripts.OnUpdate(grip) grip.scripts.OnMouseUp(grip) is("not without end", CharacterFrame.scale, 1.8) GetCursorPosition = cursor
CharacterFrame:Hide() CharacterFrame.scale = 1 ShowUIPanel(CharacterFrame) is("as before at the next opening", CharacterFrame.scale, 1.8)
-- Ctrl and the wheel, with the mouse 100 to the right of the edge and 100 below the title.
do local wheel, ctrl for _, o in ipairs(allobjs) do local f = o.scripts.OnMouseWheel if f and debug.getinfo(f).source:find("Windows.lua") then wheel = o end end
local function fire(event) for _, o in ipairs(allobjs) do local f = o.scripts.OnEvent if f and debug.getinfo(f).source:find("Windows.lua") then pcall(f, o, event) end end end
local function drivers() ctrl = nil for _, o in ipairs(allobjs) do local f = o.scripts.OnUpdate if f and o.scripts.OnEvent and debug.getinfo(f).source:find("Windows.lua") then ctrl = o end end return ctrl end
local left, high = rect(CharacterFrame) local function edges() local x, y, w, h = rect(CharacterFrame) return math.floor(x + .5), math.floor(y + h + .5) end left, high = edges()
W.over = CharacterFrame fire("MODIFIER_STATE_CHANGED") is("without Ctrl the wheel is the window's own", wheel.shown or drivers() ~= nil, false) W.ctrl = true fire("MODIFIER_STATE_CHANGED") drivers().scripts.OnUpdate(ctrl) is("with Ctrl it is ours", wheel.shown, true)
local scale, cursor = CharacterFrame.scale, GetCursorPosition GetCursorPosition = function() local s = UIParent:GetEffectiveScale() return (left + 100) * s, (high - 100) * s end
wheel.scripts.OnMouseWheel(wheel, -1) is("a step smaller", math.abs(CharacterFrame.scale - scale + .05) < 1e-6, true) local x, y = edges() is("towards the mouse", x > left and y < high, true)
wheel.scripts.OnMouseWheel(wheel, 1) x, y = edges() is("and back where it was", math.abs(x - left) <= 1 and math.abs(y - high) <= 1 and math.abs(CharacterFrame.scale - scale) < 1e-6, true)
for _ = 1, 60 do wheel.scripts.OnMouseWheel(wheel, -1) end is("not smaller than half", CharacterFrame.scale, .5) GetCursorPosition = cursor
W.ctrl = nil ctrl.scripts.OnUpdate(ctrl) is("let go", wheel.shown or drivers() ~= nil, false) W.over = nil end
local back for _, o in ipairs(allobjs) do if o.parent == strip and o.scripts.OnClick then back = o end end is("changed: an arrow to reset it", visible(back), true)
back.scripts.OnClick(back) is("the arrow puts it back", top(), home) is("and goes", back.shown, false) strip.scripts.OnDragStart(strip) CharacterFrame.pts = {} CharacterFrame:SetPointBase("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 700) strip.scripts.OnDragStop(strip) is("there again after a move", visible(back), true)
strip.scripts.OnMouseUp(strip, "RightButton") is("right-click: back", top(), home) is("nothing kept", ns.saved.windows.CharacterFrame, nil) frame:Show()
if os.getenv("BUILDS") then -- a picture with real numbers
    dofile(os.getenv("BUILDS")) frame:Hide() svg(os.getenv("SHOTS") .. "gear.svg", 1.3) CharacterFrame:Hide() CharacterFrame:Show() PaperDollItemsFrame.scripts.OnShow(PaperDollItemsFrame) tab.scripts.OnClick(tab) tick(.4) svg(os.getenv("SHOTS") .. "gear2.svg", 1.3)
    CharacterFrame:Hide() frame:Show() press("Top builds") svg(os.getenv("SHOTS") .. "talents.svg", 1.3)
end
os.exit(failed and 1 or 0)
