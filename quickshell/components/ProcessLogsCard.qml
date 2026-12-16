import QtQuick
import "../theme"
import "../services"

// Desktop process & run-queue telemetry log card.
Rectangle {
    id: root

    property bool powered: true
    property int bootDelay: 0
    property bool paused: false
    property var frozenLogs: []

    readonly property var rows: root.paused ? root.frozenLogs : (SystemInfoService.procLogs || [])

    function togglePause() {
        if (!root.paused) {
            root.frozenLogs = (SystemInfoService.procLogs || []).slice();
        }
        root.paused = !root.paused;
    }

    function tagColor(tag) {
        if (tag === "RUNQ") return Theme.accentGreen;
        if (tag === "IOWT") return Theme.accentYellow;
        if (tag === "ZOMB") return Theme.accentRed;
        return Theme.accentCyan;
    }

    color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.76) : Qt.rgba(0.93, 0.96, 0.95, 0.88)
    border.width: 1
    border.color: root.paused
        ? Qt.rgba(Theme.accentYellow.r, Theme.accentYellow.g, Theme.accentYellow.b, 0.65)
        : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, (ma.containsMouse ? 0.55 : 0.25) + 0.35 * Theme.pulse(1, 0.35))
    radius: Theme.radiusMedium
    opacity: 0
    visible: opacity > 0.01
    transformOrigin: Item.Center

    PowerOn {
        id: powerOn
        target: root
        delay: root.bootDelay
    }

    function _applyPower() {
        if (root.powered) {
            if (Theme.fxEnabled) powerOn.restart();
            else root.opacity = 1;
        } else {
            powerOn.hide();
        }
    }
    onPoweredChanged: root._applyPower()
    Component.onCompleted: root._applyPower()

    // corner reticles
    readonly property real reticle: 7 + 5 * Theme.pulse(2, 0.3)
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.reticle; height: 2; color: Theme.accentCyan; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: root.reticle; color: Theme.accentCyan; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.reticle; height: 2; color: Theme.accentGreen; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: root.reticle; color: Theme.accentGreen; z: 5 }

    EdgeSweep {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentCyan
        sweepWidth: 90
        speed: 1
        offset: 0.2
        z: 5
    }
    EdgeSweep {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentGreen
        sweepWidth: 90
        speed: 1
        offset: 0.7
        reverse: true
        z: 5
    }

    // header
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 10
        anchors.topMargin: 8
        height: 14

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "[PROC.LOGS // QUEUE]"
            color: Theme.accentCyan
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
                text: "RUNQ:" + SystemInfoService.runQueueCount + "/" + SystemInfoService.totalTaskCount
                color: SystemInfoService.runQueueCount >= 6 ? Theme.accentYellow : Theme.accentGreen
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }

            Text {
                text: "LD:" + SystemInfoService.loadAvg1m
                color: Theme.fgSubtle
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
        }
    }

    // column labels
    Item {
        id: colLabels
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 5
        height: 12

        Text {
            anchors.left: parent.left
            text: "STATE   PID     PROCESS"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.weight: Font.Bold
        }
        Text {
            anchors.right: parent.right
            text: "CPU%   AGE"
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.weight: Font.Bold
        }
    }

    Rectangle {
        id: ruleTop
        anchors.top: colLabels.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 2
        height: 1
        color: Theme.border
    }

    // process list
    Column {
        id: listCol
        anchors.top: ruleTop.bottom
        anchors.bottom: footer.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        spacing: 2
        clip: true

        Repeater {
            model: root.rows.slice(0, 7)

            Item {
                required property var modelData
                required property int index
                width: listCol.width
                height: 16

                Rectangle {
                    anchors.fill: parent
                    color: (index === 0) ? Qt.rgba(Theme.accentGreen.r, Theme.accentGreen.g, Theme.accentGreen.b, 0.06) : "transparent"
                }

                Text {
                    id: stateLbl
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    text: "[" + modelData.tag + "]"
                    color: root.tagColor(modelData.tag)
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                Text {
                    id: pidLbl
                    anchors.left: stateLbl.right
                    anchors.leftMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    text: modelData.pid
                    color: Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }

                Text {
                    anchors.left: pidLbl.right
                    anchors.right: rightStats.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.comm
                    color: modelData.isRunning ? Theme.accentGreen : Theme.fg
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.weight: modelData.isRunning ? Font.Bold : Font.Normal
                    elide: Text.ElideRight
                }

                Row {
                    id: rightStats
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        text: modelData.cpu + "%"
                        color: parseFloat(modelData.cpu) >= 20 ? Theme.accentYellow : Theme.fgSubtle
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }

                    Text {
                        width: 38
                        horizontalAlignment: Text.AlignRight
                        text: modelData.elapsed
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }
        }
    }

    // footer
    Item {
        id: footer
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.bottomMargin: 7
        height: 11

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.paused ? "[PAUSED // CLICK TO RESUME]" : (ma.containsMouse ? "CLICK:HOLD  R-CLICK:HTOP" : "LATEST EXEC & RUNQ STREAM")
            color: root.paused ? Theme.accentYellow : (ma.containsMouse ? Theme.accentCyan : Theme.fgMuted)
            font.family: Theme.fontMono
            font.pixelSize: 9
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.paused ? "HELD" : "LIVE"
            color: root.paused ? Theme.accentYellow : Theme.accentGreen
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.weight: Font.Bold
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                SystemInfoService.launchTerminal("htop");
            } else {
                root.togglePause();
            }
        }
    }
}
