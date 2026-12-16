#!/usr/bin/env bash
# Toggle dimming of unfocused windows live (bound to SUPER+ALT+D).
# Uses `hyprctl eval` on Hyprland 0.55+ Lua configs (`hyprctl keyword` is a no-op there),
# falling back to `hyprctl keyword` on older versions.

set_dim() {
    if hyprctl eval "hl.config({ decoration = { dim_inactive = $1 } })" >/dev/null 2>&1; then
        return 0
    fi
    hyprctl keyword decoration:dim_inactive "$1" >/dev/null 2>&1
}

cur="$(hyprctl -j getoption decoration:dim_inactive 2>/dev/null | tr -d '\n' \
       | sed -n 's/.*"int"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p')"

if [ "$cur" = "1" ]; then
    set_dim false
    command -v notify-send >/dev/null 2>&1 && notify-send -t 1500 "[FOCUS_DIM]" "INACTIVE_PANES: FULL_BRIGHT"
else
    set_dim true
    command -v notify-send >/dev/null 2>&1 && notify-send -t 1500 "[FOCUS_DIM]" "INACTIVE_PANES: DIMMED"
fi
