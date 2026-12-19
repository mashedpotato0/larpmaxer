import QtQuick
import QtQuick.Shapes

// Infall: the camera falls toward a black hole. Warp-streaming stars, a tilted accretion disk with
// orbiting hot spots, live gauges (range / time dilation / tidal), a white-out at the horizon, a
// slit of light that opens into the title, then an iris that opens onto the desktop.
// Pure function of `tl` (ms). Colours and text come from the host so skins stay data-driven.
Item {
    id: root

    property real tl: 0
    property string fontFamily: "monospace"
    property color colA: "#a78bfa"       // disk outer / UI accent
    property color colB: "#6ee7ff"       // readouts
    property color colHot: "#ffb86b"     // disk inner
    property color colWarn: "#ff5c8a"
    property color colText: "#e8e6ff"
    property color colBg: "#03030d"
    property var boot: ({})
    property string opUser: "OPERATOR"

    readonly property real u: Math.max(0.7, Math.min(width / 1600, height / 900))
    readonly property real tCross: 4000
    readonly property real tExit: 5600

    function ph(a, b) { return Math.max(0, Math.min(1, (root.tl - a) / (b - a))); }
    function smooth(x) { return x * x * (3 - 2 * x); }
    function outCubic(x) { return 1 - Math.pow(1 - x, 3); }
    function outExpo(x) { return x >= 1 ? 1 : 1 - Math.pow(2, -10 * x); }
    function rnd(seed) { const s = Math.sin(seed * 12.9898) * 43758.5453; return s - Math.floor(s); }
    function fs(n) { return Math.round(n * root.u); }
    function typed(str, a, b) { return String(str || "").substring(0, Math.floor(String(str || "").length * root.ph(a, b))); }
    function mixc(c1, c2, t, a) { c1 = Qt.color(c1); c2 = Qt.color(c2); return Qt.rgba(c1.r + (c2.r - c1.r) * t, c1.g + (c2.g - c1.g) * t, c1.b + (c2.b - c1.b) * t, a === undefined ? 1 : a); }
    function str(key, fallback) { return root.boot[key] !== undefined ? root.boot[key] : fallback; }

    // ---- state -------------------------------------------------------------------------------------
    readonly property real approach: ph(300, root.tCross)
    readonly property real dist: tl < root.tCross ? 1 + 60 * Math.pow(1 - approach, 2.2) : 1.0
    readonly property real cx: width / 2
    readonly property real cy: height * 0.46
    readonly property real rad: tl < root.tCross
        ? height * 0.025 + height * 0.205 * Math.pow(approach, 2.4)
        : height * 0.23 + width * 1.2 * outCubic(ph(root.tCross, root.tCross + 450))
    readonly property real diskA: smooth(ph(500, 1600)) * (1 - ph(3900, 4000))
    readonly property real hudA: smooth(ph(150, 700)) * (1 - ph(3880, 4000))
    readonly property real speed: Math.pow(ph(1200, root.tCross), 2)
    readonly property real flash: tl < 3900 ? 0 : (tl < 4000 ? ph(3900, 4000) : Math.pow(1 - ph(4000, 4260), 2))
    readonly property real irisR: Math.max(0.5, outCubic(ph(tExit, 6350)) * Math.hypot(width, height) * 0.52)
    readonly property real tidal: 3200 / Math.pow(dist, 3)

    function ringColor(g) {
        const a = [0.95, 0.85, 0.7, 0.55, 0.38][g] * root.diskA;
        if (g === 0) return Qt.rgba(1, 0.95, 0.86, a);
        if (g === 1) return mixc(root.colHot, root.colA, 0.0, a);
        if (g === 2) return mixc(root.colHot, root.colA, 0.5, a);
        return mixc(root.colHot, root.colA, g === 3 ? 0.85 : 1.0, a);
    }

    // half of every ring in one of five brightness groups; "back" is the far side (above the hole)
    function ringPaths(g, back) {
        const out = [];
        const steps = 56;
        for (let j = 0; j < 4; j++) {
            const f = 1.3 + g * 0.3 + j * 0.075;
            const rx = f * root.rad;
            // the far side of the disk is bent up and over the shadow by gravity
            const ry = f * root.rad * 0.2 + (back ? root.rad * 0.85 * Math.exp(-(f - 1.3) * 1.6) : 0);
            const pts = [];
            for (let k = 0; k <= steps; k++) {
                const th = (back ? Math.PI : 0) + Math.PI * k / steps;
                pts.push(Qt.point(root.cx + rx * Math.cos(th), root.cy + ry * Math.sin(th)));
            }
            out.push(pts);
        }
        return out;
    }

    // light bent over the top (and faintly under) of the hole
    function lensPath(back) {
        const out = [];
        for (let j = 0; j < 2; j++) {
            const r = root.rad * (1.05 + j * 0.07);
            const pts = [];
            for (let k = 0; k <= 64; k++) {
                const th = (back ? Math.PI : 0) + Math.PI * k / 64;
                pts.push(Qt.point(root.cx + r * Math.cos(th), root.cy + r * Math.sin(th) * (back ? 1.0 : 0.55)));
            }
            out.push(pts);
        }
        return out;
    }

    // ---- layers --------------------------------------------------------------------------------------
    Item {
        id: scene
        anchors.fill: parent
        visible: root.tl < root.tExit

        Rectangle {
            anchors.fill: parent
            color: root.colBg
            opacity: root.ph(0, 250)
        }

        // starfield streaming outwards; streaks stretch with speed
        Repeater {
            model: 260
            Rectangle {
                id: star
                required property int index
                readonly property real ang: root.rnd(index + 3) * 6.2831853
                readonly property real sp: 0.55 + root.rnd(index + 700) * 0.9
                readonly property real flow: root.tl * 0.00005 + Math.pow(root.tl, 2) * 0.000000012
                readonly property real rho: (root.rnd(index + 300) + flow * sp) % 1
                readonly property real r: Math.pow(rho, 1.7) * Math.max(root.width, root.height) * 0.75
                readonly property real len: 1.5 + 130 * rho * root.speed * sp
                width: len * root.u
                height: Math.max(1, root.u * (index % 9 === 0 ? 2 : 1.2))
                x: root.cx + Math.cos(ang) * r - width / 2
                y: root.cy + Math.sin(ang) * r - height / 2
                rotation: ang * 57.29578
                color: index % 11 === 0 ? root.colB : (index % 7 === 0 ? root.colHot : "#ffffff")
                opacity: Math.min(1, rho * 3) * root.ph(100, 700) * (0.35 + 0.65 * root.rnd(index + 90))
            }
        }

        // halo
        Shape {
            anchors.fill: parent
            opacity: root.diskA
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: root.cx; centerY: root.cy; centerRadius: Math.max(1, root.rad * 3.4)
                    focalX: root.cx; focalY: root.cy
                    GradientStop { position: 0.0; color: root.mixc(root.colHot, root.colA, 0.0, 0.34) }
                    GradientStop { position: 0.3; color: root.mixc(root.colHot, root.colA, 0.7, 0.16) }
                    GradientStop { position: 1.0; color: root.mixc(root.colHot, root.colA, 1.0, 0.0) }
                }
                PathAngleArc {
                    centerX: root.cx; centerY: root.cy
                    radiusX: Math.max(1, root.rad * 3.4); radiusY: Math.max(1, root.rad * 3.4)
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        // tilted disk: far half, then the hole, then the near half
        Item {
            id: disk
            x: root.cx
            y: root.cy
            rotation: -11

            Shape {
                z: 1
                x: -root.cx; y: -root.cy; width: root.width; height: root.height
                layer.enabled: true
                layer.samples: 4
            ShapePath {
                strokeColor: root.ringColor(0)
                strokeWidth: root.u * 2.2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(0, true) }
            }
            ShapePath {
                strokeColor: root.ringColor(1)
                strokeWidth: root.u * 1.9
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(1, true) }
            }
            ShapePath {
                strokeColor: root.ringColor(2)
                strokeWidth: root.u * 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(2, true) }
            }
            ShapePath {
                strokeColor: root.ringColor(3)
                strokeWidth: root.u * 1.4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(3, true) }
            }
            ShapePath {
                strokeColor: root.ringColor(4)
                strokeWidth: root.u * 1.2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(4, true) }
            }
                ShapePath {
                    strokeColor: root.mixc(root.colHot, "#ffffff", 0.4, 0.8 * root.diskA)
                    strokeWidth: root.u * 2
                    fillColor: "transparent"
                    PathMultiline { paths: root.lensPath(true) }
                }
            }

            Rectangle {
                z: 2
                x: -root.rad
                y: -root.rad
                width: root.rad * 2
                height: root.rad * 2
                radius: root.rad
                color: "#000000"
            }
            Rectangle {
                z: 2.5
                x: -root.rad * 1.025
                y: -root.rad * 1.025
                width: root.rad * 2.05
                height: root.rad * 2.05
                radius: root.rad * 1.025
                color: "transparent"
                border.width: Math.max(1, root.u * 2)
                border.color: root.mixc(root.colHot, "#ffffff", 0.7, 0.9 * root.diskA)
            }

            Shape {
                z: 3
                x: -root.cx; y: -root.cy; width: root.width; height: root.height
                layer.enabled: true
                layer.samples: 4
            ShapePath {
                strokeColor: root.ringColor(0)
                strokeWidth: root.u * 2.2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(0, false) }
            }
            ShapePath {
                strokeColor: root.ringColor(1)
                strokeWidth: root.u * 1.9
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(1, false) }
            }
            ShapePath {
                strokeColor: root.ringColor(2)
                strokeWidth: root.u * 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(2, false) }
            }
            ShapePath {
                strokeColor: root.ringColor(3)
                strokeWidth: root.u * 1.4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(3, false) }
            }
            ShapePath {
                strokeColor: root.ringColor(4)
                strokeWidth: root.u * 1.2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathMultiline { paths: root.ringPaths(4, false) }
            }
                ShapePath {
                    strokeColor: root.mixc(root.colHot, root.colA, 0.5, 0.35 * root.diskA)
                    strokeWidth: root.u * 1.4
                    fillColor: "transparent"
                    PathMultiline { paths: root.lensPath(false) }
                }
            }

            // hot spots orbiting faster on the inside; the approaching side is brighter
            Repeater {
                model: 30
                Rectangle {
                    required property int index
                    readonly property real f: 1.35 + root.rnd(index + 41) * 1.05
                    readonly property real th: root.rnd(index + 5) * 6.2831853 + root.tl * 0.0016 / Math.pow(f, 1.5)
                    width: root.u * (3 + 3 * root.rnd(index + 17))
                    height: width
                    radius: width / 2
                    x: f * root.rad * Math.cos(th) - width / 2
                    y: f * root.rad * 0.2 * Math.sin(th) - height / 2
                    z: Math.sin(th) > 0 ? 3.5 : 1.5
                    color: root.mixc("#ffffff", root.colHot, f - 1.35)
                    opacity: root.diskA * (0.25 + 0.75 * (0.5 - 0.5 * Math.cos(th)))
                }
            }
        }

        // ---- readouts ----------------------------------------------------------------------------------
        Item {
            anchors.fill: parent
            opacity: root.hudA

            // event log, newest line brightest
            Column {
                x: root.width * 0.05
                y: root.height * 0.07
                spacing: root.fs(5)

                Repeater {
                    model: [[450, "b002"], [1100, "b004"], [1700, "b005"], [2300, "b006"], [2900, "b011"], [3400, "b016"]]
                    Text {
                        required property var modelData
                        required property int index
                        readonly property bool newest: root.tl < ([1100, 1700, 2300, 2900, 3400, 99999][index])
                        text: "> " + root.typed(root.str(modelData[1], ""), modelData[0], modelData[0] + 420)
                        visible: root.tl >= modelData[0]
                        color: newest ? root.colText : root.colA
                        opacity: newest ? 1 : 0.5
                        font.family: root.fontFamily
                        font.pixelSize: root.fs(13)
                    }
                }
            }

            // coordinates, top right
            Column {
                anchors.right: parent.right
                anchors.rightMargin: root.width * 0.05
                y: root.height * 0.07
                spacing: root.fs(5)
                Text {
                    anchors.right: parent.right
                    text: root.typed(root.str("b046", ""), 300, 1100)
                    color: root.colB
                    font.family: root.fontFamily
                    font.pixelSize: root.fs(13)
                }
                Text {
                    anchors.right: parent.right
                    text: root.typed(root.str("b058", ""), 500, 1500)
                    color: root.colA
                    opacity: 0.7
                    font.family: root.fontFamily
                    font.pixelSize: root.fs(11)
                }
            }

            // gauges, bottom left
            Column {
                x: root.width * 0.05
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.height * 0.07
                spacing: root.fs(10)

                Repeater {
                    model: [
                        { l: root.str("gaugeRange", "RANGE"), v: (root.dist > 10 ? root.dist.toFixed(1) : root.dist.toFixed(3)) + " " + root.str("unitRange", "Rs"), f: 1 - root.approach },
                        { l: root.str("gaugeDilation", "DILATION"), v: Math.sqrt(Math.max(0, 1 - 1 / root.dist)).toFixed(3), f: 1 - Math.sqrt(Math.max(0, 1 - 1 / root.dist)) },
                        { l: root.str("gaugeTidal", "TIDAL"), v: (root.tidal < 10 ? root.tidal.toFixed(2) : Math.round(root.tidal)) + " g", f: Math.min(1, Math.log(root.tidal + 1) / Math.log(3600)) }
                    ]
                    Item {
                        required property var modelData
                        width: root.fs(260)
                        height: root.fs(30)

                        Text {
                            text: modelData.l
                            color: root.colA
                            font.family: root.fontFamily
                            font.pixelSize: root.fs(11)
                        }
                        Text {
                            anchors.right: parent.right
                            text: modelData.v
                            color: root.colText
                            font.family: root.fontFamily
                            font.pixelSize: root.fs(13)
                            font.weight: Font.Bold
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(1, root.u)
                            color: root.colA
                            opacity: 0.3
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width * Math.max(0, Math.min(1, modelData.f))
                            height: Math.max(2, root.u * 2)
                            color: modelData.f > 0.85 ? root.colWarn : root.colB
                        }
                    }
                }
            }
        }

        // the void takes the picture
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: root.ph(root.tCross, root.tCross + 200)
        }

        // crossing caption, then a slit of light that opens into the title
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 - root.fs(10)
            text: root.typed(root.str("b036", ""), 4080, 4380)
            visible: root.tl > 4080 && root.tl < 4560
            color: "#ffffff"
            font.family: root.fontFamily
            font.pixelSize: root.fs(15)
            opacity: 1 - root.ph(4420, 4560)
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 - height / 2
            width: root.width * 0.62 * root.outExpo(root.ph(4450, 5000))
            height: Math.max(1, root.u * 2) * (1 + 6 * (1 - root.ph(4450, 4600)))
            color: root.mixc("#ffffff", root.colA, root.ph(4450, 5200))
            opacity: root.ph(4450, 4550) * (1 - root.ph(5450, 5600))
        }

        Text {
            id: title
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 - height - root.fs(26)
            text: root.str("b056", "SINGULARITY")
            color: root.colText
            font.family: root.fontFamily
            font.pixelSize: root.fs(60)
            font.weight: Font.Bold
            font.letterSpacing: root.fs(46) * (1 - root.outCubic(root.ph(4500, 5400))) + root.fs(8)
            opacity: root.ph(4550, 4850) * (1 - root.ph(5450, 5600))
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 + root.fs(24)
            text: root.typed(root.str("b071", "") + root.opUser + root.str("b073", ""), 4900, 5500)
            color: root.colB
            font.family: root.fontFamily
            font.pixelSize: root.fs(15)
            opacity: 1 - root.ph(5500, 5600)
        }

        Rectangle {
            anchors.fill: parent
            color: root.mixc(root.colHot, "#ffffff", 0.75)
            opacity: root.flash * 0.9
            visible: opacity > 0.004
        }
    }

    // exit: an iris opens onto the desktop
    Shape {
        anchors.fill: parent
        visible: root.tl >= root.tExit
        ShapePath {
            fillColor: "#000000"
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            startX: 0; startY: 0
            PathLine { x: root.width; y: 0 }
            PathLine { x: root.width; y: root.height }
            PathLine { x: 0; y: root.height }
            PathLine { x: 0; y: 0 }
            PathMove { x: root.cx + root.irisR; y: root.cy }
            PathAngleArc { centerX: root.cx; centerY: root.cy; radiusX: root.irisR; radiusY: root.irisR; startAngle: 0; sweepAngle: 360 }
        }
    }
}
