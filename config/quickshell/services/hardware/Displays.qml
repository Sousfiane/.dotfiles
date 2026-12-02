pragma Singleton
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.services.shell
import qs.services.util

// The displays panel's data: every connected screen as Hyprland has it, on or off, left to right, and how they're
// set up. No screen is named in the config: this is where each is set up. Hyprland's side
// (config/hypr/actions/displays.lua) applies and keeps it, and puts a change on trial back by itself. Read when the
// panel opens and when a screen changes while it is open: nothing runs otherwise.
Singleton {
    id: root

    readonly property bool open: Panels.isShown("displays")      // its panel, or the hub's page

    // [{ output, name, title, port, on, width, height, rate, scale, transform, vrr, vrrCapable, modes, changed }]
    //   output   what Hyprland's rules name it by
    //   modes    [{ size: "1920x1080", rates: ["165.00", ...] }], the largest first
    //   changed  its mode, scale, rotation, VRR or power aren't the screen's own
    // In their order left to right: as the file has them, then the others by port (as displays.lua places them).
    property var list: []
    // the main one's output (the cursor starts there, X11 apps have it as their primary screen)
    property string main: ""
    readonly property int onCount: list.filter(s => s.on).length

    onOpenChanged: if (open)
        refresh()
    // made as the panel first opens
    Component.onCompleted: if (open)
        refresh()

    // ---------- reading ----------

    function refresh() {
        saved.reload();
        reader.running = false;
        reader.running = true;
        mainReader.running = false;
        mainReader.running = true;
    }

    // a mode set takes a moment, and one change brings several events
    Timer {
        id: refreshSoon
        interval: 450
        onTriggered: if (root.open)
            root.refresh()
    }

    Process {
        id: reader
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Process {
        id: mainReader
        command: ["hyprctl", "getoption", "cursor:default_monitor", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.main = JSON.parse(text).str;
                } catch (e) {}          // killed for a newer read
            }
        }
    }

    // the changes kept, by output (written by displays.lua, one screen a line)
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.local/state/hypr/displays"
        blockLoading: true
        printErrors: false
    }

    function parse(text) {
        let raw;
        try {
            raw = JSON.parse(text);
        } catch (e) {
            return;             // killed for a newer read
        }
        const kept = {}, order = [];
        for (const line of saved.text().split("\n")) {
            const [output, ...fields] = line.split("\t");
            if (output && !(output in kept)) {
                order.push(output);
                kept[output] = Object.assign({}, ...fields.map(f => f.split("=")).map(([k, v]) => ({
                            [k]: v
                        })));
            }
        }
        const place = s => {
            const i = order.indexOf(s.output);
            return i < 0 ? order.length : i;
        };
        const settings = ["mode", "scale", "transform", "vrr", "disabled"];
        list = raw.filter(m => m.name !== "FALLBACK").map(m => {
            // two of the same without a serial: told apart by their port
            const alone = m.description !== "" && raw.filter(o => o.description.startsWith(m.description)).length === 1;
            const output = alone ? "desc:" + m.description : m.name;
            return {
                output: output,
                name: m.name,
                title: m.model || m.description || m.name,
                on: !m.disabled,
                width: m.width,
                height: m.height,
                rate: m.refreshRate,
                scale: m.scale,
                transform: m.transform,
                vrr: Number(kept[output]?.vrr ?? 0),
                vrrCapable: m.hardwareDetails?.vrrCapable ?? false,
                modes: modesOf(m),
                changed: settings.some(k => k in (kept[output] ?? {}))
            };
        }).sort((a, b) => place(a) - place(b) || (a.name < b.name ? -1 : 1));
    }

    // the modes by size, without those too small for a desktop (but with the one in use)
    function modesOf(m) {
        const sizes = {};
        for (const mode of m.availableModes) {
            const [, size, rate] = mode.match(/^(\d+x\d+)@([\d.]+)Hz$/) ?? [];
            if (size && (Number(size.split("x")[1]) >= 720 || size === `${m.width}x${m.height}`)) {
                const rates = sizes[size] ?? (sizes[size] = []);
                if (!rates.includes(rate))
                    rates.push(rate);
            }
        }
        const area = s => s.split("x").reduce((a, b) => a * b, 1);
        return Object.keys(sizes).sort((a, b) => area(b) - area(a)).map(size => ({
                    size: size,
                    rates: sizes[size].sort((a, b) => b - a)
                }));
    }

    // the scales that keep whole pixels at `size` (Hyprland refuses the others), and a usable room
    function scalesFor(size) {
        const [w, h] = (size ?? "0x0").split("x").map(Number);
        return [1, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 2, 2.5, 3].filter(s => {
            const whole = n => Math.abs(n / s - Math.round(n / s)) < 0.001;
            return whole(w) && whole(h) && (s === 1 || w / s >= 960);
        });
    }

    // ---------- changing ----------

    function run(call) {
        Hypr.call("displays", call);
    }

    // `s`: an entry of list. changes: { mode, scale, transform, vrr }, any of them
    function set(s, changes) {
        const fields = Object.entries(changes).map(([k, v]) => `${k} = ${JSON.stringify(v)}`);
        run(`set(${JSON.stringify(s.output)}, { ${fields.join(", ")} })`);
    }
    function reset(s) {
        run(`reset(${JSON.stringify(s.output)})`);
    }
    function power(s, on) {
        if (!on && onCount <= 1)
            return;
        // another screen than the one this is seen on: no need to ask
        const sure = Panels.activeScreen !== "" && Panels.activeScreen !== s.name;
        // shown at once: the switch itself can freeze everything for seconds (NVIDIA's flip timeouts)
        list = list.map(o => o === s ? Object.assign({}, o, {
                    on: on
                }) : o);
        run(`power(${JSON.stringify(s.output)}, ${on}, ${sure})`);
    }
    function setMain(s) {
        if (s.output === main)
            return;
        main = s.output;
        run(`main(${JSON.stringify(s.output)})`);
    }
    // to `index` (from 0) among the screens, left to right
    function move(s, index) {
        const i = list.indexOf(s);
        if (i < 0 || i === index)
            return;
        const next = list.slice();
        next.splice(i, 1);
        next.splice(index, 0, s);
        list = next;            // shown at once, read again as it's done
        run(`move(${JSON.stringify(s.output)}, ${index + 1})`);
    }
    function keep() {
        run("keep()");
    }
    function revert() {
        run("revert()");
    }

    // ---------- on trial ----------

    // seconds until Hyprland puts the change back, 0 when nothing is on trial
    property int remaining: 0

    Timer {
        interval: 1000
        repeat: true
        running: root.remaining > 0
        onTriggered: root.remaining--
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "custom":
                if (event.data.startsWith("displays,trial,")) {
                    root.remaining = Number(event.data.split(",")[2]);
                    askAgain.restart();
                } else if (event.data === "displays,done")
                    root.remaining = 0;
                else
                    return;
                break;
            case "configreloaded":      // ends a trial
                root.remaining = 0;
                break;
            case "monitoradded":
            case "monitorremoved":
                break;
            default:
                return;
            }
            refreshSoon.restart();
        }
    }

    // the panel's own screen turned off, and the panel with it: the question is asked on another
    Timer {
        id: askAgain
        interval: 700
        onTriggered: if (root.remaining > 0 && !root.open)
            Panels.show("displays")
    }
}
