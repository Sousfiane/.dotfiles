pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.services.util

// Whether each workspace is tiled, floating or mixed (hypr/actions/wsmode.lua): it follows its windows, all tiled,
// all floating (dragged out by the title bar, SUPER + SHIFT + F, the title bar's float dot) or some of each.
// Hyprland tells it at each change as a custom event, "wsmode,<id>=float|mixed,...". Shown by the glyph after the
// workspace dots (bar/items/WsModeSwitch.qml), whose click switches it, as SUPER + CTRL + F does: a tiled or mixed
// workspace floats whole, a floating one tiles whole.
Singleton {
    id: root

    property var modes: ({})               // id -> "float" or "mixed"; a workspace that isn't there is tiled

    function mode(id) {
        return modes[id] ?? "tile";
    }
    // workspace `id` floating whole, or tiled whole
    function toggle(id) {
        Hypr.call("wsmode", `toggle(${id})`);
    }

    Component.onCompleted: Hypr.call("wsmode", "announce()")

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // a reload of Hyprland's config starts its Lua again: asked for again
            if (event.name === "configreloaded")
                Hypr.call("wsmode", "announce()");
            else if (event.name === "custom" && event.data.startsWith("wsmode,")) {
                const next = {};
                for (const pair of event.data.split(",").slice(1)) {
                    const [id, mode] = pair.split("=");
                    if (id !== "" && (mode === "float" || mode === "mixed"))
                        next[Number(id)] = mode;
                }
                root.modes = next;
            }
        }
    }
}
