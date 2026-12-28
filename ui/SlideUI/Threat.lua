-- Threat in WoW Forever, for groups: who has the creature. On nameplates as a word beside the bar, on the frames of your mates as a
-- sign. The game may keep all of it secret in instances, so it goes through alphas and formatted text wherever it can.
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

-- On a mate, once a creature is after them. Where the game keeps that secret the sign stays away.
function ns.aggroSign(parent, word, size)
    local sign = ns.box(CreateFrame("Frame", nil, parent), "dark", "low")
    sign:SetFrameLevel(parent:GetFrameLevel() + 12)
    sign.text = ns.text(sign, size, "text")
    sign.text:SetPoint("CENTER")
    sign.text:SetText(word)
    sign:SetSize(math.max(size + 4, #word * size * 0.6 + 10), size + 4)
    sign:Hide()
    function sign:Draw(unit)
        local status = ns.saved.partyThreat and unit and UnitExists(unit) and readable(UnitThreatSituation(unit)) or 0
        sign:SetShown(status > 1)
    end
    return sign
end
