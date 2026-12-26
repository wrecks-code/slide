#!/bin/sh
# Draws docs/curseforge.png anew. docs/setup.webp comes from site/tools/setup.py. Needs rsvg-convert.
set -e
here=$(dirname "$(readlink -f "$0")")
rsvg-convert -w 400 -h 400 "$here/../../brand/app-full.svg" -o "$here/../docs/curseforge.png"
