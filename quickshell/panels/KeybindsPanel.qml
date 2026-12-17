import QtQuick
import QtCore
import Quickshell.Io
import "../theme"
import "../components"
import "../services"
import "../services/KeybindParser.js" as Parser

GlassCard {
    id: root

    implicitWidth: 1140
    implicitHeight: grid.implicitHeight + 108
    padding: 12
    defaultBgColor: Theme.cardBgDark
    defaultBorderColor: Theme.accentGreen

    property var binds: []
    readonly property var shown: {
        const q = search.text.trim().toLowerCase();
        return root.binds.filter(b => (b.category + " " + b.keys.join(" + ") + " " + b.label).toLowerCase().indexOf(q) >= 0);
    }

    readonly property int columnCount: Math.max(1, Math.min(3, Math.floor((width - 24) / 340)))

    function reset() {
        search.text = "";
        list.contentY = 0;
        search.forceActiveFocus();
    }

    FileView {
        id: conf
        path: StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.config/hypr/hyprland.lua"
        watchChanges: true
        onLoaded: root.binds = Parser.parse(conf.text())
        onFileChanged: conf.reload()
    }

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Item {
            width: parent.width
            height: 24

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "// KEYBINDS"
                color: Theme.accentGreen
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Bold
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

        Rectangle {
            width: parent.width
            height: 30
            color: "transparent"
            border.width: 1
            border.color: Theme.border

            TextInput {
                id: search
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: Theme.accentCyan
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeMedium
                onTextChanged: list.contentY = 0
                Keys.onEscapePressed: PanelManager.close()
                Keys.onUpPressed: list.contentY = Math.max(0, list.contentY - 60)
                Keys.onDownPressed: list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, list.contentY + 60))

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "type to search…"
                    color: Theme.accentCyan
                    opacity: 0.45
                    font: search.font
                }
            }
        }

        // every bind at once; only scrolls if the screen is too short
        Flickable {
            id: list
            width: parent.width
            height: parent.height - 84
            clip: true
            contentHeight: grid.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: grid
                spacing: 20

                Repeater {
                    model: Parser.columns(root.shown, root.columnCount)

                    Column {
                        id: col
                        required property var modelData
                        width: (list.width - grid.spacing * (root.columnCount - 1)) / root.columnCount

                        Repeater {
                            model: col.modelData

                            Column {
                                id: group
                                required property var modelData
                                width: col.width

                                Text {
                                    height: 24
                                    verticalAlignment: Text.AlignVCenter
                                    text: group.modelData.name.toUpperCase()
                                    color: Theme.accentCyan
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeTiny
                                    font.weight: Font.Bold
                                }

                                Repeater {
                                    model: group.modelData.rows

                                    Item {
                                        id: row
                                        required property var modelData
                                        width: group.width
                                        height: 23

                                        Row {
                                            id: caps
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 4

                                            Repeater {
                                                model: row.modelData.keys

                                                Rectangle {
                                                    required property string modelData
                                                    width: cap.implicitWidth + 10
                                                    height: 19
                                                    color: "transparent"
                                                    border.width: 1
                                                    border.color: Theme.accentGreen

                                                    Text {
                                                        id: cap
                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        color: Theme.accentGreen
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Theme.fontSizeTiny
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - caps.width - 8
                                            horizontalAlignment: Text.AlignRight
                                            elide: Text.ElideRight
                                            text: row.modelData.label
                                            color: Theme.accentCyan
                                            font.family: Theme.fontMono
                                            font.pixelSize: Theme.fontSizeTiny
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
