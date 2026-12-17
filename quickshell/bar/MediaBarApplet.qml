import QtQuick
import Quickshell.Services.Mpris
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    property var recentPlayers: []
    property real preferredLabelWidth: 72
    property real maxPillWidth: 260

    function syncRecency() {
        const current = [];
        const raw = Mpris.players.values;
        for (let i = 0; i < raw.length; i++) current.push(raw[i]);

        const next = [];
        for (let i = 0; i < recentPlayers.length; i++) {
            if (current.indexOf(recentPlayers[i]) !== -1) {
                next.push(recentPlayers[i]);
            }
        }
        for (let i = 0; i < current.length; i++) {
            if (next.indexOf(current[i]) === -1) {
                next.unshift(current[i]);
            }
        }
        recentPlayers = next;
    }

    function bumpPlayer(p) {
        const idx = recentPlayers.indexOf(p);
        if (idx > 0) {
            const copy = recentPlayers.slice();
            copy.splice(idx, 1);
            copy.unshift(p);
            recentPlayers = copy;
        }
    }

    readonly property var visiblePlayers: recentPlayers.slice(0, 3)
    readonly property int extraCount: Math.max(0, recentPlayers.length - 3)
    readonly property int shownCount: visiblePlayers.length
    readonly property bool hasMedia: shownCount > 0
    readonly property bool anyPlaying: {
        for (let i = 0; i < recentPlayers.length; i++) {
            if (recentPlayers[i].playbackState === MprisPlaybackState.Playing) return true;
        }
        return false;
    }

    // reserve space for outer padding, music icon, buttons, separators, and +N badge
    readonly property real reservedWidth: 34 + (shownCount * 24) + (Math.max(0, shownCount - 1) * 16) + (extraCount > 0 ? 22 : 0)
    readonly property real slotLabelWidth: shownCount > 0
        ? Math.max(28, Math.min(root.preferredLabelWidth, (root.maxPillWidth - root.reservedWidth) / shownCount))
        : root.preferredLabelWidth

    Component.onCompleted: syncRecency()

    Connections {
        target: Mpris.players
        function onValuesChanged() { root.syncRecency(); }
    }

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onPlaybackStateChanged() {
                if (modelData.playbackState === MprisPlaybackState.Playing) {
                    root.bumpPlayer(modelData);
                }
            }
        }
    }

    implicitWidth: Math.min(root.maxPillWidth, Math.max(72, contentRow.implicitWidth + 14))
    implicitHeight: 26
    clip: true
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : (anyPlaying ? Theme.cardBgActive : Theme.cardBg)
    border.color: (PanelManager.currentPanel === "media") ? Theme.accentCyan : (anyPlaying ? Theme.accentGreen : (mouseArea.containsMouse ? Theme.borderHover : Theme.border))
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "music"
            size: 12
            color: root.anyPlaying ? Theme.accentGreen : Theme.fgMuted
        }

        Text {
            visible: !root.hasMedia
            anchors.verticalCenter: parent.verticalCenter
            text: Lingo.s.audIdle
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
        }

        Repeater {
            model: root.visiblePlayers

            delegate: Row {
                id: sourceItem
                required property MprisPlayer modelData
                required property int index

                readonly property bool isPlaying: modelData.playbackState === MprisPlaybackState.Playing
                readonly property string labelText: {
                    let title = modelData.trackTitle || modelData.identity || Lingo.s.media;
                    if (modelData.trackArtist && modelData.trackArtist.length > 0) {
                        title += " // " + modelData.trackArtist;
                    }
                    return title;
                }

                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    visible: sourceItem.index > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+"
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                Item {
                    id: marqueeClip
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.slotLabelWidth
                    height: 16
                    clip: true

                    readonly property real gap: 20
                    readonly property bool shouldScroll: marqueePrimary.implicitWidth > marqueeClip.width && marqueeClip.width > 0
                    readonly property real travel: marqueePrimary.implicitWidth + marqueeClip.gap

                    Row {
                        id: marqueeTrack
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: marqueeClip.gap
                        x: 0

                        Text {
                            id: marqueePrimary
                            text: sourceItem.labelText
                            color: sourceItem.isPlaying ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                            font.weight: sourceItem.isPlaying ? Font.Bold : Font.Normal
                        }

                        Text {
                            visible: marqueeClip.shouldScroll
                            text: sourceItem.labelText
                            color: sourceItem.isPlaying ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                            font.weight: sourceItem.isPlaying ? Font.Bold : Font.Normal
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
                                duration: Math.max(2000, marqueeClip.travel * 30)
                            }
                            PropertyAction {
                                target: marqueeTrack
                                property: "x"
                                value: 0
                            }
                        }
                    }

                    Connections {
                        target: sourceItem
                        function onLabelTextChanged() {
                            marqueeTrack.x = 0;
                            if (marqueeClip.shouldScroll) marqueeAnim.restart();
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    radius: 0
                    color: playMouse.containsMouse ? Theme.cardBgActive : Theme.cardBgDark
                    border.color: sourceItem.isPlaying ? Theme.accentCyan : Theme.border
                    border.width: 1

                    SvgIcon {
                        anchors.centerIn: parent
                        name: sourceItem.isPlaying ? "pause" : "play"
                        size: 10
                        color: Theme.accentCyan
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (sourceItem.modelData.canTogglePlaying) {
                                sourceItem.modelData.togglePlaying();
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: root.extraCount > 0
            anchors.verticalCenter: parent.verticalCenter
            text: "+" + root.extraCount
            color: Theme.accentCyan
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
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
