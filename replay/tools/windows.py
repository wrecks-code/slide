#!/usr/bin/env python3
"""Slide Replay as one installer for Windows, with everything it needs: python tools\\windows.py <folder> [<version>]

Runs on Windows with Visual Studio (C++) and Inno Setup 6, as on the machines of GitHub Actions. What comes from others is loaded from
where they publish it, and only taken if it is exactly the file that was looked at."""
import hashlib
import os
import re
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path
from urllib.request import Request, urlopen

HERE = Path(__file__).resolve().parent.parent
PROGRAMS = Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)"))
FILES = "https://files.pythonhosted.org/packages"

# What goes along: where it comes from, its sum, its licence and where its source is.
PARTS = {
    "python": ("https://www.python.org/ftp/python/3.14.11/python-3.14.11-embed-amd64.zip", "52b9775fe08eb7344068fb2ea161482cd78fdccbbe921603271cd60aaaec5964",
               "Python 3.14.11", "PSF-2.0", "https://www.python.org/downloads/release/python-31411/"),
    "ffmpeg": ("https://github.com/GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-essentials_build.7z", "835b9a733445ba7a56a37a26cf7bde84e2f3ce7da2a8ec984276bb2abb1b922c",
               "FFmpeg 9.1, built by gyan.dev", "GPL-3.0", "https://github.com/FFmpeg/FFmpeg/tree/n9.1, the libraries in it: ffmpeg/README.txt, how it was built: https://www.gyan.dev/ffmpeg/builds/"),
    "deep-filter": ("https://github.com/Rikorose/DeepFilterNet/releases/download/v0.5.6/deep-filter-0.5.6-x86_64-pc-windows-msvc.exe", "75e11fa16445f560cb6b021521ddb89e89270d13b83089705d98776f58fd7915",
                    "DeepFilterNet 0.5.6", "MIT or Apache-2.0", "https://github.com/Rikorose/DeepFilterNet/tree/v0.5.6"),
    "deep-filter-mit": ("https://raw.githubusercontent.com/Rikorose/DeepFilterNet/v0.5.6/LICENSE-MIT", "24e6bb09c928af8d8e56268082f87413247ce36b39dd5d33add2f9893968065e", None, None, None),
    "deep-filter-apache": ("https://raw.githubusercontent.com/Rikorose/DeepFilterNet/v0.5.6/LICENSE-APACHE", "1eaee808c5fb6b4e895ba30425285a5cdc5dd25bba2cd230f264c2200c331aec", None, None, None),
    "cryptography": (f"{FILES}/18/83/bf4889a36372945397435ab22b9129de03c8c3c6ae5f511fdb160e97797f/cryptography-51.0.1-cp311-abi3-win_amd64.whl", "4cff43c6fde29acf0466adca952a9be5832e08fc4486d2e2bc500578b15c4854",
                     "cryptography 51.0.1, with OpenSSL", "Apache-2.0 or BSD-3-Clause, OpenSSL: Apache-2.0", "https://github.com/pyca/cryptography/tree/51.0.1"),
    "cffi": (f"{FILES}/a7/06/1c3e01e3ba14c39f6d10bfbac52753b7e22259e38088e5cfe1d704918690/cffi-2.1.1-cp314-cp314-win_amd64.whl", "3222ba5d678f80a030e6afbcc33dc1ae5cb45facabb61cee2c7016b8432fde48",
             "cffi 2.1.1", "MIT-0", "https://github.com/python-cffi/cffi/tree/v2.1.1"),
    "pycparser": (f"{FILES}/b6/ae/315bbeee126a769cbde43cf4908acb4b40408d8bf8bbf334dd7368d8dadf/pycparser-3.12-py3-none-any.whl", "a076f3f489b39b43ed13563a1dafe42447445bec2e294154ec5c57fcdda4c85e",
                  "pycparser 3.12", "BSD-3-Clause", "https://github.com/eliben/pycparser/tree/release_v3.12"),
    "segno": (f"{FILES}/d6/02/12c73fd423eb9577b97fc1924966b929eff7074ae6b2e15dd3d30cb9e4ae/segno-1.6.6-py3-none-any.whl", "28c7d081ed0cf935e0411293a465efd4d500704072cdb039778a2ab8736190c7",
              "segno 1.6.6", "BSD-3-Clause", "https://github.com/heuer/segno/tree/1.6.6"),
    "certifi": (f"{FILES}/6d/39/5eec3296860b94ac20bb8ed807725b88f6adfab3f343df592afd975f5f86/certifi-2026.11.20-py3-none-any.whl", "7422df25243767b9877031a2248cb14d09ddac9beee846f4cef3d5c9191d488f",
                "certifi 2026.11.20, the certificates Mozilla trusts", "MPL-2.0", "https://github.com/certifi/python-certifi/tree/2026.11.20"),
}


