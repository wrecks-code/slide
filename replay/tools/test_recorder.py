#!/usr/bin/env python3
"""Plays matches to the app, each scenario in folders of its own and with stand-ins for WoW, the recorder, the desktop and the
network: python3 tools/test_recorder.py [scenario …]. Needs ffmpeg."""
import gzip
import http.client
import importlib.machinery
import importlib.util
import itertools
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import traceback
from concurrent.futures import ThreadPoolExecutor
from contextlib import suppress
from datetime import datetime, timedelta, timezone
from pathlib import Path

# Folders of programs, and which stand-ins are not in them.
TOOLS = {"all": (), "no recorder": ("gpu-screen-recorder",), "few": ("deep-filter", "notify-send", "pactl", "hyprctl")}
HERE = Path(__file__).resolve().parent
STAMP = "%m/%d/%Y %H:%M:%S.%f"
WINDOWS = os.name == "nt"
KILL = None if WINDOWS else signal.SIGKILL

# What the scenarios say about the stand-ins lies in files next to them: recorder, ffmpeg, ffprobe and wow.
STAND_INS = {
    "gpu-screen-recorder": f"""#!{sys.executable}
import json, os, shutil, signal, sys, time
place = os.environ["PLACE"]
if "--list-application-audio" in sys.argv:
    print("World of Warcraft\\nTeamSpeak")
if "-o" not in sys.argv:
    sys.exit()
how = json.load(open(place + "/recorder"))
open(place + "/recorders", "a").write(" ".join(sys.argv[1:]) + "\\n")
signal.signal(signal.SIGINT, signal.SIG_IGN if how.get("hangs") else lambda *_: os._exit(0)) # sys.exit() gets lost where Python ignores exceptions
out = sys.argv[sys.argv.index("-o") + 1]
if how.get("refused"):
    sys.exit(1)
shutil.copy(place + "/../" + how.get("shows", "clip") + str(sys.argv.count("-a")) + ".mkv", out)
open(out + ".ts", "w").write(f"0 {{how['from'] * 1e6:.0f}}")
time.sleep(how.get("lives", 1000))
""",
    "ffmpeg": f"""#!/bin/sh
case "$(cat "$PLACE/ffmpeg" 2>/dev/null) $*" in
    broken*video.mp4) exit 1;;
    filterless*map_metadata*video.mp4) exit 1;;
    waits*video.mp4) while [ -e "$PLACE/ffmpeg" ]; do sleep 0.1; done;;
esac
exec {shutil.which("ffmpeg")} "$@"
""",
    "ffprobe": f'#!/bin/sh\nwhile [ -e "$PLACE/ffprobe" ]; do sleep 0.1; done\nexec {shutil.which("ffprobe")} "$@"\n',
    "deep-filter": '#!/bin/sh\nmkdir -p "$3" && cp "$4" "$3"\n',
    # The pattern has to fit the name of the file and the one Battle.net starts it with.
    "pgrep": '#!/bin/sh\n[ -e "$PLACE/wow" ] && for name in Wow.exe WoW.exe; do case "$name" in ${2%%\\\\*}*) ;; *) exit 1;; esac; done\n',
    "notify-send": '#!/bin/sh\necho "$6" >> "$PLACE/alerts"\n',
    **{name: "#!/bin/sh\nexit 1\n" for name in ("hyprctl", "pactl", "busctl", "systemd-run")},
    "gio": '#!/bin/sh\necho "$2" >> "$PLACE/trash"\n',
}

if WINDOWS:
    # A file that is being replaced can't be read for a moment. The app waits for that, and so do the checks.
    sys.path.insert(0, str(HERE.parent / "windows"))
    import system  # noqa: F401
    TOOLS = {"all": (), "no recorder": ("slide-capture",), "few": ("deep-filter",)}
    # The same as scripts of Python, because Windows has no others that can be stopped like a program.
    STAND_INS = {
        "slide-capture": """import json, os, shutil, sys, time
place = os.environ["PLACE"]
if sys.argv[1:] == ["list"]:
    print(json.dumps({"microphones": {}, "usual": "", "playing": ["TeamSpeak"], "borderless": True}))
    sys.exit()
how = json.load(open(place + "/recorder"))
open(place + "/recorders", "a").write(" ".join(sys.argv[1:]) + "\\n")
if how.get("refused"):
    sys.exit(1)
tracks = sys.argv.index("--") - 6
shutil.copy(f"{place}/../{how.get('shows', 'clip')}{tracks}.mkv", sys.argv[-1])
open(sys.argv[5], "w").write(f"0 {how['from'] * 1e6:.0f}")
if "lives" in how:
    time.sleep(how["lives"])
    sys.exit(1)
sys.stdin.read()
if how.get("hangs"):
    time.sleep(1000)
""",
        "ffmpeg": f"""import os, subprocess, sys, time
state, asked = os.environ["PLACE"] + "/ffmpeg", " ".join(sys.argv[1:])
said = open(state).read() if os.path.exists(state) else ""
if asked.endswith("video.mp4"):
    if said == "broken" or said == "filterless" and "map_metadata" in asked:
        sys.exit(1)
    while said == "waits" and os.path.exists(state):
        time.sleep(0.1)
sys.exit(subprocess.run([{shutil.which("ffmpeg")!r}, *sys.argv[1:]]).returncode)
""",
        "ffprobe": f"""import os, subprocess, sys, time
while os.path.exists(os.environ["PLACE"] + "/ffprobe"):
    time.sleep(0.1)
sys.exit(subprocess.run([{shutil.which("ffprobe")!r}, *sys.argv[1:]]).returncode)
""",
        "deep-filter": "import os, shutil, sys\nos.makedirs(sys.argv[3], exist_ok=True)\nshutil.copy(sys.argv[4], sys.argv[3])\n",
    }


def on_windows(app):
    """What the stand-ins need there, and what else would ask the real Windows."""
    tools, place, system = Path(os.environ["TOOLS"]), Path(os.environ["PLACE"]), app.system
    begin, which = system.Popen.__init__, shutil.which

    def start(process, asked, **more):
        script = tools / f"{Path(asked[0]).stem}.py" if isinstance(asked, list) else tools
        if isinstance(asked, list) and Path(asked[0]).stem in STAND_INS and not script.is_file():
            raise FileNotFoundError(asked[0])
        begin(process, [sys.executable, str(script), *asked[1:]] if script.is_file() else asked, **more)

    def tell(_, text):
        with (place / "alerts").open("a") as handle:
            handle.write(text + "\n")

    def trash(path):
        with (place / "trash").open("a") as handle:
            handle.write(f"{path}\n")
    system.Popen.__init__, system.tell, system.trash = start, tell, trash
    shutil.which = lambda name: which(name) if name not in STAND_INS else str(tools / f"{name}.py") if (tools / f"{name}.py").exists() else None
    app.wow_running, app.running_wow = (place / "wow").exists, lambda: None
    system.chosen.append("libx264")


