#!/bin/bash

CONF_FILE="$HOME/.config/hypr/hyprpaper.conf"
SCRIPT_DIR="$HOME/.config/hypr/scripts"
WALLPAPER_DIR="$HOME/.config/hypr/wallpapers"
MODE_FILE="$HOME/.config/hypr/theme_mode"

PY_BIN="python3"
if [ -x "$SCRIPT_DIR/.venv/bin/python" ]; then
    PY_BIN="$SCRIPT_DIR/.venv/bin/python"
fi

# --- STARTUP MODE ---
if [ "$1" == "--startup" ]; then
    MODE="cyberdeck"
    if [ -f "$MODE_FILE" ]; then
        MODE=$(tr -d '[:space:]' < "$MODE_FILE" | tr '[:upper:]' '[:lower:]')
    fi

    VARIANT="dark"
    [ "$MODE" = "light" ] && VARIANT="light"

    SKIN=$(jq -r '.skin // "hacker"' "$HOME/.config/quickshell/settings.json" 2>/dev/null)
    case "$SKIN" in
        space) PREFIX="blackhole"; GEN="gen_blackhole_wall.py" ;;
        abyss) PREFIX="submarine"; GEN="gen_submarine_wall.py" ;;
        *)     PREFIX="circuit";   GEN="gen_circuit_wall.py" ;;
    esac

    "$PY_BIN" "$SCRIPT_DIR/$GEN" --mode both --out-dir "$WALLPAPER_DIR" >/dev/null 2>&1 || true

    if [ -f "$CONF_FILE" ]; then
        LAST_WALL=$(grep '^\$wall =' "$CONF_FILE" | cut -d'=' -f2 | xargs)
    fi

    if [ -z "$LAST_WALL" ] || [ ! -f "$LAST_WALL" ] || [[ "$(basename "$LAST_WALL")" =~ ^(circuit|blackhole|submarine)_ ]]; then
        LAST_WALL="$WALLPAPER_DIR/${PREFIX}_${VARIANT}.png"
    fi

    if [ -f "$LAST_WALL" ]; then
        cat << EOCONF > "$CONF_FILE"
\$wall = $LAST_WALL
preload = \$wall
wallpaper = eDP-1,\$wall
splash = 0
EOCONF
        quickshell ipc call wallpaper reload >/dev/null 2>&1 || true
        "$SCRIPT_DIR/colr.sh" "$LAST_WALL"
    fi
    exit 0
fi

# --- DETECT INPUT FILE (Handles spaces with or without quotes) ---
TARGET_FILE=""

if [ -n "$1" ] && [ -f "$1" ]; then
    TARGET_FILE="$1"
fi

if [ -z "$TARGET_FILE" ] && [ -n "$*" ]; then
    ALL_ARGS="$*"
    if [ -f "$ALL_ARGS" ]; then
        TARGET_FILE="$ALL_ARGS"
    fi
fi

if [ -z "$TARGET_FILE" ] && [ $# -gt 0 ]; then
    for arg in "$@"; do
        if [ -f "$arg" ]; then
            TARGET_FILE="$arg"
            break
        fi
    done
fi

# --- IF TARGET FILE FOUND: APPLY AS WALLPAPER ---
if [ -n "$TARGET_FILE" ] && [ -f "$TARGET_FILE" ]; then
    NEW_WALLPAPER=$(realpath "$TARGET_FILE")

    mkdir -p "$(dirname "$CONF_FILE")"
    cat << EOCONF > "$CONF_FILE"
\$wall = $NEW_WALLPAPER
preload = \$wall
wallpaper = eDP-1,\$wall
splash = 0
EOCONF

    quickshell ipc call wallpaper reload >/dev/null 2>&1 || true
    "$SCRIPT_DIR/colr.sh" "$NEW_WALLPAPER"
    notify-send "Wallpaper & Theme Updated" "Set to: $(basename "$NEW_WALLPAPER")"
    exit 0
fi

# --- IF NO ARGUMENTS: LAUNCH THUNAR AT WALLPAPERS FOLDER ---
notify-send "Wallpaper Selector" "Right-click any image in Thunar and choose 'Set as Wallpaper & Theme'"
thunar "$WALLPAPER_DIR" &
