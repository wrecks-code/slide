#!/usr/bin/env python3
"""What only exists on Windows, tried on a real one: python tools\\test_windows.py <group> …

    recorder   slide-capture and ffmpeg record a stand-in for WoW: picture, colours, sound of each program, and both together
    system     what windows/system.py asks Windows for
    installed  the installer sets the app up, a match is recorded, a second one updates it, removing leaves the matches

The first two find slide-capture, ffmpeg and ffprobe in the PATH. SOUND=1 says that the computer has speakers and a microphone that hears
them, as with VB-CABLE on the machines of GitHub Actions."""
import array
import ctypes
import json
import math
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOUND = bool(os.environ.get("SOUND"))
checks = []


def check(name, found, wanted=True):
    good = wanted(found) if callable(wanted) else found == wanted
    checks.append(good)
    print("ok  " if good else "FAIL", name, "" if good and wanted is True else found, flush=True)


# ---- stand-ins

COLOURS = {"red": (255, 0, 0), "#00ff00": (0, 255, 0), "blue": (0, 0, 255), "#c08040": (192, 128, 64)}


def play(title, *what):
    """A program with a window and sound. `flash`: every second the middle lights up while it beeps. A number: it hums that high."""
    import tkinter
    import wave
    import winsound
    root = tkinter.Tk()
    root.title(title)
    root.geometry("800x450+40+40" if "flash" in what else "200x100+860+40")
    view = tkinter.Canvas(root, bg="black", highlightthickness=0)
    view.pack(fill="both", expand=True)
    for i, colour in enumerate(COLOURS):
        view.create_rectangle(i * 200, 0, i * 200 + 200, 100, fill=colour, width=0)
    middle = view.create_rectangle(0, 100, 800, 450, fill="black", width=0)
    root.update()

    def sound(tone, seconds):
        file = Path(tempfile.gettempdir()) / f"{title}-{os.getpid()}.wav"
        with wave.open(str(file), "wb") as out:
            out.setparams((2, 2, 48000, 0, "NONE", None))
            out.writeframes(array.array("h", [int(12000 * math.sin(2 * math.pi * tone * i / 48000)) for i in range(int(48000 * seconds)) for _ in range(2)]).tobytes())
        return str(file)
    if "flash" in what:
        beep = sound(1000, 0.2)

        def flash():
            view.itemconfig(middle, fill="white")
            root.update()
            if SOUND:
                winsound.PlaySound(beep, winsound.SND_FILENAME | winsound.SND_ASYNC)
            root.after(200, lambda: view.itemconfig(middle, fill="black"))
            root.after(1000, flash)
        flash()
    elif SOUND:
        winsound.PlaySound(sound(int(what[0]), 1), winsound.SND_FILENAME | winsound.SND_ASYNC | winsound.SND_LOOP)
    root.mainloop()


class StandIn:
    """This Python under the name of another program, so Windows and slide-capture take it for that."""
    def __init__(self, folder, name, title, *what):
        folder.mkdir(parents=True, exist_ok=True)
        self.file = folder / f"{name}.exe"
        if not self.file.exists():
            home = Path(sys.base_prefix)
            shutil.copy(home / "python.exe", self.file)
            for library in (*home.glob("python3*.dll"), *home.glob("vcruntime*.dll")):
                shutil.copy(library, folder)
        self.process = subprocess.Popen([self.file, __file__, "play", title, *what], env={**os.environ, "PYTHONHOME": sys.base_prefix}, creationflags=0x08000000)
        # The first one takes its time on a computer that has just started.
        window = ctypes.windll.user32
        until(f"{title} has a window", lambda: window.IsWindowVisible(window.FindWindowW(None, ctypes.c_wchar_p(title))), 60)

    def end(self):
        self.process.kill()
        self.process.wait()


def game(folder):
    found = StandIn(folder / "World of Warcraft/_retail_", "Wow", "World of Warcraft", "flash")
    time.sleep(2)
    return found


# ---- looking at a video

def ffmpeg(*asked):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-v", "error", *asked], capture_output=True)
    if said.returncode:
        raise RuntimeError(said.stderr.decode(errors="replace"))
    return said.stdout


def streams(file):
    said = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,width,height,channels,color_space,color_range:format=duration", "-of", "json", str(file)], capture_output=True, text=True)
    return json.loads(said.stdout or "{}")


