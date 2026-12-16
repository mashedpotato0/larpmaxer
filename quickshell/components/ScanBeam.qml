import QtQuick
import "../theme"

// Soft horizontal beam that sweeps top -> bottom across its parent on the shared fx clock.
// `speed` must be a whole number (sweeps per 6 s loop) so the loop wraps seamlessly.
Item {
    id: root

    property color beamColor: Theme.accentGreen
    property int speed: 1
    property real offset: 0.0
    property real beamHeight: 28
    property real peak: 0.10

    anchors.fill: parent
    clip: true
    enabled: false
    visible: Theme.fxRunning

    readonly property real t: (((Theme.phase * root.speed + root.offset) % 1.0) + 1.0) % 1.0

    Rectangle {
        width: parent.width
        height: root.beamHeight
        y: -height + root.t * (parent.height + height)

        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, 0.0) }
            GradientStop { position: 0.85; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, root.peak) }
            GradientStop { position: 1.0; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, root.peak * 2.2) }
        }
    }
}
