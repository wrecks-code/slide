#!/bin/bash
# Prints every global, namespaced function and method we use that the game's own code doesn't know. The simulator answers
# to anything, so a wrong name only shows here. names.sh <clone of the game's interface code>
src=${1:?folder with Interface/AddOns}
addon=$(dirname "$(readlink -f "$0")")/../SlideUI
docs=Interface/AddOns/Blizzard_APIDocumentationGenerated
api=$(git -C "$src" grep -hoP 'Name = "\K\w+' HEAD -- $docs | sort -u)
unknown() { comm -23 <(sort -u) <(sort -u - <<<"$1"); }
for file in "$addon"/*.lua; do luajit -bl "$file"; done | grep -oP 'GGET.*; "\K[^"]+' \
    | unknown "$api"$'\n'"$(git -C "$src" grep -hoP '(?<![.:\w])[A-Za-z_]\w+' HEAD -- Interface)"
grep -ohP '\b(C_\w+|\w+Util)\.\w+' "$addon"/*.lua \
    | unknown "$(git -C "$src" grep -hoP '\b(C_\w+|\w+Util)\.\w+' HEAD -- Interface)" | while read -r name; do grep -qx "${name#*.}" <<<"$api" || echo "$name"; done
grep -ohP '[\w\]\)]:\K[A-Z]\w+(?=\()' "$addon"/*.lua \
    | unknown "$api"$'\n'"$(git -C "$src" grep -hoP ':\K[A-Z]\w+(?=\()|function \w+[:.]\K\w+' HEAD -- Interface)"
