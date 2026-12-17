import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "../theme"
import "../components"

PanelWindow {
    id: root

    property var targetScreen: null
    screen: targetScreen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Background
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bgDark

    // ================= HUD layout engine =================
    // Every card (clock + 4 stats + audio) is independent. SUPER+LMB drag moves one; the position is
    // saved as a screen fraction. Cards without a saved position use the defaults below.
    readonly property real hudMargin: 28
    readonly property real cardW: 195
    readonly property real cardH: 120
    readonly property real hudGap: 12
    readonly property real audioW: 402
    readonly property real audioH: 112
    readonly property real logsW: 402
    readonly property real logsH: 184

    // park the default stack on the side opposite the clock
    readonly property bool hudRight: (Theme.clockX + 200) < root.width / 2
    readonly property real hudTop: Theme.barHeight + 28
    readonly property bool twoCol: (hudTop + 5 * (cardH + hudGap) + audioH + 20) > root.height

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

    function defaultPos(id) {
        const stackW = root.twoCol ? (2 * root.cardW + root.hudGap) : root.cardW;
        const colX0 = root.hudRight ? root.width - root.hudMargin - stackW : root.hudMargin;
        const colX1 = colX0 + root.cardW + root.hudGap;
        const step = root.cardH + root.hudGap;
        const oppX = root.hudRight ? root.hudMargin : (root.width - root.hudMargin - root.logsW);
        if (id === "cpu")   return Qt.point(colX0, root.hudTop);
        if (id === "mem")   return root.twoCol ? Qt.point(colX1, root.hudTop) : Qt.point(colX0, root.hudTop + step);
        if (id === "net")   return root.twoCol ? Qt.point(colX0, root.hudTop + step) : Qt.point(colX0, root.hudTop + 2 * step);
        if (id === "therm") return root.twoCol ? Qt.point(colX1, root.hudTop + step) : Qt.point(colX0, root.hudTop + 3 * step);
        if (id === "gpu")   return root.twoCol ? Qt.point(colX0, root.hudTop + 2 * step) : Qt.point(colX0, root.hudTop + 4 * step);
        if (id === "logs")  return Qt.point(oppX, root.hudTop);
        if (id === "audio") return Qt.point(root.hudRight ? root.width - root.hudMargin - root.audioW : root.hudMargin,
                                            root.hudTop + (root.twoCol ? 3 : 5) * step);
        return Qt.point(root.hudMargin, root.hudTop);
    }

    // resolved, clamped position for a card of the given size
    function posFor(id, w, h) {
        const sv = HudLayout.saved[id];
        let x;
        let y;
        if (sv) {
            x = sv.fx * root.width;
            y = sv.fy * root.height;
        } else if (id === "clock") {
            x = Theme.clockX;
            y = Theme.clockY;
        } else {
            const d = root.defaultPos(id);
            x = d.x;
            y = d.y;
        }
        return Qt.point(root.clamp(x, 8, Math.max(8, root.width - w - 8)),
                        root.clamp(y, Theme.barHeight + 6, Math.max(Theme.barHeight + 6, root.height - h - 8)));
    }

    // ---- drag state ----
    property string dragId: ""
    property real dragX: 0
    property real dragY: 0
    property point dragOffset: Qt.point(0, 0)

    function itemFor(id) {
        if (id === "clock") return clockContainer;
        if (id === "cpu") return cpuCard;
        if (id === "mem") return memCard;
        if (id === "net") return netCard;
        if (id === "therm") return thermCard;
        if (id === "gpu") return gpuCard;
        if (id === "logs") return logsCard;
        if (id === "audio") return audioCard;
        return null;
    }

    function hitTest(px, py) {
        const order = ["audio", "logs", "gpu", "therm", "net", "mem", "cpu", "clock"];
        for (let i = 0; i < order.length; i++) {
            const it = root.itemFor(order[i]);
            if (it && it.opacity > 0.4 && px >= it.x && px <= it.x + it.width && py >= it.y && py <= it.y + it.height)
                return order[i];
        }
        return "";
    }

    function startDrag() {
        if (!hudCursor.hovered) return;          // pointer is on another screen, or over a window
        const p = hudCursor.point.position;
        const id = root.hitTest(p.x, p.y);
        if (id === "") return;
        const it = root.itemFor(id);
        root.dragOffset = Qt.point(p.x - it.x, p.y - it.y);
        root.dragX = it.x;
        root.dragY = it.y;
        root.dragId = id;
    }

    function moveDrag() {
        if (root.dragId === "") return;
        const it = root.itemFor(root.dragId);
        if (!it) return;
        const p = hudCursor.point.position;
        const snap = 8;
        root.dragX = root.clamp(Math.round((p.x - root.dragOffset.x) / snap) * snap, 8, Math.max(8, root.width - it.width - 8));
        root.dragY = root.clamp(Math.round((p.y - root.dragOffset.y) / snap) * snap, Theme.barHeight + 6, Math.max(Theme.barHeight + 6, root.height - it.height - 8));
    }

    function endDrag() {
        if (root.dragId === "") return;
        HudLayout.commit(root.dragId, root.dragX / root.width, root.dragY / root.height);
        root.dragId = "";
    }

    Connections {
        target: HudLayout
        function onGrabStarted() { root.startDrag(); }
        function onGrabEnded() { root.endDrag(); }
    }

    Image {
        id: bgImg
        anchors.fill: parent
        source: WallpaperService.wallpaperPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // subtle cyberdeck scrim over wallpaper (dark mode only)
    Rectangle {
        anchors.fill: parent
        color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.25) : Qt.rgba(0.92, 0.96, 0.94, 0.08)
    }

    // ================= tactical display layers (all driven by the shared 30 fps fx clock) =================

    // grid floor: vertical rails fixed, horizontal rails scroll upward one cell per 3 s, seamlessly
    Item {
        id: gridLayer
        anchors.fill: parent
        clip: true
        enabled: false

        readonly property int cell: 48
        readonly property real drift: ((Theme.phase * 2) % 1.0) * cell

        Repeater {
            model: Math.ceil(gridLayer.width / gridLayer.cell) + 1
            Rectangle {
                x: index * gridLayer.cell
                width: 1
                height: gridLayer.height
                color: Theme.accentGreen
                opacity: (index % 5 === 0) ? 0.13 : 0.05
            }
        }

        Repeater {
            model: Math.ceil(gridLayer.height / gridLayer.cell) + 2
            Rectangle {
                y: index * gridLayer.cell - gridLayer.drift
                width: gridLayer.width
                height: 1
                color: Theme.accentGreen
                opacity: 0.06
            }
        }
    }

    // falling data-stream columns
    Item {
        id: streams
        anchors.fill: parent
        clip: true
        enabled: false
        visible: Theme.fxRunning

        readonly property int cols: Math.max(8, Math.round(width / 150))
        readonly property string hexAlphabet: Lingo.fx.streamGlyphs
        onHexAlphabetChanged: {
            for (let i = 0; i < columns.count; i++)
                if (columns.itemAt(i)) columns.itemAt(i).glyphs = makeColumn();
        }

        function makeColumn() {
            let rows = 22, out = [];
            for (let r = 0; r < rows; r++) {
                let line = "";
                for (let c = 0; c < 2; c++)
                    line += hexAlphabet.charAt(Math.floor(Math.random() * hexAlphabet.length));
                out.push(line);
            }
            return out.join("\n");
        }

        Repeater {
            id: columns
            model: streams.cols

            Item {
                id: col
                readonly property int spd: 1 + (index % 3)
                readonly property real off: ((index * 0.6180339) % 1.0)
                readonly property real t: (((Theme.phase * spd + off) % 1.0) + 1.0) % 1.0
                property string glyphs: ""

                x: (index + 0.5) * (streams.width / streams.cols) + ((index * 37) % 40) - 20 + t * Lingo.fx.streamDrift
                width: 24
                height: body.implicitHeight
                y: -height + (Lingo.fx.streamDir > 0 ? t : 1 - t) * (streams.height + height)

                Component.onCompleted: glyphs = streams.makeColumn()

                Text {
                    id: body
                    text: col.glyphs
                    color: Theme.accentGreen
                    opacity: 0.13
                    lineHeight: 0.9
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                }
                // bright head glyph at the falling tip
                Text {
                    anchors.top: body.bottom
                    anchors.topMargin: -2
                    text: streams.hexAlphabet.charAt((Theme.frame + index * 5) % streams.hexAlphabet.length)
                    color: Theme.accentCyan
                    opacity: 0.55
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
            }
        }
    }

    // slow full-screen scan beams
    ScanBeam {
        beamColor: Theme.accentGreen
        beamHeight: 160
        peak: 0.045
        speed: 1
    }
    ScanBeam {
        beamColor: Theme.accentCyan
        beamHeight: 60
        peak: 0.03
        speed: 2
        offset: 0.5
    }

    // tactical desktop telemetry clock at calculated least busy region
    Rectangle {
        id: clockContainer
        readonly property point rp: root.posFor("clock", width, height)
        x: root.dragId === "clock" ? root.dragX : rp.x
        y: root.dragId === "clock" ? root.dragY : rp.y
        z: root.dragId === "clock" ? 50 : 1
        width: clockColumn.implicitWidth + 28
        height: clockColumn.implicitHeight + 20
        color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.72) : Qt.rgba(0.93, 0.96, 0.95, 0.86)
        border.width: 1
        radius: Theme.radiusMedium

        Behavior on x { enabled: root.dragId !== "clock"; NumberAnimation { duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        Behavior on y { enabled: root.dragId !== "clock"; NumberAnimation { duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

        // boot-in: held dark while the welcome sequence owns the screen, then powers on first
        opacity: 0
        visible: opacity > 0.01
        transformOrigin: Item.Center
        PowerOn { id: clockPower; target: clockContainer; delay: 120 }
        readonly property bool released: !Theme.bootGate && HudLayout.isVisible("clock")
        function applyPower() {
            if (clockContainer.released) {
                if (Theme.fxEnabled) clockPower.restart(); else clockContainer.opacity = 1;
            } else {
                clockPower.hide();
            }
        }
        onReleasedChanged: clockContainer.applyPower()
        Component.onCompleted: clockContainer.applyPower()

        // breathing frame
        border.color: Qt.rgba(Theme.accentGreen.r, Theme.accentGreen.g, Theme.accentGreen.b, 0.25 + 0.45 * Theme.pulse(1, 0))

        // corner reticles that breathe in and out
        readonly property real reticle: Lingo.fx.reticles ? 10 + 8 * Theme.pulse(2, 0) : 0
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: clockContainer.reticle; height: 2; color: Theme.accentGreen }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: clockContainer.reticle; color: Theme.accentGreen }
        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: clockContainer.reticle; height: 2; color: Theme.accentCyan }
        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: clockContainer.reticle; color: Theme.accentCyan }

        // comet along the top rail
        EdgeSweep {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            sweepColor: Theme.accentGreen
            sweepWidth: 120
            speed: 1
        }
        EdgeSweep {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            sweepColor: Theme.accentCyan
            sweepWidth: 120
            speed: 1
            offset: 0.5
            reverse: true
        }

        SystemClock {
            id: sysClock
            precision: SystemClock.Seconds
        }

        Column {
            id: clockColumn
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: Lingo.s.clockTag
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
                color: Theme.accentCyan
            }

            GlitchText {
                text: Qt.formatTime(sysClock.date, "HH:mm:ss")
                pixelSize: 64
                color: Theme.accentGreen
            }

            Text {
                text: Qt.formatDate(sysClock.date, "yyyy-MM-dd // ddd") + Lingo.s.epochSep + Math.floor(sysClock.date.getTime() / 1000)
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeRegular
                font.weight: Font.Medium
                color: Theme.fg
            }

            Text {
                text: Lingo.s.up + SystemInfoService.uptimeLabel + Lingo.s.cpuMid + SystemInfoService.cpuUsage + Lingo.s.memMid + SystemInfoService.ramPercent + Lingo.s.pctSep + SystemInfoService.cpuTemp + "C"
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.fgSubtle
            }
        }
    }

    // ================= live system metrics: five independent, draggable cards =================
    function level(v, warn, crit) {
        return v >= crit ? Theme.accentRed : (v >= warn ? Theme.accentYellow : Theme.accentGreen);
    }
    function label(v, warn, crit) {
        return v >= crit ? Lingo.s.critical : (v >= warn ? Lingo.s.loaded : Lingo.s.nominal);
    }
    readonly property bool hudPowered: !Theme.bootGate

    MetricGraph {
        id: cpuCard
        readonly property string hudId: "cpu"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== cpuCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== cpuCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.cardW
        height: root.cardH
        title: Lingo.s.wCpu
        kind: "percent"
        tag: "0x" + SystemInfoService.cpuUsage.toString(16).toUpperCase().padStart(2, "0")
        seriesA: MetricsHistory.cpu
        colorA: root.level(SystemInfoService.cpuUsage, 50, 80)
        readout: SystemInfoService.cpuUsage + "%"
        status: root.label(SystemInfoService.cpuUsage, 50, 80)
        statusColor: colorA
        critical: SystemInfoService.cpuUsage >= 80
        warnLevel: 0.8
        subLeft: Lingo.s.tShort + SystemInfoService.cpuTemp + "C"
        subRight: Lingo.s.peak + Math.round(peak)
        windowIndex: HudLayout.windowIndex
        powered: root.hudPowered && HudLayout.isVisible("cpu")
        bootDelay: 260
    }

    MetricGraph {
        id: memCard
        readonly property string hudId: "mem"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== memCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== memCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.cardW
        height: root.cardH
        title: Lingo.s.wMem
        kind: "percent"
        tag: SystemInfoService.ramUsedGb.toFixed(1) + "G"
        seriesA: MetricsHistory.ram
        colorA: root.level(SystemInfoService.ramPercent, 65, 85)
        readout: SystemInfoService.ramPercent + "%"
        status: root.label(SystemInfoService.ramPercent, 65, 85)
        statusColor: colorA
        critical: SystemInfoService.ramPercent >= 85
        warnLevel: 0.85
        subLeft: SystemInfoService.ramUsedGb.toFixed(1) + "/" + SystemInfoService.ramTotalGb.toFixed(1) + "GB"
        subRight: Lingo.s.peak + Math.round(peak)
        windowIndex: HudLayout.windowIndex
        powered: root.hudPowered && HudLayout.isVisible("mem")
        bootDelay: 380
    }

    MetricGraph {
        id: netCard
        readonly property string hudId: "net"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== netCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== netCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.cardW
        height: root.cardH
        title: Lingo.s.wNet
        kind: "rate"
        tipLabelA: "RX"
        tipLabelB: "TX"
        tag: Lingo.s.rxtx
        seriesA: MetricsHistory.rx
        seriesB: MetricsHistory.tx
        colorA: Theme.accentCyan
        colorB: Theme.accentYellow
        autoScale: true
        floorMax: 100 * 1024
        readout: SystemInfoService.netRxText
        status: SystemInfoService.networkConnected ? Lingo.s.linked : Lingo.s.offline
        statusColor: SystemInfoService.networkConnected ? Theme.accentCyan : Theme.accentRed
        critical: !SystemInfoService.networkConnected
        subLeft: Lingo.s.rx + SystemInfoService.netRxText
        subRight: Lingo.s.tx + SystemInfoService.netTxText
        windowIndex: HudLayout.windowIndex
        powered: root.hudPowered && HudLayout.isVisible("net")
        bootDelay: 500
    }

    MetricGraph {
        id: thermCard
        readonly property string hudId: "therm"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== thermCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== thermCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.cardW
        height: root.cardH
        title: Lingo.s.wTherm
        kind: "temp"
        tag: Lingo.s.upSp + SystemInfoService.uptimeLabel
        seriesA: MetricsHistory.temp
        colorA: Theme.accentCyan
        readout: SystemInfoService.cpuTemp + "C"
        status: SystemInfoService.cpuTemp >= 85 ? Lingo.s.critical : (SystemInfoService.cpuTemp >= 72 ? Lingo.s.hot : Lingo.s.cool)
        statusColor: SystemInfoService.cpuTemp >= 85 ? Theme.accentRed : (SystemInfoService.cpuTemp >= 72 ? Theme.accentYellow : Theme.accentCyan)
        critical: SystemInfoService.cpuTemp >= 85
        floorMax: 100
        warnLevel: 0.85
        subLeft: Lingo.s.tjmax
        subRight: Lingo.s.peak + Math.round(peak)
        windowIndex: HudLayout.windowIndex
        powered: root.hudPowered && HudLayout.isVisible("therm")
        bootDelay: 620
    }

    MetricGraph {
        id: gpuCard
        readonly property string hudId: "gpu"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== gpuCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== gpuCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.cardW
        height: root.cardH
        title: Lingo.s.wGpu
        kind: "percent"
        tipLabelA: "iGPU"
        tipLabelB: "dGPU"
        tag: SystemInfoService.gpuDgpuActive ? (Lingo.s.nv + SystemInfoService.gpuDgpuTemp + "C") : Lingo.s.cold
        seriesA: MetricsHistory.igpu
        seriesB: MetricsHistory.dgpu
        colorA: root.level(SystemInfoService.gpuIgpuUsage, 65, 90)
        colorB: Theme.accentCyan
        readout: SystemInfoService.gpuUsage + "%"
        status: SystemInfoService.gpuDgpuActive ? ("dGPU:" + SystemInfoService.gpuDgpuUsage + "%") : "iGPU"
        statusColor: SystemInfoService.gpuDgpuActive ? Theme.accentCyan : root.level(SystemInfoService.gpuIgpuUsage, 65, 90)
        critical: SystemInfoService.gpuTemp >= 88
        warnLevel: 0.85
        subLeft: "i:" + SystemInfoService.gpuIgpuUsage + "%(" + SystemInfoService.gpuIgpuTemp + "C)"
        subRight: SystemInfoService.gpuDgpuActive ? ("V:" + SystemInfoService.gpuDgpuVramUsedMb + "M") : ("V:" + SystemInfoService.gpuIgpuVramUsedMb + "M")
        windowIndex: HudLayout.windowIndex
        powered: root.hudPowered && HudLayout.isVisible("gpu")
        bootDelay: 740
    }

    ProcessLogsCard {
        id: logsCard
        readonly property string hudId: "logs"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== logsCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== logsCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.logsW
        height: root.logsH
        powered: root.hudPowered && HudLayout.isVisible("logs")
        bootDelay: 820
    }

    // live audio spectrum: appears only while something is making sound
    AudioVizCard {
        id: audioCard
        readonly property string hudId: "audio"
        readonly property point rp: root.posFor(hudId, width, height)
        x: root.dragId === hudId ? root.dragX : rp.x
        y: root.dragId === hudId ? root.dragY : rp.y
        z: root.dragId === hudId ? 50 : 1
        Behavior on x { enabled: root.dragId !== audioCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on y { enabled: root.dragId !== audioCard.hudId; NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        width: root.audioW
        height: root.audioH
        powered: AudioVisualizer.active && root.hudPowered && HudLayout.isVisible("audio")
        bootDelay: 80
    }

    // ---- drag feedback: amber frame + label around whatever is being moved ----
    Rectangle {
        readonly property var dragItem: root.itemFor(root.dragId)
        visible: root.dragId !== "" && dragItem !== null
        x: root.dragX - 4
        y: root.dragY - 4
        width: dragItem ? dragItem.width + 8 : 0
        height: dragItem ? dragItem.height + 8 : 0
        z: 100
        color: Qt.rgba(Theme.accentYellow.r, Theme.accentYellow.g, Theme.accentYellow.b, 0.06)
        border.color: Theme.accentYellow
        border.width: 2

        Text {
            anchors.left: parent.left
            anchors.bottom: parent.top
            anchors.bottomMargin: 3
            text: Lingo.s.move + root.dragId.toUpperCase() + "  [" + Math.round(root.dragX) + "," + Math.round(root.dragY) + "]"
            color: Theme.accentYellow
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
    }

    // pointer tracker on the topmost layer: passive, so cards keep their own hover/click handling.
    // It supplies the cursor position that drives SUPER+LMB dragging.
    Item {
        anchors.fill: parent
        z: 1000
        HoverHandler {
            id: hudCursor
            acceptedButtons: Qt.NoButton
            onPointChanged: root.moveDrag()
        }
    }
}
