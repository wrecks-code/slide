"""The pictures for the page on CurseForge, as ui/docs/gallery/*.jpg. Whole screens of 2560 x 1440 lie in a folder of their own, as real
names are still on them: arena.png, fight.png and room.png. Made-up names go over those here.  tools/gallery.py <folder>"""
import re, subprocess, sys, tempfile
from pathlib import Path
import numpy
from PIL import Image, ImageDraw, ImageFont
from names import labels, rename
from places import addon

ROOT, OUT = Path(__file__).parent.parent, addon() / "docs/gallery"
WIDTH, HEIGHT, PAPER, WHITE, SOFT = 1920, 1080, (14, 15, 19), (241, 243, 247), (198, 203, 212)
WORDS = 735  # the action bars begin there
TEAM = ("Thornwick", "Calmira", "Grimvar", "Lumenna", "Vexhollow", "Rimeheart")


def face(size, weight):
    font = ImageFont.truetype(str(ROOT / "fonts/manrope.woff2"), size)
    font.set_variation_by_axes([weight])
    return font


def screen(name, box=(0, 0, 2560, 1440), names=TEAM, long={}):
    """long: where a real name ends that is longer than usual, by its place in names."""
    frame = numpy.asarray(Image.open(Path(sys.argv[1]) / f"{name}.png").convert("RGB")).copy()
    for i, ((left, top, end, bottom), right, *rest) in enumerate(labels([name or "" for name in names])):
        if names[i]:
            rename(frame, [((left, top, end, bottom), long.get(i, right), *rest)])
    return Image.fromarray(frame).crop(box).resize((WIDTH, HEIGHT), Image.LANCZOS)


def shaded(picture, high=430):
    """Darker towards the lower left corner, where the words stand."""
    down = numpy.clip((numpy.arange(HEIGHT) - (HEIGHT - high)) / high, 0, 1)[:, None]
    left = numpy.clip((WORDS - numpy.arange(WIDTH)) / 420, 0, 1)[None, :]
    shade = (0.94 * numpy.minimum(down * 1.9, 1) * numpy.sin(left * numpy.pi / 2))[..., None]
    return Image.fromarray((numpy.asarray(picture) * (1 - shade) + numpy.array(PAPER) * shade).astype(numpy.uint8))


def words(picture, title, text, x=76, bottom=HEIGHT - 72):
    draw, big, small = ImageDraw.Draw(picture), face(56, 700), face(29, 500)
    y = bottom - 40 * len(text)
    for i, line in enumerate(text):
        draw.text((x, y + 40 * i), line, SOFT, small)
    for i, line in enumerate(reversed(title)):
        draw.text((x, y - 84 - 66 * i), line, WHITE, big)
    return y - 84 - 66 * (len(title) - 1)


def drawn(svg, width):
    with tempfile.TemporaryDirectory() as work:
        subprocess.run(["rsvg-convert", "-w", str(width), svg, "-o", f"{work}/a.png"], check=True)
        return Image.open(f"{work}/a.png").convert("RGBA").copy()


def window(name, right=90):
    """A window of the addon on plain paper, the words on its left."""
    page, picture = Image.new("RGB", (WIDTH, HEIGHT), PAPER), Image.open(name).convert("RGB")
    size = min((HEIGHT - 110) / picture.height, 1080 / picture.width)
    picture = picture.resize((round(picture.width * size), round(picture.height * size)), Image.LANCZOS)
    left, top = WIDTH - right - picture.width, (HEIGHT - picture.height) // 2
    ImageDraw.Draw(page).rectangle((left - 2, top - 2, left + picture.width + 1, top + picture.height + 1), (48, 52, 60))
    page.paste(picture, (left, top))
    return page


def keep(picture, name):
    picture.save(OUT / f"{name}.jpg", quality=92, subsampling=0, optimize=True)


OUT.mkdir(exist_ok=True)
first = shaded(screen("arena"), 520)
top = words(first, ["A complete interface,", "all in one addon"], ["Made for arenas, at home everywhere."])
sign = drawn(ROOT.parent / "brand/name-ui.svg", 330)
first.paste(sign, (76, top - 50 - sign.height), sign)
keep(first, "1-arena")
page = window(ROOT / "img/setup.webp", 110)
words(page, ["One click", "and you play"], ["Two questions, both answered", "already. Just press the button."], bottom=690)
keep(page, "2-setup")
world = shaded(Image.open(ROOT / "img/world.webp").convert("RGB").resize((WIDTH, HEIGHT), Image.LANCZOS))
words(world, ["Clean out in", "the world too"], ["Same look, same places. It fades", "when nothing happens."])
keep(world, "3-world")
fight = shaded(screen("fight"))
words(fight, ["See what matters"], ["Stripes and a lock:", "this cast can't be stopped."])
keep(fight, "4-fight")
room = shaded(screen("room", (340, 75, 2220, 1132), TEAM[:3] + (None,) * 3, {2: 640}))
words(room, ["Ready before", "the gates open"], ["Who is there, how long it takes", "and who heals."])
keep(room, "5-waiting-room")
page = window(Path(sys.argv[1]) / "settings.png")
words(page, ["Change what", "you like"], ["Font, colours, sizes, places.", "Or leave it all as it is."], bottom=690)
keep(page, "6-settings")
