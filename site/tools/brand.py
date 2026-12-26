"""Everything painted on the page, from the folder brand/ beside this one: copies names, signs and the font, and paints the big picture
at the top. Run after a change in there. Needs numpy, pillow and shapely, and rsvg-convert.  tools/brand.py [brand folder]"""
import runpy, shutil, subprocess, sys
from pathlib import Path
from tempfile import TemporaryDirectory
import numpy
from PIL import Image, ImageFilter
from places import BESIDE

ROOT = Path(__file__).parent.parent
BRAND = Path(sys.argv[1]) if len(sys.argv) > 1 else BESIDE / "brand"
LEFT, TOP, WIDE, HIGH = -3, 0, 70, 67 # the part of the sign's drawing the big picture shows
SCALE = 24
BLUE, DEEP, PALE = (47, 107, 255), (26, 74, 206), (92, 140, 255)


def soften(field, radius):
    picture = Image.fromarray((field.clip(0, 1) * 255).astype(numpy.uint8)).filter(ImageFilter.GaussianBlur(radius))
    return numpy.asarray(picture, dtype=numpy.float32) / 255


def clouds(shape, cells, seed):
    """Soft noise from 0 to 1. cells: how many there are down and across, from coarse to fine."""
    dice, out = numpy.random.default_rng(seed), numpy.zeros(shape, numpy.float32)
    for step, (down, across) in enumerate(cells):
        grid = Image.fromarray(dice.random((down, across)).astype(numpy.float32))
        out += numpy.asarray(grid.resize(shape[::-1], Image.BICUBIC)) * 0.6 ** step
    return (out - out.min()) / (out.max() - out.min())


def mixed(amount, *colours):
    at = numpy.linspace(0, 1, len(colours))
    return numpy.stack([numpy.interp(amount, at, [colour[band] for colour in colours]) for band in range(3)], axis=-1)


def save(colour, cover, name):
    picture = Image.fromarray(numpy.dstack([colour, cover * 255]).clip(0, 255).astype(numpy.uint8), "RGBA")
    for width, ending in ((1600, ""), (800, "-small")):
        picture.resize((width, round(picture.height * width / picture.width)), Image.LANCZOS).save(ROOT / f"img/{name}{ending}.webp", quality=84, method=6)


def triangle(cover):
    """Watercolour: a few washes that dried one inside the other, each with pigment at its rim, and the paper shows in the middle."""
    shape = cover.shape
    inside = 0.6 * soften(cover, 60) + 0.4 * soften(cover, 150) # 0.5 at the rim, 1 far from it
    pigment = 0.05 + (cover - soften(cover, 4)).clip(0, 1) * 0.8 + (cover - soften(cover, 26)).clip(0, 1) * 0.35
    for number, (level, wet, dark) in enumerate(((0.42, 0.10, 0.13), (0.50, 0.007, 0.10), (0.60, 0.05, 0.12), (0.68, 0.006, 0.09))):
        reach = inside + 0.56 * (clouds(shape, ((3, 3), (6, 6), (13, 13), (29, 29), (61, 61)), 40 + number * 7) - 0.5) - level
        pigment = pigment + dark * (1 - 1 / (1 + numpy.exp((-reach / wet).clip(-50, 50))))
        if wet < 0.01:
            pigment = pigment + dark * 1.1 * numpy.exp(-((reach + 0.004) / 0.007) ** 2) * clouds(shape, ((6, 6), (14, 14)), 90 + number)
    grain = soften(0.5 + numpy.random.default_rng(3).normal(0, 0.16, shape), 1.3) - 0.5
    pigment = pigment + 0.14 * clouds(shape, ((4, 4), (9, 9), (21, 21)), 5) + grain * 0.4
    return mixed(pigment.clip(0, 1), (246, 249, 255), (200, 216, 255), (138, 170, 250), (70, 114, 232))


