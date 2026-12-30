#!/bin/sh
# Draws docs/curseforge.png of both addons anew. docs/setup.webp comes from site/tools/setup.py. Needs rsvg-convert and magick.
set -e
here=$(dirname "$(readlink -f "$0")")
# CurseForge shows it small and cuts nothing off, so the sign fills more of it than on a phone.
rsvg-convert -w 580 -h 580 "$here/../../brand/app-full.svg" | magick - -crop 400x400+90+87 +repage "$here/../docs/curseforge.png"
# The one of the small addon has the name below the sign, so nobody takes one for the other.
rsvg-convert -h 230 "$here/../../brand/sign.svg" > "$here/sign.png"
rsvg-convert -w 420 "$here/../../brand/name-replay.svg" | magick - -gravity west -chop 80x0 -trim +repage "$here/name.png" # without its own small sign
magick -size 400x400 xc:'#0e0f13' "$here/sign.png" -gravity north -geometry +0+45 -composite "$here/name.png" -gravity south -geometry +0+50 -composite "$here/../../replay/docs/curseforge.png"
rm "$here/sign.png" "$here/name.png"
