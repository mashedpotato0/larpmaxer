import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    readonly property bool hasMedia: MediaService.hasPlayer
    readonly property bool isPlaying: MediaService.isPlaying
    readonly property string labelText: {
        if (!hasMedia) return "AUD_IDLE";
        let text = MediaService.trackTitle;
        if (MediaService.trackArtist.length > 0) {
            text += " // " + MediaService.trackArtist;
        }
        return text;
    }

    // the bar passes the free space between its clusters, so the pill shrinks instead of disappearing
    property real maxPillWidth: 168

    implicitWidth: Math.min(root.maxPillWidth, Math.max(96, contentRow.implicitWidth + 14))
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : (isPlaying ? Theme.cardBgActive : Theme.cardBg)
    border.color: (PanelManager.currentPanel === "media") ? Theme.accentCyan : (isPlaying ? Theme.accentGreen : (mouseArea.containsMouse ? Theme.borderHover : Theme.border))
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "music"
            size: 12
            color: isPlaying ? Theme.accentGreen : Theme.fgMuted
        }

        Text {
            id: txt
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(20, Math.min(106, contentWidth, root.maxPillWidth - 56))
            elide: Text.ElideRight
            text: root.labelText
            color: isPlaying ? Theme.fg : Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: isPlaying ? Font.Bold : Font.Normal
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: 0
            color: playMouse.containsMouse ? Theme.cardBgActive : Theme.cardBgDark
            border.color: isPlaying ? Theme.accentCyan : Theme.border
            border.width: 1

            SvgIcon {
                anchors.centerIn: parent
                name: isPlaying ? "pause" : "play"
                size: 10
                color: Theme.accentCyan
            }

            MouseArea {
                id: playMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: MediaService.playPause()
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        z: -1
        onClicked: PanelManager.toggle("media")
    }
}
