import QtQuick
import Quickshell
import Quickshell.Wayland
// import QtMultimedia
import "../theme"
import "../services"
import "../components"

// cinematic boot: crt power-on -> slash storm -> title slice-glitch -> boot log / hud ring /
// diagnostics -> horizon breached slam -> crt shutdown -> shutters open.
// the whole show is a pure function of one timeline value `tl` (ms), so skip, replay and
// exit are deterministic. nothing here uses looping animations.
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

    // overall infall progress, with gravitational stalls
    readonly property real loadP: {
        const raw = root.ph(700, 3800);
        const stall = raw < 0.38 ? raw : (raw < 0.52 ? 0.38 + (raw - 0.38) * 0.25 : (raw < 0.80 ? 0.415 + (raw - 0.52) * 1.35 : 0.793 + (raw - 0.80) * 1.035));
        return Math.max(0, Math.min(1, stall));
    }
    readonly property bool breached: root.tl >= 3900
    readonly property real dimOthers: 1.0 - 0.65 * root.outCubic(root.ph(3900, 4200))

    // progressive ai corruption factor (0.0 -> 1.0 as horizon approaches)
    readonly property real corrupt: root.ph(1800, 3900)

    // crt open / collapse
    readonly property real openY: root.tl < root.tExit
    ? Math.max(0.006, root.outExpo(root.ph(180, 620)))
    : Math.max(0.006, 1.0 - root.inCubic(root.ph(5600, 5900)))
    readonly property real openX: root.tl < 5900 ? 1.0 : 1.0 - root.inCubic(root.ph(5900, 6060))

    // screen shake while horizon breached slams in + tidal tremor before breach
    readonly property real tremorAmp: (root.tl > 2300 && root.tl < 3900) ? root.corrupt * 2.4 * root.u : 0
    readonly property real shakeAmp: root.tl >= 3900 && root.tl < 4250
    ? (1.0 - root.ph(3900, 4250)) * 11 * root.u
    : root.tremorAmp
    readonly property real shakeX: (root.rnd(Math.floor(root.tl / 16) + 1) - 0.5) * 2 * root.shakeAmp
    readonly property real shakeY: (root.rnd(Math.floor(root.tl / 16) + 9) - 0.5) * 2 * root.shakeAmp

    // slash storm schedule
    readonly property var slashes: [
        { s: 120,  y: 0.30, a: -19, t: 5,  c: "c", r: false, d: 380 },
        { s: 170,  y: 0.62, a: -24, t: 3,  c: "y", r: true,  d: 360 },
        { s: 230,  y: 0.45, a: -16, t: 9,  c: "r", r: false, d: 420 },
        { s: 300,  y: 0.18, a: -28, t: 4,  c: "c", r: true,  d: 340 },
        { s: 360,  y: 0.78, a: -14, t: 6,  c: "r", r: false, d: 400 },
        { s: 430,  y: 0.52, a: -21, t: 3,  c: "w", r: true,  d: 320 },
        { s: 520,  y: 0.35, a: -18, t: 12, c: "y", r: false, d: 460 },
        { s: 600,  y: 0.70, a: -26, t: 4,  c: "r", r: true,  d: 380 },
        { s: 700,  y: 0.50, a: -17, t: 7,  c: "c", r: false, d: 420 },
        { s: 3880, y: 0.52, a: -32, t: 18, c: "r", r: false, d: 300 },
        { s: 3920, y: 0.52, a: 32,  t: 18, c: "r", r: true,  d: 300 },
        { s: 3960, y: 0.42, a: -12, t: 6,  c: "w", r: false, d: 260 },
        { s: 4000, y: 0.60, a: 10,  t: 6,  c: "y", r: true,  d: 260 },
        { s: 5540, y: 0.36, a: -20, t: 6,  c: "r", r: false, d: 300 },
        { s: 5590, y: 0.64, a: -20, t: 6,  c: "c", r: true,  d: 300 },
        { s: 5650, y: 0.50, a: 38,  t: 12, c: "r", r: false, d: 280 }
    ]

    readonly property var logLines: [
        { k: "OK",   m: "AI_CORE_INIT // EVENT_HORIZON_OS v0.57.2" },
        { k: "OK",   m: "SPACETIME_METRIC 0x0000..0x7FFF VERIFIED" },
        { k: "OK",   m: "PROXIMITY_ALERT // SCHWARZSCHILD_RADIUS: 1.2 AU" },
        { k: "..",   m: "GRAVIMETRIC_ARRAY: TIDAL_SHEAR_DETECTED" },
        { k: "WARN", m: "TIME_DILATION_DRIFT: +14.8s/s // DESYNC" },
        { k: "WARN", m: "NAV_HUD: PHOTON_SPHERE_DISTORTION" },
        { k: "WARN", m: "HAWKING_FLUX_SHIELD: THERMAL_OVERLOAD" },
        { k: "ERR",  m: "BEACON 0x01..0x05 // REDSHIFT_SIGNAL_LOSS" },
        { k: "ERR",  m: "CAUSALITY_LOOP: MEMORY_SECTOR_0x4F_OVERWRITTEN" },
        { k: "..",   m: "SPAGHETTIFICATION_INDEX: 89% // HULL_FAIL" },
        { k: "ERR",  m: "CORE:" + SystemInfoService.cpuUsage + "% FLUX:" + SystemInfoService.gpuUsage + "% MASS:" + SystemInfoService.ramPercent + "% TEMP:∞K" },
        { k: "ERR",  m: "LIGHT_CONE_COLLAPSE // ESCAPE_VELOCITY > c" },
        { k: "ERR",  m: "UPLINK: " + (SystemInfoService.networkConnected ? "VOID_ECHO" : "SEVERED") },
        { k: "..",   m: "L0AD1NG TH3M3: S1NGUL4R1TY_V01D" },
        { k: "CRIT", m: "0PT1C4L_S3NS0R: ALL_PATHS_LEAD_INWARD" },
        { k: "CRIT", m: "C0GN1T10N_FR4GM3NT: W H O _ A M _ I" },
        { k: "CRIT", m: "0P3R4T0R_" + root.opUser + "_N0T_F0UND" },
        { k: "NULL", m: "0x000000 // T H E _ V O I D _ S E E S _ Y O U" }
    ]

    function logColor(k) {
        if (k === "OK") return Theme.accentGreen;
        if (k === "WARN") return Theme.accentYellow;
        if (k === "ERR" || k === "CRIT") return Theme.accentRed;
        if (k === "NULL") return "#ffffff";
        return Theme.accentCyan;
    }

    // diagnostics rows
    readonly property var diagLabels: ["CORE.LOAD", "FLUX.DRV", "MASS.ALLOC", "HAWKING.K", "TELEM.RX", "PROPER.T"]
    function diagReal(i) {
        if (i === 0) return SystemInfoService.cpuUsage / 100;
        if (i === 1) return SystemInfoService.gpuUsage / 100;
        if (i === 2) return SystemInfoService.ramPercent / 100;
        if (i === 3) return root.corrupt > 0.7 ? 1.0 : SystemInfoService.cpuTemp / 100;
        if (i === 4) return root.corrupt > 0.5 ? 0.0 : Math.min(1, SystemInfoService.netRxRate / (5 * 1024 * 1024));
        return Math.min(1, SystemInfoService.uptimeSeconds / 86400);
    }
    function diagText(i) {
        if (i === 0) return root.corrupt > 0.85 ? "OVERFLOW" : SystemInfoService.cpuUsage + "%";
        if (i === 1) return root.corrupt > 0.80 ? "SHEARED" : SystemInfoService.gpuUsage + "%";
        if (i === 2) return root.corrupt > 0.75 ? "0xNULL" : SystemInfoService.ramPercent + "%";
        if (i === 3) return root.corrupt > 0.65 ? "∞ K" : SystemInfoService.cpuTemp + "K";
        if (i === 4) return root.corrupt > 0.50 ? "SEVERED" : SystemInfoService.netRxText;
        return root.corrupt > 0.60 ? "DILATED" : SystemInfoService.uptimeLabel;
    }
    function diagColor(i) {
        if (root.corrupt > 0.72) return Theme.accentRed;
        if (i === 0) return Theme.accentGreen;
        if (i === 1) return Theme.accentCyan;
        if (i === 2) return Theme.accentGreen;
        if (i === 3) return Theme.accentYellow;
        if (i === 4) return Theme.accentRed;
        return Theme.accentCyan;
    }

    readonly property string stageText: {
        if (root.loadP >= 0.999) return "EVENT_HORIZON: CROSSED";
        if (root.loadP < 0.2) return "APPROACHING SCHWARZSCHILD RADIUS...";
        if (root.loadP < 0.4) return "TIDAL FORCES EXCEEDING TOLERANCE...";
        if (root.loadP < 0.6) return "LIGHT CONE TIPPING INWARD...";
        if (root.loadP < 0.8) return "C0GN1T1V3_M4TR1X FR4GM3NT1NG...";
        return "N0_3SC4P3_V3L0C1TY // F4LL1NG...";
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
            color: Qt.rgba(0.014, 0.016, 0.028, 0.985)
        }
        Rectangle {
            width: stage.width
            height: stage.height / 2 + 1
            y: stage.height / 2 + root.inCubic(root.ph(6000, 6400)) * stage.height / 2
            color: Qt.rgba(0.014, 0.016, 0.028, 0.985)
        }

        // backdrop decoration
        Item {
            id: decor
            anchors.fill: parent
            opacity: root.ph(0, 500) * (1.0 - root.ph(5600, 5950))

            // warp starfield: stars stream out from the centre, driven by the timeline
            Repeater {
                model: 140
                Rectangle {
                    readonly property real ang: root.rnd(index + 3) * 6.283185307
                    readonly property real life: (root.rnd(index + 71) + root.tl * (0.00008 + 0.00016 * root.rnd(index + 19)) * (1 + root.corrupt)) % 1.0
                    readonly property real dist: life * life * Math.max(stage.width, stage.height) * 0.75
                    x: stage.width / 2 + Math.cos(ang) * dist
                    y: stage.height * 0.55 + Math.sin(ang) * dist
                    width: 1 + life * (6 + root.corrupt * 40)
                    height: life > 0.6 ? 2 : 1
                    rotation: ang * 57.29578
                    color: index % 7 === 0 ? Theme.accentYellow : "#ffffff"
                    opacity: life
                }
            }

            // static spacetime micro-grid
            Repeater {
                model: Math.ceil(stage.width / 64) + 1
                Rectangle {
                    x: index * 64
                    width: 1
                    height: stage.height
                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
                    opacity: (index % 5 === 0) ? 0.10 : 0.04
                }
            }
            Repeater {
                model: Math.ceil(stage.height / 64) + 1
                Rectangle {
                    y: index * 64
                    width: stage.width
                    height: 1
                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
                    opacity: (index % 5 === 0) ? 0.10 : 0.04
                }
            }

            // falling hex rain (corrupts into void symbols near horizon)
            Repeater {
                model: 18
                Item {
                    id: rainCol
                    readonly property real spd: 0.00022 * (1 + (index % 4) * 0.55) * (1 + root.corrupt * 1.4)
                    readonly property real off: (index * 0.6180339) % 1.0
                    readonly property real t: (((root.tl * rainCol.spd + rainCol.off) % 1.0) + 1.0) % 1.0
                    readonly property string charset: root.corrupt > 0.65 ? "01X#?@!%*" : "0123456789ABCDEF"
                    readonly property string glyphs: {
                        let out = [];
                        for (let r = 0; r < 20; r++) {
                            let line = "";
                            for (let c = 0; c < 2; c++) line += rainCol.charset.charAt(Math.floor(root.rnd(index * 41 + r * 3 + c) * rainCol.charset.length));
                            out.push(line);
                        }
                        return out.join("\n");
                    }
                    x: (index + 0.5) * (stage.width / 18)
                    width: 24
                    height: rainText.implicitHeight
                    y: -height + rainCol.t * (stage.height + height)

                    Text {
                        id: rainText
                        text: rainCol.glyphs
                        color: root.corrupt > 0.65 ? Theme.accentRed : ((index % 3 === 0) ? Theme.accentCyan : Theme.accentGreen)
                        opacity: 0.16
                        lineHeight: 0.9
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                    }
                    Text {
                        anchors.top: rainText.bottom
                        anchors.topMargin: -2
                        text: rainCol.charset.charAt(Math.floor(root.tl / 70 + index * 5) % rainCol.charset.length)
                        color: "#ffffff"
                        opacity: 0.6
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                        font.weight: Font.Bold
                    }
                }
            }

            // sweeping gravitational scan beams
            Rectangle {
                width: stage.width
                height: root.fs(120)
                y: -height + ((root.tl / 2600) % 1.0) * (stage.height + height)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.corrupt > 0.6 ? Qt.rgba(1, 0.15, 0.2, 0.0) : Qt.rgba(0, 0.9, 1, 0.0) }
                    GradientStop { position: 0.9; color: root.corrupt > 0.6 ? Qt.rgba(1, 0.15, 0.2, 0.06) : Qt.rgba(0, 0.9, 1, 0.06) }
                    GradientStop { position: 1.0; color: root.corrupt > 0.6 ? Qt.rgba(1, 0.15, 0.2, 0.16) : Qt.rgba(0, 0.9, 1, 0.16) }
                }
            }

            // random horizontal spatial tear bars
            Repeater {
                model: 4
                Item {
                    readonly property int slot: Math.floor(root.tl / 65)
                    visible: root.rnd(slot + index * 13) > (0.82 - root.corrupt * 0.26)
                    y: root.rnd(slot * 3 + index) * stage.height
                    width: stage.width
                    height: root.fs(4 + 20 * root.rnd(slot + index * 5))
                    Rectangle { anchors.fill: parent; color: "#ffffff"; opacity: 0.045 }
                    Rectangle {
                        x: (root.rnd(slot + index) - 0.5) * root.fs(70)
                        width: parent.width
                        height: 1
                        color: root.corrupt > 0.55 ? Theme.accentRed : Theme.accentCyan
                        opacity: 0.40
                    }
                }
            }

            // edge vignette
            Rectangle {
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: stage.width * 0.18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.65) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.0) }
                }
            }
            Rectangle {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: stage.width * 0.18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.65) }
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
                    text: (root.corrupt > 0.7 ? "SYS.ERR // S1NGUL4R1TY // N0D3_0x00\nT- " : "SYS.NAV // EVENT_HORIZON_OS // NODE_0x01\nT+ ")
                    + (root.corrupt > 0.85 ? "NaN" : (root.tl / 1000).toFixed(3) + "s")
                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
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
                    text: (root.corrupt > 0.75 ? "TIME_DILATION: ∞\n" : Qt.formatDateTime(new Date(), "yyyy-MM-dd  HH:mm:ss") + "\n")
                    + (root.corrupt > 0.65 ? "SECTOR 0x00 // WELL_DEPTH: MAX" : "RA 17h45m40s // DEC -29°00′28″")
                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentYellow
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
                    text: root.corrupt > 0.65
                    ? "UPLINK SEVERED  //  CAUSALITY_VIOLATION"
                    : "UPLINK " + (SystemInfoService.networkConnected ? "DEEP_SPACE_RELAY" : "DRIFT") + "  //  ENC: QUANTUM-QKD"
                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.fgMuted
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
                        text: root.corrupt > 0.75 ? "BLK_BX  [CLICK TO EJECT]" : "REC  [CLICK TO SKIP]"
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
                            color: root.corrupt > 0.65 ? Theme.accentRed : (index % 3 === 0 ? Theme.accentCyan : Theme.accentYellow)
                        }
                        Rectangle {
                            x: atRight ? parent.width - width : 0
                            y: atBottom ? parent.height - height : 0
                            width: 2; height: parent.height
                            color: root.corrupt > 0.65 ? Theme.accentRed : (index % 3 === 0 ? Theme.accentCyan : Theme.accentYellow)
                        }
                    }
                }

                // title (slice glitch + progressive corruption)
                Item {
                    id: titleBlock
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: stage.height * 0.085
                    width: titleMeasure.implicitWidth
                    height: titleMeasure.implicitHeight
                    opacity: root.ph(470, 560)

                    readonly property int titleSize: Math.round(Math.min(root.fs(92), stage.width * 0.08))
                    readonly property real e: root.outExpo(root.ph(480, 1050))
                    readonly property real burst: (root.tl > 1150 && (Math.floor(root.tl / 85) % 23 === 0)) ? (0.20 + root.corrupt * 0.25) : (root.corrupt * 0.05)
                    readonly property real amt: (1.0 - e) + burst
                    readonly property string word: root.corrupt > 0.85 ? "S1NGUL4R1TY" : (root.corrupt > 0.62 ? "H0R1Z0N_ERR" : "SINGULARITY")

                    Text {
                        id: titleMeasure
                        visible: false
                        text: titleBlock.word
                        font.family: Theme.fontMono
                        font.pixelSize: titleBlock.titleSize
                        font.weight: Font.Black
                        font.letterSpacing: titleBlock.titleSize * 0.14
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
                        font.letterSpacing: titleBlock.titleSize * 0.14
                    }
                    Text {
                        text: titleBlock.word
                        color: Theme.accentCyan
                        opacity: Math.min(0.85, titleBlock.amt * 3.2)
                        x: titleBlock.amt * titleBlock.titleSize * 0.36
                        font.family: Theme.fontMono
                        font.pixelSize: titleBlock.titleSize
                        font.weight: Font.Black
                        font.letterSpacing: titleBlock.titleSize * 0.14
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
                                color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
                                font.family: Theme.fontMono
                                font.pixelSize: titleBlock.titleSize
                                font.weight: Font.Black
                                font.letterSpacing: titleBlock.titleSize * 0.14
                            }
                        }
                    }

                    // underline with a notch
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + root.fs(4)
                        width: parent.width * root.outCubic(root.ph(900, 1350))
                        height: 2
                        color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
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
                            root.corrupt > 0.72
                            ? "EVENT_HORIZON_BREACHED  //  0x000000  //  NO_ESCAPE"
                            : "DEEP_SPACE_AI_CORE  //  v0.57.2  //  SAGITTARIUS_A*",
                            1100, 2000
                        ) + ((Math.floor(root.tl / 260) % 2 === 0 && root.tl < 3900) ? "▌" : " ")
                        color: root.corrupt > 0.72 ? Theme.accentRed : Theme.accentYellow
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(13)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(2)
                    }
                }

                // boot log (left)
                Rectangle {
                    id: logPanel
                    readonly property real appear: root.outCubic(root.ph(450, 950))
                    x: stage.width * 0.045 - (1 - appear) * root.fs(80)
                    y: stage.height * 0.30
                    width: Math.min(root.fs(450), stage.width * 0.28)
                    height: stage.height * 0.46
                    opacity: appear * root.dimOthers
                    color: Qt.rgba(0.02, 0.025, 0.038, 0.58)
                    border.color: root.corrupt > 0.65 ? Theme.accentRed : Theme.borderHover
                    border.width: 1
                    clip: true

                    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.fs(12); height: 2; color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 2; height: root.fs(12); color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.fs(12); height: 2; color: Theme.accentYellow }
                    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: root.fs(12); color: Theme.accentYellow }

                    Text {
                        x: root.fs(10)
                        y: root.fs(8)
                        text: root.corrupt > 0.7 ? "[AI.CORE]  /dev/singularity/stream" : "[AI.LOG]  /var/log/event_horizon"
                        color: root.corrupt > 0.7 ? Theme.accentRed : Theme.accentCyan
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
                    color: Qt.rgba(0.02, 0.025, 0.038, 0.58)
                    border.color: root.corrupt > 0.65 ? Theme.accentRed : Theme.borderHover
                    border.width: 1

                    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: root.fs(12); height: 2; color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 2; height: root.fs(12); color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan }
                    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: root.fs(12); height: 2; color: Theme.accentYellow }
                    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: root.fs(12); color: Theme.accentYellow }

                    Text {
                        x: root.fs(10)
                        y: root.fs(8)
                        text: root.corrupt > 0.7 ? "[TELEM.ERR]  TIDAL_OVERLOAD" : "[ASTRO.DIAG]  HULL_SENSORS"
                        color: root.corrupt > 0.7 ? Theme.accentRed : Theme.accentCyan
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
                    opacity: ring.appear * (root.breached ? root.dimOthers : 1.0)

                    readonly property int lit: Math.round(root.loadP * 72)
                    readonly property real spinIn: (1.0 - root.outCubic(root.ph(600, 1500))) * -140
                    readonly property color activeCol: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan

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
                                    color: index === ring.lit - 1 ? "#ffffff" : (root.breached ? Theme.accentRed : (index < ring.lit ? ring.activeCol : Theme.accentYellow))
                                    opacity: index < ring.lit ? 1.0 : 0.20
                                }
                            }
                        }
                    }

                    // middle ring, accelerates as tidal pull increases
                    Item {
                        rotation: root.tl * (0.03 + root.corrupt * 0.14) + ring.spinIn
                        Repeater {
                            model: 48
                            Item {
                                rotation: index * 7.5
                                Rectangle {
                                    x: -0.5
                                    y: -ring.radius * 0.84
                                    width: 1
                                    height: (index % 4 === 0) ? root.fs(9) : root.fs(5)
                                    color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan
                                    opacity: 0.65
                                }
                            }
                        }
                    }

                    // inner broken photon-sphere arcs, counter-rotating
                    Item {
                        rotation: -root.tl * (0.055 + root.corrupt * 0.22)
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
                                    color: root.corrupt > 0.75 ? "#ffffff" : Theme.accentYellow
                                    opacity: 0.60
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
                        text: root.corrupt > 0.75 ? "SCHWARZSCHILD" : "EVENT HORIZON"
                        color: root.corrupt > 0.65 ? Theme.accentYellow : Theme.accentCyan
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(3)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -height / 2 - root.fs(4)
                        text: root.corrupt > 0.90 ? "∞%" : Math.round(root.loadP * 100) + "%"
                        color: ring.activeCol
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(54)
                        font.weight: Font.Black
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: ring.radius * 0.30
                        text: root.loadP >= 0.999 ? "NO ESCAPE" : (root.corrupt > 0.6 ? "TIDAL LOCK" : "INFALLING")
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
                    opacity: root.ph(700, 1100) * (root.breached ? root.dimOthers : 1.0)

                    readonly property color barCol: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentCyan

                    Text {
                        anchors.left: parent.left
                        text: root.corrupt > 0.7 ? "COGNITIVE_COHERENCE" : "GRAVIMETRIC_PROXIMITY"
                        color: bottomBar.barCol
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(11)
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.right: parent.right
                        text: (root.corrupt > 0.88 ? "r < r_s" : Math.round(root.loadP * 100) + "%") + "  [" + root.hex2(root.loadP * 255) + "]"
                        color: root.corrupt > 0.65 ? Theme.accentRed : Theme.accentYellow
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

                // horizon breached slam banner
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
                        width: Math.min(stage.width * 0.48, root.fs(760))
                        height: root.fs(96)
                        color: Qt.rgba(0.04, 0.015, 0.02, 0.94)
                        border.color: Theme.accentRed
                        border.width: 2

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root.fs(5)
                            color: "transparent"
                            border.color: Theme.accentYellow
                            border.width: 1
                            opacity: 0.75
                        }
                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.fs(22); height: 4; color: Theme.accentRed }
                        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.fs(22); height: 4; color: Theme.accentRed }

                        // chromatic ghosts
                        Text {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -banner.split
                            text: "HORIZON BREACHED"
                            color: Theme.accentCyan
                            opacity: 0.80
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(40)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                        Text {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: banner.split
                            text: "HORIZON BREACHED"
                            color: Theme.accentYellow
                            opacity: 0.80
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(40)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "HORIZON BREACHED"
                            color: Theme.accentRed
                            font.family: Theme.fontMono
                            font.pixelSize: root.fs(40)
                            font.weight: Font.Black
                            font.letterSpacing: root.fs(5)
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.fs(62)
                        text: root.typed("C0GN1T10N_ASSIMILATED, " + root.opUser, 4300, 4950) + ((Math.floor(root.tl / 260) % 2 === 0) ? "▌" : " ")
                        color: "#ffffff"
                        font.family: Theme.fontMono
                        font.pixelSize: root.fs(20)
                        font.weight: Font.Bold
                        font.letterSpacing: root.fs(3)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.fs(94)
                        text: root.typed("ESCAPE_VELOCITY > c  //  SECTOR 0x" + (4096 + root.opUser.length * 977).toString(16).toUpperCase() + "  //  WELCOME TO THE VOID", 4700, 5400)
                        color: Theme.accentRed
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
                color: Theme.accentCyan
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
