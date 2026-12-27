-- Click casting: a spell on a mouse button, the wheel or a key for as long as the mouse is on a frame of your team.
-- The click itself is the game's own: buttons are attributes of the frames, wheel and keys are bound while the mouse is there.
local _, ns = ...
local TARGET, MENU = "target", "menu"
local USUAL = {[TARGET] = "BUTTON1", [MENU] = "BUTTON2"} -- what every frame does by itself
local MOUSE = {LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3"}
local PRESS = "SlideUIClickPress"

-- Where Clique is on, it does all of this.
local function isElsewhere()
    return C_AddOns.IsAddOnLoaded("Clique")
end

-- Of this specialization, in WoW Forever of the class: [key with Shift, Ctrl and Alt] = spell, "target" or "menu".
local function mine()
    local place = not ns.forever and C_SpecializationInfo.GetSpecialization()
    local spec = place and C_SpecializationInfo.GetSpecializationInfo(place) or ns.class
    ns.saved.clicks[spec] = ns.saved.clicks[spec] or {}
    return ns.saved.clicks[spec]
end

local HEALS = {friend = true, others = true, both = true, dead = true}
-- What can hit somebody of your team. The second answer finds it by name: ranks and talents change the number.
local function spells()
    local list, byName = {}, {}
    for _, spell in ipairs(ns.castable()) do
        if HEALS[ns.aimOf(spell)] then
            list[#list + 1] = spell
            byName[C_Spell.GetSpellName(spell)] = spell
        end
    end
    return list, byName
end

local function nameOf(what)
    return type(what) == "number" and C_Spell.GetSpellName(what) or what
end

-- The key something is on, or nil. Without a choice of yours left targets and right opens the menu.
local function keyOf(what)
    local all, name = mine(), nameOf(what)
    for key, other in pairs(all) do
        if nameOf(other) == name then
            return key
        end
    end
    return USUAL[what] and not all[USUAL[what]] and USUAL[what] or nil
end

local function put(what, key)
    local all = mine()
    local old = keyOf(what)
    if old then
        all[old] = nil
    end
    if key and USUAL[what] ~= key then
        all[key] = what
    elseif key then
        all[key] = nil
    end
end

local dressed, waiting, late = {}, {}, false -- [frame] = the attributes we gave it
local header, press, signature
local ENTER = [[
    owner:ClearBindings()
    for i = 1, owner:GetAttribute("count") do
        owner:SetBindingClick(true, owner:GetAttribute("key" .. i), "SlideUIClickPress", "k" .. i)
    end
]]
local LEAVE = "owner:ClearBindings()"

-- Target and menu on another button than usual: the game only allows them there through a button of their own.
local function helper(frame, what)
    local button = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
    button:SetAllPoints()
    button:EnableMouse(false)
    button:SetAttribute("useparent-unit", true)
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type*", what == MENU and "togglemenu" or "target")
    return button
end

local function dress(frame, clicks)
    local had = dressed[frame]
    if not had then
        had = {}
        dressed[frame] = had
        ns.allButtons(frame)
        SecureHandlerWrapScript(frame, "OnEnter", header, ENTER)
        SecureHandlerWrapScript(frame, "OnLeave", header, LEAVE)
        SecureHandlerWrapScript(frame, "OnHide", header, LEAVE)
    end
    for name in pairs(had) do
        if type(name) == "string" then
            frame:SetAttribute(name, nil)
            had[name] = nil
        end
    end
    had.helpers = had.helpers or {}
    for _, click in ipairs(clicks) do
        local function set(name, value)
            name = click.prefix .. name .. click.button
            frame:SetAttribute(name, value)
            had[name] = true
        end
        if click.spell then
            set("type", "spell")
            set("spell", click.spell)
        else
            local helpers = had.helpers
            helpers[click.what] = helpers[click.what] or helper(frame, click.what)
            set("type", "click")
            set("clickbutton", helpers[click.what])
        end
    end
end

-- The game's own frames of you and the group, where ours aren't.
local function gameFrames(call)
    call(PlayerFrame)
    call(PetFrame)
    for i = 1, 5 do
        call(_G["CompactPartyFrameMember" .. i])
        call(_G["CompactPartyFramePet" .. i])
        call(PartyFrame and PartyFrame["MemberFrame" .. i])
    end
    for i = 1, 40 do
        call(_G["CompactRaidFrame" .. i])
    end
    for group = 1, 8 do
        for i = 1, 5 do
            call(_G["CompactRaidGroup" .. group .. "Member" .. i])
        end
    end
end

local function apply()
    if not header then
        return
    elseif InCombatLockdown() then
        late = true
        return
    end
    late = false
    local clicks, keys, said = {}, {}, {}
    local _, byName = spells()
    for key, what in pairs(mine()) do
        local name = nameOf(what)
        if USUAL[what] or byName[name] then -- what you can't cast leaves its button alone
            local with, button = key:match("^(.-)BUTTON(%d+)$")
            local spell = not USUAL[what] and name or nil
            if button then
                clicks[#clicks + 1] = {prefix = with:lower(), button = button, spell = spell, what = what}
            elseif spell then
                keys[#keys + 1] = {key = key, spell = spell}
            end
            said[#said + 1] = key .. "=" .. name
        end
    end
    table.sort(said)
    local now = table.concat(said, " ")
    if now ~= signature then
        signature = now
        ClearOverrideBindings(header)
        header:SetAttribute("count", #keys)
        for i, one in ipairs(keys) do
            header:SetAttribute("key" .. i, one.key)
            press:SetAttribute("*type-k" .. i, "spell")
            press:SetAttribute("*spell-k" .. i, one.spell)
        end
        for frame in pairs(dressed) do
            dress(frame, clicks)
        end
    end
    local function add(frame)
        if frame and not dressed[frame] and frame:IsProtected() then
            dress(frame, clicks)
        end
    end
    for _, frame in ipairs(waiting) do
        add(frame)
    end
    gameFrames(add)
end

-- Every frame of your team we build, whether this module is on or not.
function ns.teamFrame(click)
    waiting[#waiting + 1] = click
    if header then
        apply()
    end
end

local function start()
    if isElsewhere() then
        return
    end
    press = CreateFrame("Button", PRESS, UIParent, "SecureActionButtonTemplate")
    press:RegisterForClicks("AnyDown")
    press:SetAttribute("useOnKeyDown", true)
    press:SetAttribute("unit", "mouseover")
    header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    header:SetAttribute("count", 0)
    local soon
    local function later() -- several of these come at once
        if not soon then
            soon = true
            C_Timer.After(0.3, function()
                soon = false
                apply()
            end)
        end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event ~= "PLAYER_REGEN_ENABLED" or late then
            later()
        end
    end)
    apply()
end

local WORDS = {BUTTON1 = "Left", BUTTON2 = "Right", BUTTON3 = "Middle", MOUSEWHEELUP = "Wheel up", MOUSEWHEELDOWN = "Wheel down"}
-- Shift and the like on a line of their own.
local function said(key)
    local with, button = key:match("^(.*%-)(.+)$")
    if not with then
        with, button = "", key
    end
    local names = {}
    for name in with:gmatch("%a+") do
        names[#names + 1] = name:sub(1, 1) .. name:sub(2):lower()
    end
    button = WORDS[button] or button:find("^BUTTON%d") and "Button " .. button:sub(7) or GetBindingText(button)
    return (#names > 0 and table.concat(names, "+") .. "\n" or "") .. button
end

local function held()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end

local HOLDS = {SHIFT = true, CTRL = true, ALT = true, META = true}
local ACROSS, HIGH, ICON = 7, 88, 46
local function buildPage(on)
    local kit, content, tiles = ns.kit, on.content, {}
    if isElsewhere() then
        kit.tell(on, "Clique is on and does this already, on the frames of Slide UI too.")
        return
    end
    kit.owns(on, "clicks", apply)
    local wide, top = content:GetWidth() / ACROSS, on.y + 8
    local over
    local function take(tile, key)
        if InCombatLockdown() then
            ns.tell("Not in combat", "Clicks can be changed after the fight.")
        elseif not (USUAL[tile.what] and not key:find("BUTTON")) then -- the menu needs to know whose frame it was
            put(tile.what, held() .. key)
            apply()
            kit.refresh()
        end
    end
    local function newTile(i)
        local tile = CreateFrame("Button", nil, content)
        tile:SetSize(wide - 8, HIGH - 8)
        tile:SetPoint("TOPLEFT", 4 + (i - 1) % ACROSS * wide, -top - math.floor((i - 1) / ACROSS) * HIGH)
        tile.icon = ns.flatIcon(tile, ICON)
        tile.icon:SetPoint("TOP")
        tile.icon:EnableMouse(false)
        tile.icon.cooldown:Hide()
        ns.hover(tile, tile.icon)
        tile.words = ns.text(tile, 12)
        tile.words:SetPoint("TOP", tile.icon, "BOTTOM", 0, -4)
        tile.words:SetWidth(wide)
        tile.words:SetWordWrap(true)
        tile.signs = {}
        tile.off = ns.closeSign(CreateFrame("Button", nil, tile), 14)
        tile.off:SetSize(18, 18)
        tile.off:SetPoint("CENTER", tile.icon, "TOPRIGHT", -1, -1)
        tile.off:SetFrameLevel(tile.icon:GetFrameLevel() + 6)
        local dark = ns.block(tile.off, "dark", "BACKGROUND")
        dark:SetAllPoints()
        tile.off:SetScript("OnClick", function()
            if InCombatLockdown() then
                ns.tell("Not in combat", "Clicks can be changed after the fight.")
                return
            end
            put(tile.what, nil)
            apply()
            kit.refresh()
        end)
        local function leave()
            if over == tile and not tile:IsMouseOver() then
                over = nil
                GameTooltip:Hide()
                if not InCombatLockdown() then
                    tile:EnableKeyboard(false)
                end
                tile.draw()
            end
        end
        tile:SetScript("OnMouseDown", function(_, button)
            take(tile, MOUSE[button] or button:upper())
        end)
        tile:EnableMouseWheel(true)
        tile:SetScript("OnMouseWheel", function(_, way) take(tile, way > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
        tile:SetScript("OnKeyDown", function(_, key)
            if InCombatLockdown() then
                return
            end
            local ours = key ~= "ESCAPE" and key ~= "UNKNOWN" and key ~= "PRINTSCREEN" and not HOLDS[key:sub(2)]
            tile:SetPropagateKeyboardInput(not ours)
            if ours then
                take(tile, key)
            end
        end)
        tile:EnableKeyboard(false)
        tile:HookScript("OnEnter", function()
            over = tile
            if not InCombatLockdown() then
                tile:EnableKeyboard(true)
                tile:SetPropagateKeyboardInput(true)
            end
            GameTooltip:SetOwner(tile, "ANCHOR_TOP")
            if USUAL[tile.what] then
                GameTooltip:SetText(tile.what == TARGET and "Target" or "Menu", 1, 1, 1)
                GameTooltip:AddLine(tile.what == TARGET and "Makes who you click your target." or "Opens the menu of who you click.", nil, nil, nil, true)
            else
                GameTooltip:SetSpellByID(tile.what)
            end
            GameTooltip:Show()
            tile.draw()
        end)
        tile:HookScript("OnLeave", leave)
        ns.tint(tile.off.sign, ns.COLORS.soft)
        tile.off:SetScript("OnEnter", function() ns.tint(tile.off.sign, ns.COLORS.text) end)
        tile.off:SetScript("OnLeave", function()
            ns.tint(tile.off.sign, ns.COLORS.soft)
            leave()
        end)
        tile:SetScript("OnHide", function()
            if over == tile then
                over = nil
                if not InCombatLockdown() then
                    tile:EnableKeyboard(false)
                end
            end
        end)
        function tile.draw()
            local what, key = tile.what, keyOf(tile.what)
            for sign, texture in pairs(tile.signs) do
                texture:SetShown(sign == what)
            end
            if USUAL[what] then
                tile.icon.art:SetColorTexture(unpack(ns.COLORS.track))
                if not tile.signs[what] then
                    tile.signs[what] = ns.sign(tile.icon, what == TARGET and "enemies" or "lists", 26)
                    tile.signs[what]:SetPoint("CENTER")
                end
            else
                tile.icon.art:SetTexture(C_Spell.GetSpellTexture(what))
            end
            tile.icon:SetAlpha((key or over == tile) and 1 or 0.4)
            tile.words:SetText(key and said(key) or over == tile and "Press" or "")
            tile.words:SetTextColor(unpack(ns.COLORS[key and "text" or "soft"]))
            tile.off:SetShown(over == tile and mine()[key or ""] ~= nil)
        end
        tiles[i] = tile
        return tile
    end
    -- A fight takes the keys away from here at once.
    local fight = CreateFrame("Frame", nil, content)
    fight:RegisterEvent("PLAYER_REGEN_DISABLED")
    fight:SetScript("OnEvent", function()
        if over then
            over:EnableKeyboard(false)
        end
    end)
    kit.control(function()
        local list = {TARGET, MENU}
        tAppendAll(list, (spells()))
        for i, what in ipairs(list) do
            local tile = tiles[i] or newTile(i)
            tile.what = what
            tile.draw()
            tile:Show()
        end
        for i = #list + 1, #tiles do
            tiles[i]:Hide()
        end
        content:SetHeight(top + math.ceil(#list / ACROSS) * HIGH)
    end)
    on.y = top + math.ceil((#spells() + 2) / ACROSS) * HIGH
end

ns.module({key = "clicks", name = "Click casting", default = false, start = start, page = buildPage,
    text = "Cast by clicking the frames of your team. Point at a spell here and press a mouse button, the wheel or a key, also with Shift, Ctrl or Alt."})
