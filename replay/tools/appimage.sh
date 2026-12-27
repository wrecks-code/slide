#!/bin/bash
# Slide Replay in one file, with everything it needs: tools/appimage.sh <folder> [<AppImage runtime> [<version>]]
# Needs Arch Linux, as in the container of .github/workflows/release.yml: programs and libraries come from its packages and bring
# their own glibc, so it doesn't matter which Linux they land on. Without a runtime it stops at the folder AppDir.
set -e
here=$(dirname "$(dirname "$(readlink -f "$0")")")
app=$1/AppDir; runtime=$2
rm -rf "$app"; mkdir -p "$app"/{bin,fallback,programs,lib,etc,share,licenses}
root=/usr/lib

# What is always ours, and what only stands in where the system has none: its own recorder fits its drivers best.
own=(ffmpeg ffprobe qrencode deep-filter python3)
others=(gpu-screen-recorder pgrep notify-send gio pactl)

wrapper() { # folder, program, lines before it starts
    cp -L "/usr/bin/$2" "$app/programs/$2"
    printf '%s\n' '#!/bin/sh' 'here=${0%/*}; here=${here%/*}' "$3" \
        "exec \"\$here/lib/ld-linux-x86-64.so.2\" --library-path \"\$here/lib\" --argv0 \"\$0\" \"\$here/programs/$2\" \"\$@\"" | sed '/^$/d' > "$app/$1/$2"
    chmod +x "$app/$1/$2"
}
for name in "${own[@]}"; do wrapper bin "$name"; done
for name in "${others[@]}"; do wrapper fallback "$name"; done
wrapper bin python3 'unset PYTHONPATH PYTHONHOME
export PYTHONNOUSERSITE=1 PYTHONDONTWRITEBYTECODE=1 GI_TYPELIB_PATH="$here/lib/girepository-1.0" GIO_MODULE_DIR="$here/lib/none"
for file in /etc/ssl/cert.pem /etc/pki/tls/certs/ca-bundle.crt /etc/ssl/certs/ca-certificates.crt /etc/ssl/ca-bundle.pem "$here/etc/cert.pem"; do
    [ -r "$file" ] && export SSL_CERT_FILE="${SSL_CERT_FILE:-$file}"
done'
# The drivers of AMD and Intel are ours, those of NVIDIA only exist on the system.
wrapper fallback gpu-screen-recorder 'export LIBVA_DRIVERS_PATH="$here/lib/dri" SPA_PLUGIN_DIR="$here/lib/spa-0.2" PIPEWIRE_MODULE_DIR="$here/lib/pipewire-0.3" PIPEWIRE_CONFIG_DIR="$here/share/pipewire"
export GBM_BACKENDS_PATH="$here/lib/gbm:/usr/lib64/gbm:/usr/lib/x86_64-linux-gnu/gbm:/usr/lib/gbm"
export __EGL_VENDOR_LIBRARY_DIRS="/etc/glvnd/egl_vendor.d:/usr/share/glvnd/egl_vendor.d:$here/share/glvnd/egl_vendor.d"'

# Python without what nobody needs here, and the three packages the app asks for.
version=$(python3 -c 'import sys; print(f"python{sys.version_info.major}.{sys.version_info.minor}")')
mkdir -p "$app/lib/$version/site-packages" "$app/lib/girepository-1.0"
tar -C "$root/$version" --exclude=__pycache__ --exclude=./site-packages --exclude=./test --exclude=./idlelib --exclude=./tkinter --exclude=./turtledemo \
    --exclude=./ensurepip --exclude='./config-*' -cf - . | tar -C "$app/lib/$version" -xf -
for package in cryptography cffi gi; do
    tar -C "$root/$version/site-packages" --exclude=__pycache__ -cf - "$package" | tar -C "$app/lib/$version/site-packages" -xf -
done
cp "$root/$version"/site-packages/_cffi_backend*.so "$app/lib/$version/site-packages/"
for name in GLib-2.0 GLibUnix-2.0 GObject-2.0 Gio-2.0 GioUnix-2.0 GModule-2.0 Dbusmenu-0.4; do cp "$root/girepository-1.0/$name.typelib" "$app/lib/girepository-1.0/"; done

# What is only loaded while it runs.
mkdir -p "$app"/lib/{gbm,dri,spa-0.2,pipewire-0.3} "$app/share/glvnd/egl_vendor.d"
cp -L "$root/ld-linux-x86-64.so.2" "$app/lib/"
for name in libc.so.6 libm.so.6 libdl.so.2 libpthread.so.0 librt.so.1 libresolv.so.2 libnss_dns.so.2 libnss_files.so.2 libEGL.so.1 libGL.so.1 libGLX.so.0 libOpenGL.so.0 \
    libGLdispatch.so.0 libEGL_mesa.so.0 libGLX_mesa.so.0 libgbm.so.1 libturbojpeg.so.0 libgirepository-2.0.so.0 libgio-2.0.so.0 libdbusmenu-glib.so.4 libva-drm.so.2 libva-x11.so.2 libX11-xcb.so.1; do
    cp -L "$root/$name" "$app/lib/"
