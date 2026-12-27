#!/usr/bin/env python3
"""After a patch: what changed for the spell lists. Reads the game's own tables from wago.tools.

  tools/spells.py            compares the live game with tools/spells.tsv and checks Spells.lua and ClassCalls.lua
  tools/spells.py wowxptr    the same against the test realm, to see what the next patch brings
  tools/spells.py --procs    writes PROC_SPELLS in Spells.lua: what the game can light up, by class
  tools/spells.py --save     writes tools/spells.tsv anew, once the lists are up to date

The marks (important, big, external) are bits of the spell; found by comparing with spells whose mark is known."""
import collections, concurrent.futures, csv, os, re, sys, urllib.error, urllib.request

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(HERE, "spells.tsv")
PRODUCT = next((word for word in sys.argv[1:] if not word.startswith("-")), "wow")
TABLES = """SpellName SpellMisc SpellEffect ChrSpecialization SpecializationSpells PvpTalent SkillLine SkillLineAbility
    TraitDefinition TraitNodeEntry TraitNodeXTraitNodeEntry TraitNode SkillLineXTraitTree
    SpellActivationOverlay SpellClassOptions""".split()
MARKS = {"important": (15, 11), "big": (16, 0), "external": (15, 19)}
CLASSES = "Warrior Paladin Hunter Rogue Priest,Death Knight,Shaman Mage Warlock Monk Druid,Demon Hunter,Evoker"
CLASSES = [name for part in CLASSES.split(",") for name in ([part] if part in ("Death Knight", "Demon Hunter") else part.split())]
CALLED = {name.replace(" ", "").upper() for name in CLASSES}
# The masks hit these too, but nobody presses them for a proc.
NEVER = {"Demonic Gateway", "Burning Rush", "Redemption", "Absolution", "Rebirth", "Leap of Faith", "Grappling Hook", "Illidan's Grasp", "Charge", "Hover", "Death and Decay"}
ON_UNIT = {6, 27, 35, 65, 119, 128, 129, 143}
PROTECTS = {28, 39, 40, 69, 74}  # reflects, immune to a school or to damage, absorbs


def fetch(name, product=PRODUCT):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product={product}", headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(request, timeout=100) as answer:
            return name, answer.read().decode().splitlines(keepends=True)
    except urllib.error.HTTPError:
        if name != "SpellName" or product == "wow":
            raise
        print("The names are missing for this build: those of the live game stand in, new spells have none.")
        return fetch(name, "wow")


with concurrent.futures.ThreadPoolExecutor(6) as pool:
    raw = dict(pool.map(fetch, TABLES))


def table(name):
    return csv.DictReader(raw[name])


names = {int(row["ID"]): row["Name_lang"] for row in table("SpellName")}
line = {row["ID"]: row["DisplayName_lang"] for row in table("SkillLine") if row["CategoryID"] == "7" and row["DisplayName_lang"] in CLASSES}
spec = {row["ID"]: CLASSES[int(row["ClassID"]) - 1] for row in table("ChrSpecialization") if 0 < int(row["ClassID"]) <= len(CLASSES)}

# [spell] = the classes that have it today: spellbook, specs, PvP talents and what hangs in a talent tree.
held = collections.defaultdict(set)
for row in table("SkillLineAbility"):
    if row["SkillLine"] in line and row["AcquireMethod"] != "0":
        held[int(row["Spell"])].add(line[row["SkillLine"]])
for name in ("SpecializationSpells", "PvpTalent"):
    for row in table(name):
        if row["SpecID"] in spec:
            held[int(row["SpellID"])].add(spec[row["SpecID"]])
trees = collections.defaultdict(set)
for row in table("SkillLineXTraitTree"):
    if row["SkillLineID"] in line:
        trees[row["TraitTreeID"]].add(line[row["SkillLineID"]])
node = {row["ID"]: row["TraitTreeID"] for row in table("TraitNode")}
entry, definition = collections.defaultdict(set), collections.defaultdict(set)
for row in table("TraitNodeXTraitNodeEntry"):
    entry[row["TraitNodeEntryID"]] |= trees.get(node.get(row["TraitNodeID"]), set())
for row in table("TraitNodeEntry"):
    definition[row["TraitDefinitionID"]] |= entry[row["ID"]]
for row in table("TraitDefinition"):
    for key in ("SpellID", "VisibleSpellID"):
        if definition[row["ID"]] and int(row[key]):
            held[int(row[key])] |= definition[row["ID"]]

marks, passive, there = collections.defaultdict(list), set(), set()
for row in table("SpellMisc"):
    if row["DifficultyID"] == "0":
        spell = int(row["SpellID"])
        there.add(spell)
        if int(row["Attributes_0"]) & 64:
            passive.add(spell)
        for mark, (word, bit) in MARKS.items():
            if int(row[f"Attributes_{word}"]) >> bit & 1:
                marks[spell].append(mark)
does, leads = collections.defaultdict(set), collections.defaultdict(set)
for row in table("SpellEffect"):
    if row["DifficultyID"] == "0":
        spell, aura, amount = int(row["SpellID"]), int(row["EffectAura"]), float(row["EffectBasePointsF"])
        if int(row["EffectTriggerSpell"]):
            leads[spell].add(int(row["EffectTriggerSpell"]))
        if int(row["Effect"]) in ON_UNIT:
            if aura in PROTECTS or aura == 87 and amount <= -20 or aura == 49 and amount >= 50:
                does[spell].add("protects")
            elif aura == 33 and -100 < amount <= -30:
                does[spell].add("slows")
            elif aura in (67, 254, 278):
                does[spell].add("disarms")

