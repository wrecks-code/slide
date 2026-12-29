-- Prices in the game's profession window, built here with the game's measurements, and the offer of a scan in the auction house.
local game = FOREVER and "Forever " or ""
local function is(what, got, want)
    print((got == want and "ok\t" or "FAIL\t") .. "recipes " .. game .. what .. (got == want and "" or ": " .. tostring(got) .. " ~= " .. tostring(want)))
end
geterrorhandler = function() return function(text) print("FAIL recipes " .. tostring(text)) end end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.setOn("auction", true) ns.startModules() tick(1)
local shots = os.getenv("SHOTS")
local function shot(name) if shots then svg(shots .. name .. ".svg", 2) end end

local clock = 1000000
local realTime = time
time = function(...) return ... and realTime(...) or clock end
local realm = GetRealmName():gsub("[%s-]", "")
SlideUIStock.prices = {}
local function book() for _, one in pairs(SlideUIStock.prices) do return one end end
ns.priceOf(1)
if not book() then SlideUIStock.prices[realm] = {list = {}} end
local list = book().list
book().at = clock - 2 * 3600

-- The window: Interface/AddOns/Blizzard_ProfessionsTemplates, the slots 180 (Forever 160) by 50, four below each other, then the next column.
Enum.CraftingReagentType = Enum.CraftingReagentType or {Basic = 1, Modifying = 0, Optional = 1, Finishing = 2}
local BASIC = Enum.CraftingReagentType.Basic
local WIDE = FOREVER and 160 or 180
local window = CreateFrame("Frame", nil, UIParent)
window:SetSize(FOREVER and 668 or 942, 590) window:SetPoint("CENTER")
local ground = window:CreateTexture(nil, "BACKGROUND") ground:SetAllPoints() ground:SetColorTexture(0.15, 0.12, 0.1)
window.CraftingPage = CreateFrame("Frame", nil, window) window.CraftingPage:SetAllPoints()
local form = CreateFrame("Frame", nil, window.CraftingPage)
form:SetPoint("TOPRIGHT", 0, -60) form:SetSize(FOREVER and 369 or 655, 485)
window.CraftingPage.SchematicForm = form
local function words(parent, font, wide)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    if wide then text:SetWidth(wide) text:SetWordWrap(true) end
    text:SetJustifyH("LEFT")
    return text
end
form.OutputIcon = CreateFrame("Frame", nil, form) form.OutputIcon:SetSize(50, 50) form.OutputIcon:SetPoint("TOPLEFT", 28, -33)
local art = form.OutputIcon:CreateTexture() art:SetAllPoints() art:SetColorTexture(0.4, 0.3, 0.6)
form.OutputText = words(form, "GameFontNormalLarge") form.OutputText:SetPoint("TOPLEFT", form.OutputIcon, "TOPRIGHT", 14, 0)
form.OutputSubText = words(form, "GameFontHighlight") form.OutputSubText:Hide()
form.RequiredTools = words(form, "GameFontHighlightSmall") form.RequiredTools:SetPoint("TOPLEFT", form.OutputText, "BOTTOMLEFT", 0, -4) form.RequiredTools:Hide()
form.Stars = CreateFrame("Frame", nil, form) form.Stars:Hide()
form.Details = CreateFrame("Frame", nil, form) form.Details:Hide()
local function container(title, to, x, y)
    local box = CreateFrame("Frame", nil, form)
    box:SetPoint("TOPLEFT", to, "BOTTOMLEFT", x, y) box:SetSize(180, 20)
    box.Label = words(box, "GameFontNormal") box.Label:SetPoint("TOPLEFT") box.Label:SetText(title) box.Label:SetTextColor(1, 0.82, 0)
    return box
