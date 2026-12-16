import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    implicitWidth: 320
    implicitHeight: mainCol.height + 24
    padding: 12
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.borderHover

    Column {
        id: mainCol
        anchors.centerIn: parent
        width: parent.width - 24
        spacing: 10

        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bluetooth"
                    size: 15
                    color: Theme.accentCyan
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[BT.HCI // RF_LINK]"
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeRegular
                    font.weight: Font.Bold
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                iconName: "window-close"
                iconSize: 12
                implicitWidth: 24
                implicitHeight: 24
                onClicked: PanelManager.close()
            }
        }

        Rectangle {
            width: parent.width
            height: 48
            radius: Theme.radiusSmall
            color: Theme.cardBg
            border.color: BluetoothService.enabled ? Theme.accentCyan : Theme.border
            border.width: 1

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: BluetoothService.bluetoothIcon
                    size: 18
                    color: BluetoothService.enabled ? Theme.accentCyan : Theme.fgMuted
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: BluetoothService.enabled ? "HCI_RADIO:ONLINE" : "HCI_RADIO:OFFLINE"
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                    }

                    Text {
                        text: BluetoothService.enabled ? "SCAN_MODE:READY" : "RFKILL:BLOCKED"
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                    }
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: BluetoothService.enabled ? "[OFF]" : "[ON]"
                implicitHeight: 26
                onClicked: BluetoothService.togglePower()
            }
        }

        Text {
            text: "// BLUEMAN_INTERFACE"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Rectangle {
            width: parent.width
            height: 40
            radius: Theme.radiusSmall
            color: mgrMouse.containsMouse ? Theme.cardBgHover : Theme.cardBg
            border.color: mgrMouse.containsMouse ? Theme.borderHover : Theme.border
            border.width: 1

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bluetooth"
                    size: 15
                    color: Theme.accentCyan
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        text: "[EXEC // BLUEMAN_MGR]"
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "PAIR_AND_ROUTE_DEVICES"
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }

            MouseArea {
                id: mgrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    BluetoothService.openManager();
                    PanelManager.close();
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 40
            radius: Theme.radiusSmall
            color: appletMouse.containsMouse ? Theme.cardBgHover : Theme.cardBg
            border.color: appletMouse.containsMouse ? Theme.borderHover : Theme.border
            border.width: 1

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sliders"
                    size: 15
                    color: Theme.accentGreen
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        text: "[DAEMON // TRAY_APPLET]"
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "MOUNT_IN_SYSTRAY"
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }

            MouseArea {
                id: appletMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    BluetoothService.startApplet();
                    PanelManager.close();
                }
            }
        }
    }
}
