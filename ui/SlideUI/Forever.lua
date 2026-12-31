-- WoW Forever: the same addon without what only arenas need, for all nine classes. Spells have ranks there, each with an id of
-- its own, and the game marks nearly none of them as crowd control, defensive or important, so these lists name them all.
-- Enemy buffs still can't be picked by a list. A class has one spec, so icons show the class. Look for ns.forever elsewhere.
local _, ns = ...
if not ns.forever then
    return
end

-- Settings that say nothing there, left out of the pages.
ns.lacks = {platesIcon = true, meterRound = true,
    partyAttackers = true}

local LISTS = {
    control = {text = "Spells shown as crowd control on enemies.", spells = {
        676, 14251, 409495, 1265054, 1265055, 1265056, 1265057, 1265058, -- Disarm, Riposte, Chimera Shot - Scorpid, Mine!
        12809, 5246, 440488, 7922, 411688, 20253, 20614, 20615, 427746, 20511, 23694, 18498, -- warrior: Concussion Blow, Intimidating Shout, Shockwave, Charge, Intercept, Improved Hamstring and Shield Bash
        853, 5588, 5589, 10308, 20066, 2878, 5627, 10326, 20170, -- paladin: Hammer of Justice, Repentance, Turn Undead, Seal of Justice
        3355, 14308, 14309, 19503, 24394, 19306, 20909, 20910, 1242634, 19185, 1513, 14326, 14327, 19410, 19229, -- hunter: Freezing Trap, Scatter Shot, Intimidation, Counterattack, Entrapment, Scare Beast, Improved Concussive Shot and Wing Clip
        1265843, 1265878, 1265880, 1265881, 1265883, -- Web of a hunter's spider
        408, 8643, 1833, 1776, 1777, 8629, 11285, 11286, 2070, 6770, 11297, 2094, 400009, 18425, -- rogue: Kidney Shot, Cheap Shot, Gouge, Sap, Blind, Between the Eyes, Improved Kick
        8122, 8124, 10888, 10890, 15487, 15269, 9484, 9485, 10955, 605, 10911, 10912, -- priest: Psychic Scream, Silence, Blackout, Shackle Undead, Mind Control
        1277331, 1277332, 1277333, 1277334, 1277335, 1277455, -- Chastise, Confounding Flash
        118, 12824, 12825, 12826, 28270, 28271, 28272, 122, 865, 6131, 10230, 12494, 12355, 18469, -- mage: Polymorph, Frost Nova, Frostbite, Impact, Counterspell
        710, 18647, 5782, 6213, 6215, 5484, 17928, 6789, 17925, 17926, 6358, 18093, 1098, 11725, 11726, -- warlock: Banish, Fear, Howl of Terror, Death Coil, Seduction, Pyroclasm, Subjugate Demon
        5211, 6798, 8983, 2637, 18657, 18658, 339, 1062, 5195, 5196, 9852, 9853, 9005, 9823, 9827, 16922, -- druid: Bash, Hibernate, Entangling Roots, Pounce, Starfire
        25999, 19975, 19974, 19973, 19972, 19971, 19970, 19675, -- Boar Charge, Nature's Grasp, Feral Charge
        1238289, -- shaman: Earthbound
        20549, -- War Stomp
    }},
    debuffs = {spells = {
        3034, 14279, 14280, -- Viper Sting
        8647, 8649, 8650, 11197, 11198, -- Expose Armor
    }},
    slows = {spells = {
        5116, 2974, 14267, 14268, 27633, 1310180, 3674, 14296, 13810, -- hunter: Concussive Shot, Wing Clip, Black Arrow, Frost Trap
        1264735, 1264736, 1264739, 1264741, 1264742, 1265038, 1265039, 1265040, 1265041, 1265042, -- the hunter's pets
        3409, 11201, 25809, 398196, -- rogue: Crippling Poison, Quick Draw
        116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304, 401502, 1237312, 1237313, 440809, 412532, -- mage: Frostbolt and what is like it
        120, 8492, 10159, 10160, 10161, 11113, 13018, 13019, 13020, 13021, -- Cone of Cold, Blast Wave
        12484, 6136, 7321, 15850, 16927, 18101, 20005, 1296223, -- Chilled
        1715, 7372, 7373, 12323, 23600, 12705, -- warrior: Hamstring, Piercing Howl, Long Daze
        8056, 8058, 10472, 10473, 8034, 8037, 10458, 16352, 16353, 3600, -- shaman: Frost Shock, Frostbrand, Earthbind
        18223, 18118, 15407, 17311, 17312, 17313, 17314, 18807, -- warlock and priest: Curse of Exhaustion, Aftermath, Mind Flay
        470265, 1225428, 1604, 13496, 15571, -- Avenger's Shield, dazed
    }},
    friends = {text = "Protection on you and your group.", spells = {
        871, 12976, 18499, -- warrior: Shield Wall, Last Stand, Berserker Rage
        642, 1020, 498, 5573, 1022, 5599, 10278, 1044, 6940, 20729, 1311015, -- paladin: Divine Shield and Protection, the Blessings, Templar's Bulwark
        19263, 26064, -- hunter: Deterrence, Shell Shield
        5277, 400012, -- rogue: Evasion, Blade Dance
        402004, 425294, 6346, -- priest: Pain Suppression, Dispersion, Fear Ward
        408696, -- shaman: Spirit of the Alpha
        11958, 11426, 13031, 13032, 13033, 1463, 8494, 8495, 10191, 10192, 10193, -- mage: Ice Block, Ice Barrier, Mana Shield
        543, 8457, 8458, 10223, 10225, 6143, 8461, 8462, 10177, 28609, -- Fire Ward, Frost Ward
        7812, 19438, 19440, 19441, 19442, 19443, 6229, 11739, 11740, 28610, -- warlock: Sacrifice, Shadow Ward
        22812, 22842, 22845, -- druid: Barkskin, Frenzied Regeneration
    }},
    burst = {text = "Your own big cooldowns, shown while they run.", spells = {
        12328, 1719, 20230, -- warrior: Death Wish, Recklessness, Retaliation
        407788, 20216, -- paladin: Avenging Wrath, Divine Favor
        19574, 3045, -- hunter: Bestial Wrath, Rapid Fire
        13877, 13750, 14177, -- rogue: Blade Flurry, Adrenaline Rush, Cold Blood
        10060, 14751, -- priest: Power Infusion, Inner Focus
        16188, 17116, 16166, 425336, -- shaman and druid: Nature's Swiftness, Lightning Mastery, Rage of the Farseer
        12042, 12043, 11129, 425121, -- mage: Arcane Power, Presence of Mind, Combustion, Icy Veins
        18288, 425463, -- warlock: Amplify Curse, Demonic Grace
        417141, 29166, -- druid: Berserk, Innervate
    }},
    hots = {text = "Your heals and shields that are shown under the party frames.", spells = {
        774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299, -- druid: Rejuvenation
        8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858, 408124, 408120, 1238214, 1238215, 740, 8918, 9862, 9863, -- Regrowth, Lifebloom, Wild Growth, Tranquility
        139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315, -- priest: Renew
        425268, 425269, 425270, 425271, 425272, 425273, 425274, 425275, 425276, 425277,
        17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, -- Power Word: Shield
        401859, 401863, 1240826, 1240827, 7001, 27873, 27874, -- Prayer of Mending, Lightwell
        412020, 412019, -- paladin: Flash of Light, Sacred Shield
        408521, 1239242, 1239243, 408514, 408519, -- shaman: Riptide, Earth Shield
        412510, -- mage: Mass Regeneration
    }},
    kicks = {spells = {
        72, 1671, 1672, 6552, 6554, 425609, -- Shield Bash, Pummel, Rebuke
        1766, 1767, 1768, 1769, 15487, 2139, 19244, 19647, -- Kick, Silence, Counterspell, Spell Lock
        8042, 8044, 8045, 8046, 10412, 10413, 10414, -- Earth Shock
        16979, -- Feral Charge
    }},
    procs = {text = "Extra spells that light up in a fight when you can press them. Buff procs are added automatically.", spells = {
        7384, 7887, 11584, 11585, 6572, 6574, 7379, 11600, 11601, 25288, -- warrior: Overpower, Revenge
        5308, 20647, 20658, 20660, 20661, 20662, 402927, -- Execute, Victory Rush
        24275, 24274, 24239, -- paladin: Hammer of Wrath
        1495, 14269, 14270, 14271, 19306, 20909, 20910, 1242634, -- hunter: Mongoose Bite, Counterattack
        14251, -- rogue: Riposte
    }},
}
for _, list in ipairs(ns.LISTS) do
    local here = LISTS[list.key]
    if here then
        list.spells, list.text = here.spells, here.text or list.text
    end
