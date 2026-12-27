#!/usr/bin/env python3
"""After a patch: makes the cooldowns and kicks in app/spells.json anew from the game's own tables on wago.tools and says what
changed. The crowd control in that file and app/procs.json are not touched, but what doesn't fit the tables there is said as well.

A button counts as defensive when the game marks it as a big or external defensive, and as offensive when it marks it as important.
What has no mark and still decides matches is in DEFENSIVE and OFFENSIVE. Seconds and durations come from the game, except the
few in WAITS and LASTS. A name that no longer fits its number is reported: then the patch replaced that spell."""
import collections, concurrent.futures, csv, json, re, urllib.request
from pathlib import Path

csv.field_size_limit(10 ** 9)
FILE = Path(__file__).resolve().parent.parent / "app" / "spells.json"
TABLES = """SpellName SpellMisc SpellEffect SpellDuration SpellCooldowns SpellCategories SpellCategory SpellClassOptions ChrSpecialization
    SpecializationSpells PvpTalent SkillLine SkillLineAbility TraitDefinition TraitNodeEntry TraitNodeXTraitNodeEntry TraitNode SkillLineXTraitTree""".split()
# Bits of a spell: which word of its attributes, which bit.
MARKS = {"important": (15, 11), "big": (16, 0), "external": (15, 19)}
INTERRUPT, DAMAGE = "68", "2"

