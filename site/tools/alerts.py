"""The settings of the ability alerts as img/alerts.webp, drawn by the addon itself in its simulator, with the icons Slide Replay has."""
import re, subprocess, tempfile
from pathlib import Path
from PIL import Image
from places import addon, data

ROOT = Path(__file__).parent.parent
SPELLS = (187650, 118, 147362, 53480, 186265, 1022, 19801) # row by row, as Settings.lua of the addon has them for a hunter
WIDE, HIGH = 900, 966

with tempfile.TemporaryDirectory() as work:
    work = Path(work)
    subprocess.run([addon() / "tools/test.sh", "shots", work, "n_calls"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    drawing = (work / "n_calls.svg").read_text()
    titles = [(float(x), float(y)) for x, y in re.findall(r'<text x="([\d.]+)" y="([\d.]+)"[^>]*>Ability alerts<', drawing)]
    x, y = min(titles, key=lambda title: title[1])
    left, top = x - 115, y - 52
    empty = [found for found in re.finditer(r'<rect ((?:clip-path="[^"]+" )?x="([\d.]+)" y="([\d.]+)" width="[\d.]+" height="[\d.]+") fill="#7a3b3b"[^>]*/>', drawing)
             if left < float(found[2]) and top < float(found[3]) < top + HIGH]
    assert len(empty) == len(SPELLS), len(empty)
    empty.sort(key=lambda found: (round(float(found[3]) / 20), float(found[2])))
    for found, spell in zip(empty, SPELLS):
        icon = Image.open(data() / f"icons/{spell}.jpg").convert("RGB")
        edge = round(icon.width * 0.08)
        icon.crop((edge, edge, icon.width - edge, icon.height - edge)).save(work / f"{spell}.png")
        drawing = drawing.replace(found[0], f'<image {found[1]} preserveAspectRatio="none" xlink:href="{spell}.png"/>', 1)
    drawing = drawing.replace('font-family="Google Sans Flex"', 'font-family="Manrope" font-weight="500"')
    drawing = drawing.replace('width="2560" height="1440">', f'width="{WIDE}" height="{HIGH}" viewBox="{left} {top} {WIDE} {HIGH}">', 1)
    (work / "page.svg").write_text(drawing)
    subprocess.run(["rsvg-convert", work / "page.svg", "-o", work / "page.png"], check=True)
    Image.open(work / "page.png").convert("RGB").save(ROOT / "img/alerts.webp", quality=90, method=6)
