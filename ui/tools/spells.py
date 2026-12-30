#!/usr/bin/env python3
"""After a patch: what changed for the spell lists. Reads the game's own tables from wago.tools.

  tools/spells.py            compares the live game with tools/spells.tsv and checks Spells.lua and ClassCalls.lua
  tools/spells.py wowxptr    the same against the test realm, to see what the next patch brings
  tools/spells.py --procs    writes PROC_SPELLS in Spells.lua: what the game can light up, by class
  tools/spells.py --arena    every spec beside what its best 3v3 players have learned (murlok.io): what our alerts and procs ask of it,
                             places left empty, and strong spells they have that stand in none of our lists
  tools/spells.py --save     writes tools/spells.tsv anew, once the lists are up to date

The marks (important, big, external) are bits of the spell; found by comparing with spells whose mark is known."""
import collections, concurrent.futures, csv, os, re, sys, urllib.error, urllib.request

csv.field_size_limit(10 ** 9)
HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(HERE, "spells.tsv")
PRODUCT = next((word for word in sys.argv[1:] if not word.startswith("-")), "wow")
TABLES = """SpellName SpellMisc SpellEffect ChrSpecialization SpecializationSpells PvpTalent SkillLine SkillLineAbility
    TraitDefinition TraitNodeEntry TraitNodeXTraitNodeEntry TraitNode SkillLineXTraitTree
    SpellActivationOverlay SpellClassOptions""".split() + ("SpellCooldowns SpellCategories".split() if "--arena" in sys.argv else [])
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


def best_players():
    """What the best of each spec have learned, from the app beside this one: it knows how to read the page and keeps it for a day."""
    import importlib.machinery, importlib.util
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("replay", os.path.join(HERE, "../../replay/slide-replay"))
    replay = importlib.util.module_from_spec(importlib.util.spec_from_loader("replay", loader))
    loader.exec_module(replay)
    bracket = next(key for key, short in replay.BRACKETS.items() if short == "3v3")
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        specs = replay.talents()["specs"]
        return {int(one): (*specs[one], best) for one, best in zip(specs, pool.map(lambda one: replay.best_players(int(one), bracket), specs))}


CONTROL = {5: "disorients", 7: "fears", 12: "stuns", 27: "silences", 26: "roots", 6: "charms", 60: "polymorphs"}
MECHANICS = {"1": "charms", "2": "disorients", "3": "disarms", "5": "fears", "7": "roots", "9": "silences", "12": "stuns", "14": "incapacitates", "17": "polymorphs",
    "18": "banishes", "20": "shackles", "24": "horrifies", "30": "saps"}


