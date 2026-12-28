#!/usr/bin/env python3
"""After a patch: compares the diminishing returns in ClassCalls.lua (KINDS) with the game's own tables from wago.tools.
Prints what is missing and what has none any more. Stuns against creatures only, or only from stealth, are in KNOWN.
The list of WoW Forever (RETURNS in Forever.lua) is compared too: there every spell a class or pet has counts."""
import collections, concurrent.futures, csv, os, re, urllib.request

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
TYPES = {1: "Root", 4: "Stun", 8: "AoEKnockback", 16: "Incapacitate", 32: "Disorient", 48: "Disorient", 64: "Silence", 128: "Disarm"}
# daze or silence only creatures, only from stealth, only with a talent, or a knock of somebody else's
KNOWN = {120, 703, 781, 1822, 6343, 31935, 113656, 191427, 205273, 255937, 279302}


def fetch(name, product="wow"):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product={product}", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return list(csv.DictReader(answer.read().decode().splitlines(keepends=True)))


with concurrent.futures.ThreadPoolExecutor(3) as pool:
    categories, effects, texts = pool.map(fetch, ("SpellCategories", "SpellEffect", "Spell"))
kind = {int(row["SpellID"]): TYPES[int(row["DiminishType"])] for row in categories if row["DifficultyID"] == "0" and int(row["DiminishType"]) in TYPES}
leads = collections.defaultdict(set) # the button often only starts the spell that stuns: as a trigger, or named in its text
for row in effects:
    leads[int(row["SpellID"])].add(int(row["EffectTriggerSpell"]))
for row in texts:
    leads[int(row["ID"])] |= {int(found) for found in re.findall(r"\$(?:@spelldesc)?(\d{3,})", row["Description_lang"] or "")}


def kinds(spell):
    near = {spell} | leads[spell]
    for one in list(near - {spell}):
        near |= leads[one]
    return {kind[one] for one in near if one in kind}


source = open(os.path.join(HERE, "../SlideUI/ClassCalls.lua")).read()
block = source[source.index("local KINDS"):source.index("local WORDS")]
ours = {int(spell): name for name, spells in re.findall(r"(\w+) = \{([\d, ]+)\}", block) for spell in spells.split(",")}
for spell, name in ours.items():
    if name not in kinds(spell):
        print(f"{spell} stands under {name}, the game says {kinds(spell) or 'none'}")
for line in open(os.path.join(HERE, "spells.tsv")):
    spell, name, owner, where, *_ = line.rstrip("\n").split("\t")
    if where == "button" and int(spell) not in ours and int(spell) not in KNOWN and kinds(int(spell)):
        print(f"missing: {spell} {name} ({owner}): {', '.join(kinds(int(spell)))}")

FOREVER = {1: "roots", 4: "stuns", 8: "mind control", 16: "incapacitates", 32: "fears", 64: "silences", 128: "no other stun", 512: "stuns that come by chance", 1024: "roots that come by chance"}
BY_HAND = {1499, 14310, 14311, 11255} # traps and Counterspell: another spell does it, which the table doesn't name
with concurrent.futures.ThreadPoolExecutor(3) as pool:
    categories, effects, skills = pool.map(lambda name: fetch(name, "wowf"), ("SpellCategories", "SpellEffect", "SkillLineAbility"))
kind = {int(row["SpellID"]): FOREVER[int(row["DiminishType"])] for row in categories if row["DifficultyID"] == "0" and int(row["DiminishType"]) in FOREVER}
leads = collections.defaultdict(set)
for row in effects:
    leads[int(row["SpellID"])].add(int(row["EffectTriggerSpell"]))
source = open(os.path.join(HERE, "../SlideUI/Forever.lua")).read()
block = source[source.index("local RETURNS"):source.index("local wordsOf")]
ours = {int(spell): name for name, spells in re.findall(r'\{"([\w ]+)", \{([\d, ]+)\}', block) for spell in spells.split(",")}
theirs = {}
for spell in {int(row["Spell"]) for row in skills}:
    found = kind.get(spell) or next((kind[one] for one in leads[spell] if one in kind), None)
    if found:
        theirs[spell] = found
for spell in sorted(set(ours) | set(theirs)):
    if ours.get(spell) != theirs.get(spell) and spell not in BY_HAND:
        print(f"WoW Forever: {spell} stands under {ours.get(spell)}, the game says {theirs.get(spell)}")
