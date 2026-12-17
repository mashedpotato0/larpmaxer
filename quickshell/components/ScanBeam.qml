import QtQuick
import "../theme"
import "../services"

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
        visible: Lingo.fx.style === "crt"
        width: parent.width
        height: root.beamHeight
        y: -height + root.t * (parent.height + height)

        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, 0.0) }
            GradientStop { position: 0.85; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, root.peak) }
            GradientStop { position: 1.0; color: Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, root.peak * 2.2) }
        }
    }

    // warp: stars spiralling into the centre.  dive: bubbles rising.
    Repeater {
        model: Lingo.fx.style === "crt" ? 0 : 12

        Rectangle {
            id: mote
            required property int index
            readonly property real seed: (index * 0.6180339 + root.offset) % 1.0
            readonly property real life: (root.t + seed) % 1.0
            readonly property bool warp: Lingo.fx.style === "warp"
            readonly property real angle: seed * 6.283 + life * 2.5

            width: warp ? 1 + (index % 3) : 3 + (index % 4) * 2
            height: width
            radius: width / 2
            color: warp ? root.beamColor : "transparent"
            border.width: warp ? 0 : 1
            border.color: root.beamColor
            opacity: Math.sin(life * Math.PI) * Math.min(0.7, root.peak * 8)
            x: warp ? root.width / 2 + Math.cos(angle) * (1 - life) * root.width / 2
                    : seed * root.width + Math.sin(angle * 2) * 8
            y: warp ? root.height / 2 + Math.sin(angle) * (1 - life) * root.height / 2
                    : root.height * (1 - life)
        }
    }
}
