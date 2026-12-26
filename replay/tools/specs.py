#!/usr/bin/env python3
"""After a patch: makes app/specs.json anew, which says for a spell what spec presses it, if only one does. In battlegrounds the
combat log doesn't name anybody's spec, so what somebody pressed tells it.

The first source is the game's own table on wago.tools. What a talent gives is not in there, so your own arenas add what only
players of one spec have ever pressed, at least three of them. They are only read."""
import collections, csv, json, os, urllib.request
from pathlib import Path

csv.field_size_limit(10 ** 9)
FILE = Path(__file__).resolve().parent.parent / "app" / "specs.json"
MATCHES = Path(os.environ.get("SLIDE_REPLAY_DATA", Path.home() / ".local/share/slide-replay")) / "matches"
ENOUGH = 3


def table(name):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product=wow", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return list(csv.DictReader(answer.read().decode().splitlines()))


# Without pets, and without the one a class has before it chooses.
specs = {row["ID"] for row in table("ChrSpecialization") if row["ClassID"] != "0" and int(row["OrderIndex"]) < 4}
given, pressed = collections.defaultdict(set), collections.defaultdict(lambda: collections.defaultdict(set))
for row in table("SpecializationSpells"):
    if row["SpecID"] in specs:
        given[row["SpellID"]].add(int(row["SpecID"]))
for file in MATCHES.glob("*.json"):
    match = json.loads(file.read_text())
    for player in [] if match.get("battle") else match["players"]:
        for press in player.get("casts") or player.get("pressed") or []:
            if player["spec"]:
                pressed[str(press[1])][player["spec"]].add(player["guid"])

found = {spell: next(iter(by)) for spell, by in pressed.items() if len(by) == 1 and len(next(iter(by.values()))) >= ENOUGH}
found.update((spell, next(iter(by))) for spell, by in given.items() if len(by) == 1)
old = json.loads(FILE.read_text()) if FILE.exists() else {}
FILE.write_text(json.dumps(dict(sorted(found.items(), key=lambda row: int(row[0]))), separators=(",", ":")))
print(len(found), "spells,", len(found.keys() - old.keys()), "new,", len(old.keys() - found.keys()), "gone,", len(set(found.values())), "specs")
