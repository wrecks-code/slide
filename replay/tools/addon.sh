#!/bin/sh
# Packs the small addon as it was last committed: SlideReplay-<its version>.zip and what is new in it, addon-notes.md.
#   tools/addon.sh <folder>
set -e
stop() { echo "Nothing was packed: $1" >&2; exit 1; }
[ -n "$1" ] || stop "say into which folder."
mkdir -p "$1"
out=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")/.." && pwd)
version=$(git -C "$here" show HEAD:./addon/SlideReplay/SlideReplay.toc | tr -d '\r' | sed -n 's/^## Version: //p')
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$here" show HEAD:./docs/addon-changes.md | awk -v head="## $version" '$0 == head { on = 1; next } /^## / { on = 0 } on' | sed '/./,$!d' > "$out/addon-notes.md"
[ -s "$out/addon-notes.md" ] || stop "docs/addon-changes.md says nothing about $version."
git -C "$here" archive HEAD:replay/addon SlideReplay | tar -x -C "$work"
git -C "$here" show HEAD:LICENSE > "$work/SlideReplay/LICENSE"
rm -f "$out/SlideReplay-$version.zip"
(cd "$work" && zip -qrX "$out/SlideReplay-$version.zip" -- *)
echo "$out/SlideReplay-$version.zip"
