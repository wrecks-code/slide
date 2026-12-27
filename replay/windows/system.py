"""What Slide Replay asks Windows for, where it asks programs and files of Linux otherwise. slide-replay loads this on Windows only.

Two things change for the whole app as soon as this is loaded: no program it starts opens a black window, and a file that somebody else
still holds, such as WoW, a virus scanner or our own page, is tried again for a moment. On Linux neither ever happens."""
import _thread
import ctypes
import functools
import json
import msvcrt
import os
import queue
import re
import shutil
import signal
import ssl
import string
import subprocess
import sys
import threading
import time
import winreg
from contextlib import contextmanager, suppress
from ctypes import wintypes
from pathlib import Path

HERE = Path(__file__).resolve().parent
kernel32, user32, shell32, gdi32 = (ctypes.WinDLL(name, use_last_error=True) for name in ("kernel32", "user32", "shell32", "gdi32"))
iphlpapi, ole32 = ctypes.WinDLL("iphlpapi"), ctypes.WinDLL("ole32")
POINTER, HANDLE, DWORD, LONG = ctypes.POINTER, wintypes.HANDLE, wintypes.DWORD, wintypes.LONG
RESULT = ctypes.c_ssize_t


def declare(library, name, result, *given):
    """Without it, handles and addresses would be cut to 32 bits."""
    function = getattr(library, name)
    function.restype, function.argtypes = result, given
    return function


# Windows lies about its version to programs that don't say which they know, but not here.
BUILD = sys.getwindowsversion().platform_version[2]
# Before Windows 11 a yellow border stands around a window that is recorded, so only the whole screen is on offer there.
AREAS = ["window", "screen"] if BUILD >= 20348 else ["screen"]

# A program that can't start says so to us, not in a window that somebody has to close first.
kernel32.SetErrorMode(0x1 | 0x2)

# Windows loads most of its root certificates only when one of its own programs meets a site that needs them, and Python can't make it do
# that. So on a new computer nearly every site would be refused without the list that goes along. Those of Windows count too, for scanners.
with suppress(ImportError):
    import certifi

    def trusted(*given, **more):
        context = ssl.create_default_context(*given, **more)
        context.load_verify_locations(certifi.where())
        return context
    ssl._create_default_https_context = trusted

RECORDER = "slide-capture"
# The programs whose sound is recorded, by their names without .exe. slide-capture takes them in this form.
SOURCES = {"Game": "app:Wow|Wow-ARM64", "Discord": "app:Discord|DiscordPTB|DiscordCanary|legcord|vesktop", "Mic": "default_input"}
GAMES = {"wow.exe", "wow-arm64.exe"}

# What others get that we open. With our folder in their PATH a browser takes a library out of it and holds it, and then no update can replace it.
CLEAN = dict(os.environ)
# The installer puts the programs that go along into bin.
os.environ["PATH"] = os.pathsep.join([str(HERE.parent / "bin"), os.environ.get("PATH", "")])


# ---- for the whole app

# Installed, the app is a program of its own (start.cpp) that never has a terminal.
PACKED = Path(sys.executable).stem == "Slide Replay"
NO_WINDOW, ABOVE_NORMAL, IDLE = 0x08000000, 0x8000, 0x40
quiet_threads = set()


class Popen(subprocess.Popen):
    """Without a window, and with what the game leaves of the computer if a quiet thread starts it."""
    def __init__(self, *args, creationflags=0, **more):
        if threading.get_ident() in quiet_threads:
            creationflags |= IDLE
        if log and more.get("stderr") is None:
            more["stderr"] = log
        super().__init__(*args, creationflags=creationflags | NO_WINDOW, **more)


def patient(job):
    """Windows refuses what somebody else has open. That is over in a moment."""
    @functools.wraps(job)
    def tries(*args, **more):
        until = time.monotonic() + 2
        while True:
            try:
                return job(*args, **more)
            except PermissionError:
                if time.monotonic() > until:
                    raise
                time.sleep(0.02)
    return tries


