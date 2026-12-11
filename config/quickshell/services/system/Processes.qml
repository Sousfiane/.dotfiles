pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Every process, those using the GPU, each list in the order asked (busiest first unless told), and ending one: for the hub's System tab
// (modules/hub/system/ProcessList.qml). Read by scripts/procs.py (from /proc) and scripts/gpuprocs.py (from the
// NVIDIA driver), each only while a view uses it: use(gpu) when it appears, release(gpu) when it goes.
Singleton {
    id: root

    property int users: 0
    property int gpuUsers: 0
    readonly property int interval: 1500

    function use(gpu) {
        if (gpu)
            gpuUsers++;
        else
            users++;
    }
    function release(gpu) {
        if (gpu)
            gpuUsers = Math.max(0, gpuUsers - 1);
        else
            users = Math.max(0, users - 1);
        held = false;
    }

    // { pid, name, user, cpu (0..1 of the whole CPU), rss (bytes) }, in the order of `sort`. A ListModel updated in
    // place, so a view scrolled down stays where it is and its rows are reused, not rebuilt
    property alias processes: procModel
    // { pid, name, type ("G" graphics, "C" compute, "C+G"), gpu, enc, dec (0..1 of the GPU, its video
    // encoder and decoder), vram (bytes), cpu, rss }, in the order of `gpuSort`
    property alias gpuProcesses: gpuModel
    property bool read: false
    property bool gpuRead: false
    // while held (the pointer on the list), the rows keep their order: only their figures change, gone
    // ones leave and new ones come last, so a row doesn't slide away just as it is clicked
    property bool held: false

    ListModel {
        id: procModel
    }
    ListModel {
        id: gpuModel
    }

    // ---------- the order: a column's key and whether highest first, for each list ----------

    // text columns start a-z, the figures highest first; busiest first (the scripts' order) until told
    readonly property var textKeys: ["name", "user", "type"]
    property var sort: ({
            key: "cpu",
            desc: true
        })
    property var gpuSort: ({
            key: "gpu",
            desc: true
        })
    // the last frame as read, to order again at once when the order changes
    property var last: []
    property var gpuLast: []

    // order a list by `key`: the column it was at, the same way; another, its own way first
    function setSort(gpu, key, desc) {
        const cur = gpu ? gpuSort : sort;
        const s = {
            key: key,
            desc: desc ?? (cur.key === key ? !cur.desc : !textKeys.includes(key))
        };
        if (gpu) {
            gpuSort = s;
            apply(gpuModel, sorted(gpuLast, s, true), true);
        } else {
            sort = s;
            apply(procModel, sorted(last, s, false), true);
        }
    }

    // the scripts' order breaks ties (the busier first)
    function sorted(list, s, gpu) {
        if (s.key === (gpu ? "gpu" : "cpu") && s.desc)
            return list;
        const text = textKeys.includes(s.key);
        const dir = s.desc ? -1 : 1;
        return list.map((p, i) => [p, i]).sort((a, b) => {
            const x = a[0][s.key] ?? (text ? "" : 0), y = b[0][s.key] ?? (text ? "" : 0);
            const c = text ? String(x).localeCompare(String(y), undefined, {
                sensitivity: "base"
            }) : x - y;
            return c !== 0 ? dir * c : a[1] - b[1];
        }).map(e => e[0]);
    }

    function apply(model, list, reorder) {
        if (held && model.count && !reorder) {
            const byPid = {};
            for (const p of list)
                byPid[p.pid] = p;
            for (let i = model.count - 1; i >= 0; i--) {
                const pid = model.get(i).pid;
                if (byPid[pid]) {
                    model.set(i, byPid[pid]);
                    delete byPid[pid];
                } else {
                    model.remove(i);
                }
            }
            for (const p of list)
                if (byPid[p.pid])
                    model.append(p);
        } else {
            for (let i = 0; i < list.length; i++) {
                if (i < model.count)
                    model.set(i, list[i]);
                else
                    model.append(list[i]);
            }
            if (model.count > list.length)
                model.remove(list.length, model.count - list.length);
        }
    }

    // ---------- ending a process: TERM asks it to quit, KILL (force) ends it at once ----------

    property string killMessage: ""
    property bool killFailed: false

    function kill(pid, name, force) {
        if (killer.running)
            return;
        killer.name = name;
        killer.what = (force ? "Killed " : "Asked to quit: ") + name + " (" + pid + ")";
        killer.force = force;
        killer.pid = pid;
        killer.command = ["kill", "-s", force ? "KILL" : "TERM", String(pid)];
        killer.running = true;
    }

    Process {
        id: killer

        property string name
        property string what
        property bool force
        property int pid

        stderr: StdioCollector {
            id: killErr
        }
        onExited: code => {
            root.killFailed = code !== 0;
            root.killMessage = code === 0 ? what : "Couldn't end " + name + ": " + (killErr.text.trim().split(": ").pop() || "kill failed");
            killMessageTimer.restart();
            // a killed process is gone: off the lists now rather than at the next frame
            if (code === 0 && force) {
                root.last = root.last.filter(p => p.pid !== pid);
                root.gpuLast = root.gpuLast.filter(p => p.pid !== pid);
                for (const model of [procModel, gpuModel])
                    for (let i = 0; i < model.count; i++)
                        if (model.get(i).pid === pid) {
                            model.remove(i);
                            break;
                        }
            }
        }
    }
    Timer {
        id: killMessageTimer
        interval: 4000
        onTriggered: root.killMessage = ""
    }

    // the lists: one JSON line per frame
    function parse(line) {
        try {
            return JSON.parse(line).procs;
        } catch (e) {
            console.warn("Processes: bad output:", e);
            return null;
        }
    }

    Process {
        running: root.users > 0
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/procs.py", String(root.interval / 1000)]
        stdout: SplitParser {
            onRead: line => {
                const list = root.parse(line);
                if (!list)
                    return;
                root.last = list;
                root.apply(procModel, root.sorted(list, root.sort, false));
                root.read = true;
            }
        }
    }

    Process {
        running: root.gpuUsers > 0
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/gpuprocs.py", String(root.interval / 1000)]
        stdout: SplitParser {
            onRead: line => {
                const list = root.parse(line);
                if (!list)
                    return;
                root.gpuLast = list;
                root.apply(gpuModel, root.sorted(list, root.gpuSort, true));
                root.gpuRead = true;
            }
        }
    }
}