end
form.Reagents = container("Reagents:", form.OutputIcon, 0, -57)
form.OptionalReagents = container("Optional Target:", form.Reagents, 0, -20)
form.FinishingReagents = container("Finishing:", form.Reagents, 0, -20) form.FinishingReagents:Hide()
local slots, recipes = {}, {}
function form:GetSlotsByReagentType(kind) return kind == BASIC and slots or nil end
function form:GetRecipeInfo() return self.recipe end
function form:UpdateOutputItem() end
function form:Init(recipe)
    self.recipe = recipe
    for _, slot in ipairs(slots) do slot:Hide() end
    local made = recipes[recipe.recipeID]
    self.OutputText:SetText(made.name) self.RequiredTools:SetText(made.tools or "") self.RequiredTools:SetShown(made.tools ~= nil)
    self.OptionalReagents:SetShown(made.target == true)
    slots = {}
    for i, one in ipairs(made.needs) do
        local slot = self.pool and self.pool[i]
        if not slot then
            slot = CreateFrame("Frame", nil, self.Reagents) slot:SetSize(WIDE, 50)
            slot.box = slot:CreateTexture() slot.box:SetSize(39, 39) slot.box:SetPoint("LEFT", 1, 0) slot.box:SetColorTexture(0.3, 0.45, 0.4)
            slot.Name = words(slot, "GameFontHighlight", 108) slot.Name:SetPoint("LEFT", 46, 0) slot.Name:SetTextColor(0.6, 0.6, 0.6)
            slot.Update = function() end
            slot.GetSlotIndex = function(own) return own.index end
            self.pool = self.pool or {} self.pool[i] = slot
        end
        slots[i], slot.index = slot, i
        slot:ClearAllPoints()
        slot:SetPoint("TOPLEFT", math.floor((i - 1) / 4) * (WIDE + 5), -20 - (i - 1) % 4 * 55)
        slot.Name:SetText(("0/%d %s"):format(one[2], one[3])) slot:Show()
    end
    self.Reagents:SetSize(#slots > 4 and 2 * WIDE + 5 or WIDE, 20 + math.min(4, #slots) * 55 - 5)
end
ProfessionsFrame = window
ProfessionsUtil.IsCraftingMinimized = function() return false end
ProfessionsUtil.GetRecipeSchematic = function(id)
    local made, all = recipes[id], {}
    for i, one in ipairs(made.needs) do all[i] = {required = true, quantityRequired = one[2], slotIndex = i, reagents = {{itemID = one[1]}}} end
    all[#all + 1] = {required = false, quantityRequired = 1, slotIndex = #all + 1, reagents = {{itemID = 1}}}
    return {reagentSlotSchematics = all, quantityMin = made.count or 1, quantityMax = made.count or 1}
end
C_TradeSkillUI.GetRecipeOutputItemData = function(id) return {itemID = recipes[id].makes, hyperlink = recipes[id].makes and "item:" .. recipes[id].makes} end
C_Item.GetItemInfoInstant = function(link) return tonumber(tostring(link):match("%d+")), "", "", "", 1, 1 end
C_Item.GetItemInfo = function(link) return "Thing", nil, 1, 1, 1, "", "", 20, "", 1, W.sells or 1, 1, 0, 0 end
GetMoneyString = function(copper) -- as wide as with coins
    local parts = {}
    for _, unit in ipairs({{10000, "g"}, {100, "s"}, {1, "c"}}) do
        local n = math.floor(copper / unit[1]) copper = copper % unit[1]
        if n > 0 then parts[#parts + 1] = n .. unit[2] end
    end
    return #parts > 0 and table.concat(parts, " ") or "0c"
end
list[1], list[2], list[3] = 16741, 9000, 5000
list[11], list[12], list[13], list[14], list[15], list[16], list[17] = 2250, 72000, 115000, 21000, 44000, 5000, 3420000
recipes[1] = {name = "Enchant Chest - Stats", tools = "Requires: Runed Truesilver Rod", target = true, needs = {{1, 1, "Large Radiant Shard"}, {2, 1, "Dream Dust"}, {3, 1, "Greater Nether Essence"}}}
recipes[2] = {name = "Robe of the Archmage", makes = 17, needs = {{11, 12, "Bolt of Runecloth"}, {12, 10, "Essence of Fire"}, {13, 10, "Essence of Air"}, {14, 10, "Essence of Earth"}, {15, 10, "Essence of Water"}, {16, 2, "Rune Thread"}}}
recipes[3] = {name = "Bolt of Linen", makes = 2, count = 2, needs = {{3, 5, "Linen Cloth"}}}
for _, frame in ipairs({window, form, form.Reagents, form.OptionalReagents, form.Details}) do
    frame.GetLeft = function(self) return (rect(self)) end
    frame.GetRight = function(self) local x, _, w = rect(self) return x + w end
    frame.GetBottom = function(self) return (select(2, rect(self))) end
    frame.GetTop = function(self) local _, y, _, h = rect(self) return y + h end
end
local priceOf = ns.priceOf
ns.priceOf = function(id) return list[id] end -- to the copper in both games
window:Show()
ns.watchRecipes()

-- What we drew: [text] = left edge, lower edge, width.
local function ours()
    local found = {}
    for _, o in ipairs(allobjs) do
        local page = o.kind == "text" and (o.parent.tags and o.parent or o.parent.words and o.parent.parent and o.parent.parent.tags and o.parent.parent)
        if page and visible(o) and (o.text or "") ~= "" then found[#found + 1] = o end
    end
    return found
end
local function plain(o) return (o.text:gsub("|T.-|t%s?", "$"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function find(text) for _, o in ipairs(ours()) do if plain(o) == text then return o end end return nil end
local function show(id) form:Init({recipeID = id, learned = true}) ns.updateCraft() end
local function overlap() -- the first two texts that run into each other, or into the edge of the window
    local texts = ours()
    for _, slot in ipairs(slots) do texts[#texts + 1] = slot.Name end
    for _, o in ipairs({form.OutputText, form.RequiredTools, form.OptionalReagents.Label, form.Reagents.Label}) do if visible(o) then texts[#texts + 1] = o end end
    local fx, fy, fw = rect(form)
    for i, a in ipairs(texts) do
        local ax, ay, aw, ah = rect(a)
        if a.GetStringHeight and a.GetStringHeight(a) < ah then local cut = (ah - a:GetStringHeight()) / 2 ay, ah = ay + cut, ah - 2 * cut end
        if ax < fx or ax + math.min(aw, a:GetStringWidth()) > fx + fw or ay < fy then return a.text .. " beyond the window" end
        for k = i + 1, #texts do
            local b = texts[k]
            local bx, by, bw, bh = rect(b)
            if b:GetStringHeight() < bh then local cut = (bh - b:GetStringHeight()) / 2 by, bh = by + cut, bh - 2 * cut end
            if ax + math.min(aw, a:GetStringWidth()) > bx + 0.5 and bx + math.min(bw, b:GetStringWidth()) > ax + 0.5 and ay + ah > by + 2 and by + bh > ay + 2 then return a.text .. " on " .. b.text end
        end
    end
end

show(1)
is("three materials", find("1g 67s 41c") ~= nil and find("90s") ~= nil and find("50s") ~= nil, true)
is("their sum", find("3g 7s 41c") ~= nil and find("All materials") ~= nil, true)
is("whose prices, and from when", find("Auction house, 2 h ago") ~= nil, true)
is("an enchantment is not sold", find("Profit"), nil)
is("nothing runs into anything", overlap(), nil)
local function right(o) local x, _, w = rect(o) return x + w end
is("the prices below each other", math.abs(right(find("90s")) - right(find("3g 7s 41c"))) <= 1, true)
is("the target makes room", select(2, rect(find("All materials"))) > select(2, rect(form.OptionalReagents)) + 20, true)
shot("recipe_enchant")
book().at = clock - 9 * 86400 show(1)
is("old ones say so", find("Auction house, 9 days old") ~= nil, true)
shot("recipe_old")
book().at = clock - 60 show(1) is("and new ones", find("Auction house, just now") ~= nil, true)
list[2] = nil show(1)
is("a price is missing", find("no price") ~= nil and find("1g 67s 41c") ~= nil, true) is("then no sum", find("All materials"), nil)
is("and the target back in its place", form.OptionalReagents.pts.TOPLEFT and form.OptionalReagents.pts.TOPLEFT[4], -20)
shot("recipe_missing") list[2] = 9000
show(2)
is("six: the price below the name", find("2g 70s") ~= nil and find("12 x 22s 50c") ~= nil, true)
is("sells for", find("Sells for 342g") ~= nil, true) is("after the cut", find("after the 5% fee") ~= nil and find("Profit") ~= nil, true)
is("nothing runs into anything with six", overlap(), nil)
shot("recipe_many")
show(1) is("one column again: the names back in the middle", slots[1].Name.pts.LEFT[5] or slots[1].Name.pts.LEFT[4], 0)
show(3)
is("one material: its price is the sum", find("All materials"), nil) is("two come out", find("Sells for 1g 80s  2 x 90s") ~= nil, true) is("less than it costs", find("Loss") ~= nil and find("79s") ~= nil, true)
is("nothing runs into anything with one", overlap(), nil)
shot("recipe_loss")
W.sells = 50000 show(3) is("the merchant pays more: no fee", find("Sells for $10g  2 x 5g") ~= nil and find("after the 5% fee") == nil and find("Profit") ~= nil, true) W.sells = nil
form.recipe = {recipeID = 1, learned = true, isRecraft = true} ns.updateCraft() is("not while something is made anew", #ours(), 0)
show(1) ns.saved.auctionCraft = false ns.updateCraft() is("switched off", #ours(), 0) is("nothing of ours is left", form.OptionalReagents.pts.TOPLEFT[4], -20) ns.saved.auctionCraft = true
local at = book().at book().at = nil show(1) is("no scan yet: the window as the game made it", #ours(), 0) book().at = at
form:SetHeight(440) show(2) is("no room below: no sum, the prices stay", tostring(find("All materials")) .. tostring(find("2g 70s") ~= nil), "niltrue") form:SetHeight(485)
window:Hide()
ns.priceOf = priceOf

-- The offer. Prices of nine days: the button lights up and says why.
local house = AUCTIONHOUSE()
local events for _, o in ipairs(allobjs) do local f = o.scripts.OnEvent if f and debug.getinfo(f).source:find("/Auction.lua") then events = o end end
local function open() events.scripts.OnEvent(events, "AUCTION_HOUSE_CLOSED") house:Show() events.scripts.OnEvent(events, "AUCTION_HOUSE_SHOW") tick(1) house:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy) end
local function button(text) for _, o in ipairs(allobjs) do if o.label and o.label.text == text and visible(o) then return o end end return nil end
local function box() local now = button("Scan now") return now and now.parent end
local function lit() local scan = button("Scan") return scan ~= nil and visible(scan.light) end
SlideUIStock.offered = nil
book().at = clock - 3600 open() is("fresh prices: no offer, no light", tostring(box()) .. tostring(lit()), "nilfalse")
book().at = clock - 9 * 86400 open() is("old ones: both", tostring(box() ~= nil) .. tostring(lit()), "truetrue")
is("it says how old", box().title.text, "Your prices are 9 days old")
shot("offer")
local close for _, o in ipairs(allobjs) do if o.parent == box() and o.sign and o.scripts.OnClick then close = o end end
close.scripts.OnClick(close) is("closed: the light stays", tostring(box()) .. tostring(lit()), "niltrue")
open() is("not again the same day", tostring(box()) .. tostring(lit()), "niltrue")
clock = clock + 25 * 3600 open() is("but the next", box() ~= nil, true)
C_AuctionHouse.SendBrowseQuery({}) is("your own search closes it", box(), nil)
clock = clock + 25 * 3600 open() local never = button("Don't show again") never.scripts.OnClick(never)
is("don't show again: gone, and the light stays", tostring(box()) .. tostring(lit()), "niltrue")
clock = clock + 25 * 3600 open() is("and never again", tostring(box()) .. tostring(lit()), "niltrue")
ns.saved.auctionOffer, book().at = true, nil open() is("no prices at all", box().title.text, "No auction prices yet")
shot("offer_first")
local always = box().always always.on = true always.GetChecked = function() return true end always.scripts.OnClick(always) is("the tick is kept", ns.db.auctionAlone, true)
W.browse = nil C_AuctionHouse.ReplicateItems = function() W.browse = true end
local now = button("Scan now") now.scripts.OnClick(now) is("scan now", W.browse ~= nil or button("Scan") == nil, true) is("while it reads: no offer, no light", tostring(box()) .. tostring(lit()), "nilfalse")
events.scripts.OnEvent(events, "AUCTION_HOUSE_CLOSED")
W.browse = nil open() tick(3) is("with the tick it starts by itself", tostring(box()) .. tostring(button("Scan")), "nilnil")
events.scripts.OnEvent(events, "AUCTION_HOUSE_CLOSED")
book().at = clock open() tick(3) is("not with fresh ones", button("Scan") ~= nil, true)
