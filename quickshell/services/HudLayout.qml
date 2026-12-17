pragma Singleton
import QtQuick
import Quickshell

// Desktop HUD layout: saved card positions, per-widget visibility toggles, graph zoom,
// and SUPER+LMB grab state.
Item {
    id: root
    visible: false

    readonly property var hudIds: ["cpu", "mem", "net", "therm", "gpu", "logs", "audio", "clock"]

    readonly property var saved: (SettingsService.values && SettingsService.values.hud_layout) ? SettingsService.values.hud_layout : ({})
    readonly property var visibleMap: (SettingsService.values && SettingsService.values.hud_visible) ? SettingsService.values.hud_visible : ({})
    readonly property int windowIndex: (SettingsService.values && SettingsService.values.hud_window !== undefined) ? SettingsService.values.hud_window : 1
    readonly property bool welcomeSound: (SettingsService.values && SettingsService.values.welcome_sound !== undefined) ? SettingsService.values.welcome_sound : true

    // shell + boot skin: "hacker" | "space" | "abyss"
    readonly property var skinIds: ["hacker", "space", "abyss"]
    readonly property string skin: {
        const v = SettingsService.values ? SettingsService.values.skin : undefined;
        return root.skinIds.indexOf(v) >= 0 ? v : "hacker";
    }

    function setSkin(id) {
        if (root.skinIds.indexOf(id) < 0 || id === root.skin) return;
        SettingsService.set("skin", id);
        // swap wallpaper the same way the light/dark toggle does; the skin is passed
        // explicitly because settings.json is written asynchronously
        Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/colr.sh", "--skin", id]);
    }

    property bool grabbing: false
    signal grabStarted()
    signal grabEnded()

    function isVisible(id) {
        if (root.visibleMap && root.visibleMap[id] !== undefined) {
            return !!root.visibleMap[id];
        }
        return true;
    }

    function setVisible(id, on) {
        const copy = Object.assign({}, root.visibleMap);
        copy[id] = !!on;
        SettingsService.set("hud_visible", copy);
    }

    function toggleVisible(id) {
        setVisible(id, !isVisible(id));
    }

    function setAllVisible(on) {
        const copy = {};
        for (let i = 0; i < hudIds.length; i++) {
            copy[hudIds[i]] = !!on;
        }
        SettingsService.set("hud_visible", copy);
    }

    function setGraphsOnly() {
        const graphs = { cpu: true, mem: true, net: true, therm: true, gpu: true, logs: false, audio: false, clock: true };
        SettingsService.set("hud_visible", graphs);
    }

    function setMinimal() {
        const minimal = { cpu: true, mem: false, net: false, therm: false, gpu: true, logs: true, audio: false, clock: true };
        SettingsService.set("hud_visible", minimal);
    }

    function setWindowIndex(idx) {
        const clamped = Math.max(0, Math.min(3, idx));
        SettingsService.set("hud_window", clamped);
    }

    function setWelcomeSound(on) {
        SettingsService.set("welcome_sound", !!on);
    }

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

    Timer {
        interval: 15000
        running: root.grabbing
        repeat: false
        onTriggered: root.endGrab()
    }
}