def light(file, where="iw/2:ih/4:iw/4:ih/2"):
    """How bright each picture is in its lower middle, from 0 to 255."""
    return list(ffmpeg("-i", str(file), "-map", "0:v", "-vf", f"crop={where},scale=1:1:flags=area,format=gray", "-fps_mode", "passthrough", "-f", "rawvideo", "-"))


def colours(file, at="1"):
    """The middle of each of the four fields at the top, as red, green and blue."""
    raw = ffmpeg("-ss", at, "-i", str(file), "-map", "0:v", "-frames:v", "1", "-vf", "scale=80:45:flags=area:in_color_matrix=bt709:in_range=tv,format=rgb24", "-f", "rawvideo", "-")
    return [tuple(raw[(7 * 80 + x) * 3:(7 * 80 + x) * 3 + 3]) for x in (10, 30, 50, 70)]


def heard(file, track):
    return array.array("h", ffmpeg("-i", str(file), "-map", f"0:a:{track}", "-ac", "1", "-ar", "8000", "-f", "s16le", "-"))


def loud(samples, tone):
    """How loud a tone gets in it, from 0 to about 1."""
    turn = [(math.cos(2 * math.pi * tone * i / 8000), math.sin(2 * math.pi * tone * i / 8000)) for i in range(800)]
    parts = [samples[at:at + 800] for at in range(0, len(samples) - 800, 800)]
    return max((math.hypot(*(sum(value * wave[side] for value, wave in zip(part, turn)) for side in (0, 1))) / 400 / 12000 for part in parts), default=0)


def begins(values, level, apart):
    """Where values go above a level, after being below for a while. What is up from the first one on began before."""
    found, before = [], -apart
    for i, value in enumerate(values):
        if abs(value) > level:
            if i and i - before >= apart:
                found.append(i)
            before = i
    return found


# ---- the groups

