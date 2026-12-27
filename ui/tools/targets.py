#!/usr/bin/env python3
"""Who of a team tends to die first, by spec and by class: tools/targets.lua out of the public comp-stats file of wowarenalogs.com.

  tools/targets.py <comp-stats.v3.json>    writes tools/targets.lua and says how often the table is right
  tools/targets.py --test                  checks the maths on made-up teams

Nothing in the addon reads the table: going on the one it names won no more rounds, see ../replay/docs/kill-windows.md.

Every spec has a strength s, and whoever dies first of a team is drawn with the chances exp(s) / sum of exp(s). 0 is the middle of the
damage dealers. 2v2 is left out: "never the healer" says all there is."""
import json, math, os, random, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "targets.lua")
BRACKETS = {"shuffle": "Rated Solo Shuffle", "threes": "3v3"}
CLASSES = {"DEATHKNIGHT": (250, 251, 252), "DEMONHUNTER": (577, 581, 1480), "DRUID": (102, 103, 104), "EVOKER": (1467, 1473), "HUNTER": (253, 254, 255), "MAGE": (62, 63, 64),
    "MONK": (268, 269), "PALADIN": (66, 70), "PRIEST": (258,), "ROGUE": (259, 260, 261), "SHAMAN": (262, 263), "WARLOCK": (265, 266, 267), "WARRIOR": (71, 72, 73)}
CLASS = {spec: name for name, specs in CLASSES.items() for spec in specs}
HEALERS = {65, 105, 256, 257, 264, 270, 1468}
FEW = 50  # lost teams: a spec with fewer has no number
RIDGE = 1.0


def teams(comps, bracket):
    """[(specs of the team, {spec: deaths})]"""
    found = []
    for key, one in comps[BRACKETS[bracket]].items():
        team = [int(spec) for spec in key.split("_")]
        unknown = [spec for spec in team if spec not in CLASS and spec not in HEALERS]
        if unknown:
            sys.exit(f"spec {unknown[0]} is new: add it to CLASSES or HEALERS")
        died = (one.get("lose") or {}).get("killTargetSpec", {})
        deaths = {spec: died.get(str(spec), 0) for spec in set(team)}
        if sum(deaths.values()):
            found.append((team, deaths))
    return found


def by_class(spec):
    return CLASS.get(spec, "HEALER")


def solve(matrix, right):
    rows = [row[:] + [value] for row, value in zip(matrix, right)]
    for i in range(len(rows)):
        best = max(range(i, len(rows)), key=lambda k: abs(rows[k][i]))
        rows[i], rows[best] = rows[best], rows[i]
        for k in range(i + 1, len(rows)):
            part = rows[k][i] / rows[i][i]
            if part:
                rows[k] = [a - part * b for a, b in zip(rows[k], rows[i])]
    out = [0.0] * len(rows)
    for i in reversed(range(len(rows))):
        out[i] = (rows[i][-1] - sum(rows[i][k] * out[k] for k in range(i + 1, len(rows)))) / rows[i][i]
    return out


def fit(data, name=lambda spec: spec):
    """{name: strength}, the most likely ones by Newton's method, pulled a little towards 0."""
    keys = sorted({name(spec) for team, _ in data for spec in team}, key=str)
    at = {key: i for i, key in enumerate(keys)}
    strength = [0.0] * len(keys)
    for _ in range(60):
        slope = [-RIDGE * value for value in strength]
        bend = [[RIDGE * (i == k) for k in range(len(keys))] for i in range(len(keys))]
        for team, deaths in data:
            count, who = sum(deaths.values()), [at[name(spec)] for spec in team]
            weight = [math.exp(strength[i]) for i in who]
            chance = [value / sum(weight) for value in weight]
            for spec, died in deaths.items():
                slope[at[name(spec)]] += died
            for i, p in zip(who, chance):
                slope[i] -= count * p
                bend[i][i] += count * p
                for k, q in zip(who, chance):
                    bend[i][k] -= count * p * q
        step = solve(bend, slope)
        strength = [value + change for value, change in zip(strength, step)]
        if max(map(abs, step)) < 1e-6:
            break
    # The middle: every damage dealer counts as often as it was played.
    played = {}
    for team, deaths in data:
        for spec in team:
            if spec not in HEALERS:
                played[name(spec)] = played.get(name(spec), 0) + sum(deaths.values())
    middle = sum(strength[at[key]] * count for key, count in played.items()) / sum(played.values())
    return {key: strength[i] - middle for key, i in at.items()}


