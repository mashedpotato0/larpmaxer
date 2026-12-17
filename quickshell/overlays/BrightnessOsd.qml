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
    WlrLayershell.namespace: "qs-brightness-osd"

    property bool shouldShow: false
    visible: shouldShow

    Timer {
        id: hideTimer
        interval: 1800
        onTriggered: root.shouldShow = false
    }

    Connections {
        target: SystemInfoService
        function onBrightnessChanged() {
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
        defaultBorderColor: Theme.accentYellow

        Row {
            anchors.centerIn: parent
            width: parent.width - 24
            spacing: 10

            SvgIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: SystemInfoService.brightnessIcon
                size: 16
                color: Theme.accentYellow
            }

            CustomSlider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 88
                height: 16
                trackHeight: 6
                value: SystemInfoService.brightness
                progressColor: Theme.accentYellow
                interactive: false
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Lingo.s.lum + Math.round(SystemInfoService.brightness * 100) + "%"
                color: Theme.accentYellow
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }
        }
    }
}
