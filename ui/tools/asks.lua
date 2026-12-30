-- The game's questions as a band: every word lies on the button it stands for, two at once don't touch, whatever holds more than
-- words stays readable. SHOTS=<folder>/ draws them.
local FOREVER = os.getenv("FOREVER") == "1"
local O = os.getenv("SHOTS")
local bad = 0
local function is(what, got, want)
    if got ~= want then bad = bad + 1 print("FAIL asks " .. what .. ": " .. tostring(got) .. " ~= " .. tostring(want)) end
end
DEATH_RELEASE, TANK, HEALER, DAMAGER, TYPEID_RANDOM_DUNGEON = "Release Spirit", "Tank", "Healer", "Damage", 6
local shows = {"EditBox", "MoneyFrame", "MoneyInputFrame", "ItemFrame", "Dropdown", "GamepadSequence", "ExtraButton", "Spinner"}
for i = 1, 4 do
    local d = CreateFrame("Frame", "StaticPopup" .. i, UIParent)
    d:Hide()
    d:SetSize(320, 78)
    if i == 1 then d:SetPoint("TOP", 0, -135) else d:SetPoint("TOP", _G["StaticPopup" .. i - 1], "BOTTOM") end
    for _, name in ipairs({"BG", "CloseButton", "ButtonContainer"}) do d[name] = CreateFrame("Button", nil, d) end
    d.CloseButton:SetSize(24, 24) d.CloseButton:SetPoint("TOPRIGHT", -3, -3) d.CloseButton:Hide()
    for _, name in ipairs({"Text", "SubText", "ConfirmText"}) do d[name] = ns.text(d, 13) end
    d.AlertIcon, d.ProgressBarFill = d:CreateTexture(), d:CreateTexture()
    d.ProgressBarFill:Hide()
    for _, name in ipairs(shows) do d[name] = CreateFrame("Frame", nil, d) d[name]:Hide() end
    d.Buttons = {}
    for n = 1, 4 do
        local b = CreateFrame("Button", nil, d.ButtonContainer)
        b:SetSize(128, 21) b:SetPoint("BOTTOM", d, "BOTTOM", (n - 1.5) * 138, 16)
        b.on, b.SetText, b.GetText = true, function(self, t) self.said = t end, function(self) return self.said end
        b.IsEnabled, b.GetID = function(self) return self.on end, function() return n end
        d.Buttons[n] = b
    end
    d.GetButton = function(_, n) return d.Buttons[n] end
end
local function ask(i, which, text, words, more)
    local d = _G["StaticPopup" .. i]
    d.which, d.timeleft = which, 0
    d.Text:SetText(text) d.SubText:Hide()
    d.visibleButtons = {}
    for n = 1, 4 do
        d.Buttons[n]:SetShown(words[n] ~= nil)
        d.Buttons[n].on = true
        if words[n] then d.Buttons[n]:SetText(words[n]) table.insert(d.visibleButtons, d.Buttons[n]) end
    end
    for key, value in pairs(more or {}) do d[key] = value end
    d:Hide() d:Show()
    return d
end
local listed, ready, popup
local function plain(name, parent, buttons)
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetSize(314, 210) f:SetPoint("TOP", 0, -135)
    for _, key in ipairs(buttons) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(118, 22) b:SetPoint("BOTTOM", 0, 20)
        b.IsEnabled = function() return true end
        f[key] = b
    end
    f:Hide()
    return f
