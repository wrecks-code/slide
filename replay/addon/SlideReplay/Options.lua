-- The small settings window, /slidereplay. Slide UI has the same two in its own settings.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROWS = {
    {key = "recording", name = "Recording", text = "Combat log in arenas and battlegrounds, and the scoreboard."},
    {key = "phone", name = "Phone alert", text = "Your phone rings when a PvP queue is ready."},
}
-- Slide's colours: paper, raised, its edge, and blue for what is on.
local PAPER, RAISED, EDGE, BLUE = {0.055, 0.059, 0.075}, {0.106, 0.114, 0.133}, {0.188, 0.204, 0.235}, {0.184, 0.42, 1}
local window

local function box(frame, fill, edge)
    frame:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
    frame:SetBackdropColor(unpack(fill))
    frame:SetBackdropBorderColor(unpack(edge or EDGE))
end

local function button(parent, width, click)
    local frame = CreateFrame("Button", nil, parent, "BackdropTemplate")
    frame:SetSize(width, 26)
    box(frame, RAISED)
    frame.label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.label:SetPoint("CENTER")
    frame:SetScript("OnClick", click)
    return frame
end

local function build()
    window = CreateFrame("Frame", "SlideReplayWindow", UIParent, "BackdropTemplate")
    window:SetSize(420, 190)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    box(window, PAPER)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    table.insert(UISpecialFrames, "SlideReplayWindow")
    -- Sign and name. The picture is 8 times as wide as high.
    local title = window:CreateTexture(nil, "ARTWORK")
    title:SetTexture("Interface\\AddOns\\SlideReplay\\name")
    title:SetSize(256, 32)
    title:SetPoint("TOPLEFT", 18, -16)
    local close = button(window, 68, function() window:Hide() end)
    close:SetPoint("TOPRIGHT", -18, -18)
    close.label:SetText("Close")
    for i, row in ipairs(ROWS) do
        local y = -74 - (i - 1) * 54
        local name = window:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        name:SetPoint("TOPLEFT", 18, y)
        name:SetText(row.name)
        local text = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        text:SetPoint("TOPLEFT", 18, y - 18)
        text:SetText(row.text)
        local switch
        local function draw()
            local on = SlideReplay.IsOn(row.key)
            box(switch, on and BLUE or RAISED, on and BLUE)
            switch.label:SetText(on and "ON" or "OFF")
        end
        switch = button(window, 58, function()
            SlideReplay.SetOn(row.key, not SlideReplay.IsOn(row.key))
            draw()
        end)
        switch:SetPoint("TOPRIGHT", -18, y)
        switch:SetScript("OnShow", draw)
    end
end

function SlideReplay_Open()
    if not window then
        build()
    end
    window:SetShown(not window:IsShown())
end

function SlideReplay.start()
    -- The last three are from when it was called Kill Window.
    SLASH_SLIDEREPLAY1, SLASH_SLIDEREPLAY2, SLASH_SLIDEREPLAY3, SLASH_SLIDEREPLAY4 = "/slidereplay", "/kwc", "/kw", "/killwindow"
    SlashCmdList.SLIDEREPLAY = SlideReplay_Open
end
