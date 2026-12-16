import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    implicitHeight: Theme.barHeight
    radius: 0
    color: Theme.bgAlpha

    // ---- boot-in: the bar drops from above with an overshoot after a CRT power-on flicker ----
    transform: Translate { id: bootSlide; y: 0 }

    // The bar window stays hidden while Theme.bootGate is set (welcome sequence running),
    // so the drop-in is replayed the moment the gate releases, not at shell start.
    function playBoot() {
        if (Theme.fxEnabled) bootAnim.restart();
        else root.opacity = 1;
    }

    Component.onCompleted: {
        if (!Theme.bootGate) root.playBoot();
    }

    Connections {
        target: Theme
        function onBootGateChanged() {
            if (!Theme.bootGate) root.playBoot();
        }
    }

    ParallelAnimation {
        id: bootAnim
        SequentialAnimation {
            NumberAnimation { target: root; property: "opacity"; from: 0.0; to: 0.9; duration: 60 }
            NumberAnimation { target: root; property: "opacity"; to: 0.25; duration: 50 }
            NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: 140 }
        }
        NumberAnimation { target: bootSlide; property: "y"; from: -Theme.barHeight; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
    }

    // bottom hud border and corner phosphor accents
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.borderHover
    }

    // corner accents breathe on the shared fx clock
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: 48 + 40 * Theme.pulse(2, 0)
        height: 2
        color: Theme.accentGreen
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 48 + 40 * Theme.pulse(2, 0.5)
        height: 2
        color: Theme.accentCyan
    }

    // data-pulse comets racing along the bottom rail (opposite directions)
    EdgeSweep {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentCyan
        sweepWidth: 220
        speed: 1
        z: 2
    }
    EdgeSweep {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentGreen
        sweepWidth: 140
        speed: 2
        offset: 0.3
        reverse: true
        z: 2
    }

    // faint comet on the top edge too
    EdgeSweep {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        sweepColor: Theme.accentGreen
        sweepWidth: 300
        peak: 0.5
        speed: 1
        offset: 0.6
        z: 2
    }

    // slow scan beam rolling across the whole bar
    ScanBeam {
        beamColor: Theme.accentGreen
        beamHeight: 14
        peak: 0.05
        speed: 1
        z: 1
    }

    // left background scroll adjusts brightness
    MouseArea {
        id: leftScrollZone
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width / 2
        z: -1
        hoverEnabled: false
        scrollGestureEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                SystemInfoService.increaseBrightness(0.05);
            } else if (wheel.angleDelta.y < 0) {
                SystemInfoService.decreaseBrightness(0.05);
            }
        }
    }

    MouseArea {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 12
        z: 10
        hoverEnabled: false
        scrollGestureEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                SystemInfoService.increaseBrightness(0.05);
            } else if (wheel.angleDelta.y < 0) {
                SystemInfoService.decreaseBrightness(0.05);
            }
        }
    }

    // right background scroll adjusts volume
    MouseArea {
        id: rightScrollZone
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width / 2
        z: -1
        hoverEnabled: false
        scrollGestureEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                AudioService.increaseVolume(0.05);
            } else if (wheel.angleDelta.y < 0) {
                AudioService.decreaseVolume(0.05);
            }
        }
    }

    MouseArea {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 12
        z: 10
        hoverEnabled: false
        scrollGestureEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                AudioService.increaseVolume(0.05);
            } else if (wheel.angleDelta.y < 0) {
                AudioService.decreaseVolume(0.05);
            }
        }
    }

    // left hud cluster
    Row {
        id: leftRow
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        LauncherApplet {}

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "//"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        WorkspacesApplet {}

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "//"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        ActiveWindowApplet {}

        CyberTickerApplet {}
    }

    // center media pill clamped between left and right clusters
    Row {
        id: centerRow
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(leftRow.x + leftRow.width + 8, Math.min((parent.width - width) / 2, rightRow.x - width - 8))
        readonly property real freeWidth: rightRow.x - (leftRow.x + leftRow.width) - 16
        visible: freeWidth >= 96

        MediaBarApplet {
            maxPillWidth: Math.max(96, Math.min(168, centerRow.freeWidth))
        }
    }

    // right telemetry and hardware hud cluster
    Row {
        id: rightRow
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        TelemetryApplet {}

        SystemTrayApplet {}

        VpnApplet {}

        WifiApplet {}

        AudioApplet {}

        BrightnessApplet {}

        BatteryApplet {}

        NotificationApplet {}

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "//"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        ClockApplet {}
    }
}
