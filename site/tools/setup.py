"""The window of the first login as img/setup.webp, drawn by the addon itself in its simulator."""
import os, re, subprocess, tempfile
from itertools import cycle
from pathlib import Path
from PIL import Image
from places import addon, folder

ROOT = Path(__file__).parent.parent
ADDON = addon()
SPELLS = [257044, 34026, 53351, 19434, 212431, 466930]
with tempfile.TemporaryDirectory() as work:
    work = Path(work)
    for file in folder().glob("*.tga"):
        Image.open(file).save(work / f"{file.stem}.png")
    subprocess.run(["luajit", "tools/sim.lua", folder().name, ROOT / "tools/setup.lua"], cwd=ADDON, env={**os.environ, "SHOTS": f"{work}/"}, check=True, stdout=subprocess.DEVNULL)
    lines = (work / "setup.svg").read_text().split("\n")
    # the shade over the whole screen lies behind the window in the game, the simulator draws it above
    wide = re.compile(r'<rect x="[-\d.]+" y="[-\d.]+" width="(\d+)')
    drawing = "\n".join(line for line in lines if not (found := wide.match(line)) or int(found[1]) < 1500)
    # the simulator has no pictures of spells: these are the ones in tools/spells
    for spell in SPELLS:
        Image.open(ROOT / f"tools/spells/{spell}.webp").convert("RGB").save(work / f"{spell}.png")
    spells = cycle(SPELLS)
    drawing = re.sub(r'<rect (x="[\d.]+" y="[\d.]+" width="[\d.]+" height="[\d.]+") fill="#7a3b3b" (opacity="[\d.]+")/>', lambda found: f'<image {found[1]} {found[2]} xlink:href="{next(spells)}.png"/>', drawing)
    drawing = drawing.replace('font-family="Google Sans Flex"', 'font-family="Manrope" font-weight="500"')
    left, top, width, height = map(float, re.search(r'<rect x="([\d.]+)" y="([\d.]+)" width="(7\d\d[\d.]*)" height="(\d{4}[\d.]*)"', drawing).groups())
    drawing = drawing.replace('width="2560" height="1440">', f'width="{width * 2:.0f}" height="{height * 2:.0f}" viewBox="{left} {top} {width} {height}">', 1)
    (work / "window.svg").write_text(drawing)
    subprocess.run(["rsvg-convert", work / "window.svg", "-o", work / "window.png"], check=True)
    Image.open(work / "window.png").convert("RGB").save(ROOT / "img/setup.webp", quality=88, method=6)
    # The readme of the addon shows the same picture, smaller.
    Image.open(work / "window.png").convert("RGB").resize((1000, round(height / width * 1000)), Image.LANCZOS).save(ADDON / "docs/setup.webp", quality=88, method=6)
