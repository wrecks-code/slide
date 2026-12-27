#!/usr/bin/env python3
"""Draws every file of the Slide brand: the sign (a white triangle, a blue slide painted in front), the names and the strokes.

Also the painted typeface, slide-brush.ttf and .woff2. Needs shapely, fonttools and brotli. With FONT, the variable Archivo (free, OFL,
https://github.com/google/fonts/tree/main/ofl/archivo), also the typeface of the headings on the website:
    FONT=Archivo.ttf python3 make.py
"""
import math, os, random, re
from pathlib import Path
from shapely import affinity
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from letters import LETTERS, MORE

HERE = Path(__file__).parent
BLUE, WHITE, INK, PAPER = "#2f6bff", "#f1f3f7", "#12151c", "#0e0f13"


def noise(seed, n=14):
    r = random.Random(seed)
    v = [r.uniform(-1, 1) for _ in range(n + 2)]

    def at(t):
        x = max(0, min(.9999, t)) * n
        i = int(x)
        u = x - i
        u = u * u * (3 - 2 * u)
        return v[i] * (1 - u) + v[i + 1] * u
    return at


def frame(line, t):
    e = 1e-3
    a, b = line(max(0, t - e)), line(min(1, t + e))
    dx, dy = b[0] - a[0], b[1] - a[1]
    size = math.hypot(dx, dy) or 1
    return line(t), (-dy / size, dx / size)


def between(line, points):
    left, right = [], []
    for t, off, half in points:
        (x, y), (nx, ny) = frame(line, t)
        left.append((x + nx * (off + half), y + ny * (off + half)))
        right.append((x + nx * (off - half), y + ny * (off - half)))
    return Polygon(left + right[::-1]).buffer(0)


def stroke(line, width, seed, bristles=15, fray=.18, rough=.22, slits=3, foot=1.08, slant=.012, head=.03, dry=.36):
    """One pull of a brush: a soft head, a solid body, a frayed foot, and slits where it ran dry."""
    r = random.Random(seed)
    edge, top_noise, solid, steps = [noise(seed + 1, 12), noise(seed + 2, 12)], noise(seed + 5, 5), 1 - fray, 200

    def top(u):
        return max(0, head * .5 + slant * u + head * .42 * top_noise((u + 1) / 2) + head * .45 * u * u)
    left, right, across = [], [], []
    for k in range(steps + 1):
        for side, points, rough_edge in ((1, left, edge[0]), (-1, right, edge[1])):
            t = top(side) + (solid - top(side)) * k / steps
            (x, y), (nx, ny) = frame(line, t)
            off = side * (width / 2 + rough * rough_edge(t))
            points.append((x + nx * off, y + ny * off))
    for k in range(41):
        u = -1 + k / 20
        (x, y), (nx, ny) = frame(line, top(u))
        across.append((x + nx * u * width / 2, y + ny * u * width / 2))
    parts = [Polygon(across + left + right[::-1]).buffer(0).buffer(-.5).buffer(1, quad_segs=16).buffer(-.5)]
    for i in range(bristles):
        u = (i + .5) / bristles * 2 - 1
        end = 1 - fray * (.02 + .8 * (.5 + .5 * math.sin(i * 2.4 + seed)) * r.uniform(.6, 1) + .12 * u * u)
        sway, half, start, points = noise(seed * 31 + i, 5), width / bristles * .62, solid - .12, []
        for k in range(121):
            t = start + (end - start) * k / 120
            z = max(0, (t - solid + .03) / (fray + .03))
            thin = max(0, min(1, (end - t) / (fray * .62))) ** .7
            points.append((t, u * width / 2 * (1 - .6 / bristles) * (1 + (foot - 1) * z) + sway(z) * .45 * z, half * thin * (1 - .18 * z)))
        parts.append(between(line, points))
    shape = unary_union(parts)
    for i in range(slits):
        u = -.7 + 1.4 * (i + r.uniform(.25, .75)) / slits
        t0 = r.uniform(.4, .62)
        t1, sway, points = min(solid + fray * .55, t0 + r.uniform(.24, .4)), noise(seed * 7 + i, 4), []
        for k in range(81):
            s = k / 80
            points.append((t0 + (t1 - t0) * s, u * width / 2 + sway(s) * .2, dry * math.sin(math.pi * s ** 1.7) ** .8 if 0 < s < 1 else 0))
        shape = shape.difference(between(line, points))
    shape = shape.buffer(-.1).buffer(.2).buffer(-.1)
    return max(getattr(shape, "geoms", [shape]), key=lambda part: part.area)


