#!/bin/sh
# Writes what stays at the old address /gatefall-ui/ into a checkout of the repository wrecks-code.github.io, in place of the old page:
# a small page that leads to the new one, and one at the old address of the download that leads to the newest package.
#   tools/moved.sh <checkout>
# Nothing is committed there.
set -e
site=$(cd "$(dirname "$0")/.." && pwd)
[ -n "$1" ] && [ -e "$1/.git" ] || { echo "Nothing was written: name a checkout of wrecks-code.github.io, tools/moved.sh <checkout>." >&2; exit 1; }
git -C "$1" rm -rq --ignore-unmatch gatefall-ui # stops if something in there isn't committed
old=$1/gatefall-ui
mkdir -p "$old/img" "$old/download/GatefallUI-beta.zip"
cp "$site/tools/moved.html" "$old/index.html"
cp "$site/tools/moved-download.html" "$old/download/GatefallUI-beta.zip/index.html"
cp "$site/img/card.jpg" "$old/img/" # links that were shared before still fetch it from here
touch "$1/.nojekyll"
