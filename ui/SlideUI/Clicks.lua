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
local helpers = {} -- [frame] = its buttons for target and menu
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
        frame:SetAttribute(name, nil)
        had[name] = nil
    end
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
            helpers[frame] = helpers[frame] or {}
            local own = helpers[frame]
            own[click.what] = own[click.what] or helper(frame, click.what)
            set("type", "click")
            set("clickbutton", own[click.what])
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

local WORDS = {BUTTON1 = "Left click", BUTTON2 = "Right click", BUTTON3 = "Middle click", MOUSEWHEELUP = "Wheel up", MOUSEWHEELDOWN = "Wheel down"}
local function said(key)
    local with, button = key:match("^(.*%-)(.+)$")
    local words = {}
    for name in (with or ""):gmatch("%a+") do
        words[#words + 1] = name:sub(1, 1) .. name:sub(2):lower()
    end
    button = button or key
    words[#words + 1] = WORDS[button] or button:find("^BUTTON%d") and "Button " .. button:sub(7) or GetBindingText(button)
    return table.concat(words, " + ")
end

local function held()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end

-- Mouse buttons by their number, then the wheel, then keys, each with fewer of Shift, Ctrl and Alt first.
local function rank(key)
    local with, button = key:match("^(.*%-)(.+)$")
    with, button = with or "", button or key
    local number = button:match("^BUTTON(%d+)$")
    return (number and ("1%02d"):format(number) or (button:find("^MOUSEWHEEL") and "2" or "3") .. button) .. (" %02d"):format(#with) .. with
end

-- Every click that does something: left and right always, whatever they do.
local function clicksNow()
    local all, list = mine(), {}
    for key, what in pairs(all) do
        if key ~= USUAL[TARGET] and key ~= USUAL[MENU] and nameOf(what) then
            list[#list + 1] = {key = key, what = what}
        end
    end
    table.sort(list, function(a, b) return rank(a.key) < rank(b.key) end)
    for place, what in ipairs({TARGET, MENU}) do
        table.insert(list, place, {key = USUAL[what], what = all[USUAL[what]] or what})
    end
    return list
end

local NAMES, SIGNS = {[TARGET] = "Target", [MENU] = "Menu"}, {[TARGET] = "enemies", [MENU] = "lists"}
-- icon.draw(): a spell, "target", "menu", or a question mark for nothing yet.
local function newIcon(parent, size)
    local icon, signs = ns.flatIcon(parent, size), {}
    icon:EnableMouse(false)
    icon.cooldown:Hide()
    for what, sign in pairs(SIGNS) do
        signs[what] = ns.sign(icon, sign, size * 0.6)
        signs[what]:SetPoint("CENTER")
    end
    signs.open = ns.openSign(icon, 16)
    function icon.draw(what)
        for one, sign in pairs(signs) do
            sign:SetShown(one == (what or "open"))
        end
        if type(what) == "number" then
            icon.art:SetTexture(C_Spell.GetSpellTexture(what))
        else
            icon.art:SetColorTexture(unpack(ns.COLORS.track))
        end
    end
    return icon
end

local HOLDS = {SHIFT = true, CTRL = true, ALT = true, META = true}
local HIGH, STEP, BOX = 30, 40, 156 -- the rows
local ACROSS, TILE, PICK, PAD = 6, 84, 38, 10 -- the panel to choose from
local function buildPage(on)
    local kit, content = ns.kit, on.content
    if isElsewhere() then
        kit.tell(on, "Clique is on and does this already, on the frames of Slide UI too.")
        return
    end
    local whole, rows, tiles = content:GetWidth(), {}, {}
    local waiting, picking = false, nil -- for the next press; the click whose panel is open
    local from, to = math.huge, 0 -- where the row in question begins, and where all that belongs to it ends
    local off = kit.tell(on, "Click casting is off. Switch it on in the list on the left.", true)
    off:SetTextColor(unpack(ns.COLORS.text))

    local function busy()
        if InCombatLockdown() then
            ns.tell("Not in combat", "Clicks can be changed after the fight.")
            return true
        end
    end
    -- Draws everything, and scrolls until the row in question can be seen.
    local function show()
        kit.refresh()
        local scroll = on.page
        scroll.fitBar(scroll.content:GetHeight(), math.min(from, math.max(scroll:GetVerticalScroll(), to - scroll:GetHeight())))
    end

    -- Over the whole page while it waits, so it doesn't matter where on it the mouse is.
    local catcher, pressed = CreateFrame("Frame", nil, on.page), nil
    catcher:SetAllPoints()
    catcher:SetFrameLevel(content:GetFrameLevel() + 40)
    catcher:EnableMouse(true)
    catcher:EnableMouseWheel(true)
    catcher:EnableKeyboard(true)
    catcher:Hide()
    local function go(key, wait)
        picking, waiting, pressed = key, wait or false, nil
        catcher:SetShown(waiting)
    end
    local function take(key)
        go(key)
        show()
    end
    catcher:SetScript("OnMouseDown", function(_, button) pressed = held() .. (MOUSE[button] or button:upper()) end)
    -- Only when let go, or the end of the click would hit what has come up under the mouse.
    catcher:SetScript("OnMouseUp", function()
        if pressed then
            take(pressed)
        end
    end)
    catcher:SetScript("OnMouseWheel", function(_, way) take(held() .. (way > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end)
    catcher:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then
            return
        end
        local stop = key == "ESCAPE"
        local ours = stop or catcher:IsMouseOver() and key ~= "UNKNOWN" and key ~= "PRINTSCREEN" and not HOLDS[key:sub(2)]
        catcher:SetPropagateKeyboardInput(not ours)
        if ours then
            take(not stop and held() .. key or nil)
        end
    end)
    -- A fight takes the keys away from here at once.
    catcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    catcher:SetScript("OnEvent", function()
        if waiting then
            take(nil)
        end
    end)
    content:SetScript("OnHide", function() go(nil) end)
    kit.owns(on, "clicks", function()
        go(nil)
        apply()
    end)

    local function newRow()
        local row = CreateFrame("Button", nil, content)
        row:SetSize(whole, HIGH)
        row.box = ns.box(CreateFrame("Frame", nil, row), "raised")
        row.box:SetSize(BOX, HIGH)
        row.box:SetPoint("LEFT")
        row.words = ns.text(row.box, 14)
        row.words:SetPoint("LEFT", 12, 0)
        ns.sign(row, "play", 14, "soft"):SetPoint("LEFT", row.box, "RIGHT", 14, 0)
        row.icon = newIcon(row, HIGH)
        row.icon:SetPoint("LEFT", row.box, "RIGHT", 42, 0)
        row.name, row.hint = ns.text(row, 15), ns.text(row, 13, "soft")
        row.hint:SetWordWrap(true)
        for _, text in ipairs({row.name, row.hint}) do
            text:SetPoint("LEFT", row.icon, "RIGHT", 14, 0)
            text:SetPoint("RIGHT", -34, 0)
            text:SetJustifyH("LEFT")
        end
        row:SetScript("OnClick", function() take(picking ~= row.key and row.key or nil) end)
        local function light()
            ns.tint(row.box.fill, ns.COLORS[row.lit and "deepblue" or "raised"])
            ns.tint(row.box.edge, ns.COLORS[row.lit and "lightblue" or "edge"])
        end
        ns.answer(row, row.box.edge)
        ns.hover(row, row.icon)
        row:HookScript("OnLeave", light)

        row.off = ns.closeSign(CreateFrame("Button", nil, row), 14)
        row.off:SetSize(26, 26)
        row.off:SetPoint("RIGHT")
        ns.tint(row.off.sign, ns.COLORS.soft)
        row.off:SetScript("OnClick", function()
            if row.new then
                go(nil)
            elseif busy() then
                return
            else
                mine()[row.key] = nil
                go(picking ~= row.key and picking or nil)
                apply()
            end
            show()
        end)
        row.off:SetScript("OnEnter", function()
            ns.tint(row.off.sign, ns.COLORS.text)
            GameTooltip:SetOwner(row.off, "ANCHOR_TOP")
            local usual = row.key == USUAL[TARGET] and TARGET or row.key == USUAL[MENU] and MENU
            GameTooltip:SetText(row.new and "Cancel" or usual and "Back to " .. NAMES[usual] or "Remove", 1, 1, 1)
            GameTooltip:Show()
        end)
        row.off:SetScript("OnLeave", function()
            ns.tint(row.off.sign, ns.COLORS.soft)
            GameTooltip:Hide()
        end)
        function row.draw(byName)
            local what, wait = row.what, row.new and waiting
            local name = NAMES[what] or what and nameOf(what)
            local away = not NAMES[what] and name and not byName[name]
            row.lit = row.new or row.key == picking
            light()
            row.words:SetText(wait and "Press it now ..." or said(row.key))
            row.icon.draw(what)
            row.icon:SetAlpha(away and 0.45 or 1)
            row.name:SetText(away and name .. ", not learned" or name or "")
            row.name:SetTextColor(unpack(ns.COLORS[away and "soft" or "text"]))
            row.hint:SetText(wait and "A mouse button, the wheel or a key. Also with Shift, Ctrl or Alt." or row.new and "What should it do?" or "")
            row.off:SetShown(row.new or mine()[row.key] ~= nil)
            row.off:SetFrameLevel(row:GetFrameLevel() + (wait and 60 or 3)) -- cancels while everything else is the click itself
        end
        return row
    end

    local panel = ns.box(CreateFrame("Frame", nil, content), "dark")
    panel:SetWidth(whole)
    local none = ns.text(panel, 13, "soft")
    none:SetPoint("TOPLEFT", 14, -14)
    none:SetText("You have no spell for a teammate.")
    local function newTile(i)
        local tile, wide = CreateFrame("Button", nil, panel), (whole - 2 * PAD) / ACROSS
        tile:SetSize(wide - 6, TILE - 6)
        tile:SetPoint("TOPLEFT", PAD + 3 + (i - 1) % ACROSS * wide, -PAD - 3 - math.floor((i - 1) / ACROSS) * TILE)
        tile.icon = newIcon(tile, PICK)
        tile.icon:SetPoint("TOP", 0, -5)
        ns.hover(tile, tile.icon)
        tile.name = ns.text(tile, 12)
        tile.name:SetPoint("TOP", tile.icon, "BOTTOM", 0, -4)
        tile.name:SetWidth(wide - 8)
        tile.name:SetWordWrap(true)
        tile.name:SetMaxLines(2)
        tile:SetScript("OnClick", function()
            if not busy() then
                put(tile.what, picking)
                go(nil)
                apply()
                show()
            end
        end)
        tile:HookScript("OnEnter", function()
            GameTooltip:SetOwner(tile, "ANCHOR_TOP")
            if NAMES[tile.what] then
                GameTooltip:SetText(NAMES[tile.what], 1, 1, 1)
                GameTooltip:AddLine(tile.what == TARGET and "Makes who you click your target." or "Opens the menu of who you click.", nil, nil, nil, true)
            else
                GameTooltip:SetSpellByID(tile.what)
            end
            local key = keyOf(tile.what)
            if key and key ~= picking and mine()[key] then
                GameTooltip:AddLine("Now on " .. said(key) .. ". Choosing it here moves it.", nil, nil, nil, true)
            end
            GameTooltip:Show()
        end)
        tile:HookScript("OnLeave", function() GameTooltip:Hide() end)
        return tile
    end
    -- Everything the click can do. Without a mouse button the game doesn't know whose frame it was, so only spells. Returns the height.
    local function drawPanel(now, castable)
        local list = picking:find("BUTTON") and {TARGET, MENU} or {}
        tAppendAll(list, castable)
        for i, what in ipairs(list) do
            tiles[i] = tiles[i] or newTile(i)
            tiles[i].what = what
            tiles[i].icon.draw(what)
            tiles[i].name:SetText(NAMES[what] or nameOf(what))
            ns.chosen(tiles[i], now ~= nil and nameOf(now) == nameOf(what))
            tiles[i]:Show()
        end
        for i = #list + 1, #tiles do
            tiles[i]:Hide()
        end
        none:SetShown(#list == 0)
        panel:SetHeight(#list == 0 and 42 or 2 * PAD + math.ceil(#list / ACROSS) * TILE)
        return panel:GetHeight()
    end

    local new = kit.button(content, "New click", 114, 32, function()
        if not busy() then
            go(nil, true)
            show()
        end
    end)
    ns.lit(new, true)
    ns.sign(new, "add", 16):SetPoint("LEFT", 12, 0)
    new.label:SetPoint("CENTER", 10, 0)
    local note = ns.text(content, 13, "soft")
    note:SetText("Works on your own frame, party and raid. Click a row to change what it does.")

    kit.control(function()
        local list, castable, byName = clicksNow(), spells()
        local making = waiting or picking ~= nil
        for _, one in ipairs(list) do
            making = making and one.key ~= picking
        end
        if making then
            list[#list + 1] = {key = picking}
        end
        local isOn, wide = ns.isOn("clicks"), BOX
        local y = isOn and 8 or 38
        off:SetShown(not isOn)
        panel:Hide()
        from, to = math.huge, 0
        for i, one in ipairs(list) do
            local row = rows[i] or newRow()
            rows[i] = row
            row.key, row.what, row.new = one.key, one.what, making and i == #list
            row.draw(byName)
            row:SetPoint("TOPLEFT", 0, -y)
            row:Show()
            wide = math.max(wide, row.words:GetStringWidth() + 24)
            y = y + STEP
            if row.lit then
                from = y - STEP - 8
                if not waiting then
                    panel:SetPoint("TOPLEFT", 0, -y)
                    panel:Show()
                    y = y + drawPanel(one.what, castable) + STEP - HIGH
                end
                to = y
            end
        end
        for i, row in ipairs(rows) do
            row.box:SetWidth(wide)
            if i > #list then
                row:Hide()
            end
        end
        new:SetShown(not making)
        note:SetShown(not making)
        if not making then
            new:SetPoint("TOPLEFT", 0, -y - 8)
            note:SetPoint("TOPLEFT", 0, -y - 54)
            y = y + 74
        end
        content:SetHeight(y)
    end)
end

ns.module({key = "clicks", name = "Click casting", default = false, start = start, page = buildPage, text = "What a click on the frame of a teammate does."})
