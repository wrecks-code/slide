-- Every spell list of the suite, in one place: after a patch only this file changes. The pages of the settings that show them add
-- and removes single spells on top of it.
-- What the game itself marks as crowd control, big or external defensive or important needs no list and follows patches by
-- itself. These are the gaps. On enemies a list can only pick debuffs, on you and your team only buffs: enemy buffs without
-- a mark, like Power Infusion, can't be shown by any addon. tools/spells.py says after a patch what changed for the lists.
local _, ns = ...

ns.LISTS = {
    {key = "control", name = "Crowd control", text = "Counts as crowd control on enemies, beside what the game knows.", spells = {
        207777, -- Dismantle
        236077, -- Disarm
        233759, -- Grapple Weapon
        407031, 407032, -- Sticky Tar Bomb
        209749, -- Faerie Swarm
        383005, -- Chrono Loop
    }},
    {key = "debuffs", name = "Debuffs", text = "Debuffs worth knowing, shown on enemy nameplates.", spells = {
        212182, 359053, -- Smoke Bomb
        356723, -- Scorpid Venom
        77606, -- Dark Simulacrum
        372048, -- Oppressing Roar
        410201, -- Searing Glare
        236273, -- Duel
    }},
    {key = "slows", name = "Slows", text = "Shown on enemy nameplates, whoever put them there.", spells = {
        5116, 195645, 135299, -- hunter
        45524, 444826, 444828, 211793, 279303, 273977, 204206, 207167, -- death knight
        3409, 115196, 206760, 185763, 26679, 467745, -- rogue
        120, 212792, 205708, 31589, 391104, 59638, 228354, 157981, 2120, 236299, 12486, -- mage
        1715, 12323, 435203, 424597, -- warrior
        116095, 121253, 123586, 201787, 392983, -- monk
        3600, 196840, 51490, 147732, 1251059, -- shaman
        334275, 15407, -- warlock, priest
        50259, 61391, 58180, 345209, 127797, 1280213, -- druid
        183218, 255937, 255941, 403695, 205273, -- paladin
        370898, 368970, 198813, 204843, 213405, 1604, -- evoker, demon hunter, dazed
    }},
    {key = "friends", name = "Defensives", text = "Shown on you and your team, beside the big ones the game knows.", spells = {
        410358, 145629, 49039, 410305, -- death knight: Anti-Magic Shell on others and Zone, Lichborne, Bloodforged Armor
        209426, 354610, 206804, -- demon hunter: Darkness, Glimpse, Rain from Above
        61336, 22842, 473909, 354704, 740, -- druid: Survival Instincts, Frenzied Regeneration, Ancient of Lore, Grove Protection, Tranquility
        374227, 363534, 370960, 378464, 378441, -- evoker: Zephyr, Rewind, Emerald Communion, Nullifying Shroud, Time Stop
        202748, -- hunter: Survival Tactics
        414664, -- mage: Mass Invisibility
        209584, 202162, 353319, 354540, 353362, -- monk: Zen Focus Tea, Avert Harm, Peaceweaver, Nimble Brew, Dematerialize
        86659, 228050, 210256, 31821, 403876, 389539, -- paladin: Ancient Kings, Forgotten Queen, Sanctuary, Aura Mastery, Divine Protection, Sentinel
        421453, 81782, 289655, 114214, 1246965, 408558, 215769, -- priest: Ultimate Penitence, Barrier, Sanctified Ground, Angelic Bulwark, Psychic Shroud, Phase Shift, Spirit of Redemption
        5277, 45182, -- rogue: Evasion, Cheating Death
        325174, 378078, 409293, 8178, -- shaman: Spirit Link, Spiritwalker's Aegis, Burrow, Grounding
        108416, 212295, -- warlock: Dark Pact, Nether Ward
        97463, 12975, 23920, 147833, 213871, 424655, 1244091, 1251390, 1285978, 384100, 1219209, -- warrior: Rallying Cry, Last Stand, Spell Reflection, Intervene, Bodyguard, Safeguard, Interpose, Berserker Shout and Roar
    }},
    {key = "burst", name = "Cooldowns", text = "Yours that show while they run, beside those the game knows.", spells = {
        1719, -- Recklessness
        1235391, 42650, -- Dark Transformation, Army of the Dead
        395296, -- Ebon Might
        10060, 200183, -- Power Infusion, Apotheosis
        442726, -- Malevolence
        191634, -- Stormkeeper
        117679, -- Tree of Life
        322118, 325197, -- Yu'lon, Chi-Ji
        1249658, 81256, -- Breath of Sindragosa, Dancing Rune Weapon
        162264, -- Metamorphosis (Havoc), also the short one of Eye Beam
        394095, -- Kingsbane: Deathmark itself lies on the enemy
        1247908, -- Splinterstorm: Ray of Frost has no buff
        204361, 204362, -- Bloodlust and Heroism of shamans in arenas
    }},
    {key = "hots", name = "Heals", text = "Your own heals, shown under the frames of your team.", spells = {
        774, 155777, 33763, 188550, 290754, 8936, 48438, 102351, 102352, 207386, -- druid: Rejuvenation and Germination, Lifebloom, Regrowth, Wild Growth, Cenarion Ward, Spring Blossoms
        194384, 139, 41635, 17, -- priest: Atonement, Renew, Prayer of Mending, Power Word: Shield
        156322, 53563, 156910, 200025, 1244893, 432496, 432607, -- paladin: Eternal Flame, the beacons, Holy Bulwark
        61295, 974, 383648, 444490, -- shaman: Riptide, Earth Shield, Hydrobubble
        119611, 124682, 115175, 406139, 406220, 1260681, 325209, -- monk: Renewing, Enveloping and Soothing Mist, Chi Cocoon, Enveloping Breath
        366155, 367364, 364343, 355941, 376788, 373267, -- evoker: Reversion, Echo, Dream Breath, Lifebind
    }},
    {key = "kicks", name = "Kicks", text = "Your interrupts, so the frames can show whether one hit.", spells = {
        147362, 187707, 1766, 6552, 47528, 57994, 2139, 96231, 106839, 116705, 183752, 351338, 15487, 78675,
        386071, -- Disrupting Shout
        19647, 119910, 119911, 115781, 132409, 171138, 171139, 171140, 212619, 89766, 1298069, -- warlock and the pets
    }},
    {key = "procs", name = "Procs", text = "Light up when they are ready, beside the procs of the game.", spells = {
        217200, -- Barbed Shot
    }},
    {key = "lit", name = "Proc buffs", text = "Buffs on you that show among your procs for as long as you have them.", spells = {}},
    {key = "buffs", name = "Buffs", text = "Buffs on you, shown with their time in a row of their own.", spells = {}},
}

