import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    implicitHeight: 26
    implicitWidth: contentRow.width + 10
    radius: Theme.radiusSmall

    readonly property bool isOpen: PanelManager.currentPanel === "wifi"
    readonly property bool isHovered: mouseArea.containsMouse

    color: isOpen ? Theme.cardBgActive : (isHovered ? Theme.cardBgHover : Theme.cardBg)
    border.color: isOpen ? Theme.accentCyan : (NetworkService.isConnected ? Theme.border : Theme.accentRed)
    border.width: 1

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: NetworkService.wifiIcon
            size: 13
            color: NetworkService.isConnected ? (isOpen ? Theme.accentCyan : Theme.accentGreen) : Theme.accentRed
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (!NetworkService.wifiEnabled) return Lingo.s.netOff;
                if (!NetworkService.isConnected) return Lingo.s.offline;
                let s = NetworkService.activeSsid || Lingo.s.link;
                if (s.length > 7) return s.substring(0, 6) + ".";
                return s;
            }
            color: NetworkService.isConnected ? Theme.fg : Theme.accentRed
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

        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                PanelManager.toggle("wifi");
            } else if (mouse.button === Qt.RightButton) {
                NetworkService.toggleWifi();
            }
        }
    }
}