def lane(line, width, foot):
    """The way the brush took, longer than the stroke: this much of the triangle is kept free."""
    left, right = [], []
    for k in range(121):
        t = -.05 + 1.13 * k / 120
        on = max(0, min(1, t))
        (x, y), (nx, ny) = frame(line, on)
        on_x, on_y, half = ny * 60 * (t - on), -nx * 60 * (t - on), width / 2 * (1 + (foot - 1) * on * on)
        left.append((x + on_x + nx * half, y + on_y + ny * half))
        right.append((x + on_x - nx * half, y + on_y - ny * half))
    return Polygon(left + right[::-1]).buffer(0)


def soft(shape, r):
    return shape.buffer(-r, quad_segs=24).buffer(2 * r, quad_segs=24).buffer(-r, quad_segs=24)


def path(shape):
    d = ""
    for part in getattr(shape, "geoms", [shape]):
        if part.area < .4:
            continue
        for ring in (part.exterior, *part.interiors):
            d += "M" + "L".join(f"{x:.2f} {y:.2f}" for x, y in list(ring.simplify(.012).coords)[:-1]) + "z"
    return d


def slide(t):
    return 26 + 17.6 * t ** 2.6, 1 + 64.3 * (t - .045 * t ** 4)


SLIDE = stroke(slide, 13.2, 12)
TRIANGLE = Polygon([(32, 1.5), (65.2, 59), (-1.2, 59)]).buffer(-3.2).buffer(3.2, quad_segs=24)
WHOLE = TRIANGLE
TRIANGLE = soft(TRIANGLE.difference(lane(slide, 13.2, 1.08).buffer(1.8, quad_segs=16)), .45)
T, S = path(TRIANGLE), path(SLIDE)


def sign(triangle=WHITE, blue=BLUE, at=""):
    return f'<g{at}><path d="{T}" fill="{triangle}"/><path d="{S}" fill="{blue}"/></g>'


def save(name, box, inside, label="Slide"):
    x, y, w, h = box
    (HERE / name).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x:g} {y:g} {w:g} {h:g}" width="{w * 8:g}" height="{h * 8:g}" role="img" aria-label="{label}">{inside}</svg>\n')


def washes(shape):
    """The triangle in watercolour, for big pictures only."""
    out = f'<path d="{T}" fill="#7ea4f5"/>'
    for i in range(6):
        nx, ny, d, push = noise(41 + i * 3, 11), noise(77 + i * 5, 11), "", .5 + .55 * i
        for part in getattr(shape, "geoms", [shape]):
            inner = part.buffer(-.5 - 1.25 * i, quad_segs=8)
            for piece in getattr(inner, "geoms", [inner]):
                if piece.is_empty or piece.area < 3:
                    continue
                points = [piece.exterior.interpolate(k / 220, normalized=True) for k in range(220)]
                wash = Polygon([(p.x + nx(k / 220) * push + .5 * i, p.y + ny(k / 220) * push - .35 * i) for k, p in enumerate(points)]).buffer(0)
                wash = wash.intersection(part.buffer(-.4)).buffer(-.2).buffer(.2)
                d += "" if wash.is_empty else path(wash)
        out += f'<path d="{d}" fill="{"#c3d5ff" if i < 2 else "#f4f8ff"}" opacity="{.6 if i == 0 else .34}"/>'
    return out


