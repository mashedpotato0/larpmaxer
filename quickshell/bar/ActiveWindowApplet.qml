import QtQuick
import "../theme"
import "../components"
import "../services"

Rectangle {
    id: root

    readonly property string title: HyprlandService.activeWindowTitle || Lingo.s.idleShell
    readonly property string winClass: HyprlandService.activeWindowClass.toLowerCase()

    readonly property string procTag: {
        if (winClass.indexOf("kitty") !== -1 || winClass.indexOf("term") !== -1) return Lingo.s.tagTty;
        if (winClass.indexOf("brave") !== -1 || winClass.indexOf("browser") !== -1) return Lingo.s.tagWeb;
        if (winClass.indexOf("thunar") !== -1 || winClass.indexOf("nautilus") !== -1) return Lingo.s.tagFs;
        if (winClass.indexOf("kate") !== -1 || winClass.indexOf("code") !== -1) return Lingo.s.tagDev;
        if (winClass.length > 0) return Lingo.s.tagPid;
        return Lingo.s.tagSys;
    }

    readonly property string iconName: {
        if (winClass.indexOf("kitty") !== -1 || winClass.indexOf("term") !== -1) return "terminal";
        if (winClass.indexOf("brave") !== -1 || winClass.indexOf("browser") !== -1) return "globe";
        if (winClass.indexOf("thunar") !== -1 || winClass.indexOf("nautilus") !== -1) return "folder";
        if (winClass.indexOf("kate") !== -1 || winClass.indexOf("code") !== -1) return "code";
        return "window";
    }

    implicitWidth: Math.min(138, Math.max(80, contentRow.implicitWidth + 14))
    implicitHeight: 26
    radius: Theme.radiusSmall
    color: mouseArea.containsMouse ? Theme.cardBgHover : Theme.cardBg
    border.color: (PanelManager.currentPanel === "windows") ? Theme.borderActive : (mouseArea.containsMouse ? Theme.borderHover : Theme.border)
    border.width: 1

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: contentRow
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            size: 13
            color: Theme.accentCyan
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.procTag
            color: Theme.accentGreen
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Bold
        }

        ScrambleText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(20, root.width - 64)
            elide: Text.ElideRight
            target: root.title
            color: Theme.fg
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSizeTiny
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PanelManager.toggle("windows")
    }
}
