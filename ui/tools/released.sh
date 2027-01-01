#!/bin/sh
# Takes the addon out of a release on GitHub: SlideUI-<version>.zip and what is new in it, notes.md. Needs gh, jq and unzip.
#   tools/released.sh <version> <folder>
set -e
stop() { echo "Not taken: $1" >&2; exit 1; }
[ -n "$2" ] || stop "say which version and into which folder."
repo=${GITHUB_REPOSITORY:-wreckscode/slide}
mkdir -p "$2"
about=$(gh release view "ui-v$1" -R "$repo" --json body,isDraft)
[ "$(printf "%s\n" "$about" | jq .isDraft)" = false ] || stop "$1 isn't released yet."
printf "%s\n" "$about" | jq -r .body | tr -d '\r' | awk '/^## / { on = $0 == "## What is new in Slide UI"; next } on' | sed '/./,$!d' > "$2/notes.md"
[ -s "$2/notes.md" ] || stop "the release says nothing about Slide UI."
gh release download "ui-v$1" -R "$repo" -p SlideUI.zip -O "$2/SlideUI-$1.zip" --clobber
inside=$(unzip -p "$2/SlideUI-$1.zip" SlideUI/SlideUI.toc | tr -d '\r' | sed -n 's/^## Version: //p')
[ "$inside" = "$1" ] || stop "the addon in it is $inside, not $1."
