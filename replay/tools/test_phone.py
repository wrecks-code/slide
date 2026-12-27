#!/usr/bin/env python3
"""Checks the way of a queue pop to a phone without a phone: python3 tools/test_phone.py"""
import hmac
import importlib.machinery
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.dont_write_bytecode = True
from fake_mailbox import Mailbox, certificate

ROOT = Path(__file__).resolve().parent.parent
work = tempfile.TemporaryDirectory()
box = Mailbox(cert := certificate(f"{work.name}/cert.pem"))
os.environ.update(SLIDE_REPLAY_DATA=work.name, SLIDE_REPLAY_LOGS=f"{work.name}/Logs", SLIDE_REPLAY_PORT="47862", SLIDE_REPLAY_MAILBOX=box.host, SSL_CERT_FILE=cert)
loader = importlib.machinery.SourceFileLoader("app", str(ROOT / "slide-replay"))
app = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
loader.exec_module(app)

from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

failed = False


def check(what, got, wanted):
    global failed
    failed |= got != wanted
    print("ok  " if got == wanted else "FAIL", what, "" if got == wanted else f"{got!r} instead of {wanted!r}")


def ask(path, said=None):
    try:
        with urlopen(Request(f"http://127.0.0.1:47862/api/{path}", None if said is None else json.dumps(said).encode(), {"X-Arena": "1"})) as answer:
            return json.loads(answer.read())
    except HTTPError as error:
        return error.code


def on_phone(code):
    """Runs code with the phone app's own way of pairing (phone/pairing.js) and returns what it gives back."""
    source = (ROOT / "phone/pairing.js").read_text() + f"(async () => {{ {code} }})().then(x => console.log(JSON.stringify(x)));"
    done = subprocess.run(["node", "-e", source], capture_output=True, text=True, env={**os.environ, "NODE_EXTRA_CA_CERTS": cert}, timeout=60)
    return json.loads(done.stdout or "null") if done.returncode == 0 else done.stderr


def soon(what, wanted=True):
    until = time.monotonic() + (40 if os.name == "nt" else 8)  # Windows takes two seconds to notice that nobody listens
    while (got := what()) != wanted and time.monotonic() < until:
        time.sleep(0.02)
    return got


def marker(bits):
    file = Path(work.name) / "marker.jpg"
    row = b"".join(bytes([255 * int(bit)]) * 12 for bit in bits).ljust(800, b"\x66")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "gray", "-s", "800x100", "-i", "-", "-q:v", "3", str(file)], input=row * 12 + b"\x66" * 800 * 88, check=True)
    return app.marked(file)


check("Solo Shuffle with 38 seconds", marker("100110" "010100110" "101011001"), ("pop", 1, 38))
check("older addon without seconds", marker("101100" "10" "01"), ("pop", 2, 0))
check("rating", marker("110100" "1000000000010" "0111111111101"), ("rating", -2, 0))
check("no marker", marker(""), None)

threading.Thread(target=ThreadingHTTPServer(("127.0.0.1", 47862), app.Browser).serve_forever, daemon=True).start()
app.Pairing.REST = 0.02
secret, own = b"0123456789abcdef", ec.generate_private_key(ec.SECP256R1())
sent = []
app.tell = lambda phone, news, lasts=60: sent.append((phone["name"], news, lasts))


def message(name, **other):
    made = {"name": name, "key": app.b64(ec.generate_private_key(ec.SECP256R1()).private_numbers().private_value.to_bytes(32, "big")),
            "subscription": {"endpoint": f"https://push.test/{name}", "keys": {"p256dh": app.b64(app.point(own)), "auth": app.b64(secret)}}}
    return {**made, **other}


def seal(code, said):
    return on_phone(f"return sealed({code!r}, {json.dumps(said)})")


def names():
    return [phone["name"] for phone in app.phones()]


