"""The app with matches that show nobody: copies some of the stored ones and replaces every name, guild, realm, id and rating.
  tools/made_up.py build <folder>          copies them into an empty folder. The stored ones are only read.
  tools/made_up.py serve <folder> [port]   opens the app on them, on a port of its own (47850), without internet and without messages.
The match MATCH gets the clip of the website as its video, with the names that stand in it. Pictures: ../site/tools/app.py."""
import importlib.machinery, importlib.util, json, os, random, re, shutil, subprocess, sys
from pathlib import Path
from urllib.error import URLError

HERE = Path(__file__).resolve().parent.parent
SRC, OUT = Path.home() / ".local/share/slide-replay", Path(sys.argv[2]).resolve()
MATCH, FROM, UNTIL = "2026-12-27_03-35-44", 274.4, 711  # the match the clip was cut from (its map must be the arena in the clip), the second of its recording where it begins, how long that is
CAST = {(253, "ally"): "Thornwick", (256, "ally"): "Calmira", (70, "ally"): "Grimvar", (1468, "enemy"): "Lumenna", (266, "enemy"): "Vexhollow", (265, "enemy"): "Rimeheart"}
CLIP_ROUND = 1


def build():
    data = OUT / "data"
    if OUT.exists() and any(OUT.iterdir()): sys.exit(f"{OUT} is not empty.")
    for folder in ("data/matches", "data/moves", "data/careers", "data/portraits", "retail/Logs", "videos", "run", "home"):
        (OUT / folder).mkdir(parents=True)
    for name in ("icons", "top", "trees", "art", "crests", "tips"):
        subprocess.run(["cp", "-r", str(SRC / name), str(data)], check=True)
    for name in ("names.json", "talents.json", "items-3.json", "comps.json", "specs.json"):
        shutil.copy2(SRC / name, data)
    (data / "blizzard-key").write_text("made\nup\n")
    r = random.Random(7)
    heads, tails = ["Vel", "Mis", "Har", "Kor", "Thal", "Ner", "Bry", "Os", "Lun", "Fen", "Gar", "Sil", "Tor", "Wyn", "Zar", "Eld", "Mor", "Ruv", "Cal", "Dre"], ["wyn", "teth", "rik", "dora", "mir", "vane", "ith", "oss", "ane", "gar", "lin", "fell", "ora", "bek", "una", "this", "dan", "eya"]
    pool = [a + b for a in heads for b in tails]; r.shuffle(pool)
    realms, guilds = ["Nordhafen", "Silberwacht", "Mondquell", "Tiefenfels"], ["Night Shift", "Last Stand", "Gate Camp", "Dampening", "Second Wind", "Off the Pillar", "Line of Sight"]
    files = sorted((SRC / "matches").glob("*.json"))[-150:]
    raw = [json.loads(f.read_text()) for f in files]
    people = {}
    everyone = [p for m in raw for part in [m, *m.get("rounds", [])] for p in part["players"]]
    me = max((m["me"] for m in raw), key=lambda g: sum(m["me"] == g for m in raw))
    for p in everyone:
        if p["guid"] not in people:
            n = len(people)
            people[p["guid"]] = {"old": p["name"], "name": pool.pop(), "guid": f"Player-9999-{n:08X}", "realm": r.choice(realms), "guild": r.choice(guilds), "off": -61 if p["guid"] == me else r.randint(-90, 90)}
    filmed = next(m for m in raw if m["id"] == MATCH)
    spec = {p["guid"]: p["spec"] for p in filmed["players"]}
    for p in filmed["rounds"][CLIP_ROUND]["players"]:
        people[p["guid"]]["name"] = CAST[spec[p["guid"]], p["side"]]
    tokens = {}
    for g, p in people.items():
        tokens[p["old"]] = p["name"]
    real_realms = {p.get("realm") for p in everyone if p.get("realm")}
    def clean(v, key=None):
        if isinstance(v, dict):
            out = {clean(k): clean(x, k) for k, x in v.items()}
            if v.get("guid") in people:
                who = people[v["guid"]]
                if v.get("realm"): out["realm"] = who["realm"]
                for k in ("rating", "mmr"):
                    if isinstance(v.get(k), int) and v[k] > 100: out[k] = max(0, v[k] + who["off"])
            if isinstance(v.get("mmr"), list): out["mmr"] = [x - 61 if x else x for x in v["mmr"]]
            return out
        if isinstance(v, list): return [clean(x) for x in v]
        if isinstance(v, str):
            if v in tokens: return tokens[v]
            head, dash, tail = v.partition("-")
            if dash and head in tokens and not v.startswith("Player-"): return tokens[head] + "-Nordhafen"
            return re.sub(r"Player-\d+-[0-9A-F]+", lambda f: people[f[0]]["guid"] if f[0] in people else "Player-9999-FFFFFFFF", v)
        return v
    kept = 0
    for f, m in zip(files, raw):
        if m["me"] != me and not m["kind"] == "Solo Shuffle": continue
        out = clean(m)
        out["note"] = {3: "Kill the healer in the second go", 11: "Pillar earlier"}.get(kept % 40, "")
        out["star"] = kept % 9 == 4
        out["video"], out["tracks"], out["voice"] = None, [], {}
        if m["id"] == MATCH:
            out["video"] = "made-up.mp4"; out["tracks"] = ["Game", "Discord"]
        (data / "matches" / f.name).write_text(json.dumps(out, ensure_ascii=False)); kept += 1
        for g in (SRC / "moves").glob(f"*-{f.stem}.json"):
            (data / "moves" / g.name).write_text(json.dumps(clean(json.loads(g.read_text())), ensure_ascii=False, separators=(",", ":")))
    for g, p in people.items():
        for f in (SRC / "careers").glob(f"{g}*.json"):
            v = json.loads(f.read_text())
            if isinstance(v, dict) and "now" in v:
                v["now"] = [[x + p["off"] if isinstance(x, int) and x > 300 else x for x in row] for row in v["now"]]
                v["best"] = [[x + p["off"] if isinstance(x, int) and not isinstance(x, bool) and x > 300 else x for x in row] for row in v["best"]]
                v["reached"] = {}
                v["last"] = {k: x + p["off"] for k, x in (v.get("last") or {}).items()}
                if v.get("arenas"): v["arenas"] = {k: round(x * .83) for k, x in v["arenas"].items()}
                if v.get("guild"): v["guild"] = p["guild"]
                if v.get("realm"): v["realm"] = p["realm"]
            elif f.stem.endswith("-pets"): continue
            (data / "careers" / f.name.replace(g, p["guid"])).write_text(json.dumps(v, ensure_ascii=False))
    if (SRC / "portraits" / f"{me}.png").exists(): shutil.copy2(SRC / "portraits" / f"{me}.png", data / "portraits" / f"{people[me]['guid']}.png")
    ffmpeg = ["ffmpeg", "-v", "error", "-y"]
    clip = HERE / "../site/img/arena.mp4"
    length = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(clip)], capture_output=True, text=True, check=True).stdout)
    dark = lambda seconds: ["-f", "lavfi", "-i", f"color=c=0x14151a:s=1920x1080:r=60:d={seconds}"]
    subprocess.run([*ffmpeg, *dark(FROM), "-i", str(clip), *dark(UNTIL - FROM - length), "-f", "lavfi", "-i", f"anullsrc=d={UNTIL}", "-f", "lavfi", "-i", f"anullsrc=d={UNTIL}", "-filter_complex",
        "[0:v][1:v][2:v]concat=n=3:v=1[v]", "-map", "[v]", "-map", "3", "-map", "4", "-c:v", "libx264", "-crf", "20", "-preset", "veryfast", "-g", "30", str(OUT / "videos/made-up.mp4")], check=True)
    # Nothing real may be left. Only numbers are printed.
    text = "\n".join(f.read_text() for part in ("matches", "moves", "careers") for f in (data / part).glob("*.json"))
    strings = set(re.findall(r'"([^"\\]+)"', text))
    left = [p["old"] for p in people.values() if p["old"] in strings and p["old"] not in {q["name"] for q in people.values()}]
    print(kept, "matches,", len(people), "players, names left as whole strings:", len(left), "real ids left:", len([g for g in people if g in text]), "realms left:", len([x for x in real_realms if x in strings and x not in realms]))
    print("mine", people[me]["name"])


