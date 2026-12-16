import QtQuick
import "../theme"

// tactical slider bar
Item {
    id: root

    property real value: 0.0
    property color trackColor: Theme.border
    property color progressColor: Theme.accentGreen
    property int trackHeight: 6
    property bool interactive: true
    readonly property bool pressed: mouseArea.pressed

    property real currentValue: value

    onValueChanged: {
        if (!mouseArea.pressed) {
            currentValue = value;
        }
    }

    signal moved(real val)

    implicitWidth: 160
    implicitHeight: 24

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.trackHeight
        radius: 0
        color: Theme.cardBgDark
        border.color: root.trackColor
        border.width: 1

        Rectangle {
            id: progress
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(0, Math.min(track.width, track.width * Math.max(0.0, Math.min(1.0, root.currentValue))))
            radius: 0
            color: root.progressColor
        }

        Rectangle {
            id: thumb
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(track.width - width, (track.width * Math.max(0.0, Math.min(1.0, root.currentValue))) - (width / 2)))
            width: 8
            height: 14
            radius: 0
            color: Theme.bg
            border.color: root.progressColor
            border.width: 2
            visible: root.interactive && (mouseArea.containsMouse || mouseArea.pressed)

            scale: mouseArea.pressed ? 1.15 : 1.0
            Behavior on scale { NumberAnimation { duration: 80 } }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function updateFromMouse(mouseX) {
            let newVal = Math.max(0.0, Math.min(1.0, mouseX / track.width));
            root.currentValue = newVal;
            root.moved(newVal);
        }

        onPressed: mouse => updateFromMouse(mouse.x)
        onPositionChanged: mouse => {
            if (pressed) {
                updateFromMouse(mouse.x);
            }
        }
        onReleased: mouse => updateFromMouse(mouse.x)
    }
}
