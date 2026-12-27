"""The pictures of Slide Replay: every tab, its parts in double size, the clip with the running match, and those for ../replay/README.md.
First ../replay/tools/made_up.py build <folder>, then ... serve <folder>. Afterwards tools/build.py. Needs playwright, pillow, ffmpeg and Chrome."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).parent.parent
APP, MATCH = "http://127.0.0.1:47850/slide-replay", "2026-12-26_22-13-25"
WIDE, HIGH, FULL = 1760, 990, 2560 / 1760
START, LENGTH, RATE, STILL = 444.8, 6, 30, 447.8  # seconds of the recording that has the clip
PHONE = (417, 172, 1297, 804)  # out of 1920 x 1080, the middle of the window: video, map, rounds and players
SEEK = """async t => { const v = document.querySelector('.film video'); v.muted = true; const there = new Promise(done => v.onseeked = done); v.currentTime = t; await there;
    document.querySelector('.big').hidden = true; document.querySelector('[data-do="play"]').innerHTML = svg(ICONS.pause, 24);
    await new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done))); }"""
# tab: (address, its parts: the elements each one is made of). What has no card around it gets some room: BARE.
TABS = {
    "match": (f"#tab=matches&match={MATCH}", {"video": [".film"], "map": [".field"], "line": [".legs", ".seek"], "players": [".frames"], "review": [".digest"], "list": [".session:nth-of-type(2)"]}),
    "last": ("#tab=last", {"work": [".digest > div:nth-of-type(1)"], "keep": [".digest > div:nth-of-type(2)"], "among": [".digest > div:nth-of-type(3)"], "round": [".round-grid .round:nth-of-type(1)"]}),
    "progress": ("#tab=progress", {"rating": ["card:Rating"], "mistakes": ["card:Mistakes"], "sessions": ["card:Sessions"]}),
    "gear": ("#tab=gear", {"stats": [".doll .stats"], "slots": [".doll .slots"], "talents": [".variant:nth-of-type(2)"]}),
}
BARE = {"players", "line", "work", "keep", "among", "stats", "slots"}
MEASURE = """parts => Object.fromEntries(Object.entries(parts).map(([key, wanted]) => { const boxes = wanted.map(w => (w.startsWith('card:') ? [...document.querySelectorAll('.card')].find(c => c.querySelector('h2')?.textContent.trim().startsWith(w.slice(5)))
    : document.querySelector(w)).getBoundingClientRect()); return [key, [Math.min(...boxes.map(b => b.left)), Math.min(...boxes.map(b => b.top)), Math.max(...boxes.map(b => b.right)), Math.max(...boxes.map(b => b.bottom))]]; }))"""


def opened(play, where, scale):
    browser = play.chromium.launch(channel="chrome", args=["--mute-audio"])
    page = browser.new_page(viewport={"width": WIDE, "height": HIGH}, device_scale_factor=scale)
    page.on("pageerror", lambda error: sys.exit(f"{where}: {error}"))
    page.add_init_script("localStorage.seen = localStorage.field = localStorage.timeline = '1'")
    page.goto(APP + where)
    page.wait_for_timeout(3500)
    if where == "#tab=gear":  # below the partners: what is worn, and the talents
        page.evaluate("document.querySelector('.doll').closest('.card').scrollIntoView(); document.querySelector('main:not([hidden])').scrollTop -= 16")
        page.wait_for_timeout(800)
    return browser, page


def tab(name):
    where, parts = TABS[name]
    with sync_playwright() as play, TemporaryDirectory() as folder:
        browser, page = opened(play, where, FULL * 2)
        if name == "match":
            page.evaluate(SEEK, STILL)
        boxes = page.evaluate(MEASURE, parts)
        boxes |= {"tab " + to: box for to, box in zip(("last", "match", "progress", "gear"), page.evaluate("[...document.querySelectorAll('.tabs button')].map(b => { const r = b.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom]; })"))}
        page.screenshot(path=folder + "/large.png")
        browser.close()
        large = Image.open(folder + "/large.png").convert("RGB")
    large.resize((2560, 1440), Image.LANCZOS).save(ROOT / f"img/{name}.webp", quality=86, method=6)
    large.resize((1720, 968), Image.LANCZOS).save(ROOT / f"../replay/docs/{name}.webp", quality=84, method=6)
    for key, box in boxes.items():
        room = 10 if key in BARE else 0
        boxes[key] = box = [round(side * FULL) for side in (box[0] - room, box[1] - room, box[2] + room, min(box[3] + (0 if key == "line" else room), HIGH))]  # right below the line stand the buttons
        if not key.startswith("tab "):
            large.crop([side * 2 for side in box]).save(ROOT / f"img/{name}-{key}.webp", quality=86, method=6)
    if name == "match":
        large.crop([round(side * 5120 / 1920) for side in PHONE]).resize((1100, 790), Image.LANCZOS).save(ROOT / "img/match-phone.webp", quality=84, method=6)
    return name, boxes


def frames(job):
    folder, numbers = job
    with sync_playwright() as play:
        browser, page = opened(play, TABS["match"][0], 1920 / WIDE)
        for number in numbers:
            page.evaluate(SEEK, START + (number + 0.5) / RATE)
            page.screenshot(path=f"{folder}/{number:04}.png")
        browser.close()


with TemporaryDirectory() as folder, ThreadPoolExecutor(8) as pool:
    count, each = LENGTH * RATE, 30
    clip = pool.map(frames, [(folder, range(first, min(first + each, count))) for first in range(0, count, each)])
    measured = dict(pool.map(tab, TABS))
    list(clip)
    Image.open(f"{folder}/0000.png").convert("RGB").save(ROOT / "img/match-first.webp", quality=80, method=6)
    left, top, right, bottom = PHONE
    for name, view in {"match": "null", "match-phone": f"crop={right - left}:{bottom - top}:{left}:{top}"}.items():
        out = ["-vf", view, "-pix_fmt", "yuv420p"]
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(RATE), "-i", f"{folder}/%04d.png", *out, "-c:v", "libsvtav1", "-crf", "36", "-preset", "4", "-g", "300", str(ROOT / f"img/{name}.webm"),
            *out, "-c:v", "libx264", "-crf", "25", "-preset", "slow", "-movflags", "+faststart", str(ROOT / f"img/{name}.mp4")], check=True, env={**os.environ, "SVT_LOG": "1"})
(ROOT / "tools/app.json").write_text(json.dumps(measured, indent=1) + "\n")