# What a class has leads to other spells: the buff behind the button.
owner = {spell: set(classes) for spell, classes in held.items()}
for _ in range(2):
    for spell, classes in list(owner.items()):
        for other in leads[spell]:
            owner.setdefault(other, set()).update(classes)

now = {}
for spell, classes in owner.items():
    button = spell in held and spell not in passive
    if spell in there and (button or spell not in passive and (marks[spell] or does[spell])):
        now[spell] = (names.get(spell, "no name yet"), "/".join(sorted(classes)), "button" if button else "effect", " ".join(marks[spell] + sorted(does[spell])))

if "--procs" in sys.argv:
    # A proc is a buff that names what lights up by class set and mask, as everything that works on certain spells does.
    options = {int(row["SpellID"]): (row["SpellClassSet"], [int(row[f"SpellClassMask_{i}"]) for i in range(4)]) for row in table("SpellClassOptions")}
    lit = collections.defaultdict(dict)
    buttons = [(spell, *options[spell]) for spell in held if spell not in passive and spell in options and options[spell][0] != "0"]
    plain = lambda spell: re.sub(r"[^a-z ]", "", names.get(spell, "").lower())
    called = collections.defaultdict(set) # many a buff is set off by a script, then only its name says whose it is
    for spell, classes in held.items():
        called[plain(spell)] |= classes
    for row in table("SpellActivationOverlay"):
        buff = int(row["SpellID"])
        mask = [int(row[f"IconHighlightSpellClassMask_{i}"]) for i in range(4)]
        whose = owner.get(buff, set()) | called[plain(buff)]
        if not whose or buff not in options or not any(mask):
            continue
        hit = [spell for spell, family, own in buttons if family == options[buff][0] and any(a & b for a, b in zip(mask, own))]
        if len({names[spell] for spell in hit}) > 6: # a mask that fits half the class says nothing
            continue
        for spell in hit:
            for name in held[spell] & whose:
                if names[spell] not in NEVER:
                    lit[name].setdefault(names[spell], set()).add(spell)
    path = os.path.join(HERE, "../SlideUI/Spells.lua")
    text = open(path).read()
    head, tail = text.split("-- PROCS BEGIN\n")[0], text.split("-- PROCS END\n")[1]
    rows = "".join(f"    {name.replace(' ', '').upper()} = {{{', '.join(str(spell) for _, spells in sorted(lit[name].items()) for spell in sorted(spells))}}}, -- {', '.join(sorted(lit[name]))}\n" for name in sorted(lit))
    with open(path, "w") as out:
        out.write(f"{head}-- PROCS BEGIN\nlocal PROC_SPELLS = {{\n{rows}}}\n-- PROCS END\n{tail}")
    print(rows)
    sys.exit()

if "--save" in sys.argv:
    with open(STATE, "w") as out:
        for spell in sorted(now):
            out.write("\t".join((str(spell),) + now[spell]) + "\n")
    print(len(now), "spells saved")
    sys.exit()


def numbers(text):
    return [int(number) for number in re.findall(r"\b\d{2,7}\b", re.sub("--.*", "", text))]


lists = {}
with open(os.path.join(HERE, "../SlideUI/Spells.lua")) as source:
    for key, body in re.findall(r'\{key = "(\w+)".*?spells = \{(.*?)\}\}', source.read(), re.S):
        lists[key] = numbers(body)
print("Spell lists, entries the game no longer has:")
for key, spells in lists.items():
    for spell in spells:
        if spell not in there:
            print(f"  {key}: {spell} is gone from the game")
print("Class hints, spells that class can't have any more:")
with open(os.path.join(HERE, "../SlideUI/ClassCalls.lua")) as source:
    mine, pets = None, {"Spell Lock", "Axe Toss"}
    for text in source:
        mine = mine if text[0].isspace() else None # what isn't indented belongs to no class
        for name, rest in re.findall(r"(?:\b([A-Z]{4,}) = \{)?((?:(?!\b[A-Z]{4,} = \{).)+)", re.sub("--.*", "", text)):
            mine = name if name in CALLED else mine
            for spell in numbers(rest) if mine else []:
                have = {name.replace(" ", "").upper() for name in owner.get(spell, ())}
                if spell > 99 and mine not in have and names.get(spell) not in pets:
                    print(f"  {mine}: {spell} {names.get(spell, 'gone from the game')}")

listed = {spell for spells in lists.values() for spell in spells}
old = {}
if os.path.exists(STATE):
    with open(STATE) as source:
        for text in source:
            spell, *rest = text.rstrip("\n").split("\t")
            old[int(spell)] = tuple(rest)
print("Since the last look:")
for title, spells in (("new", now.keys() - old.keys()), ("gone", old.keys() - now.keys())):
    for spell in sorted(spells, key=lambda id: ((now.get(id) or old[id])[1], id)):
        name, classes, kind, what = now.get(spell) or old[spell]
        print(f"  {title}: {classes}: {spell} {name} ({kind}{', ' + what if what else ''}){' in our lists' if spell in listed else ''}")
for spell in sorted(now.keys() & old.keys()):
    if now[spell][3] != old[spell][3]:
        print(f"  changed: {now[spell][1]}: {spell} {now[spell][0]}: {old[spell][3] or 'nothing'} -> {now[spell][3] or 'nothing'}")
