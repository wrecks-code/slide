#!/usr/bin/env python3
"""The lists of spells, compared with each other and with what the game had at the last look: python3 tools/test_data.py
After a patch, ../ui/tools/spells.py --save writes that look (../ui/tools/spells.tsv) anew. Then this says which names and numbers here are out of date."""
import ast
import json
import re
from pathlib import Path

REPLAY = Path(__file__).resolve().parent.parent
UI = REPLAY.parent / "ui"
failed = False
# In the rules, but not in that look, which only has the buttons of the classes and what they put on others: races, pets, PvP talents that work
# by themselves, what a talent or an item sets off, and spells that take the place of another one.
OTHERS = {"Shadowmeld", "War Stomp", "Haymaker", "Precognition", "Trinket", "Axe Toss", "Seduction", "Demonic Healthstone", "Zen Focus Tea",
          "Phase Shift", "Psychic Shroud", "Nullifying Shroud", "Glimpse", "Netherwalk", "Diffuse Magic", "Shield of Vengeance", "Hand of Divinity",
          "Restitution", "Cauterized", "Demonic Circle: Teleport", "Transcendence: Transfer", "Collapsing Star", "Glacial Spike", "Tempest"}
# The stun of a ghoul interrupts, but is nobody's kick.
NO_KICK = {"91807"}


def check(name, wrong):
    global failed
    failed = failed or bool(wrong)
    print("FAIL" if wrong else "ok", name, wrong or "")


def constants(text, start):
    """The lists written in capitals: name and what stands in them."""
    return {name: body for name, body in re.findall(rf"^{start}([A-Z_]+) = (.*?)(?=^\S)", text, re.S | re.M)}


spells = json.loads((REPLAY / "app/spells.json").read_text())
procs = json.loads((REPLAY / "app/procs.json").read_text())
game = {row[0]: row[1:] for line in (UI / "tools/spells.tsv").read_text().splitlines() for row in [line.split("\t")]}
names = {name.split(",")[0] for name, *_ in game.values()}
lists = {key: set(re.findall(r"\b\d{2,7}\b", re.sub("--.*", "", body)))
         for key, body in re.findall(r'\{key = "(\w+)".*?spells = \{(.*?)\}\}', (UI / "SlideUI/Spells.lua").read_text(), re.S)}

check("controls are of a kind the rules know", {id: kind for id, kind in spells["cc"].items() if kind not in {"stun", "incapacitate", "disorient", "silence", "root", "disarm"}})
check("cooldowns have a kind, seconds and a length", {id: row for id, row in spells["cds"].items() if row[0] not in ("off", "def") or not row[1] > 0 or not (row[2] is None or row[2] > 0) or row[0] == "off" and not row[2]})
check("procs name a button and how long they last", {id: row for id, row in procs.items() if not (row[0] and row[1] and 0 < row[2] <= 60)})
check("the addon knows every kick", {id for id in spells["kicks"] if id not in lists["kicks"] | NO_KICK})

# What talents do to them. Every change names spells and what it changes, and what a player needs or gets sooner is a talent or a PvP talent.
made = json.loads((REPLAY / "app/cooldowns.json").read_text())
rows = [row for table in ("spec", "talents", "pvp") for found in made[table].values() for row in found] + [row for *_, found in made["sets"] for row in found]
check("every listed cooldown is there with its talents", [id for id in [*spells["cds"], *spells["kicks"]] if id not in made["wait"]])
check("changes are of a kind the rules know", [row for row in rows if row[0] not in ("s", "%", "n", "l", "l%") or not all(isinstance(n, (int, float)) for n in (row[1] if isinstance(row[1], list) else [row[1]])) or not row[2:]])
check("what is needed or comes sooner names talents", [(table, id) for table in ("needs", "sooner", "unsure") for id, by in made[table].items() if by != 1 and not (len(by) == 2 and by[0] + by[1])])

rules, parser = (REPLAY / "app/rules.js").read_text(), (REPLAY / "slide-replay").read_text()
written = {}
for name in "EXTERNAL RESCUE TOUGH NOT_KICKABLE NO_SAVE IMMUNE NO_WALL AVOID SOFTENS GROUP ANSWERS FEARS HELPS AROUND GROUND STOPS FOLLOW SHUT".split():
    written[name] = set(re.findall(r'"([A-Z][^"]{2,})"', constants(rules, "const ")[name]))
for name in "AVOIDING PASSING LONGEST UNCAST VANISHING NUKES CC_NAMES".split():
    written[name] = set(re.findall(r'"([A-Z][^"]{2,})"', constants(parser, "")[name]))
check("every spell the rules name is still in the game", {key: sorted(wrong) for key, found in written.items() if (wrong := {name for name in found if name not in names and name not in OTHERS})})

# KICK_RANGE decides which kick a player has. One without seconds would never be back, one without a range would count for nobody.
ranged = set(re.findall(r"(\d+): \d+", re.search(r"const KICK_RANGE = \{(.*?)\}", rules).group(1)))
check("every kick has a range and seconds", ranged ^ set(spells["kicks"]) - NO_KICK)
raise SystemExit(failed)