def serve():
    """The app itself, in a process of its own."""
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("app", str(HERE.parent / "slide-replay"))
    app = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
    loader.exec_module(app)

    def urlopen(request, **_):
        address = getattr(request, "full_url", request)
        with open(os.environ["PLACE"] + "/asked", "a") as handle:
            handle.write(address + "\n")
        raise app.HTTPError(address, 404, "Not Found", {}, None)

    def fails(*_):
        raise RuntimeError("made to fail")
    app.urlopen, app.tray, app.game_servers, app.TAIL = urlopen, lambda *_: None, set, 0
    for name, value in json.loads(os.environ["CHANGE"]).items():
        setattr(app, name, fails if value == "fails" else Path(value) if name in ("LOGS", "USUAL") else value)
    if WINDOWS:
        on_windows(app)
    app.main()


# Each number only once, and below those the system gives to connections: a free one from there was sometimes taken again before the app had it.
PORTS = itertools.count(20000 + os.getpid() % 10000)


def is_free(port):
    with socket.socket() as one:
        return one.connect_ex(("127.0.0.1", port)) != 0


class Place:
    """The folders of a scenario, the app in them, and what was checked."""

    def __init__(self, root, name):
        self.root, self.name, self.checks, self.started = root / name, name, [], []
        for folder in ("Logs", "Screenshots", "run"):
            (self.root / folder).mkdir(parents=True)
        (self.root / "wow").touch()
        # The picker that answers the desktop, as install.sh sets it up.
        (self.root / ".config/hypr").mkdir(parents=True)
        (self.root / ".config/hypr/xdph.conf").write_text(f"screencopy {{\n    custom_picker_binary = {Path(__file__).resolve().parent.parent / 'share-picker.sh'}\n}}\n")
        self.settings(discord=False)
        self.log = self.root / "Logs/WoWCombatLog-010226_120000.txt"
        self.log.touch()
        self.output = (self.root / "output").open("w")
        self.port = next(port for port in PORTS if is_free(port))
        self.gates = int(time.time()) - 60

    def check(self, name, found, wanted=True):
        self.checks.append((found == wanted, name, "" if found == wanted else f"{found} instead of {wanted}"))

    def until(self, what, test, seconds=60):
        end = time.monotonic() + seconds
        while not (found := test()):
            if time.monotonic() > end:
                raise TimeoutError(f"{what}: not within {seconds} seconds")
            time.sleep(0.05)
        return found

    def start(self, tools="all", hyprland=True, wayland=False, told=True, **change):
        """Starts the app. Told, it hears from outside where videos go, otherwise that folder is only the usual one."""
        before = os.path.getsize(self.root / "output")
        folders = {"SLIDE_REPLAY_DATA": "data", "SLIDE_REPLAY_LOGS": "Logs", "SLIDE_REPLAY_VIDEOS": "videos", "XDG_RUNTIME_DIR": "run", "HOME": "", "PLACE": ""}
        if not told:
            del folders["SLIDE_REPLAY_VIDEOS"]
            change["USUAL"] = str(self.root / "videos")
        self.started.append(subprocess.Popen([sys.executable, __file__, "serve"], stdout=self.output, stderr=self.output, start_new_session=True, env={
            **(os.environ if WINDOWS else {}), **{key: str(self.root / folder) for key, folder in folders.items()}, "TOOLS": str(self.root.parent / tools),
            "SLIDE_REPLAY_PORT": str(self.port), "PATH": os.environ["PATH"] if WINDOWS else str(self.root.parent / tools), "CHANGE": json.dumps(change), "PYTHONUNBUFFERED": "1",
            **({"HYPRLAND_INSTANCE_SIGNATURE": "test"} if hyprland else {}), **({"WAYLAND_DISPLAY": "test"} if wayland else {})}))
        self.until("the app is there or gone", lambda: self.status() or self.started[-1].poll() is not None)
        if self.started[-1].poll() is None:
            return
        if "Address already in use" not in (self.root / "output").read_text()[before:]:
            raise RuntimeError("the app ended at once")
        # Some connection of this computer has the port just now. The next one then.
        self.started.pop()
        self.output.truncate(before)
        self.output.seek(before)
        self.port = next(port for port in PORTS if is_free(port))
        self.start(tools, hyprland, wayland, told, **change)

    def stop(self, how=signal.SIGTERM):
        """Ends the app and says how long it took."""
        began = time.monotonic()
        if how == KILL:
            self.started[-1].kill()
        elif WINDOWS:
            self.ask("/api/quit", {})
        else:
            self.started[-1].send_signal(how)
        self.started[-1].wait(60)
        return time.monotonic() - began

    def ask(self, path, body=None, **headers):
        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=40)
        connection.request("GET" if body is None else "POST", path, None if body is None else json.dumps(body),
                           {"X-Arena": "1", **{key.replace("_", "-"): value for key, value in headers.items()}})
        answer = connection.getresponse()
        return answer.status, answer.read()

    def status(self):
        try:
            return json.loads(self.ask("/api/status")[1])
        except OSError:
            return None

    def write(self, text):
        with self.log.open("a") as handle:
            handle.write(text)

    def settings(self, **chosen):
        (self.root / "data").mkdir(exist_ok=True)
        # In one piece, as the app does it: what it reads half written it takes for damaged and puts aside.
        draft = self.root / "data/settings.draft"
        draft.write_text(json.dumps(chosen))
        for _ in range(50):
            try:
                return draft.replace(self.root / "data/settings.json")
            except PermissionError:  # Windows, while the app reads it
                time.sleep(0.02)
        raise RuntimeError("the settings can't be written")

    def recorder(self, starts=-20, **how):
        """What the next recorder does. It sees its first picture so many seconds after the gates."""
        (self.root / "recorder").write_text(json.dumps({"from": self.gates + starts, **how}))

    def begins(self, files=1):
        """The gates open and the app records."""
        self.write(match(self.gates)[0])
        return self.records(files)

    def records(self, files=1):
        """Waits until the app records and as many recordings are there."""
        self.until("the recordings are there", lambda: len(self.files("videos/.recording/*.ts")) == files)
        return self.until("it records", lambda: self.status()["recording"])

    def ends(self):
        self.write(match(self.gates)[1])

    def stored(self):
        """The match files by when their gates opened."""
        return {file["start"]: file for file in (json.loads(path.read_text()) for path in self.files("data/matches/*.json"))}

    def one(self, gates=None):
        return self.stored().get(gates or self.gates)

    def video(self, gates=None):
        return self.until("the match has its video", lambda: (found := self.one(gates)) and found["video"] and found)

    def files(self, pattern):
        return sorted(self.root.glob(pattern))

    def lines(self, name):
        return (self.root / name).read_text().splitlines() if (self.root / name).exists() else []

    def shows(self, *bits):
        """A screenshot with the addon's marker in its corner: a kind in six bits, then the bits, then the same inverted."""
        row = bytes(level for bit in (*bits, *(1 - bit for bit in bits[6:])) for level in [255 * bit] * 12).ljust(640, b"\0")
        (self.root / f"Screenshots/{time.time_ns()}.pgm").write_bytes(b"P5 640 20 255\n" + row * 20)

    def tracks(self, stored):
        said = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a", "-show_entries", "stream_tags=handler_name", "-of", "csv=p=0",
                               str(self.root / "videos" / stored["video"])], capture_output=True, text=True).stdout
        return said.split()

    def seconds(self, stored):
        return round(float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                                           str(self.root / "videos" / stored["video"])], capture_output=True, text=True).stdout))


