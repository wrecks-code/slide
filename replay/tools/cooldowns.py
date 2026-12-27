#!/usr/bin/env python3
"""After a patch: makes app/cooldowns.json anew. app/spells.json has one cooldown for a spell, but talents change it, so this file says what
each talent, PvP talent, spec and set bonus does to it. Everything comes from the game's own tables on wago.tools, or from a folder with them:
python3 tools/cooldowns.py [folder]. With --check it changes nothing and compares the file with your own arenas instead, which are only read:
nobody presses a button sooner than possible, so a gap shorter than predicted is a mistake here or something that SOONER has to name.

What is in the file, all by the id of a spell unless it says otherwise:
  wait     seconds until it is back without any talent, or [seconds, charges]
  spec     by spec: what it changes for everybody
  talents  by the number a talent has in the combat log: what it changes
  pvp      by PvP talent: what it changes
  sets     [items, pieces, spec, changes]
  needs    [talents, PvP talents], one of which it takes to have this button or proc
  sooner   [talents, PvP talents] that bring it back sooner in the middle of a fight, nobody can say by how much. 1: always
  unsure   the same for what can put it on cooldown without a press
A change is [kind, value, spells...]: s seconds, % percent of the cooldown, n charges, l seconds it lasts longer, l% the same in percent.
Where a talent has ranks, the value is a list with one for each."""
import collections, concurrent.futures, csv, json, os, re, sys, urllib.request
from pathlib import Path

csv.field_size_limit(10 ** 9)
APP = Path(__file__).resolve().parent.parent / "app"
FILE = APP / "cooldowns.json"
MATCHES = Path(os.environ.get("SLIDE_REPLAY_DATA", Path.home() / ".local/share/slide-replay")) / "matches"
TABLES = """ChrClasses ChrSpecialization CurvePoint ItemSet ItemSetSpell PvpTalent SkillLine SkillLineAbility SkillLineXTraitTree SpecializationSpells
    SpecSetMember Spell SpellCategories SpellCategory SpellClassOptions SpellCooldowns SpellEffect SpellLabel SpellMisc SpellName TraitCond TraitDefinition
    TraitDefinitionEffectPoints TraitNode TraitNodeEntry TraitNodeXTraitNodeEntry TraitNodeXTraitCond TraitNodeGroupXTraitCond TraitNodeGroupXTraitNode""".split()
