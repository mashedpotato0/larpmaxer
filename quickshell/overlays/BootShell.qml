import QtQuick
import Quickshell
import Quickshell.Wayland

// Fullscreen overlay window shared by the skin boot scenes. Owns the timeline `tl` (ms) and the
// start / skip / finish contract that WelcomeSkins and shell.qml rely on. A scene is dropped in as
// a child and is a pure function of `tl`, so replay and skip are deterministic.
PanelWindow {
    id: root

    property var targetScreen: null
    property bool active: false
    signal finished()
    signal skippedEarly()

    // the scene starts its exit at tExit and must be fully transparent at tTotal
    property real tTotal: 6400
    property real tExit: 5600
    property real tl: 0

    default property alias scene: host.data

    screen: targetScreen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-welcome-boot"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: active

    function startSequence() {
        tlAnim.stop();
        root.tl = 0;
        tlAnim.from = 0;
        tlAnim.to = root.tTotal;
        tlAnim.duration = root.tTotal;
        root.active = true;
        tlAnim.restart();
    }

    // skip: jump straight to the exit
    function dismiss() {
        if (!root.active || root.tl >= root.tExit) return;
        root.skippedEarly();
        tlAnim.stop();
        root.tl = root.tExit;
        tlAnim.from = root.tExit;
        tlAnim.to = root.tTotal;
        tlAnim.duration = root.tTotal - root.tExit;
        tlAnim.restart();
    }

    NumberAnimation {
        id: tlAnim
        target: root
        property: "tl"
        easing.type: Easing.Linear
        onFinished: {
            root.active = false;
            root.finished();
        }
    }

    Item {
        id: host
        anchors.fill: parent
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.dismiss()
    }
}
