pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.services.util

// Which workspaces are floating (hypr/actions/wsmode.lua): one is while it has a window you floated (dragged out
// by its title bar, SUPER + SHIFT + F, the title bar's float dot), tiled windows beside it or not. Nothing to set:
// Hyprland works it out from the windows and tells it at each change as a custom event, "wsmode,<id>=float,...".
// Shown by the glyph after the workspace dots (bar/items/WsModeSwitch.qml), whose click tiles them all again, as
// SUPER + CTRL + F does.
Singleton {
    id: root

    property var floating: ({})            // id -> true; a workspace that isn't there is tiled

    function isFloating(id) {
        return floating[id] === true;
    }
    // every window you floated on workspace `id` tiled again
    function tileAll(id) {
        Hypr.call("wsmode", `tile_all(${id})`);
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
                    if (id !== "" && mode === "float")
                        next[Number(id)] = true;
                }
                root.floating = next;
            }
        }
    }
}
