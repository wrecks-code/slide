#!/usr/bin/env python3
"""The phone app inside a drawn phone: docs/phone.webp (pairing, ready, a pop), docs/companion.webp (a pop, for the start page) and, with the
website beside this folder, ../site/img/companion.webp. Needs playwright, pillow and Chrome. Afterwards run site/tools/build.py."""
import functools
import http.server
import threading
from base64 import b64encode
from io import BytesIO
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent.parent
POP = 'popView({kind: "pop", queue: "Solo Shuffle", at: Date.now() - 6000, until: Date.now() + 33900})'
READY = 'readyView({kind: "pop", queue: "Solo Shuffle", at: new Date(2026, 0, 1, 20, 51)})'
PAIR = 'worker = {pushManager: {getSubscription: async () => null}}; pairView().then(() => { document.querySelector("#code").value = "ABCDE 23456"; })'
WIDE, HIGH, BAR, RIM = 390, 760, 44, 12  # the page, the phone's own line above it, and what is around both


def phone(screen, x, rings=False):
    """One phone, 414 x 828 with its left edge at x. The page leaves out what the phone draws itself: time, camera, battery."""
    wide, high = WIDE + 2 * RIM, HIGH + BAR + 2 * RIM
    waves = "".join(f'<path d="M{x + wide / 2 + side * (wide / 2 + 34 + 30 * step)} {150 - 22 * step} q{side * (26 + 8 * step)} {74 + 22 * step} 0 {148 + 44 * step}" '
                    f'fill="none" stroke="#2f6bff" stroke-width="10" stroke-linecap="round" opacity="{1 - 0.4 * step}"/>' for side in (-1, 1) for step in range(2)) if rings else ""
    return f"""{waves}
    <rect x="{x + wide - 1}" y="190" width="6" height="86" rx="3" fill="#7d8490"/><rect x="{x + wide - 1}" y="304" width="6" height="54" rx="3" fill="#7d8490"/>
    <rect x="{x}" y="0" width="{wide}" height="{high}" rx="58" fill="#7d8490"/><rect x="{x + 3}" y="3" width="{wide - 6}" height="{high - 6}" rx="55" fill="#1b1d22"/>
    <clipPath id="c{x}"><rect x="{x + RIM}" y="{RIM}" width="{WIDE}" height="{HIGH + BAR}" rx="46"/></clipPath>
    <g clip-path="url(#c{x})"><rect x="{x + RIM}" y="{RIM}" width="{WIDE}" height="{HIGH + BAR}" fill="#0e0f13"/>
    <image x="{x + RIM}" y="{RIM + BAR}" width="{WIDE}" height="{HIGH}" href="data:image/png;base64,{b64encode(screen).decode()}"/></g>
    <circle cx="{x + wide / 2}" cy="38" r="9" fill="#000" stroke="#30343c" stroke-width="2"/>
    <text x="{x + 46}" y="45" font-size="17" font-weight="700" fill="#f1f3f7">20:57</text>
    <rect x="{x + wide - 74}" y="31" width="26" height="14" rx="4" fill="none" stroke="#f1f3f7" stroke-width="2"/><rect x="{x + wide - 70}" y="35" width="14" height="6" rx="1.500" fill="#f1f3f7"/>
    <rect x="{x + wide - 46}" y="35" width="3" height="6" rx="1.500" fill="#f1f3f7"/>
    <rect x="{x + wide / 2 - 58}" y="{high - 26}" width="116" height="5" rx="2.500" fill="#f1f3f7" opacity="0.7"/>"""


def save(page, size, view, inside, *files):
    page.set_viewport_size({"width": size[0], "height": size[1]})
    page.set_content(f"""<style>@font-face {{ font-family: Manrope; src: url(data:font/woff2;base64,{b64encode((HERE / "phone/manrope.woff2").read_bytes()).decode()}); font-weight: 200 800; }}
        body {{ margin: 0; }} svg {{ display: block; font-family: Manrope; }}</style><svg width="{size[0]}" height="{size[1]}" viewBox="{view}">{inside}</svg>""")
    page.evaluate("document.fonts.load('700 17px Manrope')")
    picture = Image.open(BytesIO(page.screenshot(omit_background=True)))
    for file in files:
        picture.save(file, quality=88, method=6)
        print(file, picture.size)


quiet = type("Quiet", (http.server.SimpleHTTPRequestHandler,), {"log_message": lambda *_: None})
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(quiet, directory=HERE / "phone"))
threading.Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as play:
    browser = play.chromium.launch(channel="chrome")
    page = browser.new_page(viewport={"width": WIDE, "height": HIGH}, device_scale_factor=2, locale="en-GB")
    page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
    page.wait_for_timeout(1200)
    screens = []
    for view in (PAIR, READY, POP):
        page.evaluate(view)
        page.wait_for_timeout(300)
        screens.append(page.screenshot())
    page = browser.new_page(device_scale_factor=2)
    save(page, (900, 499), "0 -8 1530 848", phone(screens[0], 6) + phone(screens[1], 476) + phone(screens[2], 1010, True), HERE / "docs/phone.webp")
    save(page, (640, 480), "0 -24 800 600", phone(screens[2], 193, True), HERE / "docs/companion.webp")
    site = HERE.parent / "site/img"
    if site.is_dir():
        save(page, (440, 610), "0 -10 620 860", phone(screens[2], 103, True), site / "companion.webp")
    browser.close()
