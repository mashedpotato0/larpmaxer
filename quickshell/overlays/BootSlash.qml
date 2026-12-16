import QtQuick

// One neon slash: a tapered comet with a white-hot head that travels along its own axis,
// passing through (screen centre x, sh * yFrac) at the midpoint of its run.
// Driven entirely by the shared boot timeline `tl` (ms), so it replays/skips deterministically.
Item {
    id: root

    property real tl: 0
    property real sw: 1920
    property real sh: 1080

    property real start: 0
    property real dur: 400
    property color col: "#00ff41"
    property real thick: 6
    property real yFrac: 0.5
    property real angle: -18
    property bool reverse: false
    property real lenFrac: 1.25

    readonly property real p: Math.max(0, Math.min(1, (root.tl - root.start) / root.dur))
    readonly property real e: Math.pow(root.p, 1.55)

    readonly property real ar: root.angle * Math.PI / 180
    readonly property real dirx: (root.reverse ? -1 : 1) * Math.cos(root.ar)
    readonly property real diry: (root.reverse ? -1 : 1) * Math.sin(root.ar)
    readonly property real run: Math.sqrt(root.sw * root.sw + root.sh * root.sh) + root.width
    readonly property real s: root.e * root.run

    width: root.sw * root.lenFrac
    height: root.thick
    visible: root.p > 0 && root.p < 1
    rotation: root.reverse ? 180 + root.angle : root.angle
    transformOrigin: Item.Center

    x: (root.sw / 2 + root.dirx * (root.s - root.run / 2)) - root.width / 2
    y: (root.sh * root.yFrac + root.diry * (root.s - root.run / 2)) - root.thick / 2

    // soft halo
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thick * 4.5
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.col.r, root.col.g, root.col.b, 0.0) }
            GradientStop { position: 0.85; color: Qt.rgba(root.col.r, root.col.g, root.col.b, 0.16) }
            GradientStop { position: 1.0; color: Qt.rgba(root.col.r, root.col.g, root.col.b, 0.30) }
        }
    }
    // coloured body
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thick
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.col.r, root.col.g, root.col.b, 0.0) }
            GradientStop { position: 0.75; color: Qt.rgba(root.col.r, root.col.g, root.col.b, 0.65) }
            GradientStop { position: 0.97; color: root.col }
            GradientStop { position: 1.0; color: "#ffffff" }
        }
    }
    // white-hot core
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width * 0.55
        width: parent.width * 0.45
        height: Math.max(1, root.thick * 0.32)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#00ffffff" }
            GradientStop { position: 1.0; color: "#ffffff" }
        }
    }
}
