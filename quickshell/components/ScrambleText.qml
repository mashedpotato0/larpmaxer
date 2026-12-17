import QtQuick
import "../theme"
import "../services"

// Text that "decrypts" into place whenever `target` changes: random glyphs resolve left to right.
// Use it exactly like Text, but bind `target` instead of `text`.
Text {
    id: root

    property string target: ""
    property int stepMs: Lingo.fx.stepMs
    property int steps: 12                       // ticks to fully resolve, regardless of length
    readonly property string glyphs: Lingo.fx.glyphs

    property int _revealed: 0
    property int _stride: 1

    function _scrambled(n) {
        // n = how many characters are resolved; the skin decides where they appear from
        const len = root.target.length, mode = Lingo.fx.reveal;
        let out = "";
        for (let i = 0; i < len; i++) {
            const c = root.target.charAt(i);
            const done = mode === "rtl" ? i >= len - n
                : mode === "center" ? Math.abs(i - (len - 1) / 2) < n / 2
                : i < n;
            out += (done || c === " ") ? c : root.glyphs.charAt(Math.floor(Math.random() * root.glyphs.length));
        }
        return out;
    }

    onTargetChanged: {
        if (!Theme.fxEnabled || root.target.length === 0) {
            tick.stop();
            root.text = root.target;
            return;
        }
        root._revealed = 0;
        root._stride = Math.max(1, Math.ceil(root.target.length / root.steps));
        root.text = root._scrambled(0);
        tick.restart();
    }

    Component.onCompleted: root.text = root.target

    Timer {
        id: tick
        interval: root.stepMs
        repeat: true
        onTriggered: {
            root._revealed += root._stride;
            if (root._revealed >= root.target.length) {
                root.text = root.target;
                tick.stop();
            } else {
                root.text = root._scrambled(root._revealed);
            }
        }
    }
}