BOX = (0, 0, 64, 64)
MIDDLE = ' transform="translate(32 32) scale({0}) translate(-32 -33)"'
save("sign.svg", BOX, sign())
save("sign-under.svg", BOX, f'<path d="{path(WHOLE.difference(TRIANGLE.buffer(-1)))}" fill="{WHITE}"/>')
save("sign-on-light.svg", BOX, sign(INK))
save("sign-white.svg", BOX, sign(WHITE, WHITE))
save("sign-black.svg", BOX, sign(INK, INK))
save("sign-watercolour.svg", BOX, washes(TRIANGLE) + f'<path d="{S}" fill="{BLUE}"/>')
save("app.svg", BOX, f'<rect width="64" height="64" rx="14.5" fill="{PAPER}"/>' + sign(at=MIDDLE.format(.68)))
save("app-full.svg", BOX, f'<rect width="64" height="64" fill="{PAPER}"/>' + sign(at=MIDDLE.format(.56)))

# Where the background is somebody else's, such as a tray or a dock: a thin dark rim keeps the white in sight on light ones.
RIM = "".join(f'<path d="{d}" fill="{PAPER}" stroke="{PAPER}" stroke-width="3" stroke-linejoin="round"/>' for d in (T, S))
save("icon.svg", BOX, f'<g{MIDDLE.format(.95)}>{RIM}{sign()}</g>')

# A stroke on its own, to underline or to carry one thing on a page.
WIDE = stroke(lambda t: (2 + 236 * t, 9 + 1.6 * math.sin(math.pi * t * 1.1)), 12, 7, bristles=13, fray=.16, slits=5, foot=1.05, head=.012, slant=.004, dry=.3)
save("stroke.svg", (0, 0, 240, 18), f'<path d="{path(WIDE)}" fill="{BLUE}"/>', "")

def way(pull):
    """A pull written like the path of an svg, M L C, as points."""
    points, mark, at, parts = [], "", 0, re.findall(r"[MLC]|-?[\d.]+", pull)
    while at < len(parts):
        if parts[at] in "MLC":
            mark, at = parts[at], at + 1
        count = 6 if mark == "C" else 2
        numbers, at = [float(part) for part in parts[at:at + count]], at + count
        ends = [points[-1] if points else (0, 0), *zip(numbers[::2], numbers[1::2])]
        if mark == "C":
            for k in range(1, 81):
                t, u = k / 80, 1 - k / 80
                points.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d for a, b, c, d in zip(*ends)))
        else:
            points.append(ends[1])
    return points


def pull(points, width, seed, dry):
    """The brush of the slide as wide as width. Only a dry one runs out in bristles."""
    size = width / 13.2
    line = LineString([(x / size, y / size) for x, y in points])
    short = 62 / line.length

    def at(t):
        point = line.interpolate(max(0, min(1, t)), normalized=True)
        return point.x, point.y
    if dry:
        end = dict(fray=min(.42, .24 * short), slits=4, foot=1.1)
    else:
        end = dict(fray=min(.05, .03 * short), slits=1 if line.length > 40 else 0, foot=1)
    shape = stroke(at, 13.2, seed, bristles=13, rough=.2, head=.022 * short, slant=.01 * short, dry=.42, **end)
    return affinity.scale(shape, size, size, origin=(0, 0))


def word(text, x, ground, seed, dry):
    """The last pull of a dry word runs out, like the slide at its foot."""
    shapes = []
    for n, letter in enumerate(text):
        pulls, wide = LETTERS[letter]
        for m, (points, width) in enumerate(pulls):
            last = dry and (n, m) == (len(text) - 1, len(pulls) - 1)
            shapes.append(affinity.translate(pull(way(points), width, seed + n * 3 + m, last), x, ground).buffer(0))
        x += wide
    return x, path(unary_union(shapes))


