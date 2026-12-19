import QtQuick
import QtQuick.Shapes
import "../theme"
import "../services"

// Desktop telemetry card, drawn like an instrument rather than a poster:
//   * one telemetry sample = one column. Raw readings, no easing, no resampling.
//   * the plot gets most of the card; the readout is the only large type
//   * colour carries information: columns go amber / red where the reading crossed a threshold
//   * status text only appears when something is off (a permanent "NOMINAL" says nothing)
//   * nothing loops. Motion happens when the card boots in, on hover, and when an alert starts.
//
// Interaction:
//   hover        crosshair + tooltip, readout switches to the value under the cursor
//   wheel        zoom the time window (30 s / 60 s / 2 min / 3 min)
//   left click   hold / resume the graph (frozen graphs can still be scrubbed)
//   right click  reset zoom and resume
Rectangle {
    id: root

    property string title: "CPU.LOAD"
    property string tag: ""              // no longer drawn; kept so existing callers still load

    property var seriesA: []             // oldest -> newest, one entry per second
    property var seriesB: []
    property color colorA: Theme.accentGreen
    property color colorB: Theme.accentCyan
    property color readoutColor: root.colorA

    property real floorMax: 100          // top of the scale (or its minimum when autoScale)
    property bool autoScale: false
    property real cautionLevel: -1       // 0..1 of the scale: columns at or above turn amber, < 0 = none
    property real warnLevel: -1          // 0..1 of the scale: columns at or above turn red + dashed rail

    property string readout: "0"
    property string status: ""
    property color statusColor: Theme.accentGreen
    property bool alert: false           // status text is only shown while this is true
    property bool critical: false
    property string subLeft: ""
    property string subRight: ""

    property int bootDelay: 0
    property bool powered: true

    property string kind: "percent"      // percent | temp | rate : how values are formatted
    property string tipLabelA: ""
    property string tipLabelB: ""

    readonly property real sampleSec: 1.0
    readonly property var windowOptions: [30, 60, 120, 180]     // samples
    readonly property var windowLabels: ["30s", "60s", "2m", "3m"]
    property int windowIndex: 1
    readonly property int windowSize: root.windowOptions[root.windowIndex]

    // how the plot is drawn, per skin (lingo.json fx.graphStyle): line | bars | stars | sounder
    readonly property string style: Lingo.fx.graphStyle || "line"
    readonly property string fxStyle: Lingo.fx.style
    readonly property bool crt: root.fxStyle === "crt"

    // ---- hold / resume -------------------------------------------------------------------------
    property bool paused: false
    property var frozenA: []
    property var frozenB: []

    function togglePause() {
        if (!root.paused) {
            root.frozenA = root.seriesA.slice();
            root.frozenB = root.seriesB.slice();
        }
        root.paused = !root.paused;
        flashAnim.restart();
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

    // a second series that never leaves zero (dGPU asleep) gets no ink at all
    readonly property bool bActive: {
        for (let i = 0; i < root.winB.length; i++) if (root.winB[i] > 0) return true;
        return false;
    }

    readonly property real scaleMax: {
        if (!root.autoScale) return root.floorMax;
        let m = root.floorMax;
        for (let i = 0; i < root.winA.length; i++) m = Math.max(m, root.winA[i] * 1.15);
        for (let j = 0; j < root.winB.length; j++) m = Math.max(m, root.winB[j] * 1.15);
        return m;
    }

    readonly property real peak: {
        let m = 0;
        for (let i = 0; i < root.winA.length; i++) m = Math.max(m, root.winA[i]);
        return m;
    }

    // ---- geometry: sample i of n sits in slot (windowSize - n + i); newest is the rightmost slot ----
    readonly property real slot: plot.width / root.windowSize
    readonly property int barW: Math.max(1, Math.round(root.slot) - 1)

    function cx(i, n) { return (root.windowSize - n + i + 0.5) * root.slot; }

    function yOf(v, h, top) {
        const f = Math.max(0, Math.min(1, v / top));
        return (h - 1) - f * (h - 4);
    }

    function buildPts(arr, h, top) {
        const n = arr.length;
        const out = [];
        if (n < 2 || h <= 0 || top <= 0 || plot.width <= 0) return out;
        for (let i = 0; i < n; i++) out.push(Qt.point(root.cx(i, n), root.yOf(arr[i], h, top)));
        return out;
    }

    // columns, split by how bad the reading was: [normal, caution, warn]
    function barSegs(arr, h, top) {
        const res = [[], [], []];
        const n = arr.length;
        if (n < 1 || h <= 0 || top <= 0 || plot.width <= 0) return res;
        const cLim = root.cautionLevel >= 0 ? root.cautionLevel * top : Infinity;
        const wLim = root.warnLevel >= 0 ? root.warnLevel * top : Infinity;
        for (let i = 0; i < n; i++) {
            const v = arr[i];
            const x = Math.round((root.windowSize - n + i) * root.slot) + root.barW / 2;
            const k = v >= wLim ? 2 : (v >= cLim ? 1 : 0);
            res[k].push([Qt.point(x, h), Qt.point(x, root.yOf(v, h, top))]);
        }
        return res;
    }

    // stars sit on local highs only, plus the newest sample
    function starPaths(pts, arr, top) {
        const out = [];
        for (let i = 1; i < pts.length - 1; i++) {
            if (arr[i] > arr[i - 1] && arr[i] >= arr[i + 1] && arr[i] >= top * 0.25)
                out.push([pts[i], Qt.point(pts[i].x + 0.01, pts[i].y)]);
        }
        if (pts.length > 0) out.push([pts[pts.length - 1], Qt.point(pts[pts.length - 1].x + 0.01, pts[pts.length - 1].y)]);
        return out;
    }

    function closeArea(pts, h) {
        if (pts.length < 2) return [];
        const a = pts.slice();
        a.push(Qt.point(pts[pts.length - 1].x, h));
        a.push(Qt.point(pts[0].x, h));
        return a;
    }

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    readonly property var ptsA: (root.style === "bars") ? [] : buildPts(root.winA, plot.height, root.scaleMax)
    readonly property var ptsB: (root.style === "bars" || !root.bActive) ? [] : buildPts(root.winB, plot.height, root.scaleMax)
    readonly property var barsA: (root.style === "bars") ? barSegs(root.winA, plot.height, root.scaleMax) : [[], [], []]
    readonly property var barsB: (root.style === "bars" && root.bActive) ? buildPts(root.winB, plot.height, root.scaleMax) : []
    readonly property var areaA: closeArea(root.ptsA, plot.height)

    // time ticks every 10 samples, pinned to the data so they travel with it
    property int _count: 0
    onSeriesAChanged: { if (!root.paused) root._count++; }
    readonly property var tickXs: {
        const n = root.winA.length;
        const out = [];
        for (let i = 0; i < n; i++) if (((root._count - (n - 1 - i)) % 10 + 10) % 10 === 0) out.push(root.cx(i, n));
        return out;
    }

    // ---- scrub: where the pointer sits inside the plot, mapped to a sample ---------------------------
    readonly property point pp: plot.mapFromItem(ma, ma.mouseX, ma.mouseY)
    readonly property bool scrubbing: ma.containsMouse && root.winA.length > 1
                                      && root.pp.x >= 0 && root.pp.x <= plot.width
                                      && root.pp.y >= -6 && root.pp.y <= plot.height + 6
    readonly property int scrubIdx: {
        const n = root.winA.length;
        if (n < 2) return 0;
        return Math.max(0, Math.min(n - 1, Math.round(root.pp.x / root.slot - 0.5 - (root.windowSize - n))));
    }
    readonly property real scrubSecondsAgo: (root.winA.length - 1 - root.scrubIdx) * root.sampleSec
    readonly property real scrubA: root.scrubbing && root.scrubIdx < root.winA.length ? root.winA[root.scrubIdx] : 0
    readonly property real scrubB: root.scrubbing && root.scrubIdx < root.winB.length ? root.winB[root.scrubIdx] : 0
    readonly property bool hasB: root.winB.length > 1 && root.bActive
    readonly property real scrubX: root.cx(root.scrubIdx, root.winA.length)
    readonly property real scrubYA: root.yOf(root.scrubA, plot.height, root.scaleMax)
    readonly property real scrubYB: root.yOf(root.scrubB, plot.height, root.scaleMax)

    // ---- boot choreography ------------------------------------------------------------------------
    // frame draws first, then the text resolves, then the data paints in. Each skin does it its own way:
    //   crt    the frame snaps open from a line; text and data arrive in visible steps, data scans in left to right
    //   warp   the frame settles in softly; the data blooms out from the centre
    //   dive   the frame rises a few pixels; the data fills upward like a water level
    property real boot: 0
    function stage(a, b) {
        const t = Math.max(0, Math.min(1, (root.boot - a) / (b - a)));
        return root.crt ? Math.floor(t * 8) / 8 : t;
    }
    readonly property real tFrame: root.stage(0.0, 0.28)
    readonly property real tText: root.stage(0.22, 0.50)
    readonly property real tPlot: root.stage(0.42, 1.0)

    color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.72) : Qt.rgba(0.93, 0.96, 0.95, 0.86)
    radius: Theme.radiusMedium
    border.width: 1
    border.color: root.paused ? root.alpha(Theme.accentYellow, 0.65)
                : root.critical ? root.alpha(Theme.accentRed, 0.75)
                : ma.containsMouse ? root.alpha(root.colorA, 0.50)
                : root.alpha(Theme.fg, 0.16)
    opacity: root.crt ? (root.tFrame > 0 ? 1 : 0) : root.tFrame
    visible: opacity > 0.01

    transform: [
        Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.fxStyle === "warp" ? 0.94 + 0.06 * root.tFrame : 1
            yScale: root.crt ? 0.04 + 0.96 * root.tFrame : (root.fxStyle === "warp" ? 0.94 + 0.06 * root.tFrame : 1)
        },
        Translate { y: root.fxStyle === "dive" ? (1 - root.tFrame) * 9 : 0 }
    ]

    SequentialAnimation {
        id: bootAnim
        PauseAnimation { duration: root.bootDelay }
        NumberAnimation {
            target: root
            property: "boot"
            from: 0
            to: 1
            duration: root.crt ? 760 : (root.fxStyle === "warp" ? 1150 : 1350)
            easing.type: root.crt ? Easing.Linear : (root.fxStyle === "warp" ? Easing.OutExpo : Easing.InOutSine)
        }
    }

    function _applyPower() {
        bootAnim.stop();
        if (root.powered) {
            if (Theme.fxEnabled) {
                root.boot = 0;
                bootAnim.restart();
            } else {
                root.boot = 1;
            }
        } else {
            root.boot = 0;
        }
    }
    onPoweredChanged: root._applyPower()
    Component.onCompleted: root._applyPower()

    // an alert starting is the one thing worth interrupting the eye for
    onAlertChanged: {
        if (root.alert && root.boot >= 1) {
            flashAnim.restart();
            readoutText.glitch();
        }
    }

    // ---- header: title (or the controls hint while hovering) + state ----------------------------------
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 10
        anchors.topMargin: 8
        height: 12
        opacity: root.tText

        ScrambleText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: header.width - headerRight.width - 8
            elide: Text.ElideRight
            target: root.tText > 0 ? ((ma.containsMouse && !root.scrubbing) ? Lingo.s.graphHint : root.title) : ""
            color: (ma.containsMouse && !root.scrubbing) ? root.colorA : Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
            font.letterSpacing: 0.4
        }

        Row {
            id: headerRight
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
                visible: root.alert || root.paused
                text: root.paused ? Lingo.s.held : root.status
                color: root.paused ? Theme.accentYellow : root.statusColor
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
            }
            Text {
                text: root.scrubbing ? ("-" + root.scrubSecondsAgo.toFixed(0) + "s") : root.windowLabels[root.windowIndex]
                color: root.windowIndex === 1 && !root.scrubbing ? Theme.fgMuted : Theme.fgSubtle
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
        }
    }

    // ---- readout + two small facts --------------------------------------------------------------------
    Item {
        id: readoutRow
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 2
        height: 26
        opacity: root.tText

        GlitchText {
            id: readoutText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.scrubbing ? root.fmt(root.scrubA) : root.readout
            pixelSize: 22
            color: root.scrubbing ? Theme.fg : root.readoutColor
            // no random glitching: it only fires from onAlertChanged
            minGapMs: 86400000
            maxGapMs: 86400000
        }

        Column {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                anchors.right: parent.right
                text: root.subLeft
                color: Theme.fgSubtle
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
            Text {
                anchors.right: parent.right
                text: root.subRight
                color: Theme.fgMuted
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
            }
        }
    }

    // ---- plot -------------------------------------------------------------------------------------------
    Item {
        id: plot
        anchors.top: readoutRow.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 4
        anchors.bottomMargin: 9

        // baseline and the 50% rail are the scale, so they show before the data does
        Rectangle { y: plot.height - 1; width: plot.width; height: 1; color: Theme.fg; opacity: 0.22 * root.tText }
        Rectangle { y: Math.round(plot.height / 2); width: plot.width; height: 1; color: Theme.fg; opacity: 0.07 * root.tText }

        // the top of the scale, in the plot's own units
        Text {
            x: 0
            y: -1
            text: root.fmt(root.scaleMax)
            color: Theme.fgMuted
            opacity: root.tText
            font.family: Theme.fontMono
            font.pixelSize: 9
        }

        // the data paints in through this window; `content` keeps its full size inside it
        Item {
            id: revealClip
            clip: true
            visible: root.tPlot > 0          // a zero-size clip rect would mean "no clip" in Qt
            x: root.fxStyle === "warp" ? plot.width * (1 - root.tPlot) / 2 : 0
            y: root.fxStyle === "dive" ? plot.height * (1 - root.tPlot) : 0
            width: root.fxStyle === "dive" ? plot.width : plot.width * root.tPlot
            height: root.fxStyle === "dive" ? plot.height * root.tPlot : plot.height

            Item {
                x: -revealClip.x
                y: -revealClip.y
                width: plot.width
                height: plot.height

                // 10-sample time ticks, drawn under the data
                Repeater {
                    model: root.tickXs
                    Rectangle {
                        required property var modelData
                        x: Math.round(modelData)
                        width: 1
                        height: plot.height
                        color: Theme.fg
                        opacity: 0.05
                    }
                }

                // red rail where "bad" starts
                Shape {
                    visible: root.warnLevel >= 0
                    anchors.fill: parent
                    ShapePath {
                        strokeColor: root.alpha(Theme.accentRed, 0.45)
                        strokeWidth: 1
                        fillColor: "transparent"
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [2, 3]
                        startX: 0
                        startY: Math.round((plot.height - 1) - root.warnLevel * (plot.height - 4)) + 0.5
                        PathLine { x: plot.width; y: Math.round((plot.height - 1) - root.warnLevel * (plot.height - 4)) + 0.5 }
                    }
                }

                // bars: one flat column per sample, coloured by how bad the reading was
                Shape {
                    visible: root.style === "bars"
                    anchors.fill: parent
                    ShapePath {
                        strokeColor: root.colorA
                        strokeWidth: root.barW
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathMultiline { paths: root.barsA[0] }
                    }
                    ShapePath {
                        strokeColor: Theme.accentYellow
                        strokeWidth: root.barW
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathMultiline { paths: root.barsA[1] }
                    }
                    ShapePath {
                        strokeColor: Theme.accentRed
                        strokeWidth: root.barW
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap
                        PathMultiline { paths: root.barsA[2] }
                    }
                    ShapePath {
                        strokeColor: root.alpha(root.colorB, 0.95)
                        strokeWidth: 1
                        fillColor: "transparent"
                        joinStyle: ShapePath.MiterJoin
                        PathPolyline { path: root.barsB }
                    }
                }

                // line: a plain 1px trace with a flat wash under it
                Shape {
                    visible: root.style === "line"
                    anchors.fill: parent
                    layer.enabled: visible
                    layer.samples: 4
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: root.alpha(root.colorA, 0.10)
                        PathPolyline { path: root.areaA }
                    }
                    ShapePath {
                        strokeColor: root.alpha(root.colorB, 0.9)
                        strokeWidth: 1
                        fillColor: "transparent"
                        joinStyle: ShapePath.MiterJoin
                        PathPolyline { path: root.ptsB }
                    }
                    ShapePath {
                        strokeColor: root.colorA
                        strokeWidth: 1.25
                        fillColor: "transparent"
                        joinStyle: ShapePath.MiterJoin
                        PathPolyline { path: root.ptsA }
                    }
                }

                // stars: a hairline trace, with a point only where the reading peaked
                Shape {
                    visible: root.style === "stars"
                    anchors.fill: parent
                    layer.enabled: visible
                    layer.samples: 4
                    ShapePath {
                        strokeColor: root.alpha(root.colorB, 0.55)
                        strokeWidth: 1
                        fillColor: "transparent"
                        PathPolyline { path: root.ptsB }
                    }
                    ShapePath {
                        strokeColor: root.alpha(root.colorA, 0.75)
                        strokeWidth: 1
                        fillColor: "transparent"
                        joinStyle: ShapePath.BevelJoin
                        PathPolyline { path: root.ptsA }
                    }
                    ShapePath {
                        strokeColor: root.colorA
                        strokeWidth: 3
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathMultiline { paths: root.style === "stars" ? root.starPaths(root.ptsA, root.winA, root.scaleMax) : [] }
                    }
                }

                // sounder: a solid profile with a crest line; the second series is dashed
                Shape {
                    visible: root.style === "sounder"
                    anchors.fill: parent
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: root.alpha(root.colorA, 0.20)
                        PathPolyline { path: root.areaA }
                    }
                    ShapePath {
                        strokeColor: root.alpha(root.colorB, 0.75)
                        strokeWidth: 1
                        fillColor: "transparent"
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [3, 3]
                        PathPolyline { path: root.ptsB }
                    }
                    ShapePath {
                        strokeColor: root.colorA
                        strokeWidth: 1.25
                        fillColor: "transparent"
                        joinStyle: ShapePath.MiterJoin
                        PathPolyline { path: root.ptsA }
                    }
                }

                // "now": a still marker on the newest sample (the bars' last column already is one)
                Rectangle {
                    visible: root.style !== "bars" && root.ptsA.length > 1
                    readonly property var head: root.ptsA.length > 0 ? root.ptsA[root.ptsA.length - 1] : Qt.point(0, 0)
                    x: head.x - 1.5
                    y: head.y - 1.5
                    width: 3
                    height: 3
                    color: Theme.fg
                }
            }
        }

        // leading edge while the data scans in (crt only)
        Rectangle {
            visible: root.crt && root.tPlot > 0 && root.tPlot < 1
            x: plot.width * root.tPlot - 1
            width: 1
            height: plot.height
            color: root.colorA
        }

        // scrub crosshair and point markers
        Rectangle {
            visible: root.scrubbing
            x: Math.round(root.scrubX)
            width: 1
            height: plot.height
            color: Theme.fg
            opacity: 0.35
        }
        Rectangle {
            visible: root.scrubbing
            x: root.scrubX - 3
            y: root.scrubYA - 3
            width: 6
            height: 6
            radius: 3
            color: root.colorA
            border.color: Theme.fg
            border.width: 1
        }
        Rectangle {
            visible: root.scrubbing && root.hasB
            x: root.scrubX - 2.5
            y: root.scrubYB - 2.5
            width: 5
            height: 5
            radius: 2.5
            color: root.colorB
            border.color: Theme.fg
            border.width: 1
        }
    }

    // ---- tooltip (outside the plot so it can overhang) ------------------------------------------------
    Rectangle {
        visible: root.scrubbing
        z: 9
        color: Qt.rgba(0.02, 0.03, 0.04, 0.96)
        border.color: root.alpha(Theme.fg, 0.30)
        border.width: 1
        width: tipText.implicitWidth + 12
        height: tipText.implicitHeight + 6
        x: Math.max(4, Math.min(root.width - width - 4, plot.x + root.scrubX - width / 2))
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

    // ---- one-shot flash: on hold/resume and when an alert starts -----------------------------------------
    Rectangle {
        id: flash
        anchors.fill: parent
        radius: root.radius
        color: root.alert ? root.statusColor : root.colorA
        opacity: 0
        z: 7
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: flash; property: "opacity"; from: 0.0; to: 0.20; duration: 40 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.0; duration: 320; easing.type: Easing.OutCubic }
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
                else flashAnim.restart();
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
