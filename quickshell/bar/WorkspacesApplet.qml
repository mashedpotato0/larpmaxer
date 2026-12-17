import QtQuick
import "../theme"
import "../services"
import "../components"

Row {
    id: root
    spacing: 3

    readonly property var workspaceIds: {
        let ids = [1, 2, 3, 4, 5];
        let openWins = HyprlandService.openWindows || [];
        for (let i = 0; i < openWins.length; i++) {
            let wsId = parseInt(openWins[i].workspace);
            if (wsId && wsId > 5 && ids.indexOf(wsId) === -1) {
                ids.push(wsId);
            }
        }
        let activeWs = HyprlandService.activeWorkspaces || [];
        for (let j = 0; j < activeWs.length; j++) {
            let wsId = activeWs[j].id;
            if (wsId && wsId > 5 && ids.indexOf(wsId) === -1) {
                ids.push(wsId);
            }
        }
        ids.sort((a, b) => a - b);
        return ids;
    }

    Repeater {
        model: root.workspaceIds

        Rectangle {
            id: wsPill

            readonly property int wsId: modelData
            readonly property bool isFocused: {
                let fw = HyprlandService.focusedWorkspace;
                if (fw) {
                    return (fw.id === wsId || parseInt(fw.name) === wsId);
                }
                return wsId === 1;
            }
            readonly property bool hasWindows: {
                let ws = (HyprlandService.activeWorkspaces || []).find(w => w.id === wsId);
                return (ws && ws.windows > 0) ? true : false;
            }
            readonly property bool isUrgent: {
                let ws = (HyprlandService.activeWorkspaces || []).find(w => w.id === wsId);
                return (ws && ws.urgent) ? true : false;
            }
            readonly property string addrLabel: "0x" + wsId.toString(16).toUpperCase().padStart(2, '0')

            // urgent workspaces strobe on the shared fx clock
            readonly property bool strobe: isUrgent && (Math.floor(Theme.frame / 7) % 2 === 0)

            implicitWidth: isFocused ? 74 : (hasWindows ? 42 : 34)
            implicitHeight: 26
            radius: Theme.radiusSmall
            clip: true
            transformOrigin: Item.Center

            color: isUrgent ? (strobe ? Theme.accentRed : Theme.cardBgDark) : (isFocused ? Theme.accentGreen : (mouseArea.containsMouse ? Theme.cardBgHover : (hasWindows ? Theme.cardBg : Theme.cardBgDark)))
            border.color: isUrgent ? Theme.accentRed : (isFocused ? Theme.accentCyan : (hasWindows ? Theme.borderHover : Theme.border))
            border.width: 1

            Behavior on implicitWidth { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

            // pop + chromatic flash whenever this node takes focus
            onIsFocusedChanged: if (isFocused && Theme.fxEnabled) focusPop.restart()

            SequentialAnimation {
                id: focusPop
                NumberAnimation { target: wsPill; property: "scale"; to: 1.20; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: wsPill; property: "scale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 3.0 }
            }

            // hover lift for inactive nodes
            scale: (mouseArea.containsMouse && !isFocused) ? 1.10 : 1.0
            Behavior on scale { enabled: !focusPop.running; NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 3.0 } }

            // glint travelling across the focused pill
            Rectangle {
                visible: isFocused && Theme.fxRunning
                width: 16
                height: parent.height
                x: -width + (((Theme.phase * 2) % 1.0)) * (parent.width + width)
                rotation: 0
                opacity: 0.35
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#ffffff" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Text {
                id: label
                anchors.centerIn: parent
                text: isFocused ? (Lingo.s.node + wsId.toString().padStart(2, '0')) : (hasWindows ? (addrLabel + "*") : addrLabel)
                color: isFocused ? Theme.fgInverse : (isUrgent ? Theme.fgInverse : (hasWindows ? Theme.accentGreen : Theme.fgMuted))
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeTiny
                font.weight: isFocused ? Font.Bold : (hasWindows ? Font.DemiBold : Font.Normal)
            }

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: isFocused ? parent.width : 0
                height: 2
                color: Theme.accentCyan
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: HyprlandService.focusWorkspace(wsId)
            }
        }
    }
}
