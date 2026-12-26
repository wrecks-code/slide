"""Cuts the parts out of the pictures of all scenes and writes index.html. Run after changing SCENES or page.html.
The version and size of the download are written in by pages.sh.
A new scene is a 2560x1440 picture tools/<key>.png and an entry in SCENES; the buttons to switch come with the second one."""
import re
from html import escape
from pathlib import Path
from shutil import copyfile
from PIL import Image, ImageFilter

ROOT = Path(__file__).parent.parent
WIDTH, HEIGHT = 2560, 1440
# key: (part of the picture), growth, (middle once grown), side of the text, name, text
ARENA = {
    "plate": ((853, 348, 1373, 548), 2.4, (960, 430), "right", "Nameplates",
             "One look at an enemy is enough: its big cooldowns on top, your own debuffs below, and the cast to kick when there is one. The number is the one your macros use."),
    "team": ((370, 466, 900, 746), 2, (620, 640), "right", "Party frames",
             "You first, then your healer, or any order you like. Trinkets count down on the left, running cooldowns on the right."),
    "enemies": ((1590, 470, 2340, 745), 2, (1720, 640), "left", "Arena frames",
             "Their healer is always the same number, in every arena, so your macros hit the right one. The icons on the left count down diminishing returns."),
    "mates": ((1765, 1010, 1935, 1240), 3, (1500, 760), "right", "Your team in the world",
             "No health bars over your own team. Class, mark and a cross for the healer are enough to find them, the rest is on the party frames."),
    "running": ((1206, 1038, 1354, 1120), 4, (1280, 960), "right", "My cooldowns",
                "How long your burst still lasts, right where you look. When it is over, the icon is gone."),
    "bars": ((980, 1138, 1580, 1370), 2, (1280, 1130), "right", "Action bars",
             "Charges are small lines, a sign on each macro tells who it is for, and the keys can hide until the mouse is there."),
    "match": ((1075, 20, 1500, 72), 3, (1280, 250), "below", "Arena info",
             "Rounds won and lost, dampening, and the time until Shadow Sight. No window to open for it."),
    "buffs": ((1945, 18, 2545, 385), 1.7, (1950, 350), "below", "Buffs and debuffs",
             "Debuffs have a red rim and a row of their own. During a round they step back, until you point at their corner."),
    "clock": ((22, 20, 330, 68), 3, (500, 110), "below", "FPS and time",
              "Queue times join this line while you wait, so you can close the window."),
}
WORLD = {
    "plate": ((1186, 326, 1634, 436), 2.6, (1230, 520), "below", "Nameplates",
              "The dark part of the bar is what your DoTs will still take, and the white line is where its health will end. Only against creatures, unless you want it in PvP."),
    "queue": ((22, 22, 486, 134), 2.2, (560, 220), "right", "Queue",
              "How long you wait and how long it usually takes. You keep playing, and the window stays closed."),
    "target": ((1553, 804, 2044, 916), 2, (1500, 760), "below", "Target",
               "The same health bar with your DoTs. Beside it stands whom it attacks, here your own pet."),
    "you": ((657, 842, 1003, 936), 2.4, (760, 720), "right", "You",
            "Crossed swords in place of your name: you are in combat. The thin bar below is your pet."),
    "ring": ((1738, 586, 1842, 684), 4, (1500, 640), "right", "Cursor ring",
             "Never lose the mouse in a fight. Shake it, and a big ring shows where it is."),
    "buffs": ((1790, 16, 2544, 282), 1.8, (1800, 290), "below", "Buffs and minimap",
              "Side by side in one corner, with no buttons around the map. Outside of fights both step back."),
    "meter": ((2080, 1150, 2540, 1224), 2.2, (1960, 1060), "below", "Damage meter",
              "The numbers are the game's own, only the look is ours. It steps back after the fight too."),
}
# key: (name on the button, what the picture shows, its parts)
SCENES = {
    "arena": ("Arena", "A Solo Shuffle round with Slide UI: team on the left, enemies on the right, action bars in the middle", ARENA),
    "world": ("Open world", "Fighting a hawkstrider in the open world with Slide UI, while a Solo Shuffle queue runs in the corner", WORLD),
}


def percent(value, whole):
    return f"{value / whole * 100:.3f}%"


def part(picture, scene, key, box, growth, middle, side, name, text):
    left, top, right, bottom = box
    x, y = middle
    width, height = right - left, bottom - top
    file = f"img/{scene}-{key}.webp"
    cut = picture.crop(box).resize((width * 2, height * 2), Image.LANCZOS)
    cut.filter(ImageFilter.UnsharpMask(1.4, 60, 2)).save(ROOT / file, quality=90, method=6)
    grown = (x - width * growth / 2, y - height * growth / 2, x + width * growth / 2, y + height * growth / 2)
    assert grown[0] >= 0 and grown[1] >= 0 and grown[2] <= WIDTH and grown[3] <= HEIGHT, key
    place = {
        "right": f"left:{percent(grown[2] + 34, WIDTH)};top:{percent(grown[1], HEIGHT)}",
        "left": f"right:{percent(WIDTH - grown[0] + 34, WIDTH)};top:{percent(grown[1], HEIGHT)}",
        "below": f"left:{percent(grown[0], WIDTH)};top:{percent(grown[3] + 30, HEIGHT)}",
    }[side]
    spot = f"left:{percent(left, WIDTH)};top:{percent(top, HEIGHT)};width:{percent(width, WIDTH)};height:{percent(height, HEIGHT)}"
    move = f"--grow:{growth};--x:{percent(x - (left + right) / 2, width)};--y:{percent(y - (top + bottom) / 2, height)}"
    return f"""          <li class="part">
            <button class="part__spot" style="{spot}" aria-describedby="{scene}-{key}"><span class="hidden">{escape(name)}</span></button>
            <img class="part__lens" style="{spot};{move}" src="{file}" width="{width * 2}" height="{height * 2}" alt="">
            <div class="part__text" style="{place}" id="{scene}-{key}"><h2>{escape(name)}</h2><p>{escape(text)}</p></div>
          </li>"""