def right(table, data, name=lambda spec: spec):
    """How often the damage dealer it names died, of the times one of the two did."""
    hit = every = 0
    for team, deaths in data:
        pair = [spec for spec in team if spec not in HEALERS]
        if len(pair) == 2 and name(pair[0]) != name(pair[1]) and all(name(spec) in table for spec in pair):
            hit += deaths[max(pair, key=lambda spec: table[name(spec)])]
            every += sum(deaths[spec] for spec in pair)
    return hit, every


def enough(data):
    lost = {}
    for team, deaths in data:
        for spec in set(team):
            lost[spec] = lost.get(spec, 0) + sum(deaths.values())
    return {spec for spec, count in lost.items() if count >= FEW}


def written(tables):
    lines = ["-- Made by tools/targets.py from the public comp-stats file of wowarenalogs.com, not by hand.",
        "-- NOTHING READS THIS, and it is not in the .toc: going on the one it names won no more rounds (../../replay/docs/kill-windows.md).",
        "-- How easily somebody is the first of a team to die: above 0 more often than the average damage dealer, below 0 less often.",
        "-- Specs of enemies can't be read by an addon, their classes at times: classes count without their healers, HEALER is all of those.",
        "return {"]
    for bracket, (deaths, specs, classes) in tables.items():
        lines.append(f"    {bracket} = {{ -- {deaths} deaths")
        for key, table, form in (("specs", specs, "[{}]"), ("classes", classes, "{}")):
            inside = ", ".join(f"{form.format(name)} = {round(value, 2) + 0.0:.2f}" for name, value in sorted(table.items(), key=lambda one: (-one[1], str(one[0]))))
            lines.append(f"        {key} = {{{inside}}},")
        lines.append("    },")
    return "\n".join(lines + ["}"]) + "\n"


def make(comps):
    tables, data = {}, {bracket: teams(comps, bracket) for bracket in BRACKETS}
    for bracket, found in data.items():
        known = enough(found)
        specs = {spec: value for spec, value in fit(found).items() if spec in known}
        tables[bracket] = (sum(sum(deaths.values()) for _, deaths in found), specs, fit(found, by_class))
    return tables, data


def test():
    truth = {70: 0.8, 71: 0.2, 253: -0.4, 261: -0.6, 65: -2.0, 264: -2.0}
    draw, comps = random.Random(1), {}
    dealers, healers = [spec for spec in truth if spec not in HEALERS], [spec for spec in truth if spec in HEALERS]
    for healer in healers:
        for i, one in enumerate(dealers):
            for other in dealers[i + 1:]:
                team = [healer, one, other]
                died = draw.choices(team, [math.exp(truth[spec]) for spec in team], k=4000)
                comps["_".join(map(str, team))] = {"win": {"matches": 1}, "lose": {"killTargetSpec": {str(spec): died.count(spec) for spec in team}}}
    comps["65_62_71"] = {"lose": {"killTargetSpec": {"62": 3}}}  # too few for a number
    comps["65_70_71"].pop("win")
    comps["264_70_269"] = {"win": {"matches": 5}}  # never lost
    tables, data = make({name: comps for name in BRACKETS.values()})
    _, specs, classes = tables["shuffle"]
    checks = {
        "the strengths come out again": all(abs((specs[a] - specs[b]) - (truth[a] - truth[b])) < 0.1 for a in truth for b in truth),
        "a spec with few deaths has none": 62 not in specs and 269 not in specs,
        "healers are one class": abs(classes["HEALER"] - classes["PALADIN"] - (truth[65] - truth[70])) < 0.1 and "PRIEST" not in classes,
        "it names whoever dies more": right(specs, data["shuffle"])[0] > 0.6 * right(specs, data["shuffle"])[1],
        "the file has both brackets": all(f"    {bracket} = {{" in written(tables) for bracket in BRACKETS),
        "nothing in the addon reads it": not any("targets.lua" in open(os.path.join(HERE, "../SlideUI", file), errors="ignore").read()
            for file in os.listdir(os.path.join(HERE, "../SlideUI")) if file.endswith((".lua", ".toc"))),
    }
    for what, fine in checks.items():
        print("ok  " if fine else "FAIL", "target table:", what)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == "--test":
        test()
        sys.exit()
    tables, data = make(json.load(open(sys.argv[1])))
    open(OUT, "w").write(written(tables))
    for bracket, other in (("threes", "shuffle"), ("shuffle", "threes")):
        for kind, place, name in (("specs", 1, lambda spec: spec), ("classes", 2, by_class)):
            hit, every = right(tables[bracket][place], data[other], name)
            print(f"{kind} from {bracket}, tried on {other}: right in {hit} of {every} ({hit / every:.0%})")
