-- Who else has it: item and currency tooltips say how many each of your characters has. Every character writes down its own
-- things while it plays, its bank when that is open, so each has to log in once. Currencies the game can move between
-- characters it knows for all of them.
local _, ns = ...
local readable = ns.readable
local MOST, LAST_CURRENCY = 8, 4500
local me -- what is kept about this character
local dirty, bankOpen = false, false

local function plainName(name, realm)
    return name .. "-" .. realm:gsub("[%s%-']", "")
end

-- What is kept beside the settings, for all characters: chars, warband, and the prices of Auction.lua.
function ns.stock()
    SlideUIStock = SlideUIStock or {}
    SlideUIStock.chars = SlideUIStock.chars or {}
    SlideUIStock.warband = SlideUIStock.warband or {}
    SlideUIStock.prices = SlideUIStock.prices or {}
    return SlideUIStock
end

local function add(list, id, count)
    if id and count then
        list[id] = (list[id] or 0) + count
    end
end

local function countIn(bags)
    local list = {}
    for _, bag in ipairs(bags) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                add(list, readable(info.itemID), readable(info.stackCount))
            end
        end
    end
    return list
end

-- A bank that is already closed has no slots any more.
local function canRead(bags)
    return bags[1] ~= nil and C_Container.GetContainerNumSlots(bags[1]) > 0
end

local function write()
    dirty = false
    me.bags = countIn(ns.ownBags())
    for slot = 1, 30 do
        add(me.bags, readable(GetInventoryItemID("player", slot)), 1)
    end
    if bankOpen then
        local bank, warband = ns.bankBags(Enum.BankType.Character), ns.bankBags(Enum.BankType.Account)
        if canRead(bank) then
            me.bank = countIn(bank)
        end
        if canRead(warband) then
            ns.stock().warband = countIn(warband)
        end
    end
end

-- In fights and arenas nothing is counted.
local function writeChanges()
    if dirty and not InCombatLockdown() and select(2, IsInInstance()) ~= "arena" then
        write()
    end
end

-- Many changes come at once.
local waiting = false
local function later()
    dirty = true
    if waiting then
        return
    end
    waiting = true
    C_Timer.After(1, function()
        waiting = false
        writeChanges()
    end)
end

local function writeCurrency(id)
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    if not info or info.isAccountWide then
        me.money[id] = nil
        return
    end
    local count = readable(info.quantity)
    if count then
        me.money[id] = count > 0 and count or nil
    end
end

local function nameOf(char)
    local name = char.surname and char.name .. " " .. char.surname or char.realm == GetRealmName() and char.name or char.name .. "-" .. char.realm
    local color = char.class and C_ClassColor.GetClassColor(char.class)
    local icon = char.class and CreateAtlasMarkup("classicon-" .. char.class:lower(), 14, 14) or ns.signText("party", 14)
    return icon .. "  " .. (color and color:WrapTextInColorCode(name) or name)
end

-- lines: {name, count, note}. This character only counts if something of it lies elsewhere or someone else has it too.
local function show(tooltip, lines, say, most)
    say, most = say or BreakUpLargeNumbers, most or MOST
    table.sort(lines, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.name < b.name
    end)
    local soft, text, total = ns.COLORS.soft, ns.COLORS.text, 0
    if #lines > 0 then
        tooltip:AddLine(" ")
    end
    for i, line in ipairs(lines) do
        total = total + line.count
        if i <= most then
            tooltip:AddDoubleLine(line.name .. (line.note or ""), say(line.count), soft[1], soft[2], soft[3], text[1], text[2], text[3])
        end
    end
    if #lines > 1 then
        tooltip:AddDoubleLine(#lines > most and ("Total, with %d more"):format(#lines - most) or "Total", say(total),
            soft[1], soft[2], soft[3], text[1], text[2], text[3])
    end
end

local function mayWrite(tooltip)
    return (tooltip == GameTooltip or tooltip == ItemRefTooltip) and tooltip:CanBeAccessedInContext()
end

