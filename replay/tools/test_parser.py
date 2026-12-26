#!/usr/bin/env python3
"""Reads two short logs with invented names and compares what comes out: python3 tools/test_parser.py"""
import gzip
import importlib.machinery
import importlib.util
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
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
    return module


def read(app, name, change=lambda text: text, **how):
    log = app.LOGS / "WoWCombatLog-010226_120000.txt"
    log.parent.mkdir(exist_ok=True)
    log.write_text(change(gzip.decompress((HERE / f"data/{name}.txt.gz").read_bytes()).decode()))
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


with tempfile.TemporaryDirectory() as folder:
    app = load(folder)

    for name in ("SlideReplay", "KillWindowCompanion"):
        same(f"addon {name}", [addon(app, name), addon(app, name, "disabled")[0]], [(True, [name]), False])
    for name in ("SlideUI", "GatefallUI"):
        same(f"addon {name} counts with its recording on", [addon(app, name, options=f'["recording"] = {on},') for on in ("true", "false")], [(True, [name]), (False, [name])])

    match, = read(app, "skirmish")
    players = match["players"]
    same("skirmish: match", [match[key] for key in ("id", "kind", "map", "result", "duration", "me")],
         ["2026-01-02_12-00-00", "Skirmish", "Hook Point", "Loss", 33, "Player-1-00000004"])
    same("skirmish: players", [(p["name"], p["realm"], p["spec"], p["side"]) for p in players],
         [("Anna", "Nordhafen-EU", 63, "enemy"), ("Bruno", "Nordhafen-EU", 261, "enemy"), ("Carla", "Nordhafen-EU", 102, "ally"), ("Dario", "Nordhafen-EU", 253, "ally")])
    same("skirmish: damage and healing", [(p["damage"], p["healing"]) for p in players],
         [(1566918, 123655), (1909264, 231216), (171701, 623211), (412116, 572380)])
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
         {3: [[18.8, 28.1, "Blur"], [20.1, 20.8, "The Hunt"]], 5: [[8.9, 14.9, "Anti-Magic Shell"]]})
    same("shuffle: immune in the match, from its start", guards(match)[2], [[70.7, 76.7, "Anti-Magic Shell"], [71.5, 79.5, "Icebound Fortitude"], [104.5, 105.9, "Anti-Magic Shell"]])
    same("a comma in the name of a spell", [row for row in first["players"][3]["meter"] if row[2] == "First In, Last Out"],
         [["h", "1266619", "First In, Last Out", 3, 73513, 0, 0, 0]])

    match, = read(app, "skirmish", lambda text: text.replace('"Cheap Shot"', '"Cheap Shot, the Very Cheap Shot"').replace("01/02/2026 12", "01/02/2026 16").replace("01/02/2026 11", "01/02/2026 15"))
    same("a title behind the name of a spell is left out", events(match, "death", "cc"), [(["Cheap Shot"],), ([],)])

    half = lambda text: "".join(text.splitlines(True)[:900]).replace("01/02/2026 12", "01/02/2026 18").replace("01/02/2026 11", "01/02/2026 17")
    same("a match without an end may still be running", read(app, "skirmish", half), [])
    match, = read(app, "skirmish", half, close=True)
    same("without an end it lasts until its last line", [match["duration"], len(events(match, "death", "t"))], [15, 1])
sys.exit(failed)
