#!/bin/sh
# Screen-share picker for xdg-desktop-portal-hyprland (custom_picker_binary in ~/.config/hypr/xdph.conf).
# Just before the app asks for a window it leaves its title in this file. Then that window is the answer, or nothing.
wanted="$XDG_RUNTIME_DIR/slide-replay-pick"
if [ -f "$wanted" ] && [ $(( $(date +%s) - $(stat -c %Y "$wanted") )) -lt 10 ]; then
    title=$(cat "$wanted")
    rm -f "$wanted"
    id=$(printf '%s' "$XDPH_WINDOW_SHARING_LIST" | sed 's/\[HA>\]/\n/g; s/\[HE>\]/\n/g' \
        | awk -v want="$title" '{ split($0, a, /\[HC>\]/); split(a[2], b, /\[HT>\]/); if (b[2] == want) { print a[1]; exit } }')
    [ -n "$id" ] || exit 1
    echo "[SELECTION]/window:$id"
    exit 0
fi
# Everything else gets the usual picker.
exec hyprland-share-picker "$@"
