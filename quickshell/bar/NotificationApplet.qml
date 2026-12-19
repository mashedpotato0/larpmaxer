import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    readonly property bool isOpen: PanelManager.currentPanel === "notifications"
    readonly property bool isHovered: mouseArea.containsMouse

    implicitWidth: contentRow.implicitWidth + 10
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: isOpen ? Theme.cardBgActive : (isHovered ? Theme.cardBgHover : Theme.cardBg)
    border.color: isOpen ? Theme.borderActive : (NotificationService.unreadCount > 0 ? Theme.accentRed : (isHovered ? Theme.borderHover : Theme.border))
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: NotificationService.dndEnabled ? "bell-off" : "bell"
            size: 13
            color: isOpen ? Theme.accentCyan : (NotificationService.unreadCount > 0 ? Theme.accentRed : Theme.accentGreen)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: NotificationService.unreadCount > 0 ? NotificationService.unreadCount.toString() : (NotificationService.dndEnabled ? Lingo.s.dndShort : "0")
            color: NotificationService.unreadCount > 0 ? Theme.accentRed : Theme.fgMuted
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