log = None
subprocess.Popen = Popen
for name in ("replace", "unlink", "read_text", "read_bytes"):
    setattr(Path, name, patient(getattr(Path, name)))


def be_quiet():
    """This thread and every program it starts take what the game leaves of the computer."""
    declare(kernel32, "GetCurrentThread", HANDLE)
    declare(kernel32, "SetThreadPriority", wintypes.BOOL, HANDLE, ctypes.c_int)
    kernel32.SetThreadPriority(kernel32.GetCurrentThread(), -2)
    quiet_threads.add(threading.get_ident())


@contextmanager
def locked(path):
    """Waits until nobody else holds this file, also from another process."""
    with path.open("ab") as file:
        while True:
            with suppress(OSError):
                file.seek(0)
                msvcrt.locking(file.fileno(), msvcrt.LK_NBLCK, 1)
                break
            time.sleep(0.01)
        try:
            yield
        finally:
            file.seek(0)
            msvcrt.locking(file.fileno(), msvcrt.LK_UNLCK, 1)


alone_with = []


def alone(path):
    """Holds this file until the process ends. False if another process does already."""
    file = path.open("ab")
    try:
        file.seek(0)
        msvcrt.locking(file.fileno(), msvcrt.LK_NBLCK, 1)
    except OSError:
        return False
    alone_with.append(file)
    return True


declare(kernel32, "CreateFileW", HANDLE, wintypes.LPCWSTR, DWORD, DWORD, ctypes.c_void_p, DWORD, DWORD, HANDLE)
declare(kernel32, "CloseHandle", wintypes.BOOL, HANDLE)
NOTHING = HANDLE(-1).value
READ, SHARE_ALL, OPEN_EXISTING = 0x80000000, 7, 3


def shared(path):
    """A file opened for reading that can still be moved to the bin meanwhile."""
    handle = kernel32.CreateFileW(str(path), READ, SHARE_ALL, None, OPEN_EXISTING, 0, None)
    if handle == NOTHING:
        raise ctypes.WinError(ctypes.get_last_error())
    return open(msvcrt.open_osfhandle(handle, os.O_RDONLY | os.O_BINARY), "rb")


def log_file(path):
    """A log for several processes at once. Each write goes to its end, also those of the programs we start."""
    append_only, open_always = 4, 4
    handle = kernel32.CreateFileW(str(path), append_only, SHARE_ALL, None, open_always, 0, None)
    if handle == NOTHING:
        raise ctypes.WinError(ctypes.get_last_error())
    return open(msvcrt.open_osfhandle(handle, os.O_APPEND), "a", encoding="utf-8", buffering=1)


def wait_until_written(path):
    """Until whoever writes a file has closed it, five seconds at most."""
    until = time.monotonic() + 5
    while time.monotonic() < until:
        handle = kernel32.CreateFileW(str(path), READ, 0, None, OPEN_EXISTING, 0, None)
        if handle != NOTHING:
            return kernel32.CloseHandle(handle)
        if ctypes.get_last_error() == 2:
            raise FileNotFoundError(path)
        time.sleep(0.05)


# ---- folders

class GUID(ctypes.Structure):
    _fields_ = [("a", DWORD), ("b", wintypes.WORD), ("c", wintypes.WORD), ("d", ctypes.c_ubyte * 8)]


def known_folder(name, otherwise):
    guid, found = GUID(), ctypes.c_wchar_p()
    ole32.CLSIDFromString(ctypes.c_wchar_p(name), ctypes.byref(guid))
    try:
        if shell32.SHGetKnownFolderPath(ctypes.byref(guid), 0, None, ctypes.byref(found)) == 0:
            return Path(found.value)
        return otherwise
    finally:
        ole32.CoTaskMemFree(found)


# People move this one to another drive.
VIDEOS = known_folder("{18989B1D-99B5-455B-841C-AB7C74E4DDFC}", Path.home() / "Videos") / "WoW Arena"
DATA = Path(os.environ.get("LOCALAPPDATA") or Path.home() / "AppData/Local") / "slide-replay"


# ---- the game

