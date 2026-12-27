# Best target and kill windows: what the numbers say

Tested on 27 December 2026. The engine is there with its tests, but the app doesn't load or show it yet. In short:

| Question | Answer |
|---|---|
| Can a table of specs name the best target before the gates? | It names who tends to die, but going on them did not win more rounds. Not good enough to show |
| Can it be told afterwards when a burst had a real chance? | Yes. On evenings never looked at before, bursts rated low ended in a kill 3% of the time, bursts rated high 40% |
| Does the engine know more than the health of the target? | Probably a little, not proven |
| Does it know better *whom* to go for? | No. "The lowest who doesn't heal" is as good |
| Do the windows find more kills than "a damage dealer at 32% health or less"? | No. They are right as often and find fewer |
| Are kill windows missed? | Hardly ever: 4 in 108 rounds |

## Data

- 351 arena matches from the raw logs, of which 481 rounds count: 288 of 2v2 and 193 of Solo Shuffle. 3v3 was only played as a handful of Skirmishes, so **nothing here is tested on rated 3v3**. Skirmishes are left out of the engine.
- `comp-stats.v3.json` of wowarenalogs.com, counted on 1 November 2026; there is no newer one. It does have Solo Shuffle (about 10,200 deaths), the app only drops it when it reads the file. Besides, its public files on specs cover 29 November to 26 December.
- 2,914 bursts of both teams. A burst begins with a cooldown to go with, 12 seconds after the last one at the earliest. Its target is whoever took the most damage in the first five seconds. It counts as a kill if the target dies within 15 seconds.
- Every fourth evening is held back (7 of 31, 108 rounds, 675 bursts).

## Before the gates

**Who dies is who was attacked.** With three against three the one who died first had taken the most damage of the team in 171 of 188 rounds.

| Table by spec | Right about which damage dealer dies first |
|---|---|
| Learned from 3v3, tested on 9,665 public Shuffle deaths | 63% |
| The same kind of table on our own rounds, both teams | 97 to 108 of 186 (52 to 58%), depending on the table |
| Only where the table is sure (65% or more) | 33 of 50 with the table that fits Shuffle best |
| By class instead of spec, own rounds | 105 of 178 (59%) |
| By class, only where it is sure | 33 of 56 (59%) |

The 64 of 100 of the first test does not hold up. Six tables were tried on the enemies; the best got 67 of 101 there and 41 of 85 on the own team, which is what luck looks like.

**Going on the named one did not pay.** Teams that spent the first 30 seconds on them won 100 of 203 rounds, on the other damage dealer 90 of 178. Among those under attack the spec said nothing about who dies (-0.10 ± 0.13 on the scale of the engine). So the table mostly knows who gets attacked. A small effect could still hide in so few rounds.

**2v2:** "never the healer" is enough. Compositions in which the healer dies more often make up 63 of 9,225 public deaths.

**What the addon may know:** specs of enemies never, in no bracket. Their classes in Solo Shuffle from round 2 on, which is measured. In round 1, 2v2, 3v3 and Skirmish the class is not secret, but nobody has seen yet whether the scoreboard lists the enemies before the gates.

By the rule that a hint has to beat the simple guess, there is none to show.

## The engine

`app/targets.js` works out for every second how likely a burst is to end in a kill, from ten facts: health, trinket, no big defensive left, two or more left, one running, the healer without an external, the healer controlled for 3 of the next 6 seconds, two of the team going together, dampening, and three against three. `app/targets.json` has their weights and what each spec usually has. That comes from what specs press, not from what this enemy pressed later in the match.

| Held back | Engine | Health alone | Trinket alone | Chance |
|---|---|---|---|---|
| Put in the right order (1 is perfect) | 0.800 | 0.767 | 0.625 | 0.5 |
| Without the two facts that look ahead | 0.785 | 0.767 | 0.625 | 0.5 |

| Engine said, on average | 2% | 7% | 14% | 24% | 42% |
|---|---|---|---|---|---|
| Kills | 11 of 335 | 8 of 122 | 13 of 109 | 7 of 39 | 28 of 70 |

The lead over health alone is 0.033, with 95 of 100 redraws between -0.011 and 0.070, so it may be nothing. On the evenings it was built with, each judged by the others, it is 0.040 (0.016 to 0.061).

**Whom:** with three against three the engine named who died in 27 of 35 cases, "the lowest who doesn't heal" in 26. In 2v2 it was 34 against 31 of 39, but on the larger part of the evenings 97 against 102 of 119.

**The trinket counts less than its reputation.** Kills are more than twice as common with it down, but mostly because by then the defensives are gone too. A target without a big defensive and a healer without an external weigh more.

## The windows

A window is open while the chance is 25% or more (usual: 9%) and somebody on the team could go.

- Held back: 355 windows, 1.6 for each team and round. The target died within 20 seconds in 80 of 324 used ones and in 3 of 31 others.
- **A plain rule finds as much.** Counting only what was learned without these evenings, the target died in or within 10 seconds of 78 of 346 windows (23%), and 75 of 107 deaths had one. "A damage dealer at 32% health or less", lit for the same time in all, was right 93 of 423 times (22%) and had 91 of the deaths. The 32% were picked on the same rounds. So what a window adds is the reason, not the moment.
- That is **no proof that going is what killed**: the others are few, and teams may have had reasons not to go.
- Of the 180 windows of the own team 4 were missed: a burst ready for 4 seconds or more, nobody went, and the target lived. Too few for a list of mistakes.
- About half of all bursts are rated below 5% and nearly never kill. That is **no mistake by itself**: they also force the defensives that open the next window, which was not measured.

## Against the video

Eight windows drawn at random from held-back matches, one picture each. The trinket was right in all eight. Health was within 2 points in six; in the other two it moved by 20 to 30 points a second and the video shows the same curve about a second apart. Defensives on cooldown can't be seen in the video, so they are not checked.

## Two mistakes on the way

Both were found with the sample, and all numbers above are from after they were fixed.

- The tool split the evenings differently from the tests before it, so some that counted as held back had been looked at already. Because of this the held-back evenings were evaluated twice. Nothing was tuned in between, only these two mistakes fixed.
- Health is stored as the lowest of each second, so the engine saw up to a second ahead. Now it uses the second before.

## Doing it again

```sh
python3 tools/targets_log.py <empty folder> <folder with the combat logs>
node tools/targets.mjs <that folder> --final
```

`--write` stores the weights. The folder holds real names and stays out of the repository. The numbers under "Before the gates" come from scripts that are not in here.

The engine is for matches that are over. It must never run on a log that is still being written.
