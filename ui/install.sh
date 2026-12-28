#!/bin/sh
# Copies the addon into WoW. WOW is the game's _retail_ or _forever_ folder, or a file .wow beside this holds its path. New files need WoW closed, otherwise a /reload is enough.
set -e
stop() { echo "$1" >&2; exit 1; }
here=$(dirname "$(readlink -f "$0")")
WOW="${WOW:-$(cat "$here/.wow" 2>/dev/null || true)}"
[ -d "$WOW/Interface" ] || stop "Set WOW to the game's _retail_ folder."
target="$WOW/Interface/AddOns/SlideUI"
# The addon under its old name makes room for an empty one that brings along what it saved. It stays until you delete it.
old="$WOW/Interface/AddOns/GatefallUI"
move=
if [ -d "$old" ]; then
    diff -rq "$here/former/GatefallUI" "$old" >/dev/null || move=1
elif [ ! -d "$target" ]; then
    for file in "$WOW"/WTF/Account/*/SavedVariables/GatefallUI.lua; do [ ! -e "$file" ] || move=1; done
fi
if [ -n "$move" ]; then
    [ ! -L "$old" ] && [ ! -e "$old/.git" ] || stop "$old is a link or a repository. Take it out of there first."
fi
# Retail and WoW Forever are two games: only the one in this folder counts.
running() {
    for one in $(pgrep -if 'wow\.exe'); do
        case "$(readlink "/proc/$one/cwd")" in
            "$(readlink -f "$WOW")"*) return 0 ;;
            */_retail_* | */_forever_*) ;;
            *) return 0 ;;
        esac
    done
    return 1
}
if running; then
    [ -z "$move" ] || stop "WoW is running and the addon gets its new name: close WoW first."
    for file in "$here"/SlideUI/*; do
        [ -e "$target/${file##*/}" ] || stop "WoW is running and ${file##*/} is new: close WoW first."
    done
fi
mkdir -p "$target"
rsync -a --delete "$here/SlideUI/" "$target/"
if [ -n "$move" ]; then
    mkdir -p "$old"
    rsync -a --delete "$here/former/GatefallUI/" "$old/"
fi
# The game knows better than our imitation of it. It writes this down at a /reload or logout.
if command -v luajit >/dev/null; then
    luajit "$here/tools/noted.lua" "$WOW"/WTF/Account/*/SavedVariables/SlideUI.lua || true
fi
