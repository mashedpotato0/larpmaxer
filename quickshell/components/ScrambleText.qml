import QtQuick
import "../theme"

// Text that "decrypts" into place whenever `target` changes: random glyphs resolve left to right.
// Use it exactly like Text, but bind `target` instead of `text`.
Text {
    id: root

    property string target: ""
    property int stepMs: 28
    property int steps: 12                       // ticks to fully resolve, regardless of length
    readonly property string glyphs: "01ABCDEF23456789#$%&*<>/|+=-"

    property int _revealed: 0
    property int _stride: 1

    function _scrambled(n) {
        let out = root.target.substring(0, n);
        for (let i = n; i < root.target.length; i++) {
            let c = root.target.charAt(i);
            out += (c === " ") ? " " : root.glyphs.charAt(Math.floor(Math.random() * root.glyphs.length));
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
