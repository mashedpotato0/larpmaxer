import QtQuick
import "../theme"
import "../services"

// CRT power-on for any Item: snaps it invisible, waits `delay`, then flickers on with an
// overshoot pop. Start it with restart(); call hide() to power the target back down.
//   PowerOn { id: pwr; target: card; delay: 240 }
SequentialAnimation {
    id: root

    property Item target: null
    property int delay: 0
    property real fromScale: 0.92
    readonly property string style: Lingo.fx.style
    readonly property bool crt: style === "crt"

    function hide() {
        root.stop();
        if (root.target) {
            root.target.opacity = 0;
        }
    }

    PropertyAction { target: root.target; property: "opacity"; value: 0 }
    PauseAnimation { duration: root.delay }
    ParallelAnimation {
        SequentialAnimation {
            NumberAnimation { target: root.target; property: "opacity"; to: root.crt ? 0.95 : 0.4; duration: root.crt ? 50 : 250 }
            NumberAnimation { target: root.target; property: "opacity"; to: root.crt ? 0.20 : 0.7; duration: root.crt ? 45 : 200 }
            NumberAnimation { target: root.target; property: "opacity"; to: 1.0; duration: root.crt ? 120 : 250 }
        }
        NumberAnimation {
            target: root.target; property: "scale"; to: 1.0
            from: root.style === "warp" ? 0.3 : (root.style === "dive" ? 1.08 : root.fromScale)
            duration: root.crt ? 340 : 700
            easing.type: root.crt ? Easing.OutBack : (root.style === "warp" ? Easing.OutExpo : Easing.InOutSine)
            easing.overshoot: 2.4
        }
    }
}
