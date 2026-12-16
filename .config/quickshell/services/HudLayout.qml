pragma Singleton
import QtQuick

// Desktop HUD layout: saved card positions plus the "grab" state driven by SUPER+LMB.
//
// Hyprland owns SUPER+LMB (window drag) and swallows the click, so Quickshell never receives it.
// hyprland.lua therefore also runs `quickshell ipc call hud grab 1` on press and `grab 0` on release;
// the wallpaper layer still receives pointer MOTION, so it tracks the cursor itself while grabbing.
//
// Positions are stored as fractions of the screen (resolution independent) in settings.json under
// "hud_layout": { "cpu": { "fx": 0.8, "fy": 0.12 }, ... }
Item {
    id: root
    visible: false

    readonly property var saved: (SettingsService.values && SettingsService.values.hud_layout) ? SettingsService.values.hud_layout : ({})

    property bool grabbing: false
    signal grabStarted()
    signal grabEnded()

    function beginGrab() {
        root.grabbing = true;
        root.grabStarted();
    }

    function endGrab() {
        if (!root.grabbing) return;
        root.grabbing = false;
        root.grabEnded();
    }

    function commit(id, fx, fy) {
        const copy = Object.assign({}, root.saved);
        copy[id] = { fx: fx, fy: fy };
        SettingsService.set("hud_layout", copy);
    }

    function reset() {
        SettingsService.set("hud_layout", {});
    }

    // if the release event never arrives (e.g. SUPER let go before the mouse button), stop anyway
    Timer {
        interval: 15000
        running: root.grabbing
        repeat: false
        onTriggered: root.endGrab()
    }
}