class Entry(ctypes.Structure):
    _fields_ = [("size", DWORD), ("usage", DWORD), ("process", DWORD), ("heap", ctypes.c_size_t), ("module", DWORD), ("threads", DWORD),
                ("parent", DWORD), ("priority", LONG), ("flags", DWORD), ("name", wintypes.WCHAR * 260)]


declare(kernel32, "CreateToolhelp32Snapshot", HANDLE, DWORD, DWORD)
declare(kernel32, "Process32FirstW", wintypes.BOOL, HANDLE, POINTER(Entry))
declare(kernel32, "Process32NextW", wintypes.BOOL, HANDLE, POINTER(Entry))
declare(kernel32, "OpenProcess", HANDLE, DWORD, wintypes.BOOL, DWORD)
declare(kernel32, "QueryFullProcessImageNameW", wintypes.BOOL, HANDLE, DWORD, wintypes.LPWSTR, POINTER(DWORD))
declare(kernel32, "WaitForSingleObject", DWORD, HANDLE, DWORD)
declare(kernel32, "TerminateProcess", wintypes.BOOL, HANDLE, ctypes.c_uint)


def program(process):
    """The file a process runs, None if it doesn't say."""
    if not (handle := kernel32.OpenProcess(0x1000, False, process)):
        return None
    try:
        path, size = ctypes.create_unicode_buffer(4096), DWORD(4096)
        return Path(path.value) if kernel32.QueryFullProcessImageNameW(handle, 0, path, ctypes.byref(size)) else None
    finally:
        kernel32.CloseHandle(handle)


def processes(wanted):
    """The processes of every program whose name is wanted."""
    found, entry = [], Entry(size=ctypes.sizeof(Entry))
    shot = kernel32.CreateToolhelp32Snapshot(2, 0)
    if shot == NOTHING:
        return found
    more = kernel32.Process32FirstW(shot, ctypes.byref(entry))
    while more:
        if wanted(entry.name):
            found.append(entry.process)
        more = kernel32.Process32NextW(shot, ctypes.byref(entry))
    kernel32.CloseHandle(shot)
    return found


def games():
    """The retail games that run: their processes."""
    return processes(lambda name: name.lower() in GAMES)


def end_others():
    """Ends every other process of this app. Files of a program that runs can be neither replaced nor removed."""
    me = program(os.getpid())
    for process in processes(lambda name: name.lower() == me.name.lower()):
        if process != os.getpid() and program(process) == me and (handle := kernel32.OpenProcess(0x100001, False, process)):
            kernel32.TerminateProcess(handle, 0)
            kernel32.WaitForSingleObject(handle, 5000)
            kernel32.CloseHandle(handle)


def wow_running():
    return bool(games())


def running_wow():
    return next((path.parent for path in map(program, games()) if path and path.parent.name.lower() == "_retail_"), None)


