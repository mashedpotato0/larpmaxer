pragma Singleton
import QtQuick

// Rolling history of the live system metrics for the desktop graphs.
//
// One entry per telemetry line from hud_telemetry.py (~1 Hz), stored exactly as reported:
// no easing, no resampling. CPU and network are fast-tier readings and move every sample;
// RAM and temperature are slow-tier (the collector refreshes them every ~4 s) so they hold
// their value between refreshes and show up as honest plateaus rather than invented curves.
Item {
    id: root
    visible: false

    readonly property int capacity: 180         // 180 samples x 1 s = 3 min (graphs zoom 30 s .. 3 min)

    property var cpu: []
    property var ram: []
    property var temp: []
    property var rx: []
    property var tx: []
    property var igpu: []
    property var dgpu: []

    function _push(arr, v) {
        const n = arr.length >= root.capacity ? arr.slice(arr.length - root.capacity + 1) : arr.slice();
        n.push(v);
        return n;
    }

    function sample() {
        root.cpu = root._push(root.cpu, SystemInfoService.cpuUsage);
        root.ram = root._push(root.ram, SystemInfoService.ramPercent);
        root.temp = root._push(root.temp, SystemInfoService.cpuTemp);
        root.rx = root._push(root.rx, SystemInfoService.netRxRate);
        root.tx = root._push(root.tx, SystemInfoService.netTxRate);
        root.igpu = root._push(root.igpu, SystemInfoService.gpuIgpuUsage);
        root.dgpu = root._push(root.dgpu, SystemInfoService.gpuDgpuActive ? SystemInfoService.gpuDgpuUsage : 0);
    }

    Connections {
        target: SystemInfoService
        function onTelemetryTick() { root.sample(); }
    }
}
