import QtQuick
import Quickshell
import "../theme"
import "../services"

Rectangle {
    id: root

    // cycle mode: 0=epoch hex, 1=epoch dec, 2=uptime
    property int extraMode: 0

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property int epochSec: Math.floor(clock.date.getTime() / 1000)
    readonly property string extraTag: {
        if (extraMode === 1) return Lingo.s.epoch + epochSec;
        if (extraMode === 2) return Lingo.s.up + SystemInfoService.uptimeLabel;
        return "0x" + epochSec.toString(16).toUpperCase();
    }

    implicitWidth: contentRow.implicitWidth + 12
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBg
    border.color: (PanelManager.currentPanel === "calendar") ? Theme.borderActive : (mouseArea.containsMouse ? Theme.borderHover : Theme.border)
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            id: timeText
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(clock.date, "HH:mm:ss")
            color: Theme.accentGreen
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
        }

        Text {
            text: "|"
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Text {
            id: epochText
            anchors.verticalCenter: parent.verticalCenter
            text: root.extraTag
            color: Theme.accentCyan
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "[L5]"
            color: Theme.accentYellow
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.extraMode = (root.extraMode + 1) % 3;
            } else {
                PanelManager.toggle("calendar");
            }
        }
    }
}
