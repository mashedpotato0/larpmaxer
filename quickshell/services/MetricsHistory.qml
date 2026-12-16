pragma Singleton
import QtQuick

// Rolling history of the live system metrics for the desktop graphs.
// Samples SystemInfoService twice a second. SystemInfoService itself only refreshes every ~2 s,
// so each sample eases toward the latest reading instead of repeating it: the graphs read as
// continuous curves rather than 2-second stair steps. Every value shown is a real reading.
Item {
    id: root
    visible: false

    readonly property int capacity: 360         // 360 samples x 0.5 s = 3 min (graphs zoom 22 s .. 3 min)

    property var cpu: []
    property var ram: []
    property var temp: []
    property var rx: []
    property var tx: []
    property var igpu: []
    property var dgpu: []

    property real _cpu: 0
    property real _ram: 0
    property real _temp: 0
    property real _rx: 0
    property real _tx: 0
    property real _igpu: 0
    property real _dgpu: 0
    property bool _primed: false

    function _push(arr, v) {
        const n = arr.slice();
        n.push(v);
        while (n.length > root.capacity) n.shift();
        return n;
    }

    function sample() {
        const k = 0.42;
        const dgpuTarget = SystemInfoService.gpuDgpuActive ? SystemInfoService.gpuDgpuUsage : 0;
        if (!root._primed) {
            root._cpu = SystemInfoService.cpuUsage;
            root._ram = SystemInfoService.ramPercent;
            root._temp = SystemInfoService.cpuTemp;
            root._rx = SystemInfoService.netRxRate;
            root._tx = SystemInfoService.netTxRate;
            root._igpu = SystemInfoService.gpuIgpuUsage;
            root._dgpu = dgpuTarget;
            root._primed = true;
        } else {
            root._cpu += (SystemInfoService.cpuUsage - root._cpu) * k;
            root._ram += (SystemInfoService.ramPercent - root._ram) * k;
            root._temp += (SystemInfoService.cpuTemp - root._temp) * k;
            root._rx += (SystemInfoService.netRxRate - root._rx) * k;
            root._tx += (SystemInfoService.netTxRate - root._tx) * k;
            root._igpu += (SystemInfoService.gpuIgpuUsage - root._igpu) * k;
            root._dgpu += (dgpuTarget - root._dgpu) * k;
        }
        root.cpu = root._push(root.cpu, root._cpu);
        root.ram = root._push(root.ram, root._ram);
        root.temp = root._push(root.temp, root._temp);
        root.rx = root._push(root.rx, root._rx);
        root.tx = root._push(root.tx, root._tx);
        root.igpu = root._push(root.igpu, root._igpu);
        root.dgpu = root._push(root.dgpu, root._dgpu);
    }

    Timer {
        interval: 500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }
}
