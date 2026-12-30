#!/bin/sh
# Which functions of the addon no script ever runs, each with its line. Takes the whole of test.sh.
here=$(dirname "$(readlink -f "$0")")
COVER=$(mktemp -d); export COVER
trap 'rm -rf "$COVER"' EXIT
bash "$here/test.sh" > /dev/null 2>&1
cat "$COVER"/* | sort -u > "$COVER.ran"
cd "$here/../SlideUI" || exit 1
for file in *.lua; do
    luajit -bl "$file" - 2>/dev/null | sed -n "s/^-- BYTECODE -- .*:\([0-9]*\)-[0-9]*$/${file%.lua}:\1/p"
done | sort -u | grep -v ':0$' > "$COVER.all"
echo "$(comm -12 "$COVER.all" "$COVER.ran" | wc -l) of $(wc -l < "$COVER.all") functions ran"
comm -23 "$COVER.all" "$COVER.ran" | sort -t: -k1,1 -k2,2n | while IFS=: read -r file line; do
    echo "$file.lua:$line $(sed -n "${line}p" "$file.lua" | sed 's/^ *//' | cut -c1-120)"
done
rm -f "$COVER.all" "$COVER.ran"