LOG = gzip.decompress((HERE / "data/skirmish.txt.gz").read_bytes()).decode().splitlines(True)


def written(at):
    """A time as WoW writes it in New York: milliseconds in three digits, and right behind them the hours from UTC."""
    return f"{datetime.fromtimestamp(at, timezone(timedelta(hours=-5))).strftime(STAMP)[:-3]}-5"


def match(gates):
    """The log of a match whose gates open then, in two halves."""
    moment = lambda line: datetime.strptime(line[:line.index("  ")], STAMP).timestamp()
    shift = gates - moment(next(line for line in LOG if "ARENA_MATCH_START" in line))
    lines = [f"{written(moment(line) + shift)}{line[line.index('  '):]}" for line in LOG]
    return "".join(lines[:900]), "".join(lines[900:])


FIELD = gzip.decompress((HERE / "data/battleground.txt.gz").read_bytes()).decode().splitlines(True)


def battleground(gates):
    """The log of a battleground whose gates open then: waiting for them, the fights, and leaving."""
    shift = gates - datetime(2026, 1, 2, 20).timestamp()
    lines = [f"{written(datetime.strptime(line[:line.index('  ')], STAMP).timestamp() + shift)}{line[line.index('  '):]}" for line in FIELD]
    fights = next(i for i, line in enumerate(FIELD) if "DAMAGE" in line)
    return "".join(lines[:fights]), "".join(lines[fights:-1]), lines[-1]


def a_match(place):
    place.settings(discord=True)
    place.recorder()
    place.start()
    place.check("a match is recorded", place.begins(), "Hook Point")
    stamp = json.loads(place.ask("/api/matches")[1])["stamp"]
    (place.root / "ffmpeg").write_text("waits")
    place.ends()
    saving = place.until("the video is being made", lambda: place.status()["saving"])
    place.check("its numbers are there before the video", [place.one()["video"], len(place.one()["players"]), place.status()["recording"]], [None, 4, None])
    status, _ = place.ask(f"/api/edit/{saving}", {"star": True, "note": "Hello"})
    place.check("a star can be set meanwhile", status, 200)
    (place.root / "ffmpeg").unlink()
    stored = place.video()
    place.check("star and note are still there after it", [stored["star"], stored["note"]], [True, "Hello"])
    place.check("the video starts 10 seconds before the gates", [round(stored["gatesAt"]), place.seconds(stored)], [10, 50])
    place.check("the video has everything mixed, then each track", place.tracks(stored), ["Everything", "Game", "Discord", "Mic"])
    place.check("the match says so", [stored["tracks"], sorted(stored["voice"] or [])], [["Game", "Discord", "Mic"], ["Discord", "Mic"]])
    place.until("the recording is gone", lambda: not place.files("videos/.recording/*"))
    changed = json.loads(place.ask(f"/api/matches?since={stamp}")[1])
    place.check("the page gets the new match", [[m["id"] for m in changed["matches"]], changed["ids"]], [[saving], [saving]])
    status, packed = place.ask(f"/api/matches?since={changed['stamp']}", Accept_Encoding="gzip")
    place.check("and nothing twice", [status, json.loads(gzip.decompress(packed))["matches"]], [200, []])
    place.check("nothing is wrong", [place.status()["problem"], place.lines("alerts")], [None, []])


def the_next_match_while_saving(place):
    place.recorder()
    place.start()
    place.begins()
    (place.root / "ffmpeg").write_text("waits")
    place.ends()
    saving = place.until("the video is being made", lambda: place.status()["saving"])
    first, place.gates = place.gates, place.gates + 50
    place.recorder()
    place.begins(files=2)
    place.check("records while the last video is made", place.status()["saving"], saving)
    place.ends()
    place.until("both matches are stored", lambda: len(place.stored()) == 2)
    (place.root / "ffmpeg").unlink()
    place.check("both have a video", [round(place.video(gates)["gatesAt"]) for gates in (first, place.gates)], [10, 10])


def the_recorder_dies(place):
    place.recorder(lives=1.5)
    place.start()
    place.begins()
    place.until("the app notices", lambda: (now := place.status())["problem"] and not now["recording"] and place.lines("alerts"))
    place.check("it says so at once", [len(place.lines("alerts")), place.status()["recording"]], [1, None])
    place.ends()
    place.check("what it recorded becomes the video", round(place.video()["gatesAt"]), 10)


def the_recorder_hangs(place):
    place.recorder(hangs=True)
    place.start()
    place.begins()
    place.ends()
    place.check("it is stopped, and the video is there", round(place.video()["gatesAt"]), 10)


def the_recorder_is_missing(place):
    place.recorder()
    place.start(tools="no recorder")
    place.check("the app says so before a match", ("a part of Slide Replay is gone" if WINDOWS else "gpu-screen-recorder is not installed") in (place.status()["problem"] or ""))
    # Not the whole match at once: one that is over before the app first looks at the log is none to record, so nothing is said.
    place.write(match(place.gates)[0])
    place.until("the app says so", lambda: place.lines("alerts"))
    place.ends()
    place.until("the match is stored", place.one)
    place.check("the numbers are there without a video", place.one()["video"], None)
    place.check("one message", len(place.lines("alerts")), 1)


def another_desktop(place):
    """Without Hyprland and without everything that only makes it nicer."""
    place.settings(discord=True, area="window", chat="TeamSpeak")
    place.recorder()
    place.start(tools="few", hyprland=False)
    settings = json.loads(place.ask("/api/settings")[1])
    if not WINDOWS:
        place.check("only the whole screen is on offer", [settings["areas"], settings["area"]], [["screen"], "screen"])
    place.check("programs with sound can be chosen", settings["chats"], {"": "Discord, Legcord or Vesktop", "TeamSpeak": "TeamSpeak"})
    place.begins()
    place.ends()
    stored = place.video()
    place.check("the video has every track", [place.tracks(stored), sorted(stored["voice"])], [["Everything", "Game", "Discord", "Mic"], ["Discord", "Mic"]])
    wanted = ("record window 60 0", "app:TeamSpeak mic: --") if WINDOWS else ("-w screen", "-a app:TeamSpeak -a")
    place.check("the recorder took the screen and the chosen program", [part in place.lines("recorders")[0] for part in wanted], [True, True])
    place.check("the page can't make a window fullscreen", place.ask("/api/fullscreen", {"on": True}), (200, b"false"))


