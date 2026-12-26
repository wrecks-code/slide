#!/bin/sh
# Whether everything in the unpacked AppImage runs on this system, with nothing of its own beside a shell: tools/test_appimage.sh <folder>
set -e
app=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd)
export PATH="$app/bin:$PATH:$app/fallback"
ffmpeg -v error -f lavfi -i testsrc2=s=640x360 -f lavfi -i sine -t 2 -c:v libx264 -c:a aac -f mp4 -movflags frag_keyframe -y /dev/null
ffprobe -version | head -n 1
qrencode -t SVG -o - test > /dev/null
deep-filter --version
"$app/fallback/gpu-screen-recorder" --version
"$app/fallback/pgrep" -f test_appimage > /dev/null
"$app/fallback/notify-send" --version
"$app/fallback/pactl" --version | head -n 1
"$app/fallback/gio" version
python3 - <<'P'
import ctypes, ssl, sqlite3, sys, urllib.request
import cryptography.hazmat.primitives.asymmetric.x25519, gi
gi.require_version("Dbusmenu", "0.4")
from gi.repository import Dbusmenu, Gio, GLib
print("python", sys.version.split()[0], urllib.request.urlopen("https://wrecks-code.github.io/slide/").status)
for name in ("libEGL.so.1", "libGL.so.1", "libEGL_mesa.so.0", "libgbm.so.1", "libva-drm.so.2"):
    ctypes.CDLL(name)
P
# Nothing that is in it may come from the system: another version there would not fit.
missing=$(python3 - "$app" <<'P'
import subprocess, sys
from pathlib import Path
app = Path(sys.argv[1]); lost = set(); looked = 0
for file in [*(app / "lib").rglob("*.so*"), *(app / "programs").iterdir()]:
    if file.is_file() and not file.is_symlink():
        said = subprocess.run([app / "lib/ld-linux-x86-64.so.2", "--library-path", app / "lib", "--list", file], capture_output=True, text=True).stdout
        looked += "=>" in said
        lost |= {line.split()[0] for line in said.splitlines() if "=>" in line and not line.split("=>")[1].strip().startswith(f"{app}/")}
print(*sorted(lost) if looked > 100 else ["everything, nothing could be looked at"])
P
)
[ -z "$missing" ] || { echo "Not in it:" $missing; exit 1; }
python3 "$here/test_recorder.py" > "$app/result" 2>&1 || { grep -A 12 FAIL "$app/result"; exit 1; }
echo "$(grep -c ^ok "$app/result") checks of the recorder passed"
