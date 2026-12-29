-- The game's tooltips as a flat box: players tidied up with their title, spec, item level and faction, a flat health bar.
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
local GREY = {0.72, 0.74, 0.78}
local FRIEND, FOE, ALLIANCE = {0.373, 0.878, 0.541}, {1, 0.353, 0.302}, {0.353, 0.663, 1}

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
    bar = {status = status, color = GREY}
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

-- The tooltip's own GetUnit tests the guid, which fails when it is secret. Then it is the unit under the mouse.
local function unitOf(data)
    local guid = readable(data.guid)
    if guid then
        return UnitTokenFromGUID(guid), guid
    end
    return issecretvalue(data.guid) and UnitExists("mouseover") and "mouseover" or nil
end

-- The game uses its lines again for everything else, so their fonts go back when the tooltip is emptied. Fonts of our own that
-- follow those of the game have the letters of every language.
local fonts, lent, small, ruler, wide, padded = {}, {}, nil, nil, false, false
local ROOM = 4 -- what the health bar takes at the foot, so the text is as far from it as from the upper edge
local shown -- {said =, left =, right =, class =, spec =} of the player in the tooltip
local function font(name, like, share)
    local own = fonts[name]
    if not own then
        own = {object = CreateFont("SlideUITip" .. name)}
        own.object:SetFontObject(like)
        fonts[name] = own
    end
    local height = math.max(math.floor(like:GetFontHeight() * share + 0.5), 1)
    if own.height ~= height then
        own.height = height
        own.object:SetFontHeight(height)
    end
    return own.object
end

local function restore(tooltip)
    shown = nil
    for line, was in pairs(lent) do
        line:SetFontObject(was)
        lent[line] = nil
    end
    if small then
        small:Hide()
    end
    if wide then
        wide = false
        tooltip:SetMinimumWidth(0)
    end
    if padded then
        padded = false
        tooltip:SetPadding(0, 0)
    end
end

local function inkOf(color)
    return ("|cff%02x%02x%02x"):format(color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5)
end

-- own: a font of ours for this line.
local function add(tooltip, text, color, own, right)
    if right then
        tooltip:AddDoubleLine(text, right, color[1], color[2], color[3], unpack(ns.COLORS.text))
    else
        tooltip:AddLine(text, color[1], color[2], color[3])
    end
    local line = _G["GameTooltipTextLeft" .. tooltip:NumLines()]
    if own then
        lent[line] = lent[line] or line:GetFontObject() or GameTooltipText
        line:SetFontObject(own)
        line:SetTextColor(color[1], color[2], color[3]) -- a font brings its colour along
    end
    return line
end

-- "Star Savior Selwyn-Blackhand": the title, the name, and what the game writes behind it. In WoW Forever a last name stands where the
-- realm is, and is a part of the name.
local function partsOf(unit, name, realm, written)
    local full = readable(UnitPVPName(unit))
    full = full ~= "" and full or name
    if ns.forever then
        local last = realm ~= "" and realm or nil
        local whole = last and name .. " " .. last or name
        local function cut(one)
            local from, to = full:find(one, 1, true)
            full = from and full:sub(1, from - 1) .. " " .. full:sub(to + 1) or full
            return from ~= nil
        end
        if not cut(ns.fullName(unit) or whole) and not cut(whole) then
            cut(name)
            if last then
                cut(last)
            end
        end
        return full:match("^[%s,]*(.-)%s*$"):gsub("%s+", " "), whole, ""
    end
    local from, to = full:find(name, 1, true)
    local title = from and (full:sub(1, from - 1) .. full:sub(to + 1)):match("^[%s,]*(.-)%s*$") or ""
    local _, last = (written or ""):find(full, 1, true)
    local behind = last and written:sub(last + 1) or realm and realm ~= "" and "-" .. realm or ""
    return title, name, behind
end

local STANDINGS = {[FRIENDLY or 0] = true, [HOSTILE or 0] = true}
for i = 1, 8 do
    STANDINGS[_G["FACTION_STANDING_LABEL" .. i] or 0] = true
