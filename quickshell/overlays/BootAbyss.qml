import QtQuick
import QtQuick.Shapes

// Descent: from the lit surface down to the hadal zone. Light shafts die, marine snow streams up,
// a depth ruler scrolls, sonar pings go out, something answers with a lure, the jaws close, and
// the waterline rises to reveal the desktop. Pure function of `tl` (ms).
Item {
    id: root

    property real tl: 0
    property string fontFamily: "monospace"
    property color colA: "#2ee6d6"       // water / UI accent
    property color colB: "#7fd4ff"       // readouts
    property color colHot: "#ffc857"     // the lure
    property color colWarn: "#ff6b5e"
    property color colText: "#dcf7f5"
    property color colBg: "#010a0f"
    property var boot: ({})
    property string opUser: "OPERATOR"

    readonly property real u: Math.max(0.7, Math.min(width / 1600, height / 900))
    readonly property real tExit: 5600
    readonly property real maxDepth: 10935

    function ph(a, b) { return Math.max(0, Math.min(1, (root.tl - a) / (b - a))); }
    function smooth(x) { return x * x * (3 - 2 * x); }
    function outCubic(x) { return 1 - Math.pow(1 - x, 3); }
    function inCubic(x) { return x * x * x; }
    function rnd(seed) { const s = Math.sin(seed * 12.9898) * 43758.5453; return s - Math.floor(s); }
    function fs(n) { return Math.round(n * root.u); }
    function typed(str, a, b) { return String(str || "").substring(0, Math.floor(String(str || "").length * root.ph(a, b))); }
    function mixc(c1, c2, t, a) { c1 = Qt.color(c1); c2 = Qt.color(c2); return Qt.rgba(c1.r + (c2.r - c1.r) * t, c1.g + (c2.g - c1.g) * t, c1.b + (c2.b - c1.b) * t, a === undefined ? 1 : a); }
    function str(key, fallback) { return root.boot[key] !== undefined ? root.boot[key] : fallback; }
    function grouped(n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ","); }

    // ---- state -------------------------------------------------------------------------------------
    readonly property real descent: smooth(ph(200, 4200))
    readonly property real depth: root.maxDepth * descent
    readonly property real dn: descent
    readonly property real rate: ph(200, 4200) > 0 && ph(200, 4200) < 1 ? 6 * ph(200, 4200) * (1 - ph(200, 4200)) : 0    // 0..1.5
    readonly property real hudA: smooth(ph(150, 700)) * (1 - ph(4300, 4500))
    readonly property real cx: width / 2
    readonly property real lureX: width * 0.5
    readonly property real lureY: height * 0.40
    readonly property var pings: [[500, 1500, 0], [1700, 1500, 0], [2900, 1500, 0], [3900, 900, 1]]
    readonly property real lureA: ph(3000, 3300) * (0.6 + 0.4 * Math.sin(tl * 0.02)) * (1 - ph(4950, 5000))
    readonly property real lureScale: 1 + 4.5 * Math.pow(ph(3900, 4700), 2)

    // jaws: both rows close from the edges; the lower row is phase-shifted so the teeth interlock
    function jawPath(top) {
        const n = 22, pts = [];
        const close = root.inCubic(root.ph(4300, 5000));
        const edge = top ? -0.1 * root.height + close * (0.5 * root.height + 0.1 * root.height)
                         : 1.1 * root.height - close * (0.5 * root.height + 0.1 * root.height);
        const tooth = root.height * 0.07;
        const dir = top ? 1 : -1;
        const far = top ? -root.height * 0.3 : root.height * 1.3;
        pts.push(Qt.point(-20, far));
        pts.push(Qt.point(root.width + 20, far));
        for (let k = n; k >= 0; k--) {
            const x = root.width * k / n;
            const m = (x - root.cx) / root.cx;
            const bow = dir * root.height * 0.05 * (1 - m * m);
            const odd = (k % 2 === 1) !== top;
            pts.push(Qt.point(x, edge + bow + (odd ? dir * tooth : 0)));
        }
        return pts;
    }

    function waterline(y) {
        const pts = [Qt.point(-20, -20), Qt.point(root.width + 20, -20)];
        for (let k = 64; k >= 0; k--) {
            const x = root.width * k / 64;
            pts.push(Qt.point(x, y + Math.sin(x * 0.012 + root.tl * 0.009) * root.fs(14) + Math.sin(x * 0.031 - root.tl * 0.006) * root.fs(6)));
        }
        return pts;
    }

    Item {
        id: scene
        anchors.fill: parent
        visible: root.tl < root.tExit

        // water column: lit turquoise at the surface, black at the bottom
        Rectangle {
            anchors.fill: parent
            opacity: root.ph(0, 250)
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.mixc(root.mixc(root.colA, root.colBg, 0.62), root.colBg, Math.pow(Math.min(1, root.dn * 2.2), 0.7)) }
                GradientStop { position: 1.0; color: root.mixc(root.mixc(root.colA, root.colBg, 0.85), root.colBg, Math.min(1, root.dn * 1.7)) }
            }
        }

        // surface glare
        Rectangle {
            width: parent.width
            height: parent.height * 0.4
            opacity: 0.45 * (1 - root.ph(200, 1700))
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#c8fff8" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // light shafts, swaying, dying with depth
        Repeater {
            model: 8
            Rectangle {
                required property int index
                width: root.width * (0.05 + 0.04 * root.rnd(index + 2))
                height: root.height * 1.8
                x: root.width * (index / 8) + Math.sin(root.tl * 0.0007 + index * 1.7) * root.fs(40)
                y: -root.height * 0.3
                rotation: 13
                opacity: 0.2 * (1 - root.ph(300, 2800)) * root.ph(0, 400)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#d8fffb" }
                    GradientStop { position: 0.7; color: "transparent" }
                }
            }
        }

        // marine snow rising past the hull
        Repeater {
            model: 150
            Rectangle {
                required property int index
                readonly property real sz: root.u * (1 + 2.4 * root.rnd(index + 11))
                readonly property real prog: (root.rnd(index + 200) + root.tl * 0.00012 * (0.5 + root.rnd(index + 90)) * (1 + 2.2 * root.rate)) % 1
                width: sz
                height: sz
                radius: sz / 2
                x: root.rnd(index + 5) * root.width + Math.sin(root.tl * 0.0006 + index) * root.fs(14)
                y: root.height * (1 - prog)
                color: root.mixc("#ffffff", root.colB, 0.4)
                opacity: (0.18 + 0.4 * root.rnd(index + 33)) * root.ph(150, 700) * (0.5 + 0.5 * Math.min(1, root.dn * 4))
            }
        }

        // surface line sliding up out of view
        Shape {
            anchors.fill: parent
            visible: root.tl < 1700
            ShapePath {
                strokeColor: root.mixc("#ffffff", root.colA, 0.4, 0.85 * (1 - root.ph(1200, 1700)))
                strokeWidth: root.u * 2
                fillColor: "transparent"
                PathPolyline {
                    path: {
                        const y = root.height * 0.1 - root.height * 0.6 * root.ph(100, 1500);
                        const pts = [];
                        for (let k = 0; k <= 80; k++) {
                            const x = root.width * k / 80;
                            pts.push(Qt.point(x, y + Math.sin(x * 0.014 + root.tl * 0.004) * root.fs(8)));
                        }
                        return pts;
                    }
                }
            }
        }

        // sonar pings
        Repeater {
            model: root.pings
            Rectangle {
                required property var modelData
                readonly property real p: root.ph(modelData[0], modelData[0] + modelData[1])
                readonly property real rr: p * root.width * (modelData[2] ? 0.95 : 0.7)
                visible: p > 0 && p < 1
                x: root.cx - rr
                y: root.height * 0.58 - rr
                width: rr * 2
                height: rr * 2
                radius: rr
                color: "transparent"
                border.width: Math.max(1, root.u * (modelData[2] ? 4 : 2) * (1 - p))
                border.color: modelData[2] ? root.colWarn : root.colA
                opacity: Math.pow(1 - p, 1.4) * 0.7
            }
        }

        // the lure: a stalk from above, a pulsing light, a contact bracket
        Shape {
            anchors.fill: parent
            opacity: root.lureA * 0.7
            ShapePath {
                strokeColor: root.mixc(root.colA, root.colBg, 0.5)
                strokeWidth: root.u * 2
                fillColor: "transparent"
                startX: root.width * 1.02
                startY: -root.height * 0.1
                PathQuad { x: root.lureX; y: root.lureY - root.fs(6); controlX: root.width * 0.74; controlY: root.height * 0.04 }
            }
        }
        Shape {
            anchors.fill: parent
            opacity: root.lureA
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: root.lureX; centerY: root.lureY
                    centerRadius: Math.max(1, root.fs(46) * root.lureScale)
                    focalX: root.lureX; focalY: root.lureY
                    GradientStop { position: 0.0; color: root.mixc(root.colHot, "#ffffff", 0.5, 0.95) }
                    GradientStop { position: 0.25; color: root.mixc(root.colHot, root.colA, 0.0, 0.5) }
                    GradientStop { position: 1.0; color: root.mixc(root.colHot, root.colA, 0.5, 0.0) }
                }
                PathAngleArc {
                    centerX: root.lureX; centerY: root.lureY
                    radiusX: Math.max(1, root.fs(46) * root.lureScale); radiusY: Math.max(1, root.fs(46) * root.lureScale)
                    startAngle: 0; sweepAngle: 360
                }
            }
        }
        Rectangle {
            readonly property real sz: root.fs(9) * root.lureScale
            x: root.lureX - sz / 2
            y: root.lureY - sz / 2
            width: sz
            height: sz
            radius: sz / 2
            color: "#fff6d8"
            opacity: root.lureA
        }
        Item {
            x: root.lureX
            y: root.lureY
            opacity: root.ph(3000, 3200) * (1 - root.ph(4300, 4450))
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    readonly property real s: root.fs(34)
                    x: (index % 2 ? s : -s) - (index % 2 ? 0 : root.fs(10))
                    y: (index < 2 ? -s : s) - (index < 2 ? 0 : root.fs(10))
                    width: root.fs(10)
                    height: root.fs(10)
                    color: "transparent"
                    border.color: root.colA
                    border.width: 0
                    Rectangle { width: parent.width; height: Math.max(1, root.u * 1.5); color: root.colA; y: index < 2 ? 0 : parent.height - height }
                    Rectangle { height: parent.height; width: Math.max(1, root.u * 1.5); color: root.colA; x: index % 2 ? parent.width - width : 0 }
                }
            }
            Text {
                x: root.fs(48)
                y: -root.fs(32)
                text: root.typed(root.str("b011", ""), 3050, 3500)
                color: root.colA
                font.family: root.fontFamily
                font.pixelSize: root.fs(12)
            }
            Text {
                x: root.fs(48)
                y: -root.fs(14)
                text: root.typed(root.str("b015", ""), 3600, 3900)
                color: root.colText
                font.family: root.fontFamily
                font.pixelSize: root.fs(12)
            }
            Text {
                x: root.fs(48)
                y: root.fs(4)
                text: root.typed(root.str("b020", ""), 4050, 4300)
                color: root.colWarn
                font.family: root.fontFamily
                font.pixelSize: root.fs(12)
                font.weight: Font.Bold
                opacity: (Math.floor(root.tl / 120) % 2 === 0) ? 1 : 0.35
            }
        }

        // ---- instruments -------------------------------------------------------------------------------
        Item {
            anchors.fill: parent
            opacity: root.hudA

            // depth ruler, scrolling past a fixed marker
            Item {
                id: ruler
                x: root.width * 0.055
                y: 0
                width: root.fs(90)
                height: root.height
                readonly property real step: 500
                readonly property real pxStep: root.height / 6.5
                readonly property real d0: root.depth - (root.height * 0.5 / pxStep) * step

                Rectangle { x: 0; width: Math.max(1, root.u * 1.5); height: parent.height; color: root.colA; opacity: 0.45 }

                Repeater {
                    model: 9
                    Item {
                        required property int index
                        readonly property real m: Math.ceil(ruler.d0 / ruler.step) * ruler.step + (index - 1) * ruler.step
                        y: (m - ruler.d0) / ruler.step * ruler.pxStep
                        visible: m >= 0 && m <= root.maxDepth
                        Rectangle { width: root.fs(16); height: Math.max(1, root.u * 1.5); color: root.colA; opacity: 0.8 }
                        Text {
                            x: root.fs(22)
                            y: -height / 2
                            text: root.grouped(parent.m) + " m"
                            color: root.colB
                            opacity: 0.8
                            font.family: root.fontFamily
                            font.pixelSize: root.fs(11)
                        }
                        // minor ticks between the majors
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                y: (index + 1) * ruler.pxStep / 5
                                width: root.fs(7)
                                height: Math.max(1, root.u)
                                color: root.colA
                                opacity: 0.4
                            }
                        }
                    }
                }

                // fixed marker at the current depth
                Rectangle {
                    y: root.height * 0.5 - root.fs(7)
                    x: -root.fs(4)
                    width: root.fs(24)
                    height: root.fs(14)
                    color: root.colHot
                    opacity: 0.9
                }
            }

            // main readout
            Column {
                anchors.right: parent.right
                anchors.rightMargin: root.width * 0.05
                y: root.height * 0.07
                spacing: root.fs(6)

                Text {
                    anchors.right: parent.right
                    text: root.str("gaugeDepth", "DEPTH")
                    color: root.colA
                    font.family: root.fontFamily
                    font.pixelSize: root.fs(11)
                }
                Text {
                    anchors.right: parent.right
                    text: root.grouped(root.depth) + " m"
                    color: root.dn > 0.9 ? root.colWarn : root.colText
                    font.family: root.fontFamily
                    font.pixelSize: root.fs(52)
                    font.weight: Font.Bold
                }
                Text {
                    anchors.right: parent.right
                    text: root.str("gaugePressure", "PRESSURE") + "  " + root.grouped(root.depth / 10 + 1) + " atm"
                    color: root.colB
                    font.family: root.fontFamily
                    font.pixelSize: root.fs(13)
                }
                Item {
                    anchors.right: parent.right
                    width: root.fs(240)
                    height: root.fs(26)
                    Text {
                        text: root.str("gaugeHull", "HULL STRESS")
                        color: root.colA
                        font.family: root.fontFamily
                        font.pixelSize: root.fs(11)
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
                        width: parent.width * Math.pow(root.dn, 1.3)
                        height: Math.max(2, root.u * 2)
                        color: root.dn > 0.75 ? root.colWarn : root.colA
                    }
                }
            }

            // dive log, newest line brightest
            Column {
                x: root.width * 0.2
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.height * 0.07
                spacing: root.fs(5)

                Repeater {
                    model: [[400, "b003"], [1000, "b004"], [1500, "b006"], [2100, "b007"], [2600, "b008"], [3100, "b009"], [3500, "b010"]]
                    Text {
                        required property var modelData
                        required property int index
                        readonly property bool newest: root.tl < ([1000, 1500, 2100, 2600, 3100, 3500, 99999][index])
                        text: "> " + root.typed(root.str(modelData[1], ""), modelData[0], modelData[0] + 420)
                        visible: root.tl >= modelData[0] && root.tl < ([4300, 4300, 4300, 4300, 4300, 4300, 4300][index])
                        color: newest ? root.colText : root.colA
                        opacity: newest ? 1 : 0.5
                        font.family: root.fontFamily
                        font.pixelSize: root.fs(13)
                    }
                }
            }
        }

        // the jaws
        Shape {
            anchors.fill: parent
            visible: root.tl > 4300
            layer.enabled: true
            layer.samples: 4
            ShapePath {
                fillColor: "#00070a"
                strokeColor: root.mixc(root.colA, root.colBg, 0.3, 0.7)
                strokeWidth: root.u * 1.5
                joinStyle: ShapePath.MiterJoin
                PathPolyline { path: root.jawPath(true) }
            }
            ShapePath {
                fillColor: "#00070a"
                strokeColor: root.mixc(root.colA, root.colBg, 0.3, 0.7)
                strokeWidth: root.u * 1.5
                joinStyle: ShapePath.MiterJoin
                PathPolyline { path: root.jawPath(false) }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#00070a"
            opacity: root.ph(4900, 5000)
        }

        // title, in the dark
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 - height - root.fs(14)
            text: root.str("b051", "ABYSSAL")
            color: root.colText
            font.family: root.fontFamily
            font.pixelSize: root.fs(58)
            font.weight: Font.Bold
            font.letterSpacing: root.fs(30) * (1 - root.outCubic(root.ph(5000, 5500))) + root.fs(10)
            opacity: root.ph(5050, 5350) * (1 - root.ph(5450, 5600))
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.5 + root.fs(8)
            text: root.typed(root.str("b066", "") + root.opUser + root.str("b068", ""), 5150, 5500)
            color: root.colB
            font.family: root.fontFamily
            font.pixelSize: root.fs(15)
            opacity: 1 - root.ph(5500, 5600)
        }
    }

    // exit: the waterline rises and uncovers the desktop
    Shape {
        anchors.fill: parent
        visible: root.tl >= root.tExit
        ShapePath {
            fillColor: "#00070a"
            strokeColor: root.mixc(root.colA, "#ffffff", 0.5, 0.9)
            strokeWidth: root.u * 2
            PathPolyline { path: root.waterline(root.height * 1.08 * (1 - root.outCubic(root.ph(root.tExit, 6350))) - root.height * 0.04) }
        }
    }
}
