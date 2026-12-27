"""The menu of the icon in the bar, on a bus of its own: what it says, and that Quit ends the app as systemd would."""
import importlib.machinery, importlib.util, os, shutil, signal, sys, threading, time
from pathlib import Path
from types import SimpleNamespace

try:
    import gi
    gi.require_version("Dbusmenu", "0.4")
    from gi.repository import Dbusmenu, Gio, GLib
except (ImportError, ValueError):
    sys.exit(print("ok skipped, there is no Dbusmenu here"))
if "SLIDE_TRAY_TEST" not in os.environ:
    if not shutil.which("dbus-run-session"):
        sys.exit(print("ok skipped, there is no dbus-run-session here"))
    os.execvpe("dbus-run-session", ["dbus-run-session", "--", sys.executable, __file__], {**os.environ, "SLIDE_TRAY_TEST": "1", "GIO_USE_VFS": "local"})

loader = importlib.machinery.SourceFileLoader("app", str(Path(__file__).resolve().parent.parent / "slide-replay"))
app = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader))
loader.exec_module(app)
shown, ended, failed = [], [], 0
app.show, app.addon_ready = lambda page="": shown.append(page), lambda: True
signal.signal(signal.SIGTERM, lambda *_: ended.append(True))
recorder = SimpleNamespace(match=None, capture=None, problem=lambda: None)


def check(name, found, wanted):
    global failed
    failed += found != wanted
    print(f"ok {name}" if found == wanted else f"FAIL {name}\n  found  {found}\n  wanted {wanted}")


threading.Thread(target=app.tray, args=(recorder,), daemon=True).start()
bus, name = Gio.bus_get_sync(Gio.BusType.SESSION), None
MENU = "com.canonical.dbusmenu"


def ask(method, *args):
    return bus.call_sync(bus.get_unique_name(), "/Menu", MENU, method, *args, None, Gio.DBusCallFlags.NONE, 3000, None).unpack()


def entries():
    items = ask("GetLayout", GLib.Variant("(iias)", (0, -1, [])))[1][2]
    return {props.get("label", props.get("type")): number for number, props, _ in items}


def click(label):
    ask("Event", GLib.Variant("(isvu)", (entries()[label], "clicked", GLib.Variant("i", 0), 0)))
    time.sleep(0.3)


for _ in range(50):
    try:
        entries()
        break
    except GLib.Error:
        time.sleep(0.1)
check("what the menu has", list(entries()), ["Ready to record", "Open Slide Replay", "Last match in its own window", "Video folder", "Settings", "separator", "Quit"])
click("Open Slide Replay")
click("Settings")
check("the window, and the settings in it", shown, ["", "#options=1"])
recorder.match, recorder.capture = SimpleNamespace(zone=1505), True
time.sleep(3.5)
check("while a match is recorded it says so", [label for label in entries() if "ecord" in label], ["Recording Nagrand", "Quit and end this recording"])
click("Quit and end this recording")
check("Quit ends it as systemd would", ended, [True])
sys.exit(failed > 0)
