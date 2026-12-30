#!/usr/bin/env python3
"""Runs install.sh in home folders of its own, where systemctl and WoW are only stand-ins: python3 tools/test_setup.py"""
import importlib.machinery
import importlib.util
import json
import os
import pty
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
failed = False
# The rest of what install.sh and share-picker.sh call.
TOOLS = ["sh", "dirname", "readlink", "mkdir", "ln", "cat", "rm", "cp", "sed", "sort", "tail", "grep", "stat", "date", "awk", "find", "wc", "mv", "touch"]
NEEDED = ["gpu-screen-recorder", "ffmpeg", "pgrep"]
OLD_LINKS = [".local/bin/kill-window", ".config/systemd/user/kill-window.service", ".config/systemd/user/graphical-session.target.wants/kill-window.service",
             ".local/share/applications/kill-window.desktop", ".local/share/icons/hicolor/scalable/apps/kill-window.svg"]


def check(name, found, wanted=True):
    global failed
    failed = failed or found != wanted
    print("ok" if found == wanted else "FAIL", name, "" if found == wanted else f"{found} instead of {wanted}")


def app():
    """The app as a module that looks for WoW in the home folder only, never on the drives of this computer."""
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader("app", str(REPO / "slide-replay"))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
    loader.exec_module(module)
    module.DRIVES, module.PREFIXES = ["~"], [place for place in module.PREFIXES if place.startswith("~")]
    return module


class Home:
    def __init__(self, root, name, tools=NEEDED):
        self.home, self.tools = root / name / "home", root / name / "bin"
        self.home.mkdir(parents=True)
        self.tools.mkdir()
        for tool in TOOLS:
            (self.tools / tool).symlink_to(shutil.which(tool))
        # Asked where WoW is, this never reaches the app itself.
        self.tool("python3", f'case "$*" in *find) exec {sys.executable} {__file__} find;; esac\nexec {sys.executable} "$@"')
        # The old service only runs while there is a file for it, and WoW too.
        self.tool("systemctl", """echo "$*" >> "$HOME/../systemctl"; old=$HOME/../old-service
case "$*" in
    *is-active*kill-window) [ -e "$old" ] && echo active;;
    *start*kill-window) touch "$old";;
    *stop*kill-window) rm "$old";;
    *is-active*) false;;
esac""")
        self.tool("systemd-run", 'echo "$*" >> "$HOME/../opened"')
        self.tool("hyprland-share-picker", "echo asked")
        for tool in tools:
            self.tool(tool, '[ -e "$HOME/../wow-runs" ]' if tool == "pgrep" else "exit 0")

    def tool(self, name, text):
        # What is there may be a link to the real program.
        (self.tools / name).unlink(missing_ok=True)
        (self.tools / name).write_text(f"#!/bin/sh\n{text}\n")
        (self.tools / name).chmod(0o755)

    def wow(self, place):
        folder = self.home / place / "World of Warcraft/_retail_"
        folder.mkdir(parents=True)
        return folder

    def run(self, *command, answer=None, **env):
        """Exit code and output. With an answer it runs in a terminal."""
        ours, theirs = pty.openpty() if answer else (None, subprocess.DEVNULL)
        if answer:
            os.write(ours, answer.encode())
        done = subprocess.run([str(part) for part in command or [REPO / "install.sh"]], stdin=theirs, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                              env={"HOME": str(self.home), "PATH": str(self.tools), **{key: str(value) for key, value in env.items()}})
        return done.returncode, done.stdout

    def files(self):
        return sorted(str(path.relative_to(self.home)) for path in self.home.rglob("*") if not path.is_dir())

    def said(self, name):
        file = self.home.parent / name
        return file.read_text().splitlines() if file.exists() else []


