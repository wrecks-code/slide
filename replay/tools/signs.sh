#!/bin/sh
# Draws every icon of the app, the phone app and the addon from ../brand. BRAND names another folder.
# Needs rsvg-convert and magick.
set -e
cd "$(dirname "$(readlink -f "$0")")/.."
brand=${BRAND:-../brand}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
draw() { rsvg-convert -w "$2" -h "$3" "$brand/$1.svg" -o "$4"; }
inside() { sed -e 's/^<svg[^>]*>//' -e 's/<\/svg>$//' "$1"; }
# WoW reads pictures from the top down, 32 bit and not packed.
wow() { magick "$1" -background none -gravity west -extent "$2" -orient TopLeft -type TrueColorAlpha -depth 8 -compress None "addon/SlideReplay/$3.tga"; }

cp "$brand"/icon.svg app/icon.svg
cp "$brand"/name-replay.svg app/name.svg
cp "$brand"/sign.svg app/sign.svg
cp "$brand"/slide-brush.woff2 app/slide-brush.woff2
cp "$brand"/name-companion.svg phone/name.svg
cp "$brand"/stroke.svg app/stroke.svg
cp "$brand"/stroke.svg phone/stroke.svg

# While it records, a camera stands in the corner: another shape, so it can be told without its colour. The sign makes room for it.
camera='<rect x="30.5" y="42.5" width="22.5" height="18" rx="3.2"'
lens='<path d="M54.7 49.6L61.7 43.6V59.4L54.7 53.4z" stroke-linejoin="round"'
{
    echo '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
    echo "<mask id=\"room\"><path d=\"M0 0h64v64H0z\" fill=\"#fff\"/>$camera stroke=\"#000\" stroke-width=\"8.4\" stroke-linejoin=\"round\"/>$lens stroke=\"#000\" stroke-width=\"9.6\"/></mask>"
    echo '<g mask="url(#room)">'
    inside "$brand/icon.svg" | sed 's/translate(32 32) scale(0.95)/translate(29.5 29.5) scale(0.87)/'
    echo '</g>'
    echo "<g stroke=\"#0e0f13\" fill=\"#0e0f13\">$camera stroke-width=\"3.2\" stroke-linejoin=\"round\"/>$lens stroke-width=\"4.4\"/></g>"
    echo "<g fill=\"#f1f3f7\">$camera/>$lens stroke-width=\"1.6\" stroke=\"#f1f3f7\"/></g>"
    echo '</svg>'
} > app/recording.svg

draw app 192 192 phone/icon-192.png
draw app 512 512 phone/icon-512.png
# Phones cut their own corners.
draw app-full 512 512 phone/icon-full.png
draw app-full 180 180 phone/icon-apple.png
# Android draws the small sign in the status bar in one colour, so only its shape counts.
draw sign-white 96 96 phone/sign.png

draw app 64 64 "$work/icon.png"
wow "$work/icon.png" 64x64 icon
rsvg-convert -h 64 "$brand/name-replay.svg" -o "$work/name.png"
wow "$work/name.png" 512x64 name

# Windows: the program, and its icon beside the clock, in the sizes Windows asks for.
ico() { # picture, name, sizes
    picture=$1 name=$2; shift 2
    for size; do rsvg-convert -w "$size" -h "$size" "$picture" -o "$work/$size.png"; done
    (cd "$work" && magick $(printf '%s.png ' "$@") all.ico) && mv "$work/all.ico" "windows/$name.ico"
}
ico "$brand/app.svg" icon 16 20 24 32 40 48 64 256
ico app/recording.svg recording 16 20 24 32 40 48
