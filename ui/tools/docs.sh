#!/bin/sh
# Draws docs/setup.webp and docs/curseforge.png anew. Needs luajit, rsvg-convert and ImageMagick.
set -e
here=$(dirname "$(readlink -f "$0")")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for name in "$here"/../SlideUI/*.tga; do file=${name##*/}; magick "$name" "$work/${file%.tga}.png"; done
printf '<fontconfig><include>/etc/fonts/fonts.conf</include><dir>%s</dir></fontconfig>' "$(readlink -f "$here/../SlideUI")" > "$work/fonts.conf"
place=$(SHOTS="$work/" luajit "$here/sim.lua" "$here/../SlideUI" "$here/welcome.lua" | tail -n 1)
wide=$(echo "$place" | cut -d ' ' -f 3)
high=$(echo "$place" | cut -d ' ' -f 4)
sed "0,/<svg[^>]*>/s//<svg xmlns=\"http:\/\/www.w3.org\/2000\/svg\" xmlns:xlink=\"http:\/\/www.w3.org\/1999\/xlink\" viewBox=\"$place\" width=\"$wide\" height=\"$high\">/" "$work/welcome.svg" > "$work/cut.svg"
FONTCONFIG_FILE="$work/fonts.conf" rsvg-convert -w 1000 "$work/cut.svg" -o "$work/setup.png"
magick "$work/setup.png" -background '#0e0f13' -flatten -quality 90 "$here/../docs/setup.webp"
for brand in "$here/../brand" "$here/../../brand"; do
    [ ! -d "$brand" ] || rsvg-convert -w 400 -h 400 "$brand/app-full.svg" -o "$here/../docs/curseforge.png"
done
