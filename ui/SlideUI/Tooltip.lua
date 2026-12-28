-- The game's tooltips as a flat box: names in their class colour, spec and item level of players, a flat health bar.
-- In arenas names, classes and health are secret: they are only handed on. Sizes are secret too, so nothing measures one.
local _, ns = ...
local readable = ns.readable
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BOXES = {"GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
    "EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip", "BuffFrameTooltip"}
local KEEP, WAIT = 600, 0.3 -- seconds an item level is remembered; how long the mouse rests before asking for it
local known = {} -- [guid] = {level =, spec =, at =}
local AGAIN, tried = 5, {} -- the game redraws a tooltip often: [guid] = when it was last asked for
local waiting -- guid the mouse has to rest on before it is asked for
local asked -- guid of the player being inspected
local current -- guid of the player in the tooltip
local bar

local function flatten(tooltip)
    ns.tint(ns.glassBehind(tooltip, "tooltip").edge, ns.COLORS.edge, 0.6)
    for _, part in ipairs({"NineSlice", "TopOverlay", "BottomOverlay"}) do
        if tooltip[part] then
            tooltip[part]:SetAlpha(0) -- the game shows them again each time, but leaves the alpha alone
        end
    end
end

-- The health is a line along the lower edge.
local function flattenBar()
    local status = GameTooltipStatusBar
    ns.surface(status)
    local track = status:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.08)
    track:SetAllPoints()
    status:ClearAllPoints()
    status:SetPoint("BOTTOMLEFT", GameTooltip, 2, 2)
    status:SetPoint("BOTTOMRIGHT", GameTooltip, -2, 2)
    status:SetHeight(3)
    bar = {status = status, color = {0.72, 0.74, 0.78}}
    -- The game paints it green with every new value.
    status:HookScript("OnValueChanged", function()
        status:SetStatusBarColor(bar.color[1], bar.color[2], bar.color[3])
    end)
end

local function levelOf(unit, guid)
    if readable(UnitIsUnit(unit, "player")) then
        local _, level = GetAverageItemLevel()
        local index = not ns.forever and C_SpecializationInfo.GetSpecialization()
        return {level = level, spec = index and select(2, C_SpecializationInfo.GetSpecializationInfo(index)) or nil}
    end
    local info = known[guid]
    return info and GetTime() - info.at < KEEP and info or nil
end

-- The game's line with this word in it, below the name.
local function lineWith(word)
    for i = 2, 6 do
        local line = _G["GameTooltipTextLeft" .. i]
        local shown = line and readable(line:GetText())
        if type(shown) == "string" and shown:find(word, 1, true) then
            return line, shown
        end
    end
end

-- "Frost Mage" in the colour of the class, and nobody needs to read that a player is a player.
local PLAYER_WORD = " (" .. PLAYER .. ")"
local QUIET = {[FRIENDLY or 0] = true, [FACTION_HORDE or 1] = true, [FACTION_ALLIANCE or 2] = true}
local function dress(unit)
    local class = readable((UnitClass(unit)))
    local line = class and lineWith(class)
    if line then
        line:SetTextColor(bar.color[1], bar.color[2], bar.color[3])
    end
    local level, shown = lineWith(PLAYER_WORD)
    if level then
        level:SetText((shown:gsub(PLAYER_WORD:gsub("%p", "%%%0"), "")))
        level:SetTextColor(unpack(ns.COLORS.soft))
    end
    for i = 2, 8 do -- what matters least steps back
        local line = _G["GameTooltipTextLeft" .. i]
        if line and QUIET[readable(line:GetText()) or ""] then
            line:SetTextColor(unpack(ns.COLORS.soft))
        end
    end
end

local function addLevel(tooltip, info)
    local soft, text = ns.COLORS.soft, ns.COLORS.text
    if info.spec and not lineWith(info.spec) then
        tooltip:AddLine(info.spec, text[1], text[2], text[3])
    end
    tooltip:AddDoubleLine("Item level", ("%d"):format(info.level), soft[1], soft[2], soft[3], text[1], text[2], text[3])
