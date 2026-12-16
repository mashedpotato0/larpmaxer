import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: root

    // modes: 0=SYSCALL, 1=HEXDUMP, 2=PKT_MON
    property int mode: 0
    property int tickIndex: 0
    property bool cursorOn: true
    property string currentPayload: "sys_epoll(4)"

    readonly property real totalNet: SystemInfoService.netRxRate + SystemInfoService.netTxRate
    readonly property bool isHot: SystemInfoService.cpuUsage >= 65 || SystemInfoService.cpuTemp >= 82
    readonly property bool isNetActive: totalNet >= 12288

    readonly property string statusTag: {
        if (SystemInfoService.cpuTemp >= 85) return "[THM.HI]";
        if (SystemInfoService.cpuUsage >= 75) return "[CPU.HI]";
        if (isNetActive) return "[PKT.IO]";
        if (mode === 1) return "[MEM.DX]";
        if (mode === 2) return "[IDS.OK]";
        return "[SYS.OK]";
    }

    readonly property color tagColor: {
        if (SystemInfoService.cpuTemp >= 85 || SystemInfoService.cpuUsage >= 75) return Theme.accentRed;
        if (isNetActive || SystemInfoService.cpuUsage >= 45) return Theme.accentCyan;
        return Theme.accentGreen;
    }

    readonly property var syscalls: [
        "sys_epoll(4)",
        "futex(0x1F)",
        "mmap(0x7F00)",
        "bpf_prog(OK)",
        "ioctl_tty(0)",
        "seccomp(PASS)",
        "recvmsg(FD3)"
    ]

    readonly property var packets: [
        "0x1F SYN>ACK",
        "0x8A TLS_OK",
        "0x3C NO_INTR",
        "0xA4 PKT_CLR",
        "0x5E ECC_VER",
        "0xC2 SSH_KEY"
    ]

    function nextTick() {
        tickIndex = (tickIndex + 1) % 64;
        if (mode === 0) {
            currentPayload = syscalls[tickIndex % syscalls.length];
        } else if (mode === 1) {
            let a = ((SystemInfoService.cpuUsage * 13 + tickIndex * 29) & 0xFF).toString(16).toUpperCase().padStart(2, '0');
            let b = ((SystemInfoService.ramPercent * 7 + tickIndex * 53) & 0xFF).toString(16).toUpperCase().padStart(2, '0');
            let c = ((Math.round(totalNet) + tickIndex * 17) & 0xFF).toString(16).toUpperCase().padStart(2, '0');
            currentPayload = "0x" + a + b + "::" + c;
        } else {
            currentPayload = packets[tickIndex % packets.length];
        }
    }

    implicitWidth: 146
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBgDark
    border.color: isHot ? Theme.accentRed : (isNetActive ? Theme.accentCyan : Theme.border)
    border.width: 1

    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

    Timer {
        interval: root.isHot ? 450 : (root.isNetActive ? 750 : 1400)
        running: true
        repeat: true
        onTriggered: root.nextTick()
    }

    Timer {
        interval: 520
        running: true
        repeat: true
        onTriggered: root.cursorOn = !root.cursorOn
    }

    Row {
        anchors.centerIn: parent
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.statusTag
            color: root.tagColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentPayload + (root.cursorOn ? "▌" : " ")
            color: Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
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
                PanelManager.toggle("notifications");
            } else {
                root.mode = (root.mode + 1) % 3;
                root.nextTick();
            }
        }
    }
}
