pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The GPU's figures for the hub's System tab, read while SysMon's are: an NVIDIA one's from nvidia-smi (one, in its own
// loop mode), else an AMD one's from the driver's files in /sys.
Singleton {
    id: root

    property bool present: false
    property real busy: -1
    property real temp: -1
    property real vramUsed: 0            // GiB
    property real vramTotal: 0
    // a processor's own graphics (a laptop's): its memory is the RAM, and its power the whole chip's
    property bool integrated: false
    property real chipWatts: -1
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

    // "nvidia", "amd <its folder> <its hwmon's>" (the one with the most memory) or "none", looked up once
    property string found: ""
    readonly property var amd: found.startsWith("amd ") ? found.split(" ") : null

    Process {
        running: root.active && root.found === ""
        command: ["sh", "-c", `
            [ -e /proc/driver/nvidia/version ] && { echo nvidia; exit; }
            most=0 best=none
            for d in /sys/class/drm/card*/device; do
                [ -r "$d/gpu_busy_percent" ] && [ -r "$d/mem_info_vram_total" ] || continue
                size=$(cat "$d/mem_info_vram_total")
                [ "$size" -gt "$most" ] && most=$size best="amd $d $(echo "$d"/hwmon/hwmon*)"
            done
            echo "$best"`]
        stdout: StdioCollector {
            onStreamFinished: root.found = text.trim() || "none"
        }
    }

    // ---------- AMD ----------

    // the file, how much one of its unit is worth, and what it sets. One a card doesn't have stays at -1
    readonly property var amdFiles: !amd ? [] : [
        [amd[1] + "/mem_info_vram_total", 1 / 1073741824, "amdVram"],
        [amd[1] + "/mem_info_gtt_total", 1 / 1073741824, "amdGtt"],
        [amd[1] + "/mem_info_vram_used", 1 / 1073741824, "amdVramUsed"],
        [amd[1] + "/mem_info_gtt_used", 1 / 1073741824, "amdGttUsed"],
        [amd[1] + "/mem_busy_percent", 1 / 100, "vramBusy"],
        [amd[1] + "/gpu_busy_percent", 1 / 100, "busy"],
        [amd[2] + "/temp1_input", 1 / 1000, "temp"],
        [amd[2] + "/freq1_input", 1 / 1e9, "ghz"],
        [amd[2] + "/power1_average", 1 / 1e6, "amdWatts"],
        [amd[2] + "/power1_input", 1 / 1e6, "amdWatts"],
        [amd[2] + "/power1_cap", 1 / 1e6, "maxWatts"],
        [amd[2] + "/pwm1", 1 / 255, "fan"]
    ]
    property real amdVram: 0
    property real amdGtt: 0
    property real amdVramUsed: 0
    property real amdGttUsed: 0
    property real amdWatts: -1

    Instantiator {
        id: amdReaders
        model: root.active ? root.amdFiles.length : 0

        delegate: FileView {
            required property int index
            readonly property var file: root.amdFiles[index] ?? ["", 1, ""]
            path: file[0]
            blockLoading: true
            printErrors: false

            function read() {
                reload();
                const v = parseInt(text());
                if (!isNaN(v))
                    root[file[2]] = v * file[1];
            }
        }
    }

    Connections {
        target: SysMon
        enabled: root.active && root.amd !== null
        function onTicksChanged() {
            if (amdReaders.count === 0)
                return;
            for (let i = 0; i < amdReaders.count; i++)
                amdReaders.objectAt(i)?.read();
            // a card has its own busy figure for its memory, a processor's graphics don't: they use the RAM for most of it
            root.integrated = root.vramBusy < 0;
            root.vramUsed = root.amdVramUsed + (root.integrated ? root.amdGttUsed : 0);
            root.vramTotal = root.amdVram + (root.integrated ? root.amdGtt : 0);
            root[root.integrated ? "chipWatts" : "watts"] = root.amdWatts;
            root.present = true;
            root.keep();
        }
    }

    // the graphs' next points
    function keep() {
        history = SysMon.pushed(history, busy);
        if (vramTotal > 0)
            vramHistory = SysMon.pushed(vramHistory, vramUsed / vramTotal);
    }

    // ---------- NVIDIA ----------

    Process {
        running: root.active && root.found === "nvidia"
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
                root.keep();
            }
        }
    }
}
