-- Threat in WoW Forever, for groups: who has the creature. On nameplates as a word beside the bar, on the frames of your mates as a
-- line around it. The game may keep all of it secret in instances, so it goes through alphas and formatted text wherever it can.
local _, ns = ...
if not ns.forever then
    return
end
local readable = ns.readable
local TANK_FORMS = {[5] = true, [8] = true, [18] = true} -- bear, dire bear, defensive stance
local RIGHTEOUS_FURY = 25780

local tank, tankAt, fury = false, 0, false
local function isTank()
    local role = ns.saved.threatRole
    if role ~= "auto" then
        return role == "tank"
    end
    if GetTime() - tankAt > 1 then
        tankAt = GetTime()
        if ns.class == "PALADIN" and not InCombatLockdown() then
            fury = ns.ownBuff(RIGHTEOUS_FURY)
        end
        tank = fury or readable(UnitGroupRolesAssigned("player")) == "TANK" or TANK_FORMS[GetShapeshiftFormID() or 0] or false
    end
    return tank
end

-- Whether this buff is on you, in any rank. Only sure outside of fights.
function ns.ownBuff(spell)
    local name = C_Spell.GetSpellName(spell)
    return name ~= nil and C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL") ~= nil
end

function ns.threatSigns(frame)
    frame.aggro = ns.text(frame, 22, "text", "OUTLINE")
    frame.aggro:SetPoint("LEFT", frame.quest, "RIGHT", 9, 0)
    ns.tint(frame.aggro, ns.COLORS.low)
    frame.percent = ns.text(frame, 20, "text", "OUTLINE")
    frame.percent:SetPoint("LEFT", frame.quest, "RIGHT", 9, 0)
    frame.aggro:SetAlpha(0)
    frame.percent:SetAlpha(0)
end

function ns.drawThreat(frame, unit)
    frame.aggro:SetAlpha(0)
    frame.percent:SetAlpha(0)
    if not ns.saved.platesThreat or not IsInGroup() or readable(UnitIsPlayer(unit)) ~= false or readable(UnitAffectingCombat(unit)) ~= true then
        return
    end
    local has, _, share = UnitDetailedThreatSituation("player", unit)
    local known = type(has) ~= "nil"
    if isTank() then
        if readable(UnitIsTapDenied(unit)) == true then
            return -- somebody else's
        end
        frame.aggro:SetText("Lost")
        if known then
            ns.alphaFrom(frame.aggro, has, 0, 1)
        elseif UnitAffectingCombat("player") then
            frame.aggro:SetAlpha(1)
        end
    elseif known then
        frame.aggro:SetText("On you")
        ns.alphaFrom(frame.aggro, has, 1, 0)
        if type(share) ~= "nil" then
            frame.percent:SetFormattedText("%.0f%%", share)
            ns.alphaFrom(frame.percent, has, 0, 1)
        end
    end
end

-- Around a mate, once a creature is after them: a red line that glows. The glow tells it from the sharp line of your target without the
-- colour too. It fades pixel by pixel, no further out than there is room between two frames of a raid, and is made when it first shows.
-- Where the game keeps the threat secret it stays away.
local THICK, OUT, IN = 3, 6, 5
function ns.attackedLine(bar, level)
    local line = CreateFrame("Frame", nil, bar)
    line:SetAllPoints()
    line:SetFrameLevel(level)
    line:Hide()
    local function rim(out, thick, alpha) -- so many pixels outside, without the corners twice
        local far, near = ns.px(line, out), ns.px(line, out - thick)
        local parts = {}
        for i, at in ipairs({{"TOPLEFT", -far, far, "TOPRIGHT", far, near}, {"BOTTOMLEFT", -far, -near, "BOTTOMRIGHT", far, -far},
                {"TOPLEFT", -far, near, "BOTTOMLEFT", -near, -near}, {"TOPRIGHT", near, near, "BOTTOMRIGHT", far, -near}}) do
            parts[i] = line:CreateTexture(nil, "OVERLAY")
            parts[i]:SetPoint("TOPLEFT", line, at[1], at[2], at[3])
            parts[i]:SetPoint("BOTTOMRIGHT", line, at[4], at[5], at[6])
        end
        ns.paint(function()
            local red, green, blue = unpack(ns.COLORS.attack)
            for _, part in ipairs(parts) do
                part:SetColorTexture(red, green, blue, alpha)
            end
        end)
    end
    line:SetScript("OnShow", function()
        line:SetScript("OnShow", nil)
        rim(0, THICK, 1)
        for i = 1, OUT do
            rim(i, 1, 0.8 * (1 - i / (OUT + 1)) ^ 1.2)
        end
        for i = 1, IN do
            rim(-THICK - i + 1, 1, 0.45 * (1 - i / (IN + 1)) ^ 1.4)
        end
    end)
    function line:Draw(unit)
        local status = ns.saved.partyThreat and unit and UnitExists(unit) and readable(UnitThreatSituation(unit)) or 0
        line:SetShown(status > 1)
    end
    return line
end