end
listed = plain("LFGListInviteDialog", nil, {"AcceptButton", "DeclineButton", "AcknowledgeButton"})
listed.ActivityName, listed.Role = ns.text(listed, 12), ns.text(listed, 12)
ReadyCheckFrame = CreateFrame("Frame", nil, UIParent) ReadyCheckFrame:SetSize(323, 112) ReadyCheckFrame:SetPoint("CENTER")
ready = plain("ReadyCheckListenerFrame", ReadyCheckFrame, {"YesButton", "NoButton"})
popup = plain("LFGDungeonReadyPopup", nil, {})
LFGDungeonReadyDialog = plain(nil, popup, {"enterButton", "leaveButton"})
LFGDungeonReadyStatus = plain(nil, popup, {})
LFGDungeonReadyDialogCloseButton, LFGDungeonReadyStatusCloseButton = CreateFrame("Button", nil, LFGDungeonReadyDialog), CreateFrame("Button", nil, LFGDungeonReadyStatus)
C_SummonInfo = {GetSummonConfirmSummoner = function() return "Ysoldee" end, GetSummonConfirmAreaName = function() return "The Deadmines" end}
GetPlayerInfoByGUID = function() return "Paladin", "PALADIN" end
C_ClassColor.GetClassColor = function() return {WrapTextInColorCode = function(_, t) return "|cfff48cba" .. t .. "|r" end, GetRGB = function() return 1, 0.5, 0.7 end} end
IsFalling = function() return false end
strtrim = strtrim or function(t) return (t:gsub("^%s+", ""):gsub("%s+$", "")) end
SlideUISettings = {welcomed = true, modules = {everyday = true}}
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)

local function send(event, ...)
    for _, one in ipairs(allobjs) do
        local call = one.scripts.OnEvent
        if call and debug.getinfo(call).source:find("/Asks.lua", 1, true) then call(one, event, ...) end
    end
