pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.services.util

// The floating workspaces: every window of one floats, in a cascade (hypr/actions/floatspace.lua, SUPER + CTRL + F).
// Hyprland keeps which ones are, and tells it as a custom event at each change: "floatspace,<id>,<id>...". A reload
// of its config forgets them all; the shell starting asks for them.
Singleton {
    id: root

    property var ids: []

    function isOn(id) {
        return ids.includes(id);
    }
    function toggle(id) {
        Hypr.call("floatspace", `toggle(${id})`);
    }

    Component.onCompleted: Hypr.call("floatspace", "announce()")

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.ids = [];
            else if (event.name === "custom" && event.data.startsWith("floatspace,"))
                root.ids = event.data.split(",").slice(1).filter(s => s !== "").map(Number);
        }
    }
}