def old_home(root, name, matches=341):
    """A home folder as Kill Window left it, with made-up matches."""
    home = Home(root, name)
    wow = home.wow("Games")
    data = home.home / ".local/share/kill-window"
    for folder in ("matches", "icons", "empty"):
        (data / folder).mkdir(parents=True)
    for number in range(matches):
        (data / f"matches/2026-01-01_{number:04}.json").write_text(json.dumps({"id": number, "star": number % 7 == 0, "note": f"Note {number}" if number % 5 == 0 else ""}))
    (data / "wow").write_text(f"{wow}\n")
    (data / "blizzard-key").write_text("id\nsecret\n")
    (data / "blizzard-key").chmod(0o600)
    (data / "settings.json").write_text('{"fps": 120}')
    for link in OLD_LINKS:
        (home.home / link).parent.mkdir(parents=True, exist_ok=True)
        (home.home / link).symlink_to("/gone/kill-window")
    (wow / "Interface/AddOns/KillWindowCompanion").mkdir(parents=True)
    (wow / "Interface/AddOns/KillWindowCompanion/KillWindowCompanion.toc").touch()
    for account in ("ONE", "TWO"):
        saved = wow / f"WTF/Account/{account}/SavedVariables/KillWindowCompanion.lua"
        saved.parent.mkdir(parents=True)
        saved.write_text('\nKillWindowCompanionDB = {\n"1700000000|Player-1-0A:1:2:3",\n}\nKillWindowCompanionOptions = {\n["phone"] = true,\n["recording"] = false,\n}\n')
    for age, (character, entry) in enumerate((("Older", "disabled"), ("Newer", "enabled"))):
        listed = wow / f"WTF/Account/ONE/Realm/{character}/AddOns.txt"
        listed.parent.mkdir(parents=True)
        listed.write_bytes(f"Other: enabled\r\nKillWindowCompanion: {entry}\r\n".encode())
        os.utime(listed, (1700000000 + age, 1700000000 + age))
    (home.home / "Videos/WoW Arena").mkdir(parents=True)
    (home.home / "Videos/WoW Arena/a match.mp4").write_text("video")
    (home.home.parent / "old-service").touch()
    return home, wow


def holds(data):
    """Matches, stars and notes, and every file with its content and rights."""
    found = [json.loads(file.read_text()) for file in (data / "matches").glob("*.json")]
    return {"matches": len(found), "stars": sum(match["star"] for match in found), "notes": sum(bool(match["note"]) for match in found),
            "files": {str(file.relative_to(data)): (file.read_bytes(), file.stat().st_mode) for file in data.rglob("*") if file.is_file()}}


class Status(BaseHTTPRequestHandler):
    says = {}

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps({"recording": None, "waiting": False, "saving": None, **self.says}).encode())

    def log_message(self, *args):
        pass


