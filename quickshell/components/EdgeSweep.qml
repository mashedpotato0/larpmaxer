import QtQuick
import "../theme"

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
    visible: Theme.fxRunning

    readonly property real t0: (((Theme.phase * root.speed + root.offset) % 1.0) + 1.0) % 1.0
    readonly property real t: root.reverse ? (1.0 - t0) : t0

    Rectangle {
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
}