def serve(port):
    os.environ.update(SLIDE_REPLAY_DATA=str(OUT / "data"), SLIDE_REPLAY_LOGS=str(OUT / "retail/Logs"), SLIDE_REPLAY_VIDEOS=str(OUT / "videos"), XDG_RUNTIME_DIR=str(OUT / "run"), SLIDE_REPLAY_PORT=port, SLIDE_REPLAY_PHONE_PORT=str(int(port) + 1))
    os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("app", str(HERE / "slide-replay"))
    app = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader)); loader.exec_module(app)
    def offline(*args, **kw): raise URLError("offline")
    def cached(file, hours, make):
        try: return json.loads(Path(file).read_text())
        except (OSError, ValueError): return None
    app.urlopen, app.cached, app.tray, app.game_servers = offline, cached, lambda *_: None, set
    app.api_token, app.addon_ready, app.alert = lambda: "made-up", lambda: True, lambda *a, **k: print("alert", *a, flush=True)
    app.wow_running, app.disk_full = lambda: False, lambda: False
    app.portrait = lambda player, home: file if (file := app.DATA / "portraits" / f"{player['guid']}.png").exists() else None
    app.alts = lambda player, home: {"alts": [{"name": "Fenlin", "realm": "mondquell", "ratings": {"2v2": 2104, "3v3": 1822}, "career": None}, {"name": "Osvane", "realm": "nordhafen", "ratings": {"2v2": 1764}, "career": None}] if int(player["guid"][-1], 16) % 2 else [], "done": 100, "all": 100, "arenas": {"played": 4210, "won": 2190}}
    app.microphones = lambda: {'default_input': 'System default (Desk microphone)', 'desk': 'Desk microphone'}
    app.voice_chats = lambda: {'': 'Discord, Legcord or Vesktop'}
    app.main()


if sys.argv[1] == "build": build()
else: serve(sys.argv[3] if len(sys.argv) > 3 else "47850")
