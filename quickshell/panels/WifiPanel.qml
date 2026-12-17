import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    implicitWidth: 340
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
                    name: "wifi"
                    size: 15
                    color: Theme.accentGreen
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lingo.s.wifiTitle
                    color: Theme.accentGreen
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeRegular
                    font.weight: Font.Bold
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                IconButton {
                    iconName: "refresh"
                    iconSize: 13
                    implicitWidth: 26
                    implicitHeight: 24
                    onClicked: NetworkService.scanNetworks()
                }

                IconButton {
                    iconName: "window-close"
                    iconSize: 12
                    implicitWidth: 24
                    implicitHeight: 24
                    onClicked: PanelManager.close()
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 48
            radius: Theme.radiusSmall
            color: Theme.cardBg
            border.color: NetworkService.isConnected ? Theme.accentGreen : Theme.border
            border.width: 1

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: NetworkService.wifiIcon
                    size: 18
                    color: NetworkService.wifiEnabled ? Theme.accentGreen : Theme.fgMuted
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: NetworkService.wifiEnabled ? (NetworkService.isConnected ? NetworkService.activeSsid : Lingo.s.noCarrier) : Lingo.s.rfOff
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                    }

                    Text {
                        text: NetworkService.wifiEnabled ? (NetworkService.isConnected ? (NetworkService.activeType === "wifi" ? Lingo.s.link80211 : Lingo.s.linkEth) : Lingo.s.selectAp) : Lingo.s.radioOff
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
                text: NetworkService.wifiEnabled ? Lingo.s.down : Lingo.s.upBtn
                implicitHeight: 26
                onClicked: NetworkService.toggleWifi()
            }
        }

        Text {
            visible: NetworkService.wifiEnabled
            text: Lingo.s.nodes + NetworkService.wifiNetworks.length + ")"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Column {
            width: parent.width
            spacing: 4
            visible: NetworkService.wifiEnabled

            Repeater {
                model: NetworkService.wifiNetworks.slice(0, 7)

                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Theme.radiusSmall
                    color: netMouse.containsMouse ? Theme.cardBgHover : (modelData.inUse ? Theme.cardBgActive : Theme.cardBg)
                    border.color: modelData.inUse ? Theme.accentGreen : (netMouse.containsMouse ? Theme.borderHover : Theme.border)
                    border.width: 1

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        SvgIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "wifi"
                            size: 13
                            color: modelData.inUse ? Theme.accentGreen : Theme.fgSubtle
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: modelData.ssid
                                color: modelData.inUse ? Theme.accentGreen : Theme.fg
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeTiny
                                font.weight: modelData.inUse ? Font.Bold : Font.Normal
                            }

                            Text {
                                text: (modelData.security || Lingo.s.open) + Lingo.s.rssi + modelData.signal + "%"
                                color: Theme.fgMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    IconButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.inUse ? Lingo.s.active : Lingo.s.link
                        implicitHeight: 22
                        onClicked: {
                            if (!modelData.inUse) {
                                SystemInfoService.launchTerminal("nmtui");
                                PanelManager.close();
                            }
                        }
                    }

                    MouseArea {
                        id: netMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            if (!modelData.inUse) {
                                SystemInfoService.launchTerminal("nmtui");
                                PanelManager.close();
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 32
            radius: Theme.radiusSmall
            color: Theme.cardBg
            border.color: Theme.border
            border.width: 1

            Row {
                anchors.centerIn: parent
                spacing: 6

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sliders"
                    size: 13
                    color: Theme.accentCyan
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lingo.s.nmtui
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    SystemInfoService.launchTerminal("nmtui");
                    PanelManager.close();
                }
            }
        }
    }
}
