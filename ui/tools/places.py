#!/usr/bin/env python3
"""Writes SlideUI/Places.lua: where the merchants, trainers and mailboxes of WoW Forever stand, which only Blizzard's servers know.
From ForeverDB (github.com/foreverfraddons/forever-db, GPL-3.0), new every day. Run it after a patch; places.py --check only says how
much would be different."""
import collections, io, json, math, os, re, sys, urllib.request, zipfile

SOURCE = "https://github.com/foreverfraddons/forever-db/releases/download/latest/tables.zip"
PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../SlideUI/Places.lua")
KINDS = "risab" # repairs, innkeeper, stable, auctions, bank
SIDES = {"A": 1, "H": 2, "AH": 0}
TOWN = 250 # yards: whose mailbox it is says the next of these who stands there

with urllib.request.urlopen(urllib.request.Request(SOURCE, headers={"User-Agent": "Mozilla/5.0"}), timeout=100) as answer:
    pack = zipfile.ZipFile(io.BytesIO(answer.read()))
def table(name):
    return json.loads(pack.read(next(one for one in pack.namelist() if one.endswith(f"/{name}.json") or one == f"{name}.json")))
names, serves, sides, spots, more = map(table, ("npc", "nsvc", "nfac", "spw", "spf"))

lines, left = [], collections.Counter()
for npc, does in serves.items():
    kinds = [one for one in KINDS if one in does]
    if "t" in does and npc in more["ClassTrainers"]:
        kinds.append(f"c{more['ClassTrainers'][npc]}/{more['ClassTrainerCaps'].get(npc, 60)}")
    if "t" in does and npc in more["ProfessionTrainers"]:
        kinds.append(f"p{more['ProfessionTrainers'][npc]}")
    if not kinds:
        continue
    places = [(row[0], row[i], row[i + 1]) for row in spots.get("c" + npc, []) if row[0] < 2 for i in range(1, len(row) - 1, 2)]
    if not places or npc not in names or npc not in sides:
        left["no place" if not places else "no name" if npc not in names else "no side"] += 1
        continue
    for continent, x, y in places:
        lines.append((continent, x, y, SIDES[sides[npc]], ",".join(kinds), re.sub(r"[:\n\"\\]", "", names[npc][0])))
stand = list(lines)
for box in more["Mailboxes"].values():
    if box["map"] < 2:
        x, y = round(box["x"]), round(box["y"])
        near = sorted((math.hypot(x - one[1], y - one[2]), one[3]) for one in stand if one[0] == box["map"])
        lines.append((box["map"], x, y, near[0][1] if near[0][0] < TOWN else 0, "m", "Mailbox"))
lines = sorted(set(":".join(map(str, one)) for one in lines))

counts = collections.Counter(kind[0] for one in lines for kind in one.split(":")[4].split(","))
print(len(lines), "places,", dict(counts), "left out:", dict(left))
assert all(counts[kind] > 20 for kind in KINDS + "cpm"), "that can't be all"
if "--check" in sys.argv:
    before = set(re.findall(r"^\d:.*$", open(PATH).read(), re.M))
    print(len(before ^ set(lines)), "lines differ from Places.lua")
    sys.exit()
with open(PATH, "w") as out:
    out.write("-- Made by tools/places.py, not by hand: who stands where in WoW Forever. The data is from ForeverDB\n"
              "-- (github.com/foreverfraddons/forever-db), GNU General Public License 3, which has it from QuestieDB, VMaNGOS, cMaNGOS,\n"
              "-- AllTheThings, Shortest Path Forever and players.\n"
              "-- continent:x:y:side (1 Alliance, 2 Horde, 0 both):what they do:name. r repairs, i inn, s stable, a auctions, b bank, m mailbox,\n"
              "-- c class and up to which level, p profession.\nlocal _, ns = ...\nns.STANDS = [[\n" + "\n".join(lines) + "\n]]\n")
print(os.path.getsize(PATH) // 1024, "KB")
