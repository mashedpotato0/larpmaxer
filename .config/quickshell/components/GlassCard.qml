import QtQuick
import QtQuick.Window
import "../theme"

Rectangle {
    id: root

    property bool active: false
    property bool hoverable: false
    property bool hovered: hoverable && mouseArea.containsMouse
    property color activeBorderColor: Theme.accentGreen
    property color defaultBorderColor: Theme.border
    property color activeBgColor: Theme.cardBgActive
    property color hoverBgColor: Theme.cardBgHover
    property color defaultBgColor: Theme.cardBg
    property int padding: 0
    property color reticleColor: active ? activeBorderColor : Theme.accentCyan

    // ---- cyberdeck fx ------------------------------------------------------------
    // animateEntrance: CRT power-on flicker + overshoot pop + boot wipe + border flash + reticle snap.
    //                  Replays every time the window this card lives in is shown (panels, OSDs),
    //                  and on creation (toasts).
    // shimmer:         comets running along the top/bottom edges and a faint scan beam.
    property bool animateEntrance: false
    property bool shimmer: animateEntrance
    property real entranceSlideX: 0
    property real entranceSlideY: -14

    property real reticleLen: 7
    property real flash: 0
    property real wipe: 1

    color: active ? activeBgColor : (hovered ? hoverBgColor : defaultBgColor)
    border.color: active ? activeBorderColor : (hovered ? Theme.borderHover : defaultBorderColor)
    border.width: 1
    radius: Theme.radiusMedium

    transformOrigin: Item.Top
    transform: Translate { id: slide; x: 0; y: 0 }

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }
    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    // whatever happens to the entrance animation (interrupted, window hidden mid-way, ...),
    // the card always ends fully visible and in place
    function settle() {
        root.opacity = 1.0;
        root.scale = 1.0;
        slide.x = 0;
        slide.y = 0;
        root.reticleLen = 7;
        root.flash = 0;
        root.wipe = 1;
    }

    function playEntrance() {
        if (!root.animateEntrance || !Theme.fxEnabled) return;
        failsafe.restart();
        entranceAnim.restart();
    }

    Timer {
        id: failsafe
        interval: 900
        repeat: false
        onTriggered: {
            entranceAnim.stop();
            root.settle();
        }
    }

    Component.onCompleted: root.playEntrance()
    onVisibleChanged: if (root.visible) root.playEntrance()

    // panels live in PanelWindows that are hidden/shown rather than created/destroyed
    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true
        function onVisibleChanged() {
            if (root.Window.window && root.Window.window.visible) root.playEntrance();
        }
    }

    ParallelAnimation {
        id: entranceAnim
        onStopped: root.settle()

        // CRT power-on flicker
        SequentialAnimation {
            NumberAnimation { target: root; property: "opacity"; from: 0.0; to: 0.95; duration: 45 }
            NumberAnimation { target: root; property: "opacity"; to: 0.30; duration: 45 }
            NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: 100 }
        }
        // overshoot pop + slide-in
        NumberAnimation { target: root; property: "scale"; from: 0.90; to: 1.0; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
        NumberAnimation { target: slide; property: "x"; from: root.entranceSlideX; to: 0; duration: 300; easing.type: Easing.OutCubic }
        NumberAnimation { target: slide; property: "y"; from: root.entranceSlideY; to: 0; duration: 300; easing.type: Easing.OutCubic }
        // reticles snap in from wide, border flashes, boot line wipes down
        NumberAnimation { target: root; property: "reticleLen"; from: 24; to: 7; duration: 460; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "flash"; from: 1.0; to: 0.0; duration: 420; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "wipe"; from: 0.0; to: 1.0; duration: 380; easing.type: Easing.OutCubic }
    }

    // corner reticle brackets
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: root.reticleLen; height: 1; color: root.reticleColor; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 1; height: root.reticleLen; color: root.reticleColor; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: root.reticleLen; height: 1; color: root.reticleColor; z: 5 }
    Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 1; height: root.reticleLen; color: root.reticleColor; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: root.reticleLen; height: 1; color: root.reticleColor; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; height: root.reticleLen; color: root.reticleColor; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: root.reticleLen; height: 1; color: root.reticleColor; z: 5 }
    Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; height: root.reticleLen; color: root.reticleColor; z: 5 }

    // entrance border flash
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: Theme.accentCyan
        border.width: 1
        radius: root.radius
        opacity: root.flash
        visible: root.flash > 0.01
        z: 6
    }

    // hover glow ring
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: Theme.accentGreen
        border.width: 1
        radius: root.radius
        opacity: root.hovered ? 0.45 : 0.0
        z: 6
        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
    }

    // boot wipe line with a trailing glow
    Item {
        anchors.fill: parent
        clip: true
        enabled: false
        visible: root.wipe < 1.0
        z: 7

        Rectangle {
            id: wipeTrail
            width: parent.width
            height: 26
            y: root.wipe * (parent.height + 26) - 26
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.28) }
            }
        }
        Rectangle {
            width: parent.width
            height: 2
            y: wipeTrail.y + wipeTrail.height - 1
            color: Theme.accentCyan
        }
    }

    // always-on shimmer for panels
    EdgeSweep {
        visible: root.shimmer && Theme.fxRunning
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentCyan
        sweepWidth: 110
        speed: 1
        z: 6
    }
    EdgeSweep {
        visible: root.shimmer && Theme.fxRunning
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        sweepColor: Theme.accentGreen
        sweepWidth: 110
        speed: 1
        offset: 0.5
        reverse: true
        z: 6
    }
    ScanBeam {
        visible: root.shimmer && Theme.fxRunning
        beamColor: Theme.accentGreen
        beamHeight: 40
        peak: 0.035
        speed: 1
        offset: 0.25
        z: 4
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.hoverable
        hoverEnabled: root.hoverable
        acceptedButtons: Qt.NoButton
    }
}
