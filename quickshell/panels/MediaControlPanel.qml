import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "../theme"
import "../components"
import "../services"

GlassCard {
    animateEntrance: true
    id: root

    readonly property int playerCount: Mpris.players.values.length

    implicitWidth: 360
    implicitHeight: Math.max(120, mainCol.implicitHeight + 28)
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.borderHover
    radius: Theme.radiusCard

    function formatTime(secs) {
        if (!secs || secs < 0 || !isFinite(secs)) return "00:00";
        const total = Math.floor(secs);
        const mins = Math.floor(total / 60);
        const rem = total % 60;
        return (mins < 10 ? "0" : "") + mins + ":" + (rem < 10 ? "0" : "") + rem;
    }

    // keep position bindings live while the popup is open
    FrameAnimation {
        running: root.visible && root.playerCount > 0
        onTriggered: {
            const list = Mpris.players.values;
            for (let i = 0; i < list.length; i++) {
                if (list[i].playbackState === MprisPlaybackState.Playing) {
                    list[i].positionChanged();
                }
            }
        }
    }

    Column {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12

        // top header with close button
        Item {
            width: parent.width
            height: 24

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                SvgIcon {
                    name: "music"
                    size: 14
                    color: Theme.accentCyan
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.playerCount > 0
                        ? Lingo.s.mprisPre + root.playerCount + Lingo.s.mprisActive
                        : Lingo.s.mprisIdle
                    color: Theme.accentCyan
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                iconName: "window-close"
                iconSize: 12
                implicitWidth: 22
                implicitHeight: 22
                onClicked: PanelManager.close()
            }
        }

        // idle message when no players exist
        Text {
            visible: root.playerCount === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Lingo.s.noMedia
            color: Theme.fgMuted
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeSmall
        }

        // one complete control block per active mpris source
        Repeater {
            model: Mpris.players

            delegate: Column {
                id: playerCard
                required property MprisPlayer modelData
                required property int index

                readonly property bool isPlaying: modelData.playbackState === MprisPlaybackState.Playing
                readonly property real trackLen: modelData.length > 0 ? modelData.length : 0
                readonly property real progressRatio: trackLen > 0 ? Math.min(1.0, Math.max(0.0, modelData.position / trackLen)) : 0
                readonly property string titleStr: modelData.trackTitle || Lingo.s.unkTrack
                readonly property string artistStr: (modelData.trackArtist && modelData.trackArtist.length > 0) ? modelData.trackArtist : Lingo.s.unkArtist
                readonly property string albumStr: modelData.trackAlbum || ""

                width: mainCol.width
                spacing: 10

                // divider between stacked players
                Rectangle {
                    visible: playerCard.index > 0
                    width: parent.width
                    height: 1
                    color: Theme.border
                }

                // source badge
                Text {
                    text: Lingo.s.streamPre + (playerCard.modelData.identity ? playerCard.modelData.identity.toUpperCase() : Lingo.s.stream)
                    color: playerCard.isPlaying ? Theme.accentGreen : Theme.fgMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeTiny
                    font.weight: Font.Bold
                }

                // album art + scrolling metadata
                Row {
                    width: parent.width
                    height: 64
                    spacing: 14

                    Rectangle {
                        width: 64
                        height: 64
                        radius: Theme.radiusMedium
                        color: Theme.cardBgActive
                        border.color: playerCard.isPlaying ? Theme.accentGreen : Theme.border
                        border.width: 1
                        clip: true

                        Image {
                            id: albumArt
                            anchors.fill: parent
                            source: playerCard.modelData.trackArtUrl || ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }

                        SvgIcon {
                            anchors.centerIn: parent
                            name: "music"
                            size: 28
                            color: playerCard.isPlaying ? Theme.accentGreen : Theme.fgMuted
                            visible: albumArt.status !== Image.Ready
                        }
                    }

                    Column {
                        id: metaCol
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 78
                        spacing: 4

                        // scrolling track title
                        Item {
                            id: titleClip
                            width: metaCol.width
                            height: titlePrimary.implicitHeight
                            clip: true

                            readonly property real gap: 28
                            readonly property bool shouldScroll: titlePrimary.implicitWidth > titleClip.width && titleClip.width > 0
                            readonly property real travel: titlePrimary.implicitWidth + titleClip.gap

                            Row {
                                id: titleRow
                                spacing: titleClip.gap
                                x: 0

                                Text {
                                    id: titlePrimary
                                    text: playerCard.titleStr
                                    color: Theme.fg
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.Bold
                                }

                                Text {
                                    visible: titleClip.shouldScroll
                                    text: playerCard.titleStr
                                    color: Theme.fg
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.Bold
                                }

                                SequentialAnimation {
                                    id: titleAnim
                                    running: root.visible && titleClip.shouldScroll
                                    loops: Animation.Infinite

                                    PauseAnimation { duration: 1400 }
                                    NumberAnimation {
                                        target: titleRow
                                        property: "x"
                                        from: 0
                                        to: -titleClip.travel
                                        duration: Math.max(2000, titleClip.travel * 28)
                                    }
                                    PropertyAction {
                                        target: titleRow
                                        property: "x"
                                        value: 0
                                    }
                                }
                            }

                            Connections {
                                target: playerCard
                                function onTitleStrChanged() {
                                    titleRow.x = 0;
                                    if (titleClip.shouldScroll) titleAnim.restart();
                                }
                            }
                        }

                        // scrolling track artist
                        Item {
                            id: artistClip
                            width: metaCol.width
                            height: artistPrimary.implicitHeight
                            clip: true

                            readonly property real gap: 28
                            readonly property bool shouldScroll: artistPrimary.implicitWidth > artistClip.width && artistClip.width > 0
                            readonly property real travel: artistPrimary.implicitWidth + artistClip.gap

                            Row {
                                id: artistRow
                                spacing: artistClip.gap
                                x: 0

                                Text {
                                    id: artistPrimary
                                    text: playerCard.artistStr
                                    color: Theme.fgSubtle
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSmall
                                }

                                Text {
                                    visible: artistClip.shouldScroll
                                    text: playerCard.artistStr
                                    color: Theme.fgSubtle
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSmall
                                }

                                SequentialAnimation {
                                    id: artistAnim
                                    running: root.visible && artistClip.shouldScroll
                                    loops: Animation.Infinite

                                    PauseAnimation { duration: 1400 }
                                    NumberAnimation {
                                        target: artistRow
                                        property: "x"
                                        from: 0
                                        to: -artistClip.travel
                                        duration: Math.max(2000, artistClip.travel * 28)
                                    }
                                    PropertyAction {
                                        target: artistRow
                                        property: "x"
                                        value: 0
                                    }
                                }
                            }

                            Connections {
                                target: playerCard
                                function onArtistStrChanged() {
                                    artistRow.x = 0;
                                    if (artistClip.shouldScroll) artistAnim.restart();
                                }
                            }
                        }

                        // scrolling track album
                        Item {
                            id: albumClip
                            visible: playerCard.albumStr.length > 0
                            width: metaCol.width
                            height: albumPrimary.implicitHeight
                            clip: true

                            readonly property real gap: 28
                            readonly property bool shouldScroll: albumPrimary.implicitWidth > albumClip.width && albumClip.width > 0
                            readonly property real travel: albumPrimary.implicitWidth + albumClip.gap

                            Row {
                                id: albumRow
                                spacing: albumClip.gap
                                x: 0

                                Text {
                                    id: albumPrimary
                                    text: playerCard.albumStr
                                    color: Theme.fgMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeTiny
                                }

                                Text {
                                    visible: albumClip.shouldScroll
                                    text: playerCard.albumStr
                                    color: Theme.fgMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeTiny
                                }

                                SequentialAnimation {
                                    id: albumAnim
                                    running: root.visible && albumClip.shouldScroll
                                    loops: Animation.Infinite

                                    PauseAnimation { duration: 1400 }
                                    NumberAnimation {
                                        target: albumRow
                                        property: "x"
                                        from: 0
                                        to: -albumClip.travel
                                        duration: Math.max(2000, albumClip.travel * 28)
                                    }
                                    PropertyAction {
                                        target: albumRow
                                        property: "x"
                                        value: 0
                                    }
                                }
                            }

                            Connections {
                                target: playerCard
                                function onAlbumStrChanged() {
                                    albumRow.x = 0;
                                    if (albumClip.shouldScroll) albumAnim.restart();
                                }
                            }
                        }
                    }
                }

                // scrubber + timestamps
                Column {
                    width: parent.width
                    spacing: 4

                    CustomSlider {
                        width: parent.width
                        height: 14
                        trackHeight: 4
                        progressColor: playerCard.isPlaying ? Theme.accentGreen : Theme.accentCyan
                        value: playerCard.progressRatio
                        onMoved: val => {
                            if (playerCard.modelData.canSeek && playerCard.trackLen > 0) {
                                playerCard.modelData.position = val * playerCard.trackLen;
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 14
                        Text {
                            anchors.left: parent.left
                            text: root.formatTime(playerCard.modelData.position)
                            color: Theme.fgMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                        }
                        Text {
                            anchors.right: parent.right
                            text: root.formatTime(playerCard.trackLen)
                            color: Theme.fgMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeTiny
                        }
                    }
                }

                // transport controls
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 16

                    IconButton {
                        iconName: "previous"
                        iconSize: 16
                        implicitWidth: 36
                        implicitHeight: 36
                        enabled: playerCard.modelData.canGoPrevious
                        opacity: enabled ? 1.0 : 0.4
                        onClicked: playerCard.modelData.previous()
                    }

                    Rectangle {
                        width: 42
                        height: 42
                        radius: 0
                        color: playerCard.isPlaying ? Theme.accentGreen : Theme.cardBgActive
                        border.color: Theme.accentCyan
                        border.width: 1
                        scale: playBtnArea.pressed ? 0.93 : 1.0
                        Behavior on scale { NumberAnimation { duration: 80 } }

                        SvgIcon {
                            anchors.centerIn: parent
                            name: playerCard.isPlaying ? "pause" : "play"
                            size: 18
                            color: playerCard.isPlaying ? Theme.fgInverse : Theme.accentCyan
                        }

                        MouseArea {
                            id: playBtnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (playerCard.modelData.canTogglePlaying) {
                                    playerCard.modelData.togglePlaying();
                                }
                            }
                        }
                    }

                    IconButton {
                        iconName: "next"
                        iconSize: 16
                        implicitWidth: 36
                        implicitHeight: 36
                        enabled: playerCard.modelData.canGoNext
                        opacity: enabled ? 1.0 : 0.4
                        onClicked: playerCard.modelData.next()
                    }
                }
            }
        }
    }
}