def slide(cover, line):
    """One pull of paint: streaks along the way of the brush, and it runs dry towards the foot."""
    y, x = numpy.mgrid[0:cover.shape[0], 0:cover.shape[1]].astype(numpy.float32)
    x, y = x / SCALE + LEFT, y / SCALE + TOP
    ways = numpy.linspace(-0.05, 1.1, 700)
    spots = numpy.array([line(max(0, min(1, t))) for t in ways])
    spots[ways < 0, 1] += 64 * ways[ways < 0]
    # where the pixel is along the stroke and across it
    along = numpy.interp(y, spots[:, 1], ways)
    for _ in range(4):
        on_x, on_y = (numpy.interp(along, ways, spots[:, band]) for band in (0, 1))
        next_x, next_y = (numpy.interp(along + 2e-3, ways, spots[:, band]) for band in (0, 1))
        to_x, to_y = next_x - on_x, next_y - on_y
        along = (along + 2e-3 * ((x - on_x) * to_x + (y - on_y) * to_y) / (to_x ** 2 + to_y ** 2 + 1e-9)).clip(-0.04, 1.09)
    size = numpy.hypot(to_x, to_y) + 1e-9
    across = ((x - on_x) * -to_y + (y - on_y) * to_x) / size / 13.2 + 0.5

    def streaks(cells, seed):
        field = clouds((900, 900), cells, seed)
        return field[((along + 0.05) / 1.2 * 899).clip(0, 899).astype(int), (across * 899).clip(0, 899).astype(int)]
    hairs = streaks(((3, 60), (5, 150), (9, 320)), 11)
    hairs = (hairs - hairs.mean()) / hairs.std()
    dry = ((along - 0.42) / 0.58).clip(0, 1) ** 1.6
    gaps = ((hairs - (4.1 - 3 * dry)) * 3).clip(0, 1)
    tone = 0.5 + 0.17 * streaks(((2, 40), (4, 110)), 29) - 0.085 + 0.05 * hairs * (0.4 + dry)
    return mixed(tone.clip(0, 1), DEEP, BLUE, PALE), cover * (1 - gaps)


with TemporaryDirectory() as folder:
    folder = Path(folder)
    shutil.copy(BRAND / "make.py", folder) # it writes its files beside itself
    brand = runpy.run_path(str(folder / "make.py"))

    def draw(shape):
        (folder / "part.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{LEFT} {TOP} {WIDE} {HIGH}" width="{WIDE * SCALE}" height="{HIGH * SCALE}"><path d="{brand["path"](shape)}"/></svg>')
        subprocess.run(["rsvg-convert", folder / "part.svg", "-o", folder / "part.png"], check=True)
        return numpy.asarray(Image.open(folder / "part.png").getchannel("A"), dtype=numpy.float32) / 255
    cover = draw(brand["TRIANGLE"])
    save(triangle(cover), cover, "triangle")
    save(*slide(draw(brand["SLIDE"]), brand["slide"]), "slide")

    # the wide stroke the spells are seen through
    wide = brand["stroke"](lambda t: (3 + 250 * t, 27 + 3 * numpy.sin(numpy.pi * t * 1.15)), 44, 21, bristles=34, fray=0.13, rough=0.5, slits=9, foot=1.04, head=0.012, slant=0.01, dry=0.34)
    (ROOT / "img/spells.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 58" preserveAspectRatio="none"><path d="{brand["path"](wide)}"/></svg>\n')
    # what uncovers a stroke while it is painted: closed as far as the stroke is long, then the bristles in front
    dice = numpy.random.default_rng(8)
    ends = [(place / 110 * 100, 112 + 17 * numpy.sin(place / 6.1) + 20 * reach) for place, reach in enumerate(dice.random(111))]
    ends = [(x, max(104, min(150, y))) for x, y in ends]
    down = "M0 0H100V104" + "".join(f"L{x + 0.45:.2f} {y - 14:.1f}L{x:.2f} {y:.1f}" for x, y in ends[::-1]) + "z"
    for name, box, turn in (("pull", "0 0 100 150", ""), ("pull-across", "0 0 150 100", ' transform="matrix(0 1 1 0 0 0)"')):
        (ROOT / f"img/{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}" preserveAspectRatio="none"><path{turn} d="{down}"/></svg>\n')
    subprocess.run(["rsvg-convert", "-w", "180", BRAND / "app-full.svg", "-o", ROOT / "img/touch.png"], check=True)

for name in ("app", "sign", "stroke", "name", "name-replay", "name-companion"):
    shutil.copy(BRAND / f"{name}.svg", ROOT / "img")
shutil.copy(BRAND / "archivo-expanded.woff2", ROOT / "fonts")
shutil.copy(BRAND / "archivo-OFL.txt", ROOT / "fonts")
