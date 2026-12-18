pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.util

// The mouse's, touchpad's and keyboard's settings, for the hub's page: read from and changed through Hyprland's Lua
// (hypr/actions/input.lua), which keeps them. The touchpad's are named touchpad_…
Singleton {
    id: root

    property var values: ({})
    property bool touchpad: false       // there's one

    function refresh() {
        reader.running = true;
    }

    Process {
        id: reader
        command: ["hyprctl", "repl", 'return require("actions.input").values()']
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const line of text.split("\n")) {
                    const [, key, v] = line.match(/^([a-z_]+)=(.*)$/) ?? [];
                    if (key === undefined)
                        continue;
                    if (v === "true" || v === "false")
                        out[key] = v === "true";
                    else if (v !== "" && !isNaN(v))
                        // floats come as 0.30000001192093
                        out[key] = Math.round(Number(v) * 100) / 100;
                    else
                        // unset, the acceleration is libinput's own
                        out[key] = v === "" && key.endsWith("accel_profile") ? "adaptive" : v;
                }
                root.touchpad = out.touchpad === true;
                root.values = out;
            }
        }
    }

    function set(key, value) {
        values = Object.assign({}, values, {
            [key]: value
        });
        Hypr.call("input", `set("${key}", ${JSON.stringify(value)})`);
    }
}
