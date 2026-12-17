import QtQuick
import Quickshell
import Quickshell.Wayland
// import QtMultimedia
import "../theme"
import "../services"
import "../components"

// abyss skin: deep-sea sonar dive. same timeline as the hacker skin.
PanelWindow {
    id: root

    property var targetScreen: null
    property bool active: false
    signal finished()
    signal skippedEarly()

    screen: targetScreen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-welcome-boot"
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: active

    // SoundEffect { id: masterAudio; source: Qt.resolvedUrl("../assets/boot_master.wav") }
    // SoundEffect { id: dismissAudio; source: Qt.resolvedUrl("../assets/boot_dismiss.wav") }

    // timeline
    readonly property real tTotal: 6400
    readonly property real tExit: 5600
    property real tl: 0

    readonly property real u: Math.max(0.7, Math.min(stage.width / 1600, stage.height / 900))
    readonly property string opUser: (Quickshell.env("USER") || "OPERATOR").toUpperCase()

    function startSequence() {
        tlAnim.stop();
        root.tl = 0;
        tlAnim.from = 0;
        tlAnim.to = root.tTotal;
        tlAnim.duration = root.tTotal;
        root.active = true;
        // masterAudio.play();
        tlAnim.restart();
    }

    // skip: jump straight to the crt shutdown + shutters
    function dismiss() {
        if (!root.active || root.tl >= root.tExit) return;
        root.skippedEarly();
        // masterAudio.stop();
        // dismissAudio.play();
        tlAnim.stop();
        root.tl = root.tExit;
        tlAnim.from = root.tExit;
        tlAnim.to = root.tTotal;
        tlAnim.duration = root.tTotal - root.tExit;
        tlAnim.restart();
    }

    NumberAnimation {
        id: tlAnim
        target: root
        property: "tl"
        easing.type: Easing.Linear
        onFinished: {
            root.active = false;
            root.finished();
        }
    }

    // helpers
    function ph(a, b) { return Math.max(0, Math.min(1, (root.tl - a) / (b - a))); }
    function outCubic(x) { return 1 - Math.pow(1 - x, 3); }
    function inCubic(x) { return x * x * x; }
    function outExpo(x) { return x >= 1 ? 1 : 1 - Math.pow(2, -10 * x); }
    function outBack(x) { const c1 = 2.4; const c3 = c1 + 1; return 1 + c3 * Math.pow(x - 1, 3) + c1 * Math.pow(x - 1, 2); }
    function rnd(seed) { const s = Math.sin(seed * 12.9898) * 43758.5453; return s - Math.floor(s); }
    function typed(str, a, b) { return str.substring(0, Math.floor(str.length * root.ph(a, b))); }
    function fs(n) { return Math.round(n * root.u); }
    function hex2(n) { return Math.max(0, Math.min(255, Math.round(n))).toString(16).toUpperCase().padStart(2, "0"); }
    function slashColor(k) {
        if (k === "g") return Theme.accentGreen;
        if (k === "c") return Theme.accentCyan;
        if (k === "r") return Theme.accentRed;
        if (k === "y") return Theme.accentYellow;
        return "#ffffff";
    }

    // payload injection progress, with deliberate stalls on ice/firewall bypass
    readonly property real loadP: {
        const raw = root.ph(700, 3800);
        const stall = raw < 0.38 ? raw : (raw < 0.52 ? 0.38 + (raw - 0.38) * 0.25 : (raw < 0.80 ? 0.415 + (raw - 0.52) * 1.35 : 0.793 + (raw - 0.80) * 1.035));
        return Math.max(0, Math.min(1, stall));
    }
    readonly property bool pwned: root.tl >= 3900
    readonly property real dimOthers: 1.0 - 0.65 * root.outCubic(root.ph(3900, 4200))

    // progressive trace/countermeasure escalation (0.0 -> 1.0 as root shell lands)
    readonly property real trace: root.ph(1800, 3900)

    // crt open / collapse
    readonly property real openY: root.tl < root.tExit
    ? Math.max(0.006, root.outExpo(root.ph(180, 620)))
    : Math.max(0.006, 1.0 - root.inCubic(root.ph(5600, 5900)))
    readonly property real openX: root.tl < 5900 ? 1.0 : 1.0 - root.inCubic(root.ph(5900, 6060))

    // screen shake on root shell slam + subtle trace jitter
    readonly property real tremorAmp: (root.tl > 2300 && root.tl < 3900) ? root.trace * 2.2 * root.u : 0
    readonly property real shakeAmp: root.tl >= 3900 && root.tl < 4250
    ? (1.0 - root.ph(3900, 4250)) * 11 * root.u
    : root.tremorAmp
    readonly property real shakeX: (root.rnd(Math.floor(root.tl / 16) + 1) - 0.5) * 2 * root.shakeAmp
    readonly property real shakeY: (root.rnd(Math.floor(root.tl / 16) + 9) - 0.5) * 2 * root.shakeAmp

    // slash storm schedule
    readonly property var slashes: [
        { s: 120,  y: 0.30, a: -19, t: 5,  c: "g", r: false, d: 380 },
        { s: 170,  y: 0.62, a: -24, t: 3,  c: "c", r: true,  d: 360 },
        { s: 230,  y: 0.45, a: -16, t: 9,  c: "r", r: false, d: 420 },
        { s: 300,  y: 0.18, a: -28, t: 4,  c: "g", r: true,  d: 340 },
        { s: 360,  y: 0.78, a: -14, t: 6,  c: "c", r: false, d: 400 },
        { s: 430,  y: 0.52, a: -21, t: 3,  c: "w", r: true,  d: 320 },
        { s: 520,  y: 0.35, a: -18, t: 12, c: "g", r: false, d: 460 },
        { s: 600,  y: 0.70, a: -26, t: 4,  c: "r", r: true,  d: 380 },
        { s: 700,  y: 0.50, a: -17, t: 7,  c: "c", r: false, d: 420 },
        { s: 3880, y: 0.52, a: -32, t: 18, c: "r", r: false, d: 300 },
        { s: 3920, y: 0.52, a: 32,  t: 18, c: "g", r: true,  d: 300 },
        { s: 3960, y: 0.42, a: -12, t: 6,  c: "w", r: false, d: 260 },
        { s: 4000, y: 0.60, a: 10,  t: 6,  c: "c", r: true,  d: 260 },
        { s: 5540, y: 0.36, a: -20, t: 6,  c: "c", r: false, d: 300 },
        { s: 5590, y: 0.64, a: -20, t: 6,  c: "g", r: true,  d: 300 },
        { s: 5650, y: 0.50, a: 38,  t: 12, c: "r", r: false, d: 280 }
    ]

    readonly property var logLines: [
        { k: "OK", m: "DIVE_INIT // ABYSSAL_OS v0.57.2" },
        { k: "OK", m: "BALLAST_TANKS 1..4 FLOODED" },
        { k: "OK", m: "HULL_SEAL // PRESSURE_NOMINAL" },
        { k: "..", m: "SONAR_ARRAY: FIRST_PING_SENT" },
        { k: "..", m: "DEPTH 0200m // SUNLIGHT_FADING" },
        { k: "WARN", m: "THERMOCLINE_CROSSED: TEMP_DROP" },
        { k: "WARN", m: "DEPTH 1000m // MIDNIGHT_ZONE" },
        { k: "WARN", m: "SURFACE_LINK: SIGNAL_WEAK" },
        { k: "ERR", m: "HULL_STRAIN: FRAME_0x4F_CREAKING" },
        { k: "..", m: "SONAR_CONTACT // BEARING 270" },
        { k: "ERR",  m: "REACTOR:" + SystemInfoService.cpuUsage + "% PUMPS:" + SystemInfoService.gpuUsage + "% CARGO:" + SystemInfoService.ramPercent + "%" },
        { k: "ERR", m: "CONTACT_SIZE: EXCEEDS_SCALE" },
        { k: "ERR",  m: "UPLINK: " + (SystemInfoService.networkConnected ? "ACOUSTIC_MODEM" : "SILENT_RUNNING") },
        { k: "..", m: "L0AD1NG TH3M3: B10LUM1N3SC3NC3" },
        { k: "CRIT", m: "CONTACT_CLOSING // 40m" },
        { k: "CRIT", m: "PING_RETURNED_BEFORE_SENT" },
        { k: "CRIT", m: "DIVER_" + root.opUser + "_YOU_ARE_NOT_ALONE" },
        { k: "NULL", m: "0x000000 // S O M E T H I N G _ I S _ B E L O W" }
    ]

    function logColor(k) {
        if (k === "OK") return Theme.accentGreen;
        if (k === "WARN") return Theme.accentYellow;
        if (k === "ERR" || k === "CRIT") return Theme.accentRed;
        if (k === "NULL") return "#ffffff";
        return Theme.accentCyan;
    }

    // diagnostics rows
    readonly property var diagLabels: ["REACTOR", "PUMPS", "BALLAST", "CORE.TEMP", "HYDROPHONE", "O2.RESERVE"]
    function diagReal(i) {
        if (i === 0) return SystemInfoService.cpuUsage / 100;
        if (i === 1) return SystemInfoService.gpuUsage / 100;
        if (i === 2) return SystemInfoService.ramPercent / 100;
        if (i === 3) return root.trace > 0.7 ? 0.99 : SystemInfoService.cpuTemp / 100;
        if (i === 4) return Math.min(1, SystemInfoService.netRxRate / (5 * 1024 * 1024));
        return Math.max(0.05, 1.0 - root.trace);
    }
    function diagText(i) {
        if (i === 0) return root.trace > 0.85 ? "REDLINE" : SystemInfoService.cpuUsage + "%";
        if (i === 1) return root.trace > 0.80 ? "MAXED" : SystemInfoService.gpuUsage + "%";
        if (i === 2) return root.trace > 0.75 ? "FLOODING" : SystemInfoService.ramPercent + "%";
        if (i === 3) return root.trace > 0.65 ? "CRITICAL" : SystemInfoService.cpuTemp + "C";
        if (i === 4) return SystemInfoService.netRxText;
        return root.trace > 0.75 ? "0.04s" : SystemInfoService.uptimeLabel;
    }
    function diagColor(i) {
        if (root.trace > 0.75) return Theme.accentRed;
        if (i === 0) return Theme.accentGreen;
        if (i === 1) return Theme.accentCyan;
        if (i === 2) return Theme.accentGreen;
        if (i === 3) return Theme.accentYellow;
        if (i === 4) return Theme.accentCyan;
        return Theme.accentGreen;
    }

    readonly property string stageText: {
        if (root.loadP >= 0.999) return "SEABED REACHED // 10935m";
            if (root.loadP < 0.2) return "FLOODING BALLAST TANKS...";
                if (root.loadP < 0.4) return "PASSING THE TWILIGHT ZONE...";
                if (root.loadP < 0.6) return "ENTERING THE MIDNIGHT ZONE...";
                if (root.loadP < 0.8) return "HULL PRESSURE CLIMBING...";
                    return "SOMETHING IS F0LL0W1NG...";
    }

    // stage
    Item {
        id: stage
        anchors.fill: parent

        // shutters: the dark backdrop splits open at the very end
        Rectangle {
            width: stage.width
            height: stage.height / 2 + 1
            y: -root.inCubic(root.ph(6000, 6400)) * stage.height / 2
            color: Qt.rgba(0.004, 0.045, 0.065, 0.985)
        }
        Rectangle {
            width: stage.width
            height: stage.height / 2 + 1
            y: stage.height / 2 + root.inCubic(root.ph(6000, 6400)) * stage.height / 2
            color: Qt.rgba(0.004, 0.045, 0.065, 0.985)
        }

        // backdrop decoration
        Item {
            id: decor
            anchors.fill: parent
            opacity: root.ph(0, 500) * (1.0 - root.ph(5600, 5950))

            // static micro-grid
            Repeater {
                model: Math.ceil(stage.width / 64) + 1
                Rectangle {
                    x: index * 64
                    width: 1
                    height: stage.height
                    color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen
                    opacity: (index % 5 === 0) ? 0.10 : 0.04
                }
            }
            Repeater {
                model: Math.ceil(stage.height / 64) + 1
                Rectangle {
                    y: index * 64
                    width: stage.width
                    height: 1
                    color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen
                    opacity: (index % 5 === 0) ? 0.10 : 0.04
                }
            }

            // rising bubbles
            Repeater {
                model: 18
                Item {
                    id: rainCol
                    readonly property real spd: 0.00022 * (1 + (index % 4) * 0.55) * (1 + root.trace * 1.2)
                    readonly property real off: (index * 0.6180339) % 1.0
                    readonly property real t: (((root.tl * rainCol.spd + rainCol.off) % 1.0) + 1.0) % 1.0
                    readonly property string glyphs: {
                        let out = [];
                        for (let r = 0; r < 20; r++) {
                            let line = "";
                            for (let c = 0; c < 2; c++) line += "°∘o·    ".charAt(Math.floor(root.rnd(index * 41 + r * 3 + c) * 8));
                            out.push(line);
                        }
                        return out.join("\n");
                    }
                    x: (index + 0.5) * (stage.width / 18)
                    width: 24
                    height: rainText.implicitHeight
                    y: stage.height - rainCol.t * (stage.height + height)

                    Text {
                        id: rainText
                        text: rainCol.glyphs
                        color: root.trace > 0.7 ? Theme.accentRed : ((index % 3 === 0) ? Theme.accentCyan : Theme.accentGreen)
                        opacity: 0.16
                        lineHeight: 0.9
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                    }
                    Text {
                        anchors.top: rainText.bottom
                        anchors.topMargin: -2
                        text: "°"
                        color: "#ffffff"
                        opacity: 0.6
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                        font.weight: Font.Bold
                    }
                }
            }

            // sonar pings expanding from the dial
            Repeater {
                model: 4
                Rectangle {
                    readonly property real life: (root.tl / 1800 + index / 4) % 1.0
                    width: life * stage.width * 0.9
                    height: width
                    radius: width / 2
                    x: stage.width / 2 - width / 2
                    y: stage.height * 0.55 - height / 2
                    color: "transparent"
                    border.width: 2
                    border.color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen
                    opacity: (1 - life) * 0.45
                }
            }

            // sweeping scan beams
            Rectangle {
                width: stage.width
                height: root.fs(120)
                y: -height + ((root.tl / 2600) % 1.0) * (stage.height + height)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.trace > 0.65 ? Qt.rgba(1, 0.1, 0.2, 0.0) : Qt.rgba(0.18, 0.9, 0.84, 0.0) }
                    GradientStop { position: 0.9; color: root.trace > 0.65 ? Qt.rgba(1, 0.1, 0.2, 0.06) : Qt.rgba(0.18, 0.9, 0.84, 0.06) }
                    GradientStop { position: 1.0; color: root.trace > 0.65 ? Qt.rgba(1, 0.1, 0.2, 0.16) : Qt.rgba(0.18, 0.9, 0.84, 0.16) }
                }
            }

            // random horizontal tear bars
            Repeater {
                model: 4
                Item {
                    readonly property int slot: Math.floor(root.tl / 70)
                    visible: root.rnd(slot + index * 13) > (0.80 - root.trace * 0.22)
                    y: root.rnd(slot * 3 + index) * stage.height
                    width: stage.width
                    height: root.fs(4 + 20 * root.rnd(slot + index * 5))
                    Rectangle { anchors.fill: parent; color: "#ffffff"; opacity: 0.045 }
                    Rectangle {
                        x: (root.rnd(slot + index) - 0.5) * root.fs(60)
                        width: parent.width
                        height: 1
                        color: root.trace > 0.6 ? Theme.accentRed : Theme.accentCyan
                        opacity: 0.35
                    }
                }
            }

            // edge vignette
            Rectangle {
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: stage.width * 0.18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.6) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.0) }
                }
            }
            Rectangle {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: stage.width * 0.18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.6) }
                }
            }
        }

        // the crt window: opens from a line, collapses back to a line at the end
        Item {
            id: crt
            anchors.centerIn: parent
            width: stage.width * root.openX
            height: stage.height * root.openY
            clip: true
            visible: root.tl > 150 && root.openX > 0.002

            Item {
                id: content
                width: stage.width
                height: stage.height
                anchors.centerIn: parent
                opacity: 0.94 + 0.06 * root.rnd(Math.floor(root.tl / 33))
                transform: Translate { x: root.shakeX; y: root.shakeY }

                // corner hud text
                Text {
                    x: stage.width * 0.045
                    y: stage.height * 0.04
                    opacity: root.ph(300, 600)
                    text: (root.trace > 0.65 ? "PROXIMITY // C0NT4CT_CL0S1NG\nT+ " : "DIVE.LOG // ABYSSAL_OS // VESSEL_01\nT+ ")
                    + (root.tl / 1000).toFixed(3) + "s"
                    color: root.trace > 0.65 ? Theme.accentRed : Theme.accentCyan
                    lineHeight: 1.25
                    font.family: Theme.fontMono
                    font.pixelSize: root.fs(12)
                    font.weight: Font.Bold
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: stage.width * 0.045
                    y: stage.height * 0.04
                    opacity: root.ph(300, 600)
                    horizontalAlignment: Text.AlignRight
                    text: Qt.formatDateTime(new Date(), "yyyy-MM-dd  HH:mm:ss") + "\n"
                    + (root.trace > 0.65 ? "HULL_ALARM // DEPTH_LIMIT" : "11°22′N 142°35′E // CHALLENGER")
                    color: root.trace > 0.65 ? Theme.accentRed : Theme.accentYellow
                    lineHeight: 1.25
                    font.family: Theme.fontMono
                    font.pixelSize: root.fs(12)
                    font.weight: Font.Bold
                }
                Text {
                    x: stage.width * 0.045
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: stage.height * 0.04
                    opacity: root.ph(300, 600)
                    text: root.trace > 0.65
                    ? "HULL BREACH WARNING  //  SURFACE UNREACHABLE"
                    : "LINK " + (SystemInfoService.networkConnected ? "SURFACE_BUOY" : "SILENT_RUNNING") + "  //  SONAR: ACTIVE"
                    color: root.trace > 0.65 ? Theme.accentRed : Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: root.fs(11)
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: stage.width * 0.045
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: stage.height * 0.04
                    spacing: root.fs(8)
                    opacity: root.ph(300, 600)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.fs(9)
                        height: root.fs(9)
                        radius: width / 2
                        color: Theme.accentRed
                        opacity: (Math.floor(root.tl / 350) % 2 === 0) ? 1.0 : 0.15
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.trace > 0.7 ? "SURFACE  [CLICK TO SKIP]" : "REC  [CLICK TO SKIP]"
                        color: Theme.fgMuted
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                    }
                }

                // big corner brackets
                Repeater {
                    model: 4
                    Item {
                        readonly property bool atRight: index % 2 === 1
                        readonly property bool atBottom: index >= 2
                        x: atRight ? stage.width - stage.width * 0.03 - root.fs(46) : stage.width * 0.03
                        y: atBottom ? stage.height - stage.height * 0.03 - root.fs(46) : stage.height * 0.03
                        width: root.fs(46)
                        height: root.fs(46)
                        opacity: root.ph(200, 500) * root.dimOthers
                        Rectangle {
                            x: atRight ? parent.width - width : 0
                            y: atBottom ? parent.height - height : 0
                            width: parent.width; height: 2
                            color: root.trace > 0.65 ? Theme.accentRed : (index % 3 === 0 ? Theme.accentGreen : Theme.accentCyan)
                        }
                        Rectangle {
                            x: atRight ? parent.width - width : 0
                            y: atBottom ? parent.height - height : 0
                            width: 2; height: parent.height
                            color: root.trace > 0.65 ? Theme.accentRed : (index % 3 === 0 ? Theme.accentGreen : Theme.accentCyan)
                        }
                    }
                }

                // title (slice glitch)
                Item {
                    id: titleBlock
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: stage.height * 0.085
                    width: titleMeasure.implicitWidth
                    height: titleMeasure.implicitHeight
                    opacity: root.ph(470, 560)

                    readonly property int titleSize: Math.round(Math.min(root.fs(96), stage.width * 0.085))
                    readonly property real e: root.outExpo(root.ph(480, 1050))
                    readonly property real burst: (root.tl > 1150 && (Math.floor(root.tl / 85) % 27 === 0)) ? (0.20 + root.trace * 0.22) : (root.trace * 0.04)
                    readonly property real amt: (1.0 - e) + burst
                    readonly property string word: root.trace > 0.85 ? "L3V14TH4N" : (root.trace > 0.62 ? "C0NT4CT" : "ABYSSAL")

                    Text {
                        id: titleMeasure
                        visible: false
                        text: titleBlock.word
                        font.family: Theme.fontMono
                        font.pixelSize: titleBlock.titleSize
                        font.weight: Font.Black
                        font.letterSpacing: titleBlock.titleSize * 0.16
                    }

                    // chromatic ghosts
                    Text {
                        text: titleBlock.word
                        color: Theme.accentRed
                        opacity: Math.min(0.85, titleBlock.amt * 3.2)
                        x: -titleBlock.amt * titleBlock.titleSize * 0.36
                        font.family: Theme.fontMono
                        font.pixelSize: titleBlock.titleSize
                        font.weight: Font.Black
                        font.letterSpacing: titleBlock.titleSize * 0.16
                    }
                    Text {
                        text: titleBlock.word
                        color: Theme.accentCyan
                        opacity: Math.min(0.85, titleBlock.amt * 3.2)
                        x: titleBlock.amt * titleBlock.titleSize * 0.36
                        font.family: Theme.fontMono
                        font.pixelSize: titleBlock.titleSize
                        font.weight: Font.Black
                        font.letterSpacing: titleBlock.titleSize * 0.16
                    }

                    // three horizontal slices that slam together
                    Repeater {
                        model: 3
                        Item {
                            y: index * titleBlock.height / 3
                            width: titleBlock.width
                            height: titleBlock.height / 3 + 1
                            clip: true
                            x: titleBlock.amt * titleBlock.titleSize * 1.6 * (index === 1 ? 1 : -1) * (0.5 + root.rnd(Math.floor(root.tl / 45) + index * 7))

                            Text {
                                y: -index * titleBlock.height / 3
                                text: titleBlock.word
                                color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen
                                font.family: Theme.fontMono
                                font.pixelSize: titleBlock.titleSize
                                font.weight: Font.Black
                                font.letterSpacing: titleBlock.titleSize * 0.16
                            }
                        }
                    }

                    // underline with a notch
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + root.fs(4)
                        width: parent.width * root.outCubic(root.ph(900, 1350))
                        height: 2
                        color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen
                        Rectangle {
                            anchors.right: parent.right
                            width: parent.width * 0.18
                            height: parent.height
                            color: Theme.accentYellow
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + root.fs(12)
                        text: root.typed(
                            root.trace > 0.72
                            ? "UNKNOWN_CONTACT  //  DEPTH 10935m  //  NO_SURFACE"
                            : "DEEP_SEA_SONAR_SUITE  //  v0.57.2  //  HADAL ZONE",
                            1100, 2000
                        ) + ((Math.floor(root.tl / 260) % 2 === 0 && root.tl < 3900) ? "▌" : " ")
                        color: root.trace > 0.72 ? Theme.accentRed : Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(2)
                    }
                }

                // exploit log (left)
                Rectangle {
                    id: logPanel
                    readonly property real appear: root.outCubic(root.ph(450, 950))
                    x: stage.width * 0.045 - (1 - appear) * root.fs(80)
                    y: stage.height * 0.30
                    width: Math.min(root.fs(450), stage.width * 0.28)
                    height: stage.height * 0.46
                    opacity: appear * root.dimOthers
                    color: Qt.rgba(0.02, 0.03, 0.04, 0.58)
                    border.color: root.trace > 0.65 ? Theme.accentRed : Theme.borderHover
                    border.width: 1
                    clip: true

                    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.fs(12); height: 2; color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen }
                    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: root.fs(12); color: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen }
                    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.fs(12); height: 2; color: Theme.accentCyan }
                    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: root.fs(12); color: Theme.accentCyan }

                    Text {
                        x: root.fs(10)
                        y: root.fs(8)
                        text: root.trace > 0.7 ? "[CONTACT]  /dev/sonar/return" : "[DIVE.LOG]  /var/log/abyss"
                        color: root.trace > 0.7 ? Theme.accentRed : Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                    Rectangle { x: root.fs(10); y: root.fs(26); width: parent.width - root.fs(20); height: 1; color: Theme.borderHover }

                    readonly property real progressLines: root.ph(380, 3750) * root.logLines.length

                    Column {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: root.fs(10)
                        spacing: root.fs(5)

                        Repeater {
                            model: root.logLines
                            Row {
                                required property var modelData
                                required property int index
                                visible: index <= Math.floor(logPanel.progressLines)
                                spacing: root.fs(8)

                                Text {
                                    text: "[" + modelData.k.padEnd(4, " ") + "]"
                                    color: root.logColor(modelData.k)
                                    font.family: Theme.fontMono
                                    font.pixelSize: root.fs(11)
                                    font.weight: Font.Bold
                                }
                                Text {
                                    readonly property real lp: Math.max(0, Math.min(1, logPanel.progressLines - index))
                                    text: modelData.m.substring(0, Math.ceil(modelData.m.length * lp))
                                    color: (modelData.k === "CRIT" || modelData.k === "NULL") ? Theme.accentRed : Theme.fg
                                    font.family: Theme.fontMono
                                    font.pixelSize: root.fs(11)
                                }
                            }
                        }
                    }
                }

                // diagnostics (right)
                Rectangle {
                    id: diagPanel
                    readonly property real appear: root.outCubic(root.ph(800, 1300))
                    width: Math.min(root.fs(320), stage.width * 0.21)
                    x: stage.width - stage.width * 0.045 - width + (1 - appear) * root.fs(80)
                    y: stage.height * 0.30
                    height: stage.height * 0.46
                    opacity: appear * root.dimOthers
                    color: Qt.rgba(0.02, 0.03, 0.04, 0.58)
                    border.color: root.trace > 0.65 ? Theme.accentRed : Theme.borderHover
                    border.width: 1

                    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: root.fs(12); height: 2; color: root.trace > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 2; height: root.fs(12); color: root.trace > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: root.fs(12); height: 2; color: Theme.accentGreen }
                    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: root.fs(12); color: Theme.accentGreen }

                    Text {
                        x: root.fs(10)
                        y: root.fs(8)
                        text: root.trace > 0.7 ? "[HULL.WARN]  OVER_DEPTH" : "[VESSEL]  SYSTEMS"
                        color: root.trace > 0.7 ? Theme.accentRed : Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                    Rectangle { x: root.fs(10); y: root.fs(26); width: parent.width - root.fs(20); height: 1; color: Theme.borderHover }

                    Column {
                        x: root.fs(10)
                        y: root.fs(38)
                        width: parent.width - root.fs(20)
                        spacing: root.fs(18)

                        Repeater {
                            model: root.diagLabels.length
                            Column {
                                id: diagRow
                                width: parent.width
                                spacing: root.fs(5)
                                readonly property real rowStart: 1000 + index * 140
                                readonly property real settle: root.outCubic(root.ph(rowStart, rowStart + 1300))
                                readonly property real shown: settle * root.diagReal(index) + (1 - settle) * root.rnd(Math.floor(root.tl / 55) + index * 17)
                                opacity: root.ph(rowStart - 100, rowStart + 150)

                                Item {
                                    width: parent.width
                                    height: root.fs(14)
                                    Text {
                                        anchors.left: parent.left
                                        text: root.diagLabels[index]
                                        color: Theme.fgMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: root.fs(11)
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        text: diagRow.settle > 0.97 ? root.diagText(index) : Math.round(diagRow.shown * 100) + "%"
                                        color: root.diagColor(index)
                                        font.family: Theme.fontMono
                                        font.pixelSize: root.fs(12)
                                        font.weight: Font.Bold
                                    }
                                }
                                Rectangle {
                                    width: parent.width
                                    height: root.fs(7)
                                    color: Theme.cardBgDark
                                    border.color: Theme.border
                                    border.width: 1
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(0, Math.min(1, diagRow.shown)) * parent.width
                                        color: root.diagColor(index)
                                    }
                                    // bar-end spark
                                    Rectangle {
                                        x: Math.max(0, Math.min(1, diagRow.shown)) * parent.width - width / 2
                                        y: -root.fs(2)
                                        width: 2
                                        height: parent.height + root.fs(4)
                                        color: "#ffffff"
                                        opacity: diagRow.settle < 0.97 ? 0.9 : 0.0
                                    }
                                }
                            }
                        }
                    }
                }

                // hud ring (centre)
                Item {
                    id: ring
                    readonly property real appear: root.ph(600, 1200)
                    readonly property real radius: Math.min(stage.width * 0.17, stage.height * 0.27)
                    x: stage.width / 2
                    y: stage.height * 0.55
                    scale: root.outBack(ring.appear)
                    opacity: ring.appear * (root.pwned ? root.dimOthers : 1.0)

                    readonly property int lit: Math.round(root.loadP * 72)
                    readonly property real spinIn: (1.0 - root.outCubic(root.ph(600, 1500))) * -140
                    readonly property color activeCol: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen

                    // outer progress ticks
                    Item {
                        rotation: ring.spinIn
                        Repeater {
                            model: 72
                            Item {
                                rotation: index * 5
                                Rectangle {
                                    x: -1
                                    y: -ring.radius
                                    width: 2
                                    height: (index % 6 === 0) ? root.fs(18) : root.fs(10)
                                    color: index === ring.lit - 1 ? "#ffffff" : (root.pwned ? Theme.accentRed : (index < ring.lit ? ring.activeCol : Theme.accentCyan))
                                    opacity: index < ring.lit ? 1.0 : 0.20
                                }
                            }
                        }
                    }

                    // middle ring, slow clockwise spin
                    Item {
                        rotation: root.tl * (0.03 + root.trace * 0.12) + ring.spinIn
                        Repeater {
                            model: 48
                            Item {
                                rotation: index * 7.5
                                Rectangle {
                                    x: -0.5
                                    y: -ring.radius * 0.84
                                    width: 1
                                    height: (index % 4 === 0) ? root.fs(9) : root.fs(5)
                                    color: root.trace > 0.65 ? Theme.accentRed : Theme.accentCyan
                                    opacity: 0.65
                                }
                            }
                        }
                    }

                    // inner broken arcs, counter-rotating
                    Item {
                        rotation: -root.tl * (0.055 + root.trace * 0.18)
                        Repeater {
                            model: 48
                            Item {
                                rotation: index * 7.5
                                visible: index % 12 < 7
                                Rectangle {
                                    x: -1
                                    y: -ring.radius * 0.68
                                    width: 2
                                    height: root.fs(6)
                                    color: root.trace > 0.75 ? "#ffffff" : Theme.accentYellow
                                    opacity: 0.55
                                }
                            }
                        }
                    }

                    // crosshair
                    Rectangle { x: -ring.radius * 0.5; y: 0; width: ring.radius * 0.22; height: 1; color: ring.activeCol; opacity: 0.5 }
                    Rectangle { x: ring.radius * 0.28; y: 0; width: ring.radius * 0.22; height: 1; color: ring.activeCol; opacity: 0.5 }
                    Rectangle { x: 0; y: -ring.radius * 0.5; width: 1; height: ring.radius * 0.22; color: ring.activeCol; opacity: 0.5 }
                    Rectangle { x: 0; y: ring.radius * 0.28; width: 1; height: ring.radius * 0.22; color: ring.activeCol; opacity: 0.5 }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -ring.radius * 0.34 - height
                        text: root.trace > 0.75 ? "SEABED" : "DEPTH"
                        color: root.trace > 0.65 ? Theme.accentYellow : Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(3)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -height / 2 - root.fs(4)
                        text: Math.round(root.loadP * 10935) + "m"
                        color: ring.activeCol
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(54)
                        font.weight: Font.Black
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: ring.radius * 0.30
                        text: root.loadP >= 0.999 ? "CONTACT" : (root.trace > 0.6 ? "CRUSH DEPTH" : "DIVING")
                        color: root.loadP >= 0.999 ? Theme.accentRed : Theme.accentYellow
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(3)
                    }
                }

                // progress bar (bottom)
                Item {
                    id: bottomBar
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: stage.height * 0.855
                    width: Math.min(stage.width * 0.55, root.fs(900))
                    height: root.fs(46)
                    opacity: root.ph(700, 1100) * (root.pwned ? root.dimOthers : 1.0)

                    readonly property color barCol: root.trace > 0.65 ? Theme.accentRed : Theme.accentGreen

                    Text {
                        anchors.left: parent.left
                        text: root.trace > 0.7 ? "CRUSH_PRESSURE" : "DESCENT"
                        color: Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.right: parent.right
                        text: Math.round(root.loadP * 10935) + " m"
                        color: bottomBar.barCol
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                    Row {
                        y: root.fs(18)
                        spacing: 2
                        Repeater {
                            model: 56
                            Rectangle {
                                readonly property bool on: index < Math.round(root.loadP * 56)
                                width: (bottomBar.width - 55 * 2) / 56
                                height: root.fs(12)
                                color: on ? ((index === Math.round(root.loadP * 56) - 1) ? "#ffffff" : bottomBar.barCol) : Theme.cardBgDark
                                border.color: on ? bottomBar.barCol : Theme.border
                                border.width: 1
                            }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.fs(34)
                        text: root.stageText
                        color: root.loadP >= 0.999 ? Theme.accentRed : Theme.accentYellow
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(2)
                    }
                }

                // root compromised slam banner
                Item {
                    id: banner
                    readonly property real p: root.ph(3900, 4250)
                    readonly property real split: (1.0 - root.outCubic(root.ph(3900, 4300))) * root.fs(18)
                    x: stage.width / 2
                    y: stage.height * 0.55
                    visible: root.tl >= 3900
                    scale: 1.9 - 0.9 * root.outBack(banner.p)
                    opacity: banner.p

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(stage.width * 0.50, root.fs(780))
                        height: root.fs(96)
                        color: Qt.rgba(0.04, 0.015, 0.02, 0.94)
                        border.color: Theme.accentRed
                        border.width: 2

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root.fs(5)
                            color: "transparent"
                            border.color: Theme.accentGreen
                            border.width: 1
                            opacity: 0.8
                        }
                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.fs(22); height: 4; color: Theme.accentYellow }
                        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.fs(22); height: 4; color: Theme.accentYellow }

                        // chromatic ghosts
                        Text {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -banner.split
                            text: "CONTACT BELOW"
                            color: Theme.accentCyan
                            opacity: 0.80
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(38)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                        Text {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: banner.split
                            text: "CONTACT BELOW"
                            color: Theme.accentGreen
                            opacity: 0.80
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(38)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "CONTACT BELOW"
                            color: Theme.accentRed
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(38)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.fs(62)
                        text: root.typed("HOLD_YOUR_BREATH, " + root.opUser, 4300, 4950) + ((Math.floor(root.tl / 260) % 2 === 0) ? "▌" : " ")
                        color: Theme.accentGreen
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(20)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(3)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.fs(94)
                        text: root.typed("BEARING 270  //  SIGNATURE 0x" + (4096 + root.opUser.length * 977).toString(16).toUpperCase() + "  //  IT HEARD THE PING", 4700, 5400)
                        color: Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // power-on line and collapse line
        Rectangle {
            anchors.centerIn: parent
            width: stage.width * root.outExpo(root.ph(0, 180))
            height: 2
            color: "#ffffff"
            visible: root.tl < 260
            opacity: 1.0 - root.ph(180, 260)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: root.fs(14)
                color: Theme.accentGreen
                opacity: 0.25
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: stage.width * root.openX
            height: 2
            color: "#ffffff"
            visible: root.tl > 5700 && root.openX > 0.001
            opacity: root.ph(5700, 5900)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: root.fs(12)
                color: Theme.accentRed
                opacity: 0.30
            }
        }

        // slashes cut across everything
        Repeater {
            model: root.slashes
            BootSlash {
                required property var modelData
                tl: root.tl
                sw: stage.width
                sh: stage.height
                start: modelData.s
                dur: modelData.d
                yFrac: modelData.y
                angle: modelData.a
                thick: root.fs(modelData.t)
                col: root.slashColor(modelData.c)
                reverse: modelData.r
            }
        }

        // flashes
        Rectangle {
            anchors.fill: parent
            color: "#ffffff"
            opacity: (root.tl >= 470 && root.tl < 700 ? 0.22 * (1.0 - root.ph(470, 700)) : 0.0)
            + (root.tl >= 3900 && root.tl < 4200 ? 0.62 * (1.0 - root.ph(3900, 4200)) : 0.0)
            visible: opacity > 0.003
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismiss()
        }
    }
}
