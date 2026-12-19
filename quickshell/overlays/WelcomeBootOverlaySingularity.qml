import Quickshell
import "../services"

// space skin boot: see BootSpace.qml. Always uses the skin's dark palette, since the scene is dark.
BootShell {
    id: root

    readonly property var boot: Lingo.bootText("space", "WelcomeBootOverlaySingularity")
    readonly property var pal: Lingo.cur.palette ? Lingo.cur.palette.dark : ({})

    BootSpace {
        anchors.fill: parent
        tl: root.tl
        boot: root.boot
        opUser: (Quickshell.env("USER") || root.boot.b001 || "OPERATOR").toUpperCase()
        fontFamily: "Adwaita Mono, DejaVu Sans Mono, FreeMono, monospace"
        colA: root.pal.accent_green || "#a78bfa"
        colB: root.pal.accent_cyan || "#6ee7ff"
        colHot: root.pal.accent_peach || "#ffb86b"
        colWarn: root.pal.accent_red || "#ff5c8a"
        colText: root.pal.on_surface || "#e8e6ff"
        colBg: root.pal.surface_container_lowest || "#03030d"
    }
}