end

-- The game lights up no buttons there, and in a fight no addon may read your buffs. So it fills these icons itself:
-- buff = the proc, press = the spell to show in its place, stacks = it adds up.
ns.PROC_BUFFS = ({
    PALADIN = {{buff = 437063, press = 635}}, -- Infusion of Light
    HUNTER = {{buff = 415407}}, -- Rapid Killing
    ROGUE = {{buff = 14143}, {buff = 1329326, press = 8676}}, -- Remorseless, Ambush without stealth after Ghostly Strike
    PRIEST = {{buff = 1284536, press = 15237}}, -- Holy Purpose
    SHAMAN = {{buff = 408505, press = 403, stacks = true}, {buff = 16246}}, -- Maelstrom Weapon, Clearcasting
    MAGE = {{buff = 48108, press = 11366}, {buff = 400625, stacks = true}, {buff = 400589, press = 5143}, {buff = 400670, stacks = true}, {buff = 12536}}, -- Hot Streak, Heating Up, Missile Barrage, Fingers of Frost, Clearcasting
    WARLOCK = {{buff = 17941, press = 686}, {buff = 440873, press = 6353}}, -- Shadow Trance, Decimation
    DRUID = {{buff = 16870}, {buff = 408255, press = 2912, stacks = true}}, -- Clearcasting, Eclipse
})[ns.class or select(2, UnitClass("player"))]

