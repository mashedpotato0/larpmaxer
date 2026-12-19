import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../services"

PanelWindow {
    id: root

    property var targetScreen: null
    screen: targetScreen

    anchors {
        top: true
    }

    margins {
        top: Theme.barHeight + 20
    }

    implicitWidth: 290
    implicitHeight: 46
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-volume-osd"

    property bool shouldShow: false
    visible: shouldShow

    Timer {
        id: hideTimer
        interval: 1800
        onTriggered: root.shouldShow = false
    }

    Connections {
        target: AudioService
        function onVolumeChanged() {
            root.shouldShow = true;
            hideTimer.restart();
        }
        function onMutedChanged() {
            root.shouldShow = true;
            hideTimer.restart();
        }
    }

    GlassCard {
        anchors.fill: parent
        animateEntrance: true
        entranceSlideY: -10
        padding: 8
        defaultBgColor: Theme.cardBgDark
        defaultBorderColor: AudioService.muted ? Theme.accentRed : Theme.accentCyan

        Row {
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 10

            SvgIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: AudioService.volumeIcon
                size: 16
                color: AudioService.muted ? Theme.accentRed : Theme.accentCyan
            }

            CustomSlider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 88
                height: 16
                trackHeight: 6
                value: AudioService.volume
                progressColor: AudioService.muted ? Theme.accentRed : Theme.accentCyan
                interactive: false
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: AudioService.muted ? Lingo.s.muteTag : (Lingo.s.audPre + AudioService.volumePercent + "%")
                color: AudioService.muted ? Theme.accentRed : Theme.accentCyan
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }
        }
    }
}