# Defensives, big heals and what gets someone out of trouble. Bladestorm hurts, but waiting for the crowd control it ignores is no mistake.
DEFENSIVE = """
49039 Lichborne, 48743 Death Pact, 51052 Anti-Magic Zone
198589 Blur, 196718 Darkness, 204021 Fiery Brand, 187827 Metamorphosis, 206803 Rain from Above, 205604 Reverse Magic
740 Tranquility, 33891 Incarnation: Tree of Life, 132158 Nature's Swiftness, 473909 Ancient of Lore, 354654 Grove Protection, 1261867 Heart of the Wild
374227 Zephyr, 363534 Rewind, 370960 Emerald Communion, 359816 Dream Flight, 377509 Dream Projection, 370537 Stasis, 374251 Cauterizing Flame, 370665 Rescue, 378441 Time Stop
109304 Exhilaration
55342 Mirror Image, 110959 Greater Invisibility, 235219 Cold Snap
122470 Touch of Karma, 325197 Invoke Chi-Ji, 322118 Invoke Yu'lon, 132578 Invoke Niuzao, 115310 Revival, 388615 Restoral, 202162 Avert Harm, 354540 Nimble Brew
633 Lay on Hands, 31821 Aura Mastery, 403876 Divine Protection, 216331 Avenging Crusader, 200652 Tyr's Deliverance
210256 Blessing of Sanctuary, 228049 Guardian of the Forgotten Queen, 410126 Searing Glare
64843 Divine Hymn, 200183 Apotheosis, 2050 Holy Word: Serenity, 421453 Ultimate Penitence, 62618 Power Word: Barrier, 472433 Evangelism, 215769 Spirit of Redemption, 15286 Vampiric Embrace
5277 Evasion, 1856 Vanish
98008 Spirit Link Totem, 108280 Healing Tide Totem, 114052 Ascendance, 378081 Nature's Swiftness, 409293 Burrow, 79206 Spiritwalker's Grace, 58875 Spirit Walk
108416 Dark Pact, 212295 Nether Ward, 410598 Soul Rip
97462 Rallying Cry, 384100 Berserker Shout, 18499 Berserker Rage, 236077 Disarm, 227847 Bladestorm
"""
# What damage is built around, beside the marked ones. Power Infusion goes on others, but only for damage.
OFFENSIVE = """
42650 Army of the Dead, 1233448 Dark Transformation, 1249658 Breath of Sindragosa, 279302 Frostwyrm's Fury, 439843 Reaper's Mark, 1263569 Abomination Limb
370965 The Hunt, 1246167 The Hunt, 198013 Eye Beam, 258860 Essence Break, 390163 Sigil of Spite
391528 Convoke the Spirits, 205636 Force of Nature, 202770 Fury of Elune, 274837 Feral Frenzy, 1243807 Frantic Frenzy, 5217 Tiger's Fury
357210 Deep Breath, 403631 Breath of Eons, 370553 Tip the Scales, 395152 Ebon Might, 396286 Upheaval
260243 Volley
321507 Touch of the Magi, 205021 Ray of Frost
123904 Invoke Xuen, 443028 Celestial Conduit, 392983 Strike of the Windlord
375576 Divine Toll, 255937 Wake of Ashes, 343527 Execution Sentence
10060 Power Infusion, 375901 Mindgames, 211522 Psyfiend, 263165 Void Torrent
385627 Kingsbane, 51690 Killing Spree, 280719 Secret Technique, 185313 Shadow Dance, 315341 Between the Eyes
114050 Ascendance, 384352 Doom Winds, 191634 Stormkeeper
1122 Summon Infernal, 442726 Malevolence, 1257052 Dark Harvest, 1276452 Grimoire: Imp Lord, 1276672 Summon Doomguard
1719 Recklessness, 376079 Champion's Spear, 167105 Colossus Smash, 436358 Demolish, 228920 Ravager, 385059 Odyn's Fury
"""
# The log knows these by a number that is no button of a class: another version of one, what a talent or an item does, or only the buff.
LOGGED = {"def": """
410358 Anti-Magic Shell, 342246 Alter Time, 471195 Lay on Hands, 199448 Blessing of Sacrifice
184662 Shield of Vengeance, 414273 Hand of Divinity, 211319 Restitution, 87024 Cauterized, 209584 Zen Focus Tea
48020 Demonic Circle: Teleport, 452930 Demonic Healthstone, 119996 Transcendence: Transfer, 446035 Bladestorm
""", "off": """
433874 Deep Breath, 204361 Bloodlust, 204362 Heroism, 200166 Metamorphosis, 1217607 Void Metamorphosis
"""}
# Seconds measured in our own matches, where talents nearly everybody takes make a button come back sooner or something else sets it off.
# The app learns that from matches too, but only once it has seen enough of them.
WAITS = {
    410358: 30, 48707: 40,  # Anti-Magic Shell on others and on oneself
    342246: 50, 31821: 150, 2050: 55, 472433: 45,  # Alter Time, Aura Mastery, Holy Word: Serenity, Evangelism
    498: 42, 403876: 72, 184662: 72, 414273: 60, 642: 210, 633: 420, 471195: 420,  # Divine Protection and the Shield of Vengeance it gives, Hand of Divinity, Divine Shield, Lay on Hands
    118038: 108, 47585: 104, 115203: 120, 116849: 90, 388615: 156,  # Die by the Sword, Dispersion, Fortifying Brew, Life Cocoon, Restoral
    391528: 60, 209584: 30,  # Convoke the Spirits, Zen Focus Tea
    102543: 90, 102560: 120, 194223: 120, 106951: 120, 433874: 60, 1249625: 60,  # Avatar of Ashamane, Chosen of Elune, Celestial Alignment, Berserk, Deep Breath of Devastation, Zenith
    200166: 120, 1217607: 60, 370965: 60, 49028: 90, 49039: 90, 871: 162,  # Metamorphosis (of the button the log has only the leap), Void Metamorphosis, The Hunt of Havoc, Dancing Rune Weapon, Lichborne, Shield Wall
    190319: 60, 1122: 90, 186265: 150, 109304: 60, 2139: 20,  # Combustion, Summon Infernal, Aspect of the Turtle, Exhilaration, Counterspell
}
# How long these last at most with the usual talents. When their end is in the log, that counts, so a defensive only needs one if its buff
# has another number, as that of Blur.
LASTS = {
    31884: 30, 107574: 24, 190319: 16, 1719: 29, 1233448: 22, 51271: 18, 1249658: 18, 375087: 27, 102543: 25,  # Avenging Wrath, Avatar, Combustion, Recklessness, Dark Transformation, Pillar of Frost, Breath of Sindragosa, Dragonrage, Avatar of Ashamane
    198589: 10, 1250646: 10, 5217: 15, 288613: 17, 265187: 20, 258860: 5,  # Blur, Takedown, Tiger's Fury, Trueshot, Summon Demonic Tyrant, Essence Break
    200166: 30, 1217607: 40,  # Metamorphosis, Void Metamorphosis
    # Defensives whose buff has another number, and those that are over at once.
    115203: 15, 97462: 15, 109304: 8, 1856: 3, 410126: 4, 236077: 5, 98008: 6, 51052: 8, 196718: 8,  # Fortifying Brew, Rallying Cry, Exhilaration, Vanish, Searing Glare, Disarm, Spirit Link Totem, Anti-Magic Zone, Darkness
    633: 3, 471195: 3, 374251: 3, 452930: 3, 388615: 3, 115310: 3, 205604: 3, 2050: 3,  # Lay on Hands, Cauterizing Flame, Demonic Healthstone, Restoral, Revival, Reverse Magic, Holy Word: Serenity
    255937: 5, 280719: 3, 51690: 3,  # Wake of Ashes, Secret Technique, Killing Spree: the game has several spells of that name
}
# Silence and Solar Beam do the work of a kick, Skull Bash hands it on to another spell. The others are those of pets.
KICKS = "15487 Silence, 78675 Solar Beam, 106839 Skull Bash, 19647 Spell Lock, 132409 Spell Lock, 115781 Optical Blast, 171138 Shadow Lock, 91807 Shambling Rush"

