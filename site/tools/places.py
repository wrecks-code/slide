"""Where the neighbours are: ui/ and replay/ beside this folder. SLIDE_UI and SLIDE_REPLAY name other folders."""
import os
from pathlib import Path

BESIDE = Path(__file__).resolve().parent.parent.parent


def addon():
    return Path(os.environ.get("SLIDE_UI", BESIDE / "ui")).resolve()


def folder():
    """The folder of the addon itself, as it lies in Interface/AddOns."""
    return addon() / "SlideUI"


def app():
    return Path(os.environ.get("SLIDE_REPLAY", BESIDE / "replay")).resolve()


def data():
    """What the app has fetched and kept. SLIDE_REPLAY_DATA names another folder, as it does for the app."""
    return Path(os.environ.get("SLIDE_REPLAY_DATA", Path.home() / ".local/share/slide-replay"))
