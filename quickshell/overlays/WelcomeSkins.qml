import QtQuick
import Quickshell
import "../services"

// picks the welcome overlay that matches the selected skin
Scope {
    id: root

    property var targetScreen: null
    readonly property bool active: hacker.active || space.active || abyss.active
    signal finished()
    signal skippedEarly()

    function startSequence() {
        const byName = { WelcomeBootOverlay: hacker, WelcomeBootOverlaySingularity: space, WelcomeBootOverlayAbyss: abyss };
        const pick = byName[Lingo.meta.bootOverlay] || hacker;
        pick.startSequence();
        for (const o of [hacker, space, abyss]) {
            if (o !== pick) o.active = false;
        }
    }

    function dismiss() {
        for (const o of [hacker, space, abyss]) o.dismiss();
    }

    WelcomeBootOverlay {
        id: hacker
        targetScreen: root.targetScreen
        onFinished: root.finished()
        onSkippedEarly: root.skippedEarly()
    }
    WelcomeBootOverlaySingularity {
        id: space
        targetScreen: root.targetScreen
        onFinished: root.finished()
        onSkippedEarly: root.skippedEarly()
    }
    WelcomeBootOverlayAbyss {
        id: abyss
        targetScreen: root.targetScreen
        onFinished: root.finished()
        onSkippedEarly: root.skippedEarly()
    }
}