-- What the preview shows of your class: three spells to press.
ns.PRESS = ({
    WARRIOR = {7384, 5308, 6572}, PALADIN = {24275, 879, 20271}, HUNTER = {1495, 19434, 2973}, ROGUE = {14251, 1752, 2098}, PRIEST = {8092, 585, 589},
    SHAMAN = {8042, 403, 8050}, MAGE = {2136, 133, 5143}, WARLOCK = {17877, 686, 348}, DRUID = {5176, 8921, 1082},
})[ns.class or select(2, UnitClass("player"))]
-- Two of a class's own heals and something it could dispel, for the preview of the party frames.
ns.TENDED = {DRUID = {774, 8936, 589}, PRIEST = {139, 17, 980}, PALADIN = {412020, 412019, 589}, SHAMAN = {408521, 408514, 980}}

-- Kicks everywhere wait for this. Of the ranks only the highest one counts: the lists run from low to high.
local readable = ns.readable
local kicks, kicksAt, onGlobal = {}, nil, {}
local function kickList()
    local chosen, list = ns.spells("kicks"), {}
    for _, spell in ipairs(LISTS.kicks.spells) do
        if chosen[spell] then
            list[#list + 1], chosen[spell] = spell, nil
        end
    end
    for spell in pairs(chosen) do -- added by you
        list[#list + 1] = spell
    end
    return list
end
function ns.kickReady(unit)
    if not kicksAt or GetTime() - kicksAt > 2 then
        kicksAt = GetTime()
        local best = {}
        for _, spell in ipairs(kickList()) do
            if ns.known(spell) then
                best[C_Spell.GetSpellName(spell) or spell] = spell
            end
        end
        wipe(kicks)
        for _, spell in pairs(best) do
            kicks[#kicks + 1] = spell
        end
    end
    local ready
    for _, spell in ipairs(kicks) do
        local info = C_Spell.GetSpellCooldown(spell)
        if not info or readable(info.isActive) ~= true or onGlobal[spell] == true then
            if unit and readable(C_Spell.IsSpellInRange(spell, unit)) ~= false then
                return true, spell
            end
            ready = true
        end
        ready = ready or false
    end
    return ready
end
local events = CreateFrame("Frame")
events:RegisterEvent("SPELL_UPDATE_COOLDOWN") -- only here the game tells the global cooldown apart
events:SetScript("OnEvent", function()
    for _, spell in ipairs(kicks) do
        local info = C_Spell.GetSpellCooldown(spell)
        onGlobal[spell] = info ~= nil and readable(info.isOnGCD) == true
    end
end)

-- The level: "12", "12+" for an elite, "12R" for a rare one, "??" when it is far above you.
local SIGNS = {elite = "+", rareelite = "R+", rare = "R", worldboss = "+"}
function ns.levelText(unit)
    local level = readable(UnitLevel(unit))
    if not level then
        return ""
    end
    return (level > 0 and level or "??") .. (SIGNS[readable(UnitClassification(unit)) or ""] or "")
end

-- The colours the game has for quests: grey gives nothing any more, red is far above you. Whose level the game keeps to itself gets a
-- red "??" on a unit frame and a skull on a nameplate, where two question marks would be lost.
local SKULL = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:24:24|t"
local function levelColor(unit)
    if readable(UnitCanAttack("player", unit)) ~= true then
        return ns.COLORS.text
    elseif readable(UnitIsTrivial(unit)) == true then
        return ns.COLORS.soft
    end
    local level = readable(UnitLevel(unit))
    if not level then
        return ns.COLORS.text
    end
    local color = GetCreatureDifficultyColor(level > 0 and level or 99)
    if color.r > 0.9 and color.g < 0.3 then
        return ns.COLORS.attack -- the game's red is too dark on a picture
    end
    return {color.r, color.g, color.b}
end

-- A mate or another player with your own level gets no number: at the highest one it would be the same everywhere. Your own stays until then.
local function saysNothing(unit)
    if unit == "player" then
        return GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
    end
    local level = readable(UnitLevel(unit))
    return readable(UnitIsPlayer(unit)) == true and level ~= nil and level == readable(UnitLevel("player"))
end

-- The level as a plain number, as wide as what it says, so what stands beside it is as close as it looks. framed: on a unit frame,
-- where it lies on a picture and is left out when it says nothing.
local framedBoxes = {}
function ns.levelBox(parent, height, framed)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(height * 2, height)
    box.text = ns.text(box, height, "text", framed and "THICKOUTLINE" or "OUTLINE")
    box.text:SetPoint("RIGHT")
    box:Hide()
    local function fit()
        box:SetWidth(math.max(box.text:GetStringWidth(), 1))
    end
    function box:Draw(unit)
        box.unit = unit
        local text = unit and not (framed and saysNothing(unit)) and ns.levelText(unit) or ""
        box.text:SetText((text:gsub("^%?%?.*", framed and "??" or SKULL)))
        ns.tint(box.text, text ~= "" and levelColor(unit) or ns.COLORS.text)
        box:SetShown(text ~= "")
        fit()
    end
    function box:Sample(text)
        box.unit = nil
        box.text:SetText(text)
        ns.tint(box.text, ns.COLORS.text)
        box:Show()
        fit()
    end
    if framed then
        framedBoxes[#framedBoxes + 1] = box
    end
    return box
end

-- With your next level others have your own, or no longer.
local grown = CreateFrame("Frame")
grown:RegisterUnitEvent("UNIT_LEVEL", "player")
grown:SetScript("OnEvent", function()
    for _, box in ipairs(framedBoxes) do
        if box.unit and UnitExists(box.unit) then
            box:Draw(box.unit)
        end
    end
end)

-- A hunter shoots from 8 yards on and hits up to 5. Between the two nothing works: true if the unit stands there. No spell reaches
-- just that far, so an item stands in for it.
local SHOT, STRIKE, TEN_YARDS = 75, 2973, 9606
function ns.isTooNear(unit)
    return ns.class == "HUNTER" and readable(C_Spell.IsSpellInRange(SHOT, unit)) == false
        and readable(C_Spell.IsSpellInRange(C_Spell.GetSpellName(STRIKE) or STRIKE, unit)) == false
        and readable(C_Item.IsItemInRange(TEN_YARDS, unit)) == true
end

-- Your shot, grey and crossed out.
function ns.nearSign(parent, size)
    local sign = ns.flatIcon(parent, size)
    sign.art:SetTexture(C_Spell.GetSpellTexture(SHOT))
    sign.art:SetDesaturated(true)
    ns.cross(sign, size)
    sign:Hide()
    return sign
end

-- What macros can end: Ice Block, Divine Shield, Divine Protection, Blessing of Protection.
ns.ENDS = "11958 642 1020 498 5573 1022 5599 10278"
ns.BURSTS = "" -- its list has the buttons themselves

-- As in Spells.lua, made by tools/aims.py.
-- AIMS BEGIN
ns.AIMS = {
    both = "527 988 1130 1462 2096 10909 14323 14324 14325 19505 19731 19734 19736 20473 20929 20930 401558 402174 1240720 1240721 1311606 1316995",
    dead = "2006 2008 2010 7328 10322 10324 10880 10881 20484 20609 20610 20739 20742 20747 20748 20770 20772 20773 20776 20777",
    enemy = "53 67 72 75 78 100 116 118 133 143 145 172 205 284 285 339 348 355 370 403 408 421 453 529 548 585 589 591 594 598 603 605 676 678 679 680 686 689 694 695 699 702 703 704 705 707 709 710 769 770 772 778 779 780 781 837 845 853 879 915 921 930 943 970 980 984 992 1004 1010 1014 1062 1079 1082 1088 1094 1098 1106 1108 1120 1464 1495 1513 1515 1608 1671 1672 1714 1715 1742 1752 1753 1754 1755 1756 1757 1758 1759 1760 1766 1767 1768 1769 1776 1777 1822 1823 1824 1833 1866 1943 1966 1978 2070 2094 2098 2136 2137 2138 2139 2495 2589 2590 2591 2637 2643 2649 2767 2860 2878 2908 2912 2941 2943 2944 2948 2973 2974 3009 3010 3029 3034 3043 3044 3110 3140 3674 3716 5116 5138 5143 5144 5145 5171 5176 5177 5178 5179 5180 5195 5196 5201 5211 5221 5246 5308 5569 5570 5588 5589 5614 5615 5627 5676 5782 6041 6060 6178 6205 6213 6215 6217 6222 6223 6226 6353 6358 6360 6546 6547 6548 6552 6554 6572 6574 6760 6761 6762 6768 6770 6774 6780 6785 6787 6789 6795 6798 6800 6807 6808 6809 7322 7369 7371 7372 7373 7379 7384 7386 7400 7402 7405 7641 7646 7648 7651 7658 7659 7799 7800 7801 7802 7809 7810 7811 7813 7814 7815 7816 7887 8012 8042 8044 8045 8046 8050 8052 8053 8056 8058 8092 8102 8103 8104 8105 8106 8129 8131 8192 8288 8289 8380 8400 8401 8402 8406 8407 8408 8412 8413 8416 8417 8444 8445 8446 8621 8623 8624 8629 8631 8632 8633 8637 8639 8640 8643 8647 8649 8650 8676 8721 8724 8725 8820 8905 8921 8924 8925 8926 8927 8928 8929 8949 8950 8951 8955 8972 8983 8992 8998 9000 9005 9007 9035 9484 9485 9492 9493 9745 9749 9752 9754 9823 9824 9826 9827 9829 9830 9833 9834 9835 9849 9850 9852 9853 9866 9867 9875 9876 9880 9881 9892 9894 9896 9901 9904 9907 9908 9912 10148 10149 10150 10151 10179 10180 10181 10197 10199 10205 10206 10207 10211 10212 10308 10312 10313 10314 10326 10332 10333 10391 10392 10412 10413 10414 10447 10448 10472 10473 10605 10797 10874 10875 10876 10892 10893 10894 10911 10912 10933 10934 10945 10946 10947 10953 10955 11197 11198 11267 11268 11269 11273 11274 11275 11279 11280 11281 11285 11286 11289 11290 11293 11294 11297 11299 11300 11303 11366 11564 11565 11566 11567 11572 11573 11574 11578 11584 11585 11596 11597 11600 11601 11604 11605 11608 11609 11659 11660 11661 11665 11667 11668 11671 11672 11675 11699 11700 11703 11704 11707 11708 11711 11712 11713 11717 11719 11725 11726 11762 11763 11774 11775 11778 11779 11780 11784 11785 12294 12355 12484 12494 12505 12522 12523 12524 12525 12526 12705 12723 12809 12824 12825 12826 13481 13549 13550 13551 13552 13553 13554 13555 13797 13977 14183 14251 14260 14261 14262 14263 14264 14265 14266 14267 14268 14269 14270 14271 14272 14273 14274 14278 14279 14280 14281 14282 14283 14284 14285 14286 14287 14296 14298 14299 14300 14301 14326 14327 14914 14916 14917 14918 14919 14920 14921 15207 15208 15261 15262 15263 15264 15265 15266 15267 15286 15407 15487 15629 15630 15631 15632 16511 16697 16827 16828 16829 16830 16831 16832 16979 17253 17255 17256 17257 17258 17259 17260 17261 17311 17312 17313 17314 17364 17877 17919 17920 17921 17922 17923 17924 17925 17926 17962 18093 18223 18265 18647 18657 18658 18807 18809 18867 18868 18869 18870 18871 18879 18880 18881 18930 18931 18932 19185 19244 19249 19251 19252 19253 19254 19276 19277 19278 19279 19280 19281 19282 19283 19284 19285 19296 19299 19302 19303 19304 19305 19306 19434 19503 19647 19801 20066 20183 20184 20185 20186 20187 20188 20252 20271 20280 20281 20282 20283 20284 20285 20286 20300 20301 20302 20303 20344 20345 20346 20354 20355 20411 20412 20413 20414 20425 20467 20559 20560 20569 20616 20617 20647 20658 20660 20661 20662 20736 20900 20901 20902 20903 20904 20909 20910 20961 20962 20963 20964 20965 20966 20967 20968 21551 21552 21553 22568 22827 22828 22829 22959 23881 23892 23893 23894 23922 23923 23924 23925 24118 24119 24120 24239 24274 24275 24394 24423 24530 24577 24578 24579 24583 24586 24587 24640 24844 24974 24975 24976 24977 25008 25009 25010 25011 25012 25286 25288 25295 25298 25300 25302 25304 25306 25307 25309 25311 25345 25902 25911 25912 25997 26177 26178 26179 26201 26363 26364 26365 26366 26367 26369 26370 27685 28270 28271 28272 28377 28378 28379 28380 28381 28382 29228 31016 31018 398196 399956 399960 399961 399985 399986 400009 400012 400574 400610 400613 400614 400616 400618 400619 400620 400621 400622 400623 400640 401502 401556 401955 401977 402668 402799 402911 402927 403196 403228 403629 403677 403685 403686 403687 403688 403689 403828 403835 403839 403840 403841 403842 403843 403844 403848 403851 403852 407632 407799 407803 407995 408439 408440 408441 408442 408443 408472 408473 408474 408475 408477 408479 408481 408482 408484 408490 408507 409337 409433 409493 409495 409691 409693 409748 409750 409751 409752 409754 409755 410176 411128 412532 412758 412788 413259 414644 414647 414684 414687 414689 415068 415069 415070 415071 415072 415073 415320 415335 415336 415337 415338 415340 415341 415342 415343 417157 424785 424799 424919 425012 425013 425124 425204 425609 425711 425728 425729 425730 425732 425733 425734 425735 425736 425737 426241 426245 426246 426247 426320 426325 426331 427742 427744 427745 427746 428878 429765 431655 438040 439753 439756 440658 440677 440892 444678 444681 1225228 1235826 1235827 1237312 1237313 1238069 1238070 1238122 1239696 1239697 1239699 1239700 1240044 1240045 1240046 1240047 1240193 1241582 1241584 1241585 1241586 1241588 1241590 1242634 1264478 1264479 1264480 1264481 1264482 1264494 1264497 1264498 1264501 1264502 1264735 1264736 1264739 1264741 1264742 1264758 1264927 1264929 1264930 1264933 1265038 1265039 1265040 1265041 1265042 1265054 1265055 1265056 1265057 1265058 1265065 1265066 1265067 1265068 1265069 1265843 1265878 1265880 1265881 1265883 1265899 1265901 1265902 1265903 1265904 1277331 1277332 1277333 1277334 1277335 1293241 1293525 1293526 1293527 1293812 1293813 1293817 1293818 1299332 1309595 1309633 1309635 1309636 1310222 1310687 1310785 1310786 1310994 1311676 1311677 1311680 1312002 1316697 1316709 1317257 1325756 1325757 1325758 1326079 1326080 1326081 1326082 1328616 1328617 1328618 1329283 1329549",
    friend = "17 131 132 139 331 332 467 475 526 528 546 547 552 592 600 604 633 635 639 647 774 782 913 939 959 976 1008 1022 1026 1042 1044 1058 1064 1075 1126 1152 1243 1244 1245 1430 1459 1460 1461 2050 2052 2053 2054 2055 2060 2061 2090 2091 2782 2791 2800 2870 2893 2970 3137 3472 3627 3747 4987 5185 5186 5187 5188 5189 5232 5234 5599 5697 6063 6064 6065 6066 6074 6075 6076 6077 6078 6346 6756 6778 7001 8004 8005 8008 8010 8450 8451 8455 8903 8907 8910 8914 8936 8938 8939 8940 8941 8946 9472 9473 9474 9750 9756 9758 9839 9840 9841 9856 9857 9858 9884 9885 9888 9889 9910 10060 10156 10157 10169 10170 10173 10174 10278 10310 10328 10329 10395 10396 10466 10467 10468 10622 10623 10898 10899 10900 10901 10915 10916 10917 10927 10928 10929 10937 10938 10957 10958 10963 10964 10965 11743 14752 14818 14819 16177 18562 19740 19742 19750 19834 19835 19836 19837 19838 19850 19852 19853 19854 19939 19940 19941 19942 19943 19968 19980 19981 19982 19993 20217 25290 25291 25292 25297 25299 25314 25315 25357 25903 25913 25914 27841 27873 27874 29166 401417 401462 401859 401863 402004 407784 408124 408247 408514 408519 408521 408696 412019 412020 414683 415236 425268 425269 425270 425271 425272 425273 425274 425275 425276 425277 425874 458856 1239242 1239243 1240826 1240827 1277462 1277634 1277638 1277639 1277640 1310911 1311590 1311595 1313342 1313343 1313344 1313345 1313346 1313348 1313349 1313350 1313351 1313352 1328548",
    ground = "10 1122 1510 1543 1725 2120 2121 5740 6141 6196 6197 6219 8422 8423 8427 10185 10186 10187 10215 10216 11677 11678 14294 14295 16914 17401 17402 415242 417148 425207 440809 1221404",
    none = "126 136 596 698 755 996 1002 1747 1748 1749 1750 1751 1842 1853 2641 2975 2976 2977 2980 2981 2982 3111 3661 3662 3666 3667 3698 3699 3700 4195 4196 4197 4198 4199 4200 4201 4202 5048 5049 6991 7370 7804 7805 7812 10059 10960 10961 11416 11417 11418 11419 11420 11693 11694 11695 11766 11767 12536 13163 13535 13542 13543 13544 14922 14923 14924 14925 14926 14927 16698 17254 17262 17263 17264 17265 17266 17267 17268 17767 17850 17851 17852 17853 18540 18541 18662 18788 19028 19438 19440 19441 19442 19443 19574 19577 21562 21564 21849 21850 23028 23100 23111 23112 23146 23149 23150 23161 23163 23166 23167 23759 24406 24424 24440 24441 24451 24454 24455 24463 24464 24475 24476 24477 24478 24490 24494 24495 24508 24509 24510 24511 24512 24513 24514 24515 24516 24529 24547 24556 24557 24558 24559 24560 24561 24562 24580 24581 24582 24584 24588 24589 24597 24599 24607 24608 24609 24631 24632 24641 24845 25013 25014 25015 25016 25017 25077 25316 25782 25894 25898 25916 25918 26065 26094 26184 26185 26186 26189 26190 26202 26332 27681 27683 28343 29077 401946 402284 402289 402789 408120 408245 408341 408342 408343 408344 408345 409333 409379 409494 412510 413260 425463 426301 437009 437138 437169 440802 444680 444682 461475 1237948 1237949 1237950 1237951 1238214 1238215 1240723 1240724 1240727 1240730 1264456 1264727 1264729 1264730 1264731 1264732 1264745 1264749 1264750 1264751 1264752 1264937 1264939 1264970 1264971 1264972 1265043 1265045 1265046 1265047 1265048 1265059 1265060 1265061 1265062 1265064 1265831 1265833 1265834 1265835 1265836 1265887 1265888 1265890 1265891 1265892 1265907 1265908 1265909 1265911 1265913 1278934 1310617 1310725 1316991 1316993",
    others = "2947 6940 8316 8317 11770 11771 19752 20729 1277370 1277371 1277372 1277374 1277376 1277377 1277378",
}
-- AIMS END

-- What shares its diminishing returns there, for tooltips: every rank, and the button as well as what it casts. Blind, Death Coil and
-- Disarm have none. From the table SpellCategories of the game: tools/returns.py compares it.
local RETURNS = {
    {"stuns", {100, 853, 1833, 5211, 5588, 5589, 6178, 6798, 8983, 9005, 9823, 9827, 10308, 11578, 12809, 19577, 20252, 20549, 20616, 20617, 24394, 412788, 427745, 427746, 440488, 1264478, 1264479, 1264480, 1264481, 1264482}},
    {"no other stun", {408, 8643, 400009}},
    {"stuns that come by chance", {11103, 12355, 15268, 15323, 15324, 15325, 15326, 16850, 18093, 19407, 20164}},
    {"incapacitates", {118, 710, 1499, 1776, 1777, 2070, 2637, 4511, 6770, 8629, 9484, 9485, 10955, 11285, 11286, 11297, 12824, 12825, 12826, 14310, 14311, 18647, 18657, 18658, 19503, 20066, 28270, 28271, 28272, 1277331, 1277332, 1277333, 1277334, 1277335, 1277455}},
    {"fears", {1513, 2878, 5246, 5484, 5627, 5782, 6213, 6215, 6358, 8122, 8124, 10326, 10888, 10890, 14326, 14327, 17928}},
    {"mind control", {605, 1098, 10911, 10912, 11725, 11726}},
    {"silences", {11255, 12311, 13754, 15487}},
    {"roots", {122, 339, 865, 1062, 5195, 5196, 6131, 9852, 9853, 10230, 16689, 16810, 16811, 16812, 16813, 17329, 1265843, 1265878, 1265880, 1265881, 1265883, 1265887, 1265888, 1265890, 1265891, 1265892}},
    {"roots that come by chance", {11071, 12289, 12494, 19185, 19228, 19306, 20909, 20910, 1242634}},
}
local wordsOf = {}
for _, kind in ipairs(RETURNS) do
    for _, spell in ipairs(kind[2]) do
        wordsOf[spell] = kind[1]
    end
end
function ns.returnWords(spell)
    return wordsOf[spell]
end
-- Those the game has a picture for. The others show the spell itself.
local KINDS = {stuns = "Stun", incapacitates = "Incapacitate", fears = "Disorient", silences = "Silence", roots = "Root"}
function ns.returnKind(spell)
    return Enum.SpellDiminishCategory[KINDS[wordsOf[spell] or ""] or ""]
end
