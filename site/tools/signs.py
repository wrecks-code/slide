"""The signs of a fight for the README of the addon, ../ui/docs/sign-*.webp, drawn by the addon itself in its simulator, with the icons Slide Replay has.
All but sign-control.webp, and never your own interrupt beside a cast: it is off at first."""
import os, re, subprocess, tempfile
from io import BytesIO
from pathlib import Path
from urllib.request import Request, urlopen
from PIL import Image, ImageFilter
from places import addon, data, folder

ROOT = Path(__file__).parent.parent
ADDON = addon()
# the pictures of the specs, for when the app hasn't fetched them yet
SPECS = {"spec_62": "spell_holy_magicalsentry", "spec_257": "spell_holy_guardianspirit", "spec_264": "spell_nature_magicimmunity"}
# where each stands, in pixels of a screen 2560 wide: middle of its icon and bar
NAMES = {"locked": (1835, 450), "immune": (635, 1020), "target": (1835, 1020)}
WIDE, HIGH = 502, 160
LOCK = "M18 8h-1V6c0-2.76-2.24-5-5-5S7 3.24 7 6v2H6c-1.1 0-2 .9-2 2v10c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V10c0-1.1-.9-2-2-2zM9 6c0-1.66 1.34-3 3-3s3 1.34 3 3v2H9V6z" # Material Symbols


def icon(name):
    file = data() / f"icons/{name}.jpg"
    if name in SPECS and not file.exists():
        with urlopen(Request(f"https://wow.zamimg.com/images/wow/icons/large/{SPECS[name]}.jpg", headers={"User-Agent": "Mozilla/5.0"}), timeout=20) as answer:
            file = BytesIO(answer.read())
    return Image.open(file).convert("RGB")


with tempfile.TemporaryDirectory() as work:
    work = Path(work)
    Image.open(folder() / "signs.tga").save(work / "signs.png")
    subprocess.run(["luajit", "tools/sim.lua", folder().name, ROOT / "tools/signs.lua"], cwd=ADDON, env={**os.environ, "SHOTS": f"{work}/"}, check=True, stdout=subprocess.DEVNULL)
    drawing = (work / "signs.svg").read_text()
    for number, name in enumerate((work / "icons.txt").read_text().split(), 1):
        picture = icon(name)
        edge = round(picture.width * 0.08)
        picture.crop((edge, edge, picture.width - edge, picture.height - edge)).resize((256, 256), Image.BICUBIC).filter(ImageFilter.GaussianBlur(2)).save(work / f"{number}.png") # they are small, sharp edges would be stairs
        red = int(number / 100 * 190)
        drawing, found = re.subn(rf'<rect (x="[-\d.]+" y="[-\d.]+" width="[\d.]+" height="[\d.]+") fill="rgb\({red},0,0\)"([^>]*)/>',
                                 rf'<image \1 preserveAspectRatio="none" xlink:href="{number}.png"\2/>', drawing)
        assert found == 1, (name, found)
    # the lock is a picture of the game, which isn't here
    drawing, found = re.subn(r'<rect (x="[-\d.]+" y="[-\d.]+" width="[\d.]+" height="[\d.]+") fill="#7a3b3b"[^>]*/>', rf'<svg \1 viewBox="-3 -2 30 28"><path d="{LOCK}" fill="#eceef2" stroke="#131519" stroke-width="3" paint-order="stroke"/></svg>', drawing)
    assert found == 1, found
    # the simulator lets a slanted line end at the wrong corner
    drawing = re.sub(r'<line x1="([\d.]+)" y1="([\d.]+)" x2="[\d.]+" y2="[\d.]+" (stroke="[^"]+" stroke-width="(?:16.8|7.6)")',
                     lambda f: f'<line x1="{f[1]}" y1="{f[2]}" x2="{float(f[1]) + 63.8:.1f}" y2="{float(f[2]) - 63.8:.1f}" {f[3]}', drawing)
    drawing = drawing.replace('<rect width="100%" height="100%" fill="#5b5648"/>', "", 1).replace('font-family="Google Sans Flex"', 'font-family="Manrope" font-weight="600"')
    for name, (x, y) in NAMES.items():
        part = drawing.replace('width="2560" height="1440">', f'width="{WIDE * 2}" height="{HIGH * 2}" viewBox="{x - WIDE / 2} {y - HIGH / 2} {WIDE} {HIGH}">', 1)
        (work / f"{name}.svg").write_text(part)
        subprocess.run(["rsvg-convert", work / f"{name}.svg", "-o", work / f"{name}.png"], check=True)
        Image.open(work / f"{name}.png").save(ADDON / f"docs/sign-{name}.webp", quality=90, method=6)
