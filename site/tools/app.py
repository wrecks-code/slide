"""The pictures of Slide Replay: the clip with a running match in full screen, the parts of the other tabs, and the four for ../replay/README.md.
First ../replay/tools/made_up.py build <folder>, then ... serve <folder>. Afterwards tools/build.py. Takes a minute. Needs playwright, pillow, ffmpeg and Chrome."""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).parent.parent
APP, MATCH = "http://127.0.0.1:47850/slide-replay", "2026-12-26_22-13-25"
WIDE, HIGH = 1760, 990
FILM = (1600, 690)  # just as high as the video beside the map and the controls below it
START, FRAMES, RATE, STILL = 444.8, 356, 60, 447.8  # seconds of the recording that has the clip
FADE = 24  # frames in which the end turns into the start
MAP = (764, 764, 1156, 0)  # width, height, left, top out of 1920 x 828: all a phone shows
SEEK = """async t => { const v = document.querySelector('.film video'); v.muted = true; const there = new Promise(done => v.addEventListener('seeked', done, {once: true})); v.currentTime = t; await there;
    document.querySelector('.big').hidden = true; document.querySelector('[data-do="play"]').innerHTML = svg(ICONS.pause, 24);
    await new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done))); }"""
# tab: (address, its parts for the page: the card, how much of its height)
TABS = {
    "match": (f"#tab=matches&match={MATCH}", {}),
    "last": ("#tab=last", {"round": (".round-grid .round:nth-of-type(1)", 474)}),
    "progress": ("#tab=progress", {}),
    "gear": ("#tab=gear", {}),
    "narrow": ("#tab=progress", {"rating": ("Rating", 330), "mistakes": ("Mistakes", 342)}),  # so its words are large enough on the page
}
BOX = """wanted => { const b = (document.querySelector(wanted.startsWith('.') ? wanted : 'none') || [...document.querySelectorAll('.card')].find(c => c.querySelector('h2')?.textContent.trim().startsWith(wanted))).getBoundingClientRect();
    return [b.left, b.top, b.right, b.bottom]; }"""


def opened(play, where, scale, size=(WIDE, HIGH), lanes="1"):
    browser = play.chromium.launch(channel="chrome", args=["--mute-audio"])
    page = browser.new_page(viewport={"width": size[0], "height": size[1]}, device_scale_factor=scale)
    page.on("pageerror", lambda error: sys.exit(f"{where}: {error}"))
    page.add_init_script(f"localStorage.seen = localStorage.field = '1'; localStorage.timeline = '{lanes}'")
    page.goto(APP + where)
    page.wait_for_timeout(3500)
    if where == "#tab=gear":  # below the partners: what is worn, and the talents
        page.evaluate("document.querySelector('.doll').closest('.card').scrollIntoView(); document.querySelector('main:not([hidden])').scrollTop -= 16")
        page.wait_for_timeout(800)
    return browser, page


def tab(name):
    where, parts = TABS[name]
    with sync_playwright() as play, TemporaryDirectory() as folder:
        browser, page = opened(play, where, 3, (900, 1400) if name == "narrow" else (WIDE, HIGH))
        if name == "match":
            page.evaluate(SEEK, STILL)
        boxes = {key: (page.evaluate(BOX, card), high) for key, (card, high) in parts.items()}
        page.screenshot(path=folder + "/large.png")
        browser.close()
        large = Image.open(folder + "/large.png").convert("RGB")
    if name != "narrow":
        large.resize((1720, 968), Image.LANCZOS).save(ROOT / f"../replay/docs/{name}.webp", quality=84, method=6)
    for key, ((left, top, right, bottom), high) in boxes.items():
        part = large.crop([round(side * 3) for side in (left, top, right, min(bottom, top + high))])
        wide = min(part.width, 1500)
        part.resize((wide, round(part.height * wide / part.width)), Image.LANCZOS).save(ROOT / f"img/replay-{key}.webp", quality=88, method=6)


def film(job):
    folder, numbers = job
    with sync_playwright() as play:
        browser, page = opened(play, TABS["match"][0], 1.5, FILM, "")
        page.click('[data-do="full"]')
        page.wait_for_timeout(600)
        page.mouse.move(2, 2)
        for number in numbers:
            page.evaluate(SEEK, START + (number + 0.5) / RATE)
            page.screenshot(path=f"{folder}/{number:04}.jpg", type="jpeg", quality=95)
        browser.close()


if "tabs" in sys.argv:  # without the clip
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(tab, TABS))
    sys.exit()
with TemporaryDirectory() as folder, ThreadPoolExecutor(8) as pool:
    clip = pool.map(film, [(folder, range(first, min(first + 30, FRAMES))) for first in range(0, FRAMES, 30)])
    list(pool.map(tab, TABS))
    list(clip)
    still = Image.open(f"{folder}/{round((STILL - START) * RATE):04}.jpg")
    still.save(ROOT / "img/replay.webp", quality=84, method=6)
    still.crop([round(side * 1.25) for side in (MAP[2], MAP[3], MAP[2] + MAP[0], MAP[3] + MAP[1])]).save(ROOT / "img/replay-map.webp", quality=84, method=6)
    whole = f"[0]trim=start_frame={FADE},setpts=PTS-STARTPTS[a];[0]trim=end_frame={FADE},setpts=PTS-STARTPTS[b];[a][b]xfade=duration={FADE / RATE}:offset={(FRAMES - 2 * FADE) / RATE},scale=1920:-2:flags=lanczos"
    jobs = []
    for name, view in {"replay": "", "replay-map": ",crop=" + ":".join(map(str, MAP))}.items():
        for kind, out in {"webm": "-pix_fmt yuv420p10le -c:v libsvtav1 -crf 45 -preset 4 -g 360", "mp4": "-pix_fmt yuv420p -c:v libx264 -crf 28 -preset slower -movflags +faststart"}.items():
            jobs.append(subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-framerate", str(RATE), "-i", f"{folder}/%04d.jpg", "-filter_complex", whole + view, *out.split(), str(ROOT / f"img/{name}.{kind}")], env={**os.environ, "SVT_LOG": "1"}))
    if any(job.wait() for job in jobs):
        sys.exit("ffmpeg failed")
