#!/bin/bash
source "$HOME/.config/hypr/scripts/lingo.sh"
if pgrep -x rofi >/dev/null 2>&1; then
    killall -9 rofi
else
    # Ensure Flatpak export directories are in XDG_DATA_DIRS
    export XDG_DATA_DIRS="${HOME}/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    export LD_PRELOAD="${HOME}/.local/lib/librofi_prime.so:${LD_PRELOAD}"
    rofi -show drun -theme-str "entry { placeholder: \"$(lingo launchHint)\"; }"
fi
