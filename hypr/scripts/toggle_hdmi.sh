#!/bin/bash
# Cycle external output:  off -> 4K@30 -> 1080p@60 -> off   (Hyprland Lua config, 0.55+)
# Everything is logged to /tmp/toggle_hdmi.log

LOG=/tmp/toggle_hdmi.log
exec >>"$LOG" 2>&1
echo "=== $(date '+%F %T') toggle_hdmi.sh started (pid $$) ==="

POS="1536x0"                       # eDP-1 logical width (2560 / 1.667)
state_file="/tmp/hdmi_monitor_state"
conf_file="$HOME/.config/hypr/hyprpaper.conf"

notify() {
    hyprctl eval "hl.notification.create({ text = \"TV Mode: $1\", timeout = 3000 })" >/dev/null 2>&1
    notify-send "TV Mode" "$1" >/dev/null 2>&1
}

hypr_log() { ls -t /run/user/"$(id -u)"/hypr/*/hyprland.log 2>/dev/null | head -n1; }
atomic_errors() {
    local f count
    f=$(hypr_log)
    [ -n "$f" ] || { echo 0; return; }
    count=$(grep -c "failed to commit" "$f" 2>/dev/null) || true
    echo "${count:-0}"
}

# ---- find the external output (any monitor that is not eDP) ---------------------------
OUTPUT=$(hyprctl monitors all | sed -n 's/^Monitor \([^ ]*\).*/\1/p' | grep -v '^eDP' | head -n1)
[ -z "$OUTPUT" ] && OUTPUT=HDMI-A-1     # connector can vanish after a kernel-level "off"
SYSFS=$(ls /sys/class/drm/card*-"$OUTPUT"/status 2>/dev/null | head -n1)
echo "output: $OUTPUT   sysfs: ${SYSFS:-none}"

# root helper (see hdmi-force-4k + sudoers rule). Rebuilds EDID override + forced-on connector.
HELPER=/usr/local/bin/hdmi-force-4k
kernel_status() {   # $1 = on | off
    sudo -n "$HELPER" "$1" \
        && echo "helper: $1 ok" \
        || { echo "helper: '$HELPER $1' failed (sudoers rule missing?)"; return 1; }
}

connector_healthy() {   # connected AND the EDID modes are really there
    [ -n "$SYSFS" ] || return 0
    [ "$(cat "$SYSFS" 2>/dev/null)" = "connected" ] \
        && grep -qE '^(1920x1080|3840x2160)' "$(dirname "$SYSFS")/modes" 2>/dev/null
}

is_enabled() { hyprctl monitors | grep -q "^Monitor $OUTPUT "; }

# ---- current state ---------------------------------------------------------------------
current_state=""
if command -v jq >/dev/null 2>&1; then
    info=$(hyprctl monitors -j | jq -r --arg o "$OUTPUT" \
        '.[] | select(.name==$o) | "\(.width)x\(.height) \(.refreshRate|floor)"')
    case "$info" in
        "")            current_state="off" ;;
        "3840x2160 "*) current_state="4k30" ;;
        "1920x1080 "*) current_state="1080p60" ;;
        *)             current_state="other" ;;
    esac
fi
[ -z "$current_state" ] && current_state=$(cat "$state_file" 2>/dev/null || echo off)
echo "current state: $current_state"

apply() {
    echo "eval: hl.monitor($1)"
    local out; out=$(hyprctl eval "hl.monitor($1)" 2>&1)
    echo "result: $out"
    if [ "$out" != "ok" ]; then notify "hyprctl eval failed: $out"; exit 1; fi
}

mode_ok() {
    command -v jq >/dev/null 2>&1 || return 0
    local want have
    want=$(echo "$1" | grep -o '[0-9]\+x[0-9]\+' | head -n1)
    have=$(hyprctl monitors -j | jq -r --arg o "$OUTPUT" '.[] | select(.name==$o) | "\(.width)x\(.height)"')
    [ "$want" = "$have" ]
}

wait_for_mode() {
    for _ in $(seq 48); do
        mode_ok "$1" && return 0
        sleep 0.25
    done
    return 1
}

wait_for_disconnect() {
    [ -n "$SYSFS" ] || { sleep 0.5; return 0; }
    for _ in $(seq 12); do
        [ "$(cat "$SYSFS" 2>/dev/null)" = "disconnected" ] && { sleep 0.5; return 0; }
        sleep 0.25
    done
    return 1
}

turn_on() {
    local rule="{ output = \"$OUTPUT\", disabled = false, $1, position = \"$POS\" }"

    # rebuild edid override and force-on if connector lost state after off or resume
    if ! connector_healthy; then
        echo "connector not healthy -> re-applying EDID + force-on"
        kernel_status on || { notify "HDMI helper failed, see $LOG"; exit 1; }
        sleep 1
    fi

    local before; before=$(atomic_errors)
    apply "$rule"
    wait_for_mode "$1" || true
    local after; after=$(atomic_errors)
    echo "atomic commit errors during enable: $((after - before))"

    # first modeset into a new mode can fail on nvidia drm so cycle connector and retry
    if [ "$after" -gt "$before" ] || ! mode_ok "$1"; then
        echo "enable failed or not applied -> cycling connector and re-applying"
        kernel_status off || true
        wait_for_disconnect || true
        kernel_status on || { notify "HDMI helper failed, see $LOG"; exit 1; }
        sleep 1
        apply "$rule"
        wait_for_mode "$1" || true
        echo "atomic commit errors after retry: $(( $(atomic_errors) - after ))"
        mode_ok "$1" || echo "WARNING: requested mode still not active"
    fi
}

turn_off() {
    local before; before=$(atomic_errors)
    apply "{ output = \"$OUTPUT\", disabled = true }"
    for _ in $(seq 8); do
        is_enabled || break
        sleep 0.25
    done
    local after; after=$(atomic_errors)
    echo "atomic commit errors during disable: $((after - before))"
    # drop kernel connector state so stale swapchain doesn't break next enable
    kernel_status off || notify "off may not have worked: add the sudoers rule (see $LOG)"
    wait_for_disconnect || true
}

case "$current_state" in
    off|other) turn_on 'mode = "3840x2160@30", scale = 1'; next=4k30;    msg="4K @ 30Hz (scale 1)" ;;
    4k30)   turn_on 'mode = "1920x1080@60", scale = 1';   next=1080p60; msg="1080p @ 60Hz" ;;
    *)      turn_off;                                       next=off;     msg="HDMI disabled" ;;
esac
echo "$next" > "$state_file"
notify "$msg"

echo "--- monitor state after ---"
hyprctl monitors all | grep -E '^Monitor|@|disabled'
[ -n "$SYSFS" ] && echo "connector status: $(cat "$SYSFS")"

killall quickshell 2>/dev/null
quickshell -d -n >/dev/null 2>&1 &
disown

if pgrep -x hyprpaper >/dev/null && [ -f "$conf_file" ]; then
    last_wall=$(grep '^\$wall =' "$conf_file" | cut -d'=' -f2 | xargs)
    [ -n "$last_wall" ] && hyprctl hyprpaper wallpaper ",$last_wall"
fi
echo "done"
