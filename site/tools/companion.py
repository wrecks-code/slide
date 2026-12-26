"""The app on the phone while a queue is ready, as img/companion.webp. Needs playwright and Chrome.  tools/companion.py"""
import functools, http.server, threading
from io import BytesIO
from pathlib import Path
from PIL import Image
from playwright.sync_api import sync_playwright
from places import app

ROOT = Path(__file__).parent.parent
POP = 'popView({kind: "pop", queue: "Solo Shuffle", at: Date.now() - 6000, until: Date.now() + 33900})'

quiet = type("Quiet", (http.server.SimpleHTTPRequestHandler,), {"log_message": lambda *_: None})
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(quiet, directory=app() / "phone"))
threading.Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as play:
    browser = play.chromium.launch(channel="chrome")
    page = browser.new_page(viewport={"width": 390, "height": 760}, device_scale_factor=2)
    page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
    page.wait_for_timeout(1500)
    page.evaluate(POP)
    page.wait_for_timeout(300)
    Image.open(BytesIO(page.screenshot())).convert("RGB").save(ROOT / "img/companion.webp", quality=88, method=6)
    browser.close()
