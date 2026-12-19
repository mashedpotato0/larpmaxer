import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    implicitWidth: contentRow.implicitWidth + 12
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBg
    border.color: (PanelManager.currentPanel === "power") ? Theme.accentRed : (mouseArea.containsMouse ? Theme.accentGreen : Theme.border)
    border.width: 1

    scale: mouseArea.pressed ? 0.94 : 1.0
    Behavior on scale { NumberAnimation { duration: 80 } }
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "terminal"
            size: 13
            color: mouseArea.containsMouse ? Theme.accentCyan : Theme.accentGreen
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "[0x00]"
            color: mouseArea.containsMouse ? Theme.accentCyan : Theme.accentGreen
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
                PanelManager.toggle("power");
            } else {
                SystemInfoService.launchMenu();
            }
        }
    }
}