end

-- The ratings of a player, with the signs of the queues. Those without a game are left out.
local function ratings()
    local list = {}
    local function add(sign, rating)
        rating = readable(rating)
        if rating and rating > 0 then
            list[#list + 1] = ns.signText(sign, 16) .. " " .. rating
        end
    end
    add("shuffle", C_PaperDollInfo.GetInspectRatedSoloShuffleData().rating)
    add("two", (GetInspectArenaData(1)))
    add("three", (GetInspectArenaData(2)))
    add("blitz", C_PaperDollInfo.GetInspectRatedBGBlitzData().rating)
    return #list > 0 and table.concat(list, "   ") or nil
end

local function addInfo(tooltip, info)
    if ns.db.tooltipLevel then
        addLevel(tooltip, info)
    end
    if info.ratings and ns.db.tooltipRating then
        tooltip:AddLine(info.ratings, 1, 1, 1)
    end
end

-- Which kind of crowd control a spell is: those of the same kind get shorter one after the other.
local function onSpell(tooltip, data)
    if not ns.db.tooltipReturns or not tooltip:CanBeAccessedInContext() then
        return
    end
    local spell = data.id
    if data.type == Enum.TooltipDataType.Macro then
        local line = data.lines and data.lines[1]
        spell = line and readable(line.tooltipType) == Enum.TooltipDataType.Spell and line.tooltipID or nil
    end
    local words = ns.returnWords(readable(spell) or 0)
    if words then
        tooltip:AddLine(ns.signText("control", 16) .. " Shares DR with " .. words, unpack(ns.COLORS.text))
    end
end

local function mayAsk(unit)
    return not InCombatLockdown() and not IsInInstance() and not (InspectFrame and InspectFrame:IsShown()) and CanInspect(unit)
end

local function ask(guid)
    if waiting == guid or GetTime() - (tried[guid] or -AGAIN) < AGAIN then
        return
    end
    waiting = guid
    C_Timer.After(WAIT, function()
        if waiting == guid then
            waiting = nil
        end
        if readable(UnitGUID("mouseover")) == guid and mayAsk("mouseover") then
            asked, tried[guid] = guid, GetTime()
            NotifyInspect("mouseover")
        end
    end)
end

-- The tooltip's own GetUnit tests the guid, which fails when it is secret. Then it is the unit under the mouse.
local function unitOf(data)
    local guid = readable(data.guid)
    if guid then
        return UnitTokenFromGUID(guid), guid
    end
    return issecretvalue(data.guid) and UnitExists("mouseover") and "mouseover" or nil
end

local function onUnit(tooltip, data)
    if tooltip ~= GameTooltip or not tooltip:CanBeAccessedInContext() then
        return
    end
    local unit, guid = unitOf(data)
    unit, current = readable(unit), guid
    bar.color = {0.72, 0.74, 0.78}
    if not unit then
        return
    end
    -- Whether it is a player may be known while class and name are secret. Both colours take secrets.
    if readable(UnitIsPlayer(unit)) then
        local class = UnitClassBase(unit)
        if issecretvalue(class) or class then
            bar.color = {C_ClassColor.GetClassColor(class):GetRGB()}
            GameTooltipTextLeft1:SetTextColor(bar.color[1], bar.color[2], bar.color[3])
        end
        dress(unit)
        if guid then
            local info = levelOf(unit, guid)
            if info then
                addInfo(tooltip, info)
            elseif mayAsk(unit) then
                ask(guid)
            end
        end
    end
    bar.status:SetStatusBarColor(bar.color[1], bar.color[2], bar.color[3])
end

local function onInspect(guid)
    guid = readable(guid)
    if not guid or guid ~= asked or readable(UnitGUID("mouseover")) ~= guid then
        return
    end
    asked = nil
    local level = readable(C_PaperDollInfo.GetInspectItemLevel("mouseover"))
    if not level or level <= 0 then
        return
    end
    local _, spec = GetSpecializationInfoByID(GetInspectSpecialization("mouseover"))
    known[guid] = {level = level, spec = not ns.forever and spec or nil, at = GetTime(), ratings = not ns.forever and ratings() or nil}
    if GameTooltip:IsShown() and GameTooltip:IsTooltipType(Enum.TooltipDataType.Unit) and current == guid then
        addInfo(GameTooltip, known[guid])
        GameTooltip:Show() -- fits the box to the new line
    end
end

-- What we say about an item, always in the same order: prices, then who has it.
local tips
function ns.onItemTip(place, say)
    if not tips then
        tips = {}
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            for i = 1, 3 do -- prices, disenchanting, who has it
                if tips[i] then
                    tips[i](tooltip, data)
                end
            end
        end)
    end
    tips[place] = say
