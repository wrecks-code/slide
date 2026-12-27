# What shows about your target in a fight

Looked through on 27 December 2026, game 12.1.7 (71586), in the code of Slide UI and in Blizzard's generated docs (`Gethe/wow-ui-source`, branch live, 1b7e710). Nothing here is built yet.

**In short:** nearly all an addon may show is there already. What helps with a burst is spread over two places: the nameplate of the target and the arena frames. Two things could stand at the target as well.

"Drawn only" means: the value is secret. It goes straight into a bar, a text or an alpha, and no code of ours can decide anything by it.

## Already there

| What | Arena frame | Nameplate | May the addon read it? | How sure |
|---|---|---|---|---|
| Who is your target | white line | white line, two arrows | yes, against `target` | seen in a recording |
| Health | bar, number | bar | drawn only | seen |
| Trinket gone, with its time | yes | **no** | drawn only (`GetArenaCrowdControlDuration`) | seen |
| Diminishing returns, with their time | yes | **no** | drawn only | seen |
| Defensives and burst running right now | yes | yes, above the bar | drawn only, by the game's marks | documented, in use |
| Crowd control on them | in place of the spec icon | above the bar | drawn only | documented, in use |
| Kicked, with the time | yes | yes | yes, from your own kick | documented, in use |
| Casts, and whether your kick is ready and reaches | yes | yes | the cast drawn only, your kick yes | seen (the cast) |
| Immune | yes | yes | yes, in part: see `ns.onImmune` | documented, in use |
| Can't be attacked at all (Burrow) | yes | yes | yes, `UnitCanAttack` | unknown whether it turns false under Burrow |
| Who heals | healer sign | healer sign | yes, once it is clear | seen |

About yourself: your running burst has a row of its own ("Your cooldowns"), a burst that is ready shows on the action bars only. The game lets an addon read that (`isActive` of `GetSpellCooldown` is never secret). "What to press" calls for holding their healer, for a defensive and for a purge.

## What could stand at the target too

**1. What holds their healer, with its time: worth trying first.** While you hit somebody, whether their healer is out of it stands on another frame. The same kind of icon as "Crowd control on your healer", for theirs, beside the plate of your target. The way is there: a row filled by the game, on the unit marked as healer. It stays empty while nobody knows who heals. In our matches a healer held during the burst did help, though modestly (`../../replay/docs/kill-windows.md`).

**2. The trinket of the target, only while it is gone: useful, but small.** A dark icon with its time on the plate of the target, nothing while it is ready. It saves a look to the side. Don't expect more: once health and defensives were counted, the trinket said little about who dies. Whether the time can be set on a plate in a fight hasn't been tried in the game.

**Not a sign for "burst now".** The addon could read that your burst is ready, but not the half that matters: health, defensives and crowd control are secret. Laying hidden signs over each other until one of them says "go" would be a decision made out of secret values. That is what the game wants to prevent, and it isn't built.

Both would need a picture first, and one setting at most.

## What stays hidden

| What | Why |
|---|---|
| "No big defensive left" | The game tells what runs, never what is on cooldown. Casts of enemies are secret, so nothing can be counted along either |
| Cooldowns of mates, such as their burst | Closed since 12.1.7: no casts of others, no messages between addons in a match, and a buff no longer tells that it began |
| Specs of enemies | `GetArenaOpponentSpec` is always secret |
| Whether their external is ready | the same as with their defensives |

These belong to Slide Replay, after the match.

## The table of targets

`tools/targets.py <comp-stats.v3.json>` makes `tools/targets.lua`: how easily a spec or a class is the first of its team to die, for Solo Shuffle and for 3v3. After a patch, run it on the new file.

**Nothing reads it and it doesn't ship.** Going on whoever it names won no more rounds than going on the other one. It lies in `tools/` because `tools/pack.sh` packs the whole folder `SlideUI`, also what isn't in the `.toc`.

- Learned from 3v3 and tried on Solo Shuffle, the table by spec is right in 63% of the deaths of damage dealers, the one by class in 60%. The other way round it is 57% and 56%. A coin gets 50%.
- An addon could only use the one by class. Before the gates that is only proven to work from round 2 of a Solo Shuffle on.
- 2v2 is left out: "never the healer" says all there is.
