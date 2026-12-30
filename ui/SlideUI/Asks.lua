local _, ns = ...
local readable = ns.readable

-- Whatever asks you something looks the same: a dark band that fades out to both sides, a thin blue line on top, what it is about, the
-- answers as words, and below them a line for the time that is left, with its number on the dark ground too. The game's own window stays where it is, unseen, and so do its
-- buttons: only they may answer. The place where they can be clicked is moved below our words.
local INNER, FADE, TOP, BOTTOM, GAP = 250, 114, 13, 16, 32
local TIME, NUMBER, FOOT = 250, 44, 13 -- line and number together, the number alone, and the height they need
local ROW, ROOM, REACH = 20, 11, 38 -- a word, the room to click above and below it, and beside the outer ones
local BESIDE, STEP = 8, 27 -- players in a row
local bands = {}
ns.bands = bands

-- Whether something is asked at the top, or the game says there that you reached a level: the reminders stand in the same place.
function ns.isAsked()
    for _, band in ipairs(bands) do
        if band:IsVisible() then
            return true
        end
    end
    for i = 1, 4 do
        local dialog = _G["StaticPopup" .. i]
        if dialog and dialog:IsShown() then
            return true
        end
    end
    return EventToastManagerFrame ~= nil and EventToastManagerFrame.currentDisplayingToast ~= nil and EventToastManagerFrame:GetAlpha() > 0
end
ns.MOST_MARKS = 2 * BESIDE -- more players are only counted

function ns.clock(seconds)
    return seconds >= 60 and ("%d:%02d"):format(seconds / 60, seconds % 60) or seconds > 0 and tostring(math.ceil(seconds)) or ""
end

local function fading(band, color, alpha, layer)
    local r, g, b = unpack(color)
    local parts = {}
    for i = 1, 3 do
        parts[i] = band:CreateTexture(nil, layer)
        parts[i]:SetColorTexture(1, 1, 1)
        parts[i]:SetGradient("HORIZONTAL", CreateColor(r, g, b, i == 1 and 0 or alpha), CreateColor(r, g, b, i == 3 and 0 or alpha))
    end
    return parts
end

local function newAnswer(band)
    local answer = {word = ns.text(band, 17, "soft"), under = ns.block(band, "blue"), spot = CreateFrame("Frame", nil, band), over = 0}
    answer.under:SetHeight(3)
    answer.under:SetPoint("TOP", answer.word, "BOTTOM", 0, -4)
    return answer
end

-- The game's button is clicked wherever our word stands.
local function reach(button, spot)
    local ratio = spot:GetEffectiveScale() / button:GetEffectiveScale()
    local left, low, wide, high = spot:GetRect()
    local x, y, w, h = button:GetRect()
    if not left or not x then
        return
    end
    left, low, wide, high = left * ratio, low * ratio, wide * ratio, high * ratio
    button:SetHitRectInsets(left - x, x + w - left - wide, y + h - low - high, low - y)
end

local function newMark(band)
    local mark = CreateFrame("Frame", nil, band)
    mark:SetSize(26, 26)
    mark.yes = ns.sign(mark, "check", 22)
    mark.yes:SetPoint("CENTER")
    mark.no = ns.sign(mark, "close", 20)
    mark.no:SetPoint("CENTER")
    mark.open = ns.openSign(mark, 19)
    mark.healer = ns.healerSign(mark, 22)
    mark.healer:SetPoint("CENTER")
    return mark
end