here = [re.search(pattern, (ROOT / file).read_text())[1] for pattern, file in ((r'MAILBOX", "([^"]+)"', "slide-replay"), (r'MAILBOX = "([^"]+)"', "phone/pairing.js"))]
check("both sides know the same mailbox", here[0], here[1])
check("a phone reads the link", on_phone("const {code, host} = scanned('#ABCDE23456@" + box.host + "'); return [code, host]"), ["ABCDE23456", box.host])
check("and nothing but a code and a host", on_phone("return ['#ABCDE23456@http://x', '#ABCDE23456@x.test/there', '#ABCDE2345@x.test', '#ABCDE23450', '#', '#%3Cb%3E'].map(scanned)"), [None] * 6)

# By link or typed: the same code, the same way.
check("nobody waits at the mailbox before", box.seen, [])
new = ask("pair", {})
soon(lambda: bool(box.readers))
here = seal(new["code"], message("One"))
check("the same place on both sides", list(box.readers), [f"/{here['place']}"])
check("the phone's message is picked up", on_phone(f"return leave({box.host!r}, {here['place']!r}, {here['text']!r}, 8000)"), "taken")
check("the phone is there", soon(names, ["One"]), ["One"])
check("and gets a first message", soon(lambda: [(name, news["kind"]) for name, news, _ in sent], [("One", "paired")]), [("One", "paired")])
check("the code is used up", ask("phones")["code"], None)
check("nobody waits there any more", soon(lambda: list(box.readers), []), [])
check("the same message again: nobody takes it", on_phone(f"return leave({box.host!r}, {here['place']!r}, {here['text']!r}, 2000)"), "waiting")
seen = json.dumps([(path, headers, text.decode()) for path, headers, text in box.seen])
clear = [new["code"], "One", "push.test", app.b64(secret), app.b64(app.point(own)), app.phones()[0]["key"], *(app.b64(text.encode()) for text in ("push.test", "https", "subscription"))]
check("the mailbox sees nothing of it", [x for x in clear if x in seen], [])
check("sealed another way every time", seal(new["code"], message("One"))["text"][:16] != here["text"][:16], True)

# A wrong code, an old code.
new = ask("pair", {})
wrong = "A" * 10
other = seal(wrong, message("Wrong"))
check("wrong code: nobody waits there", on_phone(f"return leave({box.host!r}, {other['place']!r}, {other['text']!r}, 2000)"), "waiting")
check("wrong code: the text doesn't fit", ask("pair/text", {"text": other["text"]}), 409)
soon(lambda: bool(box.readers))
check("closed", ask("pair/stop", {}), {})
check("the line is cut at once", soon(lambda: list(box.readers), []), [])
late = seal(new["code"], message("Late"))
check("closed: the right text comes too late", ask("pair/text", {"text": late["text"]}), 409)
app.PAIR_TIME = 0.5
new = ask("pair", {})
check("it ends by itself", soon(lambda: ask("phones")["code"], None), None)
app.PAIR_TIME = 600

# The text by hand, while the mailbox is down.
box.answer = lambda asked: asked.begin(503)
new = ask("pair", {})
here = seal(new["code"], message("Two"))
check("nonsense", [ask("pair/text", {"text": text}) for text in ("", "x", "Hällo", "A" * 900, here["text"][:-4] + "AAAA")], [409] * 5)
check("the text from the phone, with line breaks", ask("pair/text", {"text": f" {here['text'][:300]}\n{here['text'][300:]} "}), {})
check("a second phone", names(), ["One", "Two"])
check("a text works once", ask("pair/text", {"text": here["text"]}), 409)
check("the phone notices that the mailbox is down", on_phone("return leave('localhost:1', 'x', 'x', 3000)"), "down")

# Somebody else has the mailbox.
new = ask("pair", {})
app.Pairing.now.close()
app.Pairing.now = now = object.__new__(app.Pairing)
now.code, now.place, now.key, now.line = new["code"], "there", bytes(32), None
tried, cut = [], []


def rubbish(asked):
    tried.append(len(tried))
    what = tried[-1]
    if what == 0:
        asked.begin(302, Location="http://127.0.0.1:47862/api/phones")
    elif what == 1:
        asked.wfile.write(b"no http at all\r\n" * 9000)
    elif what == 2:
        asked.begin()
        asked.wfile.write(other["text"].encode())
    elif what == 3:
        asked.begin()
        try:
            for _ in range(4000):
                asked.wfile.write(b"A" * 65536)
        except OSError:
            cut.append(True)
    else:
        asked.begin(200, Content_Length="0")


