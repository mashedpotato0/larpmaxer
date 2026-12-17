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
    readonly property var spacePalette: ({
        surface: "#07071a",
        surface_container_lowest: "#03030d",
        surface_container: "#0e0e26",
        surface_container_high: "#171738",
        surface_container_highest: "#22224d",
        outline_variant: "#24245a",
        outline: "#668f7bff",
        primary: "#a78bfa",
        accent_cyan: "#6ee7ff",
        accent_sapphire: "#7c9cff",
        accent_mauve: "#c4a5ff",
        accent_peach: "#ffb86b",
        accent_green: "#a78bfa",
        accent_yellow: "#ffd27a",
        accent_red: "#ff5c8a",
        on_surface: "#e8e6ff",
        text_subtle: "#b9b4e8",
        text_muted: "#6e6a9e",
        on_primary: "#07071a"
    })
    readonly property var abyssPalette: ({
        surface: "#021219",
        surface_container_lowest: "#010a0f",
        surface_container: "#062029",
        surface_container_high: "#0a2d39",
        surface_container_highest: "#0f3b4a",
        outline_variant: "#10404d",
        outline: "#662ee6d6",
        primary: "#2ee6d6",
        accent_cyan: "#7fd4ff",
        accent_sapphire: "#1fb5a8",
        accent_mauve: "#7fd4ff",
        accent_peach: "#ff9e64",
        accent_green: "#2ee6d6",
        accent_yellow: "#ffc857",
        accent_red: "#ff6b5e",
        on_surface: "#dcf7f5",
        text_subtle: "#9fd3d4",
        text_muted: "#4f8590",
        on_primary: "#021219"
    })
    readonly property var spaceLightPalette: ({
        surface: "#eceaf8",
        surface_container_lowest: "#ffffff",
        surface_container: "#e2dff3",
        surface_container_high: "#d6d1ee",
        surface_container_highest: "#c9c2e8",
        outline_variant: "#b9b2dc",
        outline: "#666b4fc4",
        primary: "#5b3fb8",
        accent_cyan: "#0e6f8f",
        accent_sapphire: "#3b55b8",
        accent_mauve: "#7a4fc0",
        accent_peach: "#a85a10",
        accent_green: "#5b3fb8",
        accent_yellow: "#8a6100",
        accent_red: "#c0245a",
        on_surface: "#1c1438",
        text_subtle: "#3f3568",
        text_muted: "#6e6696",
        on_primary: "#ffffff"
    })
    readonly property var abyssLightPalette: ({
        surface: "#e2f4f5",
        surface_container_lowest: "#ffffff",
        surface_container: "#d3ecee",
        surface_container_high: "#c2e3e6",
        surface_container_highest: "#aed8dc",
        outline_variant: "#9ccbd0",
        outline: "#66007880",
        primary: "#00707a",
        accent_cyan: "#0b6499",
        accent_sapphire: "#00625c",
        accent_mauve: "#0b6499",
        accent_peach: "#a84e12",
        accent_green: "#00707a",
        accent_yellow: "#835c00",
        accent_red: "#b83227",
        on_surface: "#04262e",
        text_subtle: "#1d4a53",
        text_muted: "#4f7880",
        on_primary: "#ffffff"
    })
    readonly property var pal: HudLayout.skin === "space" ? (isDark ? spacePalette : spaceLightPalette)
        : (HudLayout.skin === "abyss" ? (isDark ? abyssPalette : abyssLightPalette) : colors)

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
    readonly property int radiusSmall: 0
    readonly property int radiusMedium: 2
    readonly property int radiusLarge: 2
    readonly property int radiusCard: 2
    readonly property int radiusPill: 2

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
