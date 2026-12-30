#!/bin/sh
# Links Slide Replay into the home folder, copies the addon into WoW and starts the service. Safe to run again.
# An installation from when it was called Kill Window is moved: matches, stars, notes, settings and what the addon saved.
# WOW is the game's _retail_ folder. Without it the usual places are searched.
set -e
here=$(dirname "$(readlink -f "$0")")
link() { mkdir -p "$(dirname "$2")"; ln -sfn "$here/$1" "$2"; }

# Command, package on Arch and what doesn't work without it. Nothing works without those that don't say.
check() {
    command -v "$1" > /dev/null && return
    packages="$packages $2"
    if [ "$3" ]; then lesser="$lesser
  $1: $3"; else needed="$needed $1"; fi
}
check gpu-screen-recorder gpu-screen-recorder
check ffmpeg ffmpeg
check pgrep procps-ng
check python3 python
check systemctl systemd
check deep-filter deepfilternet-cli "keyboard and noise stay in the sound of your microphone"
check notify-send libnotify "no message when something goes wrong"
check gio glib2 "videos can't be moved to the trash"
check qrencode qrencode "no phone can be paired for queue alerts"
check pactl libpulse "the settings don't say which microphone is the usual one"
if command -v python3 > /dev/null; then
    python3 -c 'import sys; sys.exit(sys.version_info < (3, 12))' || needed="$needed python3-3.12-or-newer"
    python3 -c 'import cryptography' 2> /dev/null || {
        packages="$packages python-cryptography"
        lesser="$lesser
  python-cryptography: no queue alerts on a paired phone"
    }
    python3 -c 'import gi; gi.require_version("Dbusmenu", "0.4")' 2> /dev/null || {
        packages="$packages python-gobject libdbusmenu-glib"
        lesser="$lesser
  python-gobject, libdbusmenu-glib: no icon in the bar"
    }
fi
install=
[ "$packages" ] && command -v pacman > /dev/null && install="
On Arch: sudo pacman -S --needed$packages"
if [ "$needed" ]; then
    echo "Missing:$needed. Install that, then run this again.$install"
    exit 1
fi

data=${SLIDE_REPLAY_DATA:-$HOME/.local/share/slide-replay}
former=$HOME/.local/share/kill-window
[ -e "$former" ] && [ "$(readlink -f "$former")" != "$(readlink -f "$data")" ] || former=
if [ "$former" ] && [ -e "$data" ]; then
    echo "There are two data folders, $former and $data. Nothing was changed. Keep the one with your matches and move the other one away, then run this again."
    exit 1
fi

wow=${WOW:-$(SLIDE_REPLAY_DATA=${former:-$data} python3 "$here/slide-replay" find)}
[ -d "$wow/_retail_" ] && wow=$wow/_retail_
packed=
[ -e "$here/AppRun" ] && packed=1
if [ ! -d "$wow" ] && [ "$packed" ] && [ -z "$WOW" ]; then
    wow= # the app finds it as soon as the game runs, or asks
elif [ ! -d "$wow" ]; then
    echo "World of Warcraft was not found${WOW:+ in $WOW}. Say where it is: WOW=\"/path/to/World of Warcraft/_retail_\" ./install.sh"
    exit 1
fi

idle() {
    systemctl --user is-active --quiet kill-window || return 0
    python3 -c 'import json, sys, urllib.request
now = json.load(urllib.request.urlopen(sys.argv[1], timeout=5))
sys.exit(any(now.get(what) for what in ("recording", "waiting", "saving")))' "http://127.0.0.1:${SLIDE_REPLAY_PORT:-47810}/api/status" 2> /dev/null
}

# Until the data is moved, whatever goes wrong leaves everything as it was.
move_data() {
    mkdir -p "$(dirname "$data")"
    if [ "$(stat -c %d "$former")" != "$(stat -c %d "$(dirname "$data")")" ]; then
        echo "$former is on another drive than $data. Nothing was changed."
        exit 1
    fi
    backup=$data-backup-$(date +%Y-%m-%d_%H-%M-%S)
    ran=$(systemctl --user is-active kill-window || true)
    trap 'rm -rf "$backup"; [ "$ran" != active ] || systemctl --user start kill-window; echo "The backup failed, so nothing was moved."' EXIT
    trap 'exit 1' INT TERM
    systemctl --user stop kill-window 2> /dev/null || [ "$ran" != active ]
    cp -a --reflink=auto "$former/." "$backup"
    [ "$(find "$former/" | wc -l)" = "$(find "$backup/" | wc -l)" ]
    mv "$former" "$data"
    trap - EXIT INT TERM
    ln -s "$data" "$former"
    echo "Your $(find "$data/matches" -name '*.json' 2> /dev/null | wc -l) matches are in $data now. A backup is in $backup."
}

# A copy of $1 in $2 with the new names. It keeps its age: the newest file tells which character was played last.
renamed() {
    sed 's/^KillWindowCompanion\(DB\|Options\)\{0,1\}\( =\|:\)/SlideReplay\1\2/' "$1" > "$2.new"
    touch -r "$1" "$2.new"
    mv "$2.new" "$2"
}

