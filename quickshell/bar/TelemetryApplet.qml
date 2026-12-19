import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: root

    readonly property color cpuColor: {
        if (SystemInfoService.cpuUsage >= 80) return Theme.accentRed;
        if (SystemInfoService.cpuUsage >= 50) return Theme.accentYellow;
        return Theme.accentGreen;
    }

    readonly property color tempColor: {
        if (SystemInfoService.cpuTemp >= 85) return Theme.accentRed;
        if (SystemInfoService.cpuTemp >= 72) return Theme.accentYellow;
        return Theme.accentCyan;
    }

    readonly property color memColor: {
        if (SystemInfoService.ramPercent >= 85) return Theme.accentRed;
        if (SystemInfoService.ramPercent >= 65) return Theme.accentYellow;
        return Theme.accentGreen;
    }

    readonly property string cpuHex: "0x" + SystemInfoService.cpuUsage.toString(16).toUpperCase().padStart(2, '0')

    implicitWidth: contentRow.implicitWidth + 12
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBg
    border.color: mouseArea.containsMouse ? Theme.borderHover : Theme.border
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Lingo.s.cpu + SystemInfoService.cpuUsage + "%[" + root.cpuHex + "]"
            color: root.cpuColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "|"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemInfoService.cpuTemp + "C"
            color: root.tempColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "|"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Lingo.s.mem + SystemInfoService.ramPercent + "%"
            color: root.memColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "|"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "▼" + SystemInfoService.netRxText + " ▲" + SystemInfoService.netTxText
            color: (SystemInfoService.netRxRate + SystemInfoService.netTxRate > 51200) ? Theme.accentCyan : Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Medium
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
                SystemInfoService.launchTerminal("htop");
            } else {
                PanelManager.toggle("notifications");
            }
        }
    }
}