def load(name, folder):
    """The file of a part. It is kept, so a second run needs no network."""
    address, wanted = PARTS[name][:2]
    file = folder / address.rsplit("/", 1)[1]
    # Now and then one of them is too busy for a moment.
    for left in (3, 2, 1, 0):
        if file.exists():
            break
        try:
            with urlopen(Request(address, headers={"User-Agent": "Mozilla/5.0"}), timeout=300) as answer:
                file.write_bytes(answer.read())
        except OSError:
            if not left:
                raise
            time.sleep(10)
    found = hashlib.sha256(file.read_bytes()).hexdigest()
    if found != wanted:
        file.unlink()
        sys.exit(f"{file.name} is another file than expected: {found}")
    return file


def compiler():
    """What the compiler of Visual Studio needs to be found."""
    where = subprocess.run([PROGRAMS / "Microsoft Visual Studio/Installer/vswhere.exe", "-latest", "-products", "*", "-requires",
                            "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath"], capture_output=True, text=True, check=True).stdout.strip()
    said = subprocess.run(f'"{where}\\VC\\Auxiliary\\Build\\vcvars64.bat" >nul && set', shell=True, capture_output=True, text=True, check=True).stdout
    return dict(line.split("=", 1) for line in said.splitlines() if "=" in line)


def numbers_of(version):
    """Windows wants four numbers, whatever else stands in a version."""
    return (re.findall(r"\d+", version) + ["0"] * 4)[:4]


def compile(work, out, version):
    """Our two programs. They need nothing beside them, no runtime of Visual C++ either."""
    out.mkdir(parents=True, exist_ok=True)
    environment, source = compiler(), HERE / "windows"
    numbers = ",".join(numbers_of(version))
    dll = "python" + "".join(re.search(r"python-(\d+)\.(\d+)", PARTS["python"][0]).groups()) + ".dll"

    def build(name, code, about, *how, icon=False, libraries=()):
        run = lambda *command: subprocess.run([shutil.which(command[0], path=environment["Path" if "Path" in environment else "PATH"]), *command[1:]], env=environment, cwd=work, check=True)
        run("rc.exe", "/nologo", *(["/d", "ICON=\"icon.ico\"", "/i", str(source)] if icon else []), "/d", f"NUMBERS={numbers}", "/d", f'VERSION="{version}"', "/d", f'ABOUT="{about}"', "/fo", f"{code}.res", str(source / "program.rc"))
        run("cl.exe", "/nologo", "/std:c++20", "/EHsc", "/O2", "/MT", "/W3", "/utf-8", "/DUNICODE", "/D_UNICODE", "/D_CRT_SECURE_NO_WARNINGS", *how, str(source / f"{code}.cpp"), f"{code}.res",
            f"/Fe:{out / name}", "/link", "/MANIFEST:EMBED", f"/MANIFESTINPUT:{source / 'program.manifest'}", *libraries)
    build("slide-capture.exe", "capture", "Slide Replay records", libraries=("windowsapp.lib", "d3d11.lib", "dxgi.lib", "d3dcompiler.lib", "dwmapi.lib", "mmdevapi.lib", "user32.lib", "gdi32.lib"))
    build("Slide Replay.exe", "start", "Slide Replay", f'/DPYTHON=L"{dll}"', icon=True, libraries=("/SUBSYSTEM:WINDOWS", "user32.lib"))


def unpack(archive, folder, wanted=lambda name: True):
    with zipfile.ZipFile(archive) as opened:
        opened.extractall(folder, [name for name in opened.namelist() if wanted(name)])


