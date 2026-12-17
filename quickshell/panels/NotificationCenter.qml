import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    implicitWidth: 380
    implicitHeight: Math.min(640, contentCol.implicitHeight + 28)
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.borderHover
    radius: Theme.radiusCard

    property bool showSleepMenu: false

    Column {
        id: contentCol
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                SvgIcon {
                    name: "sliders"
                    size: 14
                    color: Theme.accentGreen
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: Lingo.s.ncTitle
                    color: Theme.accentGreen
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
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

        // live kernel diagnostics strip
        Rectangle {
            width: parent.width
            height: 28
            radius: Theme.radiusSmall
            color: Theme.cardBg
            border.color: Theme.border
            border.width: 1

            Row {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    text: Lingo.s.cpu + SystemInfoService.cpuUsage + "%"
                    color: SystemInfoService.cpuUsage >= 75 ? Theme.accentRed : Theme.accentGreen
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                Text {
                    text: Lingo.s.mem + SystemInfoService.ramUsedGb.toFixed(1) + "/" + SystemInfoService.ramTotalGb.toFixed(0) + "G"
                    color: SystemInfoService.ramPercent >= 80 ? Theme.accentYellow : Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                Text {
                    text: Lingo.s.thm + SystemInfoService.cpuTemp + "C"
                    color: SystemInfoService.cpuTemp >= 82 ? Theme.accentRed : Theme.fgSubtle
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                }

                Text {
                    text: Lingo.s.up + SystemInfoService.uptimeLabel
                    color: Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                }
            }
        }

        // quick settings toggles grid
        Grid {
            width: parent.width
            columns: 4
            rowSpacing: 6
            columnSpacing: 6

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: SystemInfoService.networkIcon
                text: SystemInfoService.networkType === "wifi" ? Lingo.s.wlan : Lingo.s.eth
                active: SystemInfoService.networkConnected
                onClicked: SystemInfoService.launchTerminal()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: AudioService.volumeIcon
                text: AudioService.muted ? Lingo.s.mute : Lingo.s.aud
                active: !AudioService.muted
                onClicked: AudioService.toggleMute()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: NotificationService.dndEnabled ? "bell-off" : "bell"
                text: Lingo.s.dndShort
                active: NotificationService.dndEnabled
                onClicked: NotificationService.toggleDnd()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: Theme.isDark ? "moon" : "sun"
                text: Theme.isDark ? Lingo.s.dark : Lingo.s.lite
                active: Theme.isDark
                onClicked: Theme.toggleDarkMode()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: "camera"
                text: Lingo.s.snap
                onClicked: {
                    HyprlandService.execApp("command -v grim >/dev/null 2>&1 && grim ~/screenshot-$(date +%s).png || true");
                    PanelManager.close();
                }
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: "cloud"
                text: WarpService.isConnected ? Lingo.s.wrpOn : Lingo.s.wrpOff
                active: WarpService.isConnected
                onClicked: WarpService.toggle()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: "moon"
                text: SystemInfoService.sleepTimerActive ? SystemInfoService.sleepTimerLabel : Lingo.s.idle
                active: SystemInfoService.sleepTimerActive
                onClicked: SystemInfoService.cycleSleepTimer()
                onRightClicked: {
                    root.showSleepMenu = !root.showSleepMenu;
                }
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 44
                iconName: "lock"
                text: Lingo.s.lock
                onClicked: {
                    SystemInfoService.lockSession();
                    PanelManager.close();
                }
            }
        }

        // expandable sleep timer selector
        Rectangle {
            id: sleepMenu
            visible: root.showSleepMenu
            width: parent.width
            height: root.showSleepMenu ? 38 : 0
            radius: Theme.radiusSmall
            color: Theme.cardBgActive
            border.color: Theme.accentCyan
            border.width: 1
            clip: true

            Behavior on height { NumberAnimation { duration: Theme.animFast } }

            Item {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    SvgIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "moon"
                        size: 14
                        color: Theme.accentCyan
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lingo.s.idlePre
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        font.weight: Font.Bold
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Repeater {
                        model: [5, 10, 15, 30, 45, 60, 0]
                        Rectangle {
                            width: 28
                            height: 24
                            radius: 0
                            color: (SystemInfoService.sleepTimerMinutes === modelData) ? Theme.accentGreen : (chipMouse.containsMouse ? Theme.cardBgHover : Theme.cardBg)
                            border.color: (SystemInfoService.sleepTimerMinutes === modelData) ? Theme.accentCyan : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData === 0 ? Lingo.s.offW : (modelData >= 60 ? (modelData / 60 + "H") : (modelData + "M"))
                                color: (SystemInfoService.sleepTimerMinutes === modelData) ? Theme.fgInverse : Theme.fg
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SystemInfoService.setSleepTimer(modelData);
                                    root.showSleepMenu = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            width: parent.width
            spacing: 8

            Row {
                width: parent.width
                spacing: 8

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: AudioService.volumeIcon
                    size: 15
                    color: Theme.accentCyan
                }

                CustomSlider {
                    width: parent.width - 66
                    height: 18
                    value: AudioService.volume
                    progressColor: AudioService.muted ? Theme.accentRed : Theme.accentCyan
                    onMoved: val => AudioService.setVolume(val)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: AudioService.volumePercent + "%"
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }
            }

            Row {
                width: parent.width
                spacing: 8

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sun"
                    size: 15
                    color: Theme.accentYellow
                }

                CustomSlider {
                    width: parent.width - 66
                    height: 18
                    value: SystemInfoService.brightness
                    progressColor: Theme.accentYellow
                    onMoved: val => SystemInfoService.setBrightness(val)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(SystemInfoService.brightness * 100) + "%"
                    color: Theme.accentYellow
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    text: Lingo.s.msgTitle
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                }

                Rectangle {
                    visible: NotificationService.unreadCount > 0
                    width: Math.max(18, notifCount.contentWidth + 6)
                    height: 16
                    radius: 0
                    color: Theme.accentRed
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: notifCount
                        anchors.centerIn: parent
                        text: NotificationService.unreadCount.toString()
                        color: Theme.fgInverse
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Lingo.s.purge
                iconName: "trash"
                iconSize: 12
                implicitHeight: 22
                visible: NotificationService.unreadCount > 0
                onClicked: NotificationService.clearAll()
            }
        }

        ListView {
            id: notifList
            width: parent.width
            height: Math.min(200, count > 0 ? (count * 64) : 70)
            clip: true
            model: NotificationService.notificationList
            spacing: 6

            delegate: Rectangle {
                id: notifCard
                width: notifList.width
                height: 58
                radius: Theme.radiusSmall
                color: Theme.cardBg
                border.color: Theme.border
                border.width: 1

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 3
                    radius: 0
                    color: (modelData.urgency === 2) ? Theme.accentRed : Theme.accentGreen
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    SvgIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "bell"
                        size: 15
                        color: (modelData.urgency === 2) ? Theme.accentRed : Theme.accentGreen
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 56
                        spacing: 2

                        Item {
                            width: parent.width
                            height: 14
                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "[" + (modelData.appName || Lingo.s.sys).toUpperCase() + "]"
                                color: Theme.accentCyan
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeTiny
                                font.weight: Font.Bold
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.timeStr || ""
                                color: Theme.fgMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeTiny
                            }
                        }

                        Text {
                            width: parent.width
                            text: modelData.summary || ""
                            color: Theme.fg
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: modelData.body || ""
                            color: Theme.fgSubtle
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                            elide: Text.ElideRight
                        }
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "window-close"
                        iconSize: 12
                        implicitWidth: 20
                        implicitHeight: 20
                        onClicked: NotificationService.dismissNotification(modelData)
                    }
                }
            }
        }

        Item {
            visible: NotificationService.unreadCount === 0
            width: parent.width
            height: 52

            Column {
                anchors.centerIn: parent
                spacing: 4
                SvgIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "bell"
                    size: 18
                    color: Theme.fgMuted
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Lingo.s.empty
                    color: Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        Row {
            width: parent.width
            height: 30
            spacing: 6

            IconButton {
                width: (parent.width - 18) / 4
                height: 28
                iconName: "lock"
                text: Lingo.s.lock
                onClicked: {
                    SystemInfoService.lockSession();
                    PanelManager.close();
                }
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 28
                iconName: "moon"
                text: SystemInfoService.sleepTimerActive ? SystemInfoService.sleepTimerLabel : Lingo.s.idle
                active: SystemInfoService.sleepTimerActive
                onClicked: SystemInfoService.cycleSleepTimer()
                onRightClicked: {
                    root.showSleepMenu = !root.showSleepMenu;
                }
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 28
                iconName: "reboot"
                text: Lingo.s.boot
                onClicked: {
                    SystemInfoService.reboot();
                    PanelManager.close();
                }
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 28
                iconName: "power"
                text: Lingo.s.halt
                iconColor: Theme.accentRed
                onClicked: {
                    SystemInfoService.poweroff();
                    PanelManager.close();
                }
            }
        }
    }
}
