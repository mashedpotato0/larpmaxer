import QtQuick
import Quickshell
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    implicitWidth: 320
    implicitHeight: 376
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.borderHover
    radius: Theme.radiusCard

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property int epochSec: Math.floor(clock.date.getTime() / 1000)

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // header
        Item {
            width: parent.width
            height: 62

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: Lingo.s.calTitle
                    color: Theme.accentYellow
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                Text {
                    text: Qt.formatTime(clock.date, "HH:mm:ss")
                    color: Theme.accentGreen
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                }

                Text {
                    text: Qt.formatDate(clock.date, "yyyy-MM-dd // dddd")
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.DemiBold
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.top: parent.top
                iconName: "window-close"
                iconSize: 12
                implicitWidth: 22
                implicitHeight: 22
                onClicked: PanelManager.close()
            }
        }

        // epoch and uptime telemetry strip
        Rectangle {
            width: parent.width
            height: 26
            radius: Theme.radiusSmall
            color: Theme.cardBg
            border.color: Theme.border
            border.width: 1

            Row {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    text: Lingo.s.epoch + root.epochSec
                    color: Theme.fgSubtle
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                }

                Text {
                    text: "0x" + root.epochSec.toString(16).toUpperCase()
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                Text {
                    text: Lingo.s.up + SystemInfoService.uptimeLabel
                    color: Theme.accentGreen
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

        // mini calendar month days grid
        Column {
            width: parent.width
            spacing: 8

            Row {
                width: parent.width
                spacing: (parent.width - (7 * 32)) / 6

                Repeater {
                    model: ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
                    Text {
                        width: 32
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        font.weight: Font.Bold
                    }
                }
            }

            Grid {
                id: daysGrid
                columns: 7
                rowSpacing: 4
                columnSpacing: (parent.width - (7 * 32)) / 6

                readonly property var currentDate: clock.date
                readonly property int currentDay: currentDate.getDate()
                readonly property int currentMonth: currentDate.getMonth()
                readonly property int currentYear: currentDate.getFullYear()

                readonly property int firstDayOfWeek: new Date(currentYear, currentMonth, 1).getDay()
                readonly property int daysInMonth: new Date(currentYear, currentMonth + 1, 0).getDate()

                Repeater {
                    model: 35

                    Rectangle {
                        readonly property int dayNum: index - daysGrid.firstDayOfWeek + 1
                        readonly property bool isCurrentMonth: dayNum >= 1 && dayNum <= daysGrid.daysInMonth
                        readonly property bool isToday: isCurrentMonth && dayNum === daysGrid.currentDay

                        width: 32
                        height: 26
                        radius: Theme.radiusSmall
                        color: isToday ? Theme.accentGreen : "transparent"
                        border.color: isToday ? Theme.accentCyan : "transparent"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: isCurrentMonth ? dayNum.toString().padStart(2, '0') : ""
                            color: isToday ? Theme.fgInverse : (isCurrentMonth ? Theme.fg : "transparent")
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: isToday ? Font.Bold : Font.Normal
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        // system status badges
        Row {
            width: parent.width
            spacing: 8

            Rectangle {
                width: (parent.width - 8) / 2
                height: 28
                radius: Theme.radiusSmall
                color: Theme.cardBg
                border.color: Theme.border
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    SvgIcon {
                        name: SystemInfoService.batteryIcon
                        size: 13
                        color: SystemInfoService.isCharging ? Theme.accentCyan : (SystemInfoService.batteryPercentage <= 15 ? Theme.accentRed : Theme.accentGreen)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: Lingo.s.pwr + SystemInfoService.batteryPercentage + "%"
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Rectangle {
                width: (parent.width - 8) / 2
                height: 28
                radius: Theme.radiusSmall
                color: Theme.cardBg
                border.color: Theme.border
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    SvgIcon {
                        name: SystemInfoService.networkIcon
                        size: 13
                        color: SystemInfoService.networkConnected ? Theme.accentGreen : Theme.accentRed
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: SystemInfoService.networkConnected ? Lingo.s.netOn : Lingo.s.netDown
                        color: Theme.fg
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeTiny
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
