import QtQuick
import "../theme"
import "../services"

// Big readout text that periodically tears: red / cyan ghost layers jump sideways for a few frames.
// Call glitch() to force one.
Item {
    id: root

    property string text: ""
    property color color: Theme.accentGreen
    property int pixelSize: 64
    property int weight: Font.Bold
    property string family: Theme.fontMono
    property int minGapMs: 2500
    property int maxGapMs: 8500

    property bool bursting: false
    property real jx: 0
    property real jy: 0
    // crt: RGB tear.  warp: gravitational stretch.  dive: water ripple.
    readonly property string style: Lingo.fx.style
    readonly property real stretch: style === "warp" && bursting ? 1 + Math.abs(jy) / pixelSize * 6 : 1
    property int _ticks: 0

    implicitWidth: mainText.implicitWidth
    implicitHeight: mainText.implicitHeight

    function glitch() {
        if (!Theme.fxEnabled) return;
        root._ticks = 0;
        root.bursting = true;
        burst.restart();
    }

    Text {
        visible: root.bursting
        text: root.text
        color: Theme.accentRed
        opacity: 0.75
        x: root.style === "crt" ? -root.jx : 0
        y: root.style === "crt" ? root.jy : 0
        transform: Scale { yScale: root.stretch; origin.y: root.pixelSize / 2 }
        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
    }

    Text {
        visible: root.bursting
        text: root.text
        color: Theme.accentCyan
        opacity: 0.75
        x: root.style === "warp" ? 0 : root.jx
        y: root.style === "crt" ? -root.jy : 0
        transform: Scale { xScale: root.stretch; origin.x: mainText.width / 2 }
        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
    }

    Text {
        id: mainText
        text: root.text
        color: root.color
        x: root.bursting && root.style === "crt" ? root.jx * 0.35 : 0
        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
    }

    Timer {
        id: gap
        interval: root.minGapMs
        running: Theme.fxRunning
        repeat: false
        onTriggered: root.glitch()
    }

    Timer {
        id: burst
        interval: 55
        repeat: true
        onTriggered: {
            root._ticks += 1;
            if (root._ticks > (root.style === "crt" ? 5 : 14)) {
                burst.stop();
                root.bursting = false;
                root.jx = 0;
                root.jy = 0;
                gap.interval = root.minGapMs + Math.random() * (root.maxGapMs - root.minGapMs);
                gap.restart();
            } else {
                if (root.style === "crt") {
                    root.jx = (Math.random() * 2 - 1) * (root.pixelSize * 0.10);
                    root.jy = (Math.random() * 2 - 1) * (root.pixelSize * 0.03);
                } else {
                    const swell = Math.sin(root._ticks / 15 * Math.PI);
                    root.jx = Math.sin(root._ticks * 0.9) * swell * root.pixelSize * 0.07;
                    root.jy = swell * root.pixelSize * 0.05;
                }
            }
        }
    }
}
