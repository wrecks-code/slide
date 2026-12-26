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
    subprocess.run(["rsvg-convert", "-w", "400", ROOT / "img/sign.svg", "-o", work / "sign.png"], check=True)
    subprocess.run(["luajit", "tools/sim.lua", folder().name, ROOT / "tools/setup.lua"], cwd=ADDON, env={**os.environ, "SHOTS": f"{work}/"}, check=True, stdout=subprocess.DEVNULL)
    lines = (work / "setup.svg").read_text().split("\n")
    # the shade over the whole screen lies behind the window in the game, the simulator draws it above
    wide = re.compile(r'<rect x="[-\d.]+" y="[-\d.]+" width="(\d+)')
    drawing = "\n".join(line for line in lines if not (found := wide.match(line)) or int(found[1]) < 1500)
    drawing = re.sub(r'<rect (x="[\d.]+" y="[\d.]+" width="[\d.]+" height="[\d.]+") fill="#7a3b3b"[^>]*/>', r'<image \1 xlink:href="sign.png"/>', drawing, count=1)
    drawing = drawing.replace('font-family="Google Sans Flex"', 'font-family="Manrope" font-weight="500"')
    left, top, width, height = map(float, re.search(r'<rect x="([\d.]+)" y="([\d.]+)" width="(768[\d.]*)" height="([\d.]+)"', drawing).groups())
    drawing = drawing.replace('width="2560" height="1440">', f'width="{width * 2:.0f}" height="{height * 2:.0f}" viewBox="{left} {top} {width} {height}">', 1)
    (work / "window.svg").write_text(drawing)
    subprocess.run(["rsvg-convert", work / "window.svg", "-o", work / "window.png"], check=True)
    Image.open(work / "window.png").convert("RGB").save(ROOT / "img/setup.webp", quality=88, method=6)