end

-- Beside the action bars and above the damage meter, until you move it. It grows from the corner that is nearest to that of the screen.
local function movable()
    local anchor = ns.anchor("tooltip", "Tooltip", 0, 0, 220, 90)
    local function corner()
        local left, low, wide, high = ns.rectOf(anchor)
        return (low + high / 2 > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM") .. (left + wide / 2 > UIParent:GetWidth() / 2 and "RIGHT" or "LEFT")
    end
    function anchor.home()
        return "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", ns.tooltipSpot()
    end
    local fit = anchor.fit
    function anchor.fit(...)
        fit(...)
        for _, name in ipairs({"GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2"}) do
            if _G[name] then
                _G[name]:SetScale(ns.db.tooltipScale)
            end
        end
    end
    anchor.fit()
    anchor.place()
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip)
        if tooltip == GameTooltip and ns.db.places.tooltip then
            local point = corner()
            tooltip:ClearAllPoints()
            tooltip:SetPoint(point, anchor, point)
        end
    end)
end

-- The one of the aura icons on our bars belongs to the game alone, it only takes a look.
local seen
local function fitGame()
    if seen == ns.saved.tooltipGlass then
        return
    end
    seen = ns.saved.tooltipGlass
    local r, g, b = unpack(ns.COLORS.panel)
    AuraContainerInbound.SetTooltipBackdrop({
        backdropInfo = {bgFile = WHITE, edgeFile = WHITE, edgeSize = 1},
        centerColor = CreateColor(r, g, b, seen),
        borderColor = CreateColor(unpack(ns.COLORS.edge)),
        anchorOffsets = {left = 0, right = 0, top = 0, bottom = 0},
    })
end

local function start()
    for _, name in ipairs(BOXES) do
        if _G[name] then
            flatten(_G[name])
        end
    end
    fitGame()
    hooksecurefunc(ns, "fitGlass", fitGame)
    flattenBar()
    movable()
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnit)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, onSpell)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Macro, onSpell)
    local events = CreateFrame("Frame")
    events:RegisterEvent("INSPECT_READY")
    events:SetScript("OnEvent", function(_, _, guid) onInspect(guid) end)
end

ns.module({key = "tooltip", name = "Tooltips", text = ns.forever and "Tooltips with class colour and item level of players." or "Tooltips with class colour, spec and item level of players.", default = false, start = start, page = function(on)
    ns.kit.slider(on, "tooltipGlass", "Background", 0.4, 1, 0.05, ns.kit.percent, "Lower lets more of the world shine through.")
    ns.kit.inArenas(on, "quietTooltip", "hidden for players during a round")
    local list = {{"tooltipLevel", ns.forever and "Item level" or "Spec and item level", "Of other players, a moment after you point at them."}}
    if not ns.forever then
        list[2] = {"tooltipRating", "PvP ratings", "Solo Shuffle, 2v2, 3v3 and Blitz of other players."}
    end
    list[#list + 1] = {"tooltipReturns", "DR", "Which other crowd control shares its diminishing returns with a spell."}
    if ns.isOn("auction") then
        list[#list + 1] = {"auctionTips", "Auction prices", C_AddOns.IsAddOnLoaded("Auctionator") and "Auctionator shows them while it is on." or "From your last auction scan."}
    end
    for _, one in ipairs(list) do
        ns.kit.toggle(on, unpack(one))
    end
end})
