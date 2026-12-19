pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Item {
    id: root

    // defaults detected on this system
    readonly property string terminalCmd: "kitty"
    readonly property string browserCmd: "brave"
    readonly property string fileManagerCmd: "thunar"
    readonly property string launcherCmd: "bash ~/.config/hypr/scripts/toggle_applauncher.sh"
    readonly property string lockCmd: "bash ~/.config/hypr/scripts/lock.sh"

    readonly property string telemetryScriptPath: {
        let u = Qt.resolvedUrl("hud_telemetry.py").toString();
        if (u.startsWith("file://")) return u.slice(7);
        return Quickshell.env("HOME") + "/.config/quickshell/services/hud_telemetry.py";
    }

    // battery info from sysfs
    property int batteryPercentage: 100
    property string batteryStatus: "Full"
    property bool isPluggedIn: false
    property bool isCharging: batteryStatus === "Charging" || (isPluggedIn && batteryStatus !== "Discharging")
    property bool hasBattery: true

    // live kernel telemetry (populated by persistent hud_telemetry.py daemon)
    property int cpuUsage: 0
    property int ramPercent: 0
    property real ramUsedGb: 0.0
    property real ramTotalGb: 0.0
    property int cpuTemp: 0
    property real netRxRate: 0.0
    property real netTxRate: 0.0
    property int uptimeSeconds: 0

    // dual gpu performance (igpu sysfs + persistent NVML dgpu)
    property int gpuIgpuUsage: 0
    property int gpuIgpuVramUsedMb: 0
    property int gpuIgpuVramTotalMb: 0
    property int gpuIgpuTemp: 0
    property int gpuDgpuUsage: 0
    property int gpuDgpuVramUsedMb: 0
    property int gpuDgpuVramTotalMb: 0
    property int gpuDgpuTemp: 0
    property bool gpuDgpuActive: false
    property string gpuDgpuName: "RTX 5060"
    readonly property int gpuUsage: Math.max(gpuIgpuUsage, gpuDgpuActive ? gpuDgpuUsage : 0)
    readonly property int gpuTemp: Math.max(gpuIgpuTemp, gpuDgpuActive ? gpuDgpuTemp : 0)

    // process queue & execution logs
    property string loadAvg1m: "0.00"
    property int runQueueCount: 0
    property int totalTaskCount: 0
    property var procLogs: []

    readonly property string netRxText: formatRate(netRxRate)
    readonly property string netTxText: formatRate(netTxRate)

    readonly property string uptimeLabel: {
        let s = uptimeSeconds;
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let sec = s % 60;
        return String(h).padStart(2, '0') + ":" + String(m).padStart(2, '0') + ":" + String(sec).padStart(2, '0');
    }

    function formatRate(bytesPerSec) {
        if (bytesPerSec < 1024) return Math.round(bytesPerSec) + "B";
        if (bytesPerSec < 1024 * 1024) return Math.round(bytesPerSec / 1024) + "K";
        return (bytesPerSec / (1024 * 1024)).toFixed(1) + "M";
    }

    readonly property string batteryIcon: {
        if (isCharging) return "battery-charging";
        if (batteryPercentage <= 10) return "battery-alert";
        if (batteryPercentage <= 20) return "battery-20";
        if (batteryPercentage <= 35) return "battery-30";
        if (batteryPercentage <= 55) return "battery-50";
        if (batteryPercentage <= 70) return "battery-60";
        if (batteryPercentage <= 85) return "battery-80";
        if (batteryPercentage <= 95) return "battery-90";
        return "battery-full";
    }

    FileView {
        id: batCapacityFile
        path: "/sys/class/power_supply/BAT0/capacity"
    }

    FileView {
        id: batStatusFile
        path: "/sys/class/power_supply/BAT0/status"
    }

    FileView {
        id: acOnlineFile
        path: "/sys/class/power_supply/ACAD/online"
    }

    // network status (driven by zero-spawn sysfs + NetworkService active connection)
    property string networkType: "ethernet"
    property string networkName: "Wired connection 1"
    property bool networkConnected: true

    readonly property string networkIcon: {
        if (!networkConnected) return "wifi-off";
        if (networkType === "wifi") return "wifi";
        return "ethernet";
    }

    // fired once per telemetry line (~1 Hz): MetricsHistory records exactly these samples
    signal telemetryTick()

    function _applyTelemetryLine(line) {
        if (!line || line.length === 0) return;
        try {
            const d = JSON.parse(line);
            if (d.cpu !== undefined) root.cpuUsage = d.cpu;
            if (d.rx !== undefined) root.netRxRate = d.rx;
            if (d.tx !== undefined) root.netTxRate = d.tx;
            if (d.net_up !== undefined) root.networkConnected = !!d.net_up;
            if (d.net_type !== undefined) root.networkType = d.net_type;
            if (d.igpu_usage !== undefined) root.gpuIgpuUsage = d.igpu_usage;
            if (d.igpu_vram_used !== undefined) root.gpuIgpuVramUsedMb = d.igpu_vram_used;
            if (d.igpu_vram_total !== undefined) root.gpuIgpuVramTotalMb = d.igpu_vram_total;
            if (d.igpu_temp !== undefined) root.gpuIgpuTemp = d.igpu_temp;
            if (d.dgpu_active !== undefined) root.gpuDgpuActive = !!d.dgpu_active;
            if (d.dgpu_name !== undefined) root.gpuDgpuName = d.dgpu_name;
            if (d.dgpu_usage !== undefined) root.gpuDgpuUsage = d.dgpu_usage;
            if (d.dgpu_vram_used !== undefined) root.gpuDgpuVramUsedMb = d.dgpu_vram_used;
            if (d.dgpu_vram_total !== undefined) root.gpuDgpuVramTotalMb = d.dgpu_vram_total;
            if (d.dgpu_temp !== undefined) root.gpuDgpuTemp = d.dgpu_temp;

            // slow-tier fields (staggered every 4s inside collector)
            if (d.ram_pct !== undefined) root.ramPercent = d.ram_pct;
            if (d.ram_used !== undefined) root.ramUsedGb = d.ram_used;
            if (d.ram_total !== undefined) root.ramTotalGb = d.ram_total;
            if (d.cpu_temp !== undefined) root.cpuTemp = d.cpu_temp;
            if (d.uptime !== undefined) root.uptimeSeconds = d.uptime;
            if (d.load1m !== undefined) root.loadAvg1m = d.load1m;
            if (d.runq !== undefined) root.runQueueCount = d.runq;
            if (d.tasks !== undefined) root.totalTaskCount = d.tasks;
            if (d.procs !== undefined) root.procLogs = d.procs;
            root.telemetryTick();
        } catch (e) {}
    }

    Timer {
        id: telemetryRestartTimer
        interval: 3000
        repeat: false
        onTriggered: telemetryDaemon.running = true
    }

    Process {
        id: telemetryDaemon
        running: true
        command: ["python3", root.telemetryScriptPath]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root._applyTelemetryLine(data)
        }
        onExited: telemetryRestartTimer.restart()
    }

    // brightness
    property real brightness: 1.0
    property int maxBrightness: 65535

    readonly property string brightnessIcon: {
        let pct = Math.round(brightness * 100);
        if (pct <= 33) return "brightness-low";
        if (pct <= 66) return "brightness-medium";
        return "brightness-high";
    }

    FileView {
        id: brightFile
        path: "/sys/class/backlight/amdgpu_bl2/brightness"
        watchChanges: true
        onLoaded: updateBrightness()
        onFileChanged: {
            brightFile.reload();
            updateBrightness();
        }

        function updateBrightness() {
            let txt = brightFile.text();
            if (txt) {
                let cur = parseInt(txt.trim());
                if (!isNaN(cur) && root.maxBrightness > 0) {
                    root.brightness = Math.max(0.01, Math.min(1.0, cur / root.maxBrightness));
                }
            }
        }
    }

    FileView {
        id: maxBrightFile
        path: "/sys/class/backlight/amdgpu_bl2/max_brightness"
        onLoaded: {
            let txt = maxBrightFile.text();
            if (txt) {
                let mx = parseInt(txt.trim());
                if (!isNaN(mx) && mx > 0) root.maxBrightness = mx;
            }
        }
    }

    Process {
        id: brightProc
    }

    function setBrightness(ratio) {
        let clamped = Math.max(0.05, Math.min(1.0, ratio));
        root.brightness = clamped;
        let val = Math.round(clamped * 100);
        brightProc.exec(["sh", "-c", "command -v brightnessctl >/dev/null 2>&1 && brightnessctl set " + val + "% || true"]);
    }

    function increaseBrightness(step) {
        let s = step !== undefined ? step : 0.05;
        setBrightness(root.brightness + s);
    }

    function decreaseBrightness(step) {
        let s = step !== undefined ? step : 0.05;
        setBrightness(root.brightness - s);
    }

    // launch helpers
    function launchTerminal(cmd) {
        if (cmd && cmd !== "") {
            Quickshell.execDetached([terminalCmd, "--title", cmd, "-e", cmd]);
        } else {
            Quickshell.execDetached([terminalCmd]);
        }
    }

    function launchBrowser() {
        Hyprland.dispatch('hl.dsp.exec_cmd("' + browserCmd + '")');
    }

    function launchFileManager() {
        Hyprland.dispatch('hl.dsp.exec_cmd("' + fileManagerCmd + '")');
    }

    function launchMenu() {
        Hyprland.dispatch('hl.dsp.exec_cmd("' + launcherCmd + '")');
    }

    function lockSession() {
        Hyprland.dispatch('hl.dsp.exec_cmd("' + lockCmd + '")');
    }

    function suspend() {
        sysProc.exec(["systemctl", "suspend"]);
    }

    function reboot() {
        sysProc.exec(["systemctl", "reboot"]);
    }

    function poweroff() {
        sysProc.exec(["systemctl", "poweroff"]);
    }

    // idle sleep timeout
    property int sleepTimerMinutes: SettingsService.sleepTimerDefault
    property bool sleepTimerActive: sleepTimerMinutes > 0

    Timer {
        id: idleUpdateTimer
        interval: 200
        repeat: false
        onTriggered: {
            Quickshell.execDetached([
                "bash",
                Quickshell.env("HOME") + "/.config/hypr/scripts/update_idle.sh",
                root.sleepTimerMinutes.toString()
            ]);
        }
    }

    Connections {
        target: SettingsService
        function onSleepTimerDefaultChanged() {
            if (root.sleepTimerMinutes !== SettingsService.sleepTimerDefault) {
                root.sleepTimerMinutes = SettingsService.sleepTimerDefault;
                idleUpdateTimer.restart();
            }
        }
    }

    readonly property string sleepTimerLabel: {
        if (!sleepTimerActive) return "Off";
        return sleepTimerMinutes >= 60 ? (sleepTimerMinutes / 60 + "h") : (sleepTimerMinutes + "m");
    }

    function setSleepTimer(minutes) {
        root.sleepTimerMinutes = minutes;
        SettingsService.set("sleep_timer_default", minutes);
        idleUpdateTimer.restart();
    }

    function cycleSleepTimer() {
        let steps = [0, 5, 10, 15, 30, 45, 60];
        let idx = steps.indexOf(root.sleepTimerMinutes);
        let nextIdx = (idx + 1) % steps.length;
        setSleepTimer(steps[nextIdx]);
    }

    Process {
        id: sysProc
    }

    Timer {
        id: pollTimer
        interval: 8000
        running: true
        repeat: true
        onTriggered: root.updateBatteryAndBright()
    }

    function updateBatteryAndBright() {
        try {
            batCapacityFile.reload();
            batStatusFile.reload();
            acOnlineFile.reload();

            let capStr = batCapacityFile.text().trim();
            if (capStr.length > 0) {
                root.batteryPercentage = parseInt(capStr) || 100;
                root.hasBattery = true;
            }
            let statStr = batStatusFile.text().trim();
            if (statStr.length > 0) {
                root.batteryStatus = statStr;
            }
            let acStr = acOnlineFile.text().trim();
            if (acStr.length > 0) {
                root.isPluggedIn = acStr === "1";
            }
        } catch (e) {
            root.hasBattery = false;
        }

        try {
            let maxStr = maxBrightFile.text().trim();
            if (maxStr.length > 0) {
                root.maxBrightness = parseInt(maxStr) || 65535;
            }
            let brStr = brightFile.text().trim();
            if (brStr.length > 0 && root.maxBrightness > 0) {
                root.brightness = (parseInt(brStr) || root.maxBrightness) / root.maxBrightness;
            }
        } catch (e) {}
    }

    Component.onCompleted: {
        updateBatteryAndBright();
        if (SettingsService.sleepTimerDefault >= 0) {
            Quickshell.execDetached([
                "bash",
                Quickshell.env("HOME") + "/.config/hypr/scripts/update_idle.sh",
                SettingsService.sleepTimerDefault.toString()
            ]);
        }
    }
}