def a_desktop_that_asks(place):
    """Wayland without the helper that may take the screen: the desktop asks once."""
    place.settings(discord=False)
    place.recorder()
    place.start(tools="few", hyprland=False, wayland=True, told=False)
    place.check("a test recording is needed first", "test recording" in (place.status()["problem"] or ""))
    place.settings(discord=False, folders=[str(place.root / "off")])
    place.check("a folder that isn't there is said before that", place.status()["trouble"], "gone")
    place.settings(discord=False, folders=[])
    (place.root / "data/allowed").write_text("token")
    place.check("once it was answered, nothing is", place.status()["problem"], None)
    place.begins()
    place.ends()
    place.video()
    place.check("the answer is used again", f"-w portal -restore-portal-session yes -portal-session-token-filepath {place.root / 'data/allowed'} " in place.lines("recorders")[0])


def wow_is_somewhere_else(place):
    """Its folder is typed into the page. The app starts itself anew then."""
    place.start()
    place.check("a wrong folder is refused", place.ask("/api/wow", {"path": str(place.root / "nowhere")})[0], 404)
    game = place.root / "disk/World of Warcraft/_retail_"
    (game / "Interface/AddOns/Other").mkdir(parents=True)
    service = place.started[-1]
    place.check("the folder above _retail_ will do", place.ask("/api/wow", {"path": f"{game.parent}/ "})[0], 200)
    place.check("it is remembered", (place.root / "data/wow").read_text(), f"{game}\n")
    place.check("the addon is there, others stay", sorted(file.name for file in (game / "Interface/AddOns").iterdir()), ["Other", "SlideReplay"])
    time.sleep(1.5)
    place.until("it is back by itself", place.status)
    if not WINDOWS:
        place.check("as the same process", service.poll(), None)


def wow_is_not_found(place):
    place.start(LOGS=str(place.root / "nowhere/Logs"))
    place.check("the app says so", "World of Warcraft was not found" in (place.status()["problem"] or ""))
    place.check("and the page works", [place.ask(path)[0] for path in ("/", "/api/matches", "/api/settings")], [200] * 3)
    place.check("also without a folder for videos", [(place.root / "videos").exists(), place.ask("/api/settings")[0], bool(place.status())], [False, 200, True])
    time.sleep(2)
    # A file where a folder should be: nothing can be saved there, like in a folder of somebody else.
    game = place.root / "locked/World of Warcraft/_retail_"
    game.mkdir(parents=True)
    (game / "Interface").touch()
    code, said = place.ask("/api/wow", {"path": str(game.parent)})
    place.check("a folder that takes no addon: it says what to do", [code, "Copy the folder" in json.loads(said)["todo"], str(game / "Interface/AddOns") in json.loads(said)["todo"]], [200, True, True])
    time.sleep(1.5)
    place.until("it is back", place.status)
    first, game = lambda: [json.loads(place.ask("/api/settings")[1])[key] for key in ("helper", "todo")], place.root / "nowhere"
    place.check("without WoW the first page names no addon", first(), ["", ""])
    game.mkdir()
    place.check("WoW without the addon: the first page says what to do", [first()[0], str(game / "Interface/AddOns") in first()[1]], ["", True])
    for name, called in (("SlideReplay", "Slide Replay Helper"), ("SlideUI", "Slide UI")):
        (game / "Interface/AddOns" / name).mkdir(parents=True)
        (game / "Interface/AddOns" / name / f"{name}.toc").touch()
        place.check(f"with {called} in the game it names that", first(), [called, ""])


def the_filters_fail(place):
    place.settings(discord=True)
    place.recorder()
    (place.root / "ffmpeg").write_text("filterless")
    place.start()
    place.begins()
    place.ends()
    stored = place.video()
    place.check("the video is only cut", [round(stored["gatesAt"]), stored["tracks"], stored["voice"]], [10, ["Game", "Discord", "Mic"], None])
    place.check("and still has everything mixed first", len(place.tracks(stored)), 4)


def the_video_fails(place):
    place.recorder()
    (place.root / "ffmpeg").write_text("broken")
    place.start()
    place.begins()
    place.ends()
    place.until("the app says so", lambda: place.lines("alerts"))
    place.check("the recording stays", [place.one()["video"], len(place.files("videos/.recording/*.mkv"))], [None, 1])
    place.stop()
    (place.root / "ffmpeg").unlink()
    place.start()
    place.check("the next start makes the video", round(place.video()["gatesAt"]), 10)
    place.until("nothing is wrong any more", lambda: not place.status()["problem"])


def killed_while_saving(place):
    place.recorder()
    place.start()
    place.begins()
    (place.root / "ffmpeg").write_text("waits")
    place.ends()
    place.until("the video is being made", lambda: place.status()["saving"])
    place.stop(KILL)
    (place.root / "ffmpeg").unlink()
    place.start()
    place.video()
    place.until("the recording is gone", lambda: not place.files("videos/.recording/*"))
    place.check("the next start makes the video, once", [len(place.stored()), len(place.files("videos/*.mp4"))], [1, 1])


def restarted_during_a_match(place):
    place.recorder()
    place.start()
    place.begins()
    place.check("it stops at once", place.stop() < 5)
    place.check("half a match is not stored", [len(place.stored()), len(place.files("videos/.recording/*.mkv"))], [0, 1])
    place.recorder(starts=15)
    place.start()
    place.records(files=2)
    place.ends()
    stored = place.video()
    place.check("the match is whole", [stored["duration"], [event["t"] for event in stored["events"] if event["type"] == "death"]], [33, [12.5, 32.4]])
    place.check("the longer recording became its video", round(stored["gatesAt"]), 10)
    place.until("both recordings are gone", lambda: not place.files("videos/.recording/*"))
    place.check("one match, one video", [len(place.stored()), len(place.files("videos/*.mp4"))], [1, 1])


def started_during_a_match(place):
    place.recorder(starts=15)
    place.write(match(place.gates)[0])
    place.start()
    place.records()
    place.ends()
    place.check("the video begins after the gates", round(place.video()["gatesAt"]), -15)


