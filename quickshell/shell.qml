//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "theme"
import "services"
import "components"
import "bar"
import "panels"
import "toasts"
import "overlays"
import "background"

ShellRoot {
    id: root

    signal triggerWelcome()
    signal dismissWelcome()

    // ---- boot gate -------------------------------------------------------------------------------
    // The welcome sequence must own the screen BEFORE the top bar appears. Until the marker check
    // has answered and (on a fresh boot) the welcome has finished, Theme.bootGate stays set: the bar
    // window is hidden and the desktop HUD is powered down. Replays (SUPER+ALT+W) never re-arm it,
    // so windows don't jump when the bar's exclusive zone comes and goes.
    property bool bootGate: true
    property int welcomeActiveCount: 0
    property bool welcomeSeen: false

    Binding {
        target: Theme
        property: "bootGate"
        value: root.bootGate
    }

    function releaseGate() {
        root.bootGate = false;
    }

    onWelcomeActiveCountChanged: {
        if (root.welcomeActiveCount > 0) {
            root.welcomeSeen = true;
        } else if (root.welcomeSeen) {
            root.releaseGate();
        }
    }

    // safety net: a failed marker check or a screen unplugged mid-sequence must never leave the
    // shell without a bar
    Timer {
        interval: 12000
        running: root.bootGate
        repeat: false
        onTriggered: {
            root.welcomeActiveCount = 0;
            root.releaseGate();
            root.dismissWelcome();
        }
    }

    // single continuous soundtrack player for welcome sequence
    readonly property string welcomeSoundDir: {
        let s = Qt.resolvedUrl("sounds/").toString();
        if (s.startsWith("file://")) return s.slice(7);
        return Quickshell.env("HOME") + "/.config/quickshell/sounds/";
    }
    property bool _welcomeSoundPlaying: false

    Process {
        id: bootAudioProc
        command: ["pw-play", root.welcomeSoundDir + (HudLayout.skin === "space" ? "singularity_boot.wav"
            : (HudLayout.skin === "abyss" ? "abyss_boot.wav" : "boot_master.wav"))]
        onExited: root._welcomeSoundPlaying = false
    }

    Process {
        id: dismissAudioProc
        command: ["pw-play", root.welcomeSoundDir + "boot_dismiss.wav"]
    }

    function startWelcomeAudio() {
        if (!HudLayout.welcomeSound) return;
        bootAudioProc.running = false;
        dismissAudioProc.running = false;
        root._welcomeSoundPlaying = true;
        bootAudioProc.running = true;
    }

    function stopWelcomeAudio(playDismiss) {
        if (bootAudioProc.running) {
            bootAudioProc.running = false;
            if (playDismiss && HudLayout.welcomeSound && root._welcomeSoundPlaying) {
                dismissAudioProc.running = false;
                dismissAudioProc.running = true;
            }
        }
        root._welcomeSoundPlaying = false;
    }

    // ensure single notification daemon
    Process {
        command: ["bash", "-c", "killall -q dunst mako fnott swaync xfce4-notifyd || true"]
        running: true
    }

    // run hollywood boot welcome once per reboot using runtime tmpfs marker
    Process {
        id: bootMarkerProc
        command: ["bash", "-c", "marker=\"${XDG_RUNTIME_DIR:-/tmp}/cyberdeck_welcomed\"; if [ ! -f \"$marker\" ]; then touch \"$marker\"; echo PLAY; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "PLAY") {
                    bootDelayTimer.restart();
                } else {
                    root.releaseGate();
                }
            }
        }
    }

    onTriggerWelcome: root.startWelcomeAudio()
    onDismissWelcome: root.stopWelcomeAudio(true)

    Timer {
        id: bootDelayTimer
        interval: 250
        repeat: false
        onTriggered: root.triggerWelcome()
    }

    // ipc handler for panels
    IpcHandler {
        target: "panel"

        function toggle(name: string) {
            PanelManager.toggle(name);
        }

        function open(name: string) {
            PanelManager.open(name);
        }

        function close() {
            PanelManager.close();
        }
    }

    // ipc handler for wallpaper updates
    IpcHandler {
        target: "wallpaper"

        function reload() {
            WallpaperService.reload();
            Theme.reloadColors();
        }
    }

    // ipc handler for hollywood boot welcome replay
    IpcHandler {
        target: "welcome"

        function replay() {
            root.triggerWelcome();
        }

        function dismiss() {
            root.dismissWelcome();
        }
    }

    // ipc handler for the desktop HUD layout (SUPER+LMB drag is wired in hyprland.lua)
    //   quickshell ipc call hud grab 1|0   begin / end dragging the card under the pointer
    //   quickshell ipc call hud reset      put every card back to its default position
    IpcHandler {
        target: "hud"

        function grab(down: int) {
            if (down !== 0) {
                HudLayout.beginGrab();
            } else {
                HudLayout.endGrab();
            }
        }

        function reset() {
            HudLayout.reset();
        }
    }

    // ipc handler for shared fx engine
    IpcHandler {
        target: "fx"

        function toggle() {
            Theme.fxEnabled = !Theme.fxEnabled;
        }

        function continuous() {
            Theme.fxContinuous = !Theme.fxContinuous;
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            Background {
                targetScreen: screenScope.modelData
            }

            PanelWindow {
                id: barWindow
                screen: screenScope.modelData

                anchors {
                    top: true
                    left: true
                    right: true
                }

                margins {
                    top: Theme.barMarginTop
                    left: Theme.barMarginSide
                    right: Theme.barMarginSide
                }

                implicitHeight: Theme.barHeight
                color: "transparent"
                exclusionMode: HyprlandService.isFullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
                exclusiveZone: HyprlandService.isFullscreen ? 0 : (Theme.barHeight + Theme.barMarginTop)
                visible: !HyprlandService.isFullscreen && !Theme.bootGate
                WlrLayershell.namespace: "quickshell-bar"

                TopBar {
                    anchors.fill: parent
                }
            }

            ControlPanels {
                targetScreen: screenScope.modelData
            }

            NotificationToasts {
                targetScreen: screenScope.modelData
            }

            Overlays {
                targetScreen: screenScope.modelData
            }

            WelcomeSkins {
                id: welcomeOverlay
                targetScreen: screenScope.modelData
                onFinished: root.stopWelcomeAudio(false)
                onSkippedEarly: root.stopWelcomeAudio(true)
            }

            Connections {
                target: welcomeOverlay
                function onActiveChanged() {
                    root.welcomeActiveCount += welcomeOverlay.active ? 1 : -1;
                }
            }

            Connections {
                target: root
                function onTriggerWelcome() {
                    welcomeOverlay.startSequence();
                }
                function onDismissWelcome() {
                    if (welcomeOverlay.active) {
                        welcomeOverlay.dismiss();
                    }
                }
            }
        }
    }
}