def arena():
    waits, holds = {}, collections.defaultdict(set)
    for row in table("SpellCooldowns"):
        if row["DifficultyID"] == "0":
            waits[int(row["SpellID"])] = max(int(row["CategoryRecoveryTime"]), int(row["RecoveryTime"])) // 1000
    for row in table("SpellCategories"):
        if row["Mechanic"] in MECHANICS:
            holds[int(row["SpellID"])].add(MECHANICS[row["Mechanic"]])
    for row in table("SpellEffect"):
        if row["DifficultyID"] == "0" and row["Effect"] in ("6", "27", "35", "128") and int(row["EffectAura"]) in CONTROL:
            holds[int(row["SpellID"])].add(CONTROL[int(row["EffectAura"])])
    for spell in list(owner): # what the button sets off
        for other in leads[spell]:
            holds[spell] |= holds.get(other, set())
    own = collections.defaultdict(set)
    for row in table("SpecializationSpells"):
        own[int(row["SpecID"])].add(int(row["SpellID"]))
        if int(row["OverridesSpellID"]):
            own[int(row["SpecID"])].add(int(row["OverridesSpellID"]))
    book = {int(row["Spell"]) for row in table("SkillLineAbility") if row["SkillLine"] in line and row["AcquireMethod"] == "2"}
    talents, pvp = set(), {int(row["SpellID"]) for row in table("PvpTalent")}
    for row in table("TraitDefinition"):
        if definition[row["ID"]]:
            talents |= {int(row["SpellID"]), int(row["VisibleSpellID"])}
    kits = {}
    with open(os.path.join(HERE, "../SlideUI/ClassCalls.lua")) as source:
        block = source.read().split("ns.callSpells = ({")[1].split("})[ns.class]")[0]
    for name, body in re.findall(r"^    ([A-Z]+) = \{(.*?)\},\n(?=    [A-Z]|$)", re.sub("--.*", "", block) + "\n", re.S | re.M):
        # {spell, below which health} has only its first number for us, [spell] = seconds as well.
        kits[name] = {key: [int(one) for one in re.findall(r"\{(\d+)", rest[1:]) or re.findall(r"\[(\d+)\] =", rest) or re.findall(r"\d+", rest)] for key, rest in re.findall(r"(\w+) = ((?:\{(?:[^{}]|\{[^{}]*\})*\}))", body)}
        if "trap = true" in body:
            kits[name]["lock"] = [187650, 19577]
    with open(os.path.join(HERE, "../SlideUI/Spells.lua")) as source:
        text = source.read()
    procs = {name: numbers(body) for name, body in re.findall(r"^    ([A-Z]+) = \{(.*?)\},", text.split("-- PROCS BEGIN")[1].split("-- PROCS END")[0], re.M)}
    burst = numbers(text.split('{key = "burst"')[1].split("}}")[0])
    everywhere = set(numbers(text.split("-- PROCS BEGIN")[0]))
    for number, (name, called, best) in sorted(best_players().items(), key=lambda one: one[1][:2]):
        kind = name.replace(" ", "").upper()
        if not best:
            print(f"\n== {called} {name}: no players listed")
            continue
        learned = collections.Counter()
        for part in ("class", "spec", "hero", "pvp"):
            for what, count in best[part].items():
                learned[what] = max(learned[what], min(100, round(count / max(best["players"], 1) * 100)))
        def share(spell, listed=False): # percent of them that have it. What we list ourselves and nobody has to learn, the class has.
            given = spell in book or listed and name in held.get(spell, ()) and spell not in pvp and not any(spell in of for of in own.values())
            if spell in own[number] or spell not in talents and given:
                return 100
            return learned.get(names.get(spell), 0)
        kit = kits[kind]
        print(f"\n== {called} {name}, {best['players']} players from {best['rating'][0]} to {best['rating'][1]}")
        for key in ("kick", "lock", "follow", "burst", "peel", "guard", "defend", "purge", "cleanse"):
            has = [f"{names.get(spell)} {share(spell, True)}%" for spell in kit.get(key, []) if share(spell, True)]
            print(f"  {key}: {', '.join(has) or ('-- NOTHING' if key in ('kick', 'lock', 'defend', 'peel') else '--')}")
        lights = sorted({names[spell] for spell in procs.get(kind, []) if share(spell) >= 20})
        print(f"  procs: {', '.join(lights) or '-- NOTHING'}")
        shown = {names.get(spell) for spell in marks if "important" in marks[spell]} | {names.get(spell) for spell in burst}
        own_big = sorted({names[spell] for spell in held if name in held[spell] and spell not in passive and share(spell) >= 30 and waits.get(spell, 0) >= 45})
        print(f"  cooldowns that show while they run: {', '.join(one for one in own_big if one in shown) or '-- NOTHING'}")
        ours = {names.get(spell) for spells in kit.values() for spell in spells}
        for spell in sorted((one for one in held if name in held[one] and one not in passive and share(one) >= 30), key=lambda one: names.get(one, "")):
            what = sorted(holds.get(spell, set())) + marks[spell] + sorted(does[spell]) + sorted({word for other in leads[spell] for word in marks[other]} - set(marks[spell]))
            if names.get(spell) not in ours and (what or waits.get(spell, 0) >= 45):
                print(f"    not asked for: {spell} {names.get(spell)} {share(spell)}%, {waits.get(spell, 0)} s, {' '.join(what) or 'nothing marked'}{', in a list' if spell in everywhere else ''}")


def numbers(text):
    return [int(number) for number in re.findall(r"\b\d{2,7}\b", re.sub("--.*", "", text))]


if "--arena" in sys.argv:
    arena()
    sys.exit()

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
