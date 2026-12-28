-- Professions in WoW Forever: the next step, and one item after the other.
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "professions " .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL professions " .. tostring(text)) end end
local said, errors = {}, {}
local cuisine, leather = {"Cooking", 1, 60, 75, 1, 0, 185}, {"Leatherworking", 2, 49, 75, 1, 0, 165}
W.professions = {cuisine, leather}
UnitLevel = function() return W.own or 9 end
W.known = {[13262] = true, [1804] = true}
C_Spell.GetSpellName = function(id) return ({[13262] = "Disenchant", [1804] = "Pick Lock"})[id] or "Spell " .. id end
local held = {}
local function put(slot, name, quality, class, level, more)
    held[slot] = {itemID = slot, itemName = name, quality = quality, class = class, level = level, iconFileID = 135000 + slot, stackCount = 1, more = more}
end
put(1, "Old Sword", 2, 2, 20) put(2, "Fine Robe", 3, 4, 25) put(3, "Linen", 1, 7, 5) put(4, "Boots of the Owl", 2, 4, 12)
put(5, "Guild Tabard", 2, 4, 1, "INVTYPE_TABARD") put(6, "Iron Lockbox", 2, 15, 25, "Locked") put(7, "Open Lockbox", 2, 15, 25) put(8, "Set Ring", 2, 4, 30)
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end
C_Container.GetContainerItemInfo = function(bag, slot) return bag == 0 and held[slot] or nil end
C_Item.GetItemInfo = function(id) local one = held[id] if one then return one.itemName, nil, one.quality, one.level, 1, "", "", 1, one.more or "", 1, 0, one.class end end
C_Item.GetItemInfoInstant = function(id) local one = held[id] if one then return id, "", "", one.more or "", 1, one.class, 0 end end
C_Item.GetItemGUID = function(at) return "Item-" .. tostring(at.slotIndex or at.slot or at[2]) end
ItemLocation = {CreateFromBagAndSlot = function(_, bag, slot) return {slot = slot} end}
C_Item.GetItemQualityColor = function(quality) if quality == 3 then return 0, 0.44, 0.87 end return 0.12, 1, 0 end
C_TooltipInfo.GetBagItem = function(_, slot) return {lines = {{leftText = held[slot].more or "x"}}} end
C_EquipmentSet.GetItemLocations = function() return {"ring"} end
EquipmentManager_GetLocationData = function() return {isBags = true, bag = 0, slot = 8} end
Enum.ItemQuality = {Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4}
Enum.ItemClass = setmetatable({Weapon = 2, Armor = 4}, {__index = Enum.ItemClass})
SPELL_FAILED_CANT_BE_DISENCHANTED = "Item cannot be disenchanted"
fire("PLAYER_LOGIN")
ns.tell = function(title, detail) said[#said + 1] = title .. " | " .. tostring(detail) end
local events
for _, one in ipairs(allobjs) do
    local act = one.scripts.OnEvent
    if act and not (one.events and one.events.UNIT_SPELLCAST_STOP) and debug.getinfo(act).source:find("Professions.lua", 1, true) then events = one end
end
local function send(...) events.scripts.OnEvent(events, ...) end
send("PLAYER_ENTERING_WORLD") send("SKILL_LINES_CHANGED")


is("said once", table.concat(said, ";"), "Cooking 60/75 | The next step waits at your trainer")
W.own, leather[3] = 10, 50
send("SKILL_LINES_CHANGED")
is("the other one later", said[2], "Leatherworking 50/75 | The next step waits at your trainer")
leather[3] = 75
send("SKILL_LINES_CHANGED") send("SKILL_LINES_CHANGED")
is("at its end, once", #said .. said[3], "3Leatherworking 75/75 | No more points until you learn the next step at your trainer")
cuisine[3], cuisine[4] = 130, 150
is("a book", ns.professions()[1].step, "in a book")
cuisine[3], cuisine[4], W.own = 225, 225, 30
is("too young for the quest", ns.professions()[1].step, nil)
W.own = 35
is("a quest", ns.professions()[1].step, "with a quest")
cuisine[3], cuisine[4] = 300, 300
is("all learned", ns.professions()[1].step, nil)

local go, window = SlideUITakeApart, SlideUIApart
local function rows()
    local list = {}
    for _, one in ipairs(allobjs) do
        if one.one and one.shown and one.note then list[#list + 1] = one end
    end
    return list
end
local function press(down) go.scripts.OnClick(go, "LeftButton", down) end
is("nothing before it was seen", go.attr and go.attr.type, nil)
press(true)
is("not while the key goes down", window.shown, false)
press(false)
is("the key opens it", window.shown, true)
local list = rows()
is("three of them", #list, 3)
window.alpha = 1
checkPicture("the window to take apart")
is("the lowest first", list[1].one.name, "Boots of the Owl")
is("what goes", go.attr["spell"] .. " " .. go.attr["target-slot"], "Disenchant 4")
if os.getenv("O") then
    ns.db.apartRare = true ns.saved.apartRare = true
    send("BAG_UPDATE_DELAYED")
    rows()[2].scripts.OnClick(rows()[2])
    for _, one in ipairs(allobjs) do if one.parent == UIParent and one ~= window then one.shown = false end end
    go.scripts.OnUpdate(go, 0.05)
    svg(os.getenv("O") .. "apart.svg", 2.4)
    return
end
list[1].scripts.OnClick(list[1])
is("kept: the next one", go.attr["target-slot"], 1)
is("kept ones last", rows()[3].note.text, "Kept")
rows()[3].scripts.OnClick(rows()[3])
is("no longer kept", go.attr["target-slot"], 4)
send("UI_ERROR_MESSAGE", 1, SPELL_FAILED_CANT_BE_DISENCHANTED)
is("refused by the game", go.attr["target-slot"], 1)
local function cast(event)
    for _, one in ipairs(allobjs) do
        local act = one.events and one.events.UNIT_SPELLCAST_STOP and one.scripts.OnEvent
        if act and debug.getinfo(act).source:find("Professions.lua", 1, true) then act(one, event, "player", "cast", 13262) end
    end
end
local tall = window.h
go.scripts.PreClick(go)
cast("UNIT_SPELLCAST_START")
is("no second press during the cast", go.attr["type"], nil)
is("says so", go.label.text, "Working")
cast("UNIT_SPELLCAST_STOP")
is("broken off: the same again", go.attr["target-slot"], 1)
go.scripts.PreClick(go)
cast("UNIT_SPELLCAST_START") cast("UNIT_SPELLCAST_SUCCEEDED")
is("done with, though still in the bags", go.attr["target-slot"], 6)
is("the button stays where it is", window.h, tall)
held[1] = nil
send("BAG_UPDATE_DELAYED")
is("then the lock", go.attr["spell"], "Pick Lock")
held[6] = nil
send("BAG_UPDATE_DELAYED")
is("nothing left", go.attr["type"], nil)
ns.saved.apartRare = true
send("BAG_UPDATE_DELAYED")
is("blue ones if you want", go.attr["target-slot"], 2)
send("PLAYER_REGEN_DISABLED")
is("gone in a fight", window.shown, false)
is("and without a target", go.attr["target-slot"], nil)
-- The head of the bag window: bags, search, sort, close. Disenchanting stands at the foot with its word.
do
    W.bags = {[0] = held}
    ns.setOn("bags", true)
    ns.startModules()
    ToggleAllBags()
    local bags = SlideUIBags
    is("the bags open", bags ~= nil and visible(bags), true)
    local folds, search, sorts, apart = {rect(bags.folds)}, {rect(bags.search)}, {rect(bags.sorts)}, {rect(bags.apart)}
    is("bags left of the search, sorting right of it", folds[1] < search[1] and search[1] < sorts[1], true)
    is("disenchanting with its word", visible(bags.apart) and bags.apart.label.text, "Disenchant")
    checkPicture("the bags of an enchanter")
    if os.getenv("PIC") then
        for _, one in ipairs(allobjs) do if one.parent == UIParent and one ~= bags.anchor then one.shown = false end end
        svg(os.getenv("PIC") .. "baghead.svg", 2)
    end
    ns.db.bagsColumns = 8
    ns.frameGroups.bags.update()
    bags.unfold(true)
    is("a narrow window has only the sign", bags.apart.label.text .. bags.apart:GetWidth(), "26")
    checkPicture("the narrow bags of an enchanter")
    if os.getenv("PIC") then
        svg(os.getenv("PIC") .. "baghead8.svg", 2)
    end
    W.known[13262] = nil
    ns.db.bagsColumns = 12
    ns.frameGroups.bags.update()
    is("a rogue picks locks", bags.apart.label.text, "Pick locks")
    W.known[1804] = nil
    ns.frameGroups.bags.update()
    is("and others have no button", bags.apart.shown, false)
end
