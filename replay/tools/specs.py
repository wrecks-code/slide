#!/usr/bin/env python3
"""After a patch: makes app/specs.json anew, which says for a spell what spec presses it, if only one does. In battlegrounds the
combat log doesn't name anybody's spec, so what somebody pressed tells it.

The game's own tables on wago.tools say it: what a spec is given, its PvP talents, and what only its side of the talent tree has.
Your own arenas add what only players of one spec have ever pressed, at least three of them, unless the tables give it to other
specs too. They are only read."""
import collections, concurrent.futures, csv, json, os, urllib.request
from pathlib import Path

csv.field_size_limit(10 ** 9)
FILE = Path(__file__).resolve().parent.parent / "app" / "specs.json"
MATCHES = Path(os.environ.get("SLIDE_REPLAY_DATA", Path.home() / ".local/share/slide-replay")) / "matches"
ENOUGH = 3


def table(name):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product=wow", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return list(csv.DictReader(answer.read().decode().splitlines()))


TABLES = """ChrClasses ChrSpecialization SpecializationSpells PvpTalent SkillLine SkillLineAbility SkillLineXTraitTree SpecSetMember SpellMisc SpellName
    TraitCond TraitDefinition TraitNode TraitNodeEntry TraitNodeXTraitNodeEntry TraitNodeXTraitCond TraitNodeGroupXTraitCond TraitNodeGroupXTraitNode""".split()
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    tables = dict(zip(TABLES, pool.map(table, TABLES)))


def groups(name, key, value):
    out = collections.defaultdict(set)
    for row in tables[name]:
        out[row[key]].add(row[value])
    return out


# Without pets, and without the one a class has before it chooses.
specs = {row["ID"]: row["ClassID"] for row in tables["ChrSpecialization"] if row["ClassID"] != "0" and int(row["OrderIndex"]) < 4}
classes = {row["Name_lang"]: {spec for spec, of in specs.items() if of == row["ID"]} for row in tables["ChrClasses"]}
lines = {row["ID"]: classes[row["DisplayName_lang"]] for row in tables["SkillLine"] if row["CategoryID"] == "7" and row["DisplayName_lang"] in classes}
given, pressed = collections.defaultdict(set), collections.defaultdict(lambda: collections.defaultdict(set))
for row in tables["SkillLineAbility"]:
    if row["SkillLine"] in lines and row["AcquireMethod"] != "0":
        given[row["Spell"]] |= lines[row["SkillLine"]]
for name in ("SpecializationSpells", "PvpTalent"):
    for row in tables[name]:
        if row["SpecID"] in specs:
            given[row["SpellID"]].add(row["SpecID"])
# A node of the tree belongs to the specs that can see it: a condition of its own or of its group says which.
trees = {row["TraitTreeID"]: lines[row["SkillLineID"]] for row in tables["SkillLineXTraitTree"] if row["SkillLineID"] in lines}
members = groups("SpecSetMember", "SpecSet", "ChrSpecializationID")
sees = {row["ID"]: members[row["SpecSetID"]] for row in tables["TraitCond"] if row["SpecSetID"] != "0" and row["CondType"] in ("0", "1")}
of_node, of_group = groups("TraitNodeXTraitCond", "TraitNodeID", "TraitCondID"), groups("TraitNodeGroupXTraitCond", "TraitNodeGroupID", "TraitCondID")
in_groups, entries = groups("TraitNodeGroupXTraitNode", "TraitNodeID", "TraitNodeGroupID"), groups("TraitNodeXTraitNodeEntry", "TraitNodeID", "TraitNodeEntryID")
definition, spells = {row["ID"]: row["TraitDefinitionID"] for row in tables["TraitNodeEntry"]}, {row["ID"]: row for row in tables["TraitDefinition"]}
for node in tables["TraitNode"]:
    if node["TraitTreeID"] in trees:
        conditions = of_node[node["ID"]].union(*(of_group[group] for group in in_groups[node["ID"]]))
        seen = set().union(*(sees[condition] for condition in conditions if condition in sees)) or trees[node["TraitTreeID"]]
        for entry in entries[node["ID"]]:
            for key in ("SpellID", "VisibleSpellID"):
                given[spells.get(definition.get(entry), {}).get(key, "0")] |= seen & trees[node["TraitTreeID"]]
# What nobody presses tells nothing.
passive = {row["SpellID"] for row in tables["SpellMisc"] if int(row["Attributes_0"]) & 64}
names = {row["ID"] for row in tables["SpellName"]}
for file in MATCHES.glob("*.json"):
    match = json.loads(file.read_text())
    for player in [] if match.get("battle") else match["players"]:
        for press in player.get("casts") or player.get("pressed") or []:
            if player["spec"]:
                pressed[str(press[1])][str(player["spec"])].add(player["guid"])

found = {spell: next(iter(by)) for spell, by in pressed.items() if len(by) == 1 and len(next(iter(by.values()))) >= ENOUGH and len(given[spell]) < 2}
found.update((spell, next(iter(by))) for spell, by in given.items() if len(by) == 1 and spell not in passive and pressed[spell].keys() <= by)
found = {spell: int(spec) for spell, spec in found.items() if spell in names}
old = json.loads(FILE.read_text()) if FILE.exists() else {}
FILE.write_text(json.dumps(dict(sorted(found.items(), key=lambda row: int(row[0]))), separators=(",", ":")))
print(len(found), "spells,", len(found.keys() - old.keys()), "new,", len(old.keys() - found.keys()), "gone,", len(set(found.values())), "specs")
