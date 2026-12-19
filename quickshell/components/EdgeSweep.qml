import QtQuick
import "../theme"
import "../services"

// A bright comet that travels along a horizontal edge on the shared fx clock.
// Give it a width and anchors; height is the line thickness. `speed` = whole sweeps per 6 s loop.
Item {
    id: root

    property color sweepColor: Theme.accentCyan
    property real sweepWidth: 90
    property int speed: 1
    property real offset: 0.0
    property real peak: 0.95
    property bool reverse: false

    height: 2
    clip: true
    enabled: false
    // looping comets are opt-in per skin (lingo.json fx.ambient); off by default
    visible: Theme.fxRunning && Lingo.fx.ambient === true

    readonly property real t0: (((Theme.phase * root.speed + root.offset) % 1.0) + 1.0) % 1.0
    readonly property real t: root.reverse ? (1.0 - t0) : t0

    Rectangle {
        visible: Lingo.fx.style === "crt"
        width: root.sweepWidth
        height: parent.height
        x: -width + root.t * (parent.width + width)

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.sweepColor.r, root.sweepColor.g, root.sweepColor.b, 0.0) }
            GradientStop { position: 0.8; color: Qt.rgba(root.sweepColor.r, root.sweepColor.g, root.sweepColor.b, root.peak * 0.55) }
            GradientStop { position: 1.0; color: Qt.rgba(root.sweepColor.r, root.sweepColor.g, root.sweepColor.b, root.peak) }
        }
    }

    // warp: an orbiting star with a fading trail.  dive: a travelling wave.
    Repeater {
        model: Lingo.fx.style === "crt" ? 0 : 10

        Rectangle {
            required property int index
            readonly property bool warp: Lingo.fx.style === "warp"
            readonly property real lag: index * (warp ? 6 : 11) * (root.reverse ? -1 : 1)

            width: warp ? (index === 0 ? 4 : 2) : 6
            height: warp ? width : 1
            radius: height / 2
            color: root.sweepColor
            opacity: root.peak * (1 - index / 10)
            x: root.t * (root.width + root.sweepWidth) - lag - (root.reverse ? 0 : root.sweepWidth / 2)
            y: warp ? (root.height - height) / 2 : 0.5 + 0.5 * Math.sin(x / 9)
        }
    }
}
