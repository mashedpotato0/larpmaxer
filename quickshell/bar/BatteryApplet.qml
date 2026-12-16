import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    visible: SystemInfoService.hasBattery

    readonly property color batColor: {
        if (SystemInfoService.isCharging) return Theme.accentCyan;
        if (SystemInfoService.batteryPercentage <= 15) return Theme.accentRed;
        if (SystemInfoService.batteryPercentage <= 30) return Theme.accentYellow;
        return Theme.accentGreen;
    }

    implicitWidth: contentRow.implicitWidth + 10
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBg
    border.color: (SystemInfoService.batteryPercentage <= 15 && !SystemInfoService.isCharging) ? Theme.accentRed : (mouseArea.containsMouse ? Theme.borderHover : Theme.border)
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: SystemInfoService.batteryIcon
            size: 14
            color: root.batColor
        }

        Text {
            id: batText
            anchors.verticalCenter: parent.verticalCenter
            text: (SystemInfoService.isCharging ? "+" : "") + SystemInfoService.batteryPercentage + "%"
            color: root.batColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PanelManager.toggle("notifications")
    }
}