def matches_nobody_was_there_for(place):
    place.recorder()
    place.start()
    place.until("the app knows where the log ends", lambda: place.files("data/read.json"))
    place.stop()
    times = [place.gates - ago for ago in (3000, 2000, 1000)]
    place.write("".join(match(times[0])))
    for number, gates in enumerate(times[1:]):
        time.sleep(0.02)
        place.log = place.log.with_name(f"WoWCombatLog-010226_13000{number}.txt")
        place.write("".join(match(gates)))
    place.start()
    place.until("all are stored", lambda: len(place.stored()) == 3)
    place.check("matches from three logs are in the list", sorted(place.stored()), times)
    place.until("it is done", lambda: not place.status()["saving"] and place.files("data/read.json")[0].stat().st_mtime > place.log.stat().st_mtime)
    place.ask(f"/api/edit/{place.one(times[1])['id']}", {"star": True})
    before = [file.stat().st_mtime_ns for file in place.files("data/matches/*.json")]
    place.stop()
    place.start()
    time.sleep(2)
    place.check("another start reads at most the last one again", [file.stat().st_mtime_ns for file in place.files("data/matches/*.json")][:2], before[:2])
    place.check("and keeps the star", place.one(times[1])["star"])


def wow_closes(place):
    place.recorder()
    place.start()
    place.begins()
    (place.root / "wow").unlink()
    stored = place.video()
    place.check("the match ends with its last line", [stored["duration"], stored["result"]], [15, None])


def part_of_a_match_fails(place):
    place.recorder()
    place.start(add_movement="fails", add_scores="fails")
    place.begins()
    place.ends()
    place.check("numbers and video are there", [len(place.video()["players"]), place.one()["players"][0]["damage"]], [4, 1566918])
    place.check("it says what is missing", place.lines("alerts"), ["The last match is stored, but without rating changes and the map."])


def damaged_files(place):
    names = ["settings.json", "scores.json", "names.json", "matchups.json", "read.json", "refused.json", "matches/2026-01-01_12-00-00.json"]
    for name in names:
        file = place.root / "data" / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text('{"half a fi')
    place.recorder()
    place.start()
    place.check("the page still works", [place.ask(path)[0] for path in ("/api/matches", "/api/matchups", "/api/settings", "/api/names")], [200] * 4)
    place.begins()
    place.ends()
    place.check("the match has its video", round(place.video()["gatesAt"]), 10)
    place.check("a note can be written", place.ask("/api/matchups/1-2", {"note": "Hello"})[0], 200)
    place.until("the names were read", lambda: place.files("data/names.json.broken"))
    place.ask(f"/api/career/{place.one()['id']}/0")
    place.check("each is put aside", [name for name in names if not (place.root / "data" / f"{name}.broken").exists()], [])


def a_queue_pop(place):
    place.recorder()
    place.start(POP_WAIT=4)

    def pop():
        place.shows(1, 0, 1, 1, 0, 0, 0, 1)
        place.until("it records in case an arena follows", lambda: place.status()["waiting"])
    # What lies there when the app looks for the first time counts as old.
    time.sleep(1)
    pop()
    place.check("the screenshot is gone", place.files("Screenshots/*"), [])
    place.until("it stops when none follows", lambda: not place.status()["waiting"])
    place.until("the recording is gone", lambda: not place.files("videos/.recording/*"))
    pop()
    place.begins()
    place.check("one that follows goes on with the same recorder", len(place.lines("recorders")), 2)
    place.ends()
    place.check("the video starts before the gates", round(place.video()["gatesAt"]), 10)


def a_test_recording(place):
    place.settings(discord=True)
    place.recorder(refused=True)
    place.start()
    place.until("what is left from before is done", lambda: b"still being processed" not in place.ask("/api/test", {})[1])
    status, answer = place.ask("/api/test", {})
    place.check("a window that can't be recorded", [status, "could not be recorded" in json.loads(answer)["problem"]], [200, True])
    place.check("stays as the problem", "could not be recorded" in (place.status()["problem"] or ""))
    place.recorder(shows="black")
    place.check("a black picture", "black" in json.loads(place.ask("/api/test", {})[1])["problem"])
    place.recorder()
    answer = json.loads(place.ask("/api/test", {})[1])
    place.check("a good one", [answer["problem"], (answer["picture"] or "")[:26], list(answer["levels"])], [None, "data:image/jpeg;base64,/9j", ["Game", "Discord", "Mic"]])
    loud, quiet, silent = answer["levels"].values()
    place.check("each track with its loudest moment", [-20 < loud < -15, -35 < quiet < -20, silent], [True, True, -91])
    place.check("nothing is wrong any more", [place.status()["problem"], place.files("videos/.recording/*")], [None, []])
    (place.root / "wow").unlink()
    status, answer = place.ask("/api/test", {})
    place.check("not without WoW", [status, "WoW is not running" in json.loads(answer)["problem"]], [409, True])
    (place.root / "wow").touch()
    with ThreadPoolExecutor() as pool:
        test = pool.submit(place.ask, "/api/test", {})
        place.until("the test records", lambda: place.files("videos/.recording/*.mkv"))
        place.begins()
        place.check("a match goes first", [test.result()[0], "match" in json.loads(test.result()[1])["problem"]], [409, True])
    place.check("not during a match", place.ask("/api/test", {})[0], 409)
    place.ends()
    place.check("the match has its video", round(place.video()["gatesAt"]), 10)


def requests(place):
    place.recorder()
    place.start()
    place.begins()
    place.ends()
    stored = place.video()
    path = f"/api/career/{stored['id']}/0"
    place.until("the names were asked for", lambda: any("tooltip" in line for line in place.lines("asked")))
    before = len([line for line in place.lines("asked") if "character" in line])
    place.check("a player that isn't there", place.ask(path)[0], 404)
    asked = len([line for line in place.lines("asked") if "character" in line])
    place.ask(path)
    place.check("is asked for once", [asked - before, len([line for line in place.lines("asked") if "character" in line]) - asked], [1, 0])
    place.check("the old address leads to the page", [place.ask("/kill-window")[0], place.ask("/slide-replay")[0]], [301, 200])
    connection = http.client.HTTPConnection("127.0.0.1", place.port, timeout=10)
    connection.request("GET", "/")
    place.check("other websites can't show it inside their own page", connection.getresponse().headers["Content-Security-Policy"], "frame-ancestors 'self'")
    connection = http.client.HTTPConnection("127.0.0.1", place.port, timeout=10)
    connection.request("POST", "/api/settings", "{}", {"Host": "example.com", "Content-Length": "1000000000"})
    place.check("nor make it wait for what they send", connection.getresponse().status, 403)
    place.check("other websites get nothing", [place.ask("/api/matches", Host="example.com")[0], place.ask(f"/api/edit/{stored['id']}", {}, X_Arena="0")[0]], [403, 403])
    for wanted in (f"/video/{stored['video'].replace(' ', '%20')}", "/api/matches"):
        with socket.create_connection(("127.0.0.1", place.port)) as browser:
            # Without waiting for the answer, and with a reset instead of a goodbye.
            browser.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, b"\1\0\0\0\0\0\0\0")
            browser.sendall(f"GET {wanted} HTTP/1.1\r\nHost: 127.0.0.1:{place.port}\r\n\r\n".encode())
    time.sleep(0.5)
    place.check("a closed connection is no error", place.ask("/api/status")[0], 200)
    clear = lambda *ids: json.loads(place.ask("/api/clear", {"ids": ids})[1])["gone"]
    place.ask(f"/api/edit/{stored['id']}", {"star": True})
    place.check("a video with a star is not cleared away", [clear(stored["id"]), bool(place.one()["video"])], [0, True])
    place.ask(f"/api/edit/{stored['id']}", {"star": False})
    place.check("others go to the trash, once", [clear(stored["id"], "../settings", "2020-01-01_00-00-00"), clear(stored["id"])], [1, 0])
    place.check("the match stays", [place.one()["video"], len(place.one()["players"]) > 0], [None, True])
    place.check("the trash was asked", place.lines("trash"), [str(place.root / "videos" / stored["video"])])


