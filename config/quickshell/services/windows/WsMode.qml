pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config
import qs.services.shell
import qs.services.util

// Each workspace's mode (hypr/actions/wsmode.lua): its columns the whole screen wide (full) or half of it (half), or
// every window floating in a cascade (float). Hyprland keeps them, and tells the ones that aren't full as a custom
// event at each change: "wsmode,<id>=<mode>,...". Shown by the glyph after the workspace dots, whose menu sets them
// (bar/items/WsModeSwitch.qml, workspaces/WsModePanel.qml), as SUPER + SHIFT + W and SUPER + CTRL + F do.
Singleton {
    id: root

    property var modes: ({})               // id -> "half" | "float"; a workspace that isn't there is full

    readonly property var options: [
        {
            mode: "full",
            label: "Full width",
            icon: Icons.wsFull,
            key: "1"
        },
        {
            mode: "half",
            label: "Half width",
            icon: Icons.wsHalf,
            key: "2"
        },
        {
            mode: "float",
            label: "Floating",
            icon: Icons.wsFloat,
            key: "3"
        }
    ]

    function mode(id) {
        return modes[id] ?? "full";
    }
    function option(id) {
        return options.find(o => o.mode === mode(id));
    }
    function set(id, mode) {
        Hypr.call("wsmode", `set(${id}, "${mode}")`);
    }

    // ---------- the menu ----------

    readonly property bool open: Panels.isOpen("wsmode")
    property int menuWs: -1                // the workspace the menu was opened for

    function toggleMenu(id) {
        menuWs = id;
        Panels.toggle("wsmode");
    }
    function choose(mode) {
        Panels.hide("wsmode");
        set(menuWs, mode);
    }

    Component.onCompleted: Hypr.call("wsmode", "announce()")

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // a reload of Hyprland's config loads them again from its state file: asked for again
            if (event.name === "configreloaded")
                Hypr.call("wsmode", "announce()");
            else if (event.name === "custom" && event.data.startsWith("wsmode,")) {
                const next = {};
                for (const pair of event.data.split(",").slice(1)) {
                    const [id, mode] = pair.split("=");
                    if (id !== "" && mode)
                        next[Number(id)] = mode;
                }
                root.modes = next;
            }
        }
    }
}