# Effects that change other spells: which aura, which of its properties, and what that means here. The first two name the spells by a mask of
# their class, the next two by a label, then come those for a charge and for a shared cooldown.
BY_MASK = {(107, 11): "s", (108, 11): "%", (107, 1): "l", (108, 1): "l%"}
BY_LABEL = {(219, 11): "s", (218, 11): "%", (219, 1): "l", (218, 1): "l%"}
BY_CHARGE, BY_CATEGORY = {453: "s", 454: "%", 411: "n"}, {341: "s"}
# The log knows a button by the number of what it does.
SAME = {200166: 191427, 342246: 342245, 184662: 403876}  # Metamorphosis, Alter Time, Shield of Vengeance
# Where the tables say something else than our own matches do. Spec 0 is every spec.
MEASURED = [
    # Divine Protection of Retribution gets 30 seconds on top after Unbreakable Spirit took its share, not before.
    ("wait", 70, 403876, 30), ("talent", 114154, 403876, "s", -18),
    ("talent", 384820, 6940, "s", -30), ("talent", 384820, 199448, "s", -30),  # Blessing of Sacrifice is back after 90 seconds
    ("talent", 379391, 375576, "s", -30),  # Quickened Invocation counts twice for Divine Toll
    ("talent", 393371, 391528, "%", -50), ("talent", 391548, 391528, "%", -50),  # Convoke the Spirits, behind another spell in the tables
]
# What brings a button back sooner in the middle of a fight, or lets it be pressed twice.
SOONER = """
152278 Anger Management: 107574 167105 1719 871
384072 Impenetrable Wall: 871
275339 Rumbling Earth: 46968
444780 Unrelenting Onslaught: 446035 227847
392928 Tirion's Devotion: 633 471195
326734 Healing Hands: 633 471195
432866 Laying Down Arms: 633 471195
469886 Authoritative Rebuke: 96231
378279 Gift of the Golden Val'kyr: 86659
378848 Coldthirst: 47528
440476 Pact of the Deathbringer: 48743 439843
434136 Bloody Fortitude: 48792
205723 Red Thirst: 55233
1256353 World Killer: 191427 200166 187827
1270444 Untethered Rage: 187827
452415 Demonic Intensity: 1246167
258887 Cycle of Hatred: 258860
393371 Cenarius' Guidance: 33891
434249 Control of the Dream: 132158 33891 205636 102560 194223 391528
202918 Light of the Sun: 78675
429539 Lunation: 202770
205673 Savage Momentum: 5217 61336
393414 Ursoc's Guidance: 102558
441206 Wingleader: 357210 433874 403631
407876 Accretion: 396286
370537 Stasis: 374251 357170 370665
248443 Ranger's Finesse: 186265
235219 Cold Snap: 45438 414658
1247798 Glaciate: 205021
443294 Heart of the Jade Serpent: 116849 392983
345829 Predestination: 122470
394110 Escape from Reality: 119996
353584 Eminence: 119996
373035 Protector of the Frail: 33206
200209 Guardian Angel: 47788
199259 Driven to Madness: 228260
1277933 Preparation: 13750 315341 51690
381828 Ace Up Your Sleeve: 315341
1265863 Gravedigger: 315341
1217092 Storm Conduit: 57994 108271
443451 Offering from Beyond: 191634
455096 Arc Discharge: 191634
409835 Impish Instincts: 48020
1259886 Cull the Weak: 1257052
"""
# These hurry everything their class has.
HURRY = {431695: "Evoker", 404977: "Evoker", 329042: "Evoker"}  # Temporal Burst, Time Skip, Emerald Slumber
# By what everybody of that spec does anyway, or by haste. Spiritwalker's Grace comes back sooner for Elemental, the tables don't say why. Deep Breath is
# in the log twice, and nothing in the tables says when Void Metamorphosis is back.
ALWAYS = {198013, 2050, 88625, 280719, 79206, 433874, 1217607}  # Eye Beam, Holy Word: Serenity and Chastise, Secret Technique
# Temporal Realignment and Worthy Sacrifice use Alter Time and Blessing of Sacrifice up without a press.
UNSURE = {1244090: [342246, 342245], 469279: [6940]}
LEAST = 10


def load(name):
    if folder:
        with open(Path(folder) / f"{name}.csv", newline="") as file:
            return [row for row in csv.DictReader(file) if row.get("DifficultyID", "0") == "0"]
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product=wow", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return [row for row in csv.DictReader(answer.read().decode().splitlines(keepends=True)) if row.get("DifficultyID", "0") == "0"]


def short(number):
    number = round(number, 2)
    return int(number) if number == int(number) else number


