#!/usr/bin/env python3
"""Writes whom each spell of a class can be cast on (ns.AIMS in Spells.lua and Forever.lua), for the page that makes macros.
Reads the game's own tables from wago.tools. After a patch: tools/aims.py. With --list it only prints them."""
import collections, concurrent.futures, csv, os, re, sys, urllib.error, urllib.request

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
TABLES = "SpellName SpellMisc SpellEffect SpellTargetRestrictions SkillLine SkillLineAbility SpecializationSpells PvpTalent TraitDefinition".split()
# What an effect can hit: the target as enemy, as friend, or either.
ENEMY, FRIEND, EITHER = {6, 53}, {21, 35, 45, 57, 61}, {25, 63}
GROUND, DEAD = 0x40, 0x8000 | 0x200  # what the click may be: a place, or a dead friend
NOT_YOU = 1 << 19


def fetch(job):
    product, name = job
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product={product}", headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(request, timeout=100) as answer:
            return job, list(csv.DictReader(answer.read().decode().splitlines(keepends=True)))
    except urllib.error.HTTPError:
        if name in ("SpecializationSpells", "PvpTalent"):  # not in every game
            return job, []
        raise


def aims(tables, trained):
    names = {int(row["ID"]): row["Name_lang"] for row in tables["SpellName"]}
    lines = {row["ID"] for row in tables["SkillLine"] if row["CategoryID"] == "7"}
    held = {int(row["Spell"]) for row in tables["SkillLineAbility"] if row["SkillLine"] in lines and (row["AcquireMethod"] != "0" or trained)}
    held |= {int(row["SpellID"]) for name in ("SpecializationSpells", "PvpTalent") for row in tables[name]}
    held |= {int(row[key]) for row in tables["TraitDefinition"] for key in ("SpellID", "VisibleSpellID")}
    misc = {int(row["SpellID"]): row for row in tables["SpellMisc"] if row["DifficultyID"] == "0"}
    clicks = {int(row["SpellID"]): int(row["Targets"]) for row in tables["SpellTargetRestrictions"] if row["DifficultyID"] == "0"}
    hits = collections.defaultdict(set)
    for row in tables["SpellEffect"]:
        if row["DifficultyID"] == "0":
            hits[int(row["SpellID"])] |= {int(row["ImplicitTarget_0"]), int(row["ImplicitTarget_1"])}
    found = {}
    for spell in held:
        if spell not in misc or int(misc[spell]["Attributes_0"]) & 64:
            continue
        click, hit = clicks.get(spell, 0), hits[spell]
        if click & GROUND:
            kind = "ground"
        elif click & DEAD:
            kind = "dead"
        else:
            enemy, friend = hit & (ENEMY | EITHER), hit & (FRIEND | EITHER)
            kind = "both" if enemy and friend else "enemy" if enemy else "friend" if friend else "none"
            if kind == "friend" and int(misc[spell]["Attributes_1"]) & NOT_YOU:
                kind = "others"
            if kind == "none" and misc[spell]["RangeIndex"] in ("0", "1"):
                continue  # without a range the game says so itself
        found[spell] = kind
    return found, names


jobs = [(product, name) for product in ("wow", "wowf") for name in TABLES]
with concurrent.futures.ThreadPoolExecutor(5) as pool:
    raw = dict(pool.map(fetch, jobs))
for product, file in (("wow", "Spells.lua"), ("wowf", "Forever.lua")):
    found, names = aims({name: raw[product, name] for name in TABLES}, product == "wowf")  # there most spells come from a trainer
    kinds = collections.defaultdict(list)
    for spell in sorted(found):
        kinds[found[spell]].append(spell)
    if "--list" in sys.argv:
        for kind, spells in sorted(kinds.items()):
            print(product, kind, len(spells), ", ".join(sorted({names.get(spell, "?") for spell in spells})), "\n")
        continue
    path = os.path.join(HERE, "../SlideUI", file)
    text = open(path).read()
    rows = "".join(f'    {kind} = "{" ".join(map(str, spells))}",\n' for kind, spells in sorted(kinds.items()))
    new, count = re.subn(r"-- AIMS BEGIN\n.*?-- AIMS END\n", lambda _: f"-- AIMS BEGIN\nns.AIMS = {{\n{rows}}}\n-- AIMS END\n", text, flags=re.S)
    assert count == 1, file
    open(path, "w").write(new)
    print(file, {kind: len(spells) for kind, spells in kinds.items()})
