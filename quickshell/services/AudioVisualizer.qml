pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Live audio spectrum for the desktop visualizer card.
//
// REAL data: runs `cava` (raw ascii output) and parses the bars. "Audio is playing" is detected from
// the signal energy itself, so it works for anything that makes sound (browser, games, video players),
// not only MPRIS players. The card appears while there is energy and hides ~2.5 s after silence.
//
// FALLBACK: if `cava` is not installed and an MPRIS player is playing, a synthetic spectrum is shown and
// the card is labelled SIM. Install `cava` for the real thing.
Item {
    id: root
    visible: false

    property var bars: []           // 0..1 per band, already gain-adjusted
    property var peaks: []          // slowly falling peak-hold caps
    property real level: 0          // mean level 0..1
    property real bass: 0           // mean of the lowest bands 0..1
    property real gain: 1.0         // user sensitivity, changed from the card (wheel)

    property bool cavaAvailable: true
    property bool hasSignal: false  // real energy detected within the last 2.5 s
    readonly property bool simulated: !root.cavaAvailable && MediaService.isPlaying
    readonly property bool active: root.hasSignal || root.simulated
    readonly property string source: root.simulated ? "SIM" : (root.cavaAvailable ? "LIVE" : "NO CAVA")

    function _publish(raw) {
        const n = raw.length;
        const out = new Array(n);
        const pk = root.peaks.length === n ? root.peaks.slice() : new Array(n).fill(0);
        let sum = 0;
        let lowSum = 0;
        const low = Math.min(6, n);
        for (let i = 0; i < n; i++) {
            const v = Math.max(0, Math.min(1, raw[i] * root.gain));
            out[i] = v;
            pk[i] = Math.max(v, pk[i] - 0.03);
            sum += v;
            if (i < low) lowSum += v;
        }
        root.bars = out;
        root.peaks = pk;
        root.level = n > 0 ? sum / n : 0;
        root.bass = low > 0 ? lowSum / low : 0;
    }

    function _parse(line) {
        const parts = line.split(";");
        const raw = [];
        let energy = 0;
        for (let i = 0; i < parts.length; i++) {
            if (parts[i] === "") continue;
            const v = parseInt(parts[i], 10) / 1000.0;
            if (isNaN(v)) continue;
            raw.push(v);
            energy += v;
        }
        if (raw.length === 0) return;
        if (energy / raw.length > 0.012) {
            root.hasSignal = true;
            holdTimer.restart();
        }
        root._publish(raw);
    }

    Timer {
        id: holdTimer
        interval: 2500
        repeat: false
        onTriggered: root.hasSignal = false
    }

    // when audio stops, let the bars fall to zero instead of freezing mid-air
    Timer {
        interval: 33
        repeat: true
        running: !root.active && root.level > 0.001
        onTriggered: {
            const z = [];
            for (let i = 0; i < root.bars.length; i++) z.push(root.bars[i] * 0.82);
            root._publish(z);
        }
    }

    // synthetic spectrum, only while cava is missing and an MPRIS player is playing
    Timer {
        interval: 33
        repeat: true
        running: root.simulated
        onTriggered: {
            const t = Date.now() / 1000.0;
            const raw = [];
            const beat = Math.pow(Math.max(0, Math.sin(t * 7.4)), 6);
            for (let i = 0; i < 48; i++) {
                const tilt = Math.exp(-i / 26.0);
                const body = 0.35 + 0.65 * Math.abs(Math.sin(t * (1.1 + i * 0.09) + i * 0.7));
                raw.push(Math.min(1, tilt * body * (0.55 + 0.45 * beat)));
            }
            root._publish(raw);
        }
    }

    Timer {
        id: restartTimer
        interval: 3000
        repeat: false
        onTriggered: cava.running = true
    }

    Process {
        id: cava
        running: true

        command: ["sh", "-c", [
            "command -v cava >/dev/null 2>&1 || exit 127",
            "cfg=\"${XDG_RUNTIME_DIR:-/tmp}/qs-cava.conf\"",
            "cat > \"$cfg\" <<'EOF'",
            "[general]",
            "bars = 48",
            "framerate = 30",
            "sleep_timer = 3",
            "[output]",
            "method = raw",
            "raw_target = /dev/stdout",
            "data_format = ascii",
            "ascii_max_range = 1000",
            "bar_delimiter = 59",
            "frame_delimiter = 10",
            "EOF",
            "exec cava -p \"$cfg\""
        ].join("\n")]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root._parse(data)
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 127) {
                root.cavaAvailable = false;
            } else {
                restartTimer.restart();
            }
        }
    }
}
