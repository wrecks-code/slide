#!/usr/bin/env python3
"""Whether every spell and item Slide UI names still is in the game and has a picture, for all classes of both games, without a game.

  tools/pictures.py          the live games; the end says ok, or one line for each that is gone or has no picture

For WoW Forever also: what a reminder says a spell costs, against what the game takes for it, and long buffs of a class no reminder knows.
Reads the games' own tables from wago.tools, as tools/spells.py does."""
import collections, concurrent.futures, csv, os, re, sys, urllib.request

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
QUESTION = "134400" # the picture for what has none
# file: the parts of it that name spells or items. Numbers below 100 are counts and seconds.
FILES = {"wow": ["Spells.lua", "ClassCalls.lua", "Calls.lua", "Resource.lua", "Middle.lua"], "wowf": ["Forever.lua", "Needs.lua"]}
TABLES = {"wow": ["SpellName", "SpellMisc"], "wowf": ["SpellName", "SpellMisc", "SpellReagents", "SpellDuration", "SpellEffect", "SkillLineAbility", "SkillLine"]}
ITEMS = ["Item", "ItemSparse"]


def fetch(asked):
    game, name = asked
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product={game}", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return asked, answer.read().decode().splitlines(keepends=True)


def source(name):
    with open(os.path.join(HERE, "../SlideUI", name)) as file:
        return file.read()


asked = [(game, name) for game, tables in TABLES.items() for name in tables] + [("wowf", name) for name in ITEMS] + [("wow", "Item")]
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    raw = dict(pool.map(fetch, asked))
table = lambda game, name: csv.DictReader(raw[game, name])
wrong = 0


def say(*what):
    global wrong
    wrong += 1
    print("FAIL", *what)


names, icons = {}, {}
for game in FILES:
    names[game] = {int(row["ID"]): row["Name_lang"] for row in table(game, "SpellName")}
    icons[game] = {int(row["SpellID"]): row["SpellIconFileDataID"] for row in table(game, "SpellMisc") if row["DifficultyID"] == "0"}
item_icon = {int(row["ID"]): row["IconFileDataID"] for row in table("wowf", "Item")}
item_name = {int(row["ID"]): row["Display_lang"] for row in table("wowf", "ItemSparse")}

needs = source("Needs.lua")
item_lists = {name: [int(one) for one in re.findall(r"\b\d{4,}\b", re.search(rf"{name}(?:, \w+)? = (.*)", needs)[1])] for name in ("POISON_ITEMS", "SHARP")}
reagents = [([int(one) for one in re.findall(r"\d+", items)], int(spell)) for items, spell in re.findall(r"\{\{([\d, ]+)\}, (\d+), \d+\}", needs)]
items = {one for found in item_lists.values() for one in found} | {one for found, _ in reagents for one in found} | {2512}
for item in sorted(items):
    if item not in item_name:
        say(f"WoW Forever: item {item} is gone")
    elif item_icon.get(item, "0") in ("0", QUESTION):
        say(f"WoW Forever: {item} {item_name[item]} has no picture")

count = 0
yards = [int(one) for one in re.findall(r"= (\d{4,6}),", re.search(r"local AROUND = \{(.*?)\n\}", source("Calls.lua"), re.S)[1])]
retail_items = {int(row["ID"]) for row in table("wow", "Item")}
for item in sorted(set(yards) - retail_items):
    say(f"Calls.lua: item {item}, which measures a distance, is gone")
items |= set(yards)
# The rest of these files are numbers of creatures, pictures and specs.
PARTS = {"Spells.lua": lambda text: text.split("ns.LISTS = {")[1].split("\n}\n")[0] + text.split("-- PROCS BEGIN")[1].split("-- PROCS END")[0],
    "Needs.lua": lambda text: text.split("local anchor")[0], "Resource.lua": lambda text: re.sub(r"\[1\d{3}\] =", "", text),
    "Middle.lua": lambda text: re.sub(r"/ 1000\b", "", text)}
for game, files in FILES.items():
    for file in files:
        text = PARTS.get(file, str)(source(file))
        text = re.sub(r'"[^"\n]*"', "", re.sub(r"--.*", "", text))
        for spell in sorted({int(one) for one in re.findall(r"(?<![\w.#])\d{4,7}\b(?!\.)", text)} - items):
            count += 1
            if spell not in names[game]:
                say(f"{file}: {spell} is gone")
            elif icons[game].get(spell, "0") in ("0", QUESTION):
                say(f"{file}: {spell} {names[game][spell]} has no picture")

takes = {}
for row in table("wowf", "SpellReagents"):
    takes[int(row["SpellID"])] = {int(row[f"Reagent_{i}"]): int(row[f"ReagentCount_{i}"]) for i in range(8) if int(row[f"Reagent_{i}"])}
for found, spell in reagents:
    same = {one for one in takes if names["wowf"].get(one) == names["wowf"].get(spell)}
    eaten = {item for one in same for item in takes[one]}
    if eaten != set(found):
        say(f"WoW Forever: {names['wowf'].get(spell)} takes {sorted(item_name.get(one, one) for one in eaten)}, the reminder says {sorted(item_name.get(one, one) for one in found)}")

CLASSES = ["Warrior", "Paladin", "Hunter", "Rogue", "Priest", None, "Shaman", "Mage", "Warlock", None, "Druid"]
lasts = {row["ID"]: int(row["Duration"]) for row in table("wowf", "SpellDuration")}
length = {int(row["SpellID"]): lasts.get(row["DurationIndex"], 0) for row in table("wowf", "SpellMisc")}
known = {names["wowf"].get(int(one)) for one in re.findall(r"\b\d{3,7}\b", re.sub(r"--.*", "", needs))}
LONG = {"6", "35", "65", "119", "128", "129", "143"}
auras = {int(row["SpellID"]) for row in table("wowf", "SpellEffect") if row["Effect"] in LONG}
hers = collections.defaultdict(set)
skills = {row["ID"] for row in table("wowf", "SkillLine") if row["CategoryID"] == "7"}
for row in table("wowf", "SkillLineAbility"):
    spell, mask = int(row["Spell"]), int(row["ClassMask"])
    if row["SkillLine"] in skills and spell in auras and (length.get(spell, 0) >= 600000 or length.get(spell) == -1):
        for number, name in enumerate(CLASSES):
            if name and mask >> number & 1:
                hers[name].add(names["wowf"].get(spell))
if "--buffs" in sys.argv:
    for name, spells in sorted(hers.items()):
        print(f"{name}: long buffs without a reminder: {', '.join(sorted(one for one in spells if one not in known))}")
print("ok" if not wrong else "FAIL", count, "spells and", len(items), "items")
sys.exit(wrong > 0)