end
local PLAYER_WORD = " (" .. PLAYER .. ")"

-- What the lines of the game say, and which of them ours say too.
local function readLines(data, guild, class, race)
    local found, said = {}, {}
    for i, line in ipairs(data.lines or {}) do
        local text = readable(line.leftText)
        if type(text) == "string" and text ~= "" then
            local kind
            if i == 1 then
                kind = "name"
            elseif guild and text:sub(1, #guild) == guild then
                kind = "guild"
            elseif text:find(PLAYER_WORD, 1, true) or race and text:find(race, 1, true) and text:find("%d") then
                kind = "level"
            elseif class and text:find(class, 1, true) then
                kind = "class"
            elseif text == FACTION_HORDE or text == FACTION_ALLIANCE then
                kind = "faction"
            elseif STANDINGS[text] then
                kind = "standing"
            end
            if kind and not found[kind] then
                found[kind], said[text] = text, true
            end
        end
    end
    return found, said
end

-- "Level 90 Tauren" in the game's own words. WoW Forever has the class in it too, which stands above.
local function levelLine(text, class)
    for _, word in ipairs({PLAYER_WORD, " " .. class}) do
        local from, to = text:find(word, 1, true)
        if from then
            text = text:sub(1, from - 1) .. text:sub(to + 1)
        end
    end
    return (text:gsub("[%d?]+.*", inkOf(ns.COLORS.text) .. "%0|r"))
end

local function specLine(found, info, class)
    local spec = info and info.spec
    return found and found:find(class, 1, true) and not (spec and found == class) and found or spec and spec .. " " .. class or class
end

-- A player: the title small above the name, the guild, and after a gap spec and item level, level and race, faction and whether
-- it is a friend. The game's lines with the same are left out, all others follow below.
local ratingLine
local function onPlayer(tooltip, data)
    if tooltip ~= GameTooltip or not tooltip:CanBeAccessedInContext() then
        return
    end
    local unit, guid = unitOf(data)
    unit = readable(unit)
    if not unit or not readable(UnitIsPlayer(unit)) then
        return
    end
    local name, realm = UnitName(unit)
    local class, token = UnitClass(unit)
    name, realm, class, token = readable(name), readable(realm), readable(class), readable(token)
    if not name or not class then
        return
    end
    local guild = readable((GetGuildInfo(unit)))
    local race = readable((UnitRace(unit)))
    local found, said = readLines(data, guild, class, race)
    if not found.level then
        return -- it says it in another way than we know
    end
    local soft, text = ns.COLORS.soft, ns.COLORS.text
    local color = {C_ClassColor.GetClassColor(token):GetRGB()}
    local info = guid and levelOf(unit, guid)
    local title, whole, behind = partsOf(unit, name, realm, found.name)
    if title ~= "" then
        add(tooltip, title, ns.COLORS.gold, font("Title", GameTooltipText, 0.85))
    end
    local big = font("Name", GameTooltipHeaderText, 1.1)
    local line = add(tooltip, whole, color, big)
    if behind ~= "" then
        if not small then
            small, ruler = tooltip:CreateFontString(nil, "ARTWORK"), tooltip:CreateFontString(nil, "ARTWORK")
            ruler:Hide()
        end
        small:SetFontObject(font("Realm", GameTooltipText, 0.9))
        small:SetTextColor(unpack(soft))
        small:SetText(behind)
        ruler:SetFontObject(big) -- the size of the game's own line may be secret
        ruler:SetText(whole)
        local width = ruler:GetStringWidth()
        small:ClearAllPoints()
        small:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", width + 1, 1)
        small:Show()
        tooltip:SetMinimumWidth(width + small:GetStringWidth() + 21)
        wide = true
    end
    if guild then
        add(tooltip, guild, {1, 1, 1})
    end
    add(tooltip, " ", text, font("Gap", GameTooltipText, 0.25))
    shown = {said = said, class = class, spec = found.class}
    shown.left = add(tooltip, specLine(found.class, info, class), color, nil, ns.db.tooltipLevel and (info and ("%d"):format(info.level) or " "))
    shown.right = _G["GameTooltipTextRight" .. tooltip:NumLines()]
    add(tooltip, levelLine(found.level, class), soft)
    local side, sideName = UnitFactionGroup(unit)
    local foe, friend = readable(UnitCanAttack(unit, "player")), readable(UnitIsFriend("player", unit))
    local words = {}
    if side == "Horde" or side == "Alliance" then
        words[1] = inkOf(side == "Horde" and FOE or ALLIANCE) .. sideName .. "|r"
    end
    local standing = found.standing or foe and FACTION_STANDING_LABEL2 or friend and FACTION_STANDING_LABEL5
    if standing then
        words[#words + 1] = inkOf(foe and FOE or friend and FRIEND or ns.COLORS.gold) .. standing .. "|r"
    end
    if #words > 0 then
        add(tooltip, table.concat(words, "  ·  "), soft)
    end
    if info then
        ratingLine(tooltip, info)
    end
end

local function onLine(tooltip, line)
    if shown and tooltip == GameTooltip then
        local text = readable(line.leftText)
        return type(text) == "string" and shown.said[text] or nil
    end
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

function ratingLine(tooltip, info)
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

local function onUnit(tooltip, data)
    if tooltip ~= GameTooltip or not tooltip:CanBeAccessedInContext() then
        return
    end
    local unit, guid = unitOf(data)
    unit, current = readable(unit), guid
    bar.color = GREY
    if readable(bar.status:IsShown()) then
        padded = true
        tooltip:SetPadding(0, ROOM)
    end
    if not unit then
        return
    end
    -- Whether it is a player may be known while class and name are secret. Both colours take secrets.
    if readable(UnitIsPlayer(unit)) then
        local class = UnitClassBase(unit)
        if issecretvalue(class) or class then
            bar.color = {C_ClassColor.GetClassColor(class):GetRGB()}
            if not shown then
                GameTooltipTextLeft1:SetTextColor(bar.color[1], bar.color[2], bar.color[3])
            end
        end
        if shown and guid and not levelOf(unit, guid) and mayAsk(unit) then
            ask(guid)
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
    local info = {level = level, spec = not ns.forever and spec or nil, at = GetTime(), ratings = not ns.forever and ratings() or nil}
    known[guid] = info
    if shown and GameTooltip:IsShown() and GameTooltip:IsTooltipType(Enum.TooltipDataType.Unit) and current == guid then
        shown.left:SetText(specLine(shown.spec, info, shown.class))
        if ns.db.tooltipLevel then
            shown.right:SetText(("%d"):format(level))
        end
        ratingLine(GameTooltip, info)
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

-- One made up, for the preview.
local function newSample(parent)
    local tip = ns.box(CreateFrame("Frame", nil, parent), "panel")
    tip:SetAllPoints()
    for i, line in ipairs({{"Tessa", 15}, {"Night Watch", 12, "soft"}, {"Level " .. (ns.forever and 60 or 90) .. " Hunter", 12}}) do
        local text = ns.text(tip, line[2], line[3])
        text:SetPoint("TOPLEFT", 12, -12 - (i - 1) * 21 - (i > 1 and 4 or 0))
        text:SetText(line[1])
        if i ~= 2 then
            text:SetTextColor(ns.classShade("HUNTER"))
        end
    end
    local health = ns.block(tip, "soft")
    health:SetColorTexture(ns.classShade("HUNTER"))
    health:SetPoint("BOTTOMLEFT", 1, 1)
    health:SetPoint("BOTTOMRIGHT", -1, 1)
    health:SetHeight(4)
    return tip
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
    local fit, sample = anchor.fit, nil
    function anchor.fit(...)
        fit(...)
        local on = ns.isSample("tooltip") and not ns.isUnlocked()
        sample = sample or on and newSample(anchor.body)
        if sample then
            sample:SetShown(on)
            sample.fill:SetAlpha(ns.db.tooltipGlass)
            anchor.place() -- the bars may have come after it
        end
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
    GameTooltip:HookScript("OnTooltipCleared", restore)
    TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Unit, onPlayer)
    TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, onLine)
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
