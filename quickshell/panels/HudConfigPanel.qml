import QtQuick
import "../theme"
import "../components"
import "../services"

GlassCard {
    id: root

    implicitWidth: 380
    implicitHeight: mainCol.implicitHeight + 28
    padding: 12
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.accentGreen

    readonly property var widgets: [
        { id: "cpu",   label: "CPU.LOAD",    desc: "CORE_UTIL_GRAPH",   tag: SystemInfoService.cpuUsage + "%" },
        { id: "mem",   label: "MEM.ALLOC",   desc: "RAM_USAGE_GRAPH",   tag: SystemInfoService.ramPercent + "%" },
        { id: "net",   label: "NET.LINK",    desc: "RX_TX_THROUGHPUT",  tag: SystemInfoService.netRxText },
        { id: "therm", label: "THERM.CORE",  desc: "THERMAL_TELEMETRY", tag: SystemInfoService.cpuTemp + "C" },
        { id: "gpu",   label: "GPU.PERF",    desc: "IGPU + RTX5060",    tag: SystemInfoService.gpuUsage + "%" },
        { id: "logs",  label: "PROC.LOGS",   desc: "EXEC_RUNQ_STREAM",  tag: "Q:" + SystemInfoService.runQueueCount },
        { id: "audio", label: "AUD.SPEC",    desc: "LIVE_FFT_SPECTRUM", tag: AudioVisualizer.active ? "ON" : "IDLE" },
        { id: "clock", label: "SYS.HUD",     desc: "MAIN_CLOCK_WIDGET", tag: "LVL-5" }
    ]

    readonly property var windowLabels: ["22s", "45s", "90s", "3m"]

    Column {
        id: mainCol
        anchors.centerIn: parent
        width: parent.width - 24
        spacing: 10

        // header
        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sliders"
                    size: 15
                    color: Theme.accentGreen
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[HUD.MATRIX // GRAPH_CTL]"
                    color: Theme.accentGreen
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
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

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        // skin selector: recolours the shell and picks the boot animation
        Item {
            width: parent.width
            height: 26

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "// SKIN"
                color: Theme.accentCyan
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: HudLayout.skinIds

                    IconButton {
                        required property string modelData
                        text: modelData.toUpperCase()
                        active: HudLayout.skin === modelData
                        implicitWidth: 78
                        implicitHeight: 24
                        onClicked: HudLayout.setSkin(modelData)
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        // quick presets row
        Row {
            width: parent.width
            spacing: 6

            IconButton {
                width: (parent.width - 18) / 4
                height: 26
                text: "ALL_ON"
                onClicked: HudLayout.setAllVisible(true)
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 26
                text: "GRAPHS"
                onClicked: HudLayout.setGraphsOnly()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 26
                text: "MINIMAL"
                onClicked: HudLayout.setMinimal()
            }

            IconButton {
                width: (parent.width - 18) / 4
                height: 26
                text: "ALL_OFF"
                iconColor: Theme.accentRed
                onClicked: HudLayout.setAllVisible(false)
            }
        }

        // per-widget toggle grid
        Grid {
            width: parent.width
            columns: 2
            rowSpacing: 6
            columnSpacing: 6

            Repeater {
                model: root.widgets

                Rectangle {
                    id: cardRow
                    required property var modelData
                    readonly property bool isOn: HudLayout.isVisible(modelData.id)

                    width: (parent.width - 6) / 2
                    height: 44
                    radius: Theme.radiusSmall
                    color: isOn ? Theme.cardBgActive : (rowMouse.containsMouse ? Theme.cardBgHover : Theme.cardBg)
                    border.color: isOn ? Theme.accentGreen : (rowMouse.containsMouse ? Theme.borderHover : Theme.border)
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: statePill.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            color: cardRow.isOn ? Theme.accentGreen : Theme.fgMuted
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 12
                            spacing: 1

                            Text {
                                width: parent.width
                                text: cardRow.modelData.label
                                color: cardRow.isOn ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeTiny
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: cardRow.modelData.desc
                                color: cardRow.isOn ? Theme.fgSubtle : Theme.fgMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Rectangle {
                        id: statePill
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 18
                        color: cardRow.isOn ? Theme.accentGreen : Theme.cardBgDark
                        border.color: cardRow.isOn ? Theme.accentCyan : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: cardRow.isOn ? "ON" : "OFF"
                            color: cardRow.isOn ? Theme.fgInverse : Theme.fgMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: HudLayout.toggleVisible(cardRow.modelData.id)
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        // graph time window selector
        Item {
            width: parent.width
            height: 26

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "// GRAPH_WINDOW"
                color: Theme.accentCyan
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: root.windowLabels

                    IconButton {
                        required property string modelData
                        required property int index
                        text: modelData
                        active: HudLayout.windowIndex === index
                        implicitWidth: 38
                        implicitHeight: 24
                        onClicked: HudLayout.setWindowIndex(index)
                    }
                }
            }
        }

        // layout + fx + boot audio actions
        Row {
            width: parent.width
            spacing: 6

            IconButton {
                width: (parent.width - 12) / 3
                height: 28
                text: "RESET_POS"
                onClicked: HudLayout.reset()
            }

            IconButton {
                width: (parent.width - 12) / 3
                height: 28
                text: HudLayout.welcomeSound ? "SFX:ON" : "SFX:OFF"
                active: HudLayout.welcomeSound
                onClicked: HudLayout.setWelcomeSound(!HudLayout.welcomeSound)
            }

            IconButton {
                width: (parent.width - 12) / 3
                height: 28
                text: "BOOT_FX"
                onClicked: {
                    PanelManager.close();
                    Quickshell.execDetached(["quickshell", "ipc", "call", "welcome", "replay"]);
                }
            }
        }

        Text {
            width: parent.width
            text: "TIP: SUPER+LMB DRAGS ANY CARD  //  SUPER+ALT+N TOGGLES PANEL"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: 9
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