def move(root):
    server = HTTPServer(("127.0.0.1", 0), Status)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    port = {"SLIDE_REPLAY_PORT": server.server_port}

    home, wow = old_home(root, "moved")
    old, new = home.home / ".local/share/kill-window", home.home / ".local/share/slide-replay"
    before, outside = holds(old), [home.files(), home.said("systemctl")]
    check("the made-up home has something to lose", [before["matches"], before["stars"], before["notes"], len(before["files"])], [341, 49, 69, 344])

    def refused(name, words, **env):
        code, text = home.run(**{**port, **env})
        services = [line for line in home.said("systemctl") if "is-active" not in line]
        check(f"{name}: refused, nothing changed", [code, words in text, home.files() == outside[0], holds(old) == before, services, (home.home.parent / "old-service").exists()], [1, True, True, True, [], True])

    (home.home.parent / "wow-runs").touch()
    refused("WoW runs", "Close WoW first")
    (home.home.parent / "wow-runs").unlink()
    for state in ({"recording": "Nagrand"}, {"waiting": True}, {"saving": "2026-01-01_0001"}):
        Status.says = state
        refused(f"busy with {next(iter(state))}", "recording or saving a match")
    Status.says = {}
    refused("the service doesn't answer", "recording or saving a match", SLIDE_REPLAY_PORT=9)
    new.mkdir()
    refused("two data folders", "There are two data folders")
    new.rmdir()

    home.tool("cp", f'case "$1" in -a) {shutil.which("cp")} "$@"; exit 1;; esac; exec {shutil.which("cp")} "$@"')
    code, text = home.run(**port)
    check("no room for the backup: all as before, the old service runs again", [code, "nothing was moved" in text, home.files() == outside[0], holds(old) == before, (home.home.parent / "old-service").exists()], [1, True, True, True, True])
    home.tool("cp", f'exec {shutil.which("cp")} "$@"')

    code, text = home.run(**port)
    after, backups = holds(new), list(new.parent.glob("slide-replay-backup-*"))
    check("moved", [code, "Your 341 matches" in text], [0, True])
    check("as many matches, stars and notes as before", {key: after[key] for key in ("matches", "stars", "notes")}, {key: before[key] for key in ("matches", "stars", "notes")})
    check("every file is the same", after["files"] == before["files"])
    check("one backup with the same", [holds(folder) == before for folder in backups], [True])
    check("the old path leads to the new one", [old.is_symlink(), old.resolve() == new], [True, True])
    check("the old links are gone", [link for link in OLD_LINKS if os.path.lexists(home.home / link)], [])
    said = home.said("systemctl")
    check("the old service is off before the new one is on", [(home.home.parent / "old-service").exists(), said.index("--user disable kill-window") < said.index("--user enable --now slide-replay")], [False, True])
    addons = wow / "Interface/AddOns"
    check("the new addon took the place of the old one", sorted(path.name for path in addons.iterdir()), ["SlideReplay"])
    saved = [(wow / f"WTF/Account/{account}/SavedVariables/SlideReplay.lua").read_text() for account in ("ONE", "TWO")]
    check("what the addon saved came along", saved, ['\nSlideReplayDB = {\n"1700000000|Player-1-0A:1:2:3",\n}\nSlideReplayOptions = {\n["phone"] = true,\n["recording"] = false,\n}\n'] * 2)
    listed = [wow / f"WTF/Account/ONE/Realm/{character}/AddOns.txt" for character in ("Older", "Newer")]
    check("off stays off", [file.read_bytes() for file in listed], [f"Other: enabled\r\nSlideReplay: {entry}\r\n".encode() for entry in ("disabled", "enabled")])
    check("the last played character is still the last one", [int(file.stat().st_mtime) for file in listed], [1700000000, 1700000001])
    check("the videos stay where they are", (home.home / "Videos/WoW Arena/a match.mp4").read_text(), "video")

    (wow / "WTF/Account/ONE/SavedVariables/SlideReplay.lua").write_text("newer")
    then = {path: (path.read_bytes(), path.stat().st_mode) for path in home.home.rglob("*") if path.is_file()}
    code, text = home.run(**port)
    check("a second time changes nothing", [code, "matches" in text, {path: (path.read_bytes(), path.stat().st_mode) for path in home.home.rglob("*") if path.is_file()} == then], [0, False, True])

    home, _ = old_home(root, "elsewhere")
    old, real = home.home / ".local/share/kill-window", home.home / "big drive/data"
    real.parent.mkdir()
    old.rename(real)
    old.symlink_to(real)
    before = holds(real)
    code, _ = home.run(**port)
    check("data that is only linked stays where it is", [code, holds(real) == before, (home.home / ".local/share/slide-replay").resolve() == real, old.resolve() == real], [0, True, True, True])
    server.shutdown()