end
local function bandOf(frame) for _, one in ipairs(allobjs) do if one.owner == frame and one.answers then return one end end end
local function step(frame) local band = bandOf(frame) band.scripts.OnUpdate(band, 0.1) return band end
local function draw(name) if O then svg(O .. name .. ".svg", 1.5) end end
local function words(band)
    local list = {}
    for _, answer in ipairs(band.answers) do if visible(answer.word) then list[#list + 1] = answer.word.text end end
    return table.concat(list, "|")
end
-- where a button can be clicked, on the screen
local function spot(button)
    local x, y, w, h = rect(button)
    local i = button.inset or {0, 0, 0, 0}
    return x + i[1], y + i[4], x + w - i[2], y + h - i[3]
end
local function clicks(what, band)
    local before
    for _, answer in ipairs(band.answers) do
        if visible(answer.word) then
            local x, y, w, h = rect(answer.word)
            local left, low, right, high = spot(answer.button)
            is(what .. ": " .. answer.word.text .. " answers where it stands", left <= x and right >= x + w and low <= y and high >= y + h, true)
            is(what .. ": " .. answer.word.text .. " leaves the one beside it alone", before == nil or left >= before - 0.1, true)
            before = right
        end
    end
end

local d = StaticPopup1
send("PARTY_INVITE_REQUEST", "Ysoldee", false, false, false, false, false, false, "guid")
ask(1, "PARTY_INVITE", "Ysoldee invites you to a group.\n\nAccepting will remove you from a queue.", {"Accept", "Decline"}, {timeleft = 48})
local band = step(d)
is("an invitation", band.title.text, "|cfff48cbaYsoldee|r invites you")
is("what it costs you", band.more.text, "Accepting will remove you from a queue.")
is("its answers", words(band), "Join|Decline")
is("the game's own is out of sight", d.BG.alpha == 0 and d.ButtonContainer.alpha == 0 and d.Text.alpha == 0, true)
is("how long", band.number.text, "48")
clicks("invitation", band) draw("ask1")

ask(1, "DEATH", "5 Minutes until release", {"Release Spirit", nil, nil, "Recap"}, {timeleft = 342})
band = step(d)
is("death", band.title.text .. " " .. words(band) .. " " .. band.number.text, "You died Release|Recap 5:42")
is("with the skull", visible(band.art) and not visible(band.kind), true)
clicks("death", band) draw("ask2")
ask(1, "DEATH", "You can't release in combat", {"Release Spirit", nil, nil, "Recap"}) d.Buttons[1].on = false
band = step(d)
is("why it doesn't go yet", band.more.text, "You can't release in combat")
is("and it looks like it", band.answers[1].word.alpha < 1, true)
is("no time, no line", visible(band.left) or visible(band.number), false)
ask(1, "DEATH", "5 Minutes", {"Release Spirit", "Use Soulstone", nil, "Recap"}, {timeleft = 300})
is("a soulstone", words(step(d)), "Release|Use Soulstone|Recap") clicks("soulstone", step(d))

ask(1, "CONFIRM_SUMMON", " ", {"Accept", "Cancel"}, {timeleft = 110})
is("a summon", step(d).title.text .. ", " .. step(d).more.text, "Ysoldee summons you, The Deadmines")
d.Text.text_arg1 = "Ysoldee"
ask(1, "RESURRECT_NO_TIMER", "Ysoldee wants to resurrect you", {"Accept", "Decline"}, {timeleft = 60})
is("back to life", step(d).title.text, "Ysoldee revives you")
ask(1, "QUIT", "20 seconds until exit", {"Exit now", "Cancel"}, {timeleft = 20})
is("leaving", step(d).title.text .. " " .. words(step(d)), "Leaving the game Leave now|Stay")
ask(1, "CAMP", "20 seconds until logout", {nil, "Cancel"}, {timeleft = 20})
is("logging out", words(step(d)), "Stay") clicks("logging out", step(d))

-- anything else in the game's words, a long one in smaller letters and higher
ask(1, "ABANDON_QUEST", "Abandon \"The Hunt\"?", {"Yes", "No"})
band = step(d)
local _, _, wide, high = rect(band)
is("any other question", band.title.text .. " " .. words(band), "Abandon \"The Hunt\"? Yes|No")
ask(1, "LONG", ("This will take all of your talents back and cost you a lot. "):rep(4), {"Yes, take them back", "No"})
band = step(d) local _, _, _, more = rect(band)
is("a long one is higher", more > high, true)
is("its words don't leave the dark part", rect(band.title) >= rect(band) + 100, true)
clicks("long", band) draw("ask3")
ask(1, "SHUT", "Do you want this?", {"Yes", "No"}) d.CloseButton:Show() band = step(d)
is("a cross where the game has one", visible(band.x), true)
do local x, y, w, h = rect(band.x) local left, low, right, high = spot(d.CloseButton) is("the cross closes it", left <= x and right >= x + w and low <= y and high >= y + h, true) end
d.CloseButton:Hide()

-- two at once
ask(1, "PARTY_INVITE", "x", {"Accept", "Decline"}, {timeleft = 48}) ask(2, "DUEL_REQUESTED", "x", {"Accept", "Decline"}, {timeleft = 30})
step(d) step(StaticPopup2) step(StaticPopup2)
do
    local _, low = rect(bandOf(d).number)
    local _, y, _, h = rect(bandOf(StaticPopup2))
    is("two questions don't touch", y + h < low, true)
    clicks("the second", bandOf(StaticPopup2)) draw("ask4")
end
StaticPopup2:Hide() step(d)

-- a name to type, a price: the game's own things stay, the words lie on their buttons
d.EditBox:Show()
ask(1, "DELETE_GOOD_ITEM", "Type DELETE", {"Yes", "No"}) band = step(d)
is("something to type: the game's text stays", d.Text.alpha == 1 and d.EditBox:IsShown() and band.title.text == "", true)
do local x, _, w = rect(band.answers[1].word) local bx, _, bw = rect(d.Buttons[1]) is("the word on its button", math.abs(x + w / 2 - bx - bw / 2) < 1, true) end
clicks("typing", band)
d.EditBox:Hide()
local get = d.Text.GetText
d.Text.GetText = function() return W.SECRET end
ask(1, "SECRET", "x", {"Yes", "No"})
is("what nobody may read stays the game's", pcall(step, d) and d.Text.alpha, 1)
d.Text.GetText = get
d:Hide()

listed.ActivityName:SetText("Ara-Kara") listed.Role:SetText("Healer") listed:Show() band = step(listed)
is("a listed group", band.title.text .. ", " .. band.more.text .. ", " .. words(band), "The group takes you, Ara-Kara  ·  Healer, Join|Decline")
clicks("listed", band)
listed.informational = true is("already in", words(step(listed)), "OK") listed:Hide()

ReadyCheckFrame.initiator = "Ysoldee" send("READY_CHECK", "Ysoldee", 35) ready:Show() band = step(ready)
is("a ready check", band.title.text .. ", " .. words(band) .. ", " .. band.number.text, "Are you ready?, Ready|Not ready, 35")
clicks("ready check", band) draw("ask5") ready:Hide()

-- the dungeon queue
local count, answered = 5, {true, true, nil, false, nil}
local ROLES = {"TANK", "DAMAGER", "HEALER", "DAMAGER", "DAMAGER"}
GetLFGProposal = function() return true, 1, 1, 1, "Deadmines", "x", "HEALER", false, 5, 2, count end
GetLFGProposalMember = function(i) return false, ROLES[(i - 1) % 5 + 1], 90, answered[i] ~= nil, answered[i] == true end
send("LFG_PROPOSAL_SHOW")
LFGDungeonReadyDialog:Show() popup:Show() band = step(popup)
is("a dungeon", band.title.text .. ", " .. band.more.text .. ", " .. words(band) .. ", " .. band.number.text, "Deadmines, Healer  ·  2 of 5 bosses down, Enter|Leave the queue, 40")
clicks("dungeon", band) draw("ask6")
LFGDungeonReadyDialog:Hide() LFGDungeonReadyStatus:Show() band = step(popup)
local signs = ""
for _, mark in ipairs(band.players) do if mark.shown ~= false then signs = signs .. (mark.yes.shown ~= false and "x" or mark.no.shown ~= false and "n" or mark.healer.shown ~= false and "h" or "-") end end
is("who has answered", signs .. words(band), "xxhn-") draw("ask7")
count = 25 band = step(popup)
is("a raid is counted", band.more.text, "2 of 25 are in")
-- The time stands on the dark ground, and only once.
do
    local function onDark(what, band)
        local x, y, w, h = ns.rectOf(band) local a, b, c, d = ns.rectOf(band.number)
        is(what .. ": the number is on the dark part", a >= x + 114 and a + c <= x + w - 114 + 1 and b >= y and b + d <= y + h, true)
    end
    ask(1, "DEATH", "5 Minutes", {"Release Spirit", nil, nil, "Recap"}, {timeleft = 355}) onDark("death", step(StaticPopup1))
    ask(1, "AREA_SPIRIT_HEAL", "23 seconds", {nil, "Cancel"}, {timeleft = 23})
    local band = step(StaticPopup1)
    is("the respawn says when", band.title.text, "Back to life in 23")
    is("and only once", visible(band.number), false) is("with its line", visible(band.left), true)
    ask(1, "RECOVER_CORPSE", "56 Seconds until resurrection", {"Accept"}, {timeleft = 0, startDelay = 56})
    is("at your body", step(StaticPopup1).title.text, "Resurrect here in 56") StaticPopup1.startDelay = nil
    ask(1, "RECOVER_CORPSE", "Resurrect now?", {"Accept"})
    is("then it asks", step(StaticPopup1).title.text, "Resurrect now?")
end

-- What killed you opens below the question, stays where you pull it, and makes room for a second question.
do
    ask(1, "DEATH", "You have died. Release to the nearest graveyard?", {"Release Spirit", nil, nil, "Recap"}, {timeleft = 300})
    local band = step(StaticPopup1)
    DeathRecapFrame:ClearAllPoints() DeathRecapFrame:SetPoint("CENTER", 0, 100) DeathRecapFrame:Show()
    ns.placeRecap()
    local function gap(one) local _, low = ns.rectOf(one) local _, y, _, h = ns.rectOf(DeathRecapFrame) return low - y - h end
    is("the recap is below the question", gap(band) >= 11, true)
    DeathRecapFrame:ClearAllPoints() DeathRecapFrame:SetPoint("BOTTOMLEFT", 20, 20)
    ns.placeRecap()
    is("pulled away it stays", (ns.rectOf(DeathRecapFrame)), 20)
    DeathRecapFrame:Hide()
end
if bad > 0 then os.exit(1) end
