pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Reads ../lingo.json: every skin's text, motion and assets.
//   Lingo.s.<key>   text for the active skin
//   Lingo.fx.<key>  motion settings for the active skin
// Anything a skin leaves out falls back to "hacker".
Item {
    id: root
    visible: false

    FileView {
        id: file
        path: Qt.resolvedUrl("../lingo.json").toString().replace("file://", "")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    readonly property var skins: JSON.parse(file.text()).skins
    readonly property var ids: Object.keys(skins)
    readonly property var cur: skins[HudLayout.skin] || skins.hacker

    readonly property var s: Object.assign({}, skins.hacker.text, cur.text)
    readonly property var fx: Object.assign({}, skins.hacker.fx, cur.fx)
    readonly property var meta: Object.assign({}, skins.hacker.meta, cur.meta)

    // boot screen text: the overlay owner's lines, overridden by a skin that reuses that overlay
    function bootText(owner, overlay) {
        return Object.assign({}, skins[owner].boot, meta.bootOverlay === overlay ? cur.boot : {});
    }
}
