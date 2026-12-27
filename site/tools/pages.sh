#!/bin/sh
# Puts the finished page into a folder, as it goes online: the pages, the phone app as companion/, and the addon for those who tested it
# under its old name, which only old links still lead to. The other downloads are in the releases on GitHub; version and size of the addon are
# written into the page. Pages are taken as they were last committed, the addon as it was last released, so nobody gets what isn't out yet.
#   tools/pages.sh <new folder>
# Needs git, zip and curl. The addon is in ../ui and the phone app in ../replay/phone; SLIDE_UI and SLIDE_REPLAY name other folders for ui and replay.
set -e
export LC_ALL=C
stop() { echo "No page was written: $1" >&2; exit 1; }
at=HEAD
has() { git -C "$1" cat-file -e "$at:./$2" 2>/dev/null; }

[ -n "$1" ] || stop "say into which folder, tools/pages.sh <new folder>."
[ -z "$(ls -A "$1" 2>/dev/null)" ] || stop "$1 is not empty."
site=$(cd "$(dirname "$0")/.." && pwd)
ui=${SLIDE_UI:-$site/../ui}
replay=${SLIDE_REPLAY:-$site/../replay}
has "$ui" SlideUI/SlideUI.toc || stop "$ui has no addon, the folder SlideUI has to be committed there."
has "$replay" phone/index.html || stop "$replay has no phone app, the folder phone has to be committed there."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
page=$work/page
package=$work/package

# take <folder> <to> [what]
take() {
    from=$1 to=$2
    shift 2
    git -C "$from" archive -o "$work/part.tar" "$at" "$@"
    mkdir -p "$to"
    tar -xf "$work/part.tar" -C "$to"
}

take "$site" "$page" index.html replay phone style.css script.js explore.js img fonts
take "$replay/phone" "$page/companion"

at=$(git -C "$ui" tag --list "v*" --sort=-v:refname | head -n 1)
[ -n "$at" ] || stop "$ui has no release, a tag such as v0.7.1."
take "$ui" "$package" SlideUI
license=LICENSE
has "$ui" LICENSE || license=../LICENSE
git -C "$ui" show "$at:./$license" > "$package/SlideUI/LICENSE"
mkdir "$page/download"
(cd "$package" && zip -qrX "$work/SlideUI.zip" -- *) # as large as the one of the release
if has "$ui" former/GatefallUI; then
    take "$ui/former" "$package" GatefallUI
    (cd "$package" && zip -qrX "$page/download/SlideUI-beta.zip" -- *)
fi

about=$(tr -d '\r' < "$package/SlideUI/SlideUI.toc" | awk -F': *' -v size="$(wc -c < "$work/SlideUI.zip")" '
    /^## Interface:/ { split($2, games, ","); game = games[1] }
    /^## Version:/ { version = $2 }
    END {
        if (!game || version == "") exit 1
        printf "Version %s for patch %d.%d.%d, %.1f MB.", version, int(game / 10000), int(game / 100) % 100, game % 100, size / 1e6
    }') || stop "SlideUI.toc names no version or no patch."
# CurseForge names files once it has let the addon in. Its own page doesn't answer scripts, this one does.
curse=soon
curl -sf -m 20 https://api.cfwidget.com/1907500 | grep -q '"files":\[{' && curse=out
sed -e "s|<!-- beta -->|$about|" -e "s|data-curseforge=\"soon\"|data-curseforge=\"$curse\"|" "$page/index.html" > "$work/index.html"
grep -qF "$about" "$work/index.html" || stop "index.html has no place for the version, <!-- beta -->."
cp "$work/index.html" "$page/index.html"

mkdir -p "$1"
cp -R "$page/." "$1/"
echo "$about CurseForge: $curse."
