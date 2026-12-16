import QtQuick
import "../theme"

// CRT power-on for any Item: snaps it invisible, waits `delay`, then flickers on with an
// overshoot pop. Start it with restart(); call hide() to power the target back down.
//   PowerOn { id: pwr; target: card; delay: 240 }
SequentialAnimation {
    id: root

    property Item target: null
    property int delay: 0
    property real fromScale: 0.92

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
            NumberAnimation { target: root.target; property: "opacity"; to: 0.95; duration: 50 }
            NumberAnimation { target: root.target; property: "opacity"; to: 0.20; duration: 45 }
            NumberAnimation { target: root.target; property: "opacity"; to: 1.0; duration: 120 }
        }
        NumberAnimation { target: root.target; property: "scale"; from: root.fromScale; to: 1.0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
    }
}
