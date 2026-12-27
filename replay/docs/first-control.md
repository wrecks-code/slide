# The first control on their healer: what the numbers say

Measured on 27 December 2026 with `node tools/firsts.mjs`, on 481 rounds of 2v2 and Solo Shuffle. The engine is `app/firsts.js`; the app doesn't load or show it yet.

- **Hunter: rounds in which the first trap landed were won more often**, 59% (119-82) against 38% (33-53). The gap is 21 points, 95 of 100 redraws lie between 8 and 29. Between rounds against the same healer in the same bracket it is 19 (5 to 29).
- **How the trap is thrown decides whether it lands.** With a stun, root or other control on the healer that lasts 1 more second or longer, 85% landed (132 throws), with less than that 71% (38), on a free healer 53% (117).
- **Priest: not shown.** First scream reached the healer 40% (50-75), didn't 29% (7-17): 11 points, -11 to 31.

**This is a link, not a cause.** A trap lands more easily when the round goes well anyway, and a team that sets it up well also plays the rest well. So the app may show how often it lands, but must not promise wins for it.

## By healer and by class

The hunter's gap is there in both brackets: 22 points in 2v2 (0 to 42), 21 in Solo Shuffle (9 to 33). By healer it is only clear against Mistweaver: 10-9 landed, 4-19 not. All others have too few misses to tell.

All other players together won 53% (601-542) when their first one landed and 46% (98-113) when not: 6 points (1 to 12). Other hunters show the same gap as the user (19 points, -6 to 42). For Shaman, Paladin and Warrior it points the other way, but no class is clear by itself. For most, the log hardly knows a miss.

## What counts

- One spell for each class, in the table `MAIN`. It is the one that held healers for the most seconds in the matches. Only for Monks two are level (Leg Sweep 294 s, Paralysis 290 s); the table has Paralysis.
- **Traps:** landed if the healer was in it within 3 seconds. One that caught a damage dealer is left out.
- **Around you** (Psychic Scream, Intimidating Shout): every press counts, also one that was meant for somebody else.
- **At one target:** a miss only counts if the log names the healer. Casts that were kicked are not in it, as the log doesn't say whom they were for.
- Now and then a stun of Intimidation is missing in the log. Such a throw counts as on a free healer.

## Against the first analysis

It had 126-87 and 34-51 for the hunter. Here some rounds are missing because a trap that caught a damage dealer doesn't count as the first one on the healer. The result is the same.

For Discipline it had 22, 38 and 45% wins with no, one and two screams on the healer in the first minute. Counted again it is 30% (14-33), 39% (28-43) and 43% (9-12). Between none and at least one lie 10 points (-7 to 26), so that isn't shown either.

Defensives ready at death and control on mates that went through were not counted again: by the first analysis the user's hunter does no worse there than others or in lost rounds, so neither is supported as more than a trend.