for ending, white in (("", WHITE), ("-on-light", INK)):
    for name, seed in (("", 0), ("UI", 4), ("Replay", 9), ("Companion", 4)):
        x, first = word("Slide", 74, 59, 31, False)
        out = f'<path d="{first}" fill="{white}"/>'
        if name:
            x, second = word(name, x + 5.5, 59, seed, True)
            out += f'<path d="{second}" fill="{BLUE}"/>'
        save(f"name{'-' + name.lower() if name else ''}{ending}.svg", (0, 0, round(x + 1), 70 if "p" in name else 68), sign(white) + out, f"Slide {name}".strip())

# On a button of somebody else's, such as the red ones in the game's menu: the words nearly as high as the sign, and the thin dark rim.
x, first = word("Slide", 54, 37.2, 31, False)
x, second = word("UI", x + 5.5, 37.2, 4, True)
words = [(first, WHITE), (second, BLUE)]
save("name-ui-button.svg", (0, 0, round(x + 2), 48), "".join(f'<path d="{d}" fill="{PAPER}" stroke="{PAPER}" stroke-width="3" stroke-linejoin="round"/>' for d, _ in words)
    + f'<g transform="translate(25 24) scale(.74) translate(-32 -34)">{RIM}{sign()}</g>' + "".join(f'<path d="{d}" fill="{color}"/>' for d, color in words), "Slide UI")


# The typeface of the headings: the calm brush of the word "Slide". A line is as high as 38 of the units the letters are drawn in.
def typeface():
    size, letters = 1000 / 38, {**LETTERS, **MORE}
    glyphs, metrics = {".notdef": TTGlyphPen(None).glyph(), "space": TTGlyphPen(None).glyph()}, {".notdef": (290, 0), "space": (290, 0)}
    for letter, (pulls, wide) in letters.items():
        shape = unary_union([pull(way(points), width, 31 + ord(letter) * 3 + m, False).buffer(0) for m, (points, width) in enumerate(pulls)])
        shape, pen, name = affinity.scale(shape, size, -size, origin=(0, 0)).simplify(1.1), TTGlyphPen(None), f"uni{ord(letter):04X}"
        for part in getattr(shape, "geoms", [shape]):
            if part.area > 200:
                part = orient(part, -1)
                for ring in (part.exterior, *part.interiors):
                    first, *others = [(round(x), round(y)) for x, y in ring.coords[:-1]]
                    pen.moveTo(first)
                    for point in others:
                        pen.lineTo(point)
                    pen.closePath()
        glyphs[name] = pen.glyph()
        glyphs[name].recalcBounds(None)
        metrics[name] = (round(wide * size), glyphs[name].xMin)
    font = FontBuilder(1000, isTTF=True)
    font.setupGlyphOrder(list(glyphs))
    font.setupCharacterMap({0x20: "space", 0xa0: "space", **{ord(letter): f"uni{ord(letter):04X}" for letter in letters}})
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics(metrics)
    font.setupHorizontalHeader(ascent=860, descent=-240)
    font.setupNameTable({"familyName": "Slide Brush", "styleName": "Regular"})
    font.setupOS2(sTypoAscender=860, sTypoDescender=-240, usWinAscent=860, usWinDescent=240, sxHeight=526, sCapHeight=695)
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 0  # the same file every time
    font.font.recalcTimestamp = False
    font.save(HERE / "slide-brush.ttf")
    font.font.flavor = "woff2"
    font.save(HERE / "slide-brush.woff2")


typeface()


if os.environ.get("FONT"):
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont
    from fontTools import subset
    font = instantiateVariableFont(TTFont(os.environ["FONT"]), {"wght": 800, "wdth": 125})
    options = subset.Options(flavor="woff2", layout_features=["kern", "liga"])
    cut = subset.Subsetter(options)
    cut.populate(unicodes=[*range(0x20, 0x7f), *range(0xa0, 0x100), 0x2013, 0x2014, 0x2018, 0x2019, 0x201c, 0x201d, 0x2026])
    cut.subset(font)
    font.flavor = "woff2"
    font.save(HERE / "archivo-expanded.woff2")
