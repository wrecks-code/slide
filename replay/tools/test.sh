#!/bin/sh
# Every check at once. Needs luajit, node and python.
cd "$(dirname "$0")/.." || exit
results=$(mktemp -d); trap 'rm -r "$results"' EXIT
check() { name=$1; shift; { "$@" > "$results/$name" 2>&1 && echo ok || echo failed; } > "$results/$name.end" & }
check addon luajit tools/test_addon.lua
check rules node tools/test_rules.mjs
check targets node tools/test_targets.mjs
check firsts node tools/test_firsts.mjs
check practice node tools/test_practice.mjs
check film node tools/test_film.mjs
for file in tools/test_*.py; do [ -e "$file" ] && check "$(basename "$file" .py)" python3 "$file"; done
wait
for end in "$results"/*.end; do name=${end%.end}; echo "$(basename "$name"): $(cat "$end")"; [ "$(cat "$end")" = ok ] && tail -n 1 "$name" || cat "$name"; done
! grep -qx failed "$results"/*.end
