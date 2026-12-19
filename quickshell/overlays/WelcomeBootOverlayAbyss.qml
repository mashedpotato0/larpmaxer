import Quickshell
import "../services"

// abyss skin boot: see BootAbyss.qml. Always uses the skin's dark palette, since the scene is dark.
BootShell {
    id: root

    readonly property var boot: Lingo.bootText("abyss", "WelcomeBootOverlayAbyss")
    readonly property var pal: Lingo.cur.palette ? Lingo.cur.palette.dark : ({})

    BootAbyss {
        anchors.fill: parent
        tl: root.tl
        boot: root.boot
        opUser: (Quickshell.env("USER") || root.boot.b001 || "OPERATOR").toUpperCase()
        fontFamily: "Adwaita Mono, DejaVu Sans Mono, FreeMono, monospace"
        colA: root.pal.accent_green || "#2ee6d6"
        colB: root.pal.accent_cyan || "#7fd4ff"
        colHot: root.pal.accent_yellow || "#ffc857"
        colWarn: root.pal.accent_red || "#ff6b5e"
        colText: root.pal.on_surface || "#dcf7f5"
        colBg: root.pal.surface_container_lowest || "#010a0f"
    }
}