def packed(root):
    """The AppImage: a click puts it into the home folder, the service runs it from there, and a newer one takes its place."""
    image = root / "mounted"
    image.mkdir()
    for part in ("app", "addon"):
        shutil.copytree(REPO / part, image / part)
    for part in ("slide-replay", "slide-replay.service", "slide-replay.desktop", "share-picker.sh", "install.sh", "tools/AppRun"):
        shutil.copy(REPO / part, image)
    for folder in ("bin", "fallback"):
        (image / folder).mkdir()
    # The stand-in of the home folder, which never looks for WoW on the drives of this computer.
    (image / "bin/python3").write_text('#!/bin/sh\nexec "$HOME/../bin/python3" "$@"\n')
    (image / "bin/python3").chmod(0o755)
    home = Home(root, "packed")
    home.tool("notify-send", 'echo "$*" >> "$HOME/../alerts"')
    place, command = home.home / ".local/share/slide-replay-app", home.home / ".local/bin/slide-replay"
    # Whether the service answers yet is asked before the page opens.
    server = HTTPServer(("127.0.0.1", 0), BaseHTTPRequestHandler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    env = {"SLIDE_REPLAY_PORT": server.server_port}
    code, text = home.run(image / "AppRun", **env)
    check("AppImage: without WoW it is set up all the same", [code, "as soon as you start the game" in text], [0, True])
    check("AppImage: it lies in the home folder, and the command leads there", [command.resolve(), (place / "slide-replay").exists()], [place / "AppRun", True])
    check("AppImage: the service is on, and the page opens", ["--user enable --now slide-replay" in home.said("systemctl"), len(home.said("opened"))], [True, 1])
    wow = home.wow("Games")
    (place / "old").touch()
    code, text = home.run(image / "AppRun", **env)
    check("AppImage: a newer one takes its place", [code, (place / "old").exists(), sorted(file.name for file in place.parent.glob("slide-replay-app*"))], [0, False, ["slide-replay-app"]])
    check("AppImage: now WoW is known and has the addon", [home.run(command, "find")[1].strip(), (wow / "Interface/AddOns/SlideReplay/SlideReplay.toc").exists()], [str(wow), True])
    check("AppImage: the service starts anew", "--user restart slide-replay" in home.said("systemctl"))
    (home.tools / "systemctl").unlink()
    code, text = home.run(image / "AppRun", **env)
    check("AppImage: no systemd, one sentence", [code, text, len(home.said("alerts"))], [1, "It needs a Linux with systemd.\n", 1])
    server.shutdown()


def searches(root):
    """WoW on other drives, and the game that runs goes before what was found."""
    here, drive = app(), root / "drive"
    here.DATA, here.DRIVES = root / "nothing noted", [str(drive)]
    here.PREFIXES = [f"{drive}/{place}" for place in here.BESIDE]
    for place in ("Games", "battlenet/drive_c/Program Files (x86)", "Games/battlenet/drive_c/Program Files (x86)", "SteamLibrary/steamapps/compatdata/1/pfx/drive_c/Program Files (x86)"):
        wow = drive / place / "World of Warcraft/_retail_"
        wow.mkdir(parents=True)
        check(f"WoW on another drive: {place.partition('/drive_c')[0]}", here.find_wow(), wow)
        shutil.rmtree(drive)
    first, other = drive / "Games/World of Warcraft/_retail_", drive / "elsewhere/World of Warcraft/_retail_"
    for folder in (first, other):
        folder.mkdir(parents=True)

    class Over(Exception):
        pass

    def looks(running, busy=False):
        """Three looks at what runs: which folder the app used, if any."""
        used, looked = [], []

        def rest(_):
            looked.append(1)
            if len(looked) > 3:
                raise Over
        here.time = type("Clock", (), {"sleep": staticmethod(rest)})
        here.LOGS, here.running_wow, here.alert = first / "Logs", lambda: running, lambda *_: None
        here.use_wow = lambda path: used.append(path) or True

        def anew():
            raise Over
        here.begin_again = anew
        try:
            here.look_for_wow(type("Recorder", (), {"match": busy, "early": None, "saving": None}))
        except Over:
            return used
    check("the game that runs is where it was found: nothing happens", looks(first), [])
    check("no game runs: nothing happens", looks(None), [])
    check("another one runs: that is the one", looks(other), [str(other)])
    (other / here.NOT_THIS).touch()
    check("another one that is only for tests: left alone", looks(other), [])
    (other / here.NOT_THIS).unlink()
    check("another one runs during a match: not now", looks(other, busy=True), [])


def main(root):
    move(root)
    packed(root)
    searches(root)

    home = Home(root, "bare", tools=[])
    home.wow("Games")
    code, text = home.run()
    check("missing programs: named in one line", [code, text.splitlines()[0]], [1, "Missing: gpu-screen-recorder ffmpeg pgrep. Install that, then run this again."])
    check("missing programs: nothing was changed", [home.files(), home.said("systemctl")], [[], []])

    home = Home(root, "no-wow")
    code, text = home.run()
    check("no WoW: one sentence", [code, len(text.splitlines()), "was not found. Say where it is" in text], [1, 1, True])
    code, text = home.run(WOW=home.home / "elsewhere/_retail_")
    check("a wrong folder: said, not made", [code, "was not found in" in text, list(home.home.iterdir())], [1, True, []])

    home = Home(root, "found")
    wow = home.wow("Games/battlenet/drive_c/Program Files (x86)")
    code, text = home.run()
    check("WoW in a prefix is found", [code, f"with WoW in {wow}." in text], [0, True])
    check("the app knows it from then on", (home.home / ".local/share/slide-replay/wow").read_text(), f"{wow}\n")
    check("the addon is there", (wow / "Interface/AddOns/SlideReplay/SlideReplay.toc").exists())
    check("the links lead here", [Path(home.home, link).resolve() == REPO / target for link, target in (
        (".local/bin/slide-replay", "slide-replay"), (".config/systemd/user/slide-replay.service", "slide-replay.service"),
        (".local/share/applications/slide-replay.desktop", "slide-replay.desktop"))], [True] * 3)
    check("the service is on", "--user enable --now slide-replay" in home.said("systemctl"))
    check("what works less well is named", "deep-filter: keyboard and noise stay" in text)

    home = Home(root, "told")
    wow = home.wow("a folder with spaces")
    for file in ("SlideReplay/old.lua", "Other/Other.toc"):
        (wow / "Interface/AddOns" / file).parent.mkdir(parents=True)
        (wow / "Interface/AddOns" / file).touch()
    code, _ = home.run(WOW=wow.parent)
    check("the folder above _retail_ will do", [code, (home.home / ".local/share/slide-replay/wow").read_text()], [0, f"{wow}\n"])
    check("an old version of the addon is replaced, others stay", [(wow / "Interface/AddOns" / file).exists() for file in ("SlideReplay/old.lua", "Other/Other.toc")], [False, True])
    check("a second time works without WOW", home.run()[0], 0)
    toc = wow / "Interface/AddOns/SlideReplay/SlideReplay.toc"
    kept = []
    for version in ("99.0.1", "2.2.0", "0.8.1"):
        toc.write_text(f"## Version: {version}\n")
        home.run()
        kept.append(version in toc.read_text())
    check("a newer addon from CurseForge stays, an older one is replaced", kept, [True, False, False])

    home = Home(root, "hyprland")
    home.wow("Games")
    conf, hypr = home.home / ".config/hypr/xdph.conf", {"HYPRLAND_INSTANCE_SIGNATURE": "test"}
    code, text = home.run(**hypr)
    check("Hyprland: without a terminal nothing is asked or set", [code, conf.exists(), "will ask once" in text], [0, False, True])
    home.run(answer="n\n", **hypr)
    check("Hyprland: no means no", conf.exists(), False)
    home.run(answer="\n", **hypr)
    check("Hyprland: the picker is set", f"custom_picker_binary = {REPO}/share-picker.sh" in conf.read_text())
    before = conf.read_text()
    code, text = home.run(answer="\n", **hypr)
    check("Hyprland: once is enough", [conf.read_text() == before, "picker" in text], [True, False])
    conf.write_text("screencopy {\n    custom_picker_binary = ~/mine.sh\n}\n")
    (home.home / "mine.sh").write_text("#!/bin/sh\n")
    code, text = home.run(answer="\n", **hypr)
    check("Hyprland: a picker of your own stays", [code, "mine.sh" in conf.read_text(), "Your own picker" in text], [0, True, True])

    (home.home / "mine.sh").write_text("#!/bin/sh\nwanted=kill-window-pick\n")
    check("Hyprland: a picker with the old name is told apart", "Write slide-replay-pick there" in home.run(**hypr)[1])

    windows = "11[HC>]brave[HT>]Page[HE>]0[HA>]22[HC>]wow[HT>]World of Warcraft[HE>]0[HA>]"
    wanted = home.home / "slide-replay-pick"
    picker = {"XDG_RUNTIME_DIR": home.home, "XDPH_WINDOW_SHARING_LIST": windows}
    wanted.write_text("World of Warcraft")
    check("the picker answers with the window", [home.run(REPO / "share-picker.sh", **picker), wanted.exists()], [(0, "[SELECTION]/window:22\n"), False])
    check("every other question gets the usual picker", home.run(REPO / "share-picker.sh", **picker), (0, "asked\n"))
    wanted.write_text("Another window")
    check("no window, no recording", home.run(REPO / "share-picker.sh", **picker), (1, ""))

    page = "http://127.0.0.1:47810/slide-replay"
    home.run(sys.executable, REPO / "slide-replay", "open")
    check("opening it starts what was quit", home.said("systemctl")[-1:], ["--user start slide-replay"])
    home.tool("chromium", "exit 0")
    home.run(sys.executable, REPO / "slide-replay", "open")
    check("the page opens in a tab, or in a window of its own", [line.split(" --collect ")[1] for line in home.said("opened")],
          [f"xdg-open {page}", f"{home.tools}/chromium --profile-directory=Default --app={page}"])


if sys.argv[1:] == ["find"]:
    print(app().find_wow() or "")
else:
    with tempfile.TemporaryDirectory() as folder:
        main(Path(folder).resolve())
    sys.exit(failed)
