pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The GPU's figures for the hub's System tab (NVIDIA: one nvidia-smi in its own loop mode), read while SysMon's are.
Singleton {
    id: root

    property bool present: false
    property real busy: -1
    property real temp: -1
    property real vramUsed: 0            // GiB
    property real vramTotal: 0
    property real watts: -1           // -1 (as the rest below): this card doesn't say
    property real maxWatts: -1
    property real ghz: -1
    property real fan: -1             // 0..1
    property real encoder: -1
    property real decoder: -1
    property real vramBusy: -1           // how much of the time the VRAM was read or written
    property var history: []
    property var vramHistory: []

    // empty every time the figures start being read again, as SysMon's
    readonly property bool active: SysMon.active
    onActiveChanged: if (active) {
        history = [];
        vramHistory = [];
    }

    Process {
        running: root.active
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,power.limit,clocks.gr,fan.speed,utilization.encoder,utilization.decoder,utilization.memory", "--format=csv,noheader,nounits", "-lms", String(SysMon.interval)]
        stdout: SplitParser {
            onRead: line => {
                const f = line.split(",").map(s => Number(s.trim()));
                if (isNaN(f[0]))
                    return;
                root.present = true;
                root.busy = f[0] / 100;
                root.temp = f[1];
                root.vramUsed = f[2] / 1024;
                root.vramTotal = f[3] / 1024;
                const known = (v, per) => isNaN(v) ? -1 : v / per;
                root.watts = known(f[4], 1);
                root.maxWatts = known(f[5], 1);
                root.ghz = known(f[6], 1000);
                root.fan = known(f[7], 100);
                root.encoder = known(f[8], 100);
                root.decoder = known(f[9], 100);
                root.vramBusy = known(f[10], 100);
                root.history = SysMon.pushed(root.history, root.busy);
                if (root.vramTotal > 0)
                    root.vramHistory = SysMon.pushed(root.vramHistory, root.vramUsed / root.vramTotal);
            }
        }
    }
}
