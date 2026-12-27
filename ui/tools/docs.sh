#!/bin/sh
# Draws docs/curseforge.png anew. docs/setup.webp comes from site/tools/setup.py. Needs rsvg-convert and magick.
set -e
here=$(dirname "$(readlink -f "$0")")
# CurseForge shows it small and cuts nothing off, so the sign fills more of it than on a phone.
rsvg-convert -w 580 -h 580 "$here/../../brand/app-full.svg" | magick - -crop 400x400+90+87 +repage "$here/../docs/curseforge.png"
