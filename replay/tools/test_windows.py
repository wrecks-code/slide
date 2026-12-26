#!/usr/bin/env python3
"""What only exists on Windows, tried on a real one: python tools\\test_windows.py <group> …

    recorder   slide-capture and ffmpeg record a stand-in for WoW: picture, colours, sound of each program, and both together
    system     what windows/system.py asks Windows for
    installed  the installer sets the app up, a match is recorded, a second one updates it, removing leaves the matches

The first two find slide-capture, ffmpeg and ffprobe in the PATH. SOUND=1 says that the computer has speakers and a microphone that hears
them, as with VB-CABLE on the machines of GitHub Actions."""
import array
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

COLOURS = {"red": (255, 0, 0), "green": (0, 255, 0), "blue": (0, 0, 255), "#c08040": (192, 128, 64)}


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


def light(file):
    """How bright each picture is in its lower middle, from 0 to 255."""
    return list(ffmpeg("-i", str(file), "-map", "0:v", "-vf", "crop=iw/2:ih/4:iw/4:ih/2,scale=1:1:flags=area,format=gray", "-fps_mode", "passthrough", "-f", "rawvideo", "-"))


def colours(file, at="1"):
    """The middle of each of the four fields at the top, as red, green and blue."""
    raw = ffmpeg("-ss", at, "-i", str(file), "-map", "0:v", "-frames:v", "1", "-vf", "scale=80:45:flags=area:in_color_matrix=bt709:in_range=tv,format=rgb24", "-f", "rawvideo", "-")
    return [tuple(raw[(7 * 80 + x) * 3:(7 * 80 + x) * 3 + 3]) for x in (10, 30, 50, 70)]


def heard(file, track):
    return array.array("h", ffmpeg("-i", str(file), "-map", f"0:a:{track}", "-ac", "1", "-ar", "8000", "-f", "s16le", "-"))


def loud(samples, tone):
    """How much of a tone is in it, from 0 to about 1."""
    turn = [0.0, 0.0]
    for i, value in enumerate(samples):
        turn[0] += value * math.cos(2 * math.pi * tone * i / 8000)
        turn[1] += value * math.sin(2 * math.pi * tone * i / 8000)
    return math.hypot(*turn) * 2 / max(len(samples), 1) / 12000


def begins(values, level, apart):
    """Where values go above a level, after being below for a while."""
    found, before = [], -apart
    for i, value in enumerate(values):
        if abs(value) > level:
            if i - before >= apart:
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

    def shows(name, file, meanwhile=False):
        pictures = light(file)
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
        file, picture = record("window", 6)
        if picture:
            print("   ", picture)
            check("window: colours are marked for players", (picture.get("color_space"), picture.get("color_range")), ("bt709", "tv"))
            pictures, flashes = shows("window", file)
            right("window", file)
            samples = [heard(file, track) for track in range(3)]
            if SOUND:
                there = {name: [round(loud(track, tone), 3) for tone in (440, 660, 1000)] for name, track in zip(system.SOURCES, samples)}
                print("    how loud 440 (voice chat), 660 (another program) and 1000 (game) are:", there)
                check("window: only the game on its track", there["Game"], lambda t: t[2] > 0.05 and max(t[:2]) < 0.005)
                check("window: only the voice chat on its track", there["Discord"], lambda t: t[0] > 0.3 and max(t[1:]) < 0.005)
                check("window: the microphone hears the room", there["Mic"], lambda t: min(t) > 0.02)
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
            shows("screen", file)
        os.environ["SLIDE_CAPTURE_DUPLICATE"] = "1"
        file, picture = record("screen as on Windows 10", 4, area="screen")
        if picture:
            shows("screen as on Windows 10", file)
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


def main():
    groups = {"recorder": recorder}
    kept = Path(os.environ["KEEP"]) if os.environ.get("KEEP") else None
    for name in sys.argv[1:] or groups:
        root = Path(tempfile.mkdtemp(prefix=f"slide-{name}-"))
        try:
            groups[name](root)
        except Exception:
            traceback.print_exc()
            check(f"{name}: it runs to its end", False)
        if kept:
            kept.mkdir(parents=True, exist_ok=True)
            for file in (*root.glob("*.mkv"), *root.glob("*.txt")):
                shutil.copy(file, kept)
    print(f"{sum(checks)} of {len(checks)} checks passed")
    sys.exit(not checks or not all(checks))


if __name__ == "__main__":
    if sys.argv[1:2] == ["play"]:
        play(*sys.argv[2:])
    else:
        main()
