-- Made by tools/targets.py from the public comp-stats file of wowarenalogs.com, not by hand.
-- NOTHING READS THIS, and it is not in the .toc: going on the one it names won no more rounds (../../replay/docs/kill-windows.md).
-- How easily somebody is the first of a team to die: above 0 more often than the average damage dealer, below 0 less often.
-- Specs of enemies can't be read by an addon, their classes at times: classes count without their healers, HEALER is all of those.
return {
    shuffle = { -- 10204 deaths
        specs = {[267] = 1.05, [63] = 0.90, [265] = 0.78, [62] = 0.66, [64] = 0.39, [251] = 0.34, [254] = 0.28, [259] = 0.28, [71] = 0.14, [1467] = 0.09, [102] = 0.08, [72] = 0.07, [263] = 0.01, [262] = -0.03, [252] = -0.19, [253] = -0.28, [266] = -0.29, [258] = -0.32, [269] = -0.35, [261] = -0.36, [103] = -0.45, [255] = -0.47, [70] = -0.55, [1480] = -0.57, [577] = -0.98, [105] = -1.61, [65] = -1.70, [270] = -2.00, [1468] = -2.13, [264] = -2.48, [257] = -2.85, [256] = -3.05},
        classes = {WARLOCK = 0.82, MAGE = 0.69, WARRIOR = 0.13, ROGUE = 0.11, EVOKER = 0.09, SHAMAN = 0.01, HUNTER = -0.02, DRUID = -0.10, DEATHKNIGHT = -0.14, PRIEST = -0.32, MONK = -0.36, PALADIN = -0.54, DEMONHUNTER = -0.78, HEALER = -2.39},
    },
    threes = { -- 31788 deaths
        specs = {[267] = 0.62, [62] = 0.42, [63] = 0.37, [259] = 0.33, [265] = 0.29, [251] = 0.26, [102] = 0.24, [64] = 0.19, [254] = 0.08, [71] = 0.07, [1467] = 0.05, [72] = 0.00, [70] = -0.05, [252] = -0.05, [261] = -0.09, [1480] = -0.13, [266] = -0.18, [263] = -0.31, [262] = -0.32, [253] = -0.34, [255] = -0.37, [269] = -0.41, [103] = -0.43, [258] = -0.57, [577] = -0.73, [105] = -0.86, [1473] = -1.19, [1468] = -1.20, [260] = -1.28, [65] = -1.29, [270] = -1.70, [264] = -2.40, [256] = -2.49, [257] = -2.84},
        classes = {MAGE = 0.39, WARLOCK = 0.35, ROGUE = 0.19, DRUID = 0.05, WARRIOR = 0.02, EVOKER = -0.01, PALADIN = -0.04, DEATHKNIGHT = -0.06, HUNTER = -0.18, SHAMAN = -0.33, MONK = -0.43, DEMONHUNTER = -0.56, PRIEST = -0.57, HEALER = -1.64},
    },
}
