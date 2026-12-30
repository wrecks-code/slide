#!/usr/bin/env python3
"""Reads three short logs with invented names and compares what comes out: python3 tools/test_parser.py"""
import ast
import gzip
import importlib.machinery
import importlib.util
import json
import os
import shutil
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
# The clock of the logs, which say so with the 0 behind their milliseconds.
os.environ["TZ"] = "UTC"
if hasattr(time, "tzset"):  # Windows looks by itself
    time.tzset()
failed = False


def same(name, found, wanted):
    global failed
    failed = failed or found != wanted
    print("ok" if found == wanted else "FAIL", name, "" if found == wanted else f"{found} instead of {wanted}")


def load(folder):
    """The app as a module, with folders of its own."""
    os.environ.update({f"SLIDE_REPLAY_{name}": str(Path(folder, name.lower())) for name in ("DATA", "LOGS", "VIDEOS")})
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("app", str(HERE.parent / "slide-replay"))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
    loader.exec_module(module)
    module.alert = lambda *_: None  # nobody at the desktop is to read them
    return module


def read(app, name, change=lambda text: text, **how):
    log = app.LOGS / "WoWCombatLog-010226_120000.txt"
    log.parent.mkdir(exist_ok=True)
    log.write_text(change(gzip.decompress((HERE / f"data/{name}.txt.gz").read_bytes()).decode()), newline="")
    before = set(app.MATCHES.glob("*.json"))
    app.import_log(log, **how)
    return [json.loads(file.read_text()) for file in sorted(set(app.MATCHES.glob("*.json")) - before)]


def events(part, kind, *fields):
    return [tuple(event.get(field) for field in fields) for event in part["events"] if event["type"] == kind]


def guards(part):
    return {i: player["guards"] for i, player in enumerate(part["players"]) if "guards" in player}


def addon(app, name, listed="enabled", options=None):
    """WoW with this one addon: whether the app finds it, and which files it saved."""
    game = app.LOGS.parent
    for old in ("Interface", "WTF"):
        shutil.rmtree(game / old, ignore_errors=True)
    for file, text in {f"Interface/AddOns/{name}/{name}.toc": "", "WTF/Account/A/Realm/Anna/AddOns.txt": f"{name}: {listed}\n",
                       f"WTF/Account/A/SavedVariables/{name}.lua": f"{name}Options = {{\n{options or ''}\n}}\n"}.items():
        (game / file).parent.mkdir(parents=True, exist_ok=True)
        (game / file).write_text(text)
    return app.addon_ready(), [file.stem for file in app.saved_by_addon()]