def make():
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        tables = dict(zip(TABLES, pool.map(load, TABLES)))

    def groups(name, key, value):
        out = collections.defaultdict(set)
        for row in tables[name]:
            out[int(row[key])].add(int(row[value]))
        return out

    spells, procs = json.loads((APP / "spells.json").read_text()), json.loads((APP / "procs.json").read_text())
    names = {int(row["ID"]): row["Name_lang"] for row in tables["SpellName"]}
    text = {int(row["ID"]): row["Description_lang"] or "" for row in tables["Spell"]}
    passive = {int(row["SpellID"]) for row in tables["SpellMisc"] if int(row["Attributes_0"]) & 64}

    # Who has what: held[spell] = {spec: "own", "talent" or "pvp"}.
    classes = {row["ID"]: row["Name_lang"] for row in tables["ChrClasses"]}
    specs = {int(row["ID"]): classes[row["ClassID"]] for row in tables["ChrSpecialization"] if row["ClassID"] != "0" and int(row["OrderIndex"]) < 4}
    of_class = collections.defaultdict(set)
    for spec, name in specs.items():
        of_class[name].add(spec)
    lines = {row["ID"]: of_class[row["DisplayName_lang"]] for row in tables["SkillLine"] if row["CategoryID"] == "7" and row["DisplayName_lang"] in of_class}
    held = collections.defaultdict(dict)
    # A spell that only comes with a rank nobody trains any more is still listed, with the third way to get it.
    for row in tables["SkillLineAbility"]:
        if row["SkillLine"] in lines and row["AcquireMethod"] != "0":
            for spec in lines[row["SkillLine"]]:
                held[int(row["Spell"])].setdefault(spec, "old" if row["AcquireMethod"] == "3" else "own")
    for row in tables["SpecializationSpells"]:
        if int(row["SpecID"]) in specs:
            held[int(row["SpellID"])][int(row["SpecID"])] = "own"
    for row in tables["PvpTalent"]:
        if int(row["SpecID"]) in specs:
            held[int(row["SpellID"])].setdefault(int(row["SpecID"]), "pvp")
    trees = {int(row["TraitTreeID"]): lines[row["SkillLineID"]] for row in tables["SkillLineXTraitTree"] if row["SkillLineID"] in lines}
    members = groups("SpecSetMember", "SpecSet", "ChrSpecializationID")
    sees = {int(row["ID"]): members[int(row["SpecSetID"])] for row in tables["TraitCond"] if row["SpecSetID"] != "0" and row["CondType"] in ("0", "1")}
    of_node, of_group = groups("TraitNodeXTraitCond", "TraitNodeID", "TraitCondID"), groups("TraitNodeGroupXTraitCond", "TraitNodeGroupID", "TraitCondID")
    in_groups, on_node = groups("TraitNodeGroupXTraitNode", "TraitNodeID", "TraitNodeGroupID"), groups("TraitNodeXTraitNodeEntry", "TraitNodeID", "TraitNodeEntryID")
    definition, meant = {int(row["ID"]): int(row["TraitDefinitionID"]) for row in tables["TraitNodeEntry"]}, {int(row["ID"]): row for row in tables["TraitDefinition"]}
    entries = {}
    for row in tables["TraitNode"]:
        node, tree = int(row["ID"]), int(row["TraitTreeID"])
        if tree not in trees:
            continue
        conditions = of_node[node].union(*(of_group[group] for group in in_groups[node]))
        seen = (set().union(*(sees[condition] for condition in conditions if condition in sees)) or trees[tree]) & trees[tree]
        for entry in on_node[node]:
            if what := meant.get(definition.get(entry)):
                entries[entry] = int(what["SpellID"]) or int(what["VisibleSpellID"])
                for key in ("SpellID", "VisibleSpellID"):
                    for spec in seen if int(what[key]) else ():
                        held[int(what[key])].setdefault(spec, "talent")
    gives = collections.defaultdict(set)
    for entry, spell in entries.items():
        gives[spell].add(entry)

    # Cooldowns and charges.
    wait, charges, by_charge, by_category = {}, {}, collections.defaultdict(set), collections.defaultdict(set)
    for row in tables["SpellCooldowns"]:
        if row.get("AuraSpellID", "0") == "0":
            wait[int(row["SpellID"])] = max(int(row["RecoveryTime"]), int(row["CategoryRecoveryTime"])) / 1000
    category = {row["ID"]: row for row in tables["SpellCategory"]}
    for row in tables["SpellCategories"]:
        spell, own = int(row["SpellID"]), category.get(row["ChargeCategory"])
        by_charge[int(row["ChargeCategory"])].add(spell)
        by_category[int(row["Category"])].add(spell)
        if own and int(own["ChargeRecoveryTime"]):
            wait[spell], charges[spell] = int(own["ChargeRecoveryTime"]) / 1000, int(own["MaxCharges"])
    listed = {int(spell) for key in ("cds", "kicks") for spell in spells[key]}
    for spell in listed:
        if not wait.get(spell):
            wait[spell] = wait.get(SAME.get(spell)) or (spells["cds"].get(str(spell)) or [0, spells["kicks"].get(str(spell))])[1]
    timed = listed | {int(spell) for spell in spells["cc"] if wait.get(int(spell), 0) >= LEAST} | {spell for spell in held if spell not in passive and wait.get(spell, 0) >= LEAST}
    lasting = {int(spell) for spell in [*spells["cds"], *spells["cc"], *procs]}

    # What one spell changes about others.
    labels, family = groups("SpellLabel", "LabelID", "SpellID"), collections.defaultdict(dict)
    whole = lambda row, name: [int(row[f"{name}_{i}"]) & 0xFFFFFFFF for i in range(4)]
    for row in tables["SpellClassOptions"]:
        family[int(row["SpellClassSet"])][int(row["SpellID"])] = whole(row, "SpellClassMask")
    clan = {spell: name for name, rows in family.items() if name for spell in rows}
    effects, leads = collections.defaultdict(list), groups("SpellEffect", "SpellID", "EffectTriggerSpell")
    for row in tables["SpellEffect"]:
        effects[int(row["SpellID"])].append(row)
    curve, points = collections.defaultdict(dict), collections.defaultdict(dict)
    for row in tables["CurvePoint"]:
        curve[row["CurveID"]][int(float(row["Pos_0"]))] = float(row["Pos_1"])
    for row in tables["TraitDefinitionEffectPoints"]:
        points[int(row["TraitDefinitionID"])][row["EffectIndex"]] = (row["OperationType"], curve[row["CurveID"]])

    def touched(spell, row):
        aura, what = int(row["EffectAura"]), int(row["EffectMiscValue_0"])
        if kind := BY_MASK.get((aura, what)):
            mask = whole(row, "EffectSpellClassMask")
            return kind, {other for other, bits in family[clan.get(spell)].items() if any(a & b for a, b in zip(mask, bits))}
        if kind := BY_LABEL.get((aura, what)):
            return kind, labels[int(row["EffectMiscValue_1"])]
        if kind := BY_CHARGE.get(aura):
            return kind, by_charge[what]
        return BY_CATEGORY.get(aura), by_category[what]

    def changes(spell, by=None):
        """{(kind, value or a value by rank): spells} of a spell and of what its text hands over to."""
        found, chain = collections.defaultdict(set), [spell]
        for one in chain:
            chain += [other for other in sorted(leads[one] | {int(n) for n in re.findall(r"\$@spelldesc(\d+)", text.get(one, ""))}) if other in passive and other not in held and other not in chain]
        for one in chain:
            for row in effects[one]:
                kind, hit = touched(one, row)
                hit = {other for other in hit if other in (lasting if kind[0] == "l" else timed)} if kind else ()
                # What has charges only listens to effects on the charge.
                if kind in ("s", "%"):
                    hit = {other for other in hit if (int(row["EffectAura"]) in BY_CHARGE) == (other in charges)}
                if not hit:
                    continue
                base, scale = float(row["EffectBasePointsF"]), float(row["PvpMultiplier"] or 1) / (1000 if kind in ("s", "l") else 1)
                how, ranks = points[by].get(row["EffectIndex"], ("", {})) if one == spell else ("", {})
                values = [short(value * scale * (base if how == "1" else 1)) for _, value in sorted(ranks.items())] if how in ("0", "1") else [short(base * scale)]
                if any(values):
                    hit |= {other for other, button in SAME.items() if button in hit}
                    found[kind, tuple(values) if len(values) > 1 else values[0]] |= hit
        return found

    def rows(found):
        return [[kind, list(value) if isinstance(value, tuple) else value, *sorted(hit)] for (kind, value), hit in sorted(found.items(), key=str) if hit]

    of_spec = collections.defaultdict(lambda: collections.defaultdict(set))
    for spell, how in held.items():
        for spec, way in how.items() if spell in passive else ():
            for change, hit in changes(spell).items() if way == "own" else ():
                of_spec[spec][change] |= hit
    of_entry = {entry: changes(spell, definition[entry]) for entry, spell in entries.items()}
    of_pvp = {spell: changes(spell) for spell, how in held.items() if "pvp" in how.values()}
    for kind, who, spell, *change in MEASURED:
        if kind == "wait":
            for key, hit in of_spec[who].items():
                if key[0] in ("s", "%"):
                    hit.discard(spell)
            of_spec[who]["s", change[0]].add(spell)
        else:
            if who not in gives:
                print(f"No talent any more: {who} {names.get(who)}")
            for entry in gives[who]:
                for key, hit in of_entry[entry].items():
                    if key[0] in ("s", "%"):
                        hit.discard(spell)
                of_entry[entry][tuple(change)].add(spell)

    # The pieces of a class set, only of this expansion: older ones do nothing any more.
    pieces = [(row, re.search(r" (\d+)\.\d+ Class Set", names.get(int(row["SpellID"]), ""))) for row in tables["ItemSetSpell"]]
    newest, items = max(int(found[1]) for _, found in pieces if found), {row["ID"]: sorted(int(row[key]) for key in row if key.startswith("ItemID") and row[key] != "0") for row in tables["ItemSet"]}
    sets = [[items[row["ItemSetID"]], int(row["Threshold"]), int(row["ChrSpecID"]), change] for row, found in pieces if found and int(found[1]) == newest and (change := rows(changes(int(row["SpellID"]))))]

    # What it takes to have a button. Another version of it has another number, but the same name.
    alike = collections.defaultdict(set)
    for spell in held:
        alike[names.get(spell)].add(spell)

    def takes(sources):
        ways = {way for spell in sources for way in held[spell].values()}
        if ways and ways <= {"talent", "pvp"}:
            return [sorted(entry for spell in sources for entry in gives[spell]), sorted(spell for spell in sources if "pvp" in held[spell].values())]

    needs = {spell: need for spell in sorted(timed) if (need := takes(alike[names.get(spell)]))}
    for proc in map(int, procs):
        # What sets a proc off names it in its text or in one of its effects, sometimes by way of another spell.
        def reaches(spell):
            chain = [spell]
            for one in chain:
                chain += [other for other in leads[one] | {int(n) for n in re.findall(r"\$@?(?:spelldesc|spellname|spellicon|spellaura)?(\d{4,7})", text.get(one, ""))} if other not in chain and other not in held and len(chain) < 60]
            return proc in chain
        if need := takes({spell for spell in held if reaches(spell)} | alike[names.get(proc)]):
            needs[proc] = need

    def by_source(rows_):
        out = collections.defaultdict(lambda: [set(), set()])
        for source, hit in rows_:
            for spell in hit:
                out[spell][0] |= gives[source]
                out[spell][1] |= {source} if "pvp" in held[source].values() else set()
        return {spell: [sorted(a), sorted(b)] for spell, (a, b) in sorted(out.items())}

    named = [(int(source), name, [int(spell) for spell in hit.split()]) for source, name, hit in re.findall(r"^(\d+) (.*?): ([\d ]+)$", SOONER, re.M)]
    for source, name, _ in named:
        if names.get(source) != name or source not in held:
            print(f"SOONER: {source} {name} is gone from the game")
    sooner = by_source([(source, hit) for source, _, hit in named] + [(source, [spell for spell in listed if any(specs[spec] == name for spec in held.get(spell, held.get(SAME.get(spell), {})))]) for source, name in HURRY.items()])
    sooner = {spell: 1 if spell in ALWAYS else by for spell, by in {**dict.fromkeys(ALWAYS), **sooner}.items()}

    keep = lambda table: {str(key): change for key, found in sorted(table.items()) if (change := rows(found))}
    return {"wait": {str(spell): [short(wait[spell]), charges[spell]] if charges.get(spell, 1) != 1 else short(wait[spell]) for spell in sorted(timed) if wait.get(spell)},
            "spec": keep(of_spec), "talents": keep(of_entry), "pvp": keep(of_pvp), "sets": sets,
            "needs": {str(spell): need for spell, need in sorted(needs.items())}, "sooner": {str(spell): by for spell, by in sorted(sooner.items())},
            "unsure": {str(spell): by for spell, by in by_source(UNSURE.items()).items()}}, names


