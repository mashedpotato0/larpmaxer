import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Mpris
import "../theme"
import "../services"

// desktop audio spectrum card. appears while audio is playing (AudioVisualizer.active).
//   hover        highlights a band and shows its approximate frequency and level
//   left click   cycle display mode: BARS / MIRROR / CURVE
//   wheel        sensitivity (gain)
//   right click  reset mode and gain
Rectangle {
    id: root

    property bool powered: true
    property int bootDelay: 0
    property int mode: 0
    readonly property var modeNames: Lingo.s.vizModes

    readonly property var bars: AudioVisualizer.bars
    readonly property var peaks: AudioVisualizer.peaks
    readonly property int n: root.bars.length
    readonly property color accent: AudioVisualizer.simulated ? Theme.accentYellow : Theme.accentGreen

    readonly property string combinedPlayingText: {
        const list = Mpris.players.values;
        const active = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing) {
                active.push(list[i].trackTitle || list[i].identity || Lingo.s.media);
            }
        }
        return active.length > 0 ? active.join(" + ") : Lingo.s.sysAudio;
    }

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    function bandColor(i, v) {
        if (v > 0.92) return Theme.accentRed;
        const t = root.n > 1 ? i / (root.n - 1) : 0;
        return Qt.rgba(0.0, 1.0 * (1 - t) + 0.94 * t, 0.25 * (1 - t) + 1.0 * t, 1.0);
    }

    function bandHz(i) {
        const hz = 50 * Math.pow(200, root.n > 1 ? i / (root.n - 1) : 0);
        return hz >= 1000 ? (hz / 1000).toFixed(1) + "kHz" : Math.round(hz) + "Hz";
    }

    function envelope(mirror) {
        const out = [];
        if (root.n < 2 || plot.width <= 0) return out;
        const dx = plot.width / (root.n - 1);
        const h = plot.height;
        for (let i = 0; i < root.n; i++) {
            const v = root.bars[i];
            out.push(Qt.point(i * dx, mirror ? (h / 2) - v * (h / 2 - 2) : (h - 2) - v * (h - 6)));
        }
        return out;
    }

    function closed(pts, baseY) {
        if (pts.length < 2) return [];
        const a = pts.slice();
        a.push(Qt.point(pts[pts.length - 1].x, baseY));
        a.push(Qt.point(pts[0].x, baseY));
        return a;
    }

    readonly property var topPts: root.envelope(root.mode === 1)
    readonly property var areaPts: root.closed(root.topPts, root.mode === 1 ? plot.height / 2 : plot.height)
    readonly property var mirrorPts: {
        const out = [];
        if (root.mode !== 2 || root.n < 2) return out;
        const dx = plot.width / (root.n - 1);
        for (let i = 0; i < root.n; i++) out.push(Qt.point(i * dx, plot.height / 2 + root.bars[i] * (plot.height / 2 - 2)));
        return out;
    }

    // pointer -> band
    readonly property point pp: plot.mapFromItem(ma, ma.mouseX, ma.mouseY)
    readonly property real slot: root.n > 0 ? plot.width / root.n : 1
    readonly property bool hoverBand: ma.containsMouse && root.n > 0 && root.pp.x >= 0 && root.pp.x <= plot.width
    && root.pp.y >= -6 && root.pp.y <= plot.height + 6
    readonly property int hoverIdx: Math.max(0, Math.min(root.n - 1, Math.floor(root.pp.x / root.slot)))

    color: Theme.isDark ? Qt.rgba(0.02, 0.03, 0.04, 0.72) : Qt.rgba(0.93, 0.96, 0.95, 0.86)
    border.width: 1
    border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22 + 0.55 * AudioVisualizer.bass + (ma.containsMouse ? 0.15 : 0))
    radius: Theme.radiusMedium
    opacity: 0
    visible: opacity > 0.01
    transformOrigin: Item.Center

    PowerOn {
        id: powerOn
        target: root
        delay: root.bootDelay
        fromScale: 0.9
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

    // frame
    readonly property real reticle: Lingo.fx.reticles ? 7 + 6 * Theme.pulse(2, 0.2) : 0
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.reticle; height: 2; color: root.accent; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: root.reticle; color: root.accent; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.reticle; height: 2; color: Theme.accentCyan; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: root.reticle; color: Theme.accentCyan; z: 5 }

    EdgeSweep {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: root.accent
        sweepWidth: 110
        speed: 2
        z: 5
    }
    EdgeSweep {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentCyan
        sweepWidth: 110
        speed: 1
        offset: 0.5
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
        height: 12

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Lingo.s.specTitle
            color: Theme.accentCyan
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "[" + root.modeNames[root.mode] + "]  " + root.n + Lingo.s.channels
            color: Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
    }

    // readout row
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
            id: lvl
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(AudioVisualizer.level * 100) + "%"
            pixelSize: 24
            color: root.accent
            minGapMs: 2500
            maxGapMs: 9000
        }

        Item {
            id: marqueeClip
            anchors.left: lvl.right
            anchors.leftMargin: 14
            anchors.right: statusRow.left
            anchors.rightMargin: 10
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            clip: true

            readonly property real gap: 36
            readonly property bool shouldScroll: marqueePrimary.implicitWidth > marqueeClip.width && marqueeClip.width > 0
            readonly property real travel: marqueePrimary.implicitWidth + marqueeClip.gap

            Row {
                id: marqueeTrack
                anchors.verticalCenter: parent.verticalCenter
                spacing: marqueeClip.gap
                x: 0

                Text {
                    id: marqueePrimary
                    text: root.combinedPlayingText
                    color: Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                }

                Text {
                    visible: marqueeClip.shouldScroll
                    text: root.combinedPlayingText
                    color: Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                }

                SequentialAnimation {
                    id: marqueeAnim
                    running: root.visible && marqueeClip.shouldScroll
                    loops: Animation.Infinite

                    PauseAnimation { duration: 1400 }
                    NumberAnimation {
                        target: marqueeTrack
                        property: "x"
                        from: 0
                        to: -marqueeClip.travel
                        duration: Math.max(2000, marqueeClip.travel * 28)
                    }
                    PropertyAction {
                        target: marqueeTrack
                        property: "x"
                        value: 0
                    }
                }
            }

            Connections {
                target: root
                function onCombinedPlayingTextChanged() {
                    marqueeTrack.x = 0;
                    if (marqueeClip.shouldScroll) marqueeAnim.restart();
                }
            }
        }

        Row {
            id: statusRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                color: root.accent
                opacity: 0.4 + 0.6 * Theme.pulse(2, 0)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.hoverBand ? root.bandHz(root.hoverIdx) : AudioVisualizer.source
                color: root.hoverBand ? Theme.accentCyan : root.accent
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: Font.Bold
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
            text: ma.containsMouse ? Lingo.s.vizHint : (AudioVisualizer.cavaAvailable ? Lingo.s.gain + AudioVisualizer.gain.toFixed(1) : Lingo.s.cavaMissing)
            color: ma.containsMouse ? Theme.accentCyan : (AudioVisualizer.cavaAvailable ? Theme.fgSubtle : Theme.accentYellow)
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.hoverBand ? Math.round(root.bars[root.hoverIdx] * 100) + "%" : Lingo.s.bass + Math.round(AudioVisualizer.bass * 100)
            color: Theme.fgSubtle
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }
    }

    // plot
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

        Repeater {
            model: 3
            Rectangle {
                y: plot.height * (index + 1) / 4
                width: plot.width
                height: 1
                color: Theme.accentGreen
                opacity: 0.06
            }
        }

        // mirror baseline
        Rectangle {
            visible: root.mode !== 0
            y: plot.height / 2
            width: plot.width
            height: 1
            color: root.accent
            opacity: 0.25
        }

        // bars (BARS and MIRROR)
        Repeater {
            model: root.mode === 2 ? 0 : root.n

            Item {
                id: band
                required property int index
                readonly property real v: root.bars[index]
                readonly property real pk: root.peaks.length > index ? root.peaks[index] : 0
                readonly property real bw: Math.max(1, root.slot - 2)
                readonly property real hh: root.mode === 1 ? plot.height / 2 : plot.height

                x: index * root.slot
                width: band.bw
                height: plot.height

                // body
                Rectangle {
                    width: parent.width
                    height: Math.max(1, band.v * (band.hh - 2))
                    y: band.hh - height
                    color: root.bandColor(band.index, band.v)
                }
                // reflection (MIRROR)
                Rectangle {
                    visible: root.mode === 1
                    width: parent.width
                    height: Math.max(1, band.v * (band.hh - 2))
                    y: plot.height / 2
                    color: root.bandColor(band.index, band.v)
                    opacity: 0.38
                }
                // peak cap
                Rectangle {
                    width: parent.width
                    height: 2
                    y: band.hh - band.pk * (band.hh - 2) - 3
                    color: "#ffffff"
                    opacity: 0.85
                }
                // hover highlight
                Rectangle {
                    visible: root.hoverBand && root.hoverIdx === band.index
                    anchors.fill: parent
                    color: "#ffffff"
                    opacity: 0.12
                }
            }
        }

        // glow envelope (CURVE and BARS)
        Shape {
            anchors.fill: parent
            visible: root.mode !== 1
            layer.enabled: true
            layer.samples: 4

            ShapePath {
                strokeColor: "transparent"
                strokeWidth: 1
                fillGradient: LinearGradient {
                    x1: 0
                    y1: 0
                    x2: 0
                    y2: plot.height
                    GradientStop { position: 0.0; color: root.alpha(root.accent, root.mode === 2 ? 0.34 : 0.0) }
                    GradientStop { position: 1.0; color: root.alpha(root.accent, 0.0) }
                }
                PathPolyline { path: root.areaPts }
            }
            ShapePath {
                strokeColor: root.alpha(Theme.accentCyan, 0.22)
                strokeWidth: 6
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.topPts }
            }
            ShapePath {
                strokeColor: Theme.accentCyan
                strokeWidth: 1.5
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathPolyline { path: root.topPts }
            }
            // CURVE mode mirrored lobe
            ShapePath {
                strokeColor: root.alpha(root.accent, 0.35)
                strokeWidth: 1.2
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                PathPolyline { path: root.mirrorPts }
            }
        }

        ScanBeam {
            beamColor: root.accent
            beamHeight: 18
            peak: 0.06
            speed: 1
            offset: 0.3
        }
    }

    // tooltip
    Rectangle {
        visible: root.hoverBand
        z: 9
        color: Qt.rgba(0.02, 0.03, 0.04, 0.96)
        border.color: root.accent
        border.width: 1
        width: tipText.implicitWidth + 12
        height: tipText.implicitHeight + 6
        x: Math.max(4, Math.min(root.width - width - 4, plot.x + (root.hoverIdx + 0.5) * root.slot - width / 2))
        y: plot.y + 2

        Text {
            id: tipText
            anchors.centerIn: parent
            text: "~" + root.bandHz(root.hoverIdx) + "  " + Math.round(root.bars[root.hoverIdx] * 100) + "%"
            color: Theme.fg
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }
    }

    Rectangle {
        id: clickFlash
        anchors.fill: parent
        radius: root.radius
        color: root.accent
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
                root.mode = 0;
                AudioVisualizer.gain = 1.0;
            } else {
                root.mode = (root.mode + 1) % 3;
            }
            clickFlashAnim.restart();
        }
        onWheel: wheel => {
            const f = wheel.angleDelta.y > 0 ? 1.15 : (wheel.angleDelta.y < 0 ? 0.87 : 1.0);
            AudioVisualizer.gain = Math.max(0.3, Math.min(3.0, AudioVisualizer.gain * f));
            wheel.accepted = true;
        }
    }
}