DIMINISH = {"1": "root", "4": "stun", "16": "incapacitate", "32": "disorient", "48": "disorient", "64": "silence", "128": "disarm"}
# Buttons whose control has a number of its own, a silence and an interrupt that players don't get as one, what no log ever had, and Void Volley,
# which ends with Voidform.
KNOWN = {22570, 88625, 107570, 31935, 347008, 120086, 212332, 212337, 1242171}


def fetch(name):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv?product=wow", headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=100) as answer:
        return name, answer.read().decode().splitlines(keepends=True)


with concurrent.futures.ThreadPoolExecutor(6) as pool:
    raw = dict(pool.map(fetch, TABLES))


def table(name):
    """The rows of a table, without what only holds for one difficulty of a dungeon."""
    return (row for row in csv.DictReader(raw[name]) if row.get("DifficultyID", "0") == "0")


names = {row["ID"]: row["Name_lang"] for row in table("SpellName")}
line = {row["ID"] for row in table("SkillLine") if row["CategoryID"] == "7"}
spec = {row["ID"] for row in table("ChrSpecialization") if row["ClassID"] != "0"}

# What a class has today: spellbook, specs, PvP talents and what hangs in a talent tree.
held = {row["Spell"] for row in table("SkillLineAbility") if row["SkillLine"] in line and row["AcquireMethod"] != "0"}
held |= {row["SpellID"] for name in ("SpecializationSpells", "PvpTalent") for row in table(name) if row["SpecID"] in spec}
trees = {row["TraitTreeID"] for row in table("SkillLineXTraitTree") if row["SkillLineID"] in line}
nodes = {row["ID"] for row in table("TraitNode") if row["TraitTreeID"] in trees}
entries = {row["TraitNodeEntryID"] for row in table("TraitNodeXTraitNodeEntry") if row["TraitNodeID"] in nodes}
talents = {row["TraitDefinitionID"] for row in table("TraitNodeEntry") if row["ID"] in entries}
held |= {row[key] for row in table("TraitDefinition") if row["ID"] in talents for key in ("SpellID", "VisibleSpellID")}

misc = {row["SpellID"]: row for row in table("SpellMisc")}
family = {row["SpellID"]: row["SpellClassSet"] for row in table("SpellClassOptions") if row["SpellClassSet"] != "0"}
effects, leads = collections.defaultdict(set), collections.defaultdict(set)
for row in table("SpellEffect"):
    effects[row["SpellID"]].add(row["Effect"])
    leads[row["SpellID"]].add(row["EffectTriggerSpell"])
called = collections.defaultdict(set)
for spell in misc:
    called[names.get(spell)].add(spell)

wait = {row["SpellID"]: max(int(row["RecoveryTime"]), int(row["CategoryRecoveryTime"])) / 1000 for row in table("SpellCooldowns")}
charge = {row["ID"]: int(row["ChargeRecoveryTime"]) / 1000 for row in table("SpellCategory")}
wait.update((row["SpellID"], charge[row["ChargeCategory"]]) for row in table("SpellCategories") if charge.get(row["ChargeCategory"]))
length = {row["ID"]: int(row["Duration"]) / 1000 for row in table("SpellDuration")}


def lasts(spell):
    return length.get(misc[spell]["DurationIndex"], 0) if spell in misc else 0


def marked(spell, *marks):
    return any(int(misc[spell][f"Attributes_{word}"]) >> bit & 1 for word, bit in map(MARKS.get, marks))