addons=${wow:-/nowhere}/Interface/AddOns
moving=$former
[ -L "$HOME/.local/bin/kill-window" ] || [ -d "$addons/KillWindowCompanion" ] && moving=1
if [ "$moving" ]; then
    if pgrep -f '[Ww]o[Ww]\.exe' > /dev/null; then
        echo "Close WoW first: Kill Window becomes Slide Replay, and WoW would write the old settings of the addon back. Nothing was changed."
        exit 1
    fi
    if ! idle; then
        echo "Kill Window is recording or saving a match, or doesn't answer. Run this again when it is done. Nothing was changed."
        exit 1
    fi
    [ "$former" ] && move_data
    systemctl --user stop kill-window 2> /dev/null || true
    systemctl --user disable kill-window 2> /dev/null || true
    for file in "$wow"/WTF/Account/*/SavedVariables/KillWindowCompanion.lua; do
        new=${file%/*}/SlideReplay.lua
        [ ! -e "$file" ] || [ -e "$new" ] || renamed "$file" "$new"
    done
    # An addon WoW doesn't know yet is on. Where the old one was off, the new one stays off.
    for file in "$wow"/WTF/Account/*/*/*/AddOns.txt; do
        if grep -qs '^KillWindowCompanion:' "$file" && ! grep -q '^SlideReplay:' "$file"; then renamed "$file" "$file"; fi
    done
    rm -rf "$addons/KillWindowCompanion"
    rm -f ~/.local/bin/kill-window ~/.config/systemd/user/kill-window.service ~/.config/systemd/user/*.wants/kill-window.service \
        ~/.local/share/applications/kill-window.desktop ~/.local/share/icons/hicolor/scalable/apps/kill-window.svg
fi
mkdir -p "$data"
before=$(cat "$data/wow" 2> /dev/null || true)
if [ "$wow" ]; then
    mkdir -p "$addons"
    echo "$wow" > "$data/wow"
    # 2.0 to 2.3 were numbers of its own, before it got the same as the app.
    number() { sed -n '/^## Version: *2\.[0-3]\./d; s/^## Version: *\([0-9.]*\).*/\1/p' "$1/SlideReplay/SlideReplay.toc" 2> /dev/null || true; }
    ours=$(number "$here/addon") theirs=$(number "$addons")
    # A newer one came from CurseForge and stays.
    if [ "$ours" = "$theirs" ] || [ "$(printf '%s\n%s\n' "$ours" "$theirs" | sort -V | tail -n 1)" = "$ours" ]; then
        rm -rf "$addons/SlideReplay"
        cp -r "$here/addon/SlideReplay" "$addons/"
    fi
fi

if [ "$packed" ]; then link AppRun ~/.local/bin/slide-replay; else link slide-replay ~/.local/bin/slide-replay; fi
link slide-replay.service ~/.config/systemd/user/slide-replay.service
link slide-replay.desktop ~/.local/share/applications/slide-replay.desktop
link app/icon.svg ~/.local/share/icons/hicolor/scalable/apps/slide-replay.svg
gtk-update-icon-cache -qft ~/.local/share/icons/hicolor 2> /dev/null || true

if [ "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
    conf=~/.config/hypr/xdph.conf
    picker=$(sed -n 's/^[^#]*custom_picker_binary *= *//p' "$conf" 2> /dev/null | tail -n 1 | sed "s|^~|$HOME|")
    if [ "$picker" ]; then
        if grep -q kill-window-pick "$picker" 2> /dev/null; then
            echo "Your own picker $picker still looks for kill-window-pick. Write slide-replay-pick there, or it asks which window to record before every match."
        elif ! grep -q slide-replay-pick "$picker" 2> /dev/null; then
            echo "Your own picker $picker asks which window to record before every match. The README says how to let it answer by itself, or choose \"Whole screen\" in the settings."
        fi
    else
        answer=n
        if [ -t 0 ]; then
            printf 'Record only the WoW window, without a question before every match? This sets custom_picker_binary in %s. [Y/n] ' "$conf"
            read -r answer
        fi
        case $answer in
            [nN]*) echo "Your desktop will ask once what may be recorded. A test recording in the settings gets that out of the way." ;;
            *)
                mkdir -p ~/.config/hypr
                printf 'screencopy {\n    custom_picker_binary = %s\n}\n' "$here/share-picker.sh" >> "$conf"
                systemctl --user try-restart xdg-desktop-portal-hyprland || true ;;
        esac
    fi
fi

running=$(systemctl --user is-active slide-replay || true)
systemctl --user daemon-reload
systemctl --user enable --now slide-replay
[ "$lesser" ] && echo "Works without these, but:$lesser$install"
if [ -z "$wow" ]; then
    echo "Slide Replay runs. It looks for World of Warcraft as soon as you start the game."
elif [ "$running" = active ] && [ "$before" != "$wow" ] && [ -z "$packed" ]; then
    echo "WoW is in $wow. Slide Replay knows it after: systemctl --user restart slide-replay"
else
    echo "Slide Replay runs, with WoW in $wow. Restart WoW once, so it finds the addon."
fi
