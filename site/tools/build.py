"""Writes the pages: index.html out of page.html, replay/index.html out of replay.html, phone/index.html out of phone.html. Run after changing one of them, SCENES or APP.
The version and size of the download are written in by pages.sh.
A new scene of the game is a 2560x1440 picture tools/<key>.png and an entry in SCENES, its parts are cut out here; the buttons to switch
come with the second one. The scenes of the app and their parts are made by app.py, which also measures where each part stands (app.json)."""
import json
import re
from html import escape
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).parent.parent
WIDTH, HEIGHT = 2560, 1440
# key: (part of the picture), growth, (middle once grown), side of the text, name, text
ARENA = {
    "plate": ((820, 195, 1335, 355), 2.4, (960, 430), "right", "Nameplates",
             "One look at an enemy is enough: its big cooldowns on top, your own debuffs below, and the cast to kick when there is one. The number is the one your macros use."),
    "team": ((366, 466, 780, 746), 2, (620, 640), "right", "Party frames",
             "You first, then your healer, or any order you like. Trinkets count down on the left, running cooldowns on the right."),
    "enemies": ((1595, 470, 2195, 785), 2, (1720, 640), "left", "Arena frames",
             "Their healer is always the same number, in every arena, so your macros hit the right one. The icons on the left count down diminishing returns."),
    "mates": ((1335, 345, 1465, 530), 3, (1500, 760), "right", "Your team in the world",
             "No health bars over your own team. Class, mark and a cross for the healer are enough to find them, the rest is on the party frames."),
    "running": ((1206, 1038, 1354, 1120), 4, (1280, 960), "right", "My cooldowns",
                "How long your burst still lasts, right where you look. When it is over, the icon is gone."),
    "proc": ((1216, 806, 1346, 916), 4, (1280, 720), "right", "Procs",
             "A spell that is worth pressing right now lights up big below your character, so you don't have to watch your bars for it. You choose which ones do."),
    "bars": ((980, 1138, 1580, 1370), 2, (1280, 1130), "right", "Action bars",
             "Charges are small lines, a sign on each macro tells who it is for, and the keys can hide until the mouse is there."),
    "match": ((1018, 18, 1544, 72), 3, (1280, 250), "below", "Arena info",
             "Rounds won and lost, dampening, and the time until Shadow Sight. No window to open for it."),
    "buffs": ((1945, 18, 2545, 318), 1.7, (1950, 350), "below", "Buffs and debuffs",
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

# The same for the app: key: (growth, (middle once grown), side of the text, name, text)
APP = {
    "match": ("Matches", "Slide Replay with a Solo Shuffle: the video and the arena from above, below them every player with their cooldowns, and beside it what to work on", {
        "video": (2.3, (980, 640), "right", "The video", "Recording starts when the queue pops and is cut to the gates. In a Solo Shuffle every round has its own button."),
        "map": (2.6, (1000, 700), "right", "The match from above", "Where everybody stood, how much health they had, and every button they pressed."),
        "line": (1.9, (1280, 560), "below", "Rounds and moments", "The marks are trinkets, big cooldowns and deaths. Click one, and the video jumps there."),
        "players": (1.9, (1280, 560), "below", "Everybody at this moment", "Health, crowd control, diminishing returns, and which cooldowns were ready. The grey ones show the seconds left."),
        "review": (1.5, (1700, 740), "left", "What to work on", "Mistakes and good plays of the whole match, with the rounds they happened in. A click shows each one in the video."),
        "list": (2.4, (800, 640), "right", "Your matches", "One section for each evening and each character, with the rating and MMR of every match."),
    }),
    "last": ("Last match", "The last match in Slide Replay: what to work on, what to keep doing, and every round with its deaths", {
        "work": (2.2, (1000, 640), "right", "Work on", "What cost you most, sorted by how much it weighs, and the rounds it happened in."),
        "keep": (2.2, (1000, 640), "right", "Keep doing", "What went well counts too: good kicks, traded cooldowns, a mate you saved."),
        "among": (2.2, (1560, 640), "left", "Among the DPS", "Your damage and crowd control next to the other three, and a score for the whole match."),
        "round": (1.7, (820, 720), "right", "Every round on its own", "What each death came from and who still had something up. Below it your mistakes and good plays in the order they happened."),
    }),
    "progress": ("Progress", "Progress in Slide Replay: rating and MMR over time, mistakes by session, and every session", {
        "rating": (1, (1280, 438), "below", "Rating and MMR", "The line is your rating, the dashes are the MMR the game gives you."),
        "mistakes": (1.4, (920, 720), "right", "Mistakes by session", "Which ones get rarer and which don't. One row is one kind of mistake, one bar is one evening."),
        "sessions": (1.4, (1660, 760), "left", "Sessions", "Wins, losses and the change in rating of every evening."),
    }),
    "gear": ("Character", "The character in Slide Replay: gear with gems and enchants, stats and talents next to those of the best players", {
        "stats": (2.1, (960, 640), "right", "Stats", "The white marks are the average of the best players of your spec. If yours are off, it says which stats to craft."),
        "slots": (1.7, (820, 720), "right", "Gear", "Every item, gem and enchant is compared with what the best players of your spec wear. What they would change is named."),
        "talents": (2, (900, 640), "right", "Talents", "The builds the best players use most, and what to change in yours to get there. One click copies a build for WoW."),
    }),
}


def percent(value, whole):
    return f"{value / whole * 100:.3f}%"


def place(box):
    left, top, right, bottom = box
    return f"left:{percent(left, WIDTH)};top:{percent(top, HEIGHT)};width:{percent(right - left, WIDTH)};height:{percent(bottom - top, HEIGHT)}"


def cut(picture, scene, key, box):
    part = picture.crop(box)
    part = part.resize((part.width * 2, part.height * 2), Image.LANCZOS)
    part.filter(ImageFilter.UnsharpMask(1.4, 60, 2)).save(ROOT / f"img/{scene}-{key}.webp", quality=90, method=6)


def part(up, scene, key, box, growth, middle, side, name, text):
    left, top, right, bottom = box
    x, y = middle
    width, height = right - left, bottom - top
    grown = (x - width * growth / 2, y - height * growth / 2, x + width * growth / 2, y + height * growth / 2)
    assert grown[0] >= 0 and grown[1] >= 0 and grown[2] <= WIDTH and grown[3] <= HEIGHT, key
    beside = {
        "right": f"left:{percent(grown[2] + 34, WIDTH)};top:{percent(grown[1], HEIGHT)}",
        "left": f"right:{percent(WIDTH - grown[0] + 34, WIDTH)};top:{percent(grown[1], HEIGHT)}",
        "below": f"left:{percent(grown[0], WIDTH)};top:{percent(grown[3] + 30, HEIGHT)}",
    }[side]
    spot = place(box)
    move = f"--grow:{growth};--x:{percent(x - (left + right) / 2, width)};--y:{percent(y - (top + bottom) / 2, height)}"
    return f"""          <li class="part">
            <button class="part__spot" style="{spot}" aria-describedby="{scene}-{key}"><span class="hidden">{escape(name)}</span></button>
            <img class="part__lens" style="{spot};{move}" src="{up}img/{scene}-{key}.webp" width="{width * 2}" height="{height * 2}" alt="">
            <div class="part__text" style="{beside}" id="{scene}-{key}"><h2>{escape(name)}</h2><p>{escape(text)}</p></div>
          </li>"""


def card(picture, sign, size, lines, file):
    """What a link to a page shows in Discord and the like: its first view, and the name in the corner that fades into the page."""
    from subprocess import run
    from tempfile import TemporaryDirectory
    with TemporaryDirectory() as folder:
        folder = Path(folder)
        picture.resize((1200, 675), Image.LANCZOS).crop((0, 0, 1200, 630)).save(folder / "view.png")
        name = (ROOT / f"../brand/{sign}.svg").read_text()
        name = name[name.index("<svg"):].replace("<svg", '<svg x="40" y="398"', 1)
        name = re.sub(r' width="[^"]*"| height="[^"]*"', "", name[:name.index(">")]).replace("<svg", '<svg width="%d" height="%d"' % size, 1) + name[name.index(">"):]
        text = "".join(f'<text x="46" y="{530 + 40 * at}">{line}</text>' for at, line in enumerate(lines))
        (folder / "card.svg").write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1200" height="630">
<defs><linearGradient id="up" x1="0" y1="1" x2="0" y2="0"><stop offset="0.6" stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="on"><stop offset="0.72" stop-color="#1c1d21"/><stop offset="1" stop-color="#1c1d21" stop-opacity="0"/></linearGradient>
<mask id="fade"><rect y="300" width="560" height="330" fill="url(#up)"/></mask></defs>
<image width="1200" height="630" xlink:href="view.png"/><rect y="300" width="560" height="330" fill="url(#on)" mask="url(#fade)"/>{name}
<g font-family="Manrope" fill="#e4e6eb" font-size="30" font-weight="600">{text}</g></svg>""")
        run(["rsvg-convert", folder / "card.svg", "-o", folder / "card.png"], check=True)
        Image.open(folder / "card.png").convert("RGB").save(ROOT / f"img/{file}.jpg", quality=88)


def companion(up):
    """The phone alone, out of img/companion.webp, which ../replay/tools/phones.py draws with the rings around it."""
    phone = Image.open(ROOT / "img/companion.webp").crop((133, 0, 756, 1220))
    phone.save(ROOT / "img/phone.webp", quality=90, method=6)
    for key, left in {"pair": 6, "ready": 559}.items(): # the other two, out of the picture for GitHub
        Image.open(ROOT / "../replay/docs/phone.webp").crop((left, 7, left + 496, 987)).save(ROOT / f"img/phone-{key}.webp", quality=90, method=6)
    return f'<img class="companion__phone" src="{up}img/phone.webp" width="{phone.width}" height="{phone.height}" loading="lazy" alt="Slide Companion on a phone: Solo Shuffle popped, with the seconds left to accept">'


def name(file):
    """The sign with the name for the bar at the top. What is painted blue is a part of its own, so it can be pulled again."""
    drawn = (ROOT / f"../brand/{file}.svg").read_text()
    box = re.search(r'viewBox="([^"]+)"', drawn)[1]
    paths = re.findall(r'<path d="([^"]+)" fill="(#[^"]+)"', drawn)
    under = re.search(r'<path d="([^"]+)"', (ROOT / "../brand/sign-under.svg").read_text())[1]
    parts = [f'<path{" class=\'lane\'" if fill == "#2f6bff" else ""} d="{line}"/>' for line, fill in paths]
    parts.insert(1, f'<path class="under" d="{under}"/>') # the triangle, the slide on it
    return f'<svg viewBox="{box}" aria-hidden="true">' + "".join(parts) + "</svg>"


def word(file):
    """The second word of a name alone, as an entry of the bar: beside "Slide" it reads as the whole name."""
    drawn = (ROOT / f"../brand/{file}.svg").read_text()
    wide = float(re.search(r'viewBox="0 0 (\S+)', drawn)[1])
    line = re.findall(r'<path d="([^"]+)" fill="#2f6bff"', drawn)[-1]
    left = min(float(x) for x in re.findall(r"[ML]([-\d.]+) ", line))
    return f'<svg viewBox="{left:g} 0 {wide - left:g} 68" aria-hidden="true"><path d="{line}"/></svg>'


def write(page, to, scenes, up=""):
    """scenes: key: (name on the button, what the picture shows, its parts with their boxes, tabs of the window that lead to another scene)"""
    lists, buttons = [], []
    for number, (scene, (label, alt, parts, tabs)) in enumerate(scenes.items()):
        items = [part(up, scene, key, *values) for key, values in parts.items()]
        if number:
            items.insert(0, f"""          <li class="scene__picture"><img src="{up}img/{scene}.webp" width="{WIDTH}" height="{HEIGHT}" loading="lazy" alt="{escape(alt)}"></li>""")
        items += [f"""          <li class="scene__tab" style="{place(box)}" data-scene="scene-{other}" aria-hidden="true"></li>""" for other, box in tabs.items() if other != scene]
        lists.append(f"""        <ul class="scene" id="scene-{scene}"{" hidden" if number else ""}>\n""" + "\n".join(items) + "\n        </ul>")
        buttons.append(f'<button type="button" aria-pressed="{"false" if number else "true"}" data-scene="scene-{scene}">{escape(label)}</button>')
    text = (ROOT / "tools" / page).read_text()
    for mark, value in {"scenes": "\n".join(lists), "switch": f'<div class="scenes" role="group" aria-label="Scene">{"".join(buttons)}</div>',
                        "alt": escape(next(iter(scenes.values()))[1]) if scenes else "", "companion": companion(up), "name": name("name"),
                        **{f"word-{key}": word(f"name-{key}") for key in ("ui", "replay", "companion")}}.items():
        text = text.replace(f"<!-- {mark} -->", value)
    (ROOT / to).parent.mkdir(exist_ok=True)
    (ROOT / to).write_text(text)


for scene, (label, alt, parts) in SCENES.items():
    picture = Image.open(ROOT / f"tools/{scene}.png").convert("RGB")
    for key, values in parts.items():
        cut(picture, scene, key, values[0])
    picture.save(ROOT / f"img/{scene}.webp", quality=82 if scene == "arena" else 88, method=6)
    if scene == "arena":
        picture.resize((1600, 900), Image.LANCZOS).save(ROOT / "img/arena-small.webp", quality=82, method=6)
        card(picture, "name-ui", (279, 78), ("An interface for World of", "Warcraft, built for arenas"), "card")
card(Image.open(ROOT / "img/match.webp").convert("RGB"), "name-replay", (392, 78), ("Records every arena and", "shows what decided it"), "card-replay")

write("page.html", "index.html", {scene: (*values, {}) for scene, values in SCENES.items()})
boxes = json.loads((ROOT / "tools/app.json").read_text())
write("replay.html", "replay/index.html", {scene: (label, alt, {key: (boxes[scene][key], *values) for key, values in parts.items()}, {key[4:]: box for key, box in boxes[scene].items() if key.startswith("tab ")})
    for scene, (label, alt, parts) in APP.items()}, "../")
write("phone.html", "phone/index.html", {}, "../")
