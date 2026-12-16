import QtQuick
import "../theme"

Rectangle {
    id: root

    property string iconName: ""
    property int iconSize: 15
    property color iconColor: active ? Theme.accentGreen : (hovered ? Theme.accentCyan : Theme.fg)
    property bool active: false
    property string text: ""
    property string tooltip: ""
    property int badgeCount: 0
    property color badgeColor: Theme.accentRed

    signal clicked()
    signal rightClicked()

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed

    implicitWidth: contentRow.implicitWidth + 14
    implicitHeight: 28
    radius: Theme.radiusSmall
    color: active ? Theme.cardBgActive : (hovered ? Theme.cardBgHover : Theme.cardBgDark)
    border.color: active ? Theme.borderActive : (hovered ? Theme.borderHover : Theme.border)
    border.width: 1

    scale: pressed ? 0.90 : (hovered ? 1.05 : 1.0)
    clip: false

    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
    Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 3.2 } }

    // hover underline that unfolds from the centre
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        height: 2
        width: root.hovered ? parent.width : 0
        color: root.active ? Theme.accentGreen : Theme.accentCyan
        z: 3
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    // click flash
    Rectangle {
        id: clickFlash
        anchors.fill: parent
        color: Theme.accentGreen
        opacity: 0
        z: 4
    }
    SequentialAnimation {
        id: clickFlashAnim
        NumberAnimation { target: clickFlash; property: "opacity"; from: 0.0; to: 0.38; duration: 40 }
        NumberAnimation { target: clickFlash; property: "opacity"; to: 0.0; duration: 260; easing.type: Easing.OutCubic }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6
        scale: root.hovered ? 1.10 : 1.0
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 3.0 } }

        SvgIcon {
            id: icon
            visible: root.iconName.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            size: root.iconSize
            color: root.iconColor
        }

        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text.length > 0
            text: root.text
            color: root.iconColor
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Bold
        }
    }

    Rectangle {
        id: badge
        visible: root.badgeCount > 0
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: -2
        width: Math.max(14, badgeText.contentWidth + 6)
        height: 14
        radius: 0
        color: root.badgeColor

        Text {
            id: badgeText
            anchors.centerIn: parent
            text: root.badgeCount > 99 ? "99+" : root.badgeCount.toString()
            color: Theme.fgInverse
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.weight: Font.Bold
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (Theme.fxEnabled) clickFlashAnim.restart();
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
            } else {
                root.clicked();
            }
        }
    }
}