done
cp -L "$root/gbm/dri_gbm.so" "$app/lib/gbm/"
for name in iHD i965; do [ ! -e "$root/dri/${name}_drv_video.so" ] || cp -L "$root/dri/${name}_drv_video.so" "$app/lib/dri/"; done
gallium=$(basename "$(readlink -f "$root/dri/radeonsi_drv_video.so")")
cp "$root/$gallium" "$app/lib/"
for name in radeonsi r600; do ln -s "../$gallium" "$app/lib/dri/${name}_drv_video.so"; done
for name in audioconvert audiomixer control support videoconvert; do cp -r "$root/spa-0.2/$name" "$app/lib/spa-0.2/"; done
for name in adapter client-device client-node metadata protocol-native rt session-manager; do cp "$root/pipewire-0.3/libpipewire-module-$name.so" "$app/lib/pipewire-0.3/"; done
mkdir "$app/share/pipewire"; cp /usr/share/pipewire/client.conf "$app/share/pipewire/"
cp /usr/share/glvnd/egl_vendor.d/50_mesa.json "$app/share/glvnd/egl_vendor.d/"
cp -L /etc/ssl/cert.pem "$app/etc/"

# Every library those ask for, and the ones those ask for.
find "$app/programs" "$app/lib" -type f \( -name '*.so*' -o -path '*/programs/*' \) ! -name 'ld-linux*' -print0 | xargs -0 -n 1 -P 8 ldd 2> /dev/null \
    | awk '$1 !~ /^\// && $2 == "=>" && $3 ~ /^\// {print $1, $3}' | sort -u | while read -r name file; do
    [ -e "$app/lib/$name" ] || cp -L "$file" "$app/lib/$name"
done
find "$app/lib" "$app/programs" -type f \( -name '*.so*' -o -path '*/programs/*' \) -exec chmod u+w {} + -exec strip --strip-unneeded {} + 2> /dev/null || true

# Whose work is in it, with its licence and where its source is.
find "$app/lib" "$app/programs" -type f -printf '%f\n' | sort -u > "$1/names"
{ for folder in /usr/lib /usr/bin /usr/lib/{dri,gbm,pulseaudio}; do sed "s|^|$folder/|" "$1/names"; done; echo /etc/ssl/cert.pem; } | xargs pacman -Qoq 2> /dev/null | sort -u > "$1/packages"
rm "$1/names"
{
    echo "Slide Replay is GPL-3.0, see slide-replay/LICENSE. The programs and libraries beside it are unchanged packages of Arch Linux, each under its own licence:"
    echo "the texts are in this folder. Their sources and how each was built: https://archlinux.org/packages/ and https://gitlab.archlinux.org/archlinux/packaging/packages"
    echo
    while read -r name; do LC_ALL=C pacman -Qi "$name" | awk -F ' *: *' '$1 == "Name" {n = $2} $1 == "Version" {v = $2} $1 == "URL" {sub(/^[^:]*: */, ""); u = $0} $1 == "Licenses" {l = $2} END {print n, v, "(" l ")", u}'; done < "$1/packages"
} > "$app/licenses/packages.txt"
while read -r name; do [ ! -d "/usr/share/licenses/$name" ] || cp -rL "/usr/share/licenses/$name" "$app/licenses/"; done < "$1/packages"
cp -r /usr/share/licenses/spdx "$app/licenses/" 2> /dev/null || true
rm "$1/packages"

cp -r "$here"/{app,addon,slide-replay,slide-replay.service,slide-replay.desktop,share-picker.sh,install.sh} "$app/"
[ -z "$3" ] || echo "$3" > "$app/app/version"
cp -r "$here/licenses" "$app/licenses/slide-replay"
[ ! -e "$here/../LICENSE" ] || cp "$here/../LICENSE" "$app/licenses/slide-replay/"
cp "$here/tools/AppRun" "$app/"
sed 's|^Exec=.*|Exec=AppRun|' "$here/slide-replay.desktop" > "$app/slide-replay.app.desktop"
cp "$here/app/icon.svg" "$app/slide-replay.svg"; ln -s slide-replay.svg "$app/.DirIcon"
du -sh "$app"

[ "$runtime" ] || exit 0
mksquashfs "$app" "$1/squashfs" -root-owned -noappend -quiet -no-progress -comp zstd -Xcompression-level 19 -b 1M
cat "$runtime" "$1/squashfs" > "$1/Slide-Replay-x86_64.AppImage"
rm "$1/squashfs"
chmod +x "$1/Slide-Replay-x86_64.AppImage"
ls -lh "$1/Slide-Replay-x86_64.AppImage"
