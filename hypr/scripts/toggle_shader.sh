#!/usr/bin/env bash
source "$HOME/.config/hypr/scripts/lingo.sh"
# Toggle the cyberdeck CRT screen shader live (bound to SUPER+ALT+S).
#
# Hyprland 0.55+ with a hyprland.lua config rejects `hyprctl keyword` (it exits 0 but does
# nothing), so the change is applied through `hyprctl eval` + hl.config(). If `eval` is not
# available (older, hyprlang-based Hyprland) it falls back to `hyprctl keyword`.

hypr_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
shader_path="$hypr_dir/shaders/cyberdeck.frag"

notify() { command -v notify-send >/dev/null 2>&1 && notify-send -t 1500 "$(lingo nShader)" "$1"; }

set_shader() {
    local path="$1"
    # [==[ ... ]==] is a Lua long string, so odd characters in the path are safe
    if hyprctl eval "hl.config({ decoration = { screen_shader = [==[${path}]==] } })" >/dev/null 2>&1; then
        return 0
    fi
    hyprctl keyword decoration:screen_shader "$path" >/dev/null 2>&1
}

current="$(hyprctl -j getoption decoration:screen_shader 2>/dev/null | tr -d '\n' \
           | sed -n 's/.*"str"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"

case "$current" in
    *cyberdeck.frag*)
        set_shader ""
        notify "$(lingo nShaderOff)"
        ;;
    *)
        if [ ! -f "$shader_path" ]; then
            notify "ERR: shader missing ($shader_path)"
            exit 1
        fi
        set_shader "$shader_path"
        notify "$(lingo nShaderOn)"
        ;;
esac