with tempfile.TemporaryDirectory(ignore_cleanup_errors=os.name == "nt") as folder:  # some logs are still open
    app = load(folder)

    for name in ("SlideReplay", "KillWindowCompanion"):
        same(f"addon {name}", [addon(app, name), addon(app, name, "disabled")[0]], [(True, [name]), False])
    for name in ("SlideUI", "GatefallUI"):
        same(f"addon {name} counts with its recording on", [addon(app, name, options=f'["recording"] = {on},') for on in ("true", "false")], [(True, [name]), (False, [name])])

    same("small addon with its recording off", addon(app, "SlideReplay", options='["recording"] = false,')[0], False)
    addon(app, "SlideReplay", options='["recording"] = true,')
    whole = {"Interface/AddOns/SlideUI/SlideUI.toc": "", "WTF/Account/A/SavedVariables/SlideUI.lua": 'SlideUIOptions = {\n["recording"] = true,\n}\n'}
    for file, text in whole.items():
        (app.LOGS.parent / file).parent.mkdir(parents=True, exist_ok=True)
        (app.LOGS.parent / file).write_text(text)
    ready = [app.addon_ready()]
    for name in ("SlideUI", "SlideReplay"):  # either one deleted, the other goes on
        shutil.move(app.LOGS.parent / f"Interface/AddOns/{name}", app.LOGS.parent / "away")
        ready.append(app.addon_ready())
        shutil.move(app.LOGS.parent / "away", app.LOGS.parent / f"Interface/AddOns/{name}")
    same("both addons, and either one deleted", ready, [True] * 3)
    (app.LOGS.parent / "WTF/Account/A/SavedVariables/SlideReplay.lua").unlink()
    (app.LOGS.parent / "WTF/Account/A/SavedVariables/SlideUI.lua").write_text('SlideUIOptions = {\n["recording"] = false,\n}\n')
    same("the small one is new and Slide UI has it off", app.addon_ready(), False)

    toc = app.LOGS.parent / "Interface/AddOns/SlideReplay/SlideReplay.toc"
    kept = []
    for version in ("99.0.1", "2.2.0", "0.8.1", ""):  # from CurseForge, older, none
        toc.write_text(f"## Version: {version}\n")
        app.use_wow(str(app.LOGS.parent))
        kept.append(app.addon_version(toc.parent) == [99, 0, 1])
    same("a newer addon stays, an older one is replaced", kept, [True, False, False, False])

    match, = read(app, "skirmish")
    players = match["players"]
    same("skirmish: match", [match[key] for key in ("id", "kind", "map", "result", "duration", "me")],
         ["2026-01-02_12-00-00", "Skirmish", "Hook Point", "Loss", 33, "Player-1-00000004"])
    same("skirmish: players", [(p["name"], p["realm"], p["spec"], p["side"]) for p in players],
         [("Anna", "Nordhafen-EU", 63, "enemy"), ("Bruno", "Nordhafen-EU", 261, "enemy"), ("Carla", "Nordhafen-EU", 102, "ally"), ("Dario", "Nordhafen-EU", 253, "ally")])
    same("skirmish: damage and healing", [(p["damage"], p["healing"]) for p in players],
         [(1566918, 123655), (1909264, 231216), (171701, 623211), (475319, 572380)])
    same("skirmish: deaths", events(match, "death", "t", "on", "cc"), [(12.5, 2, ["Cheap Shot"]), (32.4, 3, [])])
    same("skirmish: crowd control", events(match, "cc", "t", "end", "name", "by", "on", "dr"), [
        (6.8, 9.9, "Kidney Shot", 1, 2, 0), (10.8, 12.5, "Cheap Shot", 1, 2, 1), (13.7, 15.0, "Cheap Shot", 1, 3, 0), (16.7, 18.5, "Cheap Shot", 1, 3, 1),
        (18.7, 23.7, "Dismantle", 1, 3, 0), (23.3, 24.5, "Binding Shot", 3, 1, 0), (27.8, 29.3, "Gouge", 1, 3, 0), (29.7, 32.7, "Intimidation", 3, 0, 0)])
    same("skirmish: trinkets", events(match, "trinket", "t", "by", "broke"),
         [(9.9, 2, ["Kidney Shot"]), (15.0, 3, ["Cheap Shot"]), (24.5, 1, ["Binding Shot"])])
    same("skirmish: immune", guards(match), {0: [[13.3, 13.6, "Blink"]], 1: [[7.3, 17.3, "Evasion"], [24.7, 27.7, "Vanish"]]})
    same("skirmish: no video yet", [match[key] for key in ("video", "star", "note")], [None, False, ""])

    app.change_match(match["id"], lambda stored: stored.update(video="a.mp4", gatesAt=15, tracks=["Game"], star=True, note="Hello"))
    app.import_log(app.newest_log())
    again = app.read_json(app.match_file(match["id"]), {})
    same("read again: video, star and note stay", again, {**match, "video": "a.mp4", "gatesAt": 15, "tracks": ["Game"], "star": True, "note": "Hello"})

    def early(text):
        # Nothing of the pet but its stun, and a Blessing of Sacrifice from Carla to Dario.
        lines = [line for line in text.splitlines(True) if "Pet-" not in line or "24394" in line]
        carla, dario = ('Player-1-00000003,"Carla-Nordhafen-EU",0x512,0x80000000', 'Player-1-00000004,"Dario-Nordhafen-EU",0x511,0x80000000')
        i = next(i for i, line in enumerate(lines) if "SPELL_CAST_SUCCESS" in line and "19577" in line)
        when = lines[i][:lines[i].find("  ") + 2]
        own, his = (f'{when}SPELL_AURA_APPLIED,{carla},{on},6940,"Blessing of Sacrifice",0x2,BUFF\n' for on in (carla, dario))
        fields = lines[i].split(",")
        blessing = [own, ",".join([fields[0], carla, dario, '6940,"Blessing of Sacrifice",0x2', *fields[12:]]), his]
        # Obsidian Scales is taken off and put on again as it is pressed.
        scales = ",".join([fields[0], dario, dario, '363916,"Obsidian Scales",0xc', *fields[12:]])
        auras = [f'{when}SPELL_AURA_{what},{dario},{dario},363916,"Obsidian Scales",0xc,BUFF\n' for what in ("APPLIED", "REMOVED", "APPLIED")]
        lines[i:i] = [*blessing, auras[0], scales, *auras[1:]]
        return "".join(lines).replace("01/02/2026 12", "01/02/2026 10").replace("01/02/2026 11", "01/02/2026 09")
    match, = read(app, "skirmish", early)
    same("a pet nobody knows yet: its stun is of whoever pressed it", events(match, "cc", "t", "end", "name", "by", "on", "dr")[-1:], [(29.7, 32.7, "Intimidation", 3, 0, 0)])
    same("a blessing on a mate is not on whoever cast it", [e for e in events(match, "def", "name", "by", "on") if e[0] == "Blessing of Sacrifice"], [("Blessing of Sacrifice", 2, 3)])

    same("a buff that is gone and back at once goes on", [e["end"] > e["t"] + 2 for e in match["events"] if e["name"] == "Obsidian Scales"], [True])

    match, = read(app, "shuffle")
    first, second = match["rounds"]
    same("shuffle: match", [match[key] for key in ("id", "kind", "map", "result", "duration", "mmr", "me")],
         ["2026-01-02_14-00-00", "Solo Shuffle", "Maldraxxus", "1-1", 139, [1800, 1750], "Player-1-00000001"])
    same("shuffle: rounds", [(part["duration"], part["result"], "".join(p["side"][0] for p in part["players"])) for part in (first, second)],
         [(29, "Win", "aaaeee"), (67, "Loss", "aeaeae")])
    same("shuffle: deaths", [events(part, "death", "t", "on") for part in (match, first, second)], [[(28.1, 3), (129.4, 2)], [(28.1, 3)], [(66.2, 2)]])
    same("shuffle: kicks", [events(part, "kick", "by", "on", "name") for part in (first, second)],
         [[(5, 1, "Void Blast")], [(0, 1, "Void Blast"), (5, 4, "Shadow Mend")]])
    same("shuffle: immune in the first round", guards(first),
         {3: [[20.1, 20.8, "The Hunt"]], 5: [[8.9, 14.9, "Anti-Magic Shell"]]})
    same("shuffle: immune in the match, from its start", guards(match)[2], [[70.7, 76.7, "Anti-Magic Shell"], [71.5, 79.5, "Icebound Fortitude"], [104.5, 105.9, "Anti-Magic Shell"]])
    same("a comma in the name of a spell", [row for row in first["players"][3]["meter"] if row[2] == "First In, Last Out"],
         [["h", "1266619", "First In, Last Out", 3, 73513, 0, 0, 0]])

    match, = read(app, "skirmish", lambda text: text.replace('"Cheap Shot"', '"Cheap Shot, the Very Cheap Shot"').replace("01/02/2026 12", "01/02/2026 16").replace("01/02/2026 11", "01/02/2026 15"))
    same("a title behind the name of a spell is left out", events(match, "death", "cc"), [(["Cheap Shot"],), ([],)])

    # Lines of our own, 25 seconds in: two kicks a second after a Penance, the second of them gives Precognition. Then a druid back into the tree.
    def unit(name, number, flags):
        return f'Player-1-0000000{number},"{name}-Nordhafen-EU",{flags},0x80000000'
    dario, bruno, carla = unit("Dario", 4, "0x511"), unit("Bruno", 2, "0x548"), unit("Carla", 3, "0x512")

    stood = ",Player-1-00000004,0000000000000000,900000,1000000,4319,609,1807,3448,0,0,2,100,100,0,971.37,-299.44,0,5.3881,344"

    def pressed(second, who, on, spell, name, event="CAST_SUCCESS", more=""):
        return f'01/02/2026 06:00:{second:07.4f}  SPELL_{event},{who},{on},{spell},"{name}",0x2{more or stood}\n'

    def added(text):
        text = text.replace("01/02/2026 12", "01/02/2026 06").replace("01/02/2026 11", "01/02/2026 05")
        lines = text.splitlines(True)
        mine = [pressed(1, bruno, dario, 47540, "Penance"), pressed(2, dario, bruno, 147362, "Counter Shot"),
                pressed(20, bruno, dario, 47540, "Penance"), pressed(21, dario, bruno, 147362, "Counter Shot"), pressed(21.2, bruno, bruno, 377362, "Precognition", "AURA_APPLIED", ",BUFF"),
                pressed(5, carla, carla, 33891, "Incarnation: Tree of Life"), pressed(15, carla, carla, 33891, "Incarnation: Tree of Life")]
        return "".join([lines[0], *sorted([*lines[1:], *mine], key=lambda line: line.split("  ")[0])])
    match, = read(app, "skirmish", added)
    same("a kick on Penance counts, unless there was nothing to stop", [events(match, kind, "by", "on", "name", "id", "kick") for kind in ("kick", "miss")],
         [[(3, 1, "Penance", "47540", "147362")], [(3, 1, "Counter Shot", "147362", None)]])
    same("... and is one of the kicks that worked", [match["players"][3][key] for key in ("kicks", "kicksUsed")], [1, 2])
    same("back into the Tree of Life is no new press", len([1 for _, spell, _ in match["players"][2]["casts"] if spell == "33891"]), 1)

    half = lambda text: "".join(text.splitlines(True)[:900]).replace("01/02/2026 12", "01/02/2026 18").replace("01/02/2026 11", "01/02/2026 17")
    same("a match without an end may still be running", read(app, "skirmish", half), [])
    match, = read(app, "skirmish", half, close=True)
    same("without an end it lasts until its last line", [match["duration"], len(events(match, "death", "t"))], [15, 1])

    # A battleground, cut down to what is needed. Olga is the one who plays.
    at = datetime(2026, 1, 2, 20).timestamp()

    def aura(when, what, spell, name):
        olga = 'Player-1-0000000F,"Olga-Nordhafen-EU",0x511,0x80000000'
        return f'01/02/2026 20:0{when // 60}:{when % 60:02}.0000  SPELL_AURA_{what},{olga},{olga},{spell},"{name}",0x1,BUFF\n'

    def more(text):
        *lines, leaving = text.splitlines(True)
        return "".join([*lines, aura(100, "APPLIED", 34976, "Netherstorm Flag"), aura(112, "REMOVED", 34976, "Netherstorm Flag"), aura(326, "APPLIED", 44535, "Spirit Heal"), leaving])
    match, = read(app, "battleground", more)
    players = match["players"]
    olga = next(p for p in players if p["guid"] == match["me"])
    same("battleground: match", [match[key] for key in ("id", "battle", "kind", "map", "zone", "result", "duration", "late", "score", "board")],
         ["2026-01-02_20-00-00", True, "Battleground", "Eye of the Storm", 968, None, 327, False, None, False])
    same("battleground: sides, and specs by what they pressed", [[(p["name"], p["spec"]) for p in players if p["side"] == side] for side in ("ally", "enemy")],
         [[("Hugo", 254), ("Ines", 252), ("Klara", 265), ("Levi", 70), ("Mira", 256), ("Nils", 257), ("Olga", 253), ("Paul", 72)],
          [("Anna", 257), ("Bruno", 254), ("Carla", 258), ("Dario", 253), ("Elsa", 267), ("Fabio", 62), ("Greta", 71), ("Jonas", 256)]])
    same("battleground: numbers only of you", [p["name"] for p in players if "damage" in p or "pressed" in p], ["Olga"])
    same("battleground: your kills and assists", [events(match, kind, "t", "name", "on") for kind in ("kill", "assist")], [[(151.2, "Bloodshed", 3)], [(65.2, "Assist", 6)]])
    same("battleground: your death", events(match, "death", "t", "on", "killer", "blow", "back"), [(309.7, 14, 6, ["Slayer's Strike", "445579"], 16.3)])
    same("battleground: what you carried", events(match, "carry", "t", "end", "name"), [(100, 112, "Netherstorm Flag")])
    same("battleground: control on you and what you did about it", [events(match, "cc", "t", "name", "by", "on")[1:], events(match, "trinket", "t", "broke")], [[(154.7, "Psychic Scream", 0, 14)], [(156.5, ["Psychic Scream"])]])
    same("battleground: nothing about others", [e for e in match["events"] if e["type"] != "gates" and 14 not in (e.get("by"), e.get("on"))], [])

    # What the addon wrote: /reload after a minute, so there are two lines. Rita never came near you.
    guids = {p["name"]: p["guid"] for p in players}
    board = ";".join([f"{guids['Olga']}:1:HUNTER:253:2:9:1:15000000:2000000:1500:21:1550:Olga-Nordhafen-EU", f"{guids['Hugo']}:1:HUNTER:0:0:9:2:90:80:1600:20:1650:Hugo-Nordhafen-EU",
                      f"{guids['Greta']}:0:WARRIOR:71:4:12:3:70:60:1700:-19:1750:Greta-Nordhafen-EU", "Player-1-000000AA:0:MAGE:64:0:3:1:50:40:1800:-18:1850:Rita-Nordhafen-EU"])
    wrote = [f"B1|{at - 120:.0f}|0|968|0|1||1500|130:0:5;150:10:5|130:3:Mage Tower||", f"B1|{at + 60:.0f}|{at + 330:.0f}|968|2|1|1|1500|5:20:5;268:1500:900|5:1:Mage Tower;90:2:Mage Tower|3:Bases taken|{board}",
             f"B1|{at - 9000:.0f}|{at - 8000:.0f}|968|2|1|0|1500|5:1:2|||", f"B1|{at - 100:.0f}|{at + 300:.0f}|2106|2|1|0|3|5:1:2|||"]
    saved = app.LOGS.parent / "WTF/Account/A/SavedVariables/SlideUI.lua"
    saved.write_text("SlideUIDB = {\n" + "".join(f'"{line}",\n' for line in ["1767380000|Player-1-00000001:1:2:3", *wrote]) + "}\n")
    app.import_scores()
    app.import_battles()
    known = app.read_json(app.match_file(match["id"]), {})
    olga, hugo, greta, rita = (next(p for p in known["players"] if p["name"] == name) for name in ("Olga", "Hugo", "Greta", "Rita"))
    same("scoreboard: match", [known[key] for key in ("kind", "result", "duration", "stats", "board")], ["Blitz", "Win", 330, [["Bases taken", 3]], True])
    same("scoreboard: score and bases, from the gates on", known["score"], {"most": 1500, "points": [[10, 0, 5], [30, 10, 5], [65, 20, 5], [328, 1500, 900]], "bases": [[10, 3, "Mage Tower"], [65, 1, "Mage Tower"], [150, 2, "Mage Tower"]]})
    same("scoreboard: players", [[p.get(key) for key in ("side", "class", "spec", "blows", "honorable", "deaths", "damage", "healing", "change", "mmr")] for p in (olga, hugo, greta, rita)],
         [["ally", "HUNTER", 253, 2, 9, 1, 15000000, 2000000, 21, 1550], ["ally", "HUNTER", 254, 0, 9, 2, 90, 80, 20, 1650], ["enemy", "WARRIOR", 71, 4, 12, 3, 70, 60, -19, 1750], ["enemy", "MAGE", 64, 0, 3, 1, 50, 40, -18, 1850]])
    same("scoreboard: players the log knows keep their places", [p["guid"] for p in known["players"]][:16], [p["guid"] for p in players])
    stamp = app.match_file(match["id"]).stat().st_mtime_ns
    app.import_battles()
    same("scoreboard: only once", app.match_file(match["id"]).stat().st_mtime_ns, stamp)
    saved.write_text("SlideUIDB = {\n}\n")
    app.change_match(match["id"], lambda stored: stored.update(video="b.mp4", note="Hello"))
    app.import_log(app.newest_log())
    again = app.read_json(app.match_file(match["id"]), {})
    same("read again: scoreboard, video and note stay", again, {**known, "video": "b.mp4", "note": "Hello"})
    same("arenas and battlegrounds apart", [len(list(app.matches())), [m["id"] for m in app.matches(battle=True)]], [6, [match["id"]]])

    later = lambda hour: lambda text: text.replace("01/02/2026 20", f"01/02/2026 {hour + 1}").replace("01/02/2026 19", f"01/02/2026 {hour}")
    match, = read(app, "battleground", lambda text: later(20)("".join(line for line in text.splitlines(True) if "Preparation" not in line)))
    same("came later: it begins with you", [match["late"], match["start"] - match["entered"] < 1, match["events"][0]["name"]], [True, True, "You joined"])
    at = datetime(2026, 1, 2, 22).timestamp()
    saved.write_text(f'SlideUIDB = {{\n"B1|{at - 120:.0f}|0|968|2|1||1500|130:0:5|||",\n}}\n')
    app.read_battles()
    match, = read(app, "battleground", lambda text: later(21)("".join(text.splitlines(True)[:400] + text.splitlines(True)[-1:])))
    same("left before the end", [match["kind"], match["result"], match["board"]], ["Blitz", "Left", False])
    waiting = lambda text: later(22)("".join(line for line in text.splitlines(True) if "DAMAGE" not in line))
    same("without a fight nothing is stored", read(app, "battleground", waiting), [])
    app.write_json(app.SETTINGS, {"battlegrounds": False})
    same("switched off nothing is stored", read(app, "battleground", later(22)), [])

    # Where a log is taken up again after a new start.
    log = app.newest_log()
    text = gzip.decompress((HERE / "data/battleground.txt.gz").read_bytes()).decode()
    lines, arena = text.splitlines(True), gzip.decompress((HERE / "data/skirmish.txt.gz").read_bytes()).decode()
    begins = lambda text: (log.write_bytes(text.encode()), log.read_bytes()[app.last_match(log):].decode().splitlines()[:1])[1]
    same("taken up again: a running battleground", begins(arena + "".join(lines[:300])), [lines[0].rstrip()])
    same("taken up again: with /reload in it", begins(arena + "".join(lines[:300]) + lines[0] + "".join(lines[300:400])), [lines[0].rstrip()])
    same("taken up again: after a battleground, at the last arena", begins(arena + text), [next(line for line in arena.splitlines() if "ARENA_MATCH_START" in line)])
    same("taken up again: only a battleground that is over", begins(text), [])
    same("taken up again: with a last line that is cut off", begins(arena + "".join(lines[:300]) + "1/2/2026 20:05:00.0000  ZONE_CHANGE,"), [lines[0].rstrip()])
    same("taken up again: cut off after an arena", begins(arena + "1/2/2026 20:05:00.0000  ZONE_CHANGE,3"), begins(arena))

    # WoW crashed in the middle of a line. What was logged before and after it counts.
    log.write_text(arena[:len(arena) // 2] + "\n" + arena[len(arena) // 2:] + "1/2/2026 20:05:00.0000  ZONE_CHANGE,", newline="")
    for file in app.MATCHES.glob("*.json"):
        file.unlink()
    app.import_log(log)
    same("a line cut off: the match is stored", len(list(app.MATCHES.glob("*.json"))), 1)
    log.write_text("".join(arena.splitlines(True)[:-1]) + "1/2/2026 20:05:00.0000  SPELL_DAMAGE,Player-1-0", newline="")
    for file in app.MATCHES.glob("*.json"):
        file.unlink()
    app.import_log(log, close=True)
    same("a last line cut off: the match without an end is stored", len(list(app.MATCHES.glob("*.json"))), 1)

    # A log that is longer than what is read at once.
    app.BLOCK = 1000
    log.write_text(arena, newline="")
    follows = app.follow({"log": log.name, "at": 0})
    same("a long log is read in pieces, every line whole", list(iter(lambda: next(follows), None)), arena.split("\n")[:-1])
    app.CONNECTIONS = [str(log.parent / "tcp")]
    same("a system without IPv6 has connections too", app.game_servers(), set())

    class Broken:
        def read(self):
            raise app.HTTPException("cut off")
    try:
        app.whole(Broken())
    except OSError:
        same("a site that breaks off counts as not there", True, True)
    # The hours from UTC stand right behind the three digits of the milliseconds.
    noon = datetime(2026, 1, 2, 12).timestamp()
    for what, line, hours in (("New York", "1/2/2026 07:00:00.034-5", 0), ("New York in summer, an hour ahead", "1/2/2026 08:00:00.034-4", 0), ("Berlin", "1/2/2026 13:00:00.0341", 0), ("India", "1/2/2026 17:30:00.0345.5", 0),
                              ("Newfoundland", "1/2/2026 08:30:00.034-3.5", 0), ("Sydney", "1/2/2026 23:00:00.03411", 0), ("without a zone the clock here counts", "1/2/2026 12:00:00.034", 0), ("one nobody knows", "1/2/2026 12:00:00.034?", 0)):
        same(f"time of a line: {what}", round(app.timestamp(f"{line}  ZONE_CHANGE") - noon, 3), 0.034)
    twice = [app.timestamp(f"11/1/2026 01:30:00.000{zone}  ZONE_CHANGE") for zone in ("-4", "-5")]
    same("the hour that comes twice in autumn", twice[1] - twice[0], 3600)

    # Voices are off, unless someone recorded before that was so.
    def voices(*matches, kept=None):
        for file in [*app.MATCHES.glob("*"), *app.DATA.glob("settings.json*")]:
            file.unlink()
        for name in matches:
            app.write_json(app.MATCHES / name, {})
        if kept is not None:
            app.SETTINGS.write_text(kept)
        app.begin_settings()
        return app.settings()["discord"], json.loads(app.SETTINGS.read_text())["discord"]
    same("voices: off in a new installation", voices(), (False, False))
    app.write_json(app.MATCHES / "2026-01-02_12-00-00.json", {})
    app.begin_settings()
    same("voices: still off after the first match", app.settings()["discord"], False)
    same("voices: on for whoever recorded them so far", voices("2026-01-02_12-00-00.json"), (True, True))
    same("voices: a choice stays", [voices("2026-01-02_12-00-00.json", kept=json.dumps({"discord": on}))[0] for on in (True, False)], [True, False])
    same("voices: off when the choice was lost", voices("2026-01-02_12-00-00.json", kept='{"half a fi'), (False, False))

    # Whoever stood behind a wall during a cast had no kick for it. Everybody stands still: one in the open, one behind the wall at x = 10, one unseen.
    app.WALLS["test"], app.behind = True, lambda walls, a, b: (a[0] > 10) != (b[0] > 10)
    paths = [[n for t in range(0, 301, 5) for n in (t, x * 10, 0, 0)] for x in (0, 5, 25)] + [[]]
    app.write_json(app.DATA / "stand.json", {"players": paths})
    cast = {"type": "cc", "t": 20, "end": 26, "cast": 1.5, "by": 0, "on": 1, "cat": "incapacitate", "name": "Polymorph"}
    stood = {"id": "stand", "start": 0, "duration": 30, "windows": [], "events": [cast, {**cast, "cast": 0}], "players": [{"side": side, "spec": 253} for side in ("enemy", "ally", "ally", "ally")]}
    app.add_movement(stood, "test", app.DATA / "stand.json")
    same("who had a wall between them and a cast", [e.get("hidden") for e in stood["events"]], [[2], None])

    # A talent makes a proc last longer, then it ran out later. By rank, and only for whoever has it.
    app.TALENTED = {"talents": {"1": [["l", [5, 15], 48108]], "2": [["l%", 100, 48108]]}}
    app.PROCS = {"48108": ["Hot Streak!", ["Pyroblast"], 15]}
    match = object.__new__(app.Match)
    match.buffs, match.presses = {"Me": [(10, "SPELL_AURA_APPLIED", "48108"), (26, "SPELL_AURA_REMOVED", "48108")]}, {}
    procs = []
    for talents, ranks in (([], []), ([1], [1]), ([1], [2]), ([2], [1])):
        match.players = {"Me": {"talents": talents, "ranks": ranks}}
        procs.append((match.proc_lasts("Me", "48108"), match.procs("Me", 99)[0][3]))
    same("procs that last longer by a talent", procs, [(15, [26]), (20, []), (30, []), (30, [])])

    # A second one of the same name would quietly take the place of the first.
    named = [node.name for node in ast.parse((HERE.parent / "slide-replay").read_text("utf-8")).body if isinstance(node, (ast.FunctionDef, ast.ClassDef))]
    same("no function is written twice", [name for name in set(named) if named.count(name) > 1], [])

    # A kick that bounced off is told apart from one that hit nothing.
    match = app.Match("1505")
    match.gates, match.teams, match.order, match.players = 0, {"a": "0", "b": "1"}, ["a", "b"], {"a": {}, "b": {}}
    match.events = [{"t": t, "type": "miss", "name": "Kick", "id": "1766", "by": 0, "on": 1} for t in (10.0, 30.0)]
    match.resisted = [(10.04, "a", "IMMUNE", "B", "1766", "Kick", "b")]
    match.fakes()
    same("a kick that bounced off", [e.get("immune") for e in match.events], [True, None])

    # Casts that decided something: what somebody died to, and the heal that saved somebody.
    match = app.Match("1505")
    match.gates, match.teams, match.order = 0, {"a": "0", "b": "1", "c": "1"}, ["a", "b", "c"]
    match.players, match.most = {g: {} for g in "abc"}, {g: 1000 for g in "abc"}
    match.hard = [(10, 2.04, "a", "1", "Bolt", [0, 9, 9]), (20, 1.5, "c", "2", "Heal", [9, 9, 0]), (30, 1.5, "a", "1", "Bolt", [0, 9, 9])]
    match.hits = {"b": [(10.4, "a", ("Bolt", "1"), 250, 40, 0), (30.2, "a", ("Bolt", "1"), 300, 60, 0)]}
    match.heals = {"b": [(20, 200, "c", "Heal", 42), (25, 200, "c", "Heal", 90)]}
    match.events = [{"t": 11.5, "type": "death", "on": 1}]
    cast = lambda t, name, spell, by, lasts, dists, **more: {"t": t, "type": "cast", "name": name, "id": spell, "by": by, "cast": lasts, "dists": dists, "on": 1, **more}
    same("casts that decided something", match.decisive(), [cast(10, "Bolt", "1", 0, 2.0, [0, 9, 9], share=25, died=1.5), cast(20, "Heal", "2", 2, 1.5, [9, 9, 0], share=20, low=22)])

    # The hint at a newer version.
    def hint(mine, newest):
        app.Release.mine, app.Release.newest = mine, newest
        return app.Release.newer()
    same("a newer version", [hint("0.7.1", "0.7.2"), hint("0.9.0", "0.10.0"), hint("0.7.1", "0.7.1"), hint("0.8.0", "0.7.1"), hint("", "0.7.1"), hint("0.7.1", None)], ["0.7.2", "0.10.0", None, None, None, None])
    mine, other = ("Slide-Replay-Setup.exe", "Slide-Replay-x86_64.AppImage")[::1 if app.WINDOWS else -1]
    release = lambda *names: app.Release.offered({"tag_name": "v0.8.0", "assets": [{"name": name} for name in names]})
    same("a version for this system", [release("SlideUI.zip", mine), release("SlideUI.zip", other), release()], ["0.8.0", None, None])

    # A page of the best players, as the site has it since 27 December 2026.
    user = lambda *names: "".join(f'<li><a class="rare" href="/character/eu/there/{n}/pvp"><span>1</span></a></li>' for n in names)
    cell = lambda count, name, *others: f"""<li class="vi-poppable"><div class="vi-box talent-cell"> <img alt="{name}" src="x.jpg">
        {'<div class="talent-cell-select-left">&lt;</div> <div class="talent-cell-select-right">&gt;</div>' if others else ""} {f"<p>{count}</p>" if count else ""}</div>
        <div><h4><img alt=""> {name}</h4>{user("a")}{"".join(f"<h4>{other}</h4>{user(*who)}" for other, who in others)}</div></li>"""
    card = lambda name, count, more="": f"""<li><div class="text-ellipsis normal-text">{name}</div><ul><li><svg></svg> {count} </li>{more}</ul><h4>{name}</h4><dl>{user("a", "b")}</dl></li>"""
    page = f"""<h2>Index</h2><ul><li>Talents</li></ul><h1>Hunter</h1><a>40 Beast Mastery Hunters</a> <div>From 2400 to 3100</div><a> <img> 30 Pack Leaders </a><a> 10 Dark Rangers </a>
        <h2>Stats</h2><h3>Secondary Stats</h3><dl><dd>+6%</dd> <dd class="comment">+191</dd> <dt class="comment">Haste</dt></dl>
        <h2>Talents</h2><h3> <img> Hunter</h3>{cell(40, "Posthaste")}{cell(25, "Hunter&#39;s Trap", ("Other Trap", "abcde"))}{cell(38, "Bow", ("Gun", "ab"))}<h3>Mastery</h3>{"".join(cell(40 - i, f"Talent {i}") for i in range(20))}{cell(0, "Nobody&#39;s")}
        <h3>Pack Leader</h3>{cell(28, "Howl", ("Roar", "ab"))}<h3><svg></svg> PvP </h3>{cell(9, "Scatter Shot")}
        <h2>Gear</h2><h3>Head</h3>{card("Viper&#39;s Fangs", 32, "<li>Set</li>")}{card("Plain Helm", 8)}<h3>Neck</h3>{card("Amulet", 40)}
        <h2>Embellishments</h2><li><div class="text-ellipsis normal-text">Lining</div><ul><li><svg></svg> 51 </li></ul><h3>Lining</h3></li>
        <h2>Enchantments</h2><h3>Head</h3>{card("Enchant Helm", 30)}<h2>Gems</h2><h3>Prismatic</h3>{card("Ruby", 120)}<h2>Races</h2><h3>Orc</h3>"""
    best = app.read_best(page, ["Hunter", "Mastery"], {"Pack Leader", "Dark Ranger"}, lambda name: {"Viper's Fangs": 7}.get(name, 0))
    same("best players: rating, trees and stats", [best[key] for key in ("rating", "players", "trees", "stats")], [[2400, 3100], 40, {"Pack Leader": 30, "Dark Ranger": 10}, {"Haste": 191}])
    same("best players: talents, both halves of a choice", [best["class"], best["hero"], best["pvp"], best["spec"]["Nobody's"]],
         [{"Posthaste": 40, "Hunter's Trap": 25, "Other Trap": 15, "Bow": 38, "Gun": 2}, {"Howl": 28, "Roar": 2}, {"Scatter Shot": 9}, 0])
    same("best players: gear, enchants and gems", [best[key] for key in ("gear", "enchants", "gems", "embellishments")],
         [{"Head": [(7, "Viper's Fangs", 32), (0, "Plain Helm", 8)], "Neck": [(0, "Amulet", 40)]}, {"Head": [(0, "Enchant Helm", 30)]}, {"Prismatic": [(0, "Ruby", 120)]}, {"Lining": 51}])
sys.exit(failed)