def old_videos(place):
    place.recorder()
    place.start()
    place.begins()
    place.ends()
    stored = place.video()
    videos, disk = place.root / "videos", place.root / "disk"
    for year, change in ((2020, {}), (2021, {"star": True}), (2022, {})):
        name = f"{year}-01-01_12-00 {stored['video'][17:]}"
        shutil.copy(videos / stored["video"], videos / name)
        (place.root / f"data/matches/{year}-01-01_12-00-00.json").write_text(json.dumps({**stored, "id": f"{year}-01-01_12-00-00", "video": name, **change}))
    (videos / "2019-01-01_12-00 mine.mp4").touch()
    (videos / "holiday.mp4").touch()
    years = lambda folder: sorted(file.name[:4] for file in folder.glob("*.mp4"))
    everything = years(videos)
    place.settings(discord=False, shelves=[str(disk)])
    choose = lambda days: place.ask("/api/settings", {"away": days})
    settings = lambda: json.loads(place.ask("/api/settings")[1])
    choose(30)
    time.sleep(1)
    place.check("nothing moves while the disk is off", [years(videos), settings()["shelfFree"]], [everything, None])
    if WINDOWS: # there links need rights, and a test computer has one disk
        disk.mkdir()
    else:
        other = Path(tempfile.mkdtemp(dir="/dev/shm")) # another disk, so they are copied
        disk.symlink_to(other)
    choose(0)
    time.sleep(1)
    place.check("nor without being asked to", years(videos), everything)
    choose(30)
    place.until("they moved", lambda: years(disk) == ["2020", "2022"])
    place.check("new ones, starred ones and other files stay", years(videos), sorted({*everything} - {"2020", "2022"}))
    place.check("the page knows of them", [[name[:4] for name in sorted(settings()["moved"])], len(settings()["sizes"])], [["2020", "2022"], 6])
    moved = next(disk.glob("2020*")).name
    place.check("whole, with nothing left beside them", [(disk / moved).read_bytes() == (videos / stored["video"]).read_bytes(), len(list(disk.iterdir()))], [True, 2])
    place.check("they still play", [place.ask(f"/{kind}/{moved.replace(' ', '%20')}")[0] for kind in ("video", "audio/0")], [200, 200])
    place.check("and can be deleted", [json.loads(place.ask("/api/clear", {"ids": ["2020-01-01_12-00-00"]})[1])["gone"], place.lines("trash")], [1, [str(disk / moved)]])
    if not WINDOWS:
        shutil.rmtree(other)


def the_first_start(place):
    (place.root / "data/settings.json").unlink()
    settings, chosen = lambda: json.loads(place.ask("/api/settings")[1]), place.root / "films"
    choose = lambda path: json.loads(place.ask("/api/folder", {"path": str(path)})[1])["problem"]
    place.recorder()
    place.start(told=False)
    place.check("it asks, with everything filled in", [place.status()["setup"], settings()["folder"].endswith("videos"), settings()["free"] > 0, settings()["quality"], settings()["lacks"]], [True, True, True, 10000, None])
    place.check("no folder is made before the answer", (place.root / "videos").exists(), False)
    (place.root / "file").touch()
    place.check("a folder that takes nothing is refused", [choose(place.root / "file"), choose(place.root / "file/films"), choose("films")], ["Nothing can be saved in that folder."] * 2 + ["Type in the whole path."])
    place.check("and changes nothing", settings()["folders"], [])
    place.check("another one is taken", [choose(f"'{chosen}' "), settings()["folders"]], ["", [str(chosen)]])
    place.stop()
    place.start(told=False)
    place.check("not answered yet, it asks again", [place.status()["setup"], settings()["folders"]], [True, [str(chosen)]])
    place.ask("/api/settings", {"setup": False})
    place.check("answered, it is over", place.status()["setup"], False)
    place.stop()
    place.start(told=False)
    place.check("for good", [place.status()["setup"], settings()["folders"]], [False, [str(chosen)]])
    place.write(match(place.gates)[0])
    place.until("it records", lambda: place.status()["recording"])
    place.ends()
    stored = place.video()
    place.check("the video is in the chosen folder, and nothing in the usual one", [(chosen / stored["video"]).exists(), (place.root / "videos").exists()], [True, False])


def a_first_match_without_an_answer(place):
    (place.root / "data/settings.json").unlink()
    place.recorder()
    place.start(told=False)
    place.begins()
    place.ends()
    stored = place.video()
    place.check("it is recorded all the same, into the usual folder", (place.root / "videos" / stored["video"]).exists())
    place.check("then there is something to see, and nothing is asked any more", place.status()["setup"], False)


def an_installation_from_before(place):
    asks = lambda: [place.status()["setup"], json.loads(place.ask("/api/settings")[1])["folder"].endswith("videos")]
    place.start(told=False)
    place.check("settings are there: nothing is asked, the folder stays", asks(), [False, True])
    place.stop()
    (place.root / "data/settings.json").write_text('{"half a fi')
    place.start(told=False)
    place.check("damaged settings: neither", asks(), [False, True])
    place.stop()
    for file in place.files("data/settings.json*"):
        file.unlink()
    (place.root / "data/matches").mkdir(exist_ok=True)
    (place.root / "data/matches/2026-01-01_12-00-00.json").write_text("{}")
    place.start(told=False)
    place.check("only matches: neither", asks(), [False, True])
    place.stop()
    place.settings(folders=[str(place.root / "films")])
    place.start()
    settings = json.loads(place.ask("/api/settings")[1])
    place.check("what SLIDE_REPLAY_VIDEOS says goes first", [settings["folder"].endswith("videos"), settings["fixed"], settings["lacks"]], [True, True, None])
    place.check("and can't be changed in the app", "SLIDE_REPLAY_VIDEOS" in json.loads(place.ask("/api/folder", {"path": str(place.root / "other")})[1])["problem"])