def buff(spell):
    """How long an offensive button lasts: itself, else what it sets off, else what has its name. 3 seconds for a mere hit."""
    same = {other for other in called[names[spell]] if family.get(other, "") == family.get(spell)}
    for spells in ({spell}, leads[spell], same):
        if found := [lasts(other) for other in spells if 1 <= lasts(other) <= 40]:
            return max(found)
    return 3


def listed(text):
    """The spells of a list that the game still has under that name."""
    found = []
    for spell, name in re.findall(r"(\d+) ([^,\n]+)", text):
        if spell in misc and names.get(spell, "").startswith(name):
            found.append(spell)
        else:
            print(f"Not in the game any more: {spell} {name}" + (f", that is now {names[spell]}" if spell in names else ""))
    return found


def seconds(number):
    return int(number) if number == int(number) else number


old = json.loads(FILE.read_text())
buttons = {spell for spell in held if spell in misc and not int(misc[spell]["Attributes_0"]) & 64 and wait.get(spell, 0) >= 40 and spell not in old["cc"]}
kinds = {spell: "off" for spell in buttons if marked(spell, "important")}
kinds.update((spell, "def") for spell in buttons if marked(spell, "big", "external"))
marks = dict(kinds)
kinds.update((spell, "off") for spell in listed(OFFENSIVE + LOGGED["off"]))
kinds.update((spell, "def") for spell in listed(DEFENSIVE + LOGGED["def"]))
cds = {}
for spell in sorted(kinds, key=int):
    # A buff that nothing but its own presence keeps from coming again waits as long as it lasts.
    back = WAITS.get(int(spell)) or wait.get(spell) or lasts(spell)
    if back:
        cds[spell] = [kinds[spell], seconds(back), seconds(LASTS.get(int(spell)) or buff(spell)) if kinds[spell] == "off" else LASTS.get(int(spell))]
    else:
        print(f"No cooldown in the game's tables: {spell} {names[spell]}")

# A shield that hurts and also interrupts, or a shout with a long cooldown, is no kick.
kicks = {spell for spell in held if wait.get(spell, 99) <= 60 and INTERRUPT in effects[spell] and DAMAGE not in effects[spell]}
sets_off = {other: wait[spell] for spell in leads for other in leads[spell] if wait.get(spell)}
kicks = {spell: seconds(WAITS.get(int(spell)) or wait.get(spell) or sets_off[spell]) for spell in sorted(kicks | set(listed(KICKS)), key=int)}

for key, new in (("cds", cds), ("kicks", kicks)):
    for spell in sorted(old[key].keys() | new.keys(), key=lambda spell: names.get(spell, "")):
        was, now = old[key].get(spell), new.get(spell)
        if was != now:
            print(f"{key}: {spell} {names.get(spell, 'gone from the game')}: {was or 'new'} -> {now or 'out'}" + (" (by its mark)" if not was and key == "cds" and marks.get(spell) == now[0] else ""))
# Crowd control by its diminishing returns, and procs by how long they last. What is known to be right all the same is in KNOWN.
dr = {row["SpellID"]: DIMINISH.get(row["DiminishType"]) for row in table("SpellCategories")}
for spell, kind in old["cc"].items():
    if spell not in names:
        print(f"cc: {spell} is gone from the game")
    elif dr.get(spell) and dr[spell] != kind:
        print(f"cc: {spell} {names[spell]} is {kind} here and {dr[spell]} in the game")
for spell in sorted(held | {other for spell in held for other in leads[spell]}, key=int):
    if dr.get(spell) in ("stun", "incapacitate", "disorient", "silence") and spell not in old["cc"] and int(spell) not in KNOWN and spell in misc:
        print(f"cc: {spell} {names.get(spell)} gives DR as {dr[spell]} and is missing")
for spell, (name, _, last) in json.loads((FILE.parent / "procs.json").read_text()).items():
    if names.get(spell) != name:
        print(f"procs: {spell} {name} is now {names.get(spell, 'gone from the game')}")
    elif lasts(spell) != last and int(spell) not in KNOWN:
        print(f"procs: {spell} {name} lasts {seconds(last)} s here and {lasts(spell)} in the game")
FILE.write_text(json.dumps({**old, "cds": cds, "kicks": kicks}, separators=(",", ":")))
print(len(cds), "cooldowns,", len(kicks), "kicks")