def card(picture):
    """What a link to the page shows in Discord and the like: the same as its first view, the arena, and the name in the corner that fades into the page."""
    from subprocess import run
    from tempfile import TemporaryDirectory
    with TemporaryDirectory() as folder:
        folder = Path(folder)
        picture.resize((1200, 675), Image.LANCZOS).crop((0, 0, 1200, 630)).save(folder / "arena.png")
        name = (ROOT / "../brand/name-ui.svg").read_text()
        name = name[name.index("<svg"):].replace("<svg", '<svg x="40" y="398"', 1)
        name = re.sub(r' width="[^"]*"| height="[^"]*"', "", name[:name.index(">")]).replace("<svg", '<svg width="283" height="78"', 1) + name[name.index(">"):]
        (folder / "card.svg").write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1200" height="630">
<defs><linearGradient id="up" x1="0" y1="1" x2="0" y2="0"><stop offset="0.6" stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="on"><stop offset="0.72" stop-color="#1c1d21"/><stop offset="1" stop-color="#1c1d21" stop-opacity="0"/></linearGradient>
<mask id="fade"><rect y="300" width="560" height="330" fill="url(#up)"/></mask></defs>
<image width="1200" height="630" xlink:href="arena.png"/><rect y="300" width="560" height="330" fill="url(#on)" mask="url(#fade)"/>{name}
<g font-family="Manrope" fill="#e4e6eb" font-size="30" font-weight="600"><text x="46" y="530">An interface for World of</text><text x="46" y="570">Warcraft, built for arenas</text></g></svg>""")
        run(["rsvg-convert", folder / "card.svg", "-o", folder / "card.png"], check=True)
        Image.open(folder / "card.png").convert("RGB").save(ROOT / "img/card.jpg", quality=88)


def companion():
    """The phone alone, out of img/companion.webp, which ../replay/tools/phones.py draws with the rings around it."""
    phone = Image.open(ROOT / "img/companion.webp").crop((133, 0, 756, 1220))
    phone.save(ROOT / "img/phone.webp", quality=90, method=6)
    return f'<img class="companion__phone" src="img/phone.webp" width="{phone.width}" height="{phone.height}" loading="lazy" alt="Slide Companion on a phone: Solo Shuffle popped, with the seconds left to accept">'


def sign():
    """The sign for the bar at the top. Its slide is a part of its own, so it can be pulled again."""
    triangle, slide = re.findall(r'<path d="([^"]+)" fill="#', (ROOT / "img/sign.svg").read_text())
    return f'<path d="{triangle}"/><path class="lane" d="{slide}"/>'


scenes, buttons = [], []
for number, (scene, (label, alt, parts)) in enumerate(SCENES.items()):
    picture = Image.open(ROOT / f"tools/{scene}.png").convert("RGB")
    items = "\n".join(part(picture, scene, key, *values) for key, values in parts.items())
    if number:
        picture.save(ROOT / f"img/{scene}.webp", quality=88, method=6)
        items = f"""          <li class="scene__picture"><img src="img/{scene}.webp" width="{WIDTH}" height="{HEIGHT}" loading="lazy" alt="{escape(alt)}"></li>\n""" + items
    scenes.append(f"""        <ul class="scene" id="scene-{scene}"{" hidden" if number else ""}>
{items}
        </ul>""")
    buttons.append(f'<button type="button" aria-pressed="{"false" if number else "true"}" data-scene="scene-{scene}">{escape(label)}</button>')

arena = Image.open(ROOT / "tools/arena.png").convert("RGB")
arena.save(ROOT / "img/arena.webp", quality=82, method=6)
arena.resize((1600, 900), Image.LANCZOS).save(ROOT / "img/arena-small.webp", quality=82, method=6)
card(arena)
for name in ("dying", "locked", "immune", "target"):
    copyfile(ROOT / f"../ui/docs/sign-{name}.webp", ROOT / f"img/sign-{name}.webp")
Image.open(ROOT / "img/replay.webp").crop((1150, 59, 1700, 1059)).save(ROOT / "img/replay-small.webp", quality=88, method=6)
page = (ROOT / "tools/page.html").read_text()
for mark, text in {
    "scenes": "\n".join(scenes),
    "switch": f'<div class="scenes" role="group" aria-label="Scene">{"".join(buttons)}</div>' if len(buttons) > 1 else "",
    "alt": escape(SCENES["arena"][1]), "companion": companion(), "sign": sign(),
}.items():
    page = page.replace(f"<!-- {mark} -->", text)
(ROOT / "index.html").write_text(page)
