#!/bin/sh
# Packs the addon as it was last committed: SlideUI-<version>.zip and what is new in it, notes.md.
#   tools/pack.sh <folder> [version]     The version stops it unless SlideUI.toc has the same.
#   TESTERS=1 tools/pack.sh <folder>     also the empty addon that brings along what was saved under the old name
set -e
stop() { echo "Nothing was packed: $1" >&2; exit 1; }
[ -n "$1" ] || stop "say into which folder."
mkdir -p "$1"
out=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")/.." && pwd)
version=$(git -C "$here" show HEAD:./SlideUI/SlideUI.toc | tr -d '\r' | sed -n 's/^## Version: //p')
[ -z "$2" ] || [ "$2" = "$version" ] || stop "this is version $version, not $2."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$here" show HEAD:./CHANGELOG.md | awk -v head="## $version" '$0 == head { on = 1; next } /^## / { on = 0 } on' | sed '/./,$!d' > "$out/notes.md"
[ -s "$out/notes.md" ] || stop "CHANGELOG.md says nothing about $version."
git -C "$here" archive HEAD SlideUI | tar -x -C "$work"
git -C "$here" show HEAD:LICENSE > "$work/SlideUI/LICENSE"
[ -z "$TESTERS" ] || git -C "$here" archive HEAD former | tar -x --strip-components=1 -C "$work"
rm -f "$out/SlideUI-$version.zip"
(cd "$work" && zip -qrX "$out/SlideUI-$version.zip" -- *)
echo "$out/SlideUI-$version.zip"
