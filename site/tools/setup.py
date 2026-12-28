"""The window of the first login as img/setup.webp, drawn by the addon itself in its simulator."""
import os, re, subprocess, tempfile
from pathlib import Path
from PIL import Image
from places import addon, folder

ROOT = Path(__file__).parent.parent
ADDON = addon()
with tempfile.TemporaryDirectory() as work:
    work = Path(work)
    for file in folder().glob("*.tga"):
        Image.open(file).save(work / f"{file.stem}.png")
    said = subprocess.run(["luajit", "tools/sim.lua", folder().name, ROOT / "tools/setup.lua"], cwd=ADDON, env={**os.environ, "SHOTS": f"{work}/"}, check=True, stdout=subprocess.PIPE, text=True).stdout
    left, top, width, height = map(float, re.search(r"^WINDOW (.+)$", said, re.M)[1].split())
    lines = (work / "setup.svg").read_text().split("\n")
    # the shade over the whole screen lies behind the window in the game, the simulator draws it above
    wide = re.compile(r'<rect x="[-\d.]+" y="[-\d.]+" width="(\d+)')
    drawing = "\n".join(line for line in lines if not (found := wide.match(line)) or int(found[1]) < 1500)
    for spell in (ROOT / "tools/spells").glob("*.webp"):
        Image.open(spell).convert("RGB").save(work / f"{spell.stem}.png")
    drawing = drawing.replace('font-family="Google Sans Flex"', 'font-family="Manrope" font-weight="500"')
    drawing = drawing.replace('width="2560" height="1440">', f'width="{width * 2:.0f}" height="{height * 2:.0f}" viewBox="{left} {top} {width} {height}">', 1)
    (work / "window.svg").write_text(drawing)
    subprocess.run(["rsvg-convert", work / "window.svg", "-o", work / "window.png"], check=True)
    Image.open(work / "window.png").convert("RGB").save(ROOT / "img/setup.webp", quality=88, method=6)
    # The readme of the addon shows the same picture, smaller.
    Image.open(work / "window.png").convert("RGB").resize((1000, round(height / width * 1000)), Image.LANCZOS).save(ADDON / "docs/setup.webp", quality=88, method=6)