def another_folder(place):
    settings, chosen = lambda: json.loads(place.ask("/api/settings")[1]), place.root / "films"
    choose = lambda path, what="folder": json.loads(place.ask(f"/api/{what}", {"path": str(path)})[1])["problem"]
    place.settings(discord=False, shelves=[str(place.root / "old")])
    place.recorder()
    place.start(told=False)
    place.begins()
    place.check("chosen during a match", choose(chosen), "")
    place.check("which goes on", place.status()["recording"], "Hook Point")
    place.ends()
    first, before = place.video(), place.gates
    place.check("its video is saved where it was recorded", (place.root / "videos" / first["video"]).exists())
    place.gates += 100
    place.recorder()
    place.write(match(place.gates)[0])
    place.until("the next one is recorded", lambda: place.status()["recording"])
    place.ends()
    second = place.video()
    place.check("the next one goes to the new folder", [(chosen / second["video"]).exists(), first["video"] != second["video"]], [True, True])
    place.until("nothing is left behind", lambda: not place.files("*/.recording/*"))
    place.check("both play", [place.ask(f"/video/{one['video'].replace(' ', '%20')}")[0] for one in (first, second)], [200, 200])
    place.check("and both are counted", [settings()["videos"], sorted(settings()["sizes"])], [2, sorted([first["video"], second["video"]])])
    place.check("not where the old videos go", choose(place.root / "old"), "That is where old videos go.")
    place.check("back again", [choose(place.root / "videos"), settings()["folders"]], ["", [str(place.root / "videos"), str(chosen)]])
    place.check("both still play", [place.ask(f"/video/{one['video'].replace(' ', '%20')}")[0] for one in (place.one(before), second)], [200, 200])
    name = f"2020-01-01_12-00 {second['video'][17:]}"
    (chosen / name).touch()
    (place.root / "data/matches/2020-01-01_12-00-00.json").write_text(json.dumps({**second, "id": "2020-01-01_12-00-00", "video": name}))
    (place.root / "old").mkdir()
    place.ask("/api/settings", {"away": 30})
    place.until("old videos leave a former folder too", (place.root / "old" / name).exists)
    place.check("the others stay", (chosen / second["video"]).exists())
    place.check("nothing is wrong", [place.status()["problem"], place.lines("alerts")], [None, []])


def the_folder_is_gone(place):
    """Its disk is off, then on again, then off in the middle of a match, and at last no folder is left."""
    disk, off = place.root / "disk", place.root / "off"
    disk.mkdir()
    place.settings(discord=False, folders=[str(disk / "films")])
    (disk / "films").mkdir()
    disk.rename(off)
    place.recorder()
    place.start(told=False)
    problem = place.status()["problem"] or ""
    place.check("the app says so before a match, and where videos go", [place.status()["trouble"], "disk/films isn't there. Is its disk on?" in problem.replace("\\", "/"), problem.endswith("videos.")], ["gone", True, True])
    place.begins()
    place.ends()
    stored = place.video()
    place.check("the match has its video, in the usual folder", (place.root / "videos" / stored["video"]).exists())
    place.check("one message, and no folder where the disk should be", [len(place.lines("alerts")), disk.exists()], [1, False])
    off.rename(disk)
    place.check("the disk is back: nothing is wrong", place.status()["problem"], None)

    if not WINDOWS: # there a folder that is written to can't be taken away
        place.gates += 100
        place.recorder()
        place.write(match(place.gates)[0])
        place.until("it records on the disk", lambda: place.files("disk/films/.recording/*.ts") and place.status()["recording"])
        disk.rename(off)
        place.ends()
        place.until("a disk that goes off during a match: a second message", lambda: len(place.lines("alerts")) == 2)
        lost = place.until("the match is stored", place.one)
        place.check("the match has no video yet", lost["video"], None)
        off.rename(disk)
        place.stop()
        place.start(told=False)
        place.check("it gets it once the disk is back", (disk / "films" / place.video()["video"]).exists())

    shutil.rmtree(place.root / "videos")
    (place.root / "videos").touch()
    disk.rename(off)
    said = len(place.lines("alerts"))
    place.check("no folder at all: the app says so", "No match gets a video until it is back." in (place.status()["problem"] or ""))
    place.gates += 100
    place.write(match(place.gates)[0])
    place.until("and tells when a match begins", lambda: len(place.lines("alerts")) > said)
    place.ends()
    place.check("the numbers are there without a video", place.until("the match is stored", place.one)["video"], None)
    place.check("the reason is not kept once it is gone", (place.root / "data/problem").exists(), False)


# Popped with 38 seconds to accept, and won as Blitz with +21.
POPPED, WON = (1, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 1, 1, 0), (1, 0, 1, 0, 1, 0, 0, 1, 1, 0, 0, *(int(bit) for bit in f"{21:012b}"))


def a_battleground(place):
    place.gates = int(time.time()) - 25
    place.recorder()
    place.start(POP_WAIT=0)
    waits, fights, leaves = battleground(place.gates)
    place.shows(*POPPED)
    place.until("a pop starts the recorder", lambda: place.status()["waiting"])
    place.write(waits)
    place.check("a battleground is recorded", place.records(), "Eye of the Storm")
    place.check("by the recorder that already ran", len(place.lines("recorders")), 1)
    place.write(fights)
    time.sleep(1.5)
    place.check("until it is over", place.status()["recording"], "Eye of the Storm")
    place.shows(*WON)
    place.until("the recorder stops when the addon says so", lambda: not place.status()["recording"])
    place.check("the match waits for the end of the log", [place.stored(), len(place.files("videos/.recording/*.mkv"))], [{}, 1])
    place.write(leaves)
    stored = place.video()
    olga = next(p for p in stored["players"] if p["guid"] == stored["me"])
    place.check("what the addon told", [stored["kind"], stored["result"], olga["change"], stored["ends"]], ["Blitz", "Win", 21, "told"])
    place.check("it ends with the marker, not when you left", 20 < stored["duration"] < 40)
    place.check("the video goes from 10 seconds before the gates to the end", [round(stored["gatesAt"]), abs(place.seconds(stored) - stored["duration"] - 10) <= 1], [10, True])
    chapters = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "chapter_tags=title", "-of", "csv=p=0", str(place.root / "videos" / stored["video"])], capture_output=True, text=True).stdout.split("\n")
    place.check("the chapters are about you", chapters[:2], ["Prep", "Gates open"])
    saved = place.root / "WTF/Account/A/SavedVariables/SlideReplay.lua"
    saved.parent.mkdir(parents=True)
    saved.write_text(f'SlideReplayDB = {{\n"B1|{place.gates - 120}|{place.gates + 30}|968|2|1|1|1500|125:5:0;150:1500:900|||{stored["me"]}:1:HUNTER:253:2:9:1:15:20:1500:21:1550:Olga-Nordhafen-EU",\n}}\n')
    board = place.until("the scoreboard is added once WoW wrote it", lambda: (found := place.one()) and found["board"] and found)
    place.check("with the score, and the video stays", [board["score"]["points"], board["video"]], [[[5, 5, 0], [30, 1500, 900]], stored["video"]])
    settings = json.loads(place.ask("/api/settings")[1])
    place.check("the page can say how much room it takes", settings["sizes"].get(stored["video"]), (place.root / "videos" / stored["video"]).stat().st_size)
    place.check("nothing is wrong", [place.status()["problem"], place.lines("alerts")], [None, []])


