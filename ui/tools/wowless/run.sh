#!/bin/bash
# Runs the addon with the real interface code of Blizzard, Retail and WoW Forever, and prints FAIL for every error, ours or theirs:
# with everything switched on, freshly installed, and with the settings of the game on this computer. Without the addon there is
# none, so each one counts. Says nothing about where things lie. setup.sh comes first.
#   run.sh [folder of the addon]     KEEP=<folder> leaves the results there
here=$(dirname "$(readlink -f "$0")")
addon=$(readlink -f "${1:-$here/../../SlideUI}")
home=${SLIDE_WOWLESS:-$HOME/.local/share/slide/wowless}
[ -e "$home/built" ] || { echo "FAIL Blizzard's own code: wowless isn't built, run tools/wowless/setup.sh"; exit 1; }
out=${KEEP:-$(mktemp -d)}
[ -n "$KEEP" ] || trap 'rm -rf "$out"' EXIT
game=$(cat "$here/../../.wow" 2>/dev/null)
one() {
    product=$1 case=$2 name=$1-$2 folder=_retail_
    [ "$product" = wow ] || folder=_forever_
    rm -rf "${out:?}/$name" && mkdir -p "$out/$name/run"
    cp -r "$here/ASlideProbe" "$out/$name/"
    settings="$out/$name/ASlideProbe/settings.lua"
    case $case in
        all) { echo 'SlideUISettings = {welcomed = true, modules = {'; grep -oh 'ns.module({key = "[a-z]*"' "$addon"/*.lua | sed 's/.*"\(.*\)"/\1 = true,/' | sort -u; echo '}}'; } > "$settings" ;;
        own) cat "$(dirname "$game")/$folder"/WTF/Account/*/SavedVariables/SlideUI.lua > "$settings" 2>/dev/null || return ;;
        *) : > "$settings" ;;
    esac
    timeout 300 docker run --rm --network none --cpus 2 --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$home/src:/workspaces/wowless:ro" \
        -v "$out/$name/ASlideProbe:/addons/ASlideProbe:ro" -v "$addon:/addons/SlideUI:ro" -v "$out/$name/run:/run1" -w /run1 slide-wowless sh -c \
        "ln -s /workspaces/wowless/build build; ln -s /workspaces/wowless/data data; build/wowless_$product run -p $product -a /addons/ASlideProbe -a /addons/SlideUI \
        -s clicks,combat,update,enterleave,loot,macrotext,bindings,slashcmds,emotes,events" > "$out/$name/log.txt" 2>&1
    luajit "$here/read.lua" "$out/$name" "$product" "$case"
}
if [ -n "$game" ]; then
    for product in wow wowf; do
        installed=$(awk -F'|' -v want=$product 'NR == 1 { for (i = 1; i <= NF; i++) { if ($i ~ /^Version/) v = i; if ($i ~ /^Product/) p = i } } $p == want { sub(/.*\./, "", $v); print $v }' "$(dirname "$game")/.build.info" 2>/dev/null)
        known=$(sed -n "s/^build: '\(.*\)'/\1/p" "$home/src/data/products/$product/build.yaml")
        [ -z "$installed" ] || [ "$installed" = "$known" ] || echo "NOTE the game is at build $installed, wowless at $known: see tools/wowless/setup.sh"
    done
fi
for product in wow wowf; do for case in all fresh own; do one $product $case > "$out/$product-$case.txt" & done; done
wait
cat "$out"/*.txt
! grep -q '^FAIL' "$out"/*.txt
