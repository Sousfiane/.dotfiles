import Quickshell
import Quickshell.Io
import QtQuick

// The CPU's power and each thread's temperature, from the ryzen_smu module's table, for SysMon.
Scope {
    id: root

    property bool active: false            // a detail view shows

    // Its layout differs per CPU and is undocumented: these places are a Ryzen 7600X's (found by loading one
    // core after the other), so another table version, or no module, leaves both unknown
    readonly property bool known: version === 0x540104
    property int version: 0
    property real watts: -1               // the whole package
    property var threadTemps: []             // °C by thread; a core's threads share its sensor
    property var threadCores: []             // thread -> its core, counted from 0

    function read(data) {
        if (data.byteLength < (309 + 8) * 4)
            return;
        const view = new DataView(data);
        const at = i => view.getFloat32(i * 4, true);
        const temps = [];
        for (let i = 0; i < 8; i++)          // eight places, those of cores this CPU lacks draw nothing
            if (at(293 + i) > 0)
                temps.push(at(309 + i));
        watts = at(3);
        threadTemps = threadCores.map(c => temps[c] ?? -1);
    }

    function forget() {
        version = 0;
        watts = -1;
        threadTemps = [];
    }

    // looked for each time a detail view opens: the module can come or go
    FileView {
        path: root.active ? "/sys/kernel/ryzen_smu_drv/pm_table_version" : ""
        printErrors: false
        onLoaded: {
            const d = data();
            root.version = d.byteLength >= 4 ? new DataView(d).getUint32(0, true) : 0;
        }
        onLoadFailed: root.forget()
    }
    FileView {
        id: pmTable
        path: root.active && root.known ? "/sys/kernel/ryzen_smu_drv/pm_table" : ""
        printErrors: false
        onLoaded: root.read(data())
        onLoadFailed: root.forget()
    }
    FileView {
        path: root.active && root.known ? "/proc/cpuinfo" : ""
        onLoaded: {
            const ids = (text().match(/^core id\s*:\s*\d+/gm) ?? []).map(l => Number(l.split(":")[1]));
            const cores = [...new Set(ids)].sort((a, b) => a - b);
            root.threadCores = ids.map(i => cores.indexOf(i));
        }
    }

    function refresh() {
        if (known)
            pmTable.reload();
    }
}