function ns.ownersOf(id)
    local lines, elsewhere = {}, false
    for _, char in pairs(ns.stock().chars) do
        local carried, banked = char.bags[id] or 0, char.bank[id] or 0
        if carried + banked > 0 then
            lines[#lines + 1] = {name = nameOf(char), count = carried + banked, note = banked > 0 and ("  (%d in bank)"):format(banked) or nil}
            elsewhere = elsewhere or char ~= me or banked > 0
        end
    end
    local shared = ns.stock().warband[id]
    if shared then
        lines[#lines + 1], elsewhere = {name = ns.signText("warband", 14) .. "  Warband bank", count = shared}, true
    end
    return elsewhere and lines or {}
end

function ns.holdersOf(id)
    local counts, lines, elsewhere = {}, {}, false
    for key, char in pairs(ns.stock().chars) do
        counts[key] = {char = char, count = char.money[id] or 0}
    end
    for _, info in ipairs(C_CurrencyInfo.FetchCurrencyDataFromAccountCharacters(id) or {}) do
        local name, realm = info.fullCharacterName:match(ns.forever and "^([^%s%-]+)[%s%-]+(.+)$" or "^([^%-]+)%-(.+)$")
        name, realm = name or info.characterName, realm or GetRealmName()
        local key = plainName(name, realm)
        counts[key] = counts[key] or {char = {name = name, realm = realm, surname = ns.forever and realm ~= "" and realm or nil}}
        if counts[key].char ~= me then
            counts[key].count = info.quantity
        end
    end
    for _, entry in pairs(counts) do
        if entry.count > 0 then
            lines[#lines + 1] = {name = nameOf(entry.char), count = entry.count}
            elsewhere = elsewhere or entry.char ~= me
        end
    end
    return elsewhere and lines or {}
end

local function identify()
    local name, realm = UnitFullName("player")
    local key = plainName(name, realm or GetRealmName())
    local chars = ns.stock().chars
    me = chars[key] or {}
    chars[key] = me
    me.name, me.realm, me.class = name, GetRealmName(), UnitClassBase("player")
    if ns.forever then
        me.surname = realm
        for one, char in pairs(chars) do -- written down without it until 25 December
            char.surname = char.surname or one:match("%-(.+)$")
        end
    end
    me.bags, me.bank, me.money = me.bags or {}, me.bank or {}, me.money or {}
end

-- The gold is written down even while this module is off: the bags show it.
local purse = CreateFrame("Frame")
purse:RegisterEvent("PLAYER_ENTERING_WORLD")
purse:RegisterEvent("PLAYER_MONEY")
purse:SetScript("OnEvent", function()
    identify()
    me.gold = readable(GetMoney()) or me.gold
end)

local function coins(amount)
    return GetMoneyString(amount >= 10000 and amount - amount % 10000 or amount, true)
end

function ns.showGold(owner)
    local lines, unseen = {}, 0
    for _, char in pairs(ns.stock().chars) do
        if char.gold then
            lines[#lines + 1] = {name = nameOf(char), count = char.gold}
        else
            unseen = unseen + 1
        end
    end
    local shared = C_Bank and C_Bank.FetchDepositedMoney and readable(C_Bank.FetchDepositedMoney(Enum.BankType.Account)) or 0
    if shared > 0 then
        lines[#lines + 1] = {name = ns.signText("warband", 14) .. "  Warband bank", count = shared}
    end
    GameTooltip:SetOwner(owner, "ANCHOR_TOPRIGHT", 0, 6)
    GameTooltip:SetText("Gold of all characters", unpack(ns.COLORS.text))
    show(GameTooltip, lines, coins, 20)
    if unseen > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(unseen == 1 and "1 more character: log in with it once." or unseen .. " more characters: log in with each once.", unpack(ns.COLORS.soft))
    end
    GameTooltip:Show()
end

local function start()
    identify()
    ns.onItemTip(2, function(tooltip, data)
        local id = readable(data.id)
        if id and mayWrite(tooltip) then
            show(tooltip, ns.ownersOf(id))
        end
    end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Currency, function(tooltip, data)
        local id = readable(data.id)
        if id and mayWrite(tooltip) then
            show(tooltip, ns.holdersOf(id))
        end
    end)
    local events = CreateFrame("Frame")
    for _, event in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_REGEN_ENABLED",
            "PLAYER_ENTERING_WORLD", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "CURRENCY_DISPLAY_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, id)
        if event == "CURRENCY_DISPLAY_UPDATE" then
            if readable(id) then
                writeCurrency(id)
            end
            return
        elseif event == "BANKFRAME_CLOSED" then
            writeChanges() -- what was put in a moment ago is only counted while the bank is open
            bankOpen = false
            return
        elseif event == "BANKFRAME_OPENED" then
            bankOpen = true
        elseif event == "PLAYER_REGEN_ENABLED" and not dirty then
            return
        end
        later()
    end)
    C_Timer.After(3, function()
        C_CurrencyInfo.RequestCurrencyDataForAccountCharacters()
        for id = 1, LAST_CURRENCY do
            writeCurrency(id)
        end
    end)
end

local function page(on)
    local kit = ns.kit
    kit.tell(on, "Log in with each character once and open its bank once. Then its items and currencies are listed.")
    local forget = kit.row(on, "Forget all characters", "Clears the list. Characters return when you log in with them.")
    kit.button(forget, "Forget", 68, 26, function(button)
        wipe(ns.stock().chars)
        wipe(ns.stock().warband)
        if me then
            ns.stock().chars[plainName(me.name, me.surname or me.realm)] = me
        end
        ns.finish(button)
    end):SetPoint("RIGHT")
end

ns.module({key = "owned", name = "Your characters", label = "Show who has it", text = "Which of your characters own an item or currency.", default = false, start = start, page = page})