-- owner: the game's window it stands for. band.say(what) with sign or art, title, more, answers {word, button, alone}, close; band.time;
-- band.marks for those who have answered.
function ns.askBand(owner)
    local band = CreateFrame("Frame", nil, owner:GetParent())
    band.owner, band.answers, band.players, band.row = owner, {}, {}, 0
    band.ground = fading(band, {0.035, 0.04, 0.055}, 0.92, "BACKGROUND")
    band.edge = fading(band, ns.COLORS.blue, 1, "BORDER")
    band.title = ns.text(band, 20)
    band.more = ns.text(band, 13, "soft")
    band.more:SetWordWrap(true)
    band.kind = ns.picture(band, "all_pvp", 22)
    band.art = band:CreateTexture(nil, "ARTWORK")
    band.art:SetSize(22, 22)
    band.track = ns.block(band, "track", "ARTWORK")
    band.track:SetHeight(3)
    band.left = ns.block(band, "text", "OVERLAY")
    band.left:SetHeight(3)
    band.left:SetPoint("LEFT", band.track)
    band.number = ns.text(band, 15, "text", "OUTLINE")
    band.number:SetPoint("LEFT", band.track, "RIGHT", 9, 0)
    band.x = ns.sign(band, "close", 14, "soft")
    band.xSpot = CreateFrame("Frame", nil, band)
    band.xSpot:SetSize(30, 30)
    band.xSpot:SetPoint("CENTER", band.x)
    bands[#bands + 1] = band
    ns.appear(band)

    local said, inner, bare
    local function shape(wide, tall)
        inner, bare = wide or inner, tall or bare
        local high = bare + (band.track:IsShown() and FOOT or 0)
        band:SetSize(inner + 2 * FADE, high)
        for _, parts in ipairs({band.ground, band.edge}) do
            for i, part in ipairs(parts) do
                part:ClearAllPoints()
                part:SetPoint("TOPLEFT", i == 1 and 0 or i == 2 and FADE or FADE + inner, 0)
                part:SetSize(i == 2 and inner or FADE, parts == band.edge and 2 or high)
            end
        end
        band.x:SetPoint("CENTER", band, "TOPRIGHT", -FADE + 14, -18)
    end

    local function layAnswers(list, y, over)
        local total = -GAP
        for i, one in ipairs(list) do
            local answer = band.answers[i] or newAnswer(band)
            band.answers[i] = answer
            answer.button, answer.main = one.button, i == 1
            answer.word:SetText(one.word)
            answer.wide = math.ceil(answer.word:GetStringWidth())
            total = total + answer.wide + GAP
        end
        local x = -total / 2
        for i = 1, #band.answers do
            local answer, one = band.answers[i], list[i]
            for _, part in ipairs({answer.word, answer.spot}) do
                part:SetShown(one ~= nil)
                part:ClearAllPoints()
            end
            answer.under:SetShown(one ~= nil and answer.main)
            if not one then
                answer.button = nil
            elseif over then -- among the game's own things each word stays on its button
                answer.word:SetPoint("CENTER", one.button)
                answer.spot:SetPoint("TOPLEFT", one.button, 0, 4)
                answer.spot:SetPoint("BOTTOMRIGHT", one.button, 0, -4)
            else
                answer.word:SetPoint("TOP", band, "TOP", x + answer.wide / 2, y)
                local before, after = i == 1 and REACH or GAP / 2, i == #list and REACH or GAP / 2
                answer.spot:SetPoint("TOPLEFT", band, "TOP", x - before, y + ROOM)
                answer.spot:SetSize(answer.wide + before + after, ROW + 2 * ROOM)
                x = x + answer.wide + GAP
            end
        end
        return total
    end

    function band.say(what)
        local key = {what.title or "", what.more or "", what.sign or what.art or "", what.around and "around" or "", what.high or 0, what.players or 0}
        for _, one in ipairs(what.answers or {}) do
            key[#key + 1] = one.word
        end
        key = table.concat(key, "\n")
        if key == said then
            return
        end
        said = key
        band.title:SetText(what.title)
        band.more:SetText(what.more or "")
        band.kind:SetShown(what.sign ~= nil)
        band.art:SetShown(what.art ~= nil)
        if what.sign then
            ns.setSign(band.kind, what.sign)
        elseif what.art then
            band.art:SetTexture(what.art)
        end
        if what.around then
            layAnswers(what.answers, 0, true)
            shape(what.around, what.high)
            return
        end
        band.title:SetFont(ns.FONT, 20, "")
        band.title:SetWordWrap(false)
        band.title:SetWidth(0)
        local wide = band.title:GetStringWidth()
        local long = wide > 400 or what.title:find("\n")
        if long then
            band.title:SetFont(ns.FONT, 15, "")
            band.title:SetWordWrap(true)
            band.title:SetWidth(400)
            wide = math.min(math.ceil(band.title:GetStringWidth()) + 2, 400)
        end
        band.title:SetSpacing(long and 3 or 0)
        local sign = (what.sign or what.art) and not long and 29 or 0
        band.title:ClearAllPoints()
        band.title:SetPoint("TOP", sign / 2, -TOP)
        for _, picture in ipairs({band.kind, band.art}) do
            picture:ClearAllPoints()
            picture:SetPoint("RIGHT", band.title, "LEFT", -8, 0)
            picture:SetShown(picture:IsShown() and not long)
        end
        local high = TOP + math.max(band.title:GetStringHeight(), 20)
        band.more:SetWidth(400)
        band.more:ClearAllPoints()
        if what.more then
            band.more:SetPoint("TOP", 0, -high - 6)
            high = high + 6 + band.more:GetStringHeight()
        end
        local list = what.answers or {}
        local answers = layAnswers(list, -high - 12)
        if list[1] or what.players then
            high = high + 12 + ROW
        end
        band.row = high - ROW / 2
        high = high + (math.ceil((what.players or 1) / BESIDE) - 1) * STEP
        shape(math.max(INNER, wide + sign, answers, what.more and math.min(band.more:GetStringWidth(), 400) or 0), high + BOTTOM + 3)
    end

    -- told: the title says it already, so there is only the line.
    function band.time(seconds, full, told)
        local on = seconds ~= nil and seconds > 0
        local long = told and TIME or TIME - NUMBER
        if on ~= band.track:IsShown() or band.long ~= long then
            band.long = long
            band.track:SetShown(on)
            band.track:SetWidth(long)
            band.track:SetPoint("BOTTOMLEFT", band, "BOTTOM", -TIME / 2, 9)
            shape()
        end
        band.left:SetShown(on)
        band.number:SetShown(on and not told)
        band.hurry = on and seconds < 10
        if on then
            band.left:SetWidth(math.max(long * math.min(seconds / math.max(full, 0.1), 1), 0.1))
            band.number:SetText(ns.clock(seconds))
        end
    end

    -- true: is in, "no": has said no, "healer": a healer who is missing, false: anybody else who is.
    function band.marks(list)
        for i, is in ipairs(list) do
            local mark = band.players[i] or newMark(band)
            band.players[i] = mark
            mark:ClearAllPoints()
            local row = math.floor((i - 1) / BESIDE)
            local inRow = math.min(#list - row * BESIDE, BESIDE)
            mark:SetPoint("CENTER", band, "TOP", (i - row * BESIDE - (inRow + 1) / 2) * STEP, -band.row - row * STEP)
            mark.yes:SetShown(is == true)
            mark.no:SetShown(is == "no")
            mark.healer:SetShown(is == "healer")
            mark.open:SetShown(not is)
            mark:Show()
        end
        for i = #list + 1, #band.players do
            band.players[i]:Hide()
        end
    end

    -- Two questions at once: the game puts the next one right below its own window, and our band may be higher than that.
    local function place()
        local top = band.owner:GetTop()
        if not top then
            return
        end
        local low = top
        for _, other in ipairs(bands) do
            local above = other ~= band and other:IsVisible() and other.owner:GetTop()
            if above and above > top + 1 then
                low = math.min(low, (other:GetBottom() or top) - 12)
            end
        end
        if band.push ~= low - top then
            band.push = low - top
            band:ClearAllPoints()
            band:SetPoint("TOP", band.owner, "TOP", 0, band.push)
        end
    end

    function band.answer(elapsed)
        place()
        band:SetFrameLevel(math.max(band.owner:GetFrameLevel() - 1, 0)) -- a click raises the game's window
        for i, answer in ipairs(band.answers) do
            if answer.button and answer.word:IsShown() then
                local on = readable(answer.button:IsEnabled()) ~= false
                local over = on and answer.spot:IsMouseOver()
                answer.over = math.max(0, math.min(1, answer.over + (over and 1 or -1) * elapsed / 0.12))
                answer.word:SetTextColor(unpack(ns.COLORS[(answer.main or over) and "text" or "soft"]))
                answer.word:SetAlpha(on and 1 or 0.4)
                answer.under:SetWidth(answer.wide + 10 * answer.over)
                answer.under:SetAlpha(on and (over and IsMouseButtonDown("LeftButton") and 0.5 or 1) or 0.3)
                reach(answer.button, answer.spot)
            end
        end
        band.x:SetShown(band.close ~= nil and band.close:IsShown())
        if band.x:IsShown() then
            ns.tint(band.x, ns.COLORS[band.xSpot:IsMouseOver() and "text" or "soft"])
            reach(band.close, band.xSpot)
        end
        for _, part in ipairs(band.edge) do
            part:SetAlpha(band.hurry and 0.6 + 0.4 * math.sin(GetTime() * 6) or 1)
        end
    end
    shape(INNER, 90)
    band.time()
    -- Beside the game's window and never inside: whatever is in there counts when the game works out how large it has to be.
    local function follow()
        band:SetShown(owner:IsVisible())
        if owner:IsVisible() then
            band:SetParent(owner:GetParent())
            band:SetFrameStrata(owner:GetFrameStrata())
            band:SetFrameLevel(math.max(owner:GetFrameLevel() - 1, 0))
        end
    end
    owner:HookScript("OnShow", follow)
    owner:HookScript("OnHide", follow)
    follow()
    return band
end

-- Those the game asks most often in our own words, everything else in the game's.
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local inviter = {}

local function named(name, words, class)
    name = readable(name)
    if not name then
        return nil
    end
    name = strtrim(name)
    if class then
        name = C_ClassColor.GetClassColor(class):WrapTextInColorCode(name)
    end
    return name .. " " .. words
end

local function classOf(name)
    name = readable(name)
    return name and UnitExists(name) and readable(UnitClassBase(name)) or nil
end

-- What comes after an empty line is said below the title, and so is why an answer isn't open yet.
local function rest(text)
    return text and text:match("\n%s*\n%s*(.+)$")
end

local function leftOf(dialog)
    return math.max(dialog.timeleft or 0, dialog.startDelay or 0)
end

local OURS = {
    PARTY_INVITE = function(_, text)
        local class = inviter.guid and readable((select(2, GetPlayerInfoByGUID(inviter.guid))))
        return {sign = "party", title = named(inviter.name, "invites you", class), more = rest(text), words = {"Join", "Decline"}}
    end,
    DEATH = function(dialog, text)
        local waits = not dialog:GetButton(1):IsEnabled() and dialog.timeleft <= 0 and not IsFalling()
        local plain = dialog:GetButton(1):GetText() == DEATH_RELEASE
        return {art = SKULL, title = "You died", more = waits and text or nil, words = {plain and "Release" or nil, nil, nil, "Recap"}}
    end,
    CONFIRM_SUMMON = function()
        local name = C_SummonInfo.GetSummonConfirmSummoner()
        return {sign = "teleports", title = named(name, "summons you", classOf(name)), more = readable(C_SummonInfo.GetSummonConfirmAreaName()), words = {"Accept", "Decline"}}
    end,
    RESURRECT = function(dialog)
        local name = dialog.Text.text_arg1
        return {sign = "healer", title = named(name, "revives you", classOf(name)), more = "You will be weak for a while", words = {"Accept", "Decline"}}
    end,
    DUEL_REQUESTED = function(dialog)
        local name = dialog.Text.text_arg1
        return {sign = "arena", title = named(name, "wants a duel", classOf(name)), words = {"Accept", "Decline"}}
    end,
    CAMP = function()
        return {title = "Logging out", words = {nil, "Stay"}}
    end,
    QUIT = function()
        return {title = "Leaving the game", words = {"Leave now", "Stay"}}
    end,
    AREA_SPIRIT_HEAL = function(dialog)
        local left = leftOf(dialog)
        return {sign = "healer", title = left > 0 and "Back to life in " .. ns.clock(left) or "Back to life soon", told = true, words = {}}
    end,
    RECOVER_CORPSE = function(dialog)
        local left = leftOf(dialog)
        return left > 0 and {title = "Resurrect here in " .. ns.clock(left), told = true, words = {}} or {words = {}}
    end,
}
function OURS.RESURRECT_NO_SICKNESS(...)
    local what = OURS.RESURRECT(...)
    what.more = nil
    return what
end
OURS.RESURRECT_NO_TIMER = OURS.RESURRECT_NO_SICKNESS

local MORE = {"EditBox", "MoneyFrame", "MoneyInputFrame", "ItemFrame", "Dropdown", "GamepadSequence", "ExtraButton", "ProgressBarFill", "Spinner"}
local function holdsMore(dialog)
    for _, name in ipairs(MORE) do
        if dialog[name] and dialog[name]:IsShown() then
            return true
        end
    end
    return dialog.insertedFrame ~= nil and dialog.insertedFrame:IsShown()
end

local function dressPopup(dialog)
    local band, full, shown = ns.askBand(dialog), 0, nil
    band.close = dialog.CloseButton
    for _, name in ipairs({"BG", "Border", "CloseButton", "ButtonContainer"}) do
        if dialog[name] then
            dialog[name]:SetAlpha(0)
        end
    end
    local function refresh()
        local text = readable(dialog.Text:GetText())
        local more = readable(dialog.SubText:IsShown() and dialog.SubText:GetText() or nil)
        local ours = OURS[dialog.which]
        ours = ours and ours(dialog, text) or {words = {}}
        local answers = {}
        for _, button in ipairs(dialog.visibleButtons or {}) do
            answers[#answers + 1] = {button = button, word = ours.words[button:GetID()] or readable(button:GetText()) or "..."}
        end
        local around = holdsMore(dialog) or not (ours.title or text)
        for _, name in ipairs({"Text", "SubText", "ConfirmText", "AlertIcon"}) do
            dialog[name]:SetAlpha(around and 1 or 0)
        end
        if around then
            band.say({title = "", answers = answers, around = dialog:GetWidth() - 30, high = dialog:GetHeight()})
        else
            band.say({title = ours.title or strtrim(text), more = ours.title and ours.more or more, sign = ours.sign, art = ours.art, answers = answers})
        end
        local left = leftOf(dialog)
        if dialog.which ~= shown or left > full then
            full, shown = left, dialog.which
        end
        band.time(left, full, ours.told)
    end
    band:SetScript("OnHide", function() shown, full = nil, 0 end)
    band:HookScript("OnShow", refresh)
    band:SetScript("OnUpdate", function(_, elapsed)
        refresh()
        band.answer(elapsed)
    end)
end

-- A group you asked to join wants you.
local function dressListed(dialog)
    local band = ns.askBand(dialog)
    for _, region in ipairs({dialog:GetRegions()}) do
        region:SetAlpha(0)
    end
    for _, child in ipairs({dialog:GetChildren()}) do
        child:SetAlpha(0)
    end
    local function refresh()
        local answers = dialog.informational and {{button = dialog.AcknowledgeButton, word = "OK"}}
            or {{button = dialog.AcceptButton, word = "Join"}, {button = dialog.DeclineButton, word = "Decline"}}
        local role = dialog.Role:GetText()
        band.say({sign = "party", title = dialog.informational and "You are in the group" or "The group takes you",
            more = (dialog.ActivityName:GetText() or "") .. (role and "  ·  " .. role or ""), answers = answers})
    end
    band:HookScript("OnShow", refresh)
    band:SetScript("OnUpdate", function(_, elapsed)
        refresh()
        band.answer(elapsed)
    end)
end

local function dressReadyCheck(dialog)
    local band, ends, full = ns.askBand(dialog), 0, 1
    for _, region in ipairs({dialog:GetRegions()}) do
        region:SetAlpha(0)
    end
    for _, child in ipairs({dialog:GetChildren()}) do
        child:SetAlpha(0)
    end
    local events = CreateFrame("Frame")
    events:RegisterEvent("READY_CHECK")
    events:SetScript("OnEvent", function(_, _, _, seconds)
        full = readable(seconds) or 35
        ends = GetTime() + full
    end)
    local function refresh()
        local name = ReadyCheckFrame.initiator
        band.say({sign = "check", title = "Are you ready?", more = named(name, "asks", classOf(name)),
            answers = {{button = dialog.YesButton, word = "Ready"}, {button = dialog.NoButton, word = "Not ready"}}})
        band.time(ends - GetTime(), full)
    end
    band:HookScript("OnShow", refresh)
    band:SetScript("OnUpdate", function(_, elapsed)
        refresh()
        band.answer(elapsed)
    end)
end

-- The dungeon queue. The game doesn't say how long its question stands, it is always 40 seconds.
local PROPOSAL = 40
local KINDS = {[LFG_SUBTYPEID_RAID or 0] = "raid", [LFG_SUBTYPEID_FLEXRAID or 0] = "raid", [LFG_SUBTYPEID_WORLDPVP or 0] = "epic"}
function ns.dressProposal(popup)
    local band, ends = ns.askBand(popup), nil
    local ask, status = LFGDungeonReadyDialog, LFGDungeonReadyStatus
    ask:SetAlpha(0)
    status:SetAlpha(0)
    for _, child in ipairs({ask:GetChildren()}) do
        if child:GetObjectType() ~= "Button" then
            child:EnableMouse(false)
        end
    end
    local events = CreateFrame("Frame")
    events:RegisterEvent("LFG_PROPOSAL_SHOW")
    events:SetScript("OnEvent", function() ends = GetTime() + PROPOSAL end)
    local function refresh()
        local exists, _, typeID, kind, name, _, role, _, bosses, down, count = GetLFGProposal()
        if not exists then
            return
        end
        local what = {sign = KINDS[kind] or "dungeon", title = typeID == TYPEID_RANDOM_DUNGEON and "Random dungeon" or name or "Dungeon"}
        if ask:IsShown() then
            local words = {}
            if role and role ~= "NONE" and _G[role] then
                words[1] = _G[role]
            end
            if (down or 0) > 0 then
                words[#words + 1] = ("%d of %d bosses down"):format(down, math.max(bosses or 0, down))
            end
            what.more = words[1] and table.concat(words, "  ·  ") or nil
            what.answers = {{button = ask.enterButton, word = "Enter"}, {button = ask.leaveButton, word = "Leave the queue"}}
            band.close = LFGDungeonReadyDialogCloseButton
            band.say(what)
            band.marks({})
        else
            local list, into = {}, 0
            for i = 1, count or 0 do
                local _, its, _, responded, accepted = GetLFGProposalMember(i)
                list[i] = responded and (accepted or "no") or its == "HEALER" and "healer" or false
                into = into + (list[i] == true and 1 or 0)
            end
            local many = #list > ns.MOST_MARKS
            what.players, what.more = many and 0 or #list, many and ("%d of %d are in"):format(into, #list) or nil
            band.close = LFGDungeonReadyStatusCloseButton
            band.say(what)
            band.marks(many and {} or list)
        end
        band.time(ends and ends - GetTime() or nil, PROPOSAL)
    end
    band:HookScript("OnShow", refresh)
    band:SetScript("OnUpdate", function(_, elapsed)
        refresh()
        band.answer(elapsed)
    end)
end

-- The game opens it in the middle of the screen, where it covers our question and its time. Where you pull it, it stays.
function ns.placeRecap()
    local recap = DeathRecapFrame
    if not recap:IsVisible() or IsMouseButtonDown("LeftButton") then
        return
    end
    local left, low, wide, high = ns.rectOf(recap)
    local under, room
    for _, band in ipairs(bands) do
        local x, y, w, h = ns.rectOf(band)
        if x and band:IsVisible() then
            if x < left + wide and left < x + w and y - 12 < low + high - 1 and low < y + h and (not under or y < room) then
                under, room = band, y
            end
        end
    end
    if under then
        recap:ClearAllPoints()
        recap:SetPoint("TOP", under, "BOTTOM", 0, -12)
    end
end

function ns.dressAsks()
    EventUtil.ContinueOnAddOnLoaded("Blizzard_DeathRecap", function()
        DeathRecapFrame:HookScript("OnShow", ns.placeRecap)
        DeathRecapFrame:HookScript("OnUpdate", ns.placeRecap)
    end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PARTY_INVITE_REQUEST")
    events:SetScript("OnEvent", function(_, _, name, _, _, _, _, _, _, guid)
        inviter.name, inviter.guid = name, readable(guid)
    end)
    for i = 1, 4 do
        if _G["StaticPopup" .. i] then
            dressPopup(_G["StaticPopup" .. i])
        end
    end
    if LFGListInviteDialog then
        dressListed(LFGListInviteDialog)
    end
    if ReadyCheckListenerFrame then
        dressReadyCheck(ReadyCheckListenerFrame)
    end
end
