import QtQuick
import QtQuick.Shapes
import "../theme"
import "../services"

// Desktop telemetry card: glitching numeric readout over a glowing live graph.
// Feed it arrays (oldest -> newest) in seriesA / optional seriesB.
Rectangle {
    id: root

    property string title: "CPU.LOAD"
    property string tag: "0x01"

    property var seriesA: []
    property var seriesB: []
    property color colorA: Theme.accentGreen
    property color colorB: Theme.accentCyan

    property real floorMax: 100          // top of the scale (or its minimum when autoScale)
    property bool autoScale: false
    property real warnLevel: -1          // 0..1 of the scale; draws a warning rail, < 0 = none

    property string readout: "0"
    property string status: "NOMINAL"
    property color statusColor: Theme.accentGreen
    property bool critical: false
    property string subLeft: ""
    property string subRight: ""

    property int bootDelay: 0
    property bool powered: true

    // ---- interaction ---------------------------------------------------------------------------
    //   hover        crosshair + tooltip, readout switches to the value under the cursor
    //   wheel        zoom the time window (22 s / 45 s / 90 s / 3 min)
    //   left click   hold / resume the graph (frozen graphs can still be scrubbed)
    //   right click  reset zoom and resume
    property string kind: "percent"      // percent | temp | rate : how values are formatted
    property string tipLabelA: ""
    property string tipLabelB: ""

    readonly property var windowOptions: [45, 90, 180, 360]    // samples, 0.5 s each
    readonly property var windowLabels: ["22s", "45s", "90s", "3m"]
    property int windowIndex: 1

    // how the plot is drawn, per skin (lingo.json fx.graphStyle): line | bars | stars | sounder
    readonly property color colHeadSounder: Theme.accentYellow
    readonly property string style: Lingo.fx.graphStyle || "line"
    readonly property int windowSize: root.windowOptions[root.windowIndex]

    property bool paused: false
    property var frozenA: []
    property var frozenB: []

    function togglePause() {
        if (!root.paused) {
            root.frozenA = root.seriesA.slice();
            root.frozenB = root.seriesB.slice();
        }
        root.paused = !root.paused;
        clickFlashAnim.restart();
    }

    function fmt(v) {
        if (root.kind === "rate") {
            if (v >= 1048576) return (v / 1048576).toFixed(1) + "M";
            if (v >= 1024) return Math.round(v / 1024) + "K";
            return Math.round(v) + "B";
        }
        if (root.kind === "temp") return Math.round(v) + "C";
        return Math.round(v) + "%";
    }

    readonly property var viewA: root.paused ? root.frozenA : root.seriesA
    readonly property var viewB: root.paused ? root.frozenB : root.seriesB
    readonly property var winA: root.viewA.length > root.windowSize ? root.viewA.slice(root.viewA.length - root.windowSize) : root.viewA
    readonly property var winB: root.viewB.length > root.windowSize ? root.viewB.slice(root.viewB.length - root.windowSize) : root.viewB

    readonly property real scaleMax: {
        if (!root.autoScale) return root.floorMax;
        let m = root.floorMax;
        for (let i = 0; i < root.winA.length; i++) m = Math.max(m, root.winA[i] * 1.2);
        for (let j = 0; j < root.winB.length; j++) m = Math.max(m, root.winB[j] * 1.2);
        return m;
    }

    readonly property real peak: {
        let m = 0;
        for (let i = 0; i < root.winA.length; i++) m = Math.max(m, root.winA[i]);
        return m;
    }

    function buildPts(arr, w, h, top) {
        const n = arr.length;
        const out = [];
        if (n < 2 || w <= 0 || h <= 0 || top <= 0) return out;
        const dx = w / (root.windowSize - 1);
        const x0 = w - (n - 1) * dx;
        for (let i = 0; i < n; i++) {
            let v = arr[i] / top;
            v = Math.max(0, Math.min(1, v));
            out.push(Qt.point(x0 + i * dx, (h - 2) - v * (h - 6)));
        }
        return out;
    }

    // LED-meter columns, newest on the right; each column holds the peak of the samples it covers
    function barPaths(arr, w, h, top, pitch) {
        const n = arr.length;
        const out = [];
        const cols = Math.floor(w / pitch);
        if (n < 2 || cols < 2 || top <= 0 || h <= 0) return out;
        const per = root.windowSize / cols;
        const x0 = w - cols * pitch;
        for (let c = 0; c < cols; c++) {
            const a = Math.max(0, Math.floor(n - (cols - c) * per));
            const b = Math.floor(n - (cols - 1 - c) * per);
            if (b <= a) continue;
            let m = 0;
            for (let i = a; i < b && i < n; i++) m = Math.max(m, arr[i]);
            const y = (h - 1) - Math.max(0.02, Math.min(1, m / top)) * (h - 3);
            const x = x0 + c * pitch + pitch / 2;
            out.push([Qt.point(x, h - 1), Qt.point(x, y)]);
        }
        return out;
    }

    // sample markers: every third point, plus the highest one
    function starPaths(pts, arr) {
        const out = [];
        let hi = -1, hv = -1;
        for (let i = 0; i < pts.length; i++) if (arr[i] > hv) { hv = arr[i]; hi = i; }
        for (let i = pts.length - 1; i >= 0; i -= 3) if (i !== hi) out.push([pts[i], Qt.point(pts[i].x + 0.01, pts[i].y)]);
        return out;
    }

    function closeArea(pts, h) {
        if (pts.length < 2) return [];
        const a = pts.slice();
        a.push(Qt.point(pts[pts.length - 1].x, h));
        a.push(Qt.point(pts[0].x, h));
        return a;
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property var ptsA: buildPts(root.winA, plot.width, plot.height, root.scaleMax)
    readonly property var ptsB: buildPts(root.winB, plot.width, plot.height, root.scaleMax)

    // ---- scrub state: where the pointer sits inside the plot, mapped to a sample ----------------
    readonly property point pp: plot.mapFromItem(ma, ma.mouseX, ma.mouseY)
    readonly property bool scrubbing: ma.containsMouse && root.ptsA.length > 1
                                      && root.pp.x >= 0 && root.pp.x <= plot.width
                                      && root.pp.y >= -6 && root.pp.y <= plot.height + 6
    readonly property int scrubIdx: {
        const n = root.winA.length;
        if (n < 2) return 0;
        const dx = plot.width / (root.windowSize - 1);
        const x0 = plot.width - (n - 1) * dx;
        return Math.max(0, Math.min(n - 1, Math.round((root.pp.x - x0) / dx)));
    }
    readonly property real scrubSecondsAgo: (root.winA.length - 1 - root.scrubIdx) * 0.5
    readonly property real scrubA: root.scrubbing && root.scrubIdx < root.winA.length ? root.winA[root.scrubIdx] : 0
    readonly property real scrubB: root.scrubbing && root.scrubIdx < root.winB.length ? root.winB[root.scrubIdx] : 0
    readonly property bool hasB: root.winB.length > 1
    readonly property point scrubPtA: root.ptsA.length > root.scrubIdx ? root.ptsA[root.scrubIdx] : Qt.point(0, 0)
    readonly property point scrubPtB: root.ptsB.length > root.scrubIdx ? root.ptsB[root.scrubIdx] : Qt.point(0, 0)
    readonly property var areaA: closeArea(root.ptsA, plot.height)

    color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.72) : Qt.rgba(0.93, 0.96, 0.95, 0.86)
    border.width: 1
    border.color: root.paused
        ? Qt.rgba(Theme.accentYellow.r, Theme.accentYellow.g, Theme.accentYellow.b, 0.55 + 0.35 * ((Math.floor(Theme.frame / 12) % 2 === 0) ? 1 : 0))
        : Qt.rgba(root.colorA.r, root.colorA.g, root.colorA.b, (ma.containsMouse ? 0.5 : 0.22) + 0.40 * Theme.pulse(1, root.bootDelay / 1000.0))
    radius: Theme.radiusMedium
    opacity: 0
    visible: opacity > 0.01
    transformOrigin: Item.Center

    // ---- power-on, replayed whenever `powered` flips true (welcome finished) -------------------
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

    // ---- frame: reticles + comets --------------------------------------------------------------
    readonly property real reticle: Lingo.fx.reticles ? 7 + 6 * Theme.pulse(2, root.bootDelay / 700.0) : 0
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.reticle; height: 2; color: root.colorA; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: root.reticle; color: root.colorA; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.reticle; height: 2; color: Theme.accentCyan; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: root.reticle; color: Theme.accentCyan; z: 5 }

    EdgeSweep {
        visible: root.style === "line"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: root.colorA
        sweepWidth: 70
        speed: 1
        offset: root.bootDelay / 2400.0
        z: 5
    }
    EdgeSweep {
        visible: root.style === "line"
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentCyan
        sweepWidth: 70
        speed: 1
        offset: 0.5 + root.bootDelay / 2400.0
        reverse: true
        z: 5
    }

    // ---- header: title + hex tag ---------------------------------------------------------------
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 10
        anchors.topMargin: 8
        height: 12

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "[" + root.title + "]"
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
                text: "[" + root.windowLabels[root.windowIndex] + "]"
                color: root.windowIndex === 1 ? Theme.fgSubtle : Theme.accentYellow
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: root.windowIndex === 1 ? Font.Normal : Font.Bold
            }
            Text {
                text: root.tag
                color: Theme.fgSubtle
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
        }
    }

    // ---- readout + status ------------------------------------------------------------------------
    Item {
        id: readoutRow
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 2
        height: 30

        GlitchText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.scrubbing ? root.fmt(root.scrubA) : root.readout
            pixelSize: 24
            color: root.colorA
            minGapMs: 3500 + root.bootDelay
            maxGapMs: 12000
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                color: root.paused ? Theme.accentYellow : root.statusColor
                opacity: root.critical ? ((Math.floor(Theme.frame / 6) % 2 === 0) ? 1.0 : 0.15) : 0.5 + 0.5 * Theme.pulse(1, 0)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.scrubbing ? ("-" + root.scrubSecondsAgo.toFixed(1) + "s") : (root.paused ? Lingo.s.held : root.status)
                color: root.paused ? Theme.accentYellow : root.statusColor
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }
        }
    }

    // ---- footer ----------------------------------------------------------------------------------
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
            text: ma.containsMouse && !root.scrubbing ? Lingo.s.graphHint : root.subLeft
            color: ma.containsMouse && !root.scrubbing ? Theme.accentCyan : Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.subRight
            color: Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
    }

    // ---- plot ------------------------------------------------------------------------------------
    Item {
        id: plot
        anchors.top: readoutRow.bottom
        anchors.bottom: footer.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        clip: true

        readonly property real dx: plot.width / (root.windowSize - 1)
        readonly property real gridStep: plot.dx * 12                    // 12 samples = one 6 s fx loop
        readonly property real scroll: Theme.phase * plot.gridStep       // seamless: wraps exactly one cell

        // horizontal rails
        Repeater {
            model: 3
            Rectangle {
                y: plot.height * (index + 1) / 4
                width: plot.width
                height: 1
                color: Theme.accentGreen
                opacity: 0.07
            }
        }

        // vertical ticks drifting left with the data
        Repeater {
            model: plot.gridStep > 1 ? Math.ceil(plot.width / plot.gridStep) + 2 : 0
            Rectangle {
                x: index * plot.gridStep - plot.scroll
                width: 1
                height: plot.height
                color: Theme.accentGreen
                opacity: 0.06
            }
        }

        // warning rail
        Rectangle {
            visible: root.warnLevel >= 0
            y: (plot.height - 2) - root.warnLevel * (plot.height - 6)
            width: plot.width
            height: 1
            color: Theme.accentRed
            opacity: 0.35
        }

        Shape {
            visible: root.style === "line"
            anchors.fill: parent
            layer.enabled: true
            layer.samples: 4

            // area fill
            ShapePath {
                strokeColor: "transparent"
                strokeWidth: 1
                fillGradient: LinearGradient {
                    x1: 0
                    y1: 0
                    x2: 0
                    y2: plot.height
                    GradientStop { position: 0.0; color: root.alpha(root.colorA, 0.32) }
                    GradientStop { position: 1.0; color: root.alpha(root.colorA, 0.0) }
                }
                PathPolyline { path: root.areaA }
            }

            // glow underlay, series A
            ShapePath {
                strokeColor: root.alpha(root.colorA, 0.20)
                strokeWidth: 6
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.ptsA }
            }
            // crisp line, series A
            ShapePath {
                strokeColor: root.colorA
                strokeWidth: 1.6
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.ptsA }
            }

            // series B glow + line
            ShapePath {
                strokeColor: root.alpha(root.colorB, 0.16)
                strokeWidth: 5
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.ptsB }
            }
            ShapePath {
                strokeColor: root.colorB
                strokeWidth: 1.3
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.ptsB }
            }
        }

        // ---- skin-specific plots (no glow, no gradient fill) --------------------------------------------
        readonly property real pitch: Math.max(3, Math.round(plot.width / 36))

        // bars: segmented LED columns, series B as thin solid ticks, peak-hold rail
        Shape {
            visible: root.style === "bars"
            anchors.fill: parent
            ShapePath {
                strokeColor: root.alpha(root.colorB, 0.6)
                strokeWidth: 1.2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathMultiline { paths: root.style === "bars" ? root.barPaths(root.winB, plot.width, plot.height, root.scaleMax, plot.pitch) : [] }
            }
            ShapePath {
                strokeColor: root.colorA
                strokeWidth: plot.pitch * 0.6
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                strokeStyle: ShapePath.DashLine
                dashPattern: [1.1, 0.5]
                PathMultiline { paths: root.style === "bars" ? root.barPaths(root.winA, plot.width, plot.height, root.scaleMax, plot.pitch) : [] }
            }
        }
        Rectangle {
            visible: root.style === "bars" && root.peak > 0
            y: (plot.height - 2) - Math.min(1, root.peak / root.scaleMax) * (plot.height - 6)
            width: plot.width
            height: 1
            color: root.colorA
            opacity: 0.55
        }

        // stars: a thin constellation line with a dot on every third sample
        Shape {
            visible: root.style === "stars"
            anchors.fill: parent
            ShapePath {
                strokeColor: root.alpha(root.colorB, 0.4)
                strokeWidth: 0.8
                fillColor: "transparent"
                PathPolyline { path: root.style === "stars" ? root.ptsB : [] }
            }
            ShapePath {
                strokeColor: root.alpha(root.colorA, 0.55)
                strokeWidth: 0.9
                fillColor: "transparent"
                joinStyle: ShapePath.BevelJoin
                PathPolyline { path: root.style === "stars" ? root.ptsA : [] }
            }
            ShapePath {
                strokeColor: root.colorA
                strokeWidth: 2.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.style === "stars" ? root.starPaths(root.ptsA, root.winA) : [] }
            }
        }

        // sounder: a solid seabed profile with a crest line, series B dashed
        Shape {
            visible: root.style === "sounder"
            anchors.fill: parent
            ShapePath {
                strokeColor: "transparent"
                fillColor: root.alpha(root.colorA, 0.2)
                PathPolyline { path: root.style === "sounder" ? root.areaA : [] }
            }
            ShapePath {
                strokeColor: root.alpha(root.colorB, 0.7)
                strokeWidth: 1
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                PathPolyline { path: root.style === "sounder" ? root.ptsB : [] }
            }
            ShapePath {
                strokeColor: root.colorA
                strokeWidth: 1.4
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin
                PathPolyline { path: root.style === "sounder" ? root.ptsA : [] }
            }
        }

        // newest sample, plain square for the non-line skins
        Rectangle {
            visible: root.style !== "line" && root.ptsA.length > 1
            readonly property var head: root.ptsA.length > 0 ? root.ptsA[root.ptsA.length - 1] : Qt.point(0, 0)
            x: head.x - 2.5
            y: head.y - 2.5
            width: 5
            height: 5
            color: root.style === "sounder" ? root.colHeadSounder : "#ffffff"
        }

        // pulsing head marker on the newest sample
        Item {
            visible: root.ptsA.length > 1 && root.style === "line"
            readonly property var head: root.ptsA.length > 0 ? root.ptsA[root.ptsA.length - 1] : Qt.point(0, 0)
            x: head.x
            y: head.y

            Rectangle {
                width: 14
                height: 14
                radius: 7
                x: -7
                y: -7
                color: "transparent"
                border.color: root.colorA
                border.width: 1
                opacity: 0.55 * (1.0 - Theme.pulse(3, 0))
                scale: 0.5 + 1.0 * Theme.pulse(3, 0)
            }
            Rectangle {
                width: 5
                height: 5
                x: -2.5
                y: -2.5
                color: "#ffffff"
            }
        }

        // scrub crosshair and point markers
        Rectangle {
            visible: root.scrubbing
            x: root.scrubPtA.x
            width: 1
            height: plot.height
            color: "#ffffff"
            opacity: 0.35
        }
        Rectangle {
            visible: root.scrubbing
            x: root.scrubPtA.x - 3.5
            y: root.scrubPtA.y - 3.5
            width: 7
            height: 7
            radius: 3.5
            color: root.colorA
            border.color: "#ffffff"
            border.width: 1
        }
        Rectangle {
            visible: root.scrubbing && root.hasB
            x: root.scrubPtB.x - 3
            y: root.scrubPtB.y - 3
            width: 6
            height: 6
            radius: 3
            color: root.colorB
            border.color: "#ffffff"
            border.width: 1
        }

        ScanBeam {
            visible: root.style === "line"
            beamColor: root.colorA
            beamHeight: 18
            peak: 0.07
            speed: 1
            offset: root.bootDelay / 1800.0
        }
    }

    // ---- tooltip (outside the plot clip so it can overhang) ------------------------------------------
    Rectangle {
        id: tip
        visible: root.scrubbing
        z: 9
        color: Qt.rgba(0.02, 0.03, 0.04, 0.96)
        border.color: root.colorA
        border.width: 1
        width: tipText.implicitWidth + 12
        height: tipText.implicitHeight + 6
        x: Math.max(4, Math.min(root.width - width - 4, plot.x + root.scrubPtA.x - width / 2))
        y: plot.y + 2

        Text {
            id: tipText
            anchors.centerIn: parent
            text: (root.tipLabelA !== "" ? root.tipLabelA + " " : "") + root.fmt(root.scrubA) + (root.kind === "rate" ? "/s" : "")
                  + (root.hasB ? "  " + (root.tipLabelB !== "" ? root.tipLabelB + " " : "") + root.fmt(root.scrubB) + (root.kind === "rate" ? "/s" : "") : "")
            color: Theme.fg
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
    }

    // ---- click flash -----------------------------------------------------------------------------------
    Rectangle {
        id: clickFlash
        anchors.fill: parent
        radius: root.radius
        color: root.colorA
        opacity: 0
        z: 7
    }
    SequentialAnimation {
        id: clickFlashAnim
        NumberAnimation { target: clickFlash; property: "opacity"; from: 0.0; to: 0.30; duration: 40 }
        NumberAnimation { target: clickFlash; property: "opacity"; to: 0.0; duration: 260; easing.type: Easing.OutCubic }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        z: 8
        enabled: root.opacity > 0.5
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.CrossCursor

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.windowIndex = 1;
                if (root.paused) root.togglePause();
                else clickFlashAnim.restart();
            } else {
                root.togglePause();
            }
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) root.windowIndex = Math.max(0, root.windowIndex - 1);
            else if (wheel.angleDelta.y < 0) root.windowIndex = Math.min(root.windowOptions.length - 1, root.windowIndex + 1);
            wheel.accepted = true;
        }
    }
}