-- What is summoned and stands around, for nameplates: [spell with the icon] = the creatures it summons (effect 28 of the spell in
-- the game's own table SpellEffect). kill: to be killed or feared at once, so it is drawn big.
ns.TOTEMS = ns.forever and {
    kill = {
        [8177] = {5925}, [8143] = {5913}, [16190] = {10467, 11100, 11101, 277993}, -- Grounding, Tremor, Mana Tide
    },
    others = {
        [5394] = {3527, 3906, 3907, 3908, 3909}, [5675] = {3573, 7414, 7415, 7416, 15304}, -- Healing Stream, Mana Spring
        [2484] = {2630}, [8170] = {5924}, [8166] = {5923}, -- Earthbind, Disease Cleansing, Poison Cleansing
        [8075] = {5874, 5921, 5922, 7403, 15464}, [8835] = {7486, 7487, 15463}, -- Strength of Earth, Grace of Air
        [8512] = {6112, 7483, 7484}, [8071] = {5873, 5919, 5920, 7366, 7367, 7368}, -- Windfury, Stoneskin
        [8227] = {5950, 6012, 7423, 10557}, [8181] = {5926, 7412, 7413}, -- Flametongue, Frost Resistance
        [8184] = {5927, 7424, 7425}, [10595] = {7467, 7468, 7469}, -- Fire Resistance, Nature Resistance
        [15107] = {9687, 9688, 9689}, [6495] = {3968}, -- Windwall, Sentry
        [5730] = {3579, 3911, 3912, 3913, 7398, 7399}, [3599] = {2523, 3902, 3903, 3904, 7400, 7402}, -- Stoneclaw, Searing
        [8190] = {5929, 7464, 7465, 7466}, -- Magma
    },
} or {
    kill = {
        [211522] = {101398}, [201996] = {107100}, [353601] = {179193}, [236320] = {119052}, -- Psyfiend, Observer, Fel Obelisk, War Banner
        [204336] = {5925}, [204330] = {105427}, [204331] = {105451}, [355580] = {179867}, -- Grounding, Totem of Wrath, Counterstrike, Static Field
        [108280] = {59764}, [98008] = {53006}, [192058] = {61245}, [8143] = {5913}, -- Healing Tide, Spirit Link, Capacitor, Tremor
    },
    others = {
        [5394] = {3527}, [1267016] = {256196}, [444995] = {225409}, [16191] = {10467}, -- Healing Stream, Stormstream, Surging, Mana Tide
        [2484] = {2630}, [51485] = {60561}, [192077] = {97285}, [383013] = {5923}, -- Earthbind, Earthgrab, Wind Rush, Poison Cleansing
        [198838] = {100943}, [207399] = {104818}, [192222] = {97369}, -- Earthen Wall, Ancestral Protection, Liquid Magma
        [383017] = {194117}, [383019] = {194118}, [108270] = {59712}, -- Stoneskin, Tranquil Air, Stone Bulwark
    },
}

-- What the game itself can light up, written by tools/spells.py --procs.
-- PROCS BEGIN
local PROC_SPELLS = {
    DEATHKNIGHT = {50842, 1263824, 47541, 49998, 207317, 85948, 49143, 207230, 279302, 206930, 49184, 195182, 49020, 55090, 343294}, -- Blood Boil, Consumption, Death Coil, Death Strike, Epidemic, Festering Strike, Frost Strike, Frostscythe, Frostwyrm's Fury, Heart Strike, Howling Blast, Marrowrend, Obliterate, Scourge Strike, Soul Reaper
    DEMONHUNTER = {473662, 195072, 344865, 232893, 258920, 187827, 1226019, 1241937, 198793, 1245412}, -- Consume, Fel Rush, Felblade, Immolation Aura, Metamorphosis, Reap, Soul Immolation, Vengeful Retreat, Voidblade
    DRUID = {33786, 339, 22568, 192081, 33917, 6807, 8921, 400254, 8936, 774, 191034, 194153, 197628, 78674, 197626, 48438, 5176, 190984}, -- Cyclone, Entangling Roots, Ferocious Bite, Ironfur, Mangle, Maul, Moonfire, Raze, Regrowth, Rejuvenation, Starfall, Starfire, Starsurge, Wild Growth, Wrath
    EVOKER = {362969, 357210, 356995, 355936, 364343, 355913, 395160, 359073, 357208, 361469, 357211, 396286}, -- Azure Strike, Deep Breath, Disintegrate, Dream Breath, Echo, Emerald Blossom, Eruption, Eternity Surge, Fire Breath, Living Flame, Pyre, Upheaval
    HUNTER = {19434, 185358, 19574, 344572, 466930, 1261193, 193455, 212431, 34026, 259489, 53351, 257620, 257044, 260243}, -- Aimed Shot, Arcane Shot, Bestial Wrath, Black Arrow, Boomstick, Cobra Shot, Explosive Shot, Kill Command, Kill Shot, Multi-Shot, Rapid Fire, Volley
    MAGE = {44425, 5143, 153626, 190356, 1248829, 108853, 319836, 2120, 1254851, 44614, 431044, 84714, 30455, 11366, 2948}, -- Arcane Barrage, Arcane Missiles, Arcane Orb, Blizzard, Fire Blast, Flamestrike, Flurry, Frostfire Bolt, Frozen Orb, Ice Lance, Pyroblast, Scorch
    MONK = {100784, 115181, 123986, 117952, 124682, 121253, 107428, 467307, 399491, 101546, 322729, 392983, 100780, 116670, 1249625}, -- Blackout Kick, Breath of Fire, Chi Burst, Crackling Jade Lightning, Enveloping Mist, Keg Smash, Rising Sun Kick, Rushing Wind Kick, Sheilun's Gift, Spinning Crane Kick, Strike of the Windlord, Tiger Palm, Vivify, Zenith
    PALADIN = {184575, 26573, 53385, 156322, 383328, 19750, 24275, 82326, 20473, 25912, 20271, 275773, 275779, 85222, 85256, 85673}, -- Blade of Justice, Consecration, Divine Storm, Eternal Flame, Final Verdict, Flash of Light, Hammer of Wrath, Holy Light, Holy Shock, Judgment, Light of Dawn, Templar's Verdict, Word of Glory
    PRIEST = {2061, 14914, 34861, 2050, 8092, 47540, 194509, 596, 33076, 32379, 335467, 589, 1227280, 228260}, -- Flash Heal, Holy Fire, Holy Word: Sanctify, Holy Word: Serenity, Mind Blast, Penance, Power Word: Radiance, Prayer of Healing, Prayer of Mending, Shadow Word: Death, Shadow Word: Madness, Shadow Word: Pain, Tentacle Slam, Voidform
    ROGUE = {8676, 53, 315341, 1833, 32645, 196819, 200758, 185763}, -- Ambush, Backstab, Between the Eyes, Cheap Shot, Envenom, Eviscerate, Gloomblade, Pistol Shot
    SHAMAN = {1064, 188443, 187874, 207778, 8042, 61882, 462620, 117014, 5394, 8004, 51505, 60103, 188196, 61295, 17364, 115356}, -- Chain Heal, Chain Lightning, Crash Lightning, Downpour, Earth Shock, Earthquake, Elemental Blast, Healing Stream Totem, Healing Surge, Lava Burst, Lava Lash, Lightning Bolt, Riptide, Stormstrike, Windstrike
    WARLOCK = {104316, 234153, 29722, 5740, 1214467, 27243, 686, 17877, 1259790}, -- Call Dreadstalkers, Drain Life, Incinerate, Rain of Fire, Seed of Corruption, Shadow Bolt, Shadowburn, Unstable Affliction
    WARRIOR = {227847, 23881, 845, 436358, 5308, 163201, 12294, 7384, 85288, 184367, 6572, 23922, 1464, 6343, 34428, 1680}, -- Bladestorm, Bloodthirst, Cleave, Demolish, Execute, Mortal Strike, Overpower, Raging Blow, Rampage, Revenge, Shield Slam, Slam, Thunder Clap, Victory Rush, Whirlwind
}
-- PROCS END

-- What keeps you from acting while it is on you, so macros can end it: Ice Block, Divine Shield, Turtle, Dispersion, Netherwalk, Protection.
ns.ENDS = "45438 642 186265 47585 196555 1022"
-- Buttons of a burst that are named neither in the list above nor in ClassCalls.lua, for the trinket in the macro builder.
ns.BURSTS = "13750 31884 49028 50334 102558 106951 107574 114050 114051 121471 191427 216331 228260 360194 375087 384352 385627 389539 1249625"

-- Whom a spell can be cast on, for the page that makes macros. Made by tools/aims.py. others: friends, but not you.
-- AIMS BEGIN
ns.AIMS = {
    both = "921 1462 2096 7266 20473 36554 47540 47541 48438 49028 84714 102401 108199 114165 115546 123904 124801 157980 187394 202246 215279 325727 327163 361469 375576 375901 390279 421453 428332 1229376 1247078 1261193",
    dead = "2006 2008 7328 20484 50769 61999 115178 361227 391054",
    enemy = "53 100 116 118 133 172 339 348 355 370 408 528 585 589 603 605 686 702 703 710 772 853 980 1079 1098 1329 1464 1513 1515 1714 1715 1752 1766 1776 1822 1833 1943 2094 2098 2139 2637 2643 2649 2812 2908 2948 3110 5116 5143 5176 5211 5221 5246 5308 5782 5938 6353 6358 6360 6552 6770 6789 6795 6807 7384 7814 8042 8092 8676 8921 9484 10326 11366 12294 14914 15407 15487 16827 17253 17364 17735 17877 17962 18833 19434 19505 19577 19647 19801 20243 20271 22482 22568 22570 23881 23922 24275 24423 25504 25912 27243 29722 30151 30213 30449 30451 30455 31589 31707 31935 32175 32176 32379 32645 33750 33786 33917 34026 34428 34914 35346 35395 44425 44457 44614 45524 47468 47476 47481 47482 47528 47568 48181 49020 49143 49184 49576 49966 49998 50245 50285 50433 51505 51514 51533 53351 53595 54049 54644 54680 55090 56222 56641 57755 57984 57994 60103 62124 63106 64044 64382 73899 77575 77606 78674 78675 80240 85256 85288 85692 85948 88625 88747 89766 91776 91778 91797 91800 91802 91809 93402 96231 100780 100784 102359 104316 105174 106839 107428 107570 108853 111673 111898 113656 114014 114050 114089 114093 114852 114923 115078 115356 115357 115746 116095 116705 116858 117014 117952 118297 118345 121253 122470 131894 132578 135029 137619 147362 157331 157348 157375 157997 160018 160060 160065 160067 162243 162487 162794 163201 164812 164815 170995 170996 171014 171021 171023 171138 183752 184367 184575 185123 185245 185358 185438 185565 185763 186270 187707 188196 188443 190780 190925 190984 192249 193265 193315 193455 194153 194466 195182 195292 195645 196277 196586 196819 196840 196884 197626 197628 198067 198100 198103 198590 200758 202168 202347 202370 202770 203173 203286 204021 204066 204147 204157 205021 205065 205179 205364 205630 205800 206930 206931 207017 207018 207025 207028 207029 207097 207289 207311 207407 207777 207946 207948 209749 210128 210714 210722 210723 210726 211522 211714 211715 211881 212332 212333 212335 212336 212337 212431 212468 212469 212470 212638 213691 214634 214743 215537 215661 217200 217832 220143 221562 224968 228260 228477 228597 228920 232893 233759 234153 236077 236273 257044 257284 257541 257620 259387 259398 259489 259495 260643 263165 263346 263423 263446 263642 263840 263841 263852 263853 263854 263856 263857 263858 263861 263863 264057 264178 267171 269513 269751 271788 271877 274281 274837 275773 275779 278326 279362 280719 288962 305483 315341 315720 316239 319836 320976 321507 321530 322109 324312 325028 325037 328547 334275 335467 341118 342049 342240 343294 343527 344572 344859 344862 351338 356719 356995 357211 359073 359844 360194 360806 360952 360966 362969 365350 370965 375891 376103 378773 383005 383328 384090 384110 385408 385424 385627 385952 386696 386951 386997 387976 390612 392060 392983 394062 395160 396286 400254 405397 407028 417537 420254 426591 431044 436358 439843 445468 462620 466930 470057 470194 470411 471647 472566 473662 474421 1214467 1226019 1226339 1227280 1234195 1235552 1241462 1244258 1245412 1246167 1247058 1247378 1248829 1250646 1252871 1254851 1259790 1264359 1271748 1271802 1276452 1276467 1276672",
    friend = "17 130 139 475 527 546 596 633 774 974 1022 1044 1064 1706 2050 2061 2782 4987 5697 8004 8936 10060 18562 19750 20707 25914 29166 33076 33206 33763 34477 47788 50464 51886 53271 53480 53563 53652 61295 73685 77130 77472 82326 85673 88423 89808 90361 102342 102351 114871 115151 115175 115276 115450 116670 116841 116849 124081 124682 148039 156322 156910 194509 200025 200654 200829 204018 205406 208065 209525 210256 212640 213634 213644 218164 228049 289666 355913 357170 360823 360827 360995 363916 364342 364343 365585 366155 367226 373481 374251 378441 388007 392160 399491 406732 409311 412710 432459 472433 1234441 1261867",
    ground = "453 1122 1543 1725 2120 2484 5740 6196 6197 6544 30283 32375 33395 34861 43265 51052 51485 52174 61882 62618 73920 98008 102793 108287 109248 111771 113724 114919 115313 115315 116844 117588 121536 123040 145205 152108 152280 153561 156287 162488 187650 187698 189110 190356 191427 192058 192077 192222 195457 198838 201628 201789 202137 202138 204596 205636 207399 207684 207778 208652 211076 211088 212459 236776 260243 267211 278350 325153 325216 328928 343721 352278 353082 353294 353753 354540 354654 355580 357210 358385 359816 368847 370665 376079 386256 386276 386833 388045 390163 403631 438317 444995 462031 466391 1234796 1244088",
    none = "126 136 698 781 845 1126 1459 1680 1804 2641 6572 6991 10059 11416 11417 11418 11419 11420 17767 19574 21562 29893 32266 32267 46584 46585 51690 53600 64843 77758 86659 89792 106830 106898 108503 109304 119899 120360 120517 120644 123986 132469 153626 159953 160007 171017 171018 186289 187708 187874 194223 194913 196447 197995 198013 198898 199483 200652 201430 201467 202028 203413 203415 203526 204331 205223 207068 207230 207317 209577 212036 212040 212048 212051 212056 212084 212338 212436 213764 258860 264119 264130 264735 265187 265202 267217 274156 281403 281404 285381 315496 320747 321297 322101 322118 324536 325197 327104 328930 333974 340004 340010 340013 340014 342601 344346 344347 344348 344349 344350 344351 344352 344353 353128 361178 362653 363534 375982 376963 377509 383013 383269 388193 388213 389713 390392 410598 415091 420349 423394 423395 432561 440006 440012 440013 440015 450925 462854 472715 473728 1219074 1223014 1225392 1233448 1233775 1237711 1243807 1251045 1263569 1263824 1285455 1291636",
    others = "3411 6940 57934 73325 108968 213871 369459 408233 474750",
}
-- AIMS END
ns.PROC_SPELLS = ns.forever and {} or PROC_SPELLS

local byKey = {}
for _, list in ipairs(ns.LISTS) do
    byKey[list.key] = list
end

function ns.addList(list)
    ns.LISTS[#ns.LISTS + 1], byKey[list.key] = list, list
end

-- [spell id] = true, with what was added or removed in the settings.
function ns.spells(key)
    local set = {}
    for _, spell in ipairs(byKey[key].spells) do
        set[spell] = true
    end
    for spell, on in pairs(ns.saved.lists and ns.saved.lists[key] or {}) do
        set[spell] = on or nil
    end
    return set
end

-- Icons get their list when they are built, only procs and alerts look anew.
ns.listsAt = 0
local function noteChange(key)
    ns.listsAt = ns.listsAt + 1
    ns.listsChanged = ns.listsChanged or key ~= "procs" and key ~= "lit" and key ~= "needs" and not key:find("^call")
end

-- on: true adds, false removes. Stored only where it differs from the list above, so a later version of it still counts.
function ns.setSpell(key, spell, on)
    local mine = false
    for _, own in ipairs(byKey[key].spells) do
        mine = mine or own == spell
    end
    ns.saved.lists = ns.saved.lists or {}
    ns.saved.lists[key] = ns.saved.lists[key] or {}
    ns.saved.lists[key][spell] = nil
    if on ~= mine then
        ns.saved.lists[key][spell] = on
    end
    noteChange(key)
end

function ns.resetSpells(key)
    if ns.saved.lists and ns.saved.lists[key] then
        ns.saved.lists[key] = nil
        noteChange(key)
    end
end