def recorder(root):
    sys.path.insert(0, str(HERE.parent / "windows"))
    import system
    listed = subprocess.run([system.RECORDER, "list"], capture_output=True, encoding="utf-8")
    print(listed.stdout, listed.stderr)
    check("list says what there is", set(json.loads(listed.stdout)), {"microphones", "usual", "playing", "borderless"})
    if SOUND:
        check("there is a microphone", len(system.devices()["microphones"]), lambda n: n > 0)
    began = time.monotonic()
    print("encoder:", system.encoder(), f"after {time.monotonic() - began:.1f} s")

    wanted = {"area": "window", "fps": 60, "height": 0}

    def record(name, seconds, sources=system.SOURCES, meanwhile=lambda recording: None, **change):
        file = root / f"{name}.mkv"
        stamp, clock, before = Path(f"{file}.ts"), time.time(), time.monotonic()
        recording = system.Recorder(file, stamp, {**wanted, **change}, sources, 8000)
        while not stamp.exists() and recording.poll() is None and time.monotonic() < before + 20:
            time.sleep(0.01)
        ready = time.monotonic() - before
        if not stamp.exists():
            check(f"{name}: it starts", recording.wait(20))
            return file, None
        while not (said := stamp.read_text()):
            time.sleep(0.01)
        start = int(said.split()[-1]) / 1e6
        time.sleep(seconds / 2)
        meanwhile(recording)
        time.sleep(seconds / 2)
        end, before = time.time(), time.monotonic()
        recording.send_signal(signal.SIGINT)
        code = recording.wait(20)
        print(f"-- {name}: ready after {ready:.2f} s, ended after {time.monotonic() - before:.2f} s, {file.stat().st_size / 1e6:.1f} MB")
        check(f"{name}: it ends well", code, 0)
        check(f"{name}: it starts at once", ready, lambda s: s < 2.5)
        check(f"{name}: the time of the first picture is right", start - clock, lambda s: 0 < s < 2.5)
        about = streams(file)
        check(f"{name}: picture and tracks", [s["codec_name"] for s in about["streams"]], ["h264", *["flac"] * len(sources)])
        check(f"{name}: as long as it ran", float(about["format"]["duration"]) - (end - start), lambda s: -0.2 < s < 0.4)
        return file, about["streams"][0]

    def shows(name, file, meanwhile=False, screen=False):
        # On a whole screen the window of the stand-in is at the top left, however big the screen is.
        pictures = light(file, "300:100:300:330") if screen else light(file)
        flashes = begins(pictures, 128, 20)
        gaps = [b - a for a, b in zip(flashes, flashes[1:])]
        check(f"{name}: a flash every second", gaps, lambda gaps: len(gaps) >= 2 and (meanwhile or all(54 <= gap <= 78 for gap in gaps)))
        return pictures, flashes

    def right(name, file, at="1"):
        off = [max(abs(a - b) for a, b in zip(seen, meant)) for seen, meant in zip(colours(file, at), COLOURS.values())]
        check(f"{name}: the colours are right", (off, colours(file, at)), lambda found: max(found[0]) <= 12)

    playing = game(root)
    chat = StandIn(root / "chat", "Discord", "Discord", "440")
    other = StandIn(root / "other", "Radio", "Radio", "660")
    time.sleep(1.5)
    try:
        if SOUND:
            check("programs with sound", sorted(system.devices()["playing"]), lambda names: {"Discord", "Radio"} <= set(names) and "Wow" not in names)
        yellow = []

        def border(_):
            raw = ffmpeg("-f", "gdigrab", "-i", "desktop", "-frames:v", "1", "-vf", "format=rgb24", "-f", "rawvideo", "-")
            yellow.append(sum(r > 200 and g > 170 and b < 90 for r, g, b in zip(raw[::3], raw[1::3], raw[2::3])))
        file, picture = record("window", 6, meanwhile=border)
        if json.loads(listed.stdout)["borderless"]:
            check("window: no yellow border around it", yellow, lambda count: count[0] < 1000)
        else:
            print("    Windows doesn't allow it without a yellow border here:", yellow)
        if picture:
            print("   ", picture)
            check("window: colours are marked for players", (picture.get("color_space"), picture.get("color_range")), ("bt709", "tv"))
            pictures, flashes = shows("window", file)
            right("window", file)
            samples = [heard(file, track) for track in range(3)]
            if SOUND:
                there = {name: [round(loud(track, tone), 3) for tone in (440, 660, 1000)] for name, track in zip(system.SOURCES, samples)}
                print("    how loud 440 (voice chat), 660 (another program) and 1000 (game) are:", there)
                check("window: only the game on its track", there["Game"], lambda t: t[2] > 0.5 and max(t[:2]) < 0.03)
                check("window: only the voice chat on its track", there["Discord"], lambda t: t[0] > 0.5 and max(t[1:]) < 0.03)
                check("window: the microphone hears the room", there["Mic"], lambda t: min(t) > 0.5)
                beeps = [i / 8000 for i in begins(samples[0], 2000, 4000)]
                apart = [round(min((beep - flash / 60 for beep in beeps), key=abs), 3) for flash in flashes]
                check("window: sound and picture together", apart, lambda apart: beeps and max(map(abs, apart)) < 0.12)
                gaps = [round(b - a, 3) for a, b in zip(beeps, beeps[1:])]
                print("    from beep to beep:", gaps)
            else:
                check("window: silent tracks without a sound card", [max(map(abs, track), default=None) for track in samples], [0, 0, 0])
        file, picture = record("game only at 30", 3, {"Game": system.SOURCES["Game"]}, fps=30, height=240)
        if picture:
            check("a smaller picture", picture["height"], 240)
        file, picture = record("screen", 4, area="screen")
        if picture:
            shows("screen", file, screen=True)
        os.environ["SLIDE_CAPTURE_DUPLICATE"] = "1"
        file, picture = record("screen as on Windows 10", 4, area="screen")
        if picture:
            shows("screen as on Windows 10", file, screen=True)
        del os.environ["SLIDE_CAPTURE_DUPLICATE"]

        # The game closes in the middle and comes back.
        def again(_):
            nonlocal playing
            playing.end()
            time.sleep(1.5)
            playing = game(root)
        file, picture = record("the game starts anew", 6, meanwhile=again)
        if picture:
            pictures, flashes = shows("the game starts anew", file, meanwhile=True)
            check("the game starts anew: seen again after that", flashes[-1] / len(pictures), lambda part: part > 0.8)

        def broken(recording):
            subprocess.run(["taskkill", "/f", "/im", "ffmpeg.exe"], capture_output=True)
            check("without ffmpeg it ends by itself, and not well", recording.wait(10), lambda code: code != 0)
        file = root / "broken.mkv"
        recording = system.Recorder(file, Path(f"{file}.ts"), wanted, system.SOURCES, 8000)
        time.sleep(3)
        broken(recording)

        # Whoever kills it loses nothing: ffmpeg finishes the file.
        file = root / "killed.mkv"
        recording = system.Recorder(file, Path(f"{file}.ts"), wanted, system.SOURCES, 8000)
        time.sleep(4)
        recording.kill()
        recording.wait()
        system.wait_until_written(file)
        check("killed: the video is whole", float(streams(file)["format"].get("duration", 0)), lambda s: s > 1.5)
    finally:
        for one in (playing, chat, other):
            one.end()
    recording = system.Recorder(root / "nothing.mkv", root / "nothing.ts", wanted, system.SOURCES, 8000)
    check("without the game it says so", recording.wait(10), 1)