def check():
    """The shortest gap everybody left between two presses, next to what their talents say. The rules in app/rules.js reckon the same way."""
    data, listed = json.loads(FILE.read_text()), json.loads((APP / "spells.json").read_text())
    listed = listed["cds"].keys() | listed["kicks"].keys()
    names, seen, fits, without = {}, collections.defaultdict(list), collections.Counter(), collections.Counter()

    def has(by, talents, pvp):
        return by == 1 or bool(by) and (any(entry in talents for entry in by[0]) or any(spell in pvp for spell in by[1]))

    for file in sorted(MATCHES.glob("*.json")):
        match = json.loads(file.read_text())
        if match.get("battle"):
            continue
        names.update(match["spells"])
        for part in match.get("rounds") or [match]:
            names.update(part.get("spells", {}))
            for index, player in enumerate(part["players"]):
                who = match["players"][index]
                if not who.get("talents"):
                    continue
                talents, pvp = dict(zip(who["talents"], who["ranks"])), {int(spell) for spell in who["pvp"]}
                worn = collections.Counter(id for id, *_ in who.get("gear") or [])
                mine = [(row, 1) for row in data["spec"].get(str(who["spec"]), [])] + [(row, rank) for entry, rank in talents.items() for row in data["talents"].get(str(entry), [])]
                mine += [(row, 1) for spell in pvp for row in data["pvp"].get(str(spell), [])]
                mine += [(row, 1) for items, pieces, spec, change in data["sets"] if spec in (0, who["spec"]) and sum(worn[id] > 0 for id in items) >= pieces for row in change]
                presses = collections.defaultdict(list)
                for t, spell, *_ in player.get("casts") or []:
                    presses[str(spell)].append(t)
                for spell, times in presses.items():
                    if spell not in data["wait"]:
                        continue
                    if (need := data["needs"].get(spell)) and not has(need, talents, pvp):
                        without[spell] += 1
                    base = data["wait"][spell]
                    seconds, charges, share = *(base if isinstance(base, list) else (base, 1)), 1
                    for (kind, value, *hit), rank in mine:
                        if int(spell) in hit:
                            value = value[min(rank, len(value)) - 1] if isinstance(value, list) else value
                            seconds, charges, share = seconds + value * (kind == "s"), charges + value * (kind == "n"), share * (1 + value / 100 if kind == "%" else 1)
                    seconds, charges = round(seconds * share, 1), max(1, int(charges))
                    gaps = [b - a for a, b in zip(times, times[charges:]) if b - a > 2]
                    seen[spell, seconds, charges, has(data["sooner"].get(spell), talents, pvp)].append((who["guid"], gaps))
    print("spell, predicted, players, gaps, shortest, how many are too short")
    for (spell, seconds, charges, sooner), rows in sorted(seen.items(), key=lambda row: (names.get(row[0][0], ""), row[0])):
        gaps = [gap for _, found in rows for gap in found]
        early = sum(gap < seconds - 1 for gap in gaps)
        if spell in listed:
            fits["sooner" if sooner else "gaps"] += len(gaps)
            fits["early" if not sooner else "early, known"] += early
        if early and not sooner or spell in listed and gaps and "--all" in sys.argv:
            print(f"{'  ' if spell in listed else '- '}{spell} {names.get(spell)}: {seconds:g}{f' x{charges}' if charges > 1 else ''}, {len({guid for guid, _ in rows})}, {len(gaps)}, {min(gaps):.1f}, {early}{', known to be sooner' if sooner else ''}")
    print("Pressed without the talent for it:", {f"{spell} {names.get(spell)}": n for spell, n in without.items()})
    print(dict(fits))


folder = next((argument for argument in sys.argv[1:] if not argument.startswith("--")), None)
if "--check" in sys.argv:
    check()
else:
    new, names = make()
    old = json.loads(FILE.read_text()) if FILE.exists() else {}
    for key in new:
        if isinstance(new[key], dict) and old:
            for one in sorted(new[key].keys() | old.get(key, {}).keys(), key=int):
                if new[key].get(one) != old.get(key, {}).get(one):
                    print(f"{key}: {one} {names.get(int(one), '') if key != 'talents' else ''}: {old.get(key, {}).get(one, 'new')} -> {new[key].get(one, 'out')}")
    FILE.write_text(json.dumps(new, separators=(",", ":")))
    print(", ".join(f"{len(value)} {key}" for key, value in new.items()))