def registered():
    """Where the installer of Blizzard says that games are."""
    for root in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
        for view in (winreg.KEY_WOW64_32KEY, winreg.KEY_WOW64_64KEY):
            for key, value in ((r"SOFTWARE\Blizzard Entertainment\World of Warcraft", "InstallPath"),
                               (r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\World of Warcraft", "InstallLocation")):
                with suppress(OSError), winreg.OpenKey(root, key, 0, winreg.KEY_READ | view) as opened:
                    yield Path(winreg.QueryValueEx(opened, value)[0])


def drives():
    there = kernel32.GetLogicalDrives()
    # Only fixed ones: an empty card reader or a sleeping network drive takes its time to answer.
    return [Path(f"{letter}:/") for i, letter in enumerate(string.ascii_uppercase) if there >> i & 1 and kernel32.GetDriveTypeW(ctypes.c_wchar_p(f"{letter}:\\")) == 3]


def wow_folders():
    """Every _retail_ folder that is found. What is written down may name another edition of the game, which lies beside it."""
    named = [folder for path in registered() for folder in (path, path.parent)]
    usual = [drive / place / "World of Warcraft" for drive in drives() for place in ("", "Program Files (x86)", "Program Files", "Games", "Blizzard", "Battle.net")]
    found = {}
    for folder in (*named, *usual):
        for one in (folder, folder / "_retail_"):
            with suppress(OSError):
                if one.name.lower() == "_retail_" and one.is_dir():
                    found[str(one).lower()] = one
    return list(found.values())


def game_servers():
    """Every connection to a game server of WoW (port 3724)."""
    found = set()
    # IPv4 and IPv6, with how long a line is and where state, remote port, both addresses and the local port stand in it.
    for family, wide, state, port, rest in ((2, 24, 0, 16, slice(4, 20)), (23, 56, 48, 44, slice(0, 48))):
        size = DWORD(0)
        iphlpapi.GetExtendedTcpTable(None, ctypes.byref(size), False, family, 4, 0)
        table = ctypes.create_string_buffer(size.value + 4096)
        size.value = len(table)
        if iphlpapi.GetExtendedTcpTable(table, ctypes.byref(size), False, family, 4, 0):
            continue
        for i in range(int.from_bytes(table.raw[:4], "little")):
            line = table.raw[4 + i * wide:4 + (i + 1) * wide]
            if line[port:port + 2] == b"\x0e\x8c" and line[state] == 5:
                found.add(line[rest])
    return found


# ---- recording

# What each kind of graphics card records with, best first. The last one needs no card, but a good processor.
ENCODERS = {
    "h264_nvenc": ["-preset", "p4", "-tune", "hq", "-rc", "cbr"],
    "h264_amf": ["-usage", "transcoding", "-quality", "balanced", "-rc", "cbr"],
    "h264_qsv": ["-preset", "medium"],
    "h264_mf": ["-hw_encoding", "1", "-rate_control", "cbr"],
    "libx264": ["-preset", "superfast"],
}
choosing, chosen = threading.Lock(), []


def encoding(name, rate, fps):
    # A picture to begin with every two seconds, as on Linux: the video is cut there without making it anew.
    return ["-c:v", name, *ENCODERS[name], "-b:v", f"{rate}k", "-maxrate", f"{rate}k", "-bufsize", f"{2 * rate}k", "-g", str(2 * fps), "-bf", "0"]


def encoder():
    """The first of ENCODERS that works on this computer. Trying them takes a second or two, once."""
    with choosing:
        for name in () if chosen else ENCODERS:
            tried = subprocess.run(["ffmpeg", "-hide_banner", "-v", "error", "-f", "lavfi", "-i", "color=gray:s=1280x720:r=60:d=0.3,format=nv12",
                                    *encoding(name, 6000, 60), "-f", "null", "-"], capture_output=True, text=True, errors="replace")
            if tried.returncode == 0:
                print(f"recording with {name}", flush=True)
                chosen.append(name)
                break
            print(f"not with {name}: {(tried.stderr.strip().splitlines() or ['no reason given'])[0]}", flush=True)
        return chosen[0] if chosen else "libx264"


class Recorder(Popen):
    """slide-capture with ffmpeg behind it. It ends well when nobody holds its input any more, so also if this app is gone."""
    def __init__(self, file, stamp, wanted, sources, rate):
        # Unlike the clean stereo tracks that come out, all of them arrive side by side in one stream.
        apart = "".join(f"[1:a]pan=stereo|c0=c{2 * i}|c1=c{2 * i + 1}[{track}];" for i, track in enumerate(sources)).rstrip(";")
        if len(sources) > 1:
            split = "".join(f"[in{i}]" for i in range(len(sources)))
            apart = f"[1:a]asplit={len(sources)}{split};" + "".join(
                f"[in{i}]pan=stereo|c0=c{2 * i}|c1=c{2 * i + 1}[{track}];" for i, track in enumerate(sources)).rstrip(";")
        super().__init__([
            shutil.which(RECORDER) or RECORDER, "record", wanted["area"], str(wanted["fps"]), str(wanted["height"]), str(stamp),
            *(source if source.startswith("app:") else f"mic:{'' if source == SOURCES['Mic'] else source}" for source in sources.values()),
            "--", shutil.which("ffmpeg") or "ffmpeg", "-hide_banner", "-nostats", "-v", "error", "-y", "-filter_complex", apart,
            "-map", "0:v", *(part for track in sources for part in ("-map", f"[{track}]")),
            *encoding(encoder(), rate, wanted["fps"]), "-c:a", "flac", "-max_muxing_queue_size", "9999", "-cluster_time_limit", "1000", str(file),
        ], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, creationflags=ABOVE_NORMAL)

    def send_signal(self, which):
        """On Linux the recorder gets a signal when it shall come to an end."""
        if which == signal.SIGINT:
            with suppress(OSError):
                self.stdin.close()
        else:
            super().send_signal(which)


def devices():
    """What slide-capture sees: microphones, which is the usual one, and programs with sound."""
    nothing = {"microphones": {}, "usual": "", "playing": []}
    with suppress(OSError, ValueError):
        found = {**nothing, **json.loads(subprocess.run([RECORDER, "list"], capture_output=True, encoding="utf-8").stdout)}
        return {**found, "playing": [name for name in found["playing"] if f"{name}.exe".lower() not in GAMES]}
    return nothing


# ---- the desktop

def picture_to_scan(text):
    """The square code as SVG, like qrencode draws it on Linux."""
    import segno
    return segno.make(text, micro=False, error="l").svg_inline(border=2, light="#fff", omitsize=True)


def trash(path):
    class Order(ctypes.Structure):
        _fields_ = [("window", HANDLE), ("what", ctypes.c_uint), ("source", wintypes.LPCWSTR), ("target", wintypes.LPCWSTR), ("flags", ctypes.c_ushort),
                    ("stopped", wintypes.BOOL), ("names", ctypes.c_void_p), ("title", wintypes.LPCWSTR)]
    # Delete, with undo, and no question or window.
    order = Order(what=3, source=f"{path}\0", flags=0x40 | 0x10 | 0x4 | 0x400)
    code = shell32.SHFileOperationW(ctypes.byref(order))
    if code or order.stopped or Path(path).exists():
        raise OSError(f"{Path(path).name} could not be moved to the Recycle Bin ({code})")


def reveal(path):
    """Shows a file in its folder."""
    # As one text: Explorer wants its quotes in the middle of the word.
    subprocess.Popen(f'explorer.exe /select,"{path}"', env=CLEAN)


def pick_folder(title):
    """The window of Windows for choosing a folder. None if it was closed."""
    def ask(thing, number, *given):
        """Calls a method of a COM object by its place in the table."""
        table = ctypes.cast(thing, POINTER(POINTER(ctypes.c_void_p))).contents
        kinds = [ctypes.c_void_p if isinstance(one, (ctypes.c_void_p, HANDLE)) or one is None else type(one) if isinstance(one, ctypes._SimpleCData) else ctypes.c_void_p for one in given]
        return ctypes.WINFUNCTYPE(LONG, ctypes.c_void_p, *kinds)(table[number])(thing, *given)
    def guid(text):
        made = GUID()
        ole32.CLSIDFromString(ctypes.c_wchar_p(text), ctypes.byref(made))
        return made
    begun = ole32.CoInitializeEx(None, 2)
    dialog, item, name, options = ctypes.c_void_p(), ctypes.c_void_p(), ctypes.c_void_p(), DWORD()
    try:
        if ole32.CoCreateInstance(ctypes.byref(guid("{DC1C5A9C-E88A-4DDE-A5A1-60F82A20AEF7}")), None, 1, ctypes.byref(guid("{D57C7288-D4AD-4768-BE02-9D969532D960}")), ctypes.byref(dialog)):
            raise OSError("The window for choosing a folder did not open.")
        ask(dialog, 10, ctypes.byref(options))
        ask(dialog, 9, DWORD(options.value | 0x20 | 0x40))  # folders only, and only real ones
        ask(dialog, 17, ctypes.c_wchar_p(title))
        # In front of the page that asked, as far as Windows allows.
        if ask(dialog, 3, HANDLE(user32.GetForegroundWindow())) or ask(dialog, 20, ctypes.byref(item)):
            return None
        if ask(item, 5, DWORD(0x80058000), ctypes.byref(name)):
            return None
        return Path(ctypes.wstring_at(name))
    finally:
        ole32.CoTaskMemFree(name)
        for one in (item, dialog):
            if one:
                ask(one, 2)
        if begun >= 0:
            ole32.CoUninitialize()


declare(user32, "FindWindowW", HANDLE, wintypes.LPCWSTR, wintypes.LPCWSTR)
declare(user32, "GetForegroundWindow", HANDLE)
declare(user32, "IsIconic", wintypes.BOOL, HANDLE)
declare(user32, "ShowWindow", wintypes.BOOL, HANDLE, ctypes.c_int)
declare(user32, "SetForegroundWindow", wintypes.BOOL, HANDLE)


def browser():
    """The first browser that can open a page as a window of its own. Edge always is there."""
    for name in ("brave.exe", "chrome.exe", "vivaldi.exe", "msedge.exe"):
        for root in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
            with suppress(OSError):
                path = winreg.QueryValue(root, rf"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\{name}").strip('"')
                if os.path.isfile(path):
                    return path
    return None


def show(address, title, anew):
    """Brings the window of the app to the front, or opens one."""
    # Only a window of its own has just the title of the page. A tab adds the name of the browser.
    window = None if anew else user32.FindWindowW("Chrome_WidgetWin_1", title)
    if window:
        if user32.IsIconic(window):
            user32.ShowWindow(window, 9)
        user32.SetForegroundWindow(window)
    elif found := browser():
        # What browsers say about themselves doesn't belong into our log, and they would keep it open.
        subprocess.Popen([found, "--profile-directory=Default", f"--app={address}"], env=CLEAN, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        os.startfile(address)


def close_window(title):
    """Only a window of its own, never a tab in somebody's browser."""
    if window := user32.FindWindowW("Chrome_WidgetWin_1", title):
        user32.PostMessageW(window, 0x10, 0, 0)


WNDPROC = ctypes.WINFUNCTYPE(RESULT, HANDLE, ctypes.c_uint, ctypes.c_size_t, ctypes.c_ssize_t)


class WindowClass(ctypes.Structure):
    _fields_ = [("style", ctypes.c_uint), ("called", WNDPROC), ("extra", ctypes.c_int), ("more", ctypes.c_int), ("instance", HANDLE), ("icon", HANDLE),
                ("cursor", HANDLE), ("back", HANDLE), ("menu", wintypes.LPCWSTR), ("name", wintypes.LPCWSTR)]


class Notice(ctypes.Structure):
    _fields_ = [("size", DWORD), ("window", HANDLE), ("id", ctypes.c_uint), ("flags", ctypes.c_uint), ("message", ctypes.c_uint), ("icon", HANDLE),
                ("tip", wintypes.WCHAR * 128), ("state", DWORD), ("mask", DWORD), ("text", wintypes.WCHAR * 256), ("version", ctypes.c_uint),
                ("title", wintypes.WCHAR * 64), ("kind", DWORD), ("guid", GUID), ("big", HANDLE)]


declare(user32, "DefWindowProcW", RESULT, HANDLE, ctypes.c_uint, ctypes.c_size_t, ctypes.c_ssize_t)
declare(user32, "CreateWindowExW", HANDLE, DWORD, wintypes.LPCWSTR, wintypes.LPCWSTR, DWORD, *[ctypes.c_int] * 4, HANDLE, HANDLE, HANDLE, ctypes.c_void_p)
declare(user32, "RegisterClassW", wintypes.ATOM, POINTER(WindowClass))
declare(user32, "LoadImageW", HANDLE, HANDLE, wintypes.LPCWSTR, ctypes.c_uint, ctypes.c_int, ctypes.c_int, ctypes.c_uint)
declare(user32, "CreatePopupMenu", HANDLE)
declare(user32, "AppendMenuW", wintypes.BOOL, HANDLE, ctypes.c_uint, ctypes.c_size_t, wintypes.LPCWSTR)
declare(user32, "TrackPopupMenu", ctypes.c_int, HANDLE, ctypes.c_uint, ctypes.c_int, ctypes.c_int, ctypes.c_int, HANDLE, ctypes.c_void_p)
declare(user32, "DestroyMenu", wintypes.BOOL, HANDLE)
declare(user32, "GetMessageW", ctypes.c_int, POINTER(wintypes.MSG), HANDLE, ctypes.c_uint, ctypes.c_uint)
declare(user32, "DispatchMessageW", RESULT, POINTER(wintypes.MSG))
declare(user32, "PostMessageW", wintypes.BOOL, HANDLE, ctypes.c_uint, ctypes.c_size_t, ctypes.c_ssize_t)
declare(user32, "SetTimer", ctypes.c_size_t, HANDLE, ctypes.c_size_t, ctypes.c_uint, ctypes.c_void_p)
declare(shell32, "Shell_NotifyIconW", wintypes.BOOL, DWORD, POINTER(Notice))
declare(kernel32, "GetModuleHandleW", HANDLE, wintypes.LPCWSTR)

ADD, CHANGE, REMOVE = 0, 1, 2
CLICKED = 0x8001


class Tray:
    """The icon beside the clock. `state` says what stands in its menu and whether a match is recorded, `entries` are what else is in it: a label,
    or one for each of both, and what happens then. Without a label it is a line."""
    now, waiting = None, queue.Queue()

    def __init__(self, title, state, entries, click):
        self.title, self.state, self.entries, self.click = title, state, entries, click
        self.text, self.recording, self.there = "", False, False
        def picture(name, size):
            side = user32.GetSystemMetrics(size)
            return user32.LoadImageW(None, str(HERE / f"{name}.ico"), 1, side, side, 0x10)
        self.pictures, self.big = {False: picture("icon", 49), True: picture("recording", 49)}, picture("icon", 11)
        # Explorer says this to everybody when it starts, also after a crash.
        self.begun = user32.RegisterWindowMessageW(ctypes.c_wchar_p("TaskbarCreated"))
        self.called = WNDPROC(self.message)
        kind = WindowClass(called=self.called, instance=kernel32.GetModuleHandleW(None), name="SlideReplayTray")
        user32.RegisterClassW(ctypes.byref(kind))
        self.window = user32.CreateWindowExW(0, "SlideReplayTray", title, 0, 0, 0, 0, 0, None, None, kind.instance, None)
        Tray.now = self

    def notice(self, what, flags=0, **more):
        return shell32.Shell_NotifyIconW(what, ctypes.byref(Notice(size=ctypes.sizeof(Notice), window=self.window, id=1, flags=flags, **more)))

    def update(self):
        text, recording = self.state()
        looks = {"message": CLICKED, "icon": self.pictures[recording], "tip": f"{self.title}: {text}"[:127]}
        if not self.there:
            self.there = bool(self.notice(ADD, 7, **looks))
        elif (text, recording) != (self.text, self.recording):
            self.notice(CHANGE, 7, **looks)
        self.text, self.recording = text, recording
        while self.there and not self.waiting.empty():
            title, said = self.waiting.get()
            # With the icon of the app instead of a warning sign.
            self.notice(CHANGE, 0x10, title=title[:63], text=said[:255], kind=4 | 0x20, big=self.big)

    def menu(self):
        menu, place = user32.CreatePopupMenu(), wintypes.POINT()
        user32.AppendMenuW(menu, 2, 0, self.text.replace("&", "&&"))
        for i, (label, _) in enumerate(self.entries):
            if label:
                user32.AppendMenuW(menu, 0, i + 1, label[self.recording] if isinstance(label, dict) else label)
            else:
                user32.AppendMenuW(menu, 0x800, 0, None)
        user32.GetCursorPos(ctypes.byref(place))
        # Else the menu stays when somebody clicks beside it.
        user32.SetForegroundWindow(self.window)
        picked = user32.TrackPopupMenu(menu, 0x100 | 0x20, place.x, place.y, 0, self.window, None)
        user32.PostMessageW(self.window, 0, 0, 0)
        user32.DestroyMenu(menu)
        if picked:
            self.entries[picked - 1][1]()

    def message(self, window, kind, one, two):
        try:
            if kind == CLICKED and two & 0xFFFF in (0x202, 0x405):
                self.click()
            elif kind == CLICKED and two & 0xFFFF == 0x205:
                self.menu()
            elif kind == self.begun:
                self.there = False
                self.update()
            elif kind == 0x113 or kind == CLICKED + 1:
                self.update()
            elif kind == 0x16 and one:
                # The computer goes down or somebody logs out. Windows waits a few seconds for the recording to end.
                leave()
                done.wait(10)
        except Exception as error:
            print(f"tray: {error}", flush=True)
        return user32.DefWindowProcW(window, kind, one, two)

    def run(self):
        self.update()
        user32.SetTimer(self.window, 1, 3000, None)
        said = wintypes.MSG()
        while user32.GetMessageW(ctypes.byref(said), None, 0, 0) > 0:
            user32.DispatchMessageW(ctypes.byref(said))


def warn(text):
    """A window of its own, for what somebody has to do before anything works."""
    user32.MessageBoxW(None, ctypes.c_wchar_p(text), ctypes.c_wchar_p("Slide Replay"), 0x30 | 0x10000)


last_said = []


def tell(title, text):
    """A message beside the clock, as soon as the icon is there."""
    last_said[:] = title, text
    Tray.waiting.put((title, text))
    if Tray.now:
        user32.PostMessageW(Tray.now.window, CLICKED + 1, 0, 0)


# ---- beginning and ending

done = threading.Event()


def begin(data):
    """Before anything else in the service. Without a terminal it writes a log, kept short."""
    global log
    with suppress(AttributeError, OSError):
        # Else sizes of windows and icons are those of a small screen, blown up.
        user32.SetProcessDpiAwarenessContext(HANDLE(-4))
    shell32.SetCurrentProcessExplicitAppUserModelID(ctypes.c_wchar_p("wrecks-code.SlideReplay"))
    if PACKED:
        file = data / "log.txt"
        with suppress(OSError):
            if file.stat().st_size > 1e6:
                file.replace(data / "log-before.txt")
        sys.stdout = sys.stderr = log = log_file(file)
        print(f"\n{time.strftime('%Y-%m-%d %H:%M:%S')} Slide Replay starts, on Windows {BUILD}", flush=True)
    if said := os.environ.pop("SLIDE_REPLAY_SAID", ""):
        tell(*json.loads(said))
    if before := os.environ.pop("SLIDE_REPLAY_AFTER", ""):
        if handle := kernel32.OpenProcess(0x100000, False, int(before)):
            kernel32.WaitForSingleObject(handle, 60000)
            kernel32.CloseHandle(handle)


def leave():
    """Ends the service like systemd does on Linux: what is recorded is finished first."""
    _thread.interrupt_main(signal.SIGTERM)


def myself(*asked):
    """How to start this app once more. Installed it is a program of its own, otherwise a script of Python."""
    if PACKED:
        return [sys.executable, *asked]
    return [sys.executable, *sys.orig_argv[1:len(sys.orig_argv) - len(sys.argv) + 1], *asked]


def start(*asked, **environment):
    """Starts the app in a process of its own that stays when this one ends."""
    subprocess.Popen(myself(*asked), env={**os.environ, **environment}, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, close_fds=True)


def begin_again():
    """The same app from the beginning. The new one waits until this one is gone."""
    if Tray.now:
        Tray.now.notice(REMOVE)
    # What was just said would go with the icon, so the new one says it.
    start(*sys.argv[1:], SLIDE_REPLAY_AFTER=str(os.getpid()), SLIDE_REPLAY_SAID=json.dumps(last_said) if last_said else "")
    os._exit(0)
