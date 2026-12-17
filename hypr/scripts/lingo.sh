#!/usr/bin/env bash
# source this, then: "$(lingo key)" -> text for the active skin (falls back to hacker)
lingo() {
    local cfg="$HOME/.config/quickshell" skin
    skin=$(jq -r '.skin // "hacker"' "$cfg/settings.json" 2>/dev/null)
    jq -r --arg s "${skin:-hacker}" --arg k "$1" '.skins[$s].text[$k] // .skins.hacker.text[$k] // $k' "$cfg/lingo.json"
}
