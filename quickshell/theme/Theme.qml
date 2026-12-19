pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

Item {
    id: root
    visible: false

    property var colors: null

    readonly property string localColorsPath: {
        let u = Qt.resolvedUrl("../colors.json").toString();
        if (u.startsWith("file://")) return u.slice(7);
        return Quickshell.env("HOME") + "/.config/quickshell/colors.json";
    }

    FileView {
        id: colorsFile
        path: root.localColorsPath
        watchChanges: true
        onLoaded: root.reloadColors()
        onFileChanged: {
            colorsFile.reload();
            root.reloadColors();
        }
    }

    function reloadColors() {
        try {
            let txt = "";
            if (typeof colorsFile.text === "function") {
                txt = colorsFile.text();
            } else if (typeof colorsFile.text === "string") {
                txt = colorsFile.text;
            }
            if (txt && txt.length > 0) {
                root.colors = JSON.parse(txt);
            }
        } catch (e) {
            console.log("failed to parse colors.json", e);
        }
    }

    Component.onCompleted: {
        reloadColors();
    }

    readonly property bool isDark: (colors && colors.is_dark !== undefined) ? colors.is_dark : true

    // ---- skins -----------------------------------------------------------------
    readonly property var pal: {
        const p = Lingo.cur.palette;
        return p ? (isDark ? p.dark : p.light) : colors;
    }

    // void cyberdeck surfaces
    readonly property color bg: pal ? (pal.surface || "#05080a") : "#05080a"
    readonly property color bgDark: pal ? (pal.surface_container_lowest || "#030507") : "#030507"
    readonly property color bgAlpha: {
        if (!pal || !pal.surface) return "#eb05080a";
        let c = Qt.color(pal.surface);
        return Qt.rgba(c.r, c.g, c.b, 0.92);
    }
    readonly property color cardBg: pal ? (pal.surface_container || "#0a0f0d") : "#0a0f0d"
    readonly property color cardBgHover: pal ? (pal.surface_container_high || "#0f1815") : "#0f1815"
    readonly property color cardBgActive: pal ? (pal.surface_container_highest || "#15221e") : "#15221e"
    readonly property color cardBgDark: pal ? (pal.surface_container_lowest || "#030507") : "#030507"

    // tactical borders
    readonly property color border: pal ? (pal.outline_variant || "#0e291d") : "#0e291d"
    readonly property color borderHover: pal ? (pal.outline || "#6600ff41") : "#6600ff41"
    readonly property color borderActive: pal ? (pal.primary || "#00ff41") : "#00ff41"

    // phosphor matrix green cyan amber crimson
    readonly property color accent: pal ? (pal.primary || "#00ff41") : "#00ff41"
    readonly property color accentCyan: pal ? (pal.accent_cyan || "#00f0ff") : "#00f0ff"
    readonly property color accentSapphire: pal ? (pal.accent_sapphire || "#00c896") : "#00c896"
    readonly property color accentMauve: pal ? (pal.accent_mauve || "#00f0ff") : "#00f0ff"
    readonly property color accentPeach: pal ? (pal.accent_peach || "#ffb000") : "#ffb000"
    readonly property color accentGreen: pal ? (pal.accent_green || "#00ff41") : "#00ff41"
    readonly property color accentYellow: pal ? (pal.accent_yellow || "#ffb000") : "#ffb000"
    readonly property color accentRed: pal ? (pal.accent_red || pal.error || "#ff2a6d") : "#ff2a6d"

    // foreground text
    readonly property color fg: pal ? (pal.on_surface || "#d8ffe4") : "#d8ffe4"
    readonly property color fgSubtle: pal ? (pal.text_subtle || "#9be8b8") : "#9be8b8"
    readonly property color fgMuted: pal ? (pal.text_muted || "#4f7d65") : "#4f7d65"
    readonly property color fgInverse: pal ? (pal.on_primary || "#05080a") : "#05080a"

    // monospace cyberdeck typography
    readonly property string fontFamily: "Adwaita Mono, DejaVu Sans Mono, FreeMono, monospace"
    readonly property string fontMono: "Adwaita Mono, DejaVu Sans Mono, FreeMono, monospace"
    readonly property int fontSizeTiny: 10
    readonly property int fontSizeSmall: 11
    readonly property int fontSizeRegular: 12
    readonly property int fontSizeMedium: 14
    readonly property int fontSizeLarge: 17
    readonly property int fontSizeHuge: 24

    // clock placement
    readonly property int clockX: colors ? (colors.suggested_clock_x || 60) : 60
    readonly property int clockY: colors ? (colors.suggested_clock_y || 60) : 60

    // sharp angular geometry
    readonly property int radiusSmall: Lingo.fx.radius > 2 ? Lingo.fx.radius / 2 : 0
    readonly property int radiusMedium: Lingo.fx.radius
    readonly property int radiusLarge: Lingo.fx.radius
    readonly property int radiusCard: Lingo.fx.radius
    readonly property int radiusPill: Lingo.fx.radius

    // bar sizing
    readonly property int barHeight: 36
    readonly property int barMarginTop: 0
    readonly property int barMarginSide: 0

    // snappy hud animations
    readonly property int animFast: 110
    readonly property int animNormal: 180
    readonly property int animSlow: 260
    readonly property int animSnap: 140
    readonly property int animBoot: 520

    // ---- fx engine -------------------------------------------------------------
    // Every continuous effect (sweeps, scan beams, glitches, falling glyphs, pulses) reads
    // ONE shared clock below, stepped at ~30 fps. Looping NumberAnimations would repaint at the
    // full vsync rate of the 240 Hz panel forever; a stepped clock repaints only 30x a second.
    //   fxEnabled    master switch: false = no decorative motion at all (hover/enter included)
    //   fxContinuous false = keep hover + enter effects, drop the always-on loops
    // Flip at runtime:  quickshell ipc call fx toggle   |   quickshell ipc call fx continuous
    property bool fxEnabled: true
    property bool fxContinuous: true

    // true from shell start until the welcome sequence (or its "not first boot" check) has finished.
    // The top bar stays hidden and the desktop HUD stays powered down while this is set, so the
    // welcome animation always plays first and everything else boots in after it.
    property bool bootGate: false
    readonly property bool fxRunning: fxEnabled && fxContinuous && !HyprlandService.isFullscreen

    property real phase: 0      // 0..1, one full loop every 6 seconds
    property int frame: 0       // monotonically increasing tick, for blink / noise logic

    Timer {
        interval: 33
        repeat: true
        running: root.fxRunning
        onTriggered: {
            root.frame += 1;
            root.phase = (root.phase + 0.033 / 6.0) % 1.0;
        }
    }

    // sine helper on the shared clock: cycles = full waves per 6s loop (use whole numbers)
    function pulse(cycles, offset) {
        return 0.5 + 0.5 * Math.sin((root.phase * cycles + (offset || 0)) * 6.283185307);
    }

    function toggleDarkMode() {
        HyprlandService.execApp("bash ~/.config/hypr/scripts/colr.sh --toggle");
    }
}
