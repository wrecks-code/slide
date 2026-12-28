#!/bin/sh
# Gives a packed addon to CurseForge: tools/curseforge.sh <zip> <notes>. Without CURSEFORGE_TOKEN and CURSEFORGE_PROJECT it does nothing.
# Needs curl and jq. The patches come from SlideUI.toc, the numbers for them from CurseForge. WoW Forever (1.x) is left out until it has
# been tested: without "$1 >= 100000" it is in again.
set -e
if [ -z "$CURSEFORGE_TOKEN" ] || [ -z "$CURSEFORGE_PROJECT" ]; then
    echo "Not given to CurseForge: there is no token or no project."
    exit 0
fi
site=${CURSEFORGE_SITE:-https://wow.curseforge.com}
toc=$(dirname "$0")/../SlideUI/SlideUI.toc
version=$(tr -d '\r' < "$toc" | sed -n 's/^## Version: //p')
patches=$(tr -d '\r' < "$toc" | sed -n 's/^## Interface: //p' | tr ',' '\n' | awk '$1 >= 100000 { printf "%s\"%d.%d.%d\"", (n++ ? "," : ""), $1 / 10000, int($1 / 100) % 100, $1 % 100 }')
ask() { curl -sS --fail-with-body --retry 3 -H "X-Api-Token: $CURSEFORGE_TOKEN" "$@"; }
# CurseForge repeats a wrong token in its answer, so of that only the number is told.
all=$(ask "$site/api/game/versions" 2> /dev/null) || { echo "CurseForge doesn't take the token (error $(printf "%s\n" "$all" | jq -r '.errorCode? // "unknown"' 2> /dev/null)). A new one: https://authors.curseforge.com/#/settings/api-tokens" >&2; exit 1; }
known=$(printf "%s\n" "$all" | jq -c --argjson patches "[$patches]" '[.[] | select(.name as $name | $patches | index($name))]')
printf "%s\n" "$known" | jq -e --argjson patches "[$patches]" '$patches - map(.name) == []' > /dev/null || { echo "CurseForge doesn't know all of $patches yet." >&2; exit 1; }
# Always a release: the CurseForge app gives betas only to those who asked for them. That it is one stands in the description.
about=$(printf "%s\n" "$known" | jq -c --rawfile notes "$2" --arg name "Slide UI $version" \
    '{changelog: $notes, changelogType: "markdown", displayName: $name, gameVersions: map(.id), releaseType: "release"}')
ask --form-string "metadata=$about" -F "file=@$1" "$site/api/projects/$CURSEFORGE_PROJECT/upload-file"
echo
