pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The mouse's and keyboard's settings, for the hub's page: as Hyprland has them, and changed through its Lua
// (hypr/actions/input.lua), which keeps them.
Singleton {
    id: root

    readonly property var keys: ["sensitivity", "accel_profile", "natural_scroll", "scroll_factor", "repeat_rate", "repeat_delay", "kb_layout"]

    property var values: ({})

    function refresh() {
        reader.running = true;
    }

    Process {
        id: reader
        command: ["hyprctl", "--batch", "-j", root.keys.map(k => "getoption input:" + k).join(" ; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const part of text.match(/\{[^{}]*\}/g) ?? []) {
                    try {
                        const o = JSON.parse(part);
                        const v = o.float ?? o.int ?? o.bool ?? o.str;
                        // floats come as 0.200000
                        const key = o.option.replace("input:", "");
                        out[key] = typeof v === "number" ? Math.round(v * 100) / 100 : v === "[[EMPTY]]" ? "" : v;
                        // unset, it's libinput's own
                        if (key === "accel_profile" && out[key] === "")
                            out[key] = "adaptive";
                    } catch (e) {}
                }
                root.values = out;
            }
        }
    }

    function set(key, value) {
        values = Object.assign({}, values, {
            [key]: value
        });
        Quickshell.execDetached(["hyprctl", "eval", `require("actions.input").set("${key}", ${JSON.stringify(value)})`]);
    }
}