box.answer = rubbish
threading.Thread(target=now.listen, daemon=True).start()
check("rubbish: it goes on asking", soon(lambda: len(tried) > 8), True)
check("rubbish: too much isn't read", soon(lambda: cut, [True]), [True])
check("rubbish: no phone came in", [names(), app.Pairing.now is now], [["One", "Two"], True])
for what, said in (("no https", message("Bad", subscription={**message("x")["subscription"], "endpoint": "http://127.0.0.1/"})), ("no key", message("Bad", key="")), ("nothing", {}), ("a list", [])):
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM as Lock
    check(f"sealed right, but {what}", now.take(app.b64(bytes(12) + Lock(now.key).encrypt(bytes(12), json.dumps(said).encode(), None))), False)
box.answer = None
soon(lambda: bool(box.readers))
box.texts["/there"] = app.b64(bytes(12) + Lock(now.key).encrypt(bytes(12), json.dumps(message("Three")).encode(), None)).encode()
check("and the right one still gets through", soon(names, ["One", "Two", "Three"]), ["One", "Two", "Three"])

# Again, away, and one from before phones had a key of their own.
new = ask("pair", {})
ask("pair/text", seal(new["code"], message("Uno", subscription=message("One")["subscription"])))
check("paired again takes the old place", names(), ["Two", "Three", "Uno"])
sent.clear()
ask(f"phone/{app.phones()[1]['id']}", {"remove": True})
check("removed, and told so", [names(), soon(lambda: [(name, news["kind"]) for name, news, _ in sent], [("Three", "removed")])], [["Two", "Uno"], [("Three", "removed")]])
saved = json.loads(app.PHONES.read_text())
former = {key: value for key, value in saved["phones"][0].items() if key != "key"}
app.write_json(app.PHONES, {"key": "07", "phones": [{**former, "id": "f", "name": "Former"}, *saved["phones"][1:]]}, 0o600)
check("a former phone keeps the shared key", [app.signer(phone).private_numbers().private_value == 7 for phone in app.phones()], [True, False])
check("and is listed without any key", sorted(ask("phones")["phones"][0]), ["id", "name", "on"])
sent.clear()
app.ring("Solo Shuffle", time.time() + 38)
check("pop reaches every phone", soon(lambda: sorted((name, news["queue"], lasts) for name, news, lasts in sent), wanted := [("Former", "Solo Shuffle", 38), ("Uno", "Solo Shuffle", 38)]), wanted)
ask("phone/f", {"on": False})
sent.clear()
app.ring("Solo Shuffle", 0)
check("switched off", [soon(lambda: [name for name, *_ in sent], ["Uno"]), time.sleep(0.2), len(sent)], [["Uno"], None, 1])
sent.clear()
ask("phone/f", {"remove": True})
check("a former phone goes without a word", [names(), time.sleep(0.2), sent], [["Uno"], None, []])
if os.name != "nt":  # There nobody else gets into the folder.
    check("secrets are for the owner only", oct(app.PHONES.stat().st_mode & 0o777), "0o600")

# Read as the browser does (RFC 8291).
body = app.seal(app.phones()[0], b'{"kind": "test"}')
salt, theirs = body[:16], body[21:86]
def derive(salt, key, info, size):
    return hmac.digest(hmac.digest(salt, key, "sha256"), info + b"\1", "sha256")[:size]
shared = own.exchange(ec.ECDH(), ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), theirs))
key = derive(secret, shared, b"WebPush: info\0" + app.point(own) + theirs, 32)
check("only the phone can read it", AESGCM(derive(salt, key, b"Content-Encoding: aes128gcm\0", 16)).decrypt(derive(salt, key, b"Content-Encoding: nonce\0", 12), body[86:], None), b'{"kind": "test"}\2')
pass_ = app.push_pass(app.phones()[0], "https://push.test")
check("Apple: the same pass for an hour", app.push_pass(app.phones()[0], "https://push.test"), pass_)
sys.stdout.flush()
os._exit(failed)