def gather(work, app, version):
    """The folder as it lies on the computer of whoever installs it."""
    parts = work / "parts"
    parts.mkdir(exist_ok=True)
    shutil.rmtree(app, ignore_errors=True)
    licenses, packages = app / "licenses", app / "python/packages"
    for folder in (app / "bin", packages, licenses):
        folder.mkdir(parents=True)

    unpack(load("python", parts), app / "python")
    pth = next((app / "python").glob("python3*._pth"))
    pth.write_text(f"{pth.stem}.zip\n.\npackages\n")
    shutil.copy(app / "python/LICENSE.txt", licenses / "Python.txt")
    for name in ("cryptography", "cffi", "pycparser", "segno", "certifi"):
        unpack(load(name, parts), packages)
        (licenses / name).mkdir()
        for text in packages.glob(f"{name}-*.dist-info/**/LICENSE*"):
            if text.is_file():
                shutil.copy(text, licenses / name)
        shutil.rmtree(next(packages.glob(f"{name}-*.dist-info")))
    # Commands of the packages, nobody calls them here.
    for folder in packages.glob("*.data"):
        shutil.rmtree(folder)

    subprocess.run(["7z", "x", "-y", f"-o{work / 'ffmpeg'}", load("ffmpeg", parts)], check=True, stdout=subprocess.DEVNULL)
    ffmpeg = next((work / "ffmpeg").glob("ffmpeg-*"))
    for name in ("ffmpeg.exe", "ffprobe.exe"):
        shutil.copy(ffmpeg / "bin" / name, app / "bin")
    (licenses / "ffmpeg").mkdir()
    for name in ("LICENSE", "README.txt"):
        shutil.copy(ffmpeg / name, licenses / "ffmpeg")
    shutil.copy(load("deep-filter", parts), app / "bin/deep-filter.exe")
    (licenses / "deep-filter").mkdir()
    for name in ("deep-filter-mit", "deep-filter-apache"):
        shutil.copy(load(name, parts), licenses / "deep-filter")

    compile(work, app / "bin", version)
    (app / "bin/Slide Replay.exe").rename(app / "Slide Replay.exe")
    # deep-filter needs a library of Microsoft that a new Windows doesn't have. Python brings the same one.
    for library in (app / "python").glob("vcruntime140*.dll"):
        shutil.copy(library, app / "bin")
    for program in (app / "bin").glob("*.exe"):
        needs = {found.decode().lower() for found in re.findall(rb"(?i)\b(?:vcruntime|msvcp|concrt|vcomp)\w*\.dll", program.read_bytes())}
        if missing := [name for name in needs if not (app / "bin" / name).exists()]:
            raise SystemExit(f"{program.name} needs {', '.join(missing)}, which a new Windows doesn't have")
    (app / "slide-replay.cmd").write_text('@"%~dp0python\\python.exe" -X utf8 "%~dp0slide-replay" %*\n')
    shutil.copy(HERE / "slide-replay", app)
    for folder in ("app", "addon"):
        shutil.copytree(HERE / folder, app / folder)
    # Without a number of its own the app never says that there is a newer one.
    if version != "0.0.0":
        (app / "app/version").write_text(f"{version}\n")
    (app / "windows").mkdir()
    for name in ("system.py", "icon.ico", "recording.ico"):
        shutil.copy(HERE / "windows" / name, app / "windows")
    shutil.copytree(HERE / "licenses", licenses / "slide-replay")
    shutil.copy(HERE.parent / "LICENSE", licenses / "slide-replay")
    (licenses / "packages.txt").write_text("Slide Replay is GPL-3.0, see slide-replay/LICENSE: https://github.com/wrecks-code/slide\n"
        "The programs beside it are unchanged and each under its own licence, the texts are in this folder:\n\n"
        + "".join(f"{name} ({licence}), source: {source}\n" for _, _, name, licence, source in PARTS.values() if name), encoding="utf-8")


def main():
    folder = Path(sys.argv[1]).resolve()
    version = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else "0.0.0"
    folder.mkdir(parents=True, exist_ok=True)
    if sys.argv[3:] == ["programs"]:
        return compile(folder, folder, version)
    gather(folder, folder / "app", version)
    subprocess.run([PROGRAMS / "Inno Setup 6/ISCC.exe", "/Qp", f"/DVersion={version}", f"/DNumbers={'.'.join(numbers_of(version))}", f"/DApp={folder / 'app'}", f"/O{folder}", HERE / "windows/setup.iss"], check=True)


if __name__ == "__main__":
    main()