def screenshot(root, name):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "gdigrab", "-i", "desktop", "-frames:v", "1", str(root / f"{name}.png")], capture_output=True)


def until(what, test, seconds=30):
    end = time.monotonic() + seconds
    while not (found := test()):
        if time.monotonic() > end:
            raise TimeoutError(f"{what}: not within {seconds} seconds")
        time.sleep(0.1)
    return found


def system(root):
    sys.path.insert(0, str(HERE.parent / "windows"))
    import winreg

    import system as asked
    check("the folder for videos", asked.VIDEOS, Path.home() / "Videos/WoW Arena")
    check("its data is where programs keep it", asked.DATA, Path(os.environ["LOCALAPPDATA"], "slide-replay"))

    # The game: written down by Blizzard's launcher, running, and its connections.
    check("no game runs yet", [asked.wow_running(), asked.running_wow()], [False, None])
    folder = root / "Some where/World of Warcraft/_retail_"
    classic = folder.parent / "_classic_"
    classic.mkdir(parents=True)
    folder.mkdir()
    with winreg.CreateKeyEx(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Blizzard Entertainment\World of Warcraft", 0, winreg.KEY_READ | winreg.KEY_WRITE | winreg.KEY_WOW64_32KEY) as key:
        try:
            real = winreg.QueryValueEx(key, "InstallPath")[0]
        except OSError:
            real = None
        winreg.SetValueEx(key, "InstallPath", 0, winreg.REG_SZ, f"{classic}\\")
        try:
            check("found through the registry, also if it names another edition", folder in asked.wow_folders())
        finally:
            if real is None:
                winreg.DeleteValue(key, "InstallPath")
            else:
                winreg.SetValueEx(key, "InstallPath", 0, winreg.REG_SZ, real)
    playing = StandIn(folder, "Wow", "World of Warcraft", "flash")
    check("it runs, and where", [until("the game runs", asked.wow_running), asked.running_wow()], [True, folder])
    playing.end()
    check("and is over", asked.wow_running(), False)
    before = asked.game_servers()
    with socket.create_server(("127.0.0.1", 3724)) as server, socket.create_connection(("127.0.0.1", 3724)):
        theirs = server.accept()
        check("a new connection to a game server is seen", len(asked.game_servers() - before), 1)
        theirs[0].close()

    # Files others still hold.
    counter = root / "counter"
    counter.write_text("0")
    code = (f"import sys; sys.path.insert(0, {str(HERE.parent / 'windows')!r}); import system; from pathlib import Path; f = Path({str(counter)!r})\n"
            "for _ in range(50):\n    with system.locked(f.with_name('lock')): f.write_text(str(int(f.read_text()) + 1))")
    for one in [subprocess.Popen([sys.executable, "-c", code]) for _ in range(4)]:
        one.wait()
    check("four at once count right with a lock", counter.read_text(), "200")
    code = f"import sys; sys.path.insert(0, {str(HERE.parent / 'windows')!r}); import system; from pathlib import Path; sys.exit(system.alone(Path({str(root / 'alone')!r})))"
    check("only one can be alone", [asked.alone(root / "alone"), subprocess.run([sys.executable, "-c", code]).returncode], [True, 0])
    new = root / "new"
    new.write_text("new")
    with counter.open() as held:
        threading.Timer(0.5, held.close).start()
        new.replace(counter)
    check("a file somebody reads is replaced as soon as they are done", counter.read_text(), "new")
    video = root / "Müller's video, 2v2.mp4"
    video.write_bytes(b"a" * 100000)
    binned = lambda: [file for file in Path(f"{video.drive}/$Recycle.Bin").glob("S-1-5-*/$I*.mp4") if video.name in file.read_bytes().decode("utf-16-le", errors="replace")]
    before = len(binned())
    with asked.shared(video) as handle:
        handle.read(10)
        asked.trash(video)
    check("a video that plays can go to the Recycle Bin", video.exists(), False)
    check("and is there", len(binned()) - before, 1)
    try:
        asked.trash(root / "nothing.mp4")
        check("what isn't there is an error", False)
    except OSError as error:
        print("ok   what isn't there is an error:", error)

    check("the code to scan is a picture", asked.picture_to_scan("https://example.com/#ABCDE23456@ppng.io")[:4], "<svg")
    check("a browser with windows of its own", asked.browser(), lambda path: path and Path(path).exists())

    import ssl
    check("sites are trusted that Windows never met", len(ssl._create_default_https_context().get_ca_certs()), lambda count: count > 100)

    # The window for a folder, answered as somebody would: the folder it shows, and later nothing.
    def answered(button):
        found = []
        asking = threading.Thread(target=lambda: found.append(asked.pick_folder("Folder for old videos")), daemon=True)
        asking.start()
        window = until("the window for a folder", lambda: asked.user32.FindWindowW("#32770", "Folder for old videos"))
        time.sleep(1)
        screenshot(root, f"folder-{button}")
        asked.user32.PostMessageW(window, 0x111, button, 0)
        asking.join(10)
        return found
    check("a folder is chosen", answered(1), lambda found: found and found[0] and found[0].is_dir())
    check("or none", answered(2), [None])

    # The icon beside the clock.
    clicked, said = threading.Event(), {"text": "Ready to record", "recording": False}

    def icon():
        try:
            asked.Tray("Slide Replay", lambda: (said["text"], said["recording"]), [
                ("Open Slide Replay", clicked.set), (None, None), ({False: "Quit", True: "Quit and end this recording"}, clicked.set)], clicked.set).run()
        except Exception:
            traceback.print_exc()
    threading.Thread(target=icon, daemon=True).start()
    until("the icon is there", lambda: asked.Tray.now and asked.Tray.now.there)
    check("it has its pictures", [bool(picture) for picture in (*asked.Tray.now.pictures.values(), asked.Tray.now.big)], [True] * 3)
    asked.tell("Slide Replay found WoW", "Restart WoW once, so it finds the addon that starts the recordings.")
    until("the message is out", asked.Tray.waiting.empty)
    time.sleep(1.5)
    screenshot(root, "message")
    asked.user32.PostMessageW(asked.Tray.now.window, asked.CLICKED, 0, 0x202)
    check("a click opens the app", clicked.wait(5))
    asked.user32.PostMessageW(asked.Tray.now.window, asked.CLICKED, 0, 0x205)
    until("the menu is open", lambda: asked.user32.FindWindowW("#32768", None))
    time.sleep(0.5)
    screenshot(root, "menu")
    clicked.clear()
    for press in (0x28, 0x28, 0x0D):
        # Straight to the menu: without a click by a real mouse Windows gives real keys to another window.
        asked.user32.PostMessageW(asked.Tray.now.window, 0x100, press, 0)
        time.sleep(0.1)
    check("its first entry too", clicked.wait(5))
    said.update(text="Recording Nagrand", recording=True)
    until("it shows that a match is recorded", lambda: asked.Tray.now.recording)


def installed(root):
    import winreg
    from urllib.request import Request, urlopen

    import test_recorder
    setup, page = Path(os.environ["SETUP"]).resolve(), "http://127.0.0.1:47810"
    home = Path(os.environ["LOCALAPPDATA"])
    app, data, videos = home / "Programs/Slide Replay", home / "slide-replay", Path.home() / "Videos/WoW Arena"
    retail = Path(Path(sys.base_prefix).anchor, "Games/World of Warcraft/_retail_")
    (retail / "Interface/AddOns").mkdir(parents=True)
    (retail / "Logs").mkdir()

    def ask(path, body=None):
        with urlopen(Request(f"{page}/api/{path}", None if body is None else json.dumps(body).encode(), {"X-Arena": "1"}), timeout=60) as answer:
            return json.load(answer)

    def status():
        try:
            return ask("status")
        except OSError:
            return None

    def service():
        """The processes that answer at our address."""
        said = subprocess.run(["netstat", "-ano", "-p", "TCP"], capture_output=True, text=True).stdout
        return {line.split()[-1] for line in said.splitlines() if "127.0.0.1:47810" in line and "LISTENING" in line}

    def run(name):
        log = root / f"{name}.txt"
        code = subprocess.run([setup, "/VERYSILENT", "/SUPPRESSMSGBOXES", f"/LOG={log}"], timeout=300).returncode
        return code, log.read_text(errors="replace")

    began = time.monotonic()
    check("it installs without a question", run("setup")[0], 0)
    print(f"    after {time.monotonic() - began:.0f} s")
    until("the service answers", status)
    screenshot(root, "installed")
    first = service()
    check("one service answers", len(first), 1)
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Run") as key:
        check("it starts with Windows", winreg.QueryValueEx(key, "Slide Replay")[0], f'"{app / "Slide Replay.exe"}"')
    check("it is in the start menu", Path(os.environ["APPDATA"], "Microsoft/Windows/Start Menu/Programs/Slide Replay.lnk").exists())
    check("WoW was found and has the addon", [(data / "wow").read_text().strip(), (retail / "Interface/AddOns/SlideReplay/SlideReplay.toc").exists()], [str(retail), True])
    with urlopen(f"{page}/slide-replay") as answer:
        check("the page is there", b"<title>Slide Replay" in answer.read())
    check("nothing is wrong", ask("status")["problem"], None)
    if (app / "app/version").exists():
        check("it knows its version", bool(until("it looked for a newer one", lambda: status()["release"])))
    print("    settings:", {name: ask("settings")[name] for name in ("areas", "area", "microphones", "chats")})
    check("the picture for a phone", "<svg" in json.dumps(ask("pair", {})))
    ask("pair/stop", {})
    subprocess.run([app / "Slide Replay.exe"], timeout=60)
    check("a second start doesn't bring a second service", service(), first)
    said = subprocess.run([app / "slide-replay.cmd", "find"], capture_output=True, text=True).stdout.strip()
    check("the command for the terminal", said, str(retail))
    check("it can look for alts", subprocess.run([app / "Slide Replay.exe", "index"], timeout=60).returncode, 0)
    ask("settings", {**ask("settings"), "discord": True})

    # A real match: the log is written like WoW writes it, the recorder records the window of the stand-in.
    playing = StandIn(retail, "Wow", "World of Warcraft", "flash")
    chat = StandIn(root / "chat", "Discord", "Discord", "440")
    time.sleep(2)
    done = ask("test", {})
    check("a test recording", done["problem"], None)
    print("    loudest moments:", done["levels"])
    log = retail / "Logs/WoWCombatLog-010226_120000.txt"
    gates = int(time.time()) + 3
    begins_, ends_ = test_recorder.match(gates)
    log.write_text(begins_)
    until("it records", lambda: status()["recording"], 15)
    code, said = run("while recording")
    check("no update during a match", [code != 0, "A match is being recorded" in said, service()], [True, True, first])
    subprocess.run([app / "unins000.exe", "/VERYSILENT", "/SUPPRESSMSGBOXES"], timeout=120)
    time.sleep(3)
    check("nor is it removed", [(app / "Slide Replay.exe").exists(), (app / "bin/ffmpeg.exe").exists(), service()], [True, True, first])
    time.sleep(max(0, gates + 36 - time.time()))
    with log.open("a") as handle:
        handle.write(ends_)
    match = until("the match has its video", lambda: next((match for match in ask("matches")["matches"] if match.get("video")), None), 90)
    video = videos / match["video"]
    about = streams(video)
    # The chapters are a track too.
    check("a video with every track", [s["codec_name"] for s in about["streams"]], ["h264", *["aac"] * 4, "bin_data"])
    check("as long as the match", float(about["format"]["duration"]), lambda seconds: 34 < seconds < 46)
    flashes = begins(light(video), 128, 20)
    check("it shows the game", len(flashes), lambda count: 30 < count < 48)
    if SOUND:
        beeps = [i / 8000 for i in begins(heard(video, 1), 1500, 4000)]
        apart = [round(min((beep - flash / 60 for beep in beeps), key=abs), 3) for flash in flashes[1:-1]]
        check("sound and picture together to the end", apart, lambda apart: beeps and max(map(abs, apart)) < 0.15)
    until("the recording is gone", lambda: not list((videos / ".recording").glob("*")))
    playing.end()
    chat.end()

    # Somebody holds a library of it, as a browser did that the app had opened.
    held = ctypes.WinDLL(str(app / "bin/vcruntime140.dll"))
    code, _ = run("update")
    ctypes.WinDLL("kernel32").FreeLibrary(ctypes.c_void_p(held._handle))
    until("the service answers again", status)
    check("the same file once more updates it", [code, len(service()), service() != first], [0, 1, True])
    check("the match is still there", [found["id"] for found in ask("matches")["matches"]], [match["id"]])
    screenshot(root, "updated")
    check("Explorer shows the video", ask(f"show/{match['id']}", {})["id"], match["id"])
    check("the video can go to the Recycle Bin", [ask(f"trash/{match['id']}", {})["video"], video.exists()], [None, False])

    log = (data / "log.txt").read_text(encoding="utf-8")
    check("no error in the log", "Traceback" in log, False)
    check("nobody writes over somebody else in it", log.count("Slide Replay starts, on Windows"), 3)
    # Damaged, as by a virus scanner: another setup repairs it instead of asking parts that are gone.
    subprocess.run([app / "Slide Replay.exe", "quit"], timeout=60)
    until("the service has ended", lambda: not service())
    next((app / "python").glob("python3??.dll")).unlink()
    code, _ = run("repair")
    until("the service answers after the repair", status)
    check("a damaged one can be repaired", [code, len(service())], [0, 1])

    # One that doesn't answer where it is asked, as while it starts. It held files, and they stayed behind.
    deaf = subprocess.Popen([app / "Slide Replay.exe"], env={**os.environ, "SLIDE_REPLAY_PORT": "47999", "SLIDE_REPLAY_DATA": str(root / "deaf"), "SLIDE_REPLAY_VIDEOS": str(root / "deaf")})
    time.sleep(3)
    subprocess.run([app / "unins000.exe", "/VERYSILENT", "/SUPPRESSMSGBOXES"], timeout=120)
    check("every process of it is ended", deaf.wait(20), 0)
    until("the service is gone", lambda: not service())
    until("the program is gone", lambda: not (app / "Slide Replay.exe").exists())
    time.sleep(2)
    check("nothing is left of the program", [str(file) for file in app.rglob("*")][:9], [])
    check("nor of the addon", (retail / "Interface/AddOns/SlideReplay").exists(), False)
    check("the matches stay", len(list((data / "matches").glob("*.json"))), 1)
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Run") as key:
        names = [winreg.EnumValue(key, i)[0] for i in range(winreg.QueryInfoKey(key)[1])]
    check("it doesn't start with Windows any more", "Slide Replay" in names, False)


def main():
    if os.name != "nt":
        return print("ok only on Windows")
    groups = {"recorder": recorder, "system": system, "installed": installed}
    kept = Path(os.environ["KEEP"]) if os.environ.get("KEEP") else None
    for name in sys.argv[1:] or groups:
        root = Path(tempfile.mkdtemp(prefix=f"slide-{name}-"))
        try:
            groups[name](root)
        except Exception:
            traceback.print_exc()
            check(f"{name}: it runs to its end", False)
            screenshot(root, f"{name} failed")
        log = Path(os.environ["LOCALAPPDATA"], "slide-replay/log.txt")
        if name == "installed" and log.exists():
            print(log.read_text(encoding="utf-8", errors="replace")[-8000:])
        if kept:
            kept.mkdir(parents=True, exist_ok=True)
            for file in (*root.glob("*.mkv"), *root.glob("*.txt"), *root.glob("*.png")):
                shutil.copy(file, kept)
        shutil.rmtree(root, ignore_errors=True)
    print(f"{sum(checks)} of {len(checks)} checks passed")
    sys.exit(not checks or not all(checks))


if __name__ == "__main__":
    if sys.argv[1:2] == ["play"]:
        play(*sys.argv[2:])
    else:
        main()
