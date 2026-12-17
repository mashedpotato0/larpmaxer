import QtQuick
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    implicitWidth: 260
    implicitHeight: 240
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.borderHover
    radius: Theme.radiusCard

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        Item {
            width: parent.width
            height: 24

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Lingo.s.pwrTitle
                color: Theme.accentGreen
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Bold
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                iconName: "window-close"
                iconSize: 12
                implicitWidth: 22
                implicitHeight: 22
                onClicked: PanelManager.close()
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        IconButton {
            width: parent.width
            height: 34
            iconName: "lock"
            text: Lingo.s.pLock
            onClicked: {
                SystemInfoService.lockSession();
                PanelManager.close();
            }
        }

        IconButton {
            width: parent.width
            height: 34
            iconName: "moon"
            text: Lingo.s.pSusp
            onClicked: {
                SystemInfoService.suspend();
                PanelManager.close();
            }
        }

        IconButton {
            width: parent.width
            height: 34
            iconName: "reboot"
            text: Lingo.s.pReboot
            onClicked: {
                SystemInfoService.reboot();
                PanelManager.close();
            }
        }

        IconButton {
            width: parent.width
            height: 34
            iconName: "power"
            text: Lingo.s.pHalt
            iconColor: Theme.accentRed
            onClicked: {
                SystemInfoService.poweroff();
                PanelManager.close();
            }
        }
    }
}