def battlegrounds_switched_off(place):
    place.settings(discord=False, battlegrounds=False)
    place.recorder()
    place.start()
    place.shows(*POPPED)
    place.until("the screenshot is read", lambda: not place.files("Screenshots/*"))
    time.sleep(1.5)
    place.check("a pop for one starts nothing", [place.status()["waiting"], place.lines("recorders")], [False, []])
    # Without the kind of queue it may be an arena.
    place.shows(1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 0, 1, 1, 0)
    place.until("any other pop does", lambda: place.status()["waiting"])
    waits, fights, leaves = battleground(place.gates)
    place.write(waits)
    place.until("it ends once you are in a battleground", lambda: not place.status()["waiting"])
    place.write(fights + leaves)
    place.begins()
    place.ends()
    place.video()
    place.check("only the arena after it is stored", [match["map"] for match in place.stored().values()], ["Hook Point"])


def restarted_during_a_battleground(place):
    place.recorder()
    place.start()
    waits, fights, leaves = battleground(place.gates)
    place.write("".join(match(place.gates - 3600)))
    # Its recording has to be gone. One that is still there once the gates are open stays until the end, and is counted too.
    place.until("the match before is done", lambda: place.one(place.gates - 3600) and not place.files("videos/.recording/*"))
    place.write(waits)
    place.records()
    place.write(fights[:len(fights) // 2].rpartition("\n")[0] + "\n")
    time.sleep(1.5)
    place.stop()
    place.recorder(starts=10)
    place.start()
    place.check("it goes on with the same one", place.records(files=2), "Eye of the Storm")
    place.write(fights[:len(fights) // 2].rpartition("\n")[2] + fights[len(fights) // 2:] + leaves)
    stored = place.video()
    place.check("nothing of it is missing", [stored["duration"], [e["type"] for e in stored["events"] if e["type"] in ("kill", "assist", "death")]], [327, ["assist", "kill", "death"]])
    place.check("the recording that shows most of it becomes the video", round(stored["gatesAt"]), -10)


def ends_right_after_a_restart(place):
    place.recorder(starts=15)
    place.start()
    place.begins()
    place.stop()
    (place.root / "ffprobe").touch()
    place.recorder()
    place.start()
    place.records(files=2)
    place.ends()
    place.until("the match is stored while the app still looks at the first recording", place.stored)
    time.sleep(3)
    (place.root / "ffprobe").unlink()
    place.check("the second recording shows more, so it becomes the video", round(place.video()["gatesAt"]), 10)
    place.until("both recordings are gone", lambda: not place.files("videos/.recording/*"))


SCENARIOS = [a_match, the_next_match_while_saving, the_recorder_dies, the_recorder_hangs, the_recorder_is_missing, another_desktop, a_desktop_that_asks, wow_is_somewhere_else, wow_is_not_found, the_filters_fail, the_video_fails, killed_while_saving,
             restarted_during_a_match, started_during_a_match, matches_nobody_was_there_for, wow_closes, part_of_a_match_fails, damaged_files, a_queue_pop, a_test_recording, requests, old_videos,
             the_first_start, a_first_match_without_an_answer, an_installation_from_before, another_folder, the_folder_is_gone,
             a_battleground, battlegrounds_switched_off, restarted_during_a_battleground, ends_right_after_a_restart]
if WINDOWS:
    SCENARIOS.remove(a_desktop_that_asks)
# Where a traceback in the journal is right.
LOUD = {the_recorder_is_missing, the_video_fails, part_of_a_match_fails, the_folder_is_gone}


def play(root, scenario):
    place = Place(root, scenario.__name__)
    try:
        scenario(place)
        if scenario not in LOUD:
            faults = re.findall(r"Traceback.*?\n(?=\S)[^\n]*", (place.root / "output").read_text(), re.S)
            # A match that is over at once stops the stand-in for the recorder while it still starts. Only that one ever gets this signal.
            place.check("no error in the journal", [fault for fault in faults if not fault.rpartition("\n")[2].startswith("KeyboardInterrupt")], [])
    except Exception as error:
        place.check(f"{type(error).__name__}: {error}", False)
        place.checks[-1] = False, place.checks[-1][1], "".join(traceback.format_tb(error.__traceback__)[1:2]) + (place.root / "output").read_text()[-2000:]
    finally:
        for service in place.started if not WINDOWS else ():
            try:
                os.killpg(service.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            service.wait()
        if WINDOWS:
            with suppress(OSError):
                place.ask("/api/quit", {})
            for service in place.started:
                subprocess.run(["taskkill", "/t", "/f", "/pid", str(service.pid)], capture_output=True)
                service.wait()
    return place


def main(names):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=WINDOWS) as folder:
        root = Path(folder)
        for tools, missing in TOOLS.items():
            (root / tools).mkdir()
            for name in () if WINDOWS else ("cat", "cp", "mkdir", "sleep"):
                (root / tools / name).symlink_to(shutil.which(name))
            for name in STAND_INS.keys() - set(missing):
                if WINDOWS:
                    (root / tools / f"{name}.py").write_text(STAND_INS[name])
                    continue
                (root / tools / name).write_text(STAND_INS[name])
                (root / tools / name).chmod(0o755)
        sounds = ["sine=300", "sine=500,volume=-10dB", "anullsrc"]
        for name, picture in (("clip", "testsrc2=s=320x180:r=10"), ("black", "color=black:s=320x180:r=10")):
            for tracks in (1, 3):
                subprocess.run(["ffmpeg", "-v", "error", *[part for source in (picture, *sounds[:tracks]) for part in ("-f", "lavfi", "-i", source)],
                                *[part for i in range(tracks + 1) for part in ("-map", str(i))], "-t", "60", "-c:v", "libx264", "-preset", "ultrafast", "-c:a", "aac",
                                str(root / f"{name}{tracks}.mkv")], check=True)
        # Starting programs is slow on Windows: all of them at once took some past their minute on GitHub's small computers.
        with ThreadPoolExecutor(8 if WINDOWS else len(SCENARIOS)) as pool:
            places = pool.map(lambda scenario: play(root, scenario), [s for s in SCENARIOS if not names or s.__name__ in names])
        failed = False
        for place in places:
            for fine, name, why in place.checks:
                failed = failed or not fine
                print("ok" if fine else "FAIL", f"{place.name.replace('_', ' ')}: {name}", why)
    return failed


if __name__ == "__main__":
    if sys.argv[1:] == ["serve"]:
        serve()
    else:
        sys.exit(main(sys.argv[1:]))
